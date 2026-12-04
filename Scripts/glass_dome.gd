extends Node2D

signal key_collected

@export var pressure_plate_path: NodePath
@export var return_barrier_path: NodePath
@export_range(0.2, 2.0, 0.05) var animation_duration := 0.65
@export_range(15.0, 110.0, 1.0) var opening_angle_degrees := 72.0

@onready var left_hinge: Node2D = $LeftHinge
@onready var right_hinge: Node2D = $RightHinge
@onready var collectible: Area2D = $Collectible

var _animation: Tween
var _item_collected := false
var _return_barrier: StaticBody2D

func _ready() -> void:
	collectible.body_entered.connect(_on_collectible_body_entered)
	if not return_barrier_path.is_empty():
		_return_barrier = get_node_or_null(return_barrier_path) as StaticBody2D
	if _return_barrier != null:
		_return_barrier.visible = false
		var barrier_shape := _return_barrier.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if barrier_shape != null:
			barrier_shape.disabled = true
	elif not return_barrier_path.is_empty():
		push_warning("Ground17 return barrier was not found: %s" % return_barrier_path)
	var plate := get_node_or_null(pressure_plate_path)
	if plate == null:
		push_warning("Glass dome pressure plate was not found: %s" % pressure_plate_path)
		return
	plate.pressed.connect(_open)
	plate.released.connect(_close)

func _on_collectible_body_entered(body: Node2D) -> void:
	if _item_collected or not body.is_in_group("Player"):
		return
	_item_collected = true
	collectible.set_deferred("monitoring", false)
	collectible.visible = false
	key_collected.emit()
	if _return_barrier == null:
		return
	_return_barrier.visible = true
	var barrier_shape := _return_barrier.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if barrier_shape != null:
		barrier_shape.set_deferred("disabled", false)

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
