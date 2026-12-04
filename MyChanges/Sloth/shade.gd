extends CharacterBody2D
## MyChanges/Sloth: the Shade, a long-clawed shadow of the forest of Sloth.
##
## It only moves while you stand still. Keep moving and it freezes, breathing; stop, and it
## walks toward you (runs when it is far away, prowls low when it is close). Close enough while
## you rest, it lunges at you, fast: you see its eyes flare just before. After a hit it melts
## into smoke and forms again a little further back. It is heavy: standing on a pressure plate
## it holds it down. A Reliquary of Slumber with the orb inside puts it to sleep (reliquary.gd).
##
## The animations are cut from Shade/shade_sheet.webp by Tools/make_shade_frames.gd. All frames
## are drawn at the same scale and lined up by the head and the ground line, and each frame
## blends softly into the next, so it moves smoothly even though the sheet has few frames.

const FRAMES_DIR := "res://MyChanges/Sloth/Shade/frames/"
const SOUNDS := [
	preload("res://MyChanges/Sound/creepy_whisper_1.wav"),
	preload("res://MyChanges/Sound/creepy_whisper_2.wav"),
]
const HIT_SOUND := preload("res://MyChanges/Sound/creepy_groan_1.wav")

enum State { STILL, WALK, PROWL, RUN, LUNGE, VANISH, REFORM, SLEEP, WAKE }

## How far away it can see you (px, left/right).
@export var sight_range := 520.0
@export var walk_speed := 66.0
@export var prowl_speed := 52.0
@export var run_speed := 170.0
## Farther away than this it runs; closer than prowl_distance it creeps low.
@export var run_distance := 280.0
@export var prowl_distance := 200.0
## How long you may stand still before it starts to move (s).
@export var idle_grace := 0.35
## It lunges when you are this close (px).
@export var lunge_range := 100.0
@export var lunge_distance := 52.0
## Health lost when its claws reach you (percent).
@export var damage_percent := 20.0
## After a hit it forms again this far back (px).
@export var retreat := 130.0
## It never leaves this stretch of the level (world x).
@export var min_x := -INF
@export var max_x := INF
## Height on screen when standing (px).
@export var height := 168.0
## Blend each frame softly into the next.
@export var blend_frames := true
@export var eye_color := Color(1.0, 0.88, 0.5)

## Frames per second of each animation at its normal speed, and whether it loops.
const ANIMS := {
	"idle": [1.0, true], "walk": [8.0, true], "prowl": [8.5, true], "run": [13.0, true],
	"lunge": [14.0, false],
}
## The last part of each frame that cross-fades into the next one.
const BLEND_PART := 0.4
const SWITCH_TIME := 0.14     # cross-fade between two animations (s)
const VANISH_TIME := 0.35
const REFORM_TIME := 0.45

var _frames := {}            # animation -> Array of {texture, anchor, head, size}
var _anim := ""
var _frame := 0
var _frame_time := 0.0
var _anim_finished := false
var _switch_from: Dictionary = {}
var _switch_left := 0.0
var _state := State.STILL
var _state_time := 0.0
var _speed := 0.0
var _facing := 1.0
var _idle_time := 0.0
var _lunge_hit := false
var _lunge_moved := 0.0
var _hit_cooldown := 0.0
var _floor_y := 0.0
var _flare := 0.0
var _alpha := 1.0
var _scale := 0.9
var _asleep := false

var _player: CharacterBody2D
var _body: Node2D            # holds the sprites; stretched a little when breathing / vanishing
var _sprite: Sprite2D
var _blend: Sprite2D
var _eyes: Sprite2D
var _shadow: Sprite2D
var _voice: AudioStreamPlayer2D


