extends StaticBody2D
## MyChanges/Sloth: a gate of thorny trees that sinks into the ground while all its
## pressure plates are held down, and grows back when one is let go.
## `linger`: it stays open that long after a plate is let go (time to bring the crate along).
## `open_for`: a quick gate. It opens only for a moment each time the plates go down, then
## grows back even while they stay down: dash through.

const TREE := preload("res://Assets/Block_tree.png")

@export var height := 260.0
@export var open_time := 1.1
@export var linger := 0.0
@export var open_for := 0.0

var plates: Array[Node] = []
var _shape: CollisionShape2D
var _art: Node2D
var _open := 0.0
var _sound: AudioStreamPlayer2D
var _was_open := false
var _was_pressed := false
var _left := 0.0


func _ready() -> void:
	add_to_group("LayerAgnostic")
	add_to_group("LayerCollider")
	collision_layer = 7
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40.0, height)
	_shape.shape = rect
	_shape.position = Vector2(0.0, -height * 0.5)
	add_child(_shape)

	# Two twisted trees grown together. Opening, they wither down into the ground.
	_art = Node2D.new()
	add_child(_art)
	for i in 2:
		var tree := Sprite2D.new()
		tree.texture = TREE
		var s := (height + 30.0) / TREE.get_height()
		tree.scale = Vector2(s * (1.0 if i == 0 else -0.85), s * (1.0 if i == 0 else 0.92))
		tree.offset = Vector2(0.0, -TREE.get_height() * 0.5)
		tree.position = Vector2(-8.0 + 18.0 * i, 4.0)
		tree.modulate = Color(0.62, 0.66, 0.78) if i == 0 else Color(0.45, 0.5, 0.62)
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art.add_child(tree)
	z_as_relative = false
	z_index = 1400

	_sound = AudioStreamPlayer2D.new()
	_sound.stream = load("res://MyChanges/Sound/platform_appear.wav")
	_sound.volume_db = -6.0
	_sound.pitch_scale = 0.6
	add_child(_sound)


func _physics_process(delta: float) -> void:
	var pressed := not plates.is_empty()
	for plate in plates:
		if not is_instance_valid(plate) or not bool(plate.get("_is_pressed")):
			pressed = false
			break
	_left = maxf(0.0, _left - delta)
	var want_open := pressed
	if open_for > 0.0:
		if pressed and not _was_pressed:
			_left = open_time + open_for
		want_open = _left > 0.0
	elif linger > 0.0:
		if _was_pressed and not pressed:
			_left = linger
		want_open = pressed or _left > 0.0
	_was_pressed = pressed
	# Never close on top of the player or a crate.
	if not want_open and _open > 0.0 and (_player_inside() or _crate_inside()):
		want_open = true
	_open = move_toward(_open, 1.0 if want_open else 0.0, delta / open_time)
	_art.scale = Vector2(1.0 + 0.15 * _open, maxf(0.02, 1.0 - _open))
	_art.modulate.a = 1.0 - 0.7 * _open
	_shape.set_deferred("disabled", _open > 0.85)
	if want_open != _was_open:
		_was_open = want_open
		_sound.play()


func _player_inside() -> bool:
	var player := get_tree().get_first_node_in_group("Player") as Node2D
	if player == null:
		return false
	return absf(player.global_position.x - global_position.x) < 34.0 \
			and player.global_position.y > global_position.y - height - 10.0


func _crate_inside() -> bool:
	for crate in get_tree().get_nodes_in_group("OrbCrates"):
		if absf((crate as Node2D).global_position.x - global_position.x) < 50.0:
			return true
	return false
