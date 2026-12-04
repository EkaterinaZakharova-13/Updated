extends Node
## MyChanges: all the game's sounds.
##
##  - Her footsteps: very soft, like grass and cotton. A soft step when she lands.
##  - Background: quiet night forest (wind, leaves, a far creak, an owl) and a very quiet,
##    creepy drone underneath. Now and then a crow caws far away.
##  - Crows: when a crow flies into view it caws (it comes from where the crow is).
##    The crow that flies past at the start now waits until you are close enough to see it.
##  - Her own sounds are soft and angelic: the dash, calling the orb, putting it away,
##    giving it to a holder / box and calling it back.
##
## The sounds are .wav files in MyChanges/Sound (made by Tools/make_sounds.rb). Replace any
## file with a real recording of the same name to change a sound.
## Volumes are in dB: 0 = the file as it is, -6 = half as loud, -20 = very quiet.
## Everything still goes through Master, so the volume slider in Settings works.

@export_group("Volumes (dB)")
@export_range(-60.0, 6.0, 0.5) var footsteps_db := -25.0
@export_range(-60.0, 6.0, 0.5) var forest_db := -13.0
@export_range(-60.0, 6.0, 0.5) var music_db := -21.0
@export_range(-60.0, 6.0, 0.5) var crow_db := -7.0
@export_range(-60.0, 6.0, 0.5) var distant_crow_db := -24.0
@export_range(-60.0, 6.0, 0.5) var dash_db := -12.0
@export_range(-60.0, 6.0, 0.5) var jump_db := -15.0
## The crows answering from behind you.
@export_range(-60.0, 6.0, 0.5) var behind_db := -9.0
@export_range(-60.0, 6.0, 0.5) var orb_db := -13.0
## The very low rumble under the forest.
@export_range(-60.0, 6.0, 0.5) var deep_db := -16.0
## The creepy sounds that come now and then (twigs, groans, whispers, howl, bell).
@export_range(-60.0, 6.0, 0.5) var creepy_db := -19.0
## The voices that come now and then: your voice lines (voice_line_N.wav), or the old
## whispers if those are removed. Quiet: they are part of the background.
@export_range(-60.0, 6.0, 0.5) var whisper_db := -16.0
## Your own music (music.ogg / music.mp3 / music.wav in MyChanges/Sound), if you add one.
@export_range(-60.0, 6.0, 0.5) var own_music_db := -14.0

@export_group("Whispers")
## A voice every [shortest, longest] seconds after the last one ends, from a random side.
@export var whisper_every := Vector2(25.0, 60.0)
## How far to the side (px) the whispers come from: [nearest, farthest].
@export var whisper_distance := Vector2(150.0, 400.0)
## Chance (0..1) that a second whisper answers from the other side.
@export_range(0.0, 1.0, 0.05) var whisper_answer_chance := 0.0

@export_group("Background whisper")
## Your whisper (background_whisper.wav): faint, far off, drifting slowly around you.
@export_range(-60.0, 6.0, 0.5) var background_whisper_db := -21.0
## It comes every [shortest, longest] seconds after it last ended.
@export var background_whisper_every := Vector2(20.0, 45.0)
## How far away (px) it is: [nearest, farthest].
@export var background_whisper_distance := Vector2(350.0, 650.0)

@export_group("Creepy forest")
## A creepy sound every [shortest, longest] seconds, from a random side.
@export var creepy_every := Vector2(10.0, 25.0)
## How far to the side (px) the creepy sounds come from.
@export var creepy_spread := 700.0
## When you add your own music, the drone gets this much quieter (dB) so they don't clash.
@export var drone_under_music_db := -12.0

@export_group("Footsteps")
## Pixels walked between two steps.
@export var stride := 64.0
## Every step is a little different in pitch (0.1 = up to 10 %).
@export var pitch_variation := 0.08

