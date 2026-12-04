extends Node
## MyChanges/Hints: once you have learned a mechanic, no hint teaches it again.
##
## Watches what you do (switch lanes, jump, dash, put the orb in a box or a holder, push a box,
## press a button with a box) and remembers it in learned.gd, which lasts through deaths and
## level reloads. Every hint text in the level (the team's movement hints and the ones
## MyChanges/Sloth and MyChanges/Chase put up) belongs to a mechanic:
##  - a hint for a mechanic you already know fades away and stays gone;
##  - a hint for something the tutorial (MyChanges/Tutorial) already teaches at the bottom of
##    the screen is not shown at all, so it is never said twice at once;
##  - a hint about something new (the Shade, the moss lift, the dead ends...) is learned by
##    walking past it: after a death it does not come back.
## The tutorial reads the same list, so its lines are not repeated after a reload either.

const LEARNED := preload("res://MyChanges/Hints/learned.gd")

## Hint text -> the mechanic it teaches.
@export var hint_mechanics := {
	"Avoid the enemies by switching layers!": "lanes",
	"F to place the orb inside the crate!": "crate_orb",
	"Move the crate to the button!": "plate",
	"F to put the orb in the pedestal!": "holder",
	"Something waits in the ground. Change lanes!": "lanes",
}
## Mechanics the tutorial teaches itself: hints for these are not shown while it is there.
@export var tutorial_mechanics: PackedStringArray = ["lanes", "crate_orb", "holder"]
## A hint about something new counts as learned once you are this far past it (px).
@export var walked_past := 450.0

var _player: Node2D
var _hints: Array[Node2D] = []
var _hint_ids := {}
var _scan_left := 0.0
var _time := 0.0
var _lane := -1
var _crate_starts := {}
var _plates_pressed := {}
var _has_tutorial := false


func _ready() -> void:
	_has_tutorial = get_parent().get_node_or_null("Tutorial") != null


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player") as Node2D
		if _player == null:
			return
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = 1.0
		_find_hints()
	# Give the level a moment to put everything in place before watching.
	if _time > 0.5:
		_watch()
	for hint in _hints:
		if is_instance_valid(hint):
			_update_hint(hint, delta)


## What you have done so far.
func _watch() -> void:
	var body := _player as CharacterBody2D
	var lane := int(_player.get("current_mask"))
	if _lane >= 0 and lane != _lane:
		LEARNED.learn("lanes")
	_lane = lane
	if body and body.velocity.y < -200.0:
		LEARNED.learn("jump")
	if float(_player.get("dash_duration_remaining")) > 0.0:
		LEARNED.learn("dash")
	for crate in get_tree().get_nodes_in_group("OrbCrates"):
		var node := crate as Node2D
		if not _crate_starts.has(node):
			_crate_starts[node] = node.global_position.x
		if node.get("placed_orb") != null:
			LEARNED.learn("crate_orb")
			if absf(node.global_position.x - float(_crate_starts[node])) > 20.0:
				LEARNED.learn("crate_push")
	for holder in get_tree().get_nodes_in_group("OrbPlatforms"):
		if holder.get("placed_orb") != null:
			LEARNED.learn("holder")
	for plate in get_tree().get_nodes_in_group("MyChangesPlates"):
		var pressed := bool(plate.get("_is_pressed"))
		# A press you made (not one that was already down when the level started).
		if pressed and _plates_pressed.get(plate, true) == false:
			LEARNED.learn("plate")
		_plates_pressed[plate] = pressed


func _find_hints() -> void:
	for node in get_tree().root.find_children("*", "Node2D", true, false):
		var script: Script = node.get_script()
		if script == null or not script.resource_path.ends_with("movement_hint.gd") or _hint_ids.has(node):
			continue
		var text := String(node.get("hint_text"))
		_hint_ids[node] = hint_mechanics.get(text, "hint:" + text)
		_hints.append(node)
	# Pressure plates (the team's, and the Hollow's which extend them).
	for node in get_tree().root.find_children("*", "Area2D", true, false):
		if "_is_pressed" in node and not node.is_in_group("MyChangesPlates"):
			node.add_to_group("MyChangesPlates")


func _update_hint(hint: Node2D, delta: float) -> void:
	var id: String = _hint_ids[hint]
	if id.begins_with("hint:") and _player.global_position.x > hint.global_position.x + walked_past:
		LEARNED.learn(id)
	var hide := LEARNED.knows(id) or (_has_tutorial and tutorial_mechanics.has(id))
	if hide:
		# Its own script would fade it back in as you come near: stop it, and fade it out.
		hint.set_process(false)
		hint.modulate.a = move_toward(hint.modulate.a, 0.0, delta * 2.0)
		hint.visible = hint.modulate.a > 0.0
