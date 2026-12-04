extends Node2D
## MyChanges/Chase: one of the seven tall men.
##
## Watching: he stands facing you (your front picture), very tall and very still, only
## breathing. When the key is taken he turns (the front picture fades into the side view) and
## runs after you, through everything, faster when he has fallen far behind. Reaching you he
## attacks (your attack pictures) and `caught` is sent.
## Frames: frames/ (made by Tools/make_man_frames.gd from your pictures in source/).

signal caught

const FRAMES := "res://MyChanges/Chase/frames/"
const ANIMS := {"stand": [5.0, true], "run": [12.0, true], "attack": [16.0, false]}

enum State { WATCH, TURN, CHASE, CATCH, STOP }

## How tall he is standing (px). She is 56.
@export var height := 380.0
@export var speed := 205.0
## Farther behind you than `far`, he runs at catch_up_speed so the chase stays close.
@export var catch_up_speed := 290.0
@export var far := 650.0
## He catches you this close (px, left/right).
@export var reach := 44.0
## Darker = further back in the fog.
@export var shade := 0.85

var state := State.WATCH
var _player: Node2D
var _frames := {}
var _front: Sprite2D
var _body: Sprite2D
var _anim := "run"
var _frame := 0
var _frame_time := 0.0
var _side_scale := 1.0
var _time := 0.0
var _delay := 0.0
var _speed := 0.0
var _caught_sent := false


func _ready() -> void:
	_time = randf() * 10.0
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FRAMES + "frames.json"))
	for anim in ANIMS:
		var list: Array = []
		var lean := 0.0
		for f in info[anim]:
			lean += float(f.head[0]) - float(f.size[0]) * 0.5
		lean /= maxf(1.0, info[anim].size())
		for f in info[anim]:
			list.append({
				"texture": load(FRAMES + String(f.file)),
				# Lined up by the head (so it does not jump between frames) and the row's ground.
				"anchor": Vector2(float(f.head[0]) - lean, float(f.ground)),
			})
		_frames[anim] = list
	var front_info: Dictionary = info["front"][0]
	_front = Sprite2D.new()
	_front.texture = load(FRAMES + String(front_info.file))
	_front.centered = false
	var front_scale := height / float(front_info.size[1])
	_front.scale = Vector2.ONE * front_scale
	_front.position = Vector2(-float(front_info.size[0]) * 0.5, -float(front_info.size[1])) * front_scale
	add_child(_front)
	_side_scale = height / float(info["stand"][0].size[1])
	_body = Sprite2D.new()
	_body.centered = false
	_body.visible = false
	add_child(_body)
	z_as_relative = false
	z_index = 1500  # behind you while they watch
	modulate = Color(shade, shade, shade * 1.04)


func start_chase(delay: float) -> void:
	if state != State.WATCH:
		return
	_delay = delay
	state = State.TURN


func stop() -> void:
	if state != State.CATCH:
		state = State.STOP


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	match state:
		State.WATCH:
			# Very still, only breathing.
			_front.scale.y = _front.scale.x * (1.0 + sin(_time * 1.1) * 0.006)
			_front.position.y = -_front.texture.get_height() * _front.scale.y
		State.TURN:
			_delay -= delta
			if _delay <= 0.0:
				z_index = 2600  # running, he is right behind you
				_body.visible = true
				_body.modulate.a = 0.0
				_play("run")
				var t := create_tween().set_parallel(true)
				t.tween_property(_front, "modulate:a", 0.0, 0.3)
				t.tween_property(_body, "modulate:a", 1.0, 0.3)
				state = State.CHASE
		State.CHASE:
			if not is_instance_valid(_player):
				return
			var dx := _player.global_position.x - global_position.x
			var target := catch_up_speed if dx > far else speed
			_speed = move_toward(_speed, target, 500.0 * delta)
			global_position.x += _speed * delta * signf(dx if dx != 0.0 else 1.0)
			if absf(_player.global_position.x - global_position.x) <= reach:
				state = State.CATCH
				_play("attack")
		State.CATCH:
			if _frame >= 3 and not _caught_sent:
				_caught_sent = true
				caught.emit()
	if _body.visible:
		_animate(delta)


func _play(anim: String) -> void:
	_anim = anim
	_frame = 0
	_frame_time = 0.0
	_show()


func _animate(delta: float) -> void:
	if state == State.STOP:
		return
	var setting: Array = ANIMS[_anim]
	var fps: float = setting[0]
	if _anim == "run":
		fps *= clampf(_speed / speed, 0.4, 1.4)
	_frame_time += delta * fps
	var count: int = _frames[_anim].size()
	while _frame_time >= 1.0:
		_frame_time -= 1.0
		if _frame + 1 < count:
			_frame += 1
		elif setting[1]:
			_frame = 0
		else:
			_frame_time = 0.0
			break
	_show()


func _show() -> void:
	var f: Dictionary = _frames[_anim][_frame]
	_body.texture = f.texture
	_body.scale = Vector2.ONE * _side_scale
	_body.position = -Vector2(f.anchor) * _side_scale
