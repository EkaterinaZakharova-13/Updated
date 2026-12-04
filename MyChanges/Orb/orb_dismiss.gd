extends Node
## MyChanges/Orb: the orb button (R) always makes the orb disappear.
##
## The orb ignores the button while it sits in an orb holder or a crate, or while it flies back
## to you, so once you had used it you could not send it away. Now pressing it in those moments
## takes the orb out (exactly like Use Orb Holder) and dismisses it right away.
## The team's orb.gd and player.gd are not changed: this runs just before the player does.

var _player: Node
var _orb: Node2D


func _ready() -> void:
	process_physics_priority = -20


func _physics_process(_delta: float) -> void:
	if not Input.is_action_just_pressed("orb_toggle"):
		return
	if not is_instance_valid(_orb):
		_player = get_tree().get_first_node_in_group("Player")
		if _player == null:
			return
		_orb = _player.get("orb") as Node2D
		if _orb == null:
			return
	if not bool(_orb.get("is_active")):
		return
	if bool(_orb.get("is_placing")) or bool(_orb.get("is_placed")):
		# Out of the holder or crate (whatever the orb was powering switches off).
		_orb.call("call_back")
		if bool(_orb.get("is_placing")) or bool(_orb.get("is_placed")):
			# The holder did not let go: leave it as it is.
			return
	# No need to wait until it is back at your side; the player's toggle hides it now.
	_orb.set("is_recalling", false)
