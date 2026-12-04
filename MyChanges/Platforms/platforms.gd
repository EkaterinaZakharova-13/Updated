extends Node
## MyChanges: painted platforms instead of the grey placeholder boxes.
##
## RULES
##  - ONE platform = ONE picture. The level has a copy of most platforms in every lane
##    (each lane 32 px lower than the one behind it). Those copies used to be drawn on
##    top of each other; now they are merged into a single platform.
##  - Every platform is solid in ALL lanes, so you can jump on it without switching lanes.
##  - Every platform is drawn at full brightness, whatever lane you are in.
##  - What you see is exactly what you stand on: the picture is as wide as the solid part.
##  - When a platform is switched off (pressure plate, orb ...) its picture and its
##    collision disappear, and come back when it is switched on again.
##
## How: the original lane bodies stay in the level (switches still turn them on/off), but
## they no longer collide. For each merged platform this script adds its own body that
## collides on all lanes and follows the on/off state of the originals.
##
## Pictures:
##  - platforms up in the air  -> the small floating island (floating_island.png)
##  - platforms in the water   -> the island with roots (water_island.png), standing halfway
##    in the water; the part under the water line is faint and blue.
##
## This node must come BEFORE DeepFloor in main_with_forest.tscn (DeepFloor skips these pieces).

@export var level_path: NodePath = ^"../Main"

@export_group("Pictures")
@export var floating_texture: Texture2D = preload("res://MyChanges/Platforms/floating_island.png")
## In the floating picture: x of the middle of the body and y of the walkable top (picture pixels).
@export var floating_surface := Vector2(248, 86)
@export var floating_body_width := 197.0
@export var water_texture: Texture2D = preload("res://MyChanges/Platforms/water_island.png")
@export var water_surface := Vector2(245, 56)
@export var water_body_width := 420.0
@export var water_body_height := 154.0

@export_group("Size")
## Picture body width compared to the solid platform. 1 = exactly as wide (no standing on air).
@export var overhang := 1.0
## All platforms get about the same height, the height a platform this wide would have,
## so wide and narrow platforms look like they belong together.
@export var reference_width := 80.0
## Pieces wider than this are real floors, not platforms.
@export var max_platform_width := 400.0
## Bodies whose name starts with one of these have their own art and are left alone.
@export var skip_names: PackedStringArray = ["OrbPlatform", "EscapeGate"]

@export_group("Merging")
## Copies of a platform in other lanes are merged when they are at most this far apart
## vertically and cover (almost) the same x range.
@export var lane_merge_distance := 48.0
## How much two copies must overlap horizontally (part of the wider one) to be merged.
@export_range(0.0, 1.0) var merge_overlap := 0.75
## Which lane's copy decides where the merged platform is (first found wins).
## 1 = back lane, 2 = middle lane, 3 = front lane. Back first: the crate, the pressure plate
## and the orb holders stand on the back/front copies.
@export var lane_priority: PackedInt32Array = [1, 3, 2]

