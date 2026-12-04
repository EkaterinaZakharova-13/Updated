extends Node2D
## MyChanges/Sloth: the Hollow of Sloth, three harder puzzle rooms after the key door.
##
## The forest is the circle of Sloth, so everything here is about rest and haste:
##  - The Shade (shade.gd): a long-clawed shadow that creeps toward you only while you
##    stand still, and lunges fast when it gets close. It is heavy, so it can hold a pressure plate down.
##  - Moss lift (moss_lift.gd): rises only while you stand still on it (or a crate rests on it).
##  - Reliquary of Slumber (reliquary.gd): with the orb inside, shades and box slammers
##    nearby fall asleep.
##  - Thorn gate (sloth_gate.gd): opens while all its pressure plates are held down.
##
## Room 1, The Vigil: ride the moss lift (stand still while the Shade comes closer), push the
##   crate off the ledge and onto the plate to open the gate.
## Room 2, Two Weights: the gate needs two plates held down by crates (the Shade does not
##   count here), but only one crate waits here. The other is room 1's: the first gate closes
##   right after its crate leaves the plate, so dash with that crate to get it through.
##   Behind the gate the slammers never rest, unless the orb sleeps in the reliquary.
## Room 3, The Long Sleep: the key is in a glass dome high up. Its plate is on the ground and
##   the crate is up on a ledge, under a slammer, reached by the moss lift, with a Shade
##   waiting at the bottom. Only one orb for the crate, the reliquary and the climb.
## Then the path runs on into the chase (MyChanges/Chase). The old key door now opens into the
## Hollow instead of ending the game.
##
## Everything is built when the level loads; the platforms go into the level's lanes so
## MyChanges/Platforms paints them like every other island.

const SHADE := preload("res://MyChanges/Sloth/shade.gd")
const LIFT := preload("res://MyChanges/Sloth/moss_lift.gd")
const RELIQUARY := preload("res://MyChanges/Sloth/reliquary.gd")
const GATE := preload("res://MyChanges/Sloth/sloth_gate.gd")
const PLATE_SCRIPT := preload("res://MyChanges/Sloth/sloth_plate.gd")
const PLATE := preload("res://Scenes/Entities/pressure_plate.tscn")
const CRATE := preload("res://Scenes/Entities/orb_crate.tscn")
const SLAMMER := preload("res://Scenes/Entities/box_slammer.tscn")
const DOME := preload("res://Scenes/Entities/glass_dome.tscn")
const HINT := preload("res://Scenes/UI/movement_hint.tscn")

@export var level_path: NodePath = ^"../Main"
## Floor tops of the three lanes (back, middle, front). Crates rest on the back one.
@export var floor_back := 488.0
@export var floor_middle := 520.0
@export var floor_front := 552.0
## How long room 1's gate stays open after its crate leaves the plate (s): short, so only a
## dash gets the crate through.
@export var linger_room1 := 0.1
## Pushing a crate while dashing: it goes this fast (a walk pushes it at 150).
@export var dash_push_speed := 420.0

var _lane: Node
var _platform_count := 0
var _counts := {}
var _crates: Array[Node] = []


func _ready() -> void:
	var level := get_node_or_null(level_path)
	if level == null:
		return
	_lane = level.get_node_or_null("LayerManager/Layer2")
	if _lane == null:
		return
	_remove_old_door(level)
	_build_vigil()
	_build_two_weights()
	_build_long_sleep()
	_rewire_doors.call_deferred()


## Dashing while pushing a crate shoves it along fast (the team's crate is pushed at 150).
func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("Player")
	var dashing := player != null and float(player.get("dash_duration_remaining")) > 0.0
	for crate in _crates:
		if is_instance_valid(crate):
			crate.set("max_push_speed", dash_push_speed if dashing else 150.0)
			crate.set("push_force", 4400.0 if dashing else 1450.0)


