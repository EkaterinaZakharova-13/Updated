extends CanvasLayer
## MyChanges/Effects: falling into the water looks like sinking into the deep.
##
## The camera keeps following you down, centred as always. As you go under, the picture fills
## with dark deep water: only a soft, rippling circle of light stays around you, with faint
## wavering light in it, and bubbles rise from you. The deeper you sink the smaller the light
## gets, so the empty space under the level (its edges) is never seen.
## It draws over the level and the darkness, under the HUD and the GAME OVER screen.

const SHADER := preload("res://MyChanges/Effects/sinking.gdshader")

## Below this height (your feet, world y) you start to go under. The lowest floor is at 552.
@export var surface_y := 566.0
## This far below the surface the deep water is complete (px).
@export var full_depth := 150.0
## Size of the light around you (part of the screen height): just under the surface / deep down.
@export var radius_start := 0.42
@export var radius_deep := 0.17
## Your middle is this far above your feet (px).
@export var body_height := 28.0

var _material: ShaderMaterial
var _player: Node2D
var _bubbles: CPUParticles2D


func _ready() -> void:
	layer = 1
	# Keeps rippling while the GAME OVER screen pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	rect.material = _material
	add_child(rect)
	_material.set_shader_parameter("amount", 0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
		if _player == null:
			return
		_make_bubbles()
	var depth := _player.global_position.y - surface_y
	var amount := clampf(depth / full_depth, 0.0, 1.0)
	amount = amount * amount * (3.0 - 2.0 * amount)
	_material.set_shader_parameter("amount", amount)
	if amount <= 0.0:
		_bubbles.emitting = false
		return
	var view := get_viewport().get_visible_rect().size
	var on_screen := _player.get_global_transform_with_canvas() * Vector2(0.0, -body_height)
	_material.set_shader_parameter("center", on_screen / view)
	_material.set_shader_parameter("aspect", view.x / view.y)
	_material.set_shader_parameter("radius", lerpf(radius_start, radius_deep, amount))
	_bubbles.global_position = _player.global_position + Vector2(0.0, -body_height)
	_bubbles.emitting = true


## Small bubbles rising from you while you are under water. They live in the level (not on
## the screen), drawn just in front of you.
func _make_bubbles() -> void:
	if is_instance_valid(_bubbles):
		_bubbles.queue_free()
	var dot := GradientTexture2D.new()
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.85, 0.95, 1.0, 0.9))
	gradient.set_color(1, Color(0.6, 0.8, 1.0, 0.0))
	gradient.add_point(0.6, Color(0.75, 0.9, 1.0, 0.35))
	dot.gradient = gradient
	_bubbles = CPUParticles2D.new()
	_bubbles.texture = dot
	_bubbles.amount = 18
	_bubbles.lifetime = 1.6
	_bubbles.emitting = false
	_bubbles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_bubbles.emission_rect_extents = Vector2(12, 14)
	_bubbles.direction = Vector2(0, -1)
	_bubbles.spread = 18.0
	_bubbles.gravity = Vector2(0, -70)
	_bubbles.initial_velocity_min = 30.0
	_bubbles.initial_velocity_max = 70.0
	_bubbles.scale_amount_min = 0.25
	_bubbles.scale_amount_max = 0.7
	_bubbles.local_coords = false
	_bubbles.z_as_relative = false
	_bubbles.z_index = 4090
	_player.get_parent().add_child(_bubbles)