@export_group("Layout")
## Platforms moved to a better place: name of one of its original bodies -> new place.
##  Vector2 = new top-left corner of the walkable top (width stays the same),
##  Rect2   = new top-left corner AND new width/height.
## All platforms stay where the level puts them. Only these small nudges make the jumps
## work (player is 56 px tall, a jump is ~100 px high):
@export var moved_platforms := {
	# The two touching stones (you got stuck in the gap) become one stone, same place.
	"SupportPlatform1576": Rect2(1577, 552, 156, 32),
	# 30 px left and 16 px lower: reachable from the orb holder island, and no longer
	# right above the spot where you jump from the stone onto the island.
	"Ground6SupportPlatform": Vector2(1627, 400),
	# Orb step: 66 px to the right so it is not hidden under Ground10Left any more.
	# It is now the step between Ground6 and Ground10Left (crate + plate).
	"Ground10SupportPlatform": Vector2(1530, 366),
	# Gate orb holder platform: 50 px left so the jump from Ground9 is not too far.
	"Ground9RightSupportPlatform": Vector2(2302, 282),
	# Wider to the right so the crates do not start at the very edge (same left edge, so
	# the plates and holders on them stay where they are).
	"Ground10Left": Rect2(1409, 334, 121, 32),
	"Ground17SupportPlatform": Rect2(4735, 65, 200, 32),
}
## New platforms: top-left corner of the walkable top and width/height. They go into the
## middle lane and are merged/painted like every other platform.
##  - the little island your door (MyChanges/OrbDoor) stands on, where the land used to
##    begin: ~46 px jump onto it from the last stone, ~50 px jump from it onto the land.
@export var added_platforms: Array[Rect2] = [Rect2(2615, 520, 170, 31)]
## Floors that start later (path from LayerManager -> new left edge; the right end stays).
##  - the land after the door: it began at 2648, under the door; now it begins after the
##    door's island, so the main path starts later.
@export var floor_starts := {
	"Layer3/Ground2": 2835.0,
	"Layer2/Ground4": 2835.0,
	"Layer1/Ground2": 2835.0,
}
## Platforms taken out (name of one of its original bodies).
##  - Ground5Support: the second stone, now part of the 1576 stone.
##  - Ground9RightWall, Ground17ReturnBarrier: walls that switch on later (orb in the gate
##    pedestal / crystal taken from the glass dome). They showed up as a tiny floating tuft.
@export var removed_platforms: PackedStringArray = ["Ground5SupportPlatform", "Ground9RightWall", "Ground17ReturnBarrier", "Ground18", "Ground14SupportPlatform2", "KeyDoor"]
## Things standing on a platform (crates, pressure plates, orb holders, hunters) move along
## when their platform moves, so nothing floats or sinks into a platform.
@export var move_props_with_platforms := true
## Orb holders (F) work from every lane, not only from the back lane.
@export var orb_holders_any_lane := true
## Size of the orb in an orb holder, compared to its size next to you (1 = the same).
@export_range(0.1, 1.0, 0.05) var orb_size_in_holder := 1.0
## Platforms that stay hidden until the orb has been put into something once:
## name of one of the platform's original bodies -> path to the box or holder.
## After that they rise out of the water and stay, even when you take the orb back.
@export var appear_after_orb: Dictionary = {}
## How long a platform takes to rise up when it appears (seconds).
@export var appear_time := 0.9
## Sound when a platform appears (orb, pressure plate, first stone). Empty = no sound.
@export_file("*.wav", "*.ogg", "*.mp3") var appear_sound := "res://MyChanges/Sound/platform_appear.wav"
@export_range(-60.0, 6.0, 0.5) var appear_sound_db := -8.0
## Collision layers of the merged platforms (bits 1, 2, 3 = all three lanes).
@export_flags_2d_physics var all_lanes_mask := 7
## Draw order. The player is always drawn at 1024 or higher, the water at 500.
@export var art_z_index := 1000

@export_group("Water")
## Where the water line sits on a water platform: 0 = at the top, 1 = at the bottom.
@export_range(0.0, 1.0) var water_line := 0.45
@export_range(0.0, 1.0) var underwater_visibility := 0.35
@export var water_color := Color(0.085, 0.12, 0.17)

@export_group("Colours")
## Same brightness for every platform.
@export var tint := Color(1.0, 1.0, 1.0)
@export_range(0.0, 1.0) var fog := 0.0
@export var fog_color := Color(0.3, 0.34, 0.42)
## Soft moonlight on the top of every platform (0 = off).
@export_range(0.0, 1.0) var highlight := 0.35

const SHADER := preload("res://MyChanges/Platforms/platform.gdshader")

var _water_area := Rect2()
## One entry per merged platform:
## {copies: [{body, lane, rect, shapes}], lane, rect, in_water, body, collision, sprite, material, solid}
var _groups: Array[Dictionary] = []
## True once the level has loaded.
var _loaded := false
## Crates whose placement is restored after the player falls.
var _fall_reset_receivers: Array[Node2D] = []


