extends AnimatableBody2D

enum SlamState { AIRBORNE, FALLING, SLAMMED, RISING }

const DEPTH_Z_STRIDE := 1024
const PRE_SLAM_SHAKE_DURATION := 0.4
const PRE_SLAM_SHAKE_FREQUENCY := 14.0
const PRE_SLAM_SHAKE_AMPLITUDE := 3.5
const SLAM_FRAME_BODY_BOTTOMS := [407, 398, 389, 381, 382, 381, 366, 360]

@export_range(1, 3, 1) var layer_number := 2
@export_range(0, 3, 1) var visual_layer_number := 0
@export_range(32.0, 400.0, 4.0) var slam_distance := 136.0
@export_range(240.0, 4000.0, 40.0) var slam_speed := 900.0
@export_range(8.0, 240.0, 4.0) var rise_speed := 56.0
@export_range(0.1, 10.0, 0.1) var cooldown_seconds := 2.0
@export_range(0.0, 100.0, 0.5) var damage_percent := 5.0
@export_range(0.1, 2.0, 0.1) var damage_recoil_multiplier := 1.6
@export var damage_any_layer := false
@export_range(0.0, 3.0, 0.1) var airborne_pause_seconds := 0.6
@export var render_behind_target_path: NodePath
@export var activation_crate_path: NodePath
@export var activation_platform_path: NodePath
@export var hide_until_activation := true
## Hits you in every lane, and always falls all the way down to the bottom (front) lane.
@export var hit_all_lanes := true
## The lane whose floor it lands on when hit_all_lanes is on (3 = the front, lowest lane).
@export_range(1, 3, 1) var bottom_lane := 3

@onready var player: Node2D = get_tree().get_first_node_in_group("Player") as Node2D
@onready var damage_area: Area2D = $DamageArea
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var impact_shockwave: Line2D = $ImpactShockwave
var _animated_sprite_rest_position := Vector2.ZERO
var _animated_sprite_rest_offset := Vector2.ZERO
var _pre_slam_shake_phase := 0.0
var _impact_shockwave_tween: Tween
@onready var activation_glow: GPUParticles2D = get_node_or_null("ActivationGlow") as GPUParticles2D

var render_behind_target: Node2D
var activation_crate: Node2D
var activation_platform: Node2D
var _activation_required := false
var _movement_active := true
var _airborne_y := 0.0
var _slam_y := 0.0
var _cooldown_remaining := 0.0
var _airborne_wait_remaining := 0.0
var _state := SlamState.AIRBORNE
var _has_damaged_this_slam := false
var _needs_ground_alignment := true
var _ignores_player_during_slam := false

func _ready() -> void:
	_animated_sprite_rest_position = animated_sprite.position
	_animated_sprite_rest_offset = animated_sprite.offset
	animated_sprite.frame_changed.connect(_align_slam_sprite_to_ground)
	animated_sprite.animation_changed.connect(_align_slam_sprite_to_ground)
	var assigned_layer := _get_collision_layer_number()
	if assigned_layer > 0:
		layer_number = assigned_layer
		collision_mask = 1 << (layer_number - 1)
	if not render_behind_target_path.is_empty():
		render_behind_target = get_node_or_null(render_behind_target_path) as Node2D
	_activation_required = not activation_crate_path.is_empty() or not activation_platform_path.is_empty()
	if not activation_crate_path.is_empty():
		activation_crate = get_node_or_null(activation_crate_path) as Node2D
	if not activation_platform_path.is_empty():
		activation_platform = get_node_or_null(activation_platform_path) as Node2D
	if _activation_required:
		_movement_active = false
		visible = not hide_until_activation
	_airborne_y = global_position.y
	_slam_y = _airborne_y + slam_distance
	_airborne_wait_remaining = airborne_pause_seconds
	damage_area.body_entered.connect(_on_body_entered)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.play("Idle")

