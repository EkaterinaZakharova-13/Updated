extends CanvasLayer
## MyChanges/Autoplay: press P to fast-forward through the level (for testing).
##
## While it is on, the game runs 3 times faster and the character walks forward by itself in
## its lane, following the ground. Nothing stops it (it glides through walls, gates, monsters
## and over water and pits) and nothing hurts it. Hold left to walk back instead.
## Press P again to stop right where you are and play normally from there.
## Press F9 to jump straight to the chase (just past the Hollow's last door), to test it.
## The team's player.gd is not changed: while autoplay is on its movement is switched off.

@export var key := KEY_P
## Testing: F9 jumps straight to the start of the chase (MyChanges/Chase).
@export var chase_key := KEY_F9
@export var chase_x := 9050.0
@export var speed_scale := 3.0
## Walking speed (px a second, before the speed-up). The player's own top speed is 220.
@export var walk_speed := 260.0
## How high a step up it climbs onto (px); anything higher it walks straight through.
@export var step_up := 120.0

var active := false
var _player: CharacterBody2D
var _label: Label
var _feet := 40.0       # from the player's origin down to its feet
var _ground_y := INF    # where the feet should be


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS  # so the speed is put back while the game is paused
	_label = Label.new()
	_label.text = "AUTOPLAY  x3    [P] stop    [left] walk back"
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 6)
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = 14.0
	_label.visible = false
	add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	var press := event as InputEventKey
	if press and press.pressed and not press.echo and (press.physical_keycode == key or press.keycode == key):
		get_viewport().set_input_as_handled()
		_set_active(not active)
	elif press and press.pressed and not press.echo and (press.physical_keycode == chase_key or press.keycode == chase_key):
		get_viewport().set_input_as_handled()
		_jump_to_chase()


## Testing: put her just past the Hollow's last door, where the chase begins.
func _jump_to_chase() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	if _player == null:
		return
	if active:
		_set_active(false)
	var shape := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape and shape.shape:
		_feet = shape.position.y + shape.shape.get_rect().end.y * absf(shape.scale.y)
	var floor_y := _find_ground(chase_x)
	if floor_y == INF:
		floor_y = 520.0
	_player.global_position = Vector2(chase_x, floor_y - _feet - 2.0)
	_player.velocity = Vector2.ZERO
	var camera := _player.get_viewport().get_camera_2d()
	if camera:
		camera.reset_smoothing()


func _set_active(on: bool) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	if _player == null:
		return
	active = on
	_label.visible = on
	Engine.time_scale = speed_scale if on else 1.0
	_player.set_physics_process(not on)
	if on:
		var shape := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape and shape.shape:
			_feet = shape.position.y + shape.shape.get_rect().end.y * absf(shape.scale.y)
		_ground_y = _player.global_position.y + _feet
		_player.velocity = Vector2.ZERO
	else:
		_player.set("dash_duration_remaining", 0.0)
		_player.velocity = Vector2.ZERO
		_player.call("_play_animation", &"Walking-To-Idle")


func _physics_process(delta: float) -> void:
	if not active:
		return
	if get_tree().paused:
		Engine.time_scale = 1.0
		return
	Engine.time_scale = speed_scale
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		# The level was reloaded (you died or restarted): start over with the new player.
		active = false
		_set_active(true)
		return
	var direction := -1.0 if Input.is_action_pressed("left") else 1.0
	var x := _player.global_position.x + direction * walk_speed * delta
	var floor_y := _find_ground(x)
	if floor_y < INF:
		_ground_y = move_toward(_ground_y, floor_y, 900.0 * delta)
	_player.global_position = Vector2(x, _ground_y - _feet)
	_player.set("dash_duration_remaining", 1.0)  # nothing can hurt you
	_player.set("last_direction", int(direction))
	var sprite := _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite:
		sprite.flip_h = direction < 0.0
	_player.call("_play_animation", &"Walking")
	_player.call("_update_z_index")


## The top of the ground under x in the player's lane (INF over water or a pit).
func _find_ground(x: float) -> float:
	var space := _player.get_world_2d().direct_space_state
	var from := Vector2(x, _ground_y - step_up)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 900.0), _player.collision_mask)
	var exclude: Array[RID] = [_player.get_rid()]
	for i in 8:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return INF
		var body := hit.collider as Object
		var script := body.get_script() as Script if body else null
		var is_slammer := script != null and script.resource_path.ends_with("box_slammer.gd")
		if body is StaticBody2D or (body is AnimatableBody2D and not is_slammer):
			return float(hit.position.y)
		exclude.append(hit.rid)
	return INF


func _exit_tree() -> void:
	Engine.time_scale = 1.0