func _ready() -> void:
	var level := get_node_or_null(level_path)
	if level == null:
		return
	_water_area = _find_water(level)
	var layer_manager := level.get_node_or_null("LayerManager")
	if layer_manager == null:
		return
	_start_floors_later(layer_manager)
	_add_new_platforms(layer_manager)
	for lane in layer_manager.get_children():
		var lane_number := _lane_number(String(lane.name))
		if lane_number == 0:
			continue
		for body in lane.get_children():
			_add(body, lane_number)
		# Platforms that are added later in the game.
		lane.child_entered_tree.connect(func(node: Node) -> void:
			_add.call_deferred(node, lane_number))
	if move_props_with_platforms:
		_move_props(level, layer_manager)
	# Falling in the water sends you back to the start: platforms that waited for the orb
	# hide again, so you have to put the orb in again.
	# Track the first crate (from the update); used by _on_fall_reset if it is ever reconnected.
	var first_crate := level.get_node_or_null("OrbCrate") as Node2D
	if first_crate != null:
		_fall_reset_receivers.append(first_crate)
	# Falling in the water no longer calls _on_fall_reset: MyChanges/Respawn reloads the
	# whole level then, which resets every platform anyway. (Running it as well crashed the
	# game: it waited a frame and woke up in the level that had just been unloaded.)
	_loaded = true


func _process(_delta: float) -> void:
	for group in _groups:
		_update(group, false)
	# Orb holders only take the orb from their own lane (the back lane). Platforms work in
	# every lane now, so the holders should too: F works from whatever lane you are in.
	if orb_holders_any_lane:
		var player := get_tree().get_first_node_in_group("Player")
		if player != null and "current_mask" in player:
			for holder in get_tree().get_nodes_in_group("OrbPlatforms"):
				if "current_layer" in holder:
					holder.set("current_layer", player.current_mask)
	# The orb keeps its size in a holder (the holders used to show it at half size).
	for holder in get_tree().get_nodes_in_group("OrbPlatforms"):
		if "stored_orb_scale" in holder:
			holder.set("stored_orb_scale", orb_size_in_holder)


## The merged platform is on while at least one of its original copies is switched on.
func _update(group: Dictionary, force: bool) -> void:
	var solid := false
	if not _is_removed(group) and _is_unlocked(group):
		for copy in group.copies:
			if _is_solid(copy.shapes):
				solid = true
				break
	if solid == group.solid and not force:
		return
	group.solid = solid
	group.sprite.visible = solid
	group.collision.set_deferred("disabled", not solid)
	# Platforms that appear while you play (orb, pressure plate) rise up and fade in.
	if solid and not force:
		_rise(group)



func _lane_number(lane_name: String) -> int:
	match lane_name:
		"Layer3": return 1
		"Layer2": return 2
		"Layer1": return 3
	return 0


func _find_water(level: Node) -> Rect2:
	var area := Rect2()
	var found := false
	for water_name in ["ColorRect", "ColorRect2", "ColorRect3", "ColorRect4"]:
		var water := level.get_node_or_null(NodePath(water_name)) as Control
		if water:
			var rect: Rect2 = water.get_global_transform() * Rect2(Vector2.ZERO, water.size)
			area = rect if not found else area.merge(rect)
			found = true
	return area


func _shapes(body: Node) -> Array[CollisionShape2D]:
	var shapes: Array[CollisionShape2D] = []
	for child in body.get_children():
		if child is CollisionShape2D and child.shape != null:
			shapes.append(child)
	return shapes


func _is_solid(shapes: Array) -> bool:
	for shape in shapes:
		if is_instance_valid(shape) and not shape.disabled:
			return true
	return false


## The solid area of a body in world space (all its collision shapes together).
func _solid_rect(shapes: Array[CollisionShape2D]) -> Rect2:
	var rect := Rect2()
	for i in shapes.size():
		var r: Rect2 = shapes[i].global_transform * shapes[i].shape.get_rect()
		rect = r if i == 0 else rect.merge(r)
	return rect


func _priority(lane_number: int) -> int:
	var index := lane_priority.find(lane_number)
	return index if index >= 0 else lane_priority.size()


