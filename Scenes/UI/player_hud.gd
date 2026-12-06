extends Control

@export var orb_sanity_drain_per_second := 5.5
@export var crate_sanity_drain_per_second := 5.0
@export var sanity_recovery_per_second := 8.0
@export var sanity_recovery_delay := 2.0
@export_range(1.0, 500.0, 1.0) var max_health := 100.0
@export var recovery_flower_texture: Texture2D
@export_range(1.0, 1.15) var orb_zoom_multiplier := 1.06
@export_range(0.75, 1.0) var dash_zoom_multiplier := 0.9
@export_range(0.0, 0.3) var orb_vignette_strength := 0.16
@export var screen_effect_smoothing := 8.0

@onready var sanity_fill_material: ShaderMaterial = $SanityFill.material as ShaderMaterial
@onready var flower_glow_material: ShaderMaterial = $FlowerParticles.material as ShaderMaterial
@onready var health_loss_material: ShaderMaterial = $HealthLoss.material as ShaderMaterial
@onready var flower_particles: GPUParticles2D = $FlowerParticles
@onready var particle_material: ParticleProcessMaterial = flower_particles.process_material as ParticleProcessMaterial
@onready var vignette_material: ShaderMaterial = $"../Vignette".material as ShaderMaterial
@onready var elapsed_time_label: Label = $"../ElapsedTime"
@onready var elapsed_timer: Timer = $ElapsedTimer
@onready var damage_outline: ColorRect = $"../DamageOutline"

var sanity := 100.0
var health := 100.0
var time_since_orb_removed := 0.0
var depletion_flower_texture: Texture2D
var normal_camera_zoom := Vector2.ONE
var camera_zoom_initialized := false
var current_vignette_strength := 0.0
var flower_glow_phase := 0.0
var elapsed_seconds := 0
var damage_outline_tween: Tween
var is_dead := false
var is_ending := false
var death_canvas: CanvasLayer
var death_screen: Control
var grayscale_overlay: ColorRect
var death_wipe: Control
var death_title: Label
var death_started_msec := 0
var ending_started_msec := 0

const DEATH_WIPE_SCRIPT := preload("res://Scenes/UI/death_wipe.gd")
const DEATH_FONT := "res://mending/Mending.otf"
const DEATH_GRAYSCALE_DURATION := 0.35
const DEATH_GRAYSCALE_FADE_DURATION := 0.35
const DEATH_WIPE_DURATION := 2.4
const DEATH_BLACK_HOLD_DURATION := 0.15
const DEATH_TITLE_DELAY := 0.7
const DEATH_TITLE_FADE_DURATION := 0.9
const DEATH_SPLATTER_HOLD_DURATION := 1.82
const ENDING_WIPE_DURATION := 1.75
const ENDING_WHITE_HOLD_DURATION := 0.2

func _ready() -> void:
	# Keep this controller active so it can advance the death sequence during the pause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	elapsed_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	flower_particles.process_mode = Node.PROCESS_MODE_PAUSABLE
	var player := get_tree().get_first_node_in_group("Player")
	if player != null and player.has_signal("damaged_percent"):
		player.connect("damaged_percent", _on_player_damaged_percent)
	health = max_health
	damage_outline.material.set_shader_parameter("strength", 0.0)
	flower_glow_material.set_shader_parameter("strength", 0.0)
	depletion_flower_texture = flower_particles.texture
	flower_particles.emitting = false
	_create_death_screen()
	_update_health_bar_uv_region()
	_update_sanity_fill()
	_update_health_bar()
	elapsed_time_label.text = "Time: 0:00"
	elapsed_timer.timeout.connect(_on_elapsed_timer_timeout)
	elapsed_timer.start()
	_connect_end_doors.call_deferred()

func _on_player_damaged_percent(percent: float) -> void:
	if is_dead or is_ending:
		return
	_flash_damage_outline()
	var damage_amount := max_health * clampf(percent, 0.0, 100.0) / 100.0
	health = maxf(0.0, health - damage_amount)
	_update_health_bar()
	_sync_low_health_state(get_tree().get_first_node_in_group("Player"))
	if is_zero_approx(health):
		_show_death_screen()

