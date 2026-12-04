extends Node
## MyChanges: crates that stay in their own lane, with gravity.
##
## The original crates (Scripts/orb_crate.gd) have no gravity: each one is held at a fixed
## height, and that height moves 32 px up or down whenever it changes lanes (when you put
## the orb in from another lane, or carry it into another lane). So crates ended up hanging
## in the air. This changes every crate (group "OrbCrates") while the game runs:
##  - A crate is in the lane it sits in: level with your feet means your lane (so on a
##    platform every lane shares, it is always your lane). It never changes lanes itself.
##    You can put the orb in from any lane, and switching lanes leaves the crate where it is.
##  - You only push it while you stand in its lane and the orb is inside. From any other
##    lane, or while it is empty, you walk straight through it. Pushing is quick (push_speed),
##    and about twice as quick while you dash. It is tinted darker the
##    further its lane is from yours, so you can see which lane it is in.
##  - Gravity: every frame it looks for ground under the crate and lets it fall onto it, so
##    it always rests on something. A crate that falls into the water or off the world
##    goes back to where it started.
## Nothing in the original files is changed.

## How fast crates fall (px/s²).
@export var gravity := 1800.0
## A crate that falls this far below where it started goes back to its start.
@export var lost_depth := 900.0
## How fast you push a crate (px/s; you walk at 220).
@export var push_speed := 170.0
## How fast you push it while you dash.
@export var dash_push_speed := 360.0
## How quickly it gets up to speed and stops again (px/s per second).
@export var push_acceleration := 650.0
@export var push_stop := 1400.0
## A crate sunk less than this into the floor is lifted out to sit on top of it (px).
@export var max_step_up := 12.0
## Crates moved away from the edge of their platform: crate name -> new x.
@export var crate_x := {
	# The first box: out of the hunter's reach (it lies at 765 and senses 190 px), so you can
	# push it without being bitten.
	"OrbCrate": 1000.0,
	"OrbCrate3": 1470.0,
	"OrbCrate4": 4391.0,
	"OrbCrate5": 4885.0,
}

## Crates of the level that are taken out (they had no use). OrbCrate2: the box between the
## three box slammers.
@export var removed_crates: PackedStringArray = ["OrbCrate2"]

const ALL_LANES := 7
const DEPTH_Z_STRIDE := 1024
const LANE_HEIGHT := 32.0
const CRATE_HALF_HEIGHT := 16.0
const PLAYER_HALF_WIDTH := 15.0  # her box is 15 px wide, drawn at 2x

var _player: Node2D
var _crates: Array[RigidBody2D] = []
var _starts := {}
var _fall_speed := {}
var _crate_lanes := {}


func _ready() -> void:
	for node in get_tree().get_nodes_in_group("OrbCrates"):
		if removed_crates.has(String(node.name)) and node.get_parent().name == "Main":
			node.queue_free()
	# Let the level and MyChanges/Platforms finish moving things into place first.
	for i in 3:
		await get_tree().physics_frame
	_player = get_tree().get_first_node_in_group("Player") as Node2D
	for node in get_tree().get_nodes_in_group("OrbCrates"):
		var crate := node as RigidBody2D
		if crate == null:
			continue
		crate.set("follow_player_layers", false)
		crate.set("match_player_layer_on_interact", false)
		crate.set("interact_from_any_layer", true)
		# Smooth pushing: the crate keeps going between the frames you touch it, instead of
		# braking every time the contact flickers (that made pushing very slow).
		crate.set("smooth_push", true)
		crate.set("smooth_push_acceleration", push_acceleration)
		crate.set("smooth_glide_deceleration", push_stop)
		crate.set("push_contact_grace_period", 0.06)
		crate.linear_damp = 0.0
		crate.collision_layer = ALL_LANES
		crate.collision_mask = ALL_LANES
		if crate_x.has(String(crate.name)) and crate.get_parent() == get_node_or_null("../Main"):
			crate.global_position.x = float(crate_x[String(crate.name)])
			PhysicsServer2D.body_set_state(crate.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, crate.global_transform)
		_crates.append(crate)
		_starts[crate] = crate.global_position
		_fall_speed[crate] = 0.0
		_set_solid_for_player(crate, false)
		# Start on the ground, not above it.
		_drop(crate, _free_below(crate, 2000.0))


