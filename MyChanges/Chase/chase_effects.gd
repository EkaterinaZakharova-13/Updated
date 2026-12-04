extends CanvasLayer
## MyChanges/Chase: what makes the chase feel intense. Started by chase.gd when the key is taken.
##
##  - Cinematic bars: the screen gets thinner (black bars slide in at the top and bottom).
##  - A red flash and a hard shake when the men turn.
##  - A dark red vignette that pulses with her heartbeat. The closer they are, the faster her
##    heart beats and the redder and tighter the edges get.
##  - Their footsteps: heavy, slow thuds that shake the camera, louder the closer they are.
##  - The chase music (chase_music.mp3) with the sting (chase_sting.mp3) on top as they turn,
##    and again when they get really close. The loud part of the music loops while the chase
##    lasts. Under it a quiet drone; the music dips a little on every heartbeat so the heart
##    always cuts through, and dips more the closer they are.
## Everything fades away again when she goes through the door.

## Height of each black bar, as a part of the screen height.
@export var bar_size := 0.12
## Closer than `near` (px) = full intensity; further than `far` = calm.
@export var near := 180.0
@export var far := 1500.0
@export var shake_strength := 9.0

@export_group("Sound")
## The music's loud part is about -11 dB, the sting about -17 dB: these levels sit them
## together with the heartbeat and the footsteps.
@export var music_db := -9.0
@export var sting_db := -3.0
## The music dips this much (dB) on every heartbeat when they are right behind you.
@export var heart_duck_db := 6.0
## And this much all the time when they are right behind you (so the heart and steps lead).
@export var near_duck_db := 3.0
## The sting again when they get this close (0..1), at most every `sting_every` seconds.
@export var sting_intensity := 0.85
@export var sting_every := 14.0
## The music's loud part, looped while the chase lasts (s).
@export var loop_start := 64.0
@export var loop_end := 117.2
@export var loop_crossfade := 0.8

const STEPS := [
	preload("res://MyChanges/Sound/footstep_1.wav"),
	preload("res://MyChanges/Sound/footstep_3.wav"),
	preload("res://MyChanges/Sound/footstep_5.wav"),
]
const DRONE := preload("res://MyChanges/Sound/drone_loop.wav")
const MUSIC := preload("res://MyChanges/Sound/chase_music.mp3")
const STING := preload("res://MyChanges/Sound/chase_sting.mp3")

var men: Array = []
var _player: Node2D
var _camera: Camera2D
var _camera_offset := Vector2.ZERO
var _active := false
var _bars := 0.0
var _bars_target := 0.0
var _intensity := 0.0
var _kick := 0.0      # extra shake that dies away (turn, footsteps)
var _pulse := 0.0     # heartbeat pulse on the vignette
var _beat_timer := 0.0
var _second_beat := -1.0
var _step_timer := 0.0
var _fade := 0.0      # everything on (1) or off (0)

var _top: ColorRect
var _bottom: ColorRect
var _vignette: TextureRect
var _flash: ColorRect
var _heart: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _steps: AudioStreamPlayer2D
var _music: Array[AudioStreamPlayer] = []
var _music_now := 0     # which of the two music players is the one playing
var _crossfade := 1.0   # 0..1 while the loop crossfades
var _sting: AudioStreamPlayer
var _sting_wait := 0.0
var _duck := 0.0        # heartbeat dip on the music, 0..1


