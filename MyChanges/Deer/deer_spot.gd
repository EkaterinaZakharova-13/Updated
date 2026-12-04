extends Node
## MyChanges/Deer: puts the deer (deer.gd) into the level, standing far back in the forest:
## behind our watching trees AND behind the painted near trees of the background (the second
## layer of trees), in front of the mist and the trees further back.
##
## To be behind the painted trees it lives in the forest background (MyChanges/Background),
## right before its NearTrees layer, and slides with that layer like the trees around it do
## (slower than the level). It is still where `spot` says when you stand right in front of it.
## Its size is not changed.

const DEER := preload("res://MyChanges/Deer/deer.gd")

@export var background_path: NodePath = ^"../ForestBackground"
## The background layer it stands behind (and moves with).
@export var layer_name := "NearTrees"
## Where its hooves are (world px) when you stand right in front of it. Default: above the
## first slammer after the water (BoxSlammer2).
@export var spot := Vector2(3020.0, 506.0)
@export var height := 375.0
@export var mirrored := false

var _deer: Node2D
var _layer: Parallax2D
var _lift: Node2D


func _ready() -> void:
	var background := get_node_or_null(background_path) as Node2D
	if background == null:
		return
	_layer = background.get_node_or_null(layer_name) as Parallax2D
	if _layer == null:
		return
	_lift = _layer.get_node_or_null("Lift") as Node2D
	_deer = DEER.new()
	_deer.name = "Deer"
	_deer.height = height
	if mirrored:
		_deer.scale.x = -1.0
	background.add_child(_deer)
	# Drawn after the mist and the far trees, before the near trees (and the ground, grass and
	# low mist in front of them, and the whole level).
	background.move_child(_deer, _layer.get_index())
	_place()


func _process(_delta: float) -> void:
	_place()


## Slides with the near trees: right at `spot` when the camera is there, and moving
## sideways at the layer's speed as the camera moves, up and down with its lift.
func _place() -> void:
	if not is_instance_valid(_deer):
		return
	var camera := _deer.get_viewport().get_camera_2d()
	if camera == null:
		return
	var center := camera.get_screen_center_position()
	var x := center.x + (spot.x - center.x) * _layer.scroll_scale.x
	var lift := _lift.position.y if _lift else 0.0
	_deer.global_position = Vector2(x, spot.y + lift)