func _physics_process(delta: float) -> void:
	var lane := int(_player.get("current_mask")) if is_instance_valid(_player) else 2
	var dashing := is_instance_valid(_player) and float(_player.get("dash_duration_remaining")) > 0.0
	for crate in _crates:
		if not is_instance_valid(crate):
			continue
		# Its lane is where it sits: level with your feet means your lane. orb_crate.gd only
		# takes pushes from that lane and tints it by how far your lane is from it.
		# Only while you stand on something, so jumping does not make it flicker between lanes.
		var on_floor: bool = _player is CharacterBody2D and (_player as CharacterBody2D).is_on_floor()
		if on_floor or not _crate_lanes.has(crate):
			_crate_lanes[crate] = _lane_of(crate, lane)
		var home: int = _crate_lanes[crate]
		crate.set("current_layer", home)
		crate.set("max_push_speed", dash_push_speed if dashing else push_speed)
		crate.z_index = clampi(home * DEPTH_Z_STRIDE + roundi(crate.global_position.y + 16.0), -4096, 4096)
		var solid: bool = crate.get("placed_orb") != null and lane == home
		var push_direction := _push_direction(crate) if solid else 0.0
		# While you lean into it, it moves with you (see _push), so it must not also bump you.
		_set_solid_for_player(crate, solid and push_direction == 0.0)
		if push_direction != 0.0:
			_push(crate, push_direction, dash_push_speed if dashing else push_speed, delta)
		# Fall onto whatever is below.
		var speed: float = _fall_speed[crate] + gravity * delta
		var step := speed * delta
		var free := _free_below(crate, step + 1.0)
		if free > 0.25:
			_drop(crate, minf(step, free))
			_fall_speed[crate] = speed if free > step else 0.0
		else:
			_fall_speed[crate] = 0.0
			# Sunk a little into the floor: lift it out so it sits exactly on top (otherwise it
			# catches on the edge of the next floor, like the end of the OrbCrate4 bridge).
			if free < -0.25 and free > -max_step_up:
				_drop(crate, free)
		var start: Vector2 = _starts[crate]
		if crate.global_position.y > start.y + lost_depth:
			_reset(crate, start)


## Pushing: while you lean into a crate (touching it, holding the direction toward it, on the
## ground, feet level with its bottom) it moves along with you, right against your hands, at
## up to `push_speed`. You slow down to its speed, and if something blocks it, it stops you
## too. (The game's own push is a physics bump on the frames you touch it, so the crate
## jumped ahead and you had to catch up again, as if you kicked it.)
func _push_direction(crate: RigidBody2D) -> float:
	var body := _player as CharacterBody2D
	if body == null or not body.is_on_floor():
		return 0.0
	var direction := signf(Input.get_axis("left", "right"))
	var offset := crate.global_position.x - body.global_position.x
	if direction == 0.0 or signf(offset) != direction:
		return 0.0
	# Touching (or a little into it, while it moves with you).
	if absf(offset) > CRATE_HALF_HEIGHT + PLAYER_HALF_WIDTH + 3.0:
		return 0.0
	var crate_bottom := crate.global_position.y + CRATE_HALF_HEIGHT
	if absf(crate_bottom - body.global_position.y) > 10.0:
		return 0.0
	return direction


func _push(crate: RigidBody2D, direction: float, max_speed: float, delta: float) -> void:
	var body := _player as CharacterBody2D
	var contact := CRATE_HALF_HEIGHT + PLAYER_HALF_WIDTH
	# Where the crate should be: right in front of you, but no faster than max_speed.
	var wanted := (body.global_position.x + direction * contact - crate.global_position.x) * direction
	var step := clampf(wanted, 0.0, max_speed * delta)
	step = minf(step, _free_ahead(crate, direction, step + 1.0))
	if step > 0.0:
		crate.global_position.x += direction * step
		PhysicsServer2D.body_set_state(crate.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, crate.global_transform)
	crate.linear_velocity = Vector2.ZERO
	# You stay behind it: never inside the crate, and only as fast as it goes.
	var limit := crate.global_position.x - direction * contact
	if (body.global_position.x - limit) * direction > 0.0:
		body.global_position.x = limit
	if absf(body.velocity.x) > max_speed:
		body.velocity.x = signf(body.velocity.x) * max_speed