func _physics_process(delta: float) -> void:
	if _activation_required:
		var should_move := false
		if is_instance_valid(activation_crate) and activation_crate.has_method("can_be_pushed"):
			should_move = bool(activation_crate.call("can_be_pushed"))
		elif is_instance_valid(activation_platform):
			var has_placed_orb_property := false
			for property in activation_platform.get_property_list():
				if StringName(property.get("name", "")) == &"placed_orb":
					has_placed_orb_property = true
					break
			if has_placed_orb_property:
				var platform_orb := activation_platform.get("placed_orb") as Node2D
				should_move = (
					is_instance_valid(platform_orb)
					and bool(platform_orb.get("is_placed"))
					and platform_orb.get("placed_platform") == activation_platform
				)
			else:
				should_move = activation_platform.visible
		if should_move != _movement_active:
			_set_movement_active(should_move)
		if not _movement_active:
			_update_z_order()
			return
	if _needs_ground_alignment:
		var aligned_to_platform := _align_slam_to_platform()
		if aligned_to_platform or not _activation_required:
			_needs_ground_alignment = false
		elif _activation_required:
			_update_z_order()
			return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Node2D
	_update_z_order()

	match _state:
		SlamState.AIRBORNE:
			_airborne_wait_remaining = maxf(0.0, _airborne_wait_remaining - delta)
			_update_pre_slam_shake(delta)
			if _airborne_wait_remaining <= 0.0:
				animated_sprite.offset = _animated_sprite_rest_offset
				_start_slam()
		SlamState.FALLING:
			var remaining_to_limit := maxf(0.0, _slam_y - global_position.y)
			var fall_step := minf(slam_speed * delta, remaining_to_limit)
			var collision := move_and_collide(Vector2(0.0, fall_step), false, 0.0)
			if is_instance_valid(player) and damage_area.overlaps_body(player):
				_try_damage_player(player)
			var landed_on_ground := false
			if collision != null:
				var hit_body := collision.get_collider() as Node2D
				if hit_body == player:
					_try_damage_player(player)
				else:
					landed_on_ground = true
			if landed_on_ground or global_position.y >= _slam_y - 0.01:
				_state = SlamState.SLAMMED
				_play_impact_shockwave()
				_cooldown_remaining = cooldown_seconds
				_damage_player_on_impact()
		SlamState.SLAMMED:
			_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
			if _cooldown_remaining <= 0.0:
				_state = SlamState.RISING
				animated_sprite.play("SlamToIdle")
		SlamState.RISING:
			global_position.y = move_toward(global_position.y, _airborne_y, rise_speed * delta)
			if is_equal_approx(global_position.y, _airborne_y):
				_set_player_collision_ignored(false)
				_state = SlamState.AIRBORNE
				_airborne_wait_remaining = airborne_pause_seconds
				if animated_sprite.animation != "Idle":
					animated_sprite.play("Idle")
	_update_z_order()

func _update_pre_slam_shake(delta: float) -> void:
	if _airborne_wait_remaining > PRE_SLAM_SHAKE_DURATION:
		animated_sprite.offset = _animated_sprite_rest_offset
		_pre_slam_shake_phase = 0.0
		return
	var shake_progress := 1.0 - clampf(_airborne_wait_remaining / PRE_SLAM_SHAKE_DURATION, 0.0, 1.0)
	_pre_slam_shake_phase += delta * TAU * PRE_SLAM_SHAKE_FREQUENCY
	var shake_x := sin(_pre_slam_shake_phase) * PRE_SLAM_SHAKE_AMPLITUDE * shake_progress
	animated_sprite.offset = Vector2(_animated_sprite_rest_offset.x + shake_x, _animated_sprite_rest_offset.y)

func _align_slam_sprite_to_ground() -> void:
	if animated_sprite.animation != "Slam":
		animated_sprite.position = _animated_sprite_rest_position
		return
	var frame_index := clampi(animated_sprite.frame, 0, SLAM_FRAME_BODY_BOTTOMS.size() - 1)
	var collider_bottom_local := body_shape.position.y + body_shape.shape.get_rect().size.y * body_shape.scale.y * 0.5
	var sprite_bottom_local := float(SLAM_FRAME_BODY_BOTTOMS[frame_index]) - 256.0
	animated_sprite.position = Vector2(
		_animated_sprite_rest_position.x,
		collider_bottom_local - sprite_bottom_local * animated_sprite.scale.y
	)