func _ready() -> void:
	add_to_group("SlothWeight")
	add_to_group("Shades")
	collision_layer = 8
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(46.0, 128.0)
	shape.shape = rect
	shape.position = Vector2(0.0, -56.0)
	add_child(shape)
	_load_frames()

	_shadow = Sprite2D.new()
	_shadow.texture = _soft_circle(Color(0.0, 0.0, 0.02, 0.6))
	_shadow.scale = Vector2(0.75, 0.14)
	_shadow.position = Vector2(0.0, 2.0)
	add_child(_shadow)
	_body = Node2D.new()
	add_child(_body)
	_sprite = _make_sprite()
	_blend = _make_sprite()
	# Its eyes glow softly in the dark (and flare just before it lunges).
	_eyes = Sprite2D.new()
	_eyes.texture = _soft_circle(Color(eye_color, 1.0))
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_eyes.material = additive
	_body.add_child(_eyes)

	_voice = AudioStreamPlayer2D.new()
	_voice.volume_db = -12.0
	_voice.max_distance = 800.0
	add_child(_voice)

	_player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	z_as_relative = false
	_snap_to_floor()
	_play("idle")


func _make_sprite() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.scale = Vector2.ONE * _scale
	_body.add_child(sprite)
	return sprite


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
		return
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	_state_time += delta
	var dx := _player.global_position.x - global_position.x
	var sees_you := absf(dx) <= sight_range and absf(_player.global_position.y - _floor_y) < 260.0
	var lulled := _is_lulled()
	if _player_is_still() and sees_you and not lulled:
		_idle_time += delta
	else:
		_idle_time = 0.0
	var hunting := _idle_time >= idle_grace

	match _state:
		State.STILL, State.WALK, State.PROWL, State.RUN:
			if lulled:
				_set_state(State.SLEEP)
			elif hunting and absf(dx) <= lunge_range and _can_reach_player() and _hit_cooldown <= 0.0:
				_facing = signf(dx) if dx != 0.0 else _facing
				_set_state(State.LUNGE)
			elif hunting and absf(dx) > 4.0:
				_facing = signf(dx)
				var distance := absf(dx)
				var next := State.WALK
				var speed := walk_speed
				if distance > run_distance:
					next = State.RUN
					speed = run_speed
				elif distance < prowl_distance:
					next = State.PROWL
					speed = prowl_speed
				_set_state(next)
				_speed = move_toward(_speed, speed, (420.0 if next == State.RUN else 260.0) * delta)
			else:
				# You moved: it stops (a very short slide) and only breathes.
				_speed = move_toward(_speed, 0.0, 900.0 * delta)
				if _speed <= 0.0:
					_set_state(State.STILL)
			_move(_facing * _speed * delta)
		State.LUNGE:
			# Fast: a short leap forward with the claws out. It hurts while the claws are out.
			var step := minf(lunge_distance - _lunge_moved, 560.0 * delta) if _frame >= 1 else 0.0
			_lunge_moved += step
			_move(_facing * step)
			if _frame >= 1 and not _lunge_hit:
				_try_hurt_player()
			# The claws finish their swing (and stay out a moment) before anything else.
			if _anim_finished and _state_time > 0.32:
				_set_state(State.VANISH if _lunge_hit else State.STILL)
		State.VANISH:
			if _state_time >= VANISH_TIME:
				# Gone into smoke; it forms again further back, away from you.
				global_position.x = clampf(global_position.x - _facing * retreat, min_x, max_x)
				_set_state(State.REFORM)
		State.REFORM, State.WAKE:
			if _state_time >= REFORM_TIME:
				_set_state(State.STILL)
		State.SLEEP:
			if not lulled:
				_set_state(State.WAKE)

	_animate(delta)
	_update_look(delta)


func _set_state(state: State) -> void:
	if state == _state:
		return
	_state = state
	_state_time = 0.0
	_asleep = state == State.SLEEP
	match state:
		State.STILL:
			_speed = 0.0
			_play("idle")
		State.WALK:
			_play("walk")
		State.PROWL:
			_play("prowl")
		State.RUN:
			_play("run")
			if not _voice.playing and randf() < 0.5:
				_voice.stream = SOUNDS[randi() % SOUNDS.size()]
				_voice.pitch_scale = randf_range(0.55, 0.7)
				_voice.play()
		State.LUNGE:
			_speed = 0.0
			_lunge_hit = false
			_lunge_moved = 0.0
			_flare = 1.0
			_play("lunge", 0.06)
		State.VANISH:
			pass  # keeps the last frame and melts away (see _update_look)
		State.REFORM, State.WAKE:
			_play("idle", 0.0)
		State.SLEEP:
			_speed = 0.0
			_play("idle")