func _create_death_screen() -> void:
	death_canvas = CanvasLayer.new()
	death_canvas.name = "DeathCanvas"
	death_canvas.layer = 200
	death_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(death_canvas)
	get_viewport().size_changed.connect(_resize_death_screen)

	death_screen = Control.new()
	death_screen.name = "DeathScreen"
	death_screen.position = Vector2.ZERO
	death_screen.size = get_viewport().get_visible_rect().size
	death_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	death_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_screen.visible = false
	death_canvas.add_child(death_screen)

	grayscale_overlay = ColorRect.new()
	grayscale_overlay.name = "GrayscaleFreeze"
	grayscale_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grayscale_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grayscale_shader := Shader.new()
	grayscale_shader.code = "shader_type canvas_item;\nuniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;\nvoid fragment() {\n\tvec4 scene = texture(screen_texture, SCREEN_UV);\n\tfloat luminance = dot(scene.rgb, vec3(0.2126, 0.7152, 0.0722));\n\tCOLOR = vec4(vec3(luminance), COLOR.a);\n}"
	var grayscale_material := ShaderMaterial.new()
	grayscale_material.shader = grayscale_shader
	grayscale_overlay.material = grayscale_material
	grayscale_overlay.visible = false
	death_screen.add_child(grayscale_overlay)

	death_wipe = DEATH_WIPE_SCRIPT.new() as Control
	death_wipe.name = "ExpandingBlackout"
	death_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_screen.add_child(death_wipe)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_screen.add_child(center)

	death_title = Label.new()
	death_title.text = "GAME OVER"
	death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_title.add_theme_font_override("font", load(DEATH_FONT))
	death_title.add_theme_font_size_override("font_size", 88)
	death_title.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	death_title.add_theme_color_override("font_outline_color", Color(0.015, 0.012, 0.018))
	death_title.add_theme_constant_override("outline_size", 10)
	death_title.modulate.a = 0.0
	center.add_child(death_title)

func _resize_death_screen() -> void:
	if is_instance_valid(death_screen):
		death_screen.size = get_viewport().get_visible_rect().size

func _show_death_screen() -> void:
	if is_dead or is_ending:
		return
	is_dead = true
	death_started_msec = 0
	var player := get_tree().get_first_node_in_group("Player")
	var finished_callback := Callable(self, "_on_player_death_animation_finished")
	if is_instance_valid(player) and player.has_method("play_death_animation") and player.has_signal("death_animation_finished"):
		if not player.is_connected("death_animation_finished", finished_callback):
			player.connect("death_animation_finished", finished_callback, CONNECT_ONE_SHOT)
		if bool(player.call("play_death_animation")):
			get_tree().paused = true
			return
		if player.is_connected("death_animation_finished", finished_callback):
			player.disconnect("death_animation_finished", finished_callback)
	get_tree().paused = true
	_on_player_death_animation_finished()

func _on_player_death_animation_finished() -> void:
	await get_tree().create_timer(DEATH_SPLATTER_HOLD_DURATION, true).timeout
	if not is_dead:
		return
	death_started_msec = Time.get_ticks_msec()
	death_screen.visible = true
	grayscale_overlay.visible = true
	death_wipe.call("set_wipe_color", Color(0.003, 0.002, 0.005))
	death_wipe.call("set_progress", 0.0)
	death_title.modulate.a = 0.0
func _update_death_sequence() -> void:
	var elapsed := float(Time.get_ticks_msec() - death_started_msec) / 1000.0
	if elapsed < DEATH_GRAYSCALE_DURATION:
		grayscale_overlay.visible = true
		grayscale_overlay.modulate.a = 1.0
		death_wipe.call("set_progress", 0.0)
		death_title.modulate.a = 0.0
		return

	var transition_elapsed := elapsed - DEATH_GRAYSCALE_DURATION
	grayscale_overlay.visible = transition_elapsed < DEATH_GRAYSCALE_FADE_DURATION
	grayscale_overlay.modulate.a = 1.0 - smoothstep(
		0.0, DEATH_GRAYSCALE_FADE_DURATION, transition_elapsed
	)
	var wipe_progress := clampf(transition_elapsed / DEATH_WIPE_DURATION, 0.0, 1.0)
	# Ease-in curve: the soft black edge starts gently, then expands to cover every corner.
	death_wipe.call("set_progress", wipe_progress * wipe_progress)
	death_title.modulate.a = clampf((transition_elapsed - DEATH_TITLE_DELAY) / DEATH_TITLE_FADE_DURATION, 0.0, 1.0)
	if transition_elapsed >= DEATH_WIPE_DURATION + DEATH_BLACK_HOLD_DURATION:
		_finish_death_sequence()


