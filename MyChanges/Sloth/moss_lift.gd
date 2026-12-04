extends AnimatableBody2D
## MyChanges/Sloth: a lift of slothful moss (it wears one of your stair-step pictures).
##
## It only carries the idle: while you stand still on it (or a crate rests on it) it slowly
## rises up to `rise_height`. Move, and it sinks back down. A crate on it keeps it up for
## good, because a crate never moves by itself.

const STEP_ART := "res://MyChanges/Platforms/art/"

@export var width := 96.0
@export var thickness := 18.0
## How high it rises above where it rests (px).
@export var rise_height := 128.0
@export var rise_speed := 44.0
@export var sink_speed := 70.0
## Moss is slow: it waits this long before it starts to sink again (s).
@export var sink_delay := 0.9
## Which of your stair-step pictures it wears (MyChanges/Platforms/art).
@export var art_file := "step_1.png"
## Its colour when it rests, and the pale light it gives off while it carries you up.
@export var rest_tint := Color(1.0, 1.0, 1.0)
@export var glow_tint := Color(1.25, 1.35, 1.5)

var _rest_y := 0.0
var _sensor: Area2D
var _art: Sprite2D
var _glow := 0.0
var _unweighed_time := 0.0
var _player: CharacterBody2D


func _ready() -> void:
	add_to_group("MossLifts")
	add_to_group("LayerDownLocked")
	collision_layer = 7
	collision_mask = 0
	sync_to_physics = true
	_rest_y = global_position.y
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, thickness)
	shape.shape = rect
	shape.position = Vector2(0.0, thickness * 0.5)
	add_child(shape)

	# Who is resting on it: a thin strip just above its top.
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 7
	_sensor.monitorable = false
	var sensor_shape := CollisionShape2D.new()
	var sensor_rect := RectangleShape2D.new()
	sensor_rect.size = Vector2(width - 6.0, 10.0)
	sensor_shape.shape = sensor_rect
	sensor_shape.position = Vector2(0.0, -5.0)
	_sensor.add_child(sensor_shape)
	add_child(_sensor)

	# Your stair-step picture, as wide as the lift, its walkable top on the lift's top.
	_art = Sprite2D.new()
	_art.texture = load(STEP_ART + art_file)
	_art.centered = false
	var info: Variant = _art_info()
	var art_width := float(info.size[0]) if info else float(_art.texture.get_width())
	var art_top := float(info.top) + 7.0 if info else 9.0
	_art.offset = -Vector2(art_width * 0.5, art_top)
	var s := width * 1.05 / art_width
	_art.scale = Vector2(s, s)
	_art.position = Vector2(0.0, 2.0)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.modulate = rest_tint
	add_child(_art)
	z_as_relative = false
	z_index = 1000
	_player = get_tree().get_first_node_in_group("Player") as CharacterBody2D


func _physics_process(delta: float) -> void:
	var weighed := _is_weighed_down()
	var top := _rest_y - rise_height
	_unweighed_time = 0.0 if weighed else _unweighed_time + delta
	if weighed:
		global_position.y = move_toward(global_position.y, top, rise_speed * delta)
	elif _unweighed_time >= sink_delay:
		global_position.y = move_toward(global_position.y, _rest_y, sink_speed * delta)
	var moving := weighed and global_position.y > top + 0.1
	_glow = move_toward(_glow, 1.0 if moving else 0.0, delta * 2.5)
	_art.modulate = rest_tint.lerp(glow_tint, _glow * 0.6)


func _is_weighed_down() -> bool:
	for body in _sensor.get_overlapping_bodies():
		if body.is_in_group("OrbCrates"):
			return true
		if body == _player and _player_is_still():
			return true
	return false


func _player_is_still() -> bool:
	if not _player.is_on_floor():
		return false
	if absf(Input.get_axis("left", "right")) > 0.1:
		return false
	return absf(_player.velocity.x - _player.get_platform_velocity().x) < 12.0


## The picture's size and walkable top, from MyChanges/Platforms/art/art.json.
func _art_info() -> Variant:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(STEP_ART + "art.json"))
	if data is Dictionary:
		for info in data.get("steps", []):
			if info.file == art_file:
				return info
	return null
