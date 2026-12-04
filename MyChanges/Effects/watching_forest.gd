extends Node
## MyChanges/Effects: many more watching trees along the whole level, all of them staring at you.
##
## The team's watching tree (Scenes/Entities/watching_tree.tscn) is one picture of five trunks.
## Here it is cut into single trees and a pair, and they are spread along the level in a varied
## order: different trees, sizes and depths (smaller ones further back, in more mist), some
## mirrored. Every tree keeps the team's script, so its eyes follow you (mirrored ones get a
## mirrored target so they still look the right way). Each tree gets its own swaying canopy
## (cut from the team's tree leaves), so the tops of the trunks are never seen.
## Trees only stand where there is ground under them: never over pits or over the water.

const TREE_SCENE := preload("res://Scenes/Entities/watching_tree.tscn")
const DARK_TREE_SHADER := preload("res://MyChanges/Effects/watching_tree_dark.gdshader")
const TREE_MASK := preload("res://MyChanges/Effects/watching_tree_mask.png")
## The two clumps of the team's leaves (Assets/Objects/TreeLeaves), each cut out on its own by
## Tools/make_leaf_clumps.gd (straight rectangles gave the canopies a flat side): 4 sway frames each.
const CLUMP_FRAMES := [
	[preload("res://MyChanges/Effects/Leaves/clump_0_0.png"), preload("res://MyChanges/Effects/Leaves/clump_0_1.png"),
		preload("res://MyChanges/Effects/Leaves/clump_0_2.png"), preload("res://MyChanges/Effects/Leaves/clump_0_3.png")],
	[preload("res://MyChanges/Effects/Leaves/clump_1_0.png"), preload("res://MyChanges/Effects/Leaves/clump_1_1.png"),
		preload("res://MyChanges/Effects/Leaves/clump_1_2.png"), preload("res://MyChanges/Effects/Leaves/clump_1_3.png")],
]
const LEAF_CYCLE := [0, 1, 2, 3, 2, 1]

## The two on the right overlap, and branches reach past straight cuts, so each tree is also
## masked to its own pixels (watching_tree_mask.png, made by Tools/make_tree_mask.gd; the boxes
## below are from its watching_tree_mask.json). Without it they were cut off flat.
## The trees in the picture (1920 x 1080): the part to cut out, where the trunk stands, and how
## big its canopy is compared with the tree.
const KINDS := [
	{"rect": Rect2(42, 0, 299, 1080), "trunk": 216.0, "canopy": 1.1},   # the one with the open mouth
	{"rect": Rect2(388, 0, 451, 1080), "trunk": 620.0, "canopy": 1.3},  # two trees grown together
	{"rect": Rect2(1253, 0, 378, 1080), "trunk": 1400.0, "canopy": 1.1},
	{"rect": Rect2(1555, 0, 317, 1080), "trunk": 1730.0, "canopy": 1.1},
]
## Where the two clumps are in the leaves picture (Leaves/clumps.json).
const CLUMPS := [Rect2(178, 121, 833, 460), Rect2(999, 126, 745, 459)]
const PICTURE_CENTER := Vector2(960, 540)
const TRUNK_BOTTOM := 901.0       # where the trunks end in the picture
const CLUMP_BOTTOM := 575.0       # where the leaves end in the leaves picture

@export var level_path: NodePath = ^"../Main"
@export var from_x := 1150.0  # before this: start_trees
@export var to_x := 9100.0
## Space between two trees (a random amount in this range).
@export var gap_min := 220.0
@export var gap_max := 500.0
## The beginning of the level gets more trees, closer together (up to this x).
@export var dense_until := 2800.0
@export var dense_gap_min := 120.0
@export var dense_gap_max := 240.0
## Extra trees at the very beginning, in the gaps between the team's five trunks:
## [x, size] (small ones stand behind the team's trees).
@export var start_trees := [[70.0, 0.36], [170.0, 0.5], [330.0, 0.38], [600.0, 0.35], [690.0, 0.52], [1070.0, 0.4]]
## Trees smaller than this stand behind the team's original watching tree, bigger ones in front.
@export var back_below_scale := 0.44
## Tree sizes: small ones stand further back.
@export var scale_min := 0.34
@export var scale_max := 0.56
@export_range(0.0, 1.0) var mirrored_chance := 0.4
## Where the trunks meet the ground (world y) for the biggest trees.
@export var ground_y := 498.0
@export var random_seed := 7
## The level's water (the team's placeholder rectangles that MyChanges/Water paints over).
@export var water_names: PackedStringArray = ["ColorRect", "ColorRect2", "ColorRect3", "ColorRect4"]
## How far from the water's edge a tree must stand (px).
@export var water_margin := 40.0
## Keep these stretches free of trees: (middle x, half width). The arm tree (MyChanges/ArmTree)
## stands at 4060 and needs a clear background to be seen.
@export var clear_spots: Array[Vector2] = [Vector2(4060, 210)]

