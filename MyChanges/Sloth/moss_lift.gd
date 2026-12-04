extends AnimatableBody2D
## MyChanges/Sloth: a lift of slothful moss.
##
## It only carries the idle: while you stand still on it (or a crate rests on it) it slowly
## rises up to `rise_height`. Move, and it sinks back down. A crate on it keeps it up for
## good, because a crate never moves by itself.

const ISLAND := preload("res://MyChanges/Platforms/floating_island.png")
const ISLAND_SURFACE := Vector2(248, 86)
const ISLAND_BODY_WIDTH := 197.0

@export var width := 96.0
@export var thickness := 18.0
## How high it rises above where it rests (px).
@export var rise_height := 128.0
@export var rise_speed := 44.0
@export var sink_speed := 70.0
## Moss is slow: it waits this long before it starts to sink again (s).
@export var sink_delay := 0.9
@export var moss_tint := Color(0.66, 0.9, 0.6)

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

	_art = Sprite2D.new()
	_art.texture = ISLAND
	_art.centered = false
	_art.offset = -ISLAND_SURFACE
	var sx := width * 1.05 / ISLAND_BODY_WIDTH
	_art.scale = Vector2(sx, sqrt(sx * 80.0 / ISLAND_BODY_WIDTH))
	_art.position = Vector2(0.0, 2.0)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.modulate = moss_tint
	add_child(_art)
	# Hanging moss strands.
	for i in 5:
		var strand := Line2D.new()
		var x := lerpf(-width * 0.38, width * 0.38, i / 4.0)
		var length := 14.0 + 10.0 * fmod(i * 0.618, 1.0) + 6.0 * (i % 2)
		strand.points = PackedVector2Array([Vector2(x, 8.0), Vector2(x + 2.0, 8.0 + length * 0.5), Vector2(x - 1.0, 8.0 + length)])
		strand.width = 2.0
		strand.default_color = Color(0.42, 0.6, 0.38, 0.85)
		strand.begin_cap_mode = Line2D.LINE_CAP_ROUND
		strand.end_cap_mode = Line2D.LINE_CAP_ROUND
		add_child(strand)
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
	_art.modulate = moss_tint.lerp(Color(0.85, 1.0, 0.75), _glow * 0.6)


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