func _move(amount: float) -> void:
	global_position.x = clampf(global_position.x + amount, min_x, max_x)


func _try_hurt_player() -> void:
	var dx := _player.global_position.x - global_position.x
	if absf(dx) > 64.0 or signf(dx) != _facing or not _can_reach_player():
		return
	if _player.has_method("is_invulnerable") and bool(_player.call("is_invulnerable")):
		return
	_lunge_hit = true
	_hit_cooldown = 1.2
	_idle_time = 0.0
	if _player.has_method("take_damage_percent"):
		_player.call("take_damage_percent", damage_percent, global_position + Vector2(0.0, -60.0), 1.8)
	_voice.stream = HIT_SOUND
	_voice.pitch_scale = 0.8
	_voice.play()


## Its claws reach you unless you stand well above its head.
func _can_reach_player() -> bool:
	var feet := _player.global_position.y
	return feet > _floor_y - height + 24.0 and feet < _floor_y + 48.0


## You count as standing still when you are on the ground (or a platform) and not moving.
func _player_is_still() -> bool:
	if not _player.is_on_floor():
		return false
	if absf(Input.get_axis("left", "right")) > 0.1:
		return false
	return absf(_player.velocity.x - _player.get_platform_velocity().x) < 12.0


func _is_lulled() -> bool:
	for relic in get_tree().get_nodes_in_group("SlothReliquaries"):
		if relic.has_method("lulls") and bool(relic.call("lulls", global_position)):
			return true
	return false


# --- Animation ---------------------------------------------------------------------------

func _load_frames() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FRAMES_DIR + "frames.json"))
	for anim in info:
		var list: Array = []
		# Inside one animation the head stays where it is (the body moves around it), and the
		# animation as a whole is centred on the Shade's position, so switching animations
		# does not make it jump.
		var lean := 0.0
		for f in info[anim]:
			lean += float(f.head[0]) - float(f.size[0]) * 0.5
		lean /= maxf(1.0, info[anim].size())
		for f in info[anim]:
			list.append({
				"texture": load(FRAMES_DIR + String(f.file)),
				"anchor": Vector2(float(f.head[0]) - lean, float(f.ground)),
				"head": Vector2(f.head[0], f.head[1]),
				"size": Vector2(f.size[0], f.size[1]),
			})
		_frames[anim] = list
	# One scale for every frame, so it never changes size between frames.
	_scale = height / float(_frames["walk"][0].size.y)
	# Standing still: the first walking pose, breathing.
	_frames["idle"] = [_frames["walk"][0]]


func _play(anim: String, fade := SWITCH_TIME) -> void:
	if anim == _anim:
		return
	if _anim != "" and fade > 0.0:
		_switch_from = _frames[_anim][_frame]
		_switch_left = fade
	else:
		_switch_left = 0.0
	_anim = anim
	_frame = 0
	_frame_time = 0.0
	_anim_finished = false


func _animate(delta: float) -> void:
	_switch_left = maxf(0.0, _switch_left - delta)
	if _state == State.VANISH:
		_show_frames()
		return
	var setting: Array = ANIMS[_anim]
	var fps: float = setting[0]
	# The feet keep pace with how fast it really moves.
	match _anim:
		"walk": fps *= clampf(_speed / walk_speed, 0.35, 1.2)
		"prowl": fps *= clampf(_speed / prowl_speed, 0.35, 1.2)
		"run": fps *= clampf(_speed / run_speed, 0.5, 1.2)
	_frame_time += delta * fps
	var count: int = _frames[_anim].size()
	while _frame_time >= 1.0:
		if _frame + 1 < count:
			_frame += 1
			_frame_time -= 1.0
		elif setting[1]:
			_frame = 0
			_frame_time -= 1.0
		else:
			_anim_finished = true
			_frame_time = 0.0
			break
	_show_frames()


