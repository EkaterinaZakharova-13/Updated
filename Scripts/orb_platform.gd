extends StaticBody2D

signal orb_placed
signal orb_recalled

const GROUND10_SCENE: PackedScene = preload("res://Scenes/Entities/ground_10.tscn")

@export_range(1, 3, 1) var current_layer := 1
@export_range(0.1, 1.0, 0.05) var stored_orb_scale := 0.5
@export var platform_collision_enabled := true
@export var interact_from_any_layer := false
@export var ground_parent_path: NodePath
@export var reveal_platform_paths: Array[NodePath] = []
@export var hide_revealed_platforms_on_recall := true
@export var deactivate_group_on_orb_placed: StringName = &""
@export var reset_crate_path: NodePath
@export var ground_position := Vector2(1828.8, 584.0)
@export_range(1, 3, 1) var ground_collision_layer := 3

@onready var interaction_area: Area2D = $InteractionArea
@onready var platform_collision: CollisionShape2D = $PlatformCollision
@onready var visuals: Node2D = $Visuals
@onready var orb_anchor: Marker2D = $OrbAnchor

var nearby_players: Array[Node2D] = []
var placed_orb: Node2D
var brightness_tween: Tween
var ground_parent: Node2D
var ground_instance: StaticBody2D
var reset_crate: Node2D
var reveal_platforms: Array[Node2D] = []

func _ready() -> void:
	platform_collision.disabled = not platform_collision_enabled
	interaction_area.body_entered.connect(_on_body_entered)
	interaction_area.body_exited.connect(_on_body_exited)
	if not ground_parent_path.is_empty():
		ground_parent = get_node_or_null(ground_parent_path) as Node2D
	if not reset_crate_path.is_empty():
		reset_crate = get_node_or_null(reset_crate_path) as Node2D
	if not reveal_platform_paths.is_empty():
		for path in reveal_platform_paths:
			var platform := get_node_or_null(path) as Node2D
			if platform != null:
				reveal_platforms.append(platform)
		_set_reveal_platform_active(false)

func is_player_in_range(player: Node2D) -> bool:
	if nearby_players.has(player) or interaction_area.overlaps_body(player):
		return true
	var shape_node := interaction_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or shape_node.shape == null:
		return false
	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		return false
	var area_scale := interaction_area.global_scale
	var radius := circle.radius * maxf(absf(area_scale.x), absf(area_scale.y))
	return interaction_area.global_position.distance_squared_to(player.global_position) <= radius * radius

func interact(player: Node2D, orb: Node2D) -> bool:
	if not is_player_in_range(player):
		return false
	if not interact_from_any_layer and int(player.get("current_mask")) != current_layer:
		return false
	if placed_orb != null:
		return false
	if not bool(orb.get("is_active")) or bool(orb.get("is_placing")) or bool(orb.get("is_placed")) or bool(orb.get("is_recalling")):
		return false

	placed_orb = orb
	orb.call("place_on", orb_anchor, self, Vector2.ONE * stored_orb_scale)
	return true

func on_orb_arrived(orb: Node2D) -> void:
	if placed_orb == orb:
		_set_occupied(true)
		_spawn_ground10()
		_set_reveal_platform_active(true)
		_set_group_active(deactivate_group_on_orb_placed, false)
		_reset_linked_crate()
		orb_placed.emit()

func _reset_linked_crate() -> void:
	if is_instance_valid(reset_crate) and reset_crate.has_method("reset_to_initial_position"):
		reset_crate.call("reset_to_initial_position")
func release_orb(orb: Node2D) -> void:
	if placed_orb != orb:
		return

	placed_orb = null
	_set_occupied(false)
	if hide_revealed_platforms_on_recall:
		_set_reveal_platform_active(false)
	if not ground_parent_path.is_empty():
		_set_ground10_active(false)
	orb_recalled.emit()
	if is_instance_valid(orb):
		orb.call("recall_from_platform", self)

func _spawn_ground10() -> void:
	if ground_parent == null:
		return
	if is_instance_valid(ground_instance):
		_set_ground10_active(true)
		return
	ground_instance = GROUND10_SCENE.instantiate() as StaticBody2D
	if ground_instance == null:
		return
	ground_instance.position = ground_position
	ground_instance.collision_layer = 1 << (ground_collision_layer - 1)
	ground_instance.collision_mask = 1
	ground_parent.add_child(ground_instance)
	_set_ground10_active(true)

func _set_reveal_platform_active(active: bool) -> void:
	for platform in reveal_platforms:
		if not is_instance_valid(platform):
			continue
		platform.visible = active
		var collision_shape := platform.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not active)

func _set_group_active(group_name: StringName, active: bool) -> void:
	if group_name == &"":
		return
	for node in get_tree().get_nodes_in_group(group_name):
		var platform := node as Node2D
		if platform == null:
			continue
		platform.visible = active
		var collision_shape := platform.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not active)
func _set_ground10_active(active: bool) -> void:
	if is_instance_valid(ground_instance):
		ground_instance.visible = active
		var collision_shape := ground_instance.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not active)
	_set_ground10_support_collisions(active)

func _set_ground10_support_collisions(active: bool) -> void:
	for support in get_tree().get_nodes_in_group("Ground10Support"):
		var collision_shape := support.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not active)
func _set_occupied(occupied: bool) -> void:
	if brightness_tween and brightness_tween.is_running():
		brightness_tween.kill()
	brightness_tween = create_tween()
	brightness_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var target_color := Color(1.14, 1.08, 0.94, 1.0) if occupied else Color.WHITE
	brightness_tween.tween_property(visuals, "modulate", target_color, 0.22)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") and not nearby_players.has(body):
		nearby_players.append(body)

func _on_body_exited(body: Node2D) -> void:
	nearby_players.erase(body)