func _finish_death_sequence() -> void:
	# MyChanges/Respawn reloads the whole level from the last checkpoint, so everything
	# (platforms, steps, boxes, monsters) starts again from scratch.
	var restarter := get_tree().get_first_node_in_group("LevelRestarter")
	if is_instance_valid(restarter) and restarter.has_method("restart_level"):
		get_tree().paused = false
		# The death screen hangs off the root, outside the level: free it, or every reload
		# would leave one more behind.
		if is_instance_valid(death_canvas):
			death_canvas.queue_free()
		restarter.call("restart_level")
		return
	var player := get_tree().get_first_node_in_group("Player")
	if is_instance_valid(player) and player.has_method("respawn_at_start"):
		player.call("respawn_at_start")
	health = max_health
	sanity = 100.0
	time_since_orb_removed = 0.0
	flower_particles.emitting = false
	_update_health_bar()
	_update_sanity_fill()
	death_screen.visible = false
	grayscale_overlay.visible = false
	death_wipe.call("set_progress", 0.0)
	death_title.modulate.a = 0.0
	is_dead = false
	get_tree().paused = false


func _connect_end_doors() -> void:
	for door in get_tree().get_nodes_in_group("EndDoors"):
		if door.has_signal("door_crossed") and not door.is_connected("door_crossed", _show_ending_screen):
			door.connect("door_crossed", _show_ending_screen)


func _show_ending_screen() -> void:
	if is_dead or is_ending:
		return
	is_ending = true
	ending_started_msec = Time.get_ticks_msec()
	death_screen.visible = true
	grayscale_overlay.visible = false
	death_wipe.call("set_wipe_color", Color.WHITE)
	death_wipe.call("set_progress", 0.0)
	death_title.text = "THE END"
	death_title.add_theme_color_override("font_color", Color(0.055, 0.045, 0.06))
	death_title.add_theme_color_override("font_outline_color", Color.WHITE)
	death_title.add_theme_constant_override("outline_size", 6)
	death_title.modulate.a = 0.0
	get_tree().paused = true


func _update_ending_sequence() -> void:
	var elapsed := float(Time.get_ticks_msec() - ending_started_msec) / 1000.0
	var progress := clampf(elapsed / ENDING_WIPE_DURATION, 0.0, 1.0)
	death_wipe.call("set_progress", progress * progress)
	death_title.modulate.a = clampf(elapsed / 0.45, 0.0, 1.0)
	if elapsed >= ENDING_WIPE_DURATION + ENDING_WHITE_HOLD_DURATION:
		death_wipe.call("set_progress", 1.0)
		death_title.modulate.a = 1.0

func _flash_damage_outline() -> void:
	if damage_outline_tween != null and damage_outline_tween.is_running():
		damage_outline_tween.kill()
	damage_outline.material.set_shader_parameter("strength", 1.0)
	damage_outline_tween = create_tween()
	damage_outline_tween.tween_method(_set_damage_outline_strength, 1.0, 0.0, 0.4)

func _set_damage_outline_strength(value: float) -> void:
	damage_outline.material.set_shader_parameter("strength", value)

func _on_elapsed_timer_timeout() -> void:
	elapsed_seconds += 1
	var minutes := floori(elapsed_seconds / 60.0)
	var seconds := elapsed_seconds % 60
	elapsed_time_label.text = "Time: %d:%02d" % [minutes, seconds]
