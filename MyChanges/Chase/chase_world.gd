extends Node2D
## MyChanges/Chase: the land and the monsters along the chase (built by chase.gd).
##
##  - Lakes: the ground is really gone there (all three lanes): dark water, and stepping stones
##    to jump across. Fall in and you drown (MyChanges/Respawn). The men wade straight through,
##    sunk to the waist.
##  - Hunters (the team's the_hunter.tscn) lie in the ground in two of the three lanes and
##    burst out when the key is taken: change to the free lane, or dash past them.
##  - More of the forest's monsters: the arm tree reaching after you, the black deer turning
##    to stare, grabbing trees clawing at the path, crows bursting up when the men turn.
##  - Watching trees (MyChanges/Effects/watching_forest.gd) all along the chase, staring.

const WATER_DIR := "res://MyChanges/Water/Frames/water_%02d.png"
const HUNTER := preload("res://Scenes/Entities/the_hunter.tscn")
const ARM_TREE_SPOT := preload("res://MyChanges/ArmTree/arm_tree_spot.gd")
const DEER_SPOT := preload("res://MyChanges/Deer/deer_spot.gd")
const GRABBING_TREE := preload("res://MyChanges/Tutorial/GrabbingTree/grabbing_tree.gd")
const CROWS := preload("res://Scenes/Entities/crow_pass.tscn")
const CAW := preload("res://MyChanges/Sound/crow_call_2.wav")
const STONE := preload("res://MyChanges/Platforms/water_island.png")
const STONE_SHADER := preload("res://MyChanges/Platforms/platform.gdshader")
## In water_island.png: the walkable top's middle, the body's width and height.
const STONE_SURFACE := Vector2(245, 56)
const STONE_BODY := Vector2(420, 154)

@export_group("Lakes")
## Each lake: (from x, to x). Hedges and slammers inside a lake are left out.
@export var lakes: PackedVector2Array = [Vector2(15900, 16500), Vector2(19300, 20000), Vector2(24400, 25200)]
## The stones of each lake: (width, gap between stones). Later lakes: smaller stones, wider gaps.
@export var lake_stones: PackedVector2Array = [Vector2(110, 55), Vector2(95, 70), Vector2(80, 85)]
## Water line (world y): a little below the front lane's floor (552).
@export var water_y := 566.0
@export var water_fps := 8.0
@export var deep_color := Color(0.0275, 0.0392, 0.0627)
## How deep the men sink when they wade through a lake (px).
@export var wade_depth := 70.0

@export_group("Hunters")
## Each hunter group: (x, lane, lane): two lanes with a hunter, the third lane is free.
## Lanes: 1 back, 2 middle, 3 front.
@export var hunters: Array[Vector3] = [
	Vector3(14160, 2, 3), Vector3(15000, 1, 2), Vector3(20200, 1, 3),
	Vector3(25330, 2, 3), Vector3(26880, 1, 3), Vector3(27740, 1, 2),
]
@export var hunter_scale := 0.55
@export var hunter_bite_percent := 8.0

@export_group("Monsters")
## The arm tree (MyChanges/ArmTree), standing behind the path.
@export var arm_trees_x: PackedFloat32Array = [17000, 23600]
## The black deer (MyChanges/Deer), far back in the forest.
@export var deer_x: PackedFloat32Array = [13300, 21800, 26300]
## Grabbing trees (the first monster) right behind the path, clawing at you as you pass.
@export var grabbing_trees_x: PackedFloat32Array = [12450, 18700, 22150, 27150]
## Crows burst up from the trees here (and when the men turn).
@export var crows_x: PackedFloat32Array = [13600, 18000, 21500, 26000]

@export_group("Staring trees")
## The watching forest goes on to here (its trees stand back from the lakes).
@export var forest_to_x := 28600.0

var floor_back := 488.0
var floor_middle := 520.0
var floor_front := 552.0
var men: Array = []

