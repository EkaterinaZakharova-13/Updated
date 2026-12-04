extends Node2D
## MyChanges/ArmTree: the tree with arms instead of branches, and a figure living in its trunk
## that follows you.
##
## The arms on top move now and then (your two canopy pictures, one at a time). The figure's drawings
## are put in one chain, from "hidden, you are far away on the left" to "hidden, you are far
## away on the right", and where it is on the chain follows where you are:
##  - far away on the left: hidden behind the trunk;
##  - coming closer: it slides out on the left and reaches for you;
##  - closer still: it pulls its arms in and turns round to face you (the right-hand turning
##    drawings, mirrored);
##  - right in front of it: it faces you, arms spread around the trunk;
##  - walking on: it turns after you and reaches out on the right;
##  - far away on the right: it slides back behind the trunk.
## Walking back plays the same chain backwards, so it is smooth both ways.
## Your frames are in frames/ (made by Tools/make_arm_tree_frames.gd). The node's origin is
## the bottom middle of the trunk, where it stands on the ground.

const FRAMES := "res://MyChanges/ArmTree/frames/"
## The chain (source picture numbers; negative = mirrored left-right).
const CHAIN := [14, 15, 16, 17, 18, -8, -7, -6, -5, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14]
## Fully reaching: these alternate with a second drawing now and then, so the fingers twitch.
const TWITCH := {18: 19, 9: 10}

## How tall the whole tree is in the world (top of the arms to the roots, px).
@export var height := 430.0
## Where on the chain it is for you standing this far right of it (px): (your offset, chain
## position). In between it moves smoothly from one to the next.
@export var keys: Array[Vector2] = [
	Vector2(-950, 0),   # hidden
	Vector2(-420, 4),   # fully out on the left, reaching for you
	Vector2(-200, 4),
	Vector2(-30, 9),    # facing you
	Vector2(30, 9),
	Vector2(200, 14),   # fully out on the right, reaching after you
	Vector2(450, 14),
	Vector2(950, 18),   # hidden again
]
## The most drawings a second it goes through (it does not jump when you dash or teleport).
@export var max_speed := 9.0
## How quickly it catches up with where it wants to be (higher = snappier).
@export var follow := 6.0
@export var tint := Color(0.78, 0.8, 0.88)

var _canopy: Array[Texture2D] = []
var _body := {}
var _canopy_sprite: Sprite2D
var _body_sprite: Sprite2D
var _pos := 0.0
var _goal := 0.0      # the whole drawing it is heading for
var _time := 0.0
var _player: Node2D


func _ready() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FRAMES + "frames.json"))
	var anchor := Vector2(info.anchor[0], info.anchor[1])
	var canvas_height := anchor.y - float(info.canopy[1])
	var world_scale := height / canvas_height          # canvas px -> world px
	var texture_scale := world_scale / float(info.scale)  # saved frame px -> world px
	for n in [1, 2]:
		_canopy.append(load(FRAMES + "canopy_%d.png" % n))
	for n in range(4, 20):
		_body[n] = load(FRAMES + "body_%d.png" % n)
	# The body frames are cut centred on the trunk, so mirroring one keeps the trunk in place.
	var body_at := (Vector2(info.body[0], info.body[1]) - anchor) * world_scale
	var canopy_at := (Vector2(info.canopy[0], info.canopy[1]) - anchor) * world_scale
	_body_sprite = _sprite(body_at, texture_scale)
	_canopy_sprite = _sprite(canopy_at, texture_scale)
	_pos = keys[0].y
	_goal = _pos
	_show()


func _sprite(at: Vector2, sprite_scale: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.position = at
	sprite.scale = Vector2.ONE * sprite_scale
	sprite.modulate = tint
	add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
	if is_instance_valid(_player):
		var wanted := _target(_player.global_position.x - global_position.x)
		# Always come to rest on a whole drawing (never stuck half-way, with doubled arms);
		# a little slack so it does not flick back and forth when you stand on a boundary.
		if absf(wanted - _goal) > 0.65:
			_goal = roundf(wanted)
	var target := _goal
	# Ease towards it, but never faster than max_speed drawings a second.
	var step := (target - _pos) * (1.0 - exp(-follow * delta))
	_pos += clampf(step, -max_speed * delta, max_speed * delta)
	_show()


## Where on the chain it wants to be for you standing this far right of it (px).
func _target(offset: float) -> float:
	if offset <= keys[0].x:
		return keys[0].y
	for i in range(1, keys.size()):
		if offset <= keys[i].x:
			var t := inverse_lerp(keys[i - 1].x, keys[i].x, offset)
			return lerpf(keys[i - 1].y, keys[i].y, smoothstep(0.0, 1.0, t))
	return keys[keys.size() - 1].y


## Only ever one drawing at a time (never two faces or two pairs of hands): the one nearest
## to where it is on the chain.
func _show() -> void:
	var nearest := clampi(roundi(_pos), 0, CHAIN.size() - 1)
	_set_body(_body_sprite, CHAIN[nearest], absf(_pos - nearest) < 0.05)
	# The arms on top switch between your two drawings now and then.
	_canopy_sprite.texture = _canopy[1 if fmod(_time, 3.2) > 1.9 else 0]


## Shows chain entry n (mirrored if negative). Resting on a full reach, the fingers twitch.
func _set_body(sprite: Sprite2D, n: int, resting: bool) -> void:
	var id := absi(n)
	if resting and TWITCH.has(id) and fmod(_time, 0.9) > 0.6:
		id = TWITCH[id]
	sprite.texture = _body[id]
	sprite.flip_h = n < 0
