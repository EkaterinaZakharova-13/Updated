extends AnimatableBody2D

enum SlamState { AIRBORNE, SLAMMED, RISING }

const DEPTH_Z_STRIDE := 1024

@export_range(1, 3, 1) var layer_number := 2
@export_range(32.0, 400.0, 4.0) var slam_distance := 136.0
@export_range(8.0, 240.0, 4.0) var rise_speed := 56.0
@export_range(0.1, 10.0, 0.1) var cooldown_seconds := 2.0
@export_range(0.0, 100.0, 0.5) var damage_percent := 5.0
@export_range(0.1, 2.0, 0.1) var damage_recoil_multiplier := 1.6
@export_range(0.0, 3.0, 0.1) var airborne_pause_seconds := 0.6

@onready var player: Node2D = get_tree().get_first_node_in_group("Player") as Node2D
@onready var damage_area: Area2D = $DamageArea
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var _airborne_y := 0.0
var _slam_y := 0.0
var _cooldown_remaining := 0.0
var _airborne_wait_remaining := 0.0
var _state := SlamState.AIRBORNE
var _has_damaged_this_slam := false
var _needs_ground_alignment := true

func _ready() -> void:
	_airborne_y = global_position.y
	_slam_y = _airborne_y + slam_distance
	_airborne_wait_remaining = airborne_pause_seconds
	damage_area.body_entered.connect(_on_body_entered)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.play("Idle")

func _physics_process(delta: float) -> void:
	if _needs_ground_alignment:
		_align_slam_to_platform()
		_needs_ground_alignment = false
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Node2D
	_update_z_order()

	match _state:
		SlamState.AIRBORNE:
			_airborne_wait_remaining = maxf(0.0, _airborne_wait_remaining - delta)
			if _airborne_wait_remaining <= 0.0:
				_start_slam()
		SlamState.SLAMMED:
			_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
			if _cooldown_remaining <= 0.0:
				_state = SlamState.RISING
				animated_sprite.play("SlamToIdle")
		SlamState.RISING:
			global_position.y = move_toward(global_position.y, _airborne_y, rise_speed * delta)
			if is_equal_approx(global_position.y, _airborne_y):
				_state = SlamState.AIRBORNE
				_airborne_wait_remaining = airborne_pause_seconds
				if animated_sprite.animation != "Idle":
					animated_sprite.play("Idle")
	_update_z_order()

func _start_slam() -> void:
	_state = SlamState.SLAMMED
	_has_damaged_this_slam = false
	global_position.y = _slam_y
	_cooldown_remaining = cooldown_seconds
	animated_sprite.play("Slam")
	_damage_player_on_impact()

func _align_slam_to_platform() -> void:
	var collision_mask_for_layer := 1 << (layer_number - 1)
	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + Vector2(0.0, maxf(slam_distance + 500.0, 1000.0)),
		collision_mask_for_layer
	)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var half_height := body_shape.shape.get_rect().size.y * absf(body_shape.global_scale.y) * 0.5
	_slam_y = float(hit.position.y) - half_height

func _update_z_order() -> void:
	z_as_relative = false
	var half_height := body_shape.shape.get_rect().size.y * absf(body_shape.global_scale.y) * 0.5
	var depth_z := layer_number * DEPTH_Z_STRIDE + roundi(global_position.y + half_height) - 64
	if is_instance_valid(player):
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
	if _state != SlamState.SLAMMED or _has_damaged_this_slam or body != player:
		return
	if int(player.get("current_mask")) != layer_number:
		return
	if player.has_method("take_damage_percent"):
		_has_damaged_this_slam = true
		player.call("take_damage_percent", damage_percent, global_position, damage_recoil_multiplier)
