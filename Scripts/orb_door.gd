extends Node2D

@export var activation_platform_path: NodePath
@export_range(0.5, 10.0, 0.1) var transition_duration := 4.0
@export_range(0.5, 15.0, 0.1) var closing_duration := 8.0
@export var door_height := 248.0

@onready var door_leaf: AnimatableBody2D = $DoorLeaf
@onready var door_shape: CollisionShape2D = $DoorLeaf/CollisionShape2D

var _platform: Node
var _tween: Tween
var _is_open := false
var _close_pending := false

func _ready() -> void:
	_platform = get_node_or_null(activation_platform_path)
	if _platform == null:
		push_warning("Orb door could not find its activation platform: %s" % activation_platform_path)
		return
	if _platform.has_signal("orb_placed"):
		_platform.connect("orb_placed", Callable(self, "open_door"))
	if _platform.has_signal("orb_recalled"):
		_platform.connect("orb_recalled", Callable(self, "close_door"))
	if _platform.get("placed_orb") != null:
		open_door()

func _process(_delta: float) -> void:
	if _close_pending and not _player_in_doorway():
		_animate_closed()

func open_door() -> void:
	_close_pending = false
	if _tween != null and _tween.is_running():
		_tween.kill()
	_is_open = true
	door_shape.set_deferred("disabled", false)
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(door_leaf, "position:y", -door_height, transition_duration)
	_tween.tween_callback(Callable(self, "_finish_open"))

func close_door() -> void:
	if not _is_open:
		return
	if _player_in_doorway():
		_close_pending = true
		return
	_animate_closed()

func _animate_closed() -> void:
	_close_pending = false
	if _tween != null and _tween.is_running():
		_tween.kill()
	_is_open = false
	door_shape.set_deferred("disabled", false)
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(door_leaf, "position:y", 0.0, closing_duration)
	_tween.tween_callback(Callable(self, "_finish_closed"))

func _finish_open() -> void:
	if _is_open:
		door_leaf.position.y = -door_height
		door_shape.set_deferred("disabled", true)

func _finish_closed() -> void:
	if not _is_open:
		door_leaf.position.y = 0.0

func _player_in_doorway() -> bool:
	var player := get_tree().get_first_node_in_group("Player") as Node2D
	if player == null:
		return false
	var offset := player.global_position - global_position
	return absf(offset.x) <= 58.0 and offset.y >= -door_height - 48.0 and offset.y <= 48.0
