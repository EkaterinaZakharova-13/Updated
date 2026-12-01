extends Node2D

@export_multiline var hint_text := "A / D  Move"
@export_range(0.0, 1000.0, 10.0) var full_opacity_distance := 80.0
@export_range(40.0, 1600.0, 10.0) var invisible_distance := 320.0
@export_range(1.0, 16.0, 0.5) var fade_smoothing := 5.0

@onready var label: Label = $Label

var player: Node2D

func _ready() -> void:
	label.text = hint_text
	modulate.a = 0.0
	player = get_tree().get_first_node_in_group("Player") as Node2D

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Node2D
		if not is_instance_valid(player):
			return

	var distance := global_position.distance_to(player.global_position)
	var target_alpha := 1.0 - smoothstep(full_opacity_distance, invisible_distance, distance)
	var blend := 1.0 - exp(-fade_smoothing * delta)
	modulate.a = lerpf(modulate.a, target_alpha, blend)