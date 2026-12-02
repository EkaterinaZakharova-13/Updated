extends Node
## MyChanges: you always come back after dying.
##
## The level only respawns you when you fall into its fall-reset zone, and that zone ends
## at about x = 3988, before the newer part of the level. Falling further on meant falling
## forever. Running out of health did nothing at all.
## Now, anywhere in the level:
##  - falling below `fall_limit_y`, or
##  - health reaching zero
## puts you back at your respawn point (the start, or the checkpoint once you reached it)
## with full health. Boxes and orb platforms reset the same way as after a normal fall.

## Falling below this height counts as falling out of the level (the old zone is at ~915).
@export var fall_limit_y := 1100.0

var _player: Node2D
var _hud: Node
var _platforms: Node
var _respawning := false


func _ready() -> void:
	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("Player") as Node2D
	for node in get_tree().root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script == null:
			continue
		if script.resource_path.ends_with("player_hud.gd"):
			_hud = node
		elif script.resource_path.ends_with("MyChanges/Platforms/platforms.gd"):
			_platforms = node


func _physics_process(_delta: float) -> void:
	if _respawning or not is_instance_valid(_player):
		return
	var fell := _player.global_position.y > fall_limit_y
	var dead := is_instance_valid(_hud) and float(_hud.get("health")) <= 0.0
	if fell or dead:
		_respawn()


func _respawn() -> void:
	_respawning = true
	_player.call("respawn_at_start")
	if is_instance_valid(_hud) and "health" in _hud:
		_hud.set("health", _hud.get("max_health"))
		if _hud.has_method("_update_health_bar"):
			_hud.call("_update_health_bar")
	# Boxes back to their start and orb-made platforms hidden again, like after a normal fall.
	if is_instance_valid(_platforms) and _platforms.has_method("_on_fall_reset"):
		_platforms.call("_on_fall_reset", _player)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_respawning = false