## The merged platform this piece belongs to: the same platform in another lane
## (up to lane_merge_distance higher/lower), or a support right under it in the same lane.
func _find_group(lane_number: int, rect: Rect2) -> Dictionary:
	for group in _groups:
		for copy in group.copies:
			var other: Rect2 = copy.rect
			var overlap := minf(rect.end.x, other.end.x) - maxf(rect.position.x, other.position.x)
			if overlap < maxf(rect.size.x, other.size.x) * merge_overlap:
				continue
			var distance := absf(rect.position.y - other.position.y)
			var limit := 8.0 if copy.lane == lane_number else lane_merge_distance
			if distance <= limit:
				return group
	return {}


func _add(body: Node, lane_number: int) -> void:
	if not is_instance_valid(body) or not body is StaticBody2D or body is AnimatableBody2D:
		return
	# Layer colliders such as BlockTree are obstacles, not walkable platforms.
	# Turning their narrow collision shapes into island art creates a floating
	# platform above the obstacle at runtime.
	if body.is_in_group("LayerCollider"):
		return
	if body.has_meta("my_platform"):
		return
	for prefix in skip_names:
		if String(body.name).begins_with(prefix):
			return
	var shapes := _shapes(body)
	if shapes.is_empty():
		return
	var rect := _solid_rect(shapes)
	if rect.size.x > max_platform_width or rect.size.x < 8.0:
		return

	# Hide the grey placeholder boxes and the original lane collision.
	for child in body.get_children():
		if child is ColorRect:
			child.visible = false
	body.collision_layer = 0
	var center_x := rect.get_center().x
	var in_water := _water_area.has_area() \
			and center_x > _water_area.position.x and center_x < _water_area.end.x \
			and rect.position.y > _water_area.position.y - 60.0
	body.set_meta("my_platform", "water" if in_water else "floating")

	var copy := {"body": body, "lane": lane_number, "rect": rect, "shapes": shapes}
	var group := _find_group(lane_number, rect)
	if group.is_empty():
		group = _new_group(copy, in_water)
	else:
		group.copies.append(copy)
		# A copy from a preferred lane decides where the platform is.
		if _priority(lane_number) < _priority(group.lane):
			group.lane = lane_number
			group.rect = rect
			group.in_water = in_water
		_place(group)
	# While the level loads: just set the state. Later (a platform added by the orb holder):
	# it rises up with its sound like any platform that appears.
	_update(group, not _loaded)


func _new_group(copy: Dictionary, in_water: bool) -> Dictionary:
	var body := StaticBody2D.new()
	body.name = "MyPlatform"
	body.collision_layer = all_lanes_mask
	body.collision_mask = 0
	# Standing on a platform you can't step to the front lane (you would land inside it).
	body.add_to_group("LayerDownLocked")
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.one_way_collision = false
	body.add_child(collision)

	var sprite := Sprite2D.new()
	sprite.name = "MyPlatformArt"
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.z_as_relative = false
	sprite.z_index = art_z_index
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("fog", fog)
	material.set_shader_parameter("fog_color", fog_color)
	material.set_shader_parameter("water_color", water_color)
	material.set_shader_parameter("underwater_visibility", underwater_visibility)
	material.set_shader_parameter("highlight", highlight)
	sprite.material = material
	body.add_child(sprite)
	add_child(body)

	var group := {
		"copies": [copy], "lane": copy.lane, "rect": copy.rect, "in_water": in_water,
		"body": body, "collision": collision, "sprite": sprite, "material": material,
		"solid": true,
	}
	_groups.append(group)
	_place(group)
	return group


## Where a merged platform ends up: its preferred lane copy, or its place in moved_platforms.
func _final_rect(group: Dictionary) -> Rect2:
	var rect: Rect2 = group.rect
	for copy in group.copies:
		var body_name := String(copy.body.name) if is_instance_valid(copy.body) else ""
		if moved_platforms.has(body_name):
			var place: Variant = moved_platforms[body_name]
			if place is Rect2:
				rect = place
			else:
				rect.position = place
			break
	return rect


func _is_removed(group: Dictionary) -> bool:
	for copy in group.copies:
		if is_instance_valid(copy.body) and removed_platforms.has(String(copy.body.name)):
			return true
	return false


