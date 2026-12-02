extends StaticBody2D

signal door_crossed

@export var key_source_path: NodePath
@export_range(32.0, 240.0, 8.0) var trigger_radius := 128.0
@export_range(0.2, 2.0, 0.1) var open_duration := 0.8

@onready var door_collision: CollisionShape2D = $CollisionShape2D
@onready var approach_area: Area2D = $ApproachArea
@onready var door_leaf: Node2D = $Visuals/DoorLeaf

var _key_collected := false
var _is_open := false
var _is_opening := false
var _finish_emitted := false
var _side_before_open := -1.0
var _nearby_players: Array[Node2D] = []


func _ready() -> void:
	approach_area.body_entered.connect(_on_body_entered)
	approach_area.body_exited.connect(_on_body_exited)
	var shape := approach_area.get_node("CollisionShape2D") as CollisionShape2D
	var circle := shape.shape.duplicate() as CircleShape2D
	circle.radius = trigger_radius
	shape.shape = circle

	var key_source := get_node_or_null(key_source_path)
	if key_source != null and key_source.has_signal("key_collected"):
		key_source.connect("key_collected", _on_key_collected)
	else:
		push_warning("Key door could not find its key source: %s" % key_source_path)

	var player := get_tree().get_first_node_in_group("Player") as Node2D
	if player != null and approach_area.overlaps_body(player):
		_nearby_players.append(player)
		_try_open()


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("Player") or _nearby_players.has(body):
		return
	_nearby_players.append(body)
	_try_open()


func _on_body_exited(body: Node2D) -> void:
	_nearby_players.erase(body)


func _on_key_collected() -> void:
	_key_collected = true
	_try_open()


func _try_open() -> void:
	if not _key_collected or _is_open or _is_opening or _nearby_players.is_empty():
		return
	_is_opening = true
	var player := _nearby_players[0]
	_side_before_open = signf(player.global_position.x - global_position.x)
	if is_zero_approx(_side_before_open):
		_side_before_open = -1.0
	door_collision.set_deferred("disabled", true)
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(door_leaf, "position:x", 82.0, open_duration)
	tween.set_parallel(false)
	tween.tween_callback(_finish_open)


func _finish_open() -> void:
	_is_opening = false
	_is_open = true
	_check_for_crossing()


func _physics_process(_delta: float) -> void:
	if _is_open:
		_check_for_crossing()


func _check_for_crossing() -> void:
	if _finish_emitted:
		return
	for player in _nearby_players:
		if not is_instance_valid(player):
			continue
		var offset := player.global_position - global_position
		if absf(offset.y) > 90.0:
			continue
		var side := signf(offset.x)
		if not is_zero_approx(side) and side != _side_before_open and absf(offset.x) >= 42.0:
			_finish_emitted = true
			door_crossed.emit()
			return