# --- Room 1: The Vigil -------------------------------------------------------------------

func _build_vigil() -> void:
	_hint(Vector2(5900, 400), "The Shade moves only while you stand still.")
	_shade(Vector2(5760, floor_middle), 5660.0, 6520.0)
	_hint(Vector2(6080, 330), "The moss lifts only those who rest.")
	_lift(6080.0, "step_1.png")
	_ledge(6130.0, 6430.0, 360.0)
	# It goes on into room 2, and no further than its plate there (so it never gets stuck
	# against the crate waiting there).
	_crate(Vector2(6320, 330)).set("push_x_bounds", Vector2(6200, 6900))
	var plate := _plate(6470.0)
	_gate(6560.0, [plate]).set("linger", linger_room1)
	_hint(Vector2(6430, 410), "Dash with the crate before the thorns close.")


# --- Room 2: Two Weights ------------------------------------------------------------------

func _build_two_weights() -> void:
	_shade(Vector2(6990, floor_middle), 6600.0, 7160.0)
	# The crate already here, between the plates: it only goes right, onto the second plate.
	_crate(Vector2(7040, 470)).set("push_x_bounds", Vector2(7040, 7100))
	var plate_a := _plate(6900.0)
	var plate_b := _plate(7100.0)
	plate_a.set("shade_counts", false)
	plate_b.set("shade_counts", false)
	_hint(Vector2(6970, 390), "Two crates hold the gate open.")
	_gate(7200.0, [plate_a, plate_b])
	_reliquary(Vector2(7290, floor_middle), 450.0)
	_hint(Vector2(7300, 330), "The reliquary lulls the restless to sleep.")
	for x in [7420.0, 7530.0, 7640.0]:
		_slammer(Vector2(x, 330), 1600.0, 0.25, 0.15, 18.0)


# --- Room 3: The Long Sleep --------------------------------------------------------------

func _build_long_sleep() -> void:
	_reliquary(Vector2(7880, floor_middle), 1100.0)
	_hint(Vector2(7890, 330), "Neither haste nor rest.\nOne orb, three needs.")
	_shade(Vector2(8010, floor_middle), 7760.0, 8880.0)
	_lift(8150.0, "step_3.png")
	_ledge(8200.0, 8420.0, 360.0)
	_crate(Vector2(8320, 330))
	_slammer(Vector2(8295, 168), 1100.0, 0.8, 0.9, 15.0)
	var plate := _plate(8520.0)
	_ledge(8470.0, 8680.0, 340.0)
	var dome := DOME.instantiate()
	dome.name = "SlothKeyDome"
	dome.position = Vector2(8600, 340)
	var barrier := StaticBody2D.new()
	barrier.name = "SlothDomeBarrier"
	barrier.collision_layer = 0
	add_child(barrier)
	dome.set("pressure_plate_path", plate.get_path())
	dome.set("return_barrier_path", barrier.get_path())
	add_child(dome)
	_hint(Vector2(8600, 270), "Take the key and leave this place of rest.")
	# The Hollow's old end door (SlothFinalDoor, x 8920) is gone: the game now ends at the
	# chase's door (MyChanges/Chase), and the path runs on from here.


## Readable unique names (Shade1, Shade2, ...) for the remote scene tree.
func _unique(base: String) -> String:
	_counts[base] = int(_counts.get(base, 0)) + 1
	return "%s%d" % [base, _counts[base]]


# --- Pieces ------------------------------------------------------------------------------

func _hint(at: Vector2, text: String) -> void:
	var hint := HINT.instantiate()
	hint.set("hint_text", text)
	hint.position = at
	hint.set("invisible_distance", 360.0)
	add_child(hint)


func _shade(at: Vector2, from_x: float, to_x: float) -> void:
	var shade := SHADE.new()
	shade.name = _unique("Shade")
	shade.position = at
	shade.set("min_x", from_x)
	shade.set("max_x", to_x)
	add_child(shade)


