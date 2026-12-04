extends Node
## MyChanges/Slammers: more slammers next to the team's ones, to make a spot harder.
##
## Each one is a copy of a team slammer (same lane, size and settings), moved sideways.
## They start at different moments, so they slam one after another instead of all at once.
## The team's level (main.tscn) and box_slammer.gd are not changed.

@export var level_path: NodePath = ^"../Main"
## [path of the team slammer to copy (from Main), x of the copy, seconds before it first slams]
@export var copies := [
	["LayerManager/Layer3/BoxSlammer2", 2860.0, 0.9],
	["LayerManager/Layer3/BoxSlammer2", 3120.0, 1.8],
]


func _ready() -> void:
	var level := get_node_or_null(level_path)
	if level == null:
		return
	for i in copies.size():
		var entry: Array = copies[i]
		var original := level.get_node_or_null(NodePath(entry[0])) as Node2D
		if original == null:
			push_warning("extra_slammers: no slammer at %s" % entry[0])
			continue
		var copy := original.duplicate() as Node2D
		copy.name = "%sExtra%d" % [original.name, i + 1]
		copy.position = Vector2(float(entry[1]), original.position.y)
		original.get_parent().add_child(copy)
		_stagger.call_deferred(copy, float(entry[2]))


## Wait a little before the first slam (after its own _ready has set it up).
func _stagger(slammer: Node2D, seconds: float) -> void:
	if is_instance_valid(slammer):
		slammer.set("_airborne_wait_remaining", seconds)