@export_group("Crows")
## Every crow that flies into view calls, after a short random moment: [shortest, longest] s.
@export var crow_delay := Vector2(0.15, 0.9)
## Seconds before the same crow can call again (so it does not call every time it wobbles
## at the edge of the screen).
@export var crow_cooldown := 8.0
## After a crow calls, crows answer from behind you: [shortest, longest] seconds later.
@export var behind_delay := Vector2(0.8, 2.2)
## How far behind you (px) the answering crows are.
@export var behind_distance := 900.0
## Chance (0..1) that a second crow answers from behind as well.
@export_range(0.0, 1.0, 0.05) var second_behind_chance := 0.4
## A far-away crow now and then, from behind you: [shortest, longest] wait in seconds.
@export var distant_crow_every := Vector2(45.0, 110.0)

const DIR := "res://MyChanges/Sound/"
const CROW_SCENES := ["res://Scenes/Entities/crow.tscn", "res://Scenes/Entities/crow_pass.tscn"]

var _player: CharacterBody2D
var _orb: Node2D
var _steps: Array[AudioStream] = []
var _step_player: AudioStreamPlayer
var _walked := 0.0
var _last_x := 0.0
var _air_time := 0.0
var _was_on_floor := true
var _jumps: Array[AudioStream] = []
var _jump_player: AudioStreamPlayer
var _calls: Array[AudioStream] = []
var _behind: Array[AudioStream] = []
var _behind_voice: AudioStreamPlayer2D
var _behind_queue: Array[float] = []
var _was_dashing := false
var _orb_state := {}
var _sfx := {}
var _crows: Array[Dictionary] = []
var _distant_timer := 0.0
var _behind_side := -1.0
var _creepy: Array[String] = []
var _creepy_voice: AudioStreamPlayer2D
var _creepy_timer := 0.0
var _last_creepy := ""
var _whispers: Array[AudioStream] = []
var _whisper_voice: AudioStreamPlayer2D
var _whisper_timer := 0.0
var _last_whisper: AudioStream
var _whisper_bag: Array[AudioStream] = []
var _answer_voice: AudioStreamPlayer2D
var _answer_timer := -1.0
var _last_side := 1.0
## Each whisper drifts around you while it plays: [voice, start offset, end offset].
var _drifts: Array = []
var _bg_whisper: AudioStreamPlayer2D
var _bg_whisper_timer := 0.0


