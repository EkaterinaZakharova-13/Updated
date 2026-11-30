extends Node2D

@export var pressure_plate_path: NodePath
@export_range(0.2, 2.0, 0.05) var animation_duration := 0.65
@export_range(15.0, 110.0, 1.0) var opening_angle_degrees := 72.0

@onready var left_hinge: Node2D = $LeftHinge
@onready var right_hinge: Node2D = $RightHinge

var _animation: Tween

func _ready() -> void:
	var plate := get_node_or_null(pressure_plate_path)
	if plate == null:
		push_warning("Glass dome pressure plate was not found: %s" % pressure_plate_path)
		return
	plate.pressed.connect(_open)
	plate.released.connect(_close)

func _open() -> void:
	_animate(true)

func _close() -> void:
	_animate(false)

func _animate(open: bool) -> void:
	if _animation != null and _animation.is_running():
		_animation.kill()
	_animation = create_tween().set_parallel(true)
	_animation.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var angle := deg_to_rad(opening_angle_degrees) if open else 0.0
	var left_alpha := 0.72 if open else 1.0
	var right_alpha := 0.72 if open else 1.0
	_animation.tween_property(left_hinge, "rotation", -angle, animation_duration)
	_animation.tween_property(right_hinge, "rotation", angle, animation_duration)
	_animation.tween_property(left_hinge, "modulate:a", left_alpha, animation_duration)
	_animation.tween_property(right_hinge, "modulate:a", right_alpha, animation_duration)