func _play_impact_shockwave() -> void:
	if not is_instance_valid(impact_shockwave):
		return
	if _impact_shockwave_tween != null and _impact_shockwave_tween.is_running():
		_impact_shockwave_tween.kill()
	impact_shockwave.visible = true
	impact_shockwave.scale = Vector2(0.08, 0.2)
	impact_shockwave.modulate = Color.WHITE
	_impact_shockwave_tween = create_tween().set_parallel(true)
	_impact_shockwave_tween.tween_property(impact_shockwave, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_impact_shockwave_tween.tween_property(impact_shockwave, "modulate:a", 0.0, 0.22)
	_impact_shockwave_tween.chain().tween_callback(func() -> void:
		impact_shockwave.visible = false
	)
func _get_collision_layer_number() -> int:
	for candidate_layer in range(1, 4):
		if get_collision_layer_value(candidate_layer):
			return candidate_layer
	return 0

func _set_movement_active(active: bool) -> void:
	_set_player_collision_ignored(false)
	var just_activated := active and not _movement_active
	_movement_active = active
	global_position.y = _airborne_y
	_state = SlamState.AIRBORNE
	_has_damaged_this_slam = false
	_cooldown_remaining = 0.0
	_airborne_wait_remaining = airborne_pause_seconds
	_slam_y = _airborne_y + slam_distance
	_needs_ground_alignment = active
	if _activation_required:
		visible = active or not hide_until_activation
	if just_activated and is_instance_valid(activation_glow):
		activation_glow.emitting = true
		activation_glow.restart()
	_pre_slam_shake_phase = 0.0
	animated_sprite.offset = _animated_sprite_rest_offset
	animated_sprite.play("Idle")

func _start_slam() -> void:
	animated_sprite.offset = _animated_sprite_rest_offset
	_pre_slam_shake_phase = 0.0
	_set_player_collision_ignored(true)
	# Land on the floor of the landing lane only, so it never stops early on a lane behind it.
	collision_mask = _landing_mask()
	_state = SlamState.FALLING
	_has_damaged_this_slam = false
	animated_sprite.play("Slam")
	_align_slam_sprite_to_ground()

func _set_player_collision_ignored(ignored: bool) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Node2D
	var player_body := player as PhysicsBody2D
	if player_body == null or ignored == _ignores_player_during_slam:
		return
	if ignored:
		add_collision_exception_with(player_body)
	else:
		remove_collision_exception_with(player_body)
	_ignores_player_during_slam = ignored
func _align_slam_to_platform() -> bool:
# Probe only this slammer's assigned layer. The body mask includes all layers
	# so it can hit the player and bridge, but landing must ignore other floors.
	var collision_mask_for_layer := _landing_mask()
	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + Vector2(0.0, 10000.0),
		collision_mask_for_layer
	)
	query.exclude = [get_rid()]
	if is_instance_valid(player):
		var player_body := player as CollisionObject2D
		if player_body != null:
			query.exclude.append(player_body.get_rid())
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var half_height := body_shape.shape.get_rect().size.y * absf(body_shape.global_scale.y) * 0.5
	# The shape sits a little off the body's origin, so measure to its real bottom edge.
	var bottom_offset := (body_shape.global_position.y - global_position.y) + half_height
	_slam_y = minf(float(hit.position.y) - bottom_offset + 0.1, _airborne_y + slam_distance)
	return true

func _landing_mask() -> int:
	return 1 << ((bottom_lane if hit_all_lanes else layer_number) - 1)

func _update_z_order() -> void:
	z_as_relative = false
	var half_height := body_shape.shape.get_rect().size.y * absf(body_shape.global_scale.y) * 0.5
	var render_layer := visual_layer_number if visual_layer_number > 0 else layer_number
	var depth_z := render_layer * DEPTH_Z_STRIDE + roundi(global_position.y + half_height) - 64
	if is_instance_valid(render_behind_target):
		depth_z = render_behind_target.z_index - 1
	elif visual_layer_number <= 0 and is_instance_valid(player):
		depth_z = player.z_index - 64
	z_index = clampi(depth_z, -4096, 4096)

func _on_animation_finished() -> void:
	if animated_sprite.animation == "SlamToIdle":
		animated_sprite.play("Idle")

func _damage_player_on_impact() -> void:
	await get_tree().physics_frame
	if _state != SlamState.SLAMMED or _has_damaged_this_slam or not is_instance_valid(player):
		return
	if not damage_area.overlaps_body(player):
		return
	_try_damage_player(player)

func _on_body_entered(body: Node2D) -> void:
	_try_damage_player(body)

func _try_damage_player(body: Node2D) -> void:
	if (_state != SlamState.FALLING and _state != SlamState.SLAMMED) or _has_damaged_this_slam or body != player:
		return
	if not hit_all_lanes and not damage_any_layer and int(player.get("current_mask")) != layer_number:
		return
	if player.has_method("take_damage_percent"):
		_has_damaged_this_slam = true
		player.call("take_damage_percent", damage_percent, global_position, damage_recoil_multiplier)
