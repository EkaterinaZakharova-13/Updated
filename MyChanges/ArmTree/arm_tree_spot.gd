extends Node
## MyChanges/ArmTree: puts the arm tree (arm_tree.gd) into the level, standing in the forest
## right behind the path, in front of the other trees so it is easy to see.

const ARM_TREE := preload("res://MyChanges/ArmTree/arm_tree.gd")

@export var level_path: NodePath = ^"../Main"
## Where the bottom of its trunk stands (world px).
@export var spot := Vector2(4060.0, 490.0)
@export var height := 430.0


func _ready() -> void:
	var level := get_node_or_null(level_path)
	if level == null:
		return
	var tree := ARM_TREE.new()
	tree.name = "ArmTree"
	tree.height = height
	level.add_child(tree)
	tree.global_position = spot
	# In front of the watching trees and their leaves, behind the path and you.
	var leaves := level.get_node_or_null("TreeLeaves")
	if leaves:
		level.move_child(tree, leaves.get_index() + 1)
