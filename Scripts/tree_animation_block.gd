extends AnimatableBody2D

@export var key_source_path: NodePath
@export_range(0.02, 0.5, 0.01) var frame_duration := 0.08
@export_range(0, 13, 1) var collision_start_frame := 5

const FRAMES: Array[Texture2D] = [
	preload("res://Assets/Tree_Animation/fotograma0000.png"),
	preload("res://Assets/Tree_Animation/fotograma0001.png"),
	preload("res://Assets/Tree_Animation/fotograma0002.png"),
	preload("res://Assets/Tree_Animation/fotograma0003.png"),
	preload("res://Assets/Tree_Animation/fotograma0004.png"),
	preload("res://Assets/Tree_Animation/fotograma0005.png"),
	preload("res://Assets/Tree_Animation/fotograma0006.png"),
	preload("res://Assets/Tree_Animation/fotograma0007.png"),
	preload("res://Assets/Tree_Animation/fotograma0008.png"),
	preload("res://Assets/Tree_Animation/fotograma0009.png"),
	preload("res://Assets/Tree_Animation/fotograma0010.png"),
	preload("res://Assets/Tree_Animation/fotograma0011.png"),
	preload("res://Assets/Tree_Animation/fotograma0012.png"),
	preload("res://Assets/Tree_Animation/fotograma0013.png"),
]

@onready var tree_visual: Sprite2D = $TreeVisual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _animation_started := false
var _frame_index := 0
var _frame_elapsed := 0.0


func _ready() -> void:
	tree_visual.texture = FRAMES[0]
	collision_shape.disabled = true
	if key_source_path.is_empty():
		return
	var key_source := get_node_or_null(key_source_path)
	if key_source == null or not key_source.has_signal("key_collected"):
		push_warning("Tree animation key source is missing or has no key_collected signal.")
		return
	key_source.connect("key_collected", _start_animation, CONNECT_ONE_SHOT)


func _start_animation() -> void:
	if _animation_started:
		return
	_animation_started = true


func _process(delta: float) -> void:
	if not _animation_started or _frame_index >= FRAMES.size() - 1:
		return
	_frame_elapsed += delta
	while _frame_elapsed >= frame_duration and _frame_index < FRAMES.size() - 1:
		_frame_elapsed -= frame_duration
		_frame_index += 1
		tree_visual.texture = FRAMES[_frame_index]
		if _frame_index >= collision_start_frame:
			collision_shape.set_deferred("disabled", false)