func _ready() -> void:
	_make_bus("Ambience")
	_make_bus("Music")
	_make_bus("SFX")
	_steps = _numbered("footstep_")
	_jumps = _numbered("jump_")
	_jump_player = _player_node("SFX", jump_db)
	_behind = _numbered("crow_behind_")
	_calls = _numbered("crow_call_")
	_behind_voice = AudioStreamPlayer2D.new()
	_behind_voice.bus = "SFX"
	_behind_voice.max_distance = 4000.0
	_behind_voice.attenuation = 0.5
	_behind_voice.max_polyphony = 2
	add_child(_behind_voice)
	_step_player = _player_node("SFX", footsteps_db)
	_step_player.max_polyphony = 3
	_loop(DIR + "forest_loop.wav", "Ambience", forest_db)
	_loop(DIR + "deep_loop.wav", "Ambience", deep_db)
	var voices := ResourceLoader.exists(DIR + "voice_line_1.wav")
	# Your own music, if there is a music file. Otherwise only the quiet drone.
	var own_music := ""
	for ext in ["ogg", "mp3", "wav"]:
		if ResourceLoader.exists(DIR + "music." + ext):
			own_music = DIR + "music." + ext
			break
	if own_music.is_empty():
		_loop(DIR + "drone_loop.wav", "Music", music_db)
	else:
		_loop(own_music, "Music", own_music_db)
		_loop(DIR + "drone_loop.wav", "Music", music_db + drone_under_music_db)
	for file in DirAccess.get_files_at(DIR):
		file = file.trim_suffix(".import").trim_suffix(".remap")
		if file.begins_with("creepy_whisper") and (voices or ResourceLoader.exists(DIR + "voice_whisper_1.wav")):
			continue  # your real voices replace the made-up whispers
		if file.begins_with("creepy_") and file.ends_with(".wav") and not _creepy.has(DIR + file):
			_creepy.append(DIR + file)
	_creepy_voice = AudioStreamPlayer2D.new()
	_creepy_voice.bus = "Ambience"
	_creepy_voice.volume_db = creepy_db
	_creepy_voice.max_distance = 4000.0
	_creepy_voice.attenuation = 0.6
	add_child(_creepy_voice)
	_creepy_timer = randf_range(creepy_every.x * 0.5, creepy_every.y * 0.5)
	# Your voice lines replace the old whispers when they are there.
	_whispers = _numbered("voice_line_") if voices else _numbered("voice_whisper_")
	_whisper_voice = AudioStreamPlayer2D.new()
	_whisper_voice.bus = "Ambience"
	_whisper_voice.max_distance = 3000.0
	_whisper_voice.attenuation = 0.7
	add_child(_whisper_voice)
	_answer_voice = _whisper_voice.duplicate() as AudioStreamPlayer2D
	add_child(_answer_voice)
	_whisper_timer = randf_range(12.0, 25.0)  # the first voice comes fairly soon
	if ResourceLoader.exists(DIR + "background_whisper.wav"):
		_bg_whisper = _whisper_voice.duplicate() as AudioStreamPlayer2D
		_bg_whisper.stream = load(DIR + "background_whisper.wav")
		_bg_whisper.max_distance = 4000.0
		_bg_whisper.attenuation = 0.5
		add_child(_bg_whisper)
		_bg_whisper_timer = randf_range(6.0, 14.0)  # the first one comes soon
	for sound in ["dash", "orb_summon", "orb_dismiss", "orb_place", "orb_recall", "crow_caw"]:
		var p := _player_node("SFX", dash_db if sound == "dash" else orb_db)
		p.stream = _crow_stream() if sound == "crow_caw" else load(DIR + sound + ".wav")
		# Your own dash recording (dash_1.wav) is used when it is there.
		if sound == "dash" and ResourceLoader.exists(DIR + "dash_1.wav"):
			p.stream = load(DIR + "dash_1.wav")
		_sfx[sound] = p
	_sfx["crow_caw"].volume_db = distant_crow_db
	_distant_timer = randf_range(distant_crow_every.x, distant_crow_every.y)

	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	if _player:
		_last_x = _player.global_position.x
		_orb = _player.get_node_or_null("Orb") as Node2D
	for node in get_tree().root.find_children("*", "", true, false):
		if node.scene_file_path in CROW_SCENES:
			_add_crow(node)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_footsteps(delta)
	_dash()
	_orb_sounds()
	_crow_sounds(delta)
	_creepy_sounds(delta)
	_whisper_sounds(delta)
	_background_whisper(delta)


## Now and then something creaks, snaps, whispers or tolls somewhere to the side of you.
## Now and then someone whispers, quietly, somewhere beside you. Never the same one twice
## in a row, and never while a creepy forest sound is playing.
func _whisper_sounds(delta: float) -> void:
	if _whispers.is_empty():
		return
	_update_drifts(delta)
	if _answer_timer >= 0.0:
		_answer_timer -= delta
		if _answer_timer < 0.0:
			_whisper(_answer_voice, -_last_side, -3.0)
	_whisper_timer -= delta
	if _whisper_timer > 0.0:
		return
	if _creepy_voice.playing:
		_whisper_timer = 3.0  # wait for the other sound to finish
		return
	_last_side = -1.0 if randf() < 0.5 else 1.0
	_whisper(_whisper_voice, _last_side, 0.0)
	# The pause is counted from the end of this voice, so long lines never run into the next.
	_whisper_timer = _whisper_voice.stream.get_length() + randf_range(whisper_every.x, whisper_every.y)
	if randf() < whisper_answer_chance:
		_answer_timer = randf_range(1.2, 2.5)


