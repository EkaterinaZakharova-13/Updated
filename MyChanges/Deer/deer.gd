extends Node2D
## MyChanges/Deer: the black deer standing between the watching trees.
##
## It stands still, head up, gazing at the moon. When you walk past right in front of it, it
## suddenly turns its head down and stares straight at you, and keeps following you with its
## stare while you are still close. When you have walked away it slowly turns back to the sky. Your 7 pictures (frames/deer_0..6.png: sky -> you) are
## cross-faded into each other so the head turns smoothly.
## The node's origin is where its hooves touch the ground.

const FRAME_COUNT := 7
const FRAME_DIR := "res://MyChanges/Deer/frames/deer_%d.png"
## Where the hooves are in a frame (0..1 from the top-left).
const HOOVES := Vector2(0.5, 0.985)

## How tall the deer is in the world (horns to hooves, px).
@export var height := 360.0
## It turns to look at you when you are level with it (this close, px)...
@export var notice_distance := 70.0
## ...and turns back to the sky when you are this far away.
@export var forget_distance := 700.0
## Seconds per head position when turning to you, and when turning back.
@export var turn_time := 0.15
@export var turn_back_time := 0.4
## Faded a little into the mist, like the trees behind it.
@export var tint := Color(0.82, 0.85, 0.94)

var _frames: Array[Texture2D] = []
var _back: Sprite2D
var _front: Sprite2D
var _shown := 0.0        # head position now (0 = sky, 6 = you), in between while turning
var _target := 0.0
var _watching := false
var _time := 0.0
var _player: Node2D


func _ready() -> void:
	for i in FRAME_COUNT:
		_frames.append(load(FRAME_DIR % i))
	var size := _frames[0].get_size()
	var frame_scale := height / size.y
	for i in 2:
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.position = -HOOVES * size * frame_scale
		sprite.scale = Vector2.ONE * frame_scale
		sprite.modulate = tint
		add_child(sprite)
		if i == 0:
			_back = sprite
		else:
			_front = sprite
	_show()


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	if is_instance_valid(_player):
		var distance := absf(_player.global_position.x - global_position.x)
		if distance < notice_distance:
			_watching = true
		elif distance > forget_distance:
			_watching = false
	if _watching:
		_target = FRAME_COUNT - 1
	else:
		# Gazing at the moon, now and then lifting its head a little higher.
		_target = 1.0 if sin(_time * 0.45) + 0.3 * sin(_time * 1.3) > 0.6 else 0.0
	var speed := 1.0 / (turn_time if _target > _shown else turn_back_time)
	_shown = move_toward(_shown, _target, speed * delta)
	_show()
	# Breathing, very slowly (it is not quite alive).
	scale = Vector2(-1.0 if scale.x < 0.0 else 1.0, 1.0 + sin(_time * 1.1) * 0.006)


## The two nearest head positions, cross-faded.
func _show() -> void:
	var low := clampi(floori(_shown), 0, FRAME_COUNT - 1)
	var high := mini(low + 1, FRAME_COUNT - 1)
	# Each head position holds, then quickly fades into the next (no double horns mid-turn).
	var blend := smoothstep(0.6, 1.0, _shown - low)
	_back.texture = _frames[low]
	_front.texture = _frames[high]
	_front.modulate = Color(tint, blend)
	_front.visible = high != low and blend > 0.001