var _water_frames: Array[Texture2D] = []
var _water_sprites: Array[Sprite2D] = []
var _time := 0.0
var _grabbers: Array[Node2D] = []
var _crows_left: Array = []
var _player: Node2D
var _caw: AudioStreamPlayer2D
var _root: Node      # the level scene (MyChanges/main_with_forest.tscn)


## Called by chase.gd from its _ready (before the forest and the floor are built).
func build(chase: Node) -> void:
	_root = chase.get_parent()
	_extend_watching_forest()
	for i in hunters.size():
		_hunter_group(chase, hunters[i])
	for x in arm_trees_x:
		var spot := ARM_TREE_SPOT.new()
		spot.name = "ChaseArmTree%d" % int(x)
		spot.set("spot", Vector2(x, floor_back + 2.0))
		spot.set("height", 470.0)
		_root_add(spot)
	for i in deer_x.size():
		var spot := DEER_SPOT.new()
		spot.name = "ChaseDeer%d" % int(deer_x[i])
		spot.set("spot", Vector2(deer_x[i], 506.0))
		spot.set("mirrored", i % 2 == 1)
		_root_add(spot)
	for x in grabbing_trees_x:
		_grabbing_tree(x)
	_crows_left = Array(crows_x)
	_caw = AudioStreamPlayer2D.new()
	_caw.stream = CAW
	_caw.max_distance = 2500.0
	add_child(_caw)
	for i in 100:
		var path := WATER_DIR % i
		if not ResourceLoader.exists(path):
			break
		_water_frames.append(load(path))
	# The floor (MyChanges/Floor) is made after this: cut the lakes out of it once it is there.
	_make_lakes.call_deferred()


func in_lake(x: float, margin := 0.0) -> bool:
	for lake in lakes:
		if x > lake.x - margin and x < lake.y + margin:
			return true
	return false


## Crows burst up and caw (when the men turn, and along the way).
func crows(x: float) -> void:
	var flock := CROWS.instantiate() as Node2D
	flock.position = Vector2(x + 350.0, 120.0)
	flock.scale = Vector2(-0.2, 0.19)
	flock.z_as_relative = false
	flock.z_index = 900
	add_child(flock)
	_caw.global_position = Vector2(x + 350.0, 200.0)
	_caw.pitch_scale = randf_range(0.8, 0.95)
	_caw.play()
	get_tree().create_timer(4.0).timeout.connect(flock.queue_free)


func _process(delta: float) -> void:
	_time += delta
	if not _water_frames.is_empty():
		var frame := _water_frames[int(_time * water_fps) % _water_frames.size()]
		for sprite in _water_sprites:
			sprite.texture = frame
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
		if _player == null:
			return
	var px := _player.global_position.x
	# The men wade through the lakes, sunk to the waist.
	for man in men:
		if is_instance_valid(man):
			var x: float = man.global_position.x
			var sink := 0.0
			for lake in lakes:
				# Down the bank and up again over 120 px.
				sink = maxf(sink, clampf(minf(x - lake.x, lake.y - x) / 120.0, 0.0, 1.0))
			man.global_position.y = floor_back + wade_depth * sink
	# Grabbing trees claw harder the closer you are.
	for tree in _grabbers:
		var d := absf(px - tree.global_position.x)
		tree.set("near", clampf(1.0 - d / 500.0, 0.0, 1.0))
	while not _crows_left.is_empty() and px > float(_crows_left[0]) - 300.0:
		crows(float(_crows_left.pop_front()))


# --- Lakes ----------------------------------------------------------------------------------

