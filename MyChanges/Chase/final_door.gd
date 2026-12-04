extends StaticBody2D
## MyChanges/Chase: the last door (your design, frames/door_*.png from source/final_door_sheet.webp,
## cut by Tools/make_door_frames.gd).
##
## Closed it blocks every lane. Once the chase key is taken and she comes close, it swings open.
## When she reaches the doorway she walks into the dark and is gone, and the whole screen slowly
## goes black. That is the end of the game (no "THE END" wipe).

signal entered

const FRAMES := "res://MyChanges/Chase/frames/"
const OPEN_SOUND := preload("res://MyChanges/Sound/creepy_groan_1.wav")

## How tall the door is standing (px). She is 56.
@export var height := 180.0
## She opens it from this far away (px), so she does not wait in front of it with them behind her.
@export var open_radius := 240.0
@export var open_time := 0.9
## Walking into the dark, then the screen going black (s).
@export var walk_in_time := 1.2
@export var fade_out_time := 1.4
@export var black_time := 4.0
## Floor top of the back lane: the doorway is there.
@export var floor_back := 488.0

var key_source: Node

var _frames: Array[Texture2D] = []
var _sprite: Sprite2D
var _shape: CollisionShape2D
var _key := false
var _opening := false
var _open := false
var _frame_time := 0.0
var _done := false
var _sound: AudioStreamPlayer2D


func _ready() -> void:
	collision_layer = 7
	collision_mask = 0
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FRAMES + "door.json"))
	for i in int(info.count):
		_frames.append(load(FRAMES + "door_%d.png" % i))
	var scale_factor := height / float(info.door_height)
	_sprite = Sprite2D.new()
	_sprite.texture = _frames[0]
	_sprite.centered = false
	_sprite.scale = Vector2.ONE * scale_factor
	_sprite.position = -Vector2(float(info.foot[0]), float(info.foot[1])) * scale_factor
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_sprite)
	z_as_relative = false
	z_index = 1450
	# Solid down to the front lane too, so no lane can walk past it.
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(70.0, 204.0)
	_shape.shape = rect
	_shape.position = Vector2(0.0, -30.0)
	add_child(_shape)
	_sound = AudioStreamPlayer2D.new()
	_sound.stream = OPEN_SOUND
	_sound.pitch_scale = 0.7
	add_child(_sound)
	if key_source and key_source.has_signal("key_collected"):
		key_source.connect("key_collected", func() -> void: _key = true)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("Player") as Node2D
	if player == null:
		return
	var dx := player.global_position.x - global_position.x
	if _key and not _opening and not _open and absf(dx) < open_radius:
		_opening = true
		_shape.set_deferred("disabled", true)
		_sound.play()
	if _opening:
		_frame_time += delta * float(_frames.size() - 1) / open_time
		var f := mini(int(_frame_time), _frames.size() - 1)
		_sprite.texture = _frames[f]
		if f == _frames.size() - 1:
			_opening = false
			_open = true
	# In the doorway (from either side, any lane).
	if (_open or _opening) and not _done and absf(dx) < 18.0:
		_done = true
		entered.emit()
		_walk_into_the_dark(player)


func _walk_into_the_dark(player: Node2D) -> void:
	# She is ours now: no more running, falling or getting hurt.
	var autoplay := get_tree().root.find_child("Autoplay", true, false)
	if autoplay and autoplay.get("active"):
		autoplay.call("_set_active", false)
	player.set_physics_process(false)
	player.set("velocity", Vector2.ZERO)
	var sprite := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite:
		sprite.flip_h = false
	if player.has_method("_play_animation"):
		player.call("_play_animation", &"Walking")
	var shadows := get_tree().root.find_child("GlowAndShadows", true, false)
	var shadow: Node2D = shadows.get("_player_shadow") if shadows else null

	# Into the doorway: to its middle and a little deeper (up to the back lane), smaller as she
	# goes in, then the dark takes her.
	var feet := player.global_position.y
	var shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape and shape.shape:
		feet = player.global_position.y + shape.position.y + shape.shape.get_rect().end.y * absf(shape.scale.y)
	var target := Vector2(global_position.x + 6.0, player.global_position.y - (feet - floor_back) - 6.0)
	var walk := create_tween().set_parallel(true)
	walk.tween_property(player, "global_position", target, walk_in_time).set_trans(Tween.TRANS_SINE)
	walk.tween_property(player, "scale", player.scale * 0.88, walk_in_time)
	walk.tween_property(player, "modulate", Color(0.05, 0.05, 0.07, 1.0), walk_in_time)
	if shadow:
		walk.tween_property(shadow, "modulate:a", 0.0, walk_in_time * 0.6)
	walk.chain().tween_property(player, "modulate:a", 0.0, fade_out_time)
	await walk.finished
	player.visible = false
	if shadow:
		shadow.visible = false

	# Then everything slowly goes black, and quiet. Under the pause menu (128), so Esc still
	# works from the black screen; it is part of the level, so it goes when the level does.
	var layer := CanvasLayer.new()
	layer.layer = 127
	get_tree().current_scene.add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	var master := AudioServer.get_bus_index("Master")
	var start_db := AudioServer.get_bus_volume_db(master)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(black, "color:a", 1.0, black_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(master, v), start_db, -60.0, black_time)
	# The sound comes back when the level is left (menu, restart).
	layer.tree_exiting.connect(func() -> void: AudioServer.set_bus_volume_db(master, start_db))
