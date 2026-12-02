extends Node
## MyChanges: dying starts the level again from scratch, at your checkpoint.
##
## You die when:
##  - your health reaches zero,
##  - you fall into the level's fall-reset zone (the water), or
##  - you fall below `fall_limit_y` anywhere else.
## Then the whole level is loaded again, exactly as when the game started: every platform,
## step, bridge, box, pressure plate, orb holder, monster and the health bar go back to how
## they were. Only one thing is kept: where you respawn. That is the start, or the last
## checkpoint you walked past (see `checkpoints_x`).

## Falling below this height counts as falling out of the level (the old zone is at ~915).
@export var fall_limit_y := 1100.0
## Checkpoints: walk past one of these x positions and you respawn there from then on.
##  1000: before the first water (the tutorial's checkpoint)
##  2800: past the escape gate, before the box slammers
##  4250: before the orb pedestals and the bridge at the end
@export var checkpoints_x: PackedFloat32Array = [1000.0, 2800.0, 4250.0]

## Kept across the reload (static variables live in the script, not in the level).
static var _reload_pending := false
static var _respawn_point := Vector2.INF
## The furthest checkpoint reached this game (-1 = none yet) and where you stand there.
static var _checkpoint_index := -1
static var _checkpoint_point := Vector2.INF

var _player: Node2D
var _hud: Node
var _restarting := false


func _ready() -> void:
	# Let the tutorial put you at its start first; the respawn point goes on top of that.
	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("Player") as Node2D
	for node in get_tree().root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script == null:
			continue
		if script.resource_path.ends_with("player_hud.gd"):
			_hud = node
		elif script.resource_path.ends_with("Levels/area_2d.gd") and node is Area2D:
			# The level's fall-reset zone: falling in there is dying too.
			(node as Area2D).body_entered.connect(_on_fall_zone_entered)
	if _reload_pending:
		_reload_pending = false
		if _respawn_point != Vector2.INF:
			# The tutorial also waits one frame and then moves you to its start: go after it.
			await get_tree().process_frame
			_place_player(_respawn_point)
	else:
		# A fresh start of the game: forget any old checkpoint.
		_respawn_point = Vector2.INF
		_checkpoint_index = -1
		_checkpoint_point = Vector2.INF


func _physics_process(_delta: float) -> void:
	if _restarting or not is_instance_valid(_player):
		return
	var fell := _player.global_position.y > fall_limit_y
	var dead := is_instance_valid(_hud) and float(_hud.get("health")) <= 0.0
	if fell or dead:
		_restart()
		return
	_update_checkpoint()


func _on_fall_zone_entered(body: Node2D) -> void:
	if body == _player:
		_restart()


## Loads the whole level again and remembers where to put you.
func _restart() -> void:
	if _restarting:
		return
	_restarting = true
	if _checkpoint_point != Vector2.INF:
		_respawn_point = _checkpoint_point
	elif "starting_position" in _player:
		_respawn_point = _player.get("starting_position")
	_reload_pending = true
	get_tree().call_deferred("reload_current_scene")


func _place_player(point: Vector2) -> void:
	if not is_instance_valid(_player):
		return
	_player.global_position = point
	if "starting_position" in _player:
		_player.set("starting_position", point)
	if _player is CharacterBody2D:
		(_player as CharacterBody2D).velocity = Vector2.ZERO
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.reset_smoothing()


## Moves the checkpoint forward when you walk past the next one (never backwards).
func _update_checkpoint() -> void:
	var next := _checkpoint_index + 1
	if next >= checkpoints_x.size() or _player.global_position.x < checkpoints_x[next]:
		return
	var point := _ground_at(checkpoints_x[next])
	if point == Vector2.INF:
		return
	_checkpoint_index = next
	_checkpoint_point = point
	if "starting_position" in _player:
		_player.set("starting_position", point)


## Where you stand on the middle lane's ground at this x (you respawn in the middle lane).
func _ground_at(x: float) -> Vector2:
	var from := Vector2(x, _player.global_position.y - 120.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 600.0), 1 << 1)
	if _player is CollisionObject2D:
		query.exclude = [(_player as CollisionObject2D).get_rid()]
	var hit := _player.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector2.INF
	return Vector2(x, float(hit.position.y) - 0.5)