var _water: Array[Vector2] = []       # x ranges of the water

var _trees: Array[Dictionary] = []      # {tree, size}
var _mirrored: Array[Dictionary] = []   # {tree, target}
var _leaves: Array[Dictionary] = []     # {sprite, phase}
var _time := 0.0
var _player: Node2D


func _ready() -> void:
	# Wait until the level and its platforms are in place (the trees check for ground).
	await get_tree().physics_frame
	await get_tree().physics_frame
	var level := get_node_or_null(level_path)
	if level == null:
		return
	var original := level.get_node_or_null("WatchingTree") as Node2D
	var original_leaves := level.get_node_or_null("TreeLeaves")
	# Far trees behind the team's watching tree, near ones in front of it (before its leaves).
	var back := Node2D.new()
	back.name = "WatchingForestBack"
	var holder := Node2D.new()
	holder.name = "WatchingForest"
	level.add_child(back)
	level.add_child(holder)
	if original:
		level.move_child(back, original.get_index())
	if original_leaves:
		level.move_child(holder, original_leaves.get_index())
	# The trunks of the team's tree (a picture of five trees): don't plant on top of them.
	var avoid_x := []
	if original:
		for trunk in [216.0, 545.0, 710.0, 1400.0, 1730.0]:
			avoid_x.append(original.global_position.x + (trunk - PICTURE_CENTER.x) * original.global_scale.x)

	for water_name in water_names:
		var water := level.get_node_or_null(NodePath(water_name)) as Control
		if water:
			var area: Rect2 = water.get_global_transform() * Rect2(Vector2.ZERO, water.size)
			_water.append(Vector2(area.position.x - water_margin, area.end.x + water_margin))

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var plans: Array[Dictionary] = []
	var x := from_x
	var last_kind := -1
	while x < to_x:
		var kind := rng.randi_range(0, KINDS.size() - 1)
		if kind == last_kind:
			kind = (kind + 1) % KINDS.size()
		var size := rng.randf_range(scale_min, scale_max)
		var too_close := false
		for ax in avoid_x:
			if absf(x - float(ax)) < 70.0:
				too_close = true
		if not too_close and _has_ground(level, x, KINDS[kind].rect.size.x * size * 0.4):
			plans.append({"x": x, "kind": kind, "size": size, "mirror": rng.randf() < mirrored_chance, "frame": rng.randi_range(4, 10), "phase": rng.randf() * 6.0})
			last_kind = kind
		x += rng.randf_range(dense_gap_min, dense_gap_max) if x < dense_until else rng.randf_range(gap_min, gap_max)
	for i in start_trees.size():
		var spot: Array = start_trees[i]
		var kind := (i * 3 + 1) % KINDS.size()
		if _has_ground(level, float(spot[0]), 20.0):
			plans.append({"x": float(spot[0]), "kind": kind, "size": float(spot[1]), "mirror": i % 2 == 1, "frame": rng.randi_range(4, 10), "phase": rng.randf() * 6.0})
	# Leave the clear spots empty (done afterwards, so the rest of the forest stays the same).
	plans = plans.filter(func(plan): return clear_spots.all(func(c: Vector2): return absf(float(plan.x) - c.x) > c.y))
	# Far (small) trees first, so the near ones stand in front of them.
	plans.sort_custom(func(a, b): return a.size < b.size)
	var canopies: Array[Sprite2D] = []
	for plan in plans:
		canopies.append(_plant(back if float(plan.size) < back_below_scale else holder, plan))
	# All canopies above all trunks.
	for canopy in canopies:
		canopy.get_parent().move_child(canopy, -1)
	# The team's art tweaks (teammate_art.gd) darken the trees a frame later; then add the mist.
	await get_tree().process_frame
	await get_tree().process_frame
	for entry in _trees:
		var material := (entry.tree as Sprite2D).material as ShaderMaterial
		if material:
			var depth := inverse_lerp(scale_max, scale_min, float(entry.size))
			material.set_shader_parameter("mist", lerpf(0.04, 0.3, depth))
			_mask(entry.tree, entry.kind)