func _process(delta: float) -> void:
	if is_dead:
		if death_started_msec > 0:
			_update_death_sequence()
		return
	if is_ending:
		_update_ending_sequence()
		return
	if get_tree().paused:
		return
	var orb_is_active := false
	var orb_is_placed := false
	var orb_is_in_holder := false
	var camera: Camera2D
	var player := get_tree().get_first_node_in_group("Player")
	if player != null:
		var orb := player.get_node_or_null("Orb")
		if orb != null:
			orb_is_active = bool(orb.get("is_active"))
			orb_is_placed = bool(orb.get("is_placed"))
			var receiver := orb.get("placed_platform") as Node2D
			orb_is_in_holder = orb_is_placed and receiver != null and (receiver.is_in_group("OrbCrates") or receiver.is_in_group("OrbPlatforms"))
		camera = player.get_node_or_null("Camera2D") as Camera2D

	var dash_is_active := player != null and float(player.get("dash_duration_remaining")) > 0.0
	_update_screen_effects(delta, orb_is_active, dash_is_active, camera)

	var sanity_is_changing := false
	if orb_is_placed:
		time_since_orb_removed = 0.0
		if sanity > 0.0:
			var drain_rate: float = crate_sanity_drain_per_second if orb_is_in_holder else orb_sanity_drain_per_second
			sanity = maxf(0.0, sanity - drain_rate * delta)
			sanity_is_changing = true
			flower_particles.texture = depletion_flower_texture
			particle_material.color = Color(1.0, 0.92, 0.68, 1.0)
	elif sanity < 100.0:
		time_since_orb_removed += delta
		if time_since_orb_removed >= sanity_recovery_delay:
			sanity = minf(100.0, sanity + sanity_recovery_per_second * delta)
			sanity_is_changing = true
			flower_particles.texture = recovery_flower_texture
			particle_material.color = Color(1.0, 1.0, 1.0, 1.0)

	flower_particles.emitting = sanity_is_changing
	if sanity_is_changing:
		flower_particles.position.x = lerpf(
			605.0,
			240.0,
			(100.0 - sanity) / 100.0
		)
		flower_particles.position.y = 115.0

	_update_flower_glow(delta, sanity_is_changing)
	_update_sanity_fill()
	_sync_low_health_state(player)
	if is_zero_approx(sanity):
		_show_death_screen()

func _update_screen_effects(delta: float, orb_is_active: bool, dash_is_active: bool, camera: Camera2D) -> void:
	var blend := 1.0 - exp(-screen_effect_smoothing * delta)
	var target_vignette_strength := orb_vignette_strength if orb_is_active else 0.0
	current_vignette_strength = lerpf(
		current_vignette_strength,
		target_vignette_strength,
		blend
	)
	vignette_material.set_shader_parameter("strength", current_vignette_strength)

	if camera == null:
		return
	if not camera_zoom_initialized:
		normal_camera_zoom = camera.zoom
		camera_zoom_initialized = true

	var target_zoom_multiplier := 1.0
	if dash_is_active:
		target_zoom_multiplier = dash_zoom_multiplier
	elif orb_is_active:
		target_zoom_multiplier = orb_zoom_multiplier
	var target_zoom := normal_camera_zoom * target_zoom_multiplier
	camera.zoom = camera.zoom.lerp(target_zoom, blend)

func _update_flower_glow(delta: float, particles_active: bool) -> void:
	if sanity >= 40.0 or not particles_active:
		flower_glow_phase = 0.0
		flower_glow_material.set_shader_parameter("strength", 0.0)
		return
	flower_glow_phase = fposmod(flower_glow_phase + delta * TAU * 1.35, TAU)
	var pulse := 0.5 + 0.5 * sin(flower_glow_phase)
	var strength := lerpf(0.25, 1.0, pulse)
	flower_glow_material.set_shader_parameter("strength", strength)

func _update_sanity_fill() -> void:
	var depletion := clampf((100.0 - sanity) / 100.0, 0.0, 1.0)
	sanity_fill_material.set_shader_parameter("depletion", depletion)

func _update_health_bar() -> void:
	var health_fraction := clampf(health / max_health, 0.0, 1.0)
	health_loss_material.set_shader_parameter("health_fraction", health_fraction)

func _update_health_bar_uv_region() -> void:
	var health_texture := $HealthLoss.texture as AtlasTexture
	if health_texture == null or health_texture.atlas == null:
		return
	var atlas_size := health_texture.atlas.get_size()
	var region := health_texture.region
	var uv_start := region.position.x / atlas_size.x
	var uv_end := (region.position.x + region.size.x) / atlas_size.x
	health_loss_material.set_shader_parameter("uv_x_region", Vector2(uv_start, uv_end))

func _sync_low_health_state(player: Node) -> void:
	if player == null or max_health <= 0.0 or not player.has_method("set_low_health_active"):
		return
	var below_half := health < max_health * 0.5 or sanity < 50.0
	player.call("set_low_health_active", below_half)
