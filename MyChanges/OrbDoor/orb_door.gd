extends Node
## MyChanges/OrbDoor: your door drawing instead of the black square of the escape gate (the one
## you open by putting the orb on its platform).
##
## The team's gate (Scripts/escape_door.gd) is not changed and still decides everything: when it
## opens, how long it takes, when you can walk through and when it closes again. This only hides
## its black square and shows your 22 pictures instead, in step with it:
##  - closed: the dark door;
##  - opening (orb placed): the dark door breaks away, and where it is gone you see straight
##    through to what is behind it (no light, nothing white);
##  - open: the door is gone completely;
##  - closed again (orb taken back): the dark door is back.
## Around it stands your door frame, always there (also once the door is open): the short post
## on the left (still) and the tree on the right whose leaves arch over the door, swaying in the
## wind (your 9 tree pictures, one at a time, back and forth).
## Frames: frames/door_N.png (only the dark part of each picture), made by
## Tools/make_door_frames.gd from your pictures in source/; frames/post.png and tree_N.png by
## Tools/make_tree_frames.gd.

const FRAMES := "res://MyChanges/OrbDoor/frames/"
const COUNT := 22
const TREE_COUNT := 9

@export var gate_path: NodePath = ^"../Main/LayerManager/Layer1/EscapeGate"
## Where the door stands: its old place, but on its own little island (added_platforms in
## MyChanges/Platforms); the land starts after it. x = middle of the door, y = island top.
## The team's gate and its three invisible blockers are moved there with it.
@export var door_position := Vector2(2697, 520)
## You walk through between them: the post on the left is drawn just behind you, the tree on
## the right (its trunk is the right root) in front of you, so it hides you as you pass.
@export var frame_in_front := true
## Tree pictures a second while the wind blows it.
@export var wind_fps := 7.0

var _gate: Node2D
var _visual: Node2D
var _door: Sprite2D
var _doors: Array[Texture2D] = []
var _tree: Sprite2D
var _post: Sprite2D
var _player: Node2D
var _trees: Array[Texture2D] = []
var _time := 0.0


func _ready() -> void:
	_gate = get_node_or_null(gate_path) as Node2D
	if _gate == null:
		return
	_move_gate()
	_visual = _gate.get_node_or_null("GateVisual") as Node2D
	if _visual:
		_visual.visible = false  # the black square; the team's script still sizes it
	for i in COUNT:
		_doors.append(load(FRAMES + "door_%d.png" % i))
	# Same place and size as the black square: 72 wide, 140 tall, standing on the gate's origin
	# (in the gate's own units; the gate node is scaled in the level).
	var frame_size := _doors[0].get_size()
	var frame_scale := 140.0 / frame_size.y
	var at := Vector2(-frame_size.x * frame_scale * 0.5, -140.0)
	_door = _sprite(at, frame_scale)
	# The door frame: drawn on the same canvas as the door, so it is placed the same way
	# (canvas px -> the gate's units), in front of the door.
	var door_info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FRAMES + "frames.json"))
	var tree_info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FRAMES + "tree.json"))
	var door_box: Array = door_info.box
	var canvas_scale := 140.0 / float(door_box[3])  # canvas px -> gate units
	var door_corner := Vector2(door_box[0], door_box[1])
	var tree_scale := canvas_scale / float(tree_info.scale)  # saved px -> gate units
	for i in TREE_COUNT:
		_trees.append(load(FRAMES + "tree_%d.png" % i))
	var tree_box: Array = tree_info.tree
	var post_box: Array = tree_info.post
	_tree = _sprite(at + (Vector2(tree_box[0], tree_box[1]) - door_corner) * canvas_scale, tree_scale)
	_tree.texture = _trees[0]
	_post = _sprite(at + (Vector2(post_box[0], post_box[1]) - door_corner) * canvas_scale, tree_scale)
	_post.texture = load(FRAMES + "post.png")
	if frame_in_front:
		for sprite in [_tree, _post]:
			sprite.z_as_relative = false
			sprite.z_index = 4000
	_show(0.0)


## Puts the gate on the island, and its invisible blockers (one per lane) in the doorway,
## reaching down to the island top so nobody walks under them.
func _move_gate() -> void:
	var dx := door_position.x - _gate.global_position.x
	_gate.global_position = door_position
	for node in get_tree().get_nodes_in_group("EscapeGateBlockers"):
		var blocker := node as Node2D
		var shape := blocker.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape == null or not (shape.shape is RectangleShape2D):
			continue
		var bottom := shape.global_position.y + (shape.shape as RectangleShape2D).size.y * absf(shape.global_scale.y) * 0.5
		blocker.global_position += Vector2(dx, door_position.y - bottom)


func _sprite(at: Vector2, sprite_scale: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.position = at
	sprite.scale = Vector2.ONE * sprite_scale
	_gate.add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	if not is_instance_valid(_gate) or _visual == null:
		return
	# The leaves in the wind: forwards through the pictures, then back.
	_time += delta
	var step := int(_time * wind_fps) % (TREE_COUNT * 2 - 2)
	_tree.texture = _trees[step if step < TREE_COUNT else TREE_COUNT * 2 - 2 - step]
	# The post stays just behind her, whichever lane she is in.
	if frame_in_front:
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("Player") as Node2D
		if _player:
			_post.z_index = clampi(_absolute_z(_player) - 1, -4096, 4096)
	# How far open the team's gate is: its black square shrinks from full height to nothing.
	var progress := clampf(1.0 - _visual.scale.y, 0.0, 1.0)
	_show(progress)


func _show(progress: float) -> void:
	var frame := clampi(roundi(progress * (COUNT - 1)), 0, COUNT - 1)
	_door.texture = _doors[frame]


## The z index a node is really drawn at (its own, plus its parents' where they add up).
func _absolute_z(node: CanvasItem) -> int:
	var z := 0
	var item: Node = node
	while item is CanvasItem:
		z += (item as CanvasItem).z_index
		if not (item as CanvasItem).z_as_relative:
			break
		item = item.get_parent()
	return z