## How far the crate can slide sideways before it hits something (a wall, a gate ...).
func _free_ahead(crate: RigidBody2D, direction: float, distance: float) -> float:
	var shape_node := crate.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or shape_node.shape == null:
		return distance
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape_node.shape
	# A little higher, so the floor it stands on does not count.
	query.transform = shape_node.global_transform.translated(Vector2(0.0, -3.0))
	query.motion = Vector2(direction * distance, 0.0)
	query.collision_mask = ALL_LANES
	query.margin = 0.05
	var exclude := [crate.get_rid()]
	if _player is CollisionObject2D:
		exclude.append((_player as CollisionObject2D).get_rid())
	query.exclude = exclude
	var result := crate.get_world_2d().direct_space_state.cast_motion(query)
	return result[0] * distance


## Which lane the crate is in, seen from the player: lanes are 32 px apart in height, so
## a crate whose bottom is level with your feet (on the ground or on a platform every lane
## shares) is in your lane, 32 px lower is one lane closer, and so on.
func _lane_of(crate: RigidBody2D, player_lane: int) -> int:
	if not is_instance_valid(_player):
		return player_lane
	var crate_bottom := crate.global_position.y + CRATE_HALF_HEIGHT * absf(crate.global_scale.y)
	var steps := roundi((crate_bottom - _player.global_position.y) / LANE_HEIGHT)
	return clampi(player_lane + steps, 1, 3)


## Solid for the player only in the crate's lane with the orb inside (then it can be pushed).
func _set_solid_for_player(crate: RigidBody2D, solid: bool) -> void:
	var body := _player as PhysicsBody2D
	if body == null:
		return
	var excepted := crate.get_collision_exceptions().has(body)
	if solid and excepted:
		crate.remove_collision_exception_with(body)
	elif not solid and not excepted:
		crate.add_collision_exception_with(body)


## How far the crate can move down before it touches something solid (in any lane).
func _free_below(crate: RigidBody2D, distance: float) -> float:
	var shape_node := crate.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or shape_node.shape == null:
		return 0.0
	# Start the check higher: a crate resting on the ground touches it, and a check that
	# starts touching something ignores it (the crate would sink through). Start from half
	# the crate's height up: the physics box is not scaled with the crate (bodies drop their
	# scale), so it reaches a few px into the floor, and a small lift missed thin floors like
	# the OrbCrate4 bridge.
	var lift := shape_node.shape.get_rect().size.y * 0.5 * absf(shape_node.global_scale.y)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape_node.shape
	query.transform = shape_node.global_transform.translated(Vector2(0.0, -lift))
	query.motion = Vector2(0.0, distance + lift)
	query.collision_mask = ALL_LANES
	query.margin = 0.05
	var exclude := [crate.get_rid()]
	if _player is CollisionObject2D:
		exclude.append((_player as CollisionObject2D).get_rid())
	query.exclude = exclude
	var result := crate.get_world_2d().direct_space_state.cast_motion(query)
	# Negative: the crate is sunk this far into the floor.
	return result[0] * (distance + lift) - lift


## Moves the crate down (or up, for a negative amount). The crate script holds it at
## _layer_rest_y, so that moves too.
func _drop(crate: RigidBody2D, amount: float) -> void:
	if is_zero_approx(amount):
		return
	crate.global_position.y += amount
	if "_layer_rest_y" in crate:
		crate.set("_layer_rest_y", crate.global_position.y)
	PhysicsServer2D.body_set_state(crate.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, crate.global_transform)


func _reset(crate: RigidBody2D, start: Vector2) -> void:
	crate.global_position = start
	crate.linear_velocity = Vector2.ZERO
	_fall_speed[crate] = 0.0
	if "_layer_rest_y" in crate:
		crate.set("_layer_rest_y", start.y)
	PhysicsServer2D.body_set_state(crate.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, crate.global_transform)
	_drop(crate, _free_below(crate, 2000.0))