## `art`: which of your unused stair-step pictures it wears.
func _lift(x: float, art: String) -> void:
	var lift := LIFT.new()
	lift.name = _unique("MossLift")
	# Resting a little above the back lane floor (one jump from the front lane), rising to
	# just above the ledges at 360.
	lift.position = Vector2(x, floor_back - 24.0)
	lift.set("rise_height", 112.0)
	lift.set("art_file", art)
	add_child(lift)


## A floating island from x0 to x1 with its top at `top`. It goes into the level's lane, so
## MyChanges/Platforms paints it and makes it solid in every lane.
func _ledge(x0: float, x1: float, top: float) -> void:
	_platform_count += 1
	var body := StaticBody2D.new()
	body.name = "SlothLedge%d" % _platform_count
	body.collision_layer = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(x1 - x0, 24.0)
	shape.shape = rect
	body.add_child(shape)
	_lane.add_child(body)
	body.global_position = Vector2((x0 + x1) * 0.5, top + 12.0)


func _crate(at: Vector2) -> Node:
	var crate := CRATE.instantiate()
	crate.position = at
	add_child(crate)
	_crates.append(crate)
	return crate


func _plate(x: float) -> Area2D:
	var plate := PLATE.instantiate() as Area2D
	plate.set_script(PLATE_SCRIPT)
	plate.name = _unique("SlothPlate")
	plate.position = Vector2(x, floor_back)
	plate.z_as_relative = false
	plate.z_index = 1100
	add_child(plate)
	return plate


func _gate(x: float, plates: Array) -> Node:
	var gate := GATE.new()
	gate.name = _unique("ThornGate")
	gate.position = Vector2(x, floor_front + 4.0)
	gate.set("height", 300.0)
	add_child(gate)
	for plate in plates:
		gate.plates.append(plate)
	return gate


func _reliquary(at: Vector2, radius: float) -> void:
	var relic := RELIQUARY.new()
	relic.name = _unique("Reliquary")
	relic.position = at
	relic.set("sleep_radius", radius)
	add_child(relic)


func _slammer(at: Vector2, speed: float, cooldown: float, pause: float, damage: float) -> void:
	var slammer := SLAMMER.instantiate()
	slammer.position = at
	slammer.set("layer_number", 2)
	slammer.set("visual_layer_number", 3)
	slammer.set("slam_distance", 300.0)
	slammer.set("slam_speed", speed)
	slammer.set("rise_speed", 240.0)
	slammer.set("cooldown_seconds", cooldown)
	slammer.set("airborne_pause_seconds", pause)
	slammer.set("damage_percent", damage)
	slammer.add_to_group("SlothSlammers")
	add_child(slammer)


## The old key door now opens into the Hollow; only the chase's door (MyChanges/Chase) ends the game.
## The old key door at the end of the team's level (and the low ledges it stood on, see
## removed_platforms in MyChanges/Platforms) is gone: the way into the Hollow is open.
func _remove_old_door(level: Node) -> void:
	var door := level.get_node_or_null("LayerManager/Layer1/KeyDoor")
	if door:
		# Kept in the tree (the platform painter still looks it up by name), just switched off.
		door.remove_from_group("EndDoors")
		door.visible = false
		door.process_mode = Node.PROCESS_MODE_DISABLED


func _rewire_doors() -> void:
	var hud: Node = null
	for node in get_tree().root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script and script.resource_path.ends_with("player_hud.gd"):
			hud = node
			break
	for door in get_tree().get_nodes_in_group("EndDoors"):
		if is_ancestor_of(door):
			continue
		door.remove_from_group("EndDoors")
		if hud and door.is_connected("door_crossed", Callable(hud, "_show_ending_screen")):
			door.disconnect("door_crossed", Callable(hud, "_show_ending_screen"))
	if hud and hud.has_method("_connect_end_doors"):
		hud.call("_connect_end_doors")
