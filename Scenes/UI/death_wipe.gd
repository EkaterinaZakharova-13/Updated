extends Control

const PARTICLE_COUNT := 150
const EDGE_SOFTNESS := 88.0
const EDGE_STEPS := 28

var progress := 0.0
var wipe_color := Color(0.003, 0.002, 0.005)
var _angles := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _radii := PackedFloat32Array()
var _particle_leads := PackedFloat32Array()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6042026
	for i in PARTICLE_COUNT:
		_angles.append(rng.randf_range(0.0, TAU))
		_speeds.append(rng.randf_range(0.97, 1.10))
		_radii.append(rng.randf_range(1.0, 3.8))
		_particle_leads.append(rng.randf_range(0.1, 1.0))
	queue_redraw()


func set_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	queue_redraw()


func set_wipe_color(value: Color) -> void:
	wipe_color = value
	queue_redraw()


func _draw() -> void:
	if progress <= 0.0:
		return

	var center := size * 0.5
	var max_radius := center.length() + EDGE_SOFTNESS * 1.2
	var radius := max_radius * progress
	# Layered translucent circles create a soft radial falloff instead of a hard-edged blot.
	for i in range(EDGE_STEPS, -1, -1):
		var inward := 1.0 - float(i) / float(EDGE_STEPS)
		var ring_radius := maxf(0.0, radius + EDGE_SOFTNESS - inward * EDGE_SOFTNESS * 2.0)
		var darkness := smoothstep(0.0, 1.0, inward)
		draw_circle(center, ring_radius, Color(wipe_color.r, wipe_color.g, wipe_color.b, darkness))

	for i in PARTICLE_COUNT:
		var angle := _angles[i]
		var direction := Vector2(cos(angle), sin(angle))
		var distance := minf(radius * _speeds[i] + EDGE_SOFTNESS * _particle_leads[i], max_radius * 1.04)
		var point := center + direction * distance
		var particle_radius := _radii[i] * (1.0 - progress * 0.18)
		draw_line(
			point - direction * particle_radius * 3.5,
			point,
			Color(wipe_color.r, wipe_color.g, wipe_color.b, 0.62),
			particle_radius * 0.75,
			true
		)
		draw_circle(point, particle_radius, Color(wipe_color.r, wipe_color.g, wipe_color.b, 0.82))
		if i % 5 == 0:
			var highlight := Color.WHITE if wipe_color.get_luminance() > 0.5 else Color(0.12, 0.11, 0.14)
			draw_circle(point, particle_radius * 0.45, Color(highlight.r, highlight.g, highlight.b, 0.32))
