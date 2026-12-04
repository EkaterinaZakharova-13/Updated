extends Node2D
## MyChanges: the grabbing tree that guards the dash lesson (it replaced the first thorn bush).
##
## Plays grabbing_tree_sheet.png (your 8 frames, arms out -> hands curl, made by make_sheet.gd) back and forth, with
## pauses at both ends. On top of that it sways and breathes a little, grabs faster when you
## are close, shakes when you push into it, and flinches back when you dash through it.
## The node's origin is where the trunk meets the ground.
##
## tutorial.gd sets `rustle`, `part` and `near` every frame.
##
## It also talks: your recording (MyChanges/Sound/tree_voice.wav) plays on a loop from the tree.
## It is loudest right by the tree and fades away as you walk on, until it is gone.

const SHEET := "res://MyChanges/Tutorial/GrabbingTree/grabbing_tree_sheet.png"
const LAYOUT := "res://MyChanges/Tutorial/GrabbingTree/grabbing_tree_sheet.json"

## Height of the tree in the world (the old thorn bush was about 300).
@export var height := 300.0
@export var frame_time := 0.085
@export var eye_color := Color(1.0, 0.72, 0.38)

@export_group("Voice")
@export_file("*.wav", "*.ogg", "*.mp3") var voice_file := "res://MyChanges/Sound/tree_voice.wav"
## How loud the voice is right by the tree.
@export_range(-60.0, 6.0, 0.5) var voice_db := -6.0
## Full volume while you are this close to the tree (px).
@export var voice_full_distance := 200.0
## Silent from this far away (px).
@export var voice_silent_distance := 1100.0

## 0..1: you are pushing into it.
var rustle := 0.0
## 0..1: you are dashing through it.
var part := 0.0
## 0..1: how close you are.
var near := 0.0

var _sprite: Sprite2D
var _glow: Sprite2D
var _body: Node2D
var _time := 0.0
## Position in the back-and-forth loop: frames 0..7 then 6..1.
var _step := 0
var _wait := 0.0
var _voice: AudioStreamPlayer2D
var _player: Node2D
## From grabbing_tree_sheet.json: the sheet layout, where the trunk stands (0..1 from the left)
## and where the eye is (0..1) in a frame.
var COLUMNS := 4
var ROWS := 2
var FRAME_COUNT := 8
var TRUNK_X := 0.63
var EYE_POS := Vector2(0.33, 0.34)


func _ready() -> void:
	var layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	if layout is Dictionary:
		COLUMNS = int(layout.columns)
		ROWS = int(layout.rows)
		FRAME_COUNT = int(layout.frames)
		TRUNK_X = float(layout.trunk_x)
		EYE_POS = Vector2(float(layout.eye[0]), float(layout.eye[1]))
	_body = Node2D.new()
	add_child(_body)
	_sprite = Sprite2D.new()
	_sprite.texture = load(SHEET)
	_sprite.hframes = COLUMNS
	_sprite.vframes = ROWS
	_sprite.centered = false
	_body.add_child(_sprite)
	var frame_size := _sprite.texture.get_size() / Vector2(COLUMNS, ROWS)
	_sprite.position = Vector2(-TRUNK_X * frame_size.x, -frame_size.y)
	_body.scale = Vector2.ONE * height / frame_size.y

	# A soft amber glow over the eye.
	_glow = Sprite2D.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.25, Color(1, 1, 1, 0.45))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	_glow.texture = texture
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = glow_material
	_glow.scale = Vector2(1.6, 1.1)
	_glow.position = _sprite.position + EYE_POS * frame_size
	_body.add_child(_glow)
	_wait = randf_range(0.3, 0.8)
	_show_frame()


func _process(delta: float) -> void:
	_time += delta
	_animate(delta)
	_update_voice()
	# Sway from the roots, a slow breath, a shake when pushed, and a flinch when dashed through.
	var sway := sin(_time * 0.8) * 0.02 + sin(_time * 1.9 + 1.3) * 0.006
	var shake := sin(_time * 40.0) * rustle * 0.025
	_body.skew = sway + shake + part * 0.22
	_body.rotation = sin(_time * 0.55) * 0.008 + part * 0.06
	var breath := sin(_time * 1.4) * 0.01
	var base_scale := height / (_sprite.texture.get_size().y / ROWS)
	_body.scale = Vector2(base_scale * (1.0 - breath * 0.5 - part * 0.06), base_scale * (1.0 + breath))
	_body.position.x = sin(_time * 37.0) * rustle * 2.0
	# The eye glows brighter when you come close.
	var pulse := 0.75 + 0.25 * sin(_time * 2.3)
	_glow.modulate = Color(eye_color, (0.22 + near * 0.35) * pulse)


## Back and forth through the frames: pause with the arms out, reach, curl the hands,
## hold, and open again. It grabs faster when you are close.
func _animate(delta: float) -> void:
	var speed := 1.0 + near * 0.8
	_wait -= delta * speed
	if _wait > 0.0:
		return
	_step = (_step + 1) % (FRAME_COUNT * 2 - 2)
	var frame := _current_frame()
	if frame == 0:
		_wait = randf_range(0.7, 1.4) * (1.0 - near * 0.6)  # arms out, waiting
	elif frame == FRAME_COUNT - 1:
		_wait = randf_range(0.35, 0.6)  # hands closed: hold the grab
	elif frame == 3:
		_wait = frame_time * 2.0  # arms at their widest, just before the hands curl
	else:
		_wait = frame_time
	_show_frame()


func _current_frame() -> int:
	return _step if _step < FRAME_COUNT else FRAME_COUNT * 2 - 2 - _step


func _show_frame() -> void:
	_sprite.frame = _current_frame()


## The tree's voice: loud beside it, quieter as you walk away, then nothing.
func _update_voice() -> void:
	if _voice == null:
		if not ResourceLoader.exists(voice_file):
			return
		_voice = AudioStreamPlayer2D.new()
		_voice.stream = load(voice_file)
		# Panned around the tree, but the fading with distance is done here.
		_voice.max_distance = 100000.0
		_voice.attenuation = 1.0
		_voice.bus = "Ambience" if AudioServer.get_bus_index("Ambience") != -1 else "Master"
		_voice.finished.connect(_voice.play)  # it never stops talking
		add_child(_voice)
		_voice.position = Vector2(0.0, -height * 0.6)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
		if _player == null:
			return
	var distance := absf(_player.global_position.x - global_position.x)
	var loudness := 1.0 - smoothstep(voice_full_distance, voice_silent_distance, distance)
	if loudness <= 0.001:
		_voice.stream_paused = true
		return
	_voice.volume_db = voice_db + linear_to_db(loudness)
	_voice.stream_paused = false  # back where it stopped
	if not _voice.playing:
		_voice.play()