func _ready() -> void:
	# Above the game, under the HUD (the HUD is moved up when the chase starts).
	layer = 2
	_vignette = TextureRect.new()
	_vignette.texture = _vignette_texture()
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	_flash = ColorRect.new()
	_flash.color = Color(0.55, 0.02, 0.02, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		if i == 0:
			_top = bar
		else:
			_bottom = bar
	_heart = AudioStreamPlayer.new()
	_heart.stream = _heartbeat_sound()
	_heart.volume_db = -6.0
	add_child(_heart)
	_drone = AudioStreamPlayer.new()
	_drone.stream = DRONE
	_drone.pitch_scale = 1.3
	_drone.volume_db = -40.0
	_drone.finished.connect(func() -> void: if _active: _drone.play())
	add_child(_drone)
	for i in 2:
		var music := AudioStreamPlayer.new()
		music.stream = MUSIC
		music.volume_db = -80.0
		add_child(music)
		_music.append(music)
	_sting = AudioStreamPlayer.new()
	_sting.stream = STING
	_sting.volume_db = sting_db
	add_child(_sting)
	_steps = AudioStreamPlayer2D.new()
	_steps.max_distance = 2600.0
	_steps.attenuation = 0.7
	add_child(_steps)
	_place_bars()


func start() -> void:
	if _active:
		return
	_active = true
	_player = get_tree().get_first_node_in_group("Player") as Node2D
	if _player:
		_camera = _player.get_viewport().get_camera_2d()
		if _camera:
			_camera_offset = _camera.offset
	# The HUD stays on top of the bars (health, GAME OVER).
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node.name == "PlayerHUD" and node.layer <= layer:
			node.layer = layer + 1
	_bars_target = 1.0
	_kick = 1.6
	_flash.color.a = 0.45
	create_tween().tween_property(_flash, "color:a", 0.0, 0.9).set_ease(Tween.EASE_OUT)
	_drone.play()
	_beat_timer = 0.2
	_sting.volume_db = sting_db
	_sting.play()
	_sting_wait = sting_every
	_music_now = 0
	_crossfade = 1.0
	_music[0].play(0.0)


func stop() -> void:
	_active = false
	_bars_target = 0.0


func _process(delta: float) -> void:
	_fade = move_toward(_fade, 1.0 if _active else 0.0, delta * (1.2 if _active else 0.6))
	_bars = move_toward(_bars, _bars_target, delta * 1.6)
	_place_bars()
	if _fade <= 0.0 and not _active:
		if _drone.playing:
			_drone.stop()
		for music in _music:
			music.stop()
		_set_shake(Vector2.ZERO)
		_vignette.modulate.a = 0.0
		return

	# How close are they?
	var gap := INF
	var closest: Node2D = null
	if is_instance_valid(_player):
		for man in men:
			if is_instance_valid(man) and man.get("state") == 2:  # CHASE
				var d: float = _player.global_position.x - man.global_position.x
				if d < gap:
					gap = d
					closest = man
	var target := 0.0
	if gap < INF:
		target = clampf(inverse_lerp(far, near, gap), 0.0, 1.0)
	_intensity = move_toward(_intensity, target, delta * 1.5)
	var level := _intensity * _fade

	# Heartbeat: lub-dub, faster when they are close.
	_beat_timer -= delta
	if _active and _beat_timer <= 0.0:
		_beat_timer = lerpf(0.95, 0.36, _intensity)
		_pulse = 1.0
		_heart.volume_db = lerpf(-9.0, -4.0, _intensity)
		_heart.pitch_scale = lerpf(0.95, 1.15, _intensity)
		_heart.play()
		_duck = 1.0
	_pulse = move_toward(_pulse, 0.0, delta * 3.5)
	_duck = move_toward(_duck, 0.0, delta * 4.0)

	# The sting again when they are right behind you.
	_sting_wait -= delta
	if _active and _intensity >= sting_intensity and _sting_wait <= 0.0:
		_sting_wait = sting_every
		_sting.volume_db = sting_db - 3.0
		_sting.play()
	_update_music(delta)

	# Their footsteps: big, slow, heavy. Each one shakes the ground a little.
	_step_timer -= delta
	if _active and closest and _step_timer <= 0.0:
		_step_timer = randf_range(0.26, 0.34)
		_steps.global_position = closest.global_position
		_steps.stream = STEPS[randi() % STEPS.size()]
		_steps.pitch_scale = randf_range(0.32, 0.42)
		_steps.volume_db = lerpf(-6.0, 4.0, _intensity)
		_steps.play()
		_kick = maxf(_kick, 0.25 + 0.6 * _intensity)

	# Quieter now that the music is there: just a dark bed under it.
	_drone.volume_db = lerpf(-40.0, lerpf(-22.0, -12.0, _intensity), _fade)

	# Vignette: always a little there in the chase, much stronger (and pulsing) when close.
	var tightness := 0.25 + 0.6 * level
	_vignette.modulate.a = clampf(tightness + _pulse * (0.1 + 0.25 * level), 0.0, 1.0) * _fade

	# Camera shake.
	_kick = move_toward(_kick, 0.0, delta * 2.2)
	var amount := shake_strength * (0.08 * level + _kick)
	_set_shake(Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amount)


func _set_shake(shake: Vector2) -> void:
	if is_instance_valid(_camera):
		_camera.offset = _camera_offset + shake


func _place_bars() -> void:
	var size := get_viewport().get_visible_rect().size
	var h := size.y * bar_size * _bars
	_top.position = Vector2.ZERO
	_top.size = Vector2(size.x, h)
	_bottom.position = Vector2(0.0, size.y - h)
	_bottom.size = Vector2(size.x, h)


func _vignette_texture() -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 0.5)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 0.8, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.2, 0.0, 0.0, 0.0),
		Color(0.2, 0.0, 0.0, 0.0),
		Color(0.28, 0.01, 0.01, 0.55),
		Color(0.08, 0.0, 0.0, 0.95),
	])
	texture.gradient = gradient
	return texture


## A heartbeat made here (no file): two low, soft thumps, "lub-dub".
func _heartbeat_sound() -> AudioStreamWAV:
	var rate := 22050
	var length := int(rate * 0.45)
	var data := PackedByteArray()
	data.resize(length * 2)
	for i in length:
		var t := float(i) / rate
		var v := _thump(t, 0.0, 1.0) + _thump(t, 0.17, 0.7)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _thump(t: float, start: float, gain: float) -> float:
	var x := t - start
	if x < 0.0:
		return 0.0
	# A low sine that drops in pitch and dies away quickly, with a soft attack. Its overtones
	# (2x, 3x, dying faster) give it body, so it is heard on small speakers and over the music.
	var attack := clampf(x / 0.006, 0.0, 1.0)
	var freq := 62.0 - 20.0 * clampf(x / 0.12, 0.0, 1.0)
	var phase := TAU * freq * x
	var body := sin(phase) * exp(-x * 22.0) + 0.45 * sin(phase * 2.0) * exp(-x * 34.0) \
		+ 0.22 * sin(phase * 3.0) * exp(-x * 48.0)
	return tanh(body * 1.3) * 0.85 * attack * gain


## The music: fades in and out with the chase, dips on each heartbeat and when they are close,
## and loops its loud part (crossfading two players, so the loop has no click).
func _update_music(delta: float) -> void:
	var playing := _music[_music_now]
	if _active and playing.playing and playing.get_playback_position() >= loop_end - loop_crossfade and _crossfade >= 1.0:
		_music_now = 1 - _music_now
		_music[_music_now].play(loop_start)
		_crossfade = 0.0
	_crossfade = move_toward(_crossfade, 1.0, delta / loop_crossfade)
	var dip := _duck * heart_duck_db * _intensity + near_duck_db * _intensity
	var base := music_db - dip + linear_to_db(maxf(_fade, 0.0001))
	for i in 2:
		var share := _crossfade if i == _music_now else 1.0 - _crossfade
		_music[i].volume_db = base + linear_to_db(maxf(share, 0.0001))
		if share <= 0.0 and _music[i].playing and i != _music_now:
			_music[i].stop()