func _plant(holder: Node2D, plan: Dictionary) -> Sprite2D:
	var kind: Dictionary = KINDS[plan.kind]
	var size: float = plan.size
	var region: Rect2 = kind.rect
	var tree := TREE_SCENE.instantiate() as Sprite2D
	tree.set("default_frame", plan.frame)
	tree.region_enabled = true
	tree.region_rect = region
	tree.flip_h = plan.mirror
	tree.scale = Vector2(size, size)
	# Smaller trees are further away, so they stand a little higher up.
	var depth := inverse_lerp(scale_max, scale_min, size)
	var bottom := ground_y - 10.0 * depth
	var trunk_offset: float = (kind.trunk - region.get_center().x) * size
	if plan.mirror:
		trunk_offset = -trunk_offset
	tree.position = Vector2(plan.x - trunk_offset, bottom - (TRUNK_BOTTOM - PICTURE_CENTER.y) * size)
	holder.add_child(tree)
	_mask(tree, plan.kind)
	_trees.append({"tree": tree, "size": size, "kind": plan.kind})
	if plan.mirror:
		# The eye frames look left-to-right; for a mirrored tree, look at a mirrored you.
		var target := Node2D.new()
		holder.add_child(target)
		tree.set("player", target)
		_mirrored.append({"tree": tree, "target": target})

	var canopy := Sprite2D.new()
	var clump_index := (int(plan.x / 100.0) + int(plan.kind)) % CLUMPS.size()
	var clump: Rect2 = CLUMPS[clump_index]
	var leaf_scale: float = size * kind.canopy
	canopy.texture = CLUMP_FRAMES[clump_index][0]
	canopy.flip_h = plan.mirror
	canopy.scale = Vector2(leaf_scale, leaf_scale)
	var tree_top := tree.position.y - PICTURE_CENTER.y * size
	canopy.position = Vector2(plan.x, tree_top + 119.0 * size - (CLUMP_BOTTOM - clump.get_center().y) * leaf_scale)
	holder.add_child(canopy)
	_leaves.append({"sprite": canopy, "phase": plan.phase, "clump": clump_index})
	return canopy


## Only this tree of the picture, nothing of its neighbours.
func _mask(tree: Sprite2D, kind: int) -> void:
	var material := tree.material as ShaderMaterial
	if material == null:
		return
	if material.shader != DARK_TREE_SHADER:
		material.shader = DARK_TREE_SHADER
	material.set_shader_parameter("tree_mask", TREE_MASK)
	material.set_shader_parameter("mask_label", float(kind + 1))


## Ground under this spot (and a bit to each side): not a pit, not water.
func _has_ground(level: Node, x: float, half_width: float) -> bool:
	for water in _water:
		if x + half_width > water.x and x - half_width < water.y:
			return false
	var space := (level as Node2D).get_world_2d().direct_space_state if level is Node2D else get_viewport().world_2d.direct_space_state
	for dx in [-half_width, 0.0, half_width]:
		var from := Vector2(x + dx, 450.0)  # below the floating platforms
		var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 150.0), 7)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not hit.collider is StaticBody2D:
			return false
		var y := float(hit.position.y)
		if y < 470.0 or y > 570.0:
			return false
	return true


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	if is_instance_valid(_player):
		for entry in _mirrored:
			var tree := entry.tree as Node2D
			var target := entry.target as Node2D
			if is_instance_valid(tree) and is_instance_valid(target):
				target.global_position = Vector2(2.0 * tree.global_position.x - _player.global_position.x, _player.global_position.y)
	# The canopies sway like the team's leaves (5 frames a second), each at its own time.
	for entry in _leaves:
		var sprite := entry.sprite as Sprite2D
		if is_instance_valid(sprite):
			sprite.texture = CLUMP_FRAMES[entry.clump][LEAF_CYCLE[int((_time + float(entry.phase)) * 5.0) % LEAF_CYCLE.size()]]
