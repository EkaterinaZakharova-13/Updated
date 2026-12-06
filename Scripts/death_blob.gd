extends Node2D

var velocity := Vector2.ZERO
var gravity := 900.0
var radius := 3.0
var bounce := 0.2
var collision_mask := 7
var excluded_rid := RID()
var landed := false
var bounce_count := 0
var blob_sprite: Sprite2D

func setup(texture: Texture2D, tint: Color, size: Vector2, initial_velocity: Vector2, source_rid: RID, floor_mask: int) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	velocity = initial_velocity
	excluded_rid = source_rid
	collision_mask = floor_mask
	radius = 1.8 + size.x * 5.0

	blob_sprite = Sprite2D.new()
	blob_sprite.texture = texture
	blob_sprite.scale = size
	blob_sprite.modulate = tint
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	blob_sprite.material = additive
	add_child(blob_sprite)

	var fade := create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_interval(randf_range(1.0, 1.6))
	fade.tween_property(blob_sprite, "modulate:a", 0.0, 0.55)
	fade.tween_callback(queue_free)

func _process(delta: float) -> void:
	if landed:
		_roll_along_ground(delta)
		return

	velocity.y += gravity * delta
	var start := global_position
	var destination := start + velocity * delta
	var hit := _raycast_floor(start, destination + Vector2.DOWN * radius)
	if not hit.is_empty() and Vector2(hit["normal"]).y < -0.5 and velocity.y >= 0.0:
		global_position = Vector2(hit["position"].x, hit["position"].y - radius)
		if absf(velocity.y) > 48.0 and bounce_count < 2:
			velocity.y = -velocity.y * bounce
			velocity.x *= 0.72
			bounce_count += 1
		else:
			velocity.y = 0.0
			landed = true
		return

	global_position = destination

func _roll_along_ground(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
	var next_x := global_position.x + velocity.x * delta
	var from := Vector2(next_x, global_position.y - radius - 2.0)
	var to := Vector2(next_x, global_position.y + radius + 10.0)
	var hit := _raycast_floor(from, to)
	if hit.is_empty() or Vector2(hit["normal"]).y > -0.5:
		landed = false
		velocity.y = 0.0
		global_position.x = next_x
		return

	global_position = Vector2(next_x, hit["position"].y - radius)
	if absf(velocity.x) < 5.0:
		velocity.x = 0.0

func _raycast_floor(from: Vector2, to: Vector2) -> Dictionary:
	var state := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
	query.exclude = [excluded_rid]
	query.collide_with_areas = false
	return state.intersect_ray(query)