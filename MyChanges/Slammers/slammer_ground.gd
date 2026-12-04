extends Node
## MyChanges/Slammers: box slammers only attack when there is a platform under them.
##
## It only slams when it would land on a platform you could be standing on: one within its
## slam distance. If the nearest platform below is further down than it can reach (or there
## is none, over a pit), it just hovers and waits instead of slamming into thin air. As soon as a platform is there (one that appears with the
## orb or a pressure plate, a moss lift, the ground ...) it starts slamming again.
## The team's Scripts/box_slammer.gd is not changed: this only holds its timer while it waits.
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
		if int(slammer.get("_state")) != AIRBORNE or not slammer.is_physics_processing():
			continue
		if not has_platform_below(slammer):
			# Keep waiting up in the air.
			slammer.set("_airborne_wait_remaining", maxf(float(slammer.get("_airborne_wait_remaining")), 0.1))


## Is there a platform under the slammer that its slam reaches (so it can hit you there)?
func has_platform_below(slammer: Node2D) -> bool:
	var shape := slammer.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var bottom := slammer.global_position.y
	if shape and shape.shape:
		bottom = shape.global_position.y + shape.shape.get_rect().size.y * absf(shape.global_scale.y) * 0.5
	var from := Vector2(slammer.global_position.x, bottom - 2.0)
	var reach := float(slammer.get("slam_distance")) + extra_reach
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, reach), platform_mask)
	var exclude: Array[RID] = [slammer.get_rid()]
	var space := slammer.get_world_2d().direct_space_state
	# Skip what is not a platform: you, crates, other slammers.
	for i in 8:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return false
		var body := hit.collider as Object
		if body is StaticBody2D or (body is AnimatableBody2D and not _is_slammer(body)):
			return true
		exclude.append(hit.rid)
	return false