## One whisper: starts on one side of you and slowly drifts around behind you to the other.
func _whisper(voice: AudioStreamPlayer2D, side: float, extra_db: float) -> void:
	# Shuffled: every line plays once before any comes again, never the same twice in a row.
	if _whisper_bag.is_empty():
		_whisper_bag = _whispers.duplicate()
		_whisper_bag.shuffle()
		if _whisper_bag.size() > 1 and _whisper_bag[-1] == _last_whisper:
			_whisper_bag.push_front(_whisper_bag.pop_back())
	var choice: AudioStream = _whisper_bag.pop_back()
	_last_whisper = choice
	voice.stream = choice
	voice.pitch_scale = randf_range(0.93, 1.02)
	voice.volume_db = whisper_db + extra_db + randf_range(-1.5, 1.0)
	var near := randf_range(whisper_distance.x, whisper_distance.y)
	var start := Vector2(side * near, randf_range(-100.0, 0.0))
	var end := Vector2(-side * near * randf_range(0.3, 0.8), randf_range(-140.0, -40.0))
	_drifts = _drifts.filter(func(d): return d[0] != voice)
	_drifts.append([voice, start, end, 0.0])
	voice.global_position = _player.global_position + start
	voice.play()


## Your whisper, faint and far away in the background: it starts on one side of you and slowly
## drifts around behind you. It waits while one of the voices is speaking, so they never overlap.
func _background_whisper(delta: float) -> void:
	if _bg_whisper == null:
		return
	if _whispers.is_empty():
		_update_drifts(delta)  # (otherwise _whisper_sounds already moves it)
	if _bg_whisper.playing:
		return
	_bg_whisper_timer -= delta
	if _bg_whisper_timer > 0.0:
		return
	if _whisper_voice.playing or _answer_voice.playing:
		_bg_whisper_timer = 2.0
		return
	var side := -1.0 if randf() < 0.5 else 1.0
	var far := randf_range(background_whisper_distance.x, background_whisper_distance.y)
	var start := Vector2(side * far, randf_range(-160.0, -40.0))
	var end := Vector2(-side * far * randf_range(0.4, 0.9), randf_range(-200.0, -80.0))
	_bg_whisper.pitch_scale = randf_range(0.92, 1.03)
	_bg_whisper.volume_db = background_whisper_db + randf_range(-2.0, 1.0)
	_drifts = _drifts.filter(func(d): return d[0] != _bg_whisper)
	_drifts.append([_bg_whisper, start, end, 0.0])
	_bg_whisper.global_position = _player.global_position + start
	_bg_whisper.play()
	_bg_whisper_timer = randf_range(background_whisper_every.x, background_whisper_every.y)


func _update_drifts(delta: float) -> void:
	for d in _drifts:
		var voice: AudioStreamPlayer2D = d[0]
		if not voice.playing or voice.stream == null:
			continue
		d[3] += delta * voice.pitch_scale
		var t := clampf(float(d[3]) / voice.stream.get_length(), 0.0, 1.0)
		voice.global_position = _player.global_position + (d[1] as Vector2).lerp(d[2], t * t * (3.0 - 2.0 * t))


func _creepy_sounds(delta: float) -> void:
	if _creepy.is_empty():
		return
	_creepy_timer -= delta
	if _creepy_timer > 0.0:
		return
	if is_instance_valid(_whisper_voice) and _whisper_voice.playing:
		_creepy_timer = 3.0  # let the whisper finish first
		return
	_creepy_timer = randf_range(creepy_every.x, creepy_every.y)
	var choice := _creepy.pick_random() as String
	if choice == _last_creepy and _creepy.size() > 1:
		choice = _creepy.pick_random()
	_last_creepy = choice
	_creepy_voice.stream = load(choice)
	_creepy_voice.pitch_scale = randf_range(0.88, 1.05)
	var side := -1.0 if randf() < 0.5 else 1.0
	_creepy_voice.global_position = _player.global_position + Vector2(side * randf_range(0.4, 1.0) * creepy_spread, randf_range(-150.0, 50.0))
	_creepy_voice.play()