func _show_frames() -> void:
	var frames: Array = _frames[_anim]
	var current: Dictionary = frames[_frame]
	var main_alpha := 1.0
	if _switch_left > 0.0:
		# Changing animation: the old pose fades out while the new one fades in.
		var t := 1.0 - _switch_left / SWITCH_TIME
		_place(_blend, _switch_from, minf(1.0, 2.0 - 2.0 * t))
		main_alpha = minf(1.0, 2.0 * t)
	elif blend_frames and ANIMS[_anim][1] and frames.size() > 1 and _state != State.VANISH:
		# Just before the next frame: the next pose fades in, then the current one fades out
		# (a short soft cut, so the silhouette never thins out and never looks doubled for long).
		var t := smoothstep(1.0 - BLEND_PART, 1.0, _frame_time)
		_place(_blend, frames[(_frame + 1) % frames.size()], minf(1.0, 2.0 * t))
		main_alpha = minf(1.0, 2.0 - 2.0 * t)
	else:
		_blend.visible = false
	_place(_sprite, current, main_alpha)
	# The eyes sit on the head of the pose that shows most.
	var shown: Dictionary = current
	if _blend.visible and _blend.modulate.a > main_alpha:
		shown = _switch_from if _switch_left > 0.0 else frames[(_frame + 1) % frames.size()]
	var head: Vector2 = shown.head
	var anchor: Vector2 = shown.anchor
	if _facing < 0.0:
		head.x = shown.size.x - head.x
		anchor.x = shown.size.x - anchor.x
	_eyes.position = (head - anchor) * _scale


func _place(sprite: Sprite2D, frame: Dictionary, alpha: float) -> void:
	sprite.visible = alpha > 0.0
	sprite.texture = frame.texture
	sprite.flip_h = _facing < 0.0
	var anchor: Vector2 = frame.anchor
	if sprite.flip_h:
		anchor.x = frame.size.x - anchor.x
	sprite.scale = Vector2.ONE * _scale
	sprite.position = -anchor * _scale
	sprite.modulate = Color(0.9, 0.92, 1.0, alpha)


func _update_look(delta: float) -> void:
	_flare = move_toward(_flare, 0.0, delta * 2.5)
	var asleep := _state == State.SLEEP
	var breath := sin(Time.get_ticks_msec() / 520.0)
	var stretch := Vector2.ONE
	var lift := 0.0
	match _state:
		State.VANISH:
			# It melts into smoke: thins out, stretches up and drifts.
			var t := clampf(_state_time / VANISH_TIME, 0.0, 1.0)
			_alpha = 1.0 - t * t
			stretch = Vector2(1.0 + 0.12 * t, 1.0 + 0.1 * t)
			lift = -14.0 * t
		State.REFORM, State.WAKE:
			var t := clampf(_state_time / REFORM_TIME, 0.0, 1.0)
			_alpha = t * (2.0 - t)
			stretch = Vector2(1.12 - 0.12 * t, 0.9 + 0.1 * t)
		State.SLEEP:
			_alpha = move_toward(_alpha, 0.35, delta * 1.5)
		_:
			_alpha = move_toward(_alpha, 1.0, delta * 3.0)
	if _state in [State.STILL, State.SLEEP]:
		# Standing: slow breathing, and a faint shiver while it waits.
		stretch *= Vector2(1.0 - 0.008 * breath, 1.0 + 0.016 * breath)
		if not asleep:
			_body.position.x = 0.6 * sin(Time.get_ticks_msec() / 37.0) * absf(sin(Time.get_ticks_msec() / 900.0))
	else:
		_body.position.x = 0.0
	_body.scale = stretch
	_body.position.y = lift
	_body.modulate.a = _alpha
	var hunting := _state in [State.WALK, State.PROWL, State.RUN, State.LUNGE]
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	var glow := (0.3 if asleep else (0.75 if hunting else 0.55)) + 0.15 * pulse + 0.8 * _flare
	_eyes.modulate = Color(eye_color, glow)
	_eyes.scale = Vector2.ONE * (0.13 + 0.14 * _flare)
	_shadow.modulate.a = _alpha
	_shadow.scale = Vector2(0.75 * stretch.x, 0.14)
	z_index = clampi(2 * 1024 + roundi(_floor_y) - 4, -4096, 4096)


func _soft_circle(color: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([color, Color(color, color.a * 0.35), Color(color, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture


## Stand on the floor of the middle lane below where it was placed.
func _snap_to_floor() -> void:
	var from := global_position + Vector2(0.0, -30.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 900.0), 1 << 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position.y = float(hit.position.y)
	_floor_y = global_position.y