## Crates, pressure plates, orb holders and hunters that stood on one of the original lane
## copies move by as much as that platform moved.
func _move_props(level: Node, layer_manager: Node) -> void:
	var props: Array[Node2D] = []
	for node in level.get_children():
		if node.is_in_group("OrbCrates"):
			props.append(node)
	for lane in layer_manager.get_children():
		for node in lane.get_children():
			if not node is Node2D or node.has_meta("my_platform") or node is AnimatableBody2D:
				continue
			# Floors and walls stay; orb holders (also static bodies) are props.
			if node is StaticBody2D and not node.is_in_group("OrbPlatforms"):
				continue
			props.append(node)
	for prop in props:
		var prop_lane := _lane_number(String(prop.get_parent().name))
		if prop.is_in_group("OrbCrates"):
			prop_lane = int(prop.get("current_layer"))
		var best := {}
		var best_group := {}
		for group in _groups:
			for copy in group.copies:
				var rect: Rect2 = copy.rect
				var p := prop.global_position
				if p.x < rect.position.x - 4.0 or p.x > rect.end.x + 4.0:
					continue
				if p.y < rect.position.y - 40.0 or p.y > rect.position.y + 8.0:
					continue
				# Prefer the copy in the prop's own lane.
				if best.is_empty() or (copy.lane == prop_lane and best.lane != prop_lane):
					best = copy
					best_group = group
		if best.is_empty():
			continue
		var target := _final_rect(best_group)
		var shift: Vector2 = target.position - (best.rect as Rect2).position
		if shift.length() < 0.5:
			continue
		prop.global_position += shift
		if "_layer_rest_y" in prop:
			prop.set("_layer_rest_y", float(prop.get("_layer_rest_y")) + shift.y)


## Puts the collision and the picture of a merged platform on its rect.
func _place(group: Dictionary) -> void:
	var rect := _final_rect(group)
	var in_water: bool = group.in_water
	var body: StaticBody2D = group.body
	body.global_position = rect.get_center()
	(group.collision.shape as RectangleShape2D).size = rect.size

	var texture := water_texture if in_water else floating_texture
	var surface := water_surface if in_water else floating_surface
	var body_width := water_body_width if in_water else floating_body_width
	var width_scale := rect.size.x * overhang / body_width
	var reference_scale := reference_width * overhang / body_width
	var height_scale := sqrt(width_scale * reference_scale)

	var sprite: Sprite2D = group.sprite
	sprite.texture = texture
	sprite.offset = -surface
	# The grass roots sink 2 px into the top so you stand on the grass, not above it.
	var top := Vector2(rect.get_center().x, rect.position.y + 2.0)
	sprite.global_transform = Transform2D(0.0, Vector2(width_scale, height_scale), 0.0, top)

	var material: ShaderMaterial = group.material
	material.set_shader_parameter("surface_y", rect.position.y)
	material.set_shader_parameter("in_water", in_water)
	material.set_shader_parameter("water_y", rect.position.y + water_line * water_body_height * height_scale)


## False while the platform waits for the orb (see appear_after_orb). Once the orb has been
## in that box or holder, the platform is unlocked for good.
func _is_unlocked(group: Dictionary) -> bool:
	if group.get("unlocked", false):
		return true
	for copy in group.copies:
		if not is_instance_valid(copy.body):
			continue
		var body_name := String(copy.body.name)
		if not appear_after_orb.has(body_name):
			continue
		var receiver := get_node_or_null(appear_after_orb[body_name])
		if receiver != null and receiver.get("placed_orb") != null:
			group["unlocked"] = true
			return true
		return false
	group["unlocked"] = true  # no condition
	return true


## The platform rises 24 px out of the water / mist and fades in.
func _rise(group: Dictionary) -> void:
	var sprite: Sprite2D = group.sprite
	var tween := sprite.create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var end_offset := sprite.offset
	if sprite.has_meta("rise_offset"):
		end_offset = sprite.get_meta("rise_offset")
	else:
		sprite.set_meta("rise_offset", end_offset)
	# offset is in picture pixels; convert 24 world px with the sprite's vertical scale
	sprite.offset = end_offset + Vector2(0, 24.0 / maxf(sprite.global_scale.y, 0.01))
	sprite.self_modulate.a = 0.0
	tween.tween_property(sprite, "offset", end_offset, appear_time)
	tween.tween_property(sprite, "self_modulate:a", 1.0, appear_time * 0.7)
	_play_appear_sound(group)