# ------------------------------------------------------------------ her

func _footsteps(delta: float) -> void:
	var on_floor := _player.is_on_floor()
	var x := _player.global_position.x
	var moved := absf(x - _last_x)
	_last_x = x
	var dashing := _is_dashing()
	if on_floor and not dashing and moved < 40.0:  # (a respawn jumps far: no step)
		_walked += moved
		if _walked >= stride:
			_walked = 0.0
			_step(0.0)
	# Jump: she left the floor going up.
	if _was_on_floor and not on_floor and _player.velocity.y < -200.0 and not _jumps.is_empty():
		_jump_player.stream = _jumps.pick_random()
		_jump_player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
		_jump_player.volume_db = jump_db + randf_range(-1.5, 0.5)
		_jump_player.play()
	if not on_floor:
		_air_time += delta
	elif not _was_on_floor and _air_time > 0.15:
		_step(3.0)  # landing: a little fuller, still soft
		_walked = 0.0
	if on_floor:
		_air_time = 0.0
	_was_on_floor = on_floor


func _step(extra_db: float) -> void:
	_step_player.stream = _steps.pick_random()
	_step_player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	_step_player.volume_db = footsteps_db + extra_db + randf_range(-1.5, 1.0)
	_step_player.play()


func _is_dashing() -> bool:
	return _player.has_method("is_invulnerable") and bool(_player.call("is_invulnerable"))


func _dash() -> void:
	var dashing := _is_dashing()
	if dashing and not _was_dashing:
		_play("dash", 1.0 + randf_range(-0.03, 0.03))
	_was_dashing = dashing


func _orb_sounds() -> void:
	if not is_instance_valid(_orb):
		return
	var now := {
		"active": bool(_orb.get("is_active")),
		"placing": bool(_orb.get("is_placing")),
		"recalling": bool(_orb.get("is_recalling")),
	}
	if not _orb_state.is_empty():
		if now.active and not _orb_state.active:
			_play("orb_summon")
		elif not now.active and _orb_state.active:
			_play("orb_dismiss")
		if now.placing and not _orb_state.placing:
			_play("orb_place")
		if now.recalling and not _orb_state.recalling:
			_play("orb_recall")
	_orb_state = now