func _make_lakes() -> void:
	await get_tree().process_frame
	var level := _root.get_node_or_null("Main")
	var layer_manager := level.get_node_or_null("LayerManager") if level else null
	if layer_manager == null:
		return
	var sorted := Array(lakes)
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var deep_floor := _root.get_node_or_null("DeepFloor")
	for lane in layer_manager.get_children():
		for node in lane.get_children():
			var rect := _span(node)
			if rect.size.x <= 0.0 or rect.position.x > sorted[0].x or rect.end.x < sorted[sorted.size() - 1].y:
				continue
			# Cut it into the land between the lakes.
			var pieces := [Vector2(rect.position.x, sorted[0].x)]
			for i in sorted.size():
				var to: float = sorted[i + 1].x if i + 1 < sorted.size() else rect.end.x
				pieces.append(Vector2(sorted[i].y, to))
			var copies: Array = []
			for i in range(pieces.size() - 1, 0, -1):
				var copy := node.duplicate()
				node.get_parent().add_child(copy)
				node.get_parent().move_child(copy, node.get_index() + 1)
				_set_span(copy, pieces[i].x, pieces[i].y)
				copies.append(copy)
			_set_span(node, pieces[0].x, pieces[0].y)
			# The lane highlight of the floor (MyChanges/Floor) lights the copies too.
			if deep_floor and not copies.is_empty():
				var rims: Dictionary = deep_floor.get("_rims")
				for key in rims:
					if (rims[key] as Array).has(node):
						(rims[key] as Array).append_array(copies)
	for i in lakes.size():
		_lake(lakes[i], lake_stones[mini(i, lake_stones.size() - 1)])


## How far a floor piece reaches (world), for the long pieces under the chase.
func _span(node: Node) -> Rect2:
	if node is Control:
		return (node as Control).get_global_rect()
	if node is Sprite2D:
		var sprite := node as Sprite2D
		return sprite.get_global_transform() * sprite.get_rect()
	if node is StaticBody2D:
		var result := Rect2()
		var first := true
		for child in node.get_children():
			if child is Control:
				var r := (child as Control).get_global_rect()
				result = r if first else result.merge(r)
				first = false
		return result
	return Rect2()


## Makes a floor piece reach from a to b (world x) and no further.
func _set_span(node: Node, a: float, b: float) -> void:
	if node is Control:
		var control := node as Control
		control.global_position.x = a
		control.size.x = b - a
		for child in control.get_children():
			if child is Control:
				(child as Control).size.x = b - a
	elif node is Sprite2D:
		var sprite := node as Sprite2D
		var region := sprite.region_rect
		region.size.x = (b - a) / absf(sprite.global_scale.x)
		sprite.region_rect = region
		var rect := sprite.get_global_transform() * sprite.get_rect()
		sprite.global_position.x += a - rect.position.x
	elif node is StaticBody2D:
		var body := node as StaticBody2D
		var rect := _span(body)
		body.scale.x *= (b - a) / rect.size.x
		rect = _span(body)
		body.global_position.x += a - rect.position.x


func _lake(lake: Vector2, stones: Vector2) -> void:
	var width := lake.y - lake.x
	# The water: the level's animated water (MyChanges/Water), and the dark deep under it.
	if not _water_frames.is_empty():
		var size := _water_frames[0].get_size()
		var water := Sprite2D.new()
		water.name = "LakeWater"
		water.texture = _water_frames[0]
		water.centered = false
		water.region_enabled = true
		water.region_rect = Rect2(lake.x, 0.0, width, size.y)
		water.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		water.position = Vector2(lake.x, water_y - 18.0)
		water.z_as_relative = false
		water.z_index = 1000
		add_child(water)
		_water_sprites.append(water)
		var deep := ColorRect.new()
		deep.color = deep_color
		deep.position = Vector2(lake.x, water_y - 18.0 + size.y - 2.0)
		deep.size = Vector2(width, 1400.0)
		deep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		deep.z_as_relative = false
		deep.z_index = 1000
		add_child(deep)
	# Stepping stones across, evenly spread so the gaps at both banks match the others.
	var count := maxi(1, int(floor((width - stones.y) / (stones.x + stones.y))))
	var gap := (width - count * stones.x) / float(count + 1)
	for i in count:
		var left := lake.x + gap + i * (stones.x + gap)
		_stone(left, stones.x)