## Plays the appear sound from where the platform is.
func _play_appear_sound(group: Dictionary) -> void:
	if appear_sound.is_empty() or not ResourceLoader.exists(appear_sound):
		return
	var body: Node2D = group.body
	var voice := body.get_node_or_null("AppearSound") as AudioStreamPlayer2D
	if voice == null:
		voice = AudioStreamPlayer2D.new()
		voice.name = "AppearSound"
		voice.stream = load(appear_sound)
		voice.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		voice.max_distance = 2500.0
		voice.attenuation = 0.8
		body.add_child(voice)
	voice.volume_db = appear_sound_db
	voice.pitch_scale = randf_range(0.96, 1.04)
	voice.play()


func _on_fall_reset(body: Node) -> void:
	if not body.is_in_group("Player"):
		return
	# Preserve each box's current placement before the player respawns and recalls the orb.
	var fall_snapshots: Dictionary = {}
	for receiver in _fall_reset_receivers:
		if is_instance_valid(receiver):
			fall_snapshots[receiver] = {
				"position": receiver.global_position,
				"layer": int(receiver.get("current_layer")) if "current_layer" in receiver else 0,
			}
	# The respawn happens a frame later and takes the orb back out of the box: wait for it.
	await get_tree().process_frame
	await get_tree().process_frame
	# Restore the captured placement and physics state after the orb has been recalled.
	for receiver in fall_snapshots:
		if is_instance_valid(receiver):
			var fall_state: Dictionary = fall_snapshots[receiver]
			var position: Vector2 = fall_state.position
			var layer: int = int(fall_state.layer)
			if receiver.has_method("restore_after_fall"):
				receiver.call("restore_after_fall", position, layer)
			else:
				receiver.global_position = position
				if receiver is RigidBody2D:
					receiver.linear_velocity = Vector2.ZERO
					PhysicsServer2D.body_set_state(receiver.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, receiver.global_transform)
				if "_layer_rest_y" in receiver:
					receiver.set("_layer_rest_y", position.y)
	for group in _groups:
		for copy in group.copies:
			if is_instance_valid(copy.body) and appear_after_orb.has(String(copy.body.name)):
				group["unlocked"] = false
				_update(group, true)
				break


## See floor_starts: the floor gets narrower from the left, its right end stays put.
func _start_floors_later(layer_manager: Node) -> void:
	for path in floor_starts:
		var floor_body := layer_manager.get_node_or_null(NodePath(path)) as Node2D
		var shape := floor_body.get_node_or_null("CollisionShape2D") as CollisionShape2D if floor_body else null
		if shape == null or not (shape.shape is RectangleShape2D):
			push_warning("platforms: no floor at %s" % path)
			continue
		var new_left := float(floor_starts[path])
		var rect := _shape_rect(shape)
		if new_left <= rect.position.x or new_left >= rect.end.x:
			continue
		floor_body.scale.x *= (rect.end.x - new_left) / rect.size.x
		floor_body.global_position.x += new_left - _shape_rect(shape).position.x


## See added_platforms.
func _add_new_platforms(layer_manager: Node) -> void:
	var lane := layer_manager.get_node_or_null("Layer2")
	if lane == null:
		return
	for i in added_platforms.size():
		var top: Rect2 = added_platforms[i]
		var body := StaticBody2D.new()
		body.name = "AddedPlatform%d" % (i + 1)
		body.collision_layer = 2
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = top.size
		shape.shape = box
		body.add_child(shape)
		lane.add_child(body)
		body.global_position = top.get_center()


func _shape_rect(shape: CollisionShape2D) -> Rect2:
	var size := (shape.shape as RectangleShape2D).size * shape.global_scale.abs()
	return Rect2(shape.global_position - size * 0.5, size)