func _play(sound: String, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _sfx[sound]
	p.pitch_scale = pitch
	p.play()


# ------------------------------------------------------------------ crows

func _add_crow(crow: Node) -> void:
	var voice := AudioStreamPlayer2D.new()
	voice.stream = _crow_stream()
	voice.bus = "SFX"
	voice.volume_db = crow_db
	voice.max_distance = 2200.0
	voice.attenuation = 1.2
	crow.add_child(voice)
	var entry := {"node": crow, "voice": voice, "seen": false, "cooldown": 0.0, "waiting": false, "pending": -1.0}
	# The crow that flies past once (an animation) waits until you can see it.
	if crow is AnimatedSprite2D and not _on_screen((crow as Node2D).global_position, 0.0):
		crow.call("stop")
		crow.set("frame", 0)
		crow.set("visible", false)
		entry.waiting = true
	_crows.append(entry)


func _crow_sounds(delta: float) -> void:
	for entry in _crows:
		var crow: Node2D = entry.node
		if not is_instance_valid(crow):
			continue
		entry.cooldown = maxf(0.0, entry.cooldown - delta)
		if entry.waiting:
			if _on_screen(crow.global_position, -120.0):
				entry.waiting = false
				crow.visible = true
				crow.set("frame", 0)
				crow.call("play", "fly")
			else:
				continue
		var seen := crow.is_visible_in_tree() and _on_screen(crow.global_position, -40.0)
		# Just flew into view: it calls after a short moment.
		if seen and not entry.seen and entry.cooldown <= 0.0:
			entry.pending = randf_range(crow_delay.x, crow_delay.y)
			entry.cooldown = crow_cooldown
		entry.seen = seen
		if entry.pending >= 0.0:
			entry.pending -= delta
			if entry.pending < 0.0:
				entry.voice.stream = _crow_stream()
				entry.voice.pitch_scale = randf_range(0.94, 1.04)
				entry.voice.volume_db = crow_db + randf_range(-2.0, 1.0)
				entry.voice.play()
				# ...and others answer from behind you.
				_behind_queue.append(randf_range(behind_delay.x, behind_delay.y))
				if randf() < second_behind_chance:
					_behind_queue.append(randf_range(behind_delay.y, behind_delay.y + 2.5))
				_behind_side = -signf(crow.global_position.x - _player.global_position.x)
	for i in range(_behind_queue.size() - 1, -1, -1):
		_behind_queue[i] -= delta
		if _behind_queue[i] <= 0.0:
			_behind_queue.remove_at(i)
			_call_from_behind(_behind_side)
	# Somewhere far away in the forest...
	_distant_timer -= delta
	if _distant_timer <= 0.0:
		_distant_timer = randf_range(distant_crow_every.x, distant_crow_every.y)
		_call_from_behind(-1.0 if randf() < 0.5 else 1.0)


## The crow sound, a random one each time: your recording made creepy (crow_call_1..4),
## or else the made-up crow_caw.wav.
func _crow_stream() -> AudioStream:
	if not _calls.is_empty():
		return _calls.pick_random()
	return load(DIR + "crow_caw.wav")


## A crow far away on one side of you (side -1 = left, 1 = right), a bit above.
func _call_from_behind(side: float) -> void:
	if _behind.is_empty() or not is_instance_valid(_player):
		return
	if side == 0.0:
		side = -1.0
	_behind_voice.stream = _behind.pick_random()
	_behind_voice.pitch_scale = randf_range(0.9, 1.03)
	_behind_voice.volume_db = behind_db + randf_range(-3.0, 0.0)
	_behind_voice.global_position = _player.global_position + Vector2(side * behind_distance * randf_range(0.8, 1.2), randf_range(-260.0, -80.0))
	_behind_voice.play()


## All files called name1.wav, name2.wav ... (name = "footstep_" etc.).
func _numbered(prefix: String) -> Array[AudioStream]:
	var list: Array[AudioStream] = []
	for n in range(1, 30):
		if ResourceLoader.exists(DIR + "%s%d.wav" % [prefix, n]):
			list.append(load(DIR + "%s%d.wav" % [prefix, n]))
	return list


## True when a point is inside the camera view (margin > 0 = a bit outside counts too).
func _on_screen(point: Vector2, margin: float) -> bool:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return false
	var size := get_viewport().get_visible_rect().size / camera.zoom
	var rect := Rect2(camera.get_screen_center_position() - size * 0.5, size).grow(margin)
	return rect.has_point(point)


# ------------------------------------------------------------------ helpers

## When the level closes (quitting, or reloading after you die), stop every sound of the level
## that is still playing (the ambience loops above all) and let go of it. Otherwise Godot
## reports the sounds as leaked at exit. Sounds outside the level (menus) are not touched.
func _exit_tree() -> void:
	var level := get_parent() if get_parent() else self
	for node in level.find_children("*", "", true, false):
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
			node.stop()
			node.set("stream", null)


func _make_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")


func _player_node(bus: String, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = volume
	add_child(p)
	return p


func _loop(path: String, bus: String, volume: float) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		return
	stream = stream.duplicate() as AudioStream
	var wav := stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	elif "loop" in stream:
		stream.set("loop", true)  # .ogg and .mp3
	var p := _player_node(bus, volume)
	p.stream = stream
	p.play()