func _stone(left: float, width: float) -> void:
	var settings := _root.get_node_or_null("Platforms")
	var overhang := float(settings.get("overhang")) if settings else 1.0
	var reference := float(settings.get("reference_width")) if settings else 120.0
	var water_line := float(settings.get("water_line")) if settings else 0.45
	var width_scale := width * overhang / STONE_BODY.x
	var height_scale := sqrt(width_scale * reference * overhang / STONE_BODY.x)
	# Its top sticks out of the water as much as the level's own water stones do.
	var top := water_y - water_line * STONE_BODY.y * height_scale
	var rect := Rect2(left, top, width, 24.0)
	var body := StaticBody2D.new()
	body.name = "LakeStone"
	body.collision_layer = 7
	body.collision_mask = 0
	body.add_to_group("LayerDownLocked")
	body.position = rect.get_center()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.one_way_collision = true
	body.add_child(shape)
	add_child(body)
	var sprite := Sprite2D.new()
	sprite.texture = STONE
	sprite.centered = false
	sprite.offset = -STONE_SURFACE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.z_as_relative = false
	sprite.z_index = 1450
	body.add_child(sprite)
	sprite.global_transform = Transform2D(0.0, Vector2(width_scale, height_scale), 0.0, Vector2(rect.get_center().x, top + 2.0))
	if settings:
		var material := ShaderMaterial.new()
		material.shader = STONE_SHADER
		for p in ["tint", "fog", "fog_color", "water_color", "underwater_visibility", "highlight"]:
			material.set_shader_parameter(p, settings.get(p))
		material.set_shader_parameter("surface_y", top)
		material.set_shader_parameter("in_water", true)
		material.set_shader_parameter("water_y", water_y)
		sprite.material = material


# --- Monsters -------------------------------------------------------------------------------

func _hunter_group(_chase: Node, group: Vector3) -> void:
	for lane in [int(group.y), int(group.z)]:
		var floor_y: float = [floor_back, floor_middle, floor_front][lane - 1]
		var hunter := HUNTER.instantiate() as Node2D
		hunter.name = "ChaseHunter%d_%d" % [int(group.x), lane]
		hunter.set("layer_number", lane)
		hunter.set("bite_damage_percent", hunter_bite_percent)
		hunter.set("damage_recoil_multiplier", 0.4)
		# Hidden in the ground until the key is taken (chase.gd sends key_collected).
		hunter.set("activation_signal_path", NodePath("../.."))
		hunter.scale = Vector2.ONE * hunter_scale
		# A little apart, so the two read as two.
		hunter.position = Vector2(group.x + (lane - 2) * 18.0, floor_y + 2.0)
		hunter.z_as_relative = false
		hunter.z_index = lane * 1024 + int(floor_y)
		add_child(hunter)


func _grabbing_tree(x: float) -> void:
	var tree := GRABBING_TREE.new()
	tree.name = "ChaseGrabbingTree%d" % int(x)
	tree.set("height", 330.0)
	tree.set("voice_db", -14.0)
	tree.z_as_relative = false
	# Right behind the back lane: behind every lane and you, in front of the forest.
	tree.z_index = 1010
	add_child(tree)
	tree.global_position = Vector2(x, floor_back + 30.0)
	_grabbers.append(tree)


func _extend_watching_forest() -> void:
	var forest := _root.get_node_or_null("WatchingForest")
	if forest == null:
		return
	forest.set("to_x", forest_to_x)
	var spots: Array = forest.get("clear_spots")
	for lake in lakes:
		spots.append(Vector2((lake.x + lake.y) * 0.5, (lake.y - lake.x) * 0.5 + 60.0))
	forest.set("clear_spots", spots)


func _root_add(node: Node) -> void:
	_root.add_child.call_deferred(node)
