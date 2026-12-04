extends Node
## MyChanges/Slammers: box slammers only attack when there is a platform under them.
##
## It only slams when it would land on a platform you could be standing on: one within its
## slam distance. If the nearest platform below is further down than it can reach (or there
## is none, over a pit), it just hovers and waits instead of slamming into thin air. As soon as a platform is there (one that appears with the
## orb or a pressure plate, a moss lift, the ground ...) it starts slamming again.
## It always slams all the way down to that platform and touches it: boxes do not stop it (it
## falls straight through them), and if it lands on you, you are knocked out from under it
## (its hit) while it goes on down to the ground.
## The team's Scripts/box_slammer.gd is not changed: this only holds its timer while it waits,
## sets where it lands, and tells it to pass through the boxes.
##
## Slammers in `stay_awake` keep attacking for good once they have woken up: the monster book
## by the glass dome (BoxSlammer6) wakes when the orb goes into the bridge crate (OrbCrate4),
## and taking the orb back out no longer puts it to sleep. Dying reloads the level, so it
## sleeps again until you open the bridge again.

const SLAMMER_SCRIPT := "box_slammer.gd"
const AIRBORNE := 0

## Lanes the platforms can be in.
@export_flags_2d_physics var platform_mask := 7
## A platform this much further down than the slam reaches still counts (px).
@export var extra_reach := 24.0
## Names of slammers that never go back to sleep once they woke up.
@export var stay_awake: PackedStringArray = ["BoxSlammer6"]

var _slammers: Array[Node2D] = []
var _excepted := {}


func _ready() -> void:
	# Before the slammers decide whether to slam this frame.
	process_physics_priority = -10
	for node in get_tree().root.find_children("*", "AnimatableBody2D", true, false):
		_add(node)
	get_tree().node_added.connect(_add)


func _add(node: Node) -> void:
	if node is AnimatableBody2D and _is_slammer(node) and not _slammers.has(node):
		_slammers.append(node)


func _is_slammer(node: Object) -> bool:
	var script := node.get_script() as Script
	return script != null and script.resource_path.ends_with(SLAMMER_SCRIPT)


func _physics_process(_delta: float) -> void:
	for slammer in _slammers.duplicate():
		if not is_instance_valid(slammer):
			_slammers.erase(slammer)
			continue
		# Woken up once: from now on it no longer waits for its crate or holder.
		if stay_awake.has(String(slammer.name)) and bool(slammer.get("_activation_required")) and bool(slammer.get("_movement_active")):
			slammer.set("_activation_required", false)
			slammer.visible = true
		_pass_through_crates(slammer)
		if int(slammer.get("_state")) != AIRBORNE or not slammer.is_physics_processing():
			continue
		var ground := ground_below(slammer)
		if is_nan(ground):
			# Keep waiting up in the air.
			slammer.set("_airborne_wait_remaining", maxf(float(slammer.get("_airborne_wait_remaining")), 0.1))
		else:
			# Its next slam ends exactly on the platform.
			slammer.set("_slam_y", ground - _bottom_offset(slammer) + 0.1)
			slammer.set("_needs_ground_alignment", false)


## Is there a platform under the slammer that its slam reaches (so it can hit you there)?
func has_platform_below(slammer: Node2D) -> bool:
	return not is_nan(ground_below(slammer))


## The top of the platform it lands on (world y), or NAN if there is none within reach. Only
## platforms count: you, the boxes and other slammers are looked through.
func ground_below(slammer: Node2D) -> float:
	var bottom := slammer.global_position.y + _bottom_offset(slammer)
	var from := Vector2(slammer.global_position.x, bottom - 2.0)
	var reach := float(slammer.get("slam_distance")) + extra_reach
	var mask := platform_mask
	if slammer.has_method("_landing_mask"):
		mask = int(slammer.call("_landing_mask"))
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, reach), mask)
	var exclude: Array[RID] = [slammer.get_rid()]
	var space := slammer.get_world_2d().direct_space_state
	for i in 8:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return NAN
		var body := hit.collider as Object
		var is_crate := body is Node and (body as Node).is_in_group("OrbCrates")
		if not is_crate and (body is StaticBody2D or (body is AnimatableBody2D and not _is_slammer(body))):
			return float(hit.position.y)
		exclude.append(hit.rid)
	return NAN


## From the slammer's origin down to the bottom of its body.
func _bottom_offset(slammer: Node2D) -> float:
	var shape := slammer.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null or shape.shape == null:
		return 0.0
	return (shape.global_position.y - slammer.global_position.y) \
		+ shape.shape.get_rect().size.y * absf(shape.global_scale.y) * 0.5


## Boxes never stop a slammer: it falls through them (and they are not pushed by it).
func _pass_through_crates(slammer: Node2D) -> void:
	var body := slammer as PhysicsBody2D
	for crate in get_tree().get_nodes_in_group("OrbCrates"):
		var crate_body := crate as PhysicsBody2D
		if crate_body and not _excepted.has([slammer, crate]):
			body.add_collision_exception_with(crate_body)
			crate_body.add_collision_exception_with(body)
			_excepted[[slammer, crate]] = true
