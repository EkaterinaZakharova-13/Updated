extends Node2D
## MyChanges/Sloth: a Reliquary of Slumber.
##
## Your stone column (reliquary_column.png, cut by Tools/make_column.gd); the orb rests on top. While your orb is inside it, every
## Shade and box slammer within `sleep_radius` falls asleep: the shades melt into wisps and
## the slammers stay up in the air. Take the orb back (F) and they wake up again.
## Slumber is restful: the orb drains your sanity only half as fast in here as in a crate.

const ORB_HOLDER := preload("res://Scenes/Entities/orb_platform.tscn")
const COLUMN_TEXTURE := preload("res://MyChanges/Sloth/reliquary_column.png")
## How high above the column top the orb floats (px).
const ORB_LIFT := 18.0

@export var sleep_radius := 600.0
@export var column_height := 150.0
## Sanity given back per second while the orb sleeps here (the HUD drains 5 per second).
@export var sanity_rest_per_second := 2.5

var holder: Node2D
var _column: Sprite2D
var _halo: Sprite2D
var _sleeping_slammers := {}
var _lit := 0.0
var _hud: Node


func _ready() -> void:
	add_to_group("SlothReliquaries")
	_column = Sprite2D.new()
	_column.texture = COLUMN_TEXTURE
	_column.offset = Vector2(0.0, -COLUMN_TEXTURE.get_height() * 0.5)
	var s := column_height / COLUMN_TEXTURE.get_height()
	_column.scale = Vector2(s, s)
	_column.position = Vector2(0.0, 4.0)
	_column.modulate = Color(0.85, 0.88, 0.95)
	_column.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_column)

	holder = ORB_HOLDER.instantiate()
	holder.set("platform_collision_enabled", false)
	holder.set("interact_from_any_layer", true)
	add_child(holder)
	# Only the holder's workings: the column is its look. The orb rests on the column's top.
	var visuals := holder.get_node_or_null("Visuals") as CanvasItem
	if visuals:
		visuals.visible = false
	var anchor := holder.get_node("OrbAnchor") as Node2D
	holder.position = Vector2(0.0, 4.0 - column_height - ORB_LIFT - anchor.position.y)

	# A soft light around the column while it lulls things to sleep.
	_halo = Sprite2D.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.7, 0.78, 1.0, 0.55))
	gradient.set_color(1, Color(0.7, 0.78, 1.0, 0.0))
	var light := GradientTexture2D.new()
	light.gradient = gradient
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(0.5, 0.0)
	light.width = 256
	light.height = 256
	_halo.texture = light
	_halo.scale = Vector2(1.4, 1.4)
	_halo.position = Vector2(0.0, -column_height * 0.6)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = additive
	_halo.modulate.a = 0.0
	add_child(_halo)
	z_as_relative = false
	z_index = 1500


## True while the orb rests inside.
func is_active() -> bool:
	if not is_instance_valid(holder):
		return false
	var orb := holder.get("placed_orb") as Node2D
	return is_instance_valid(orb) and bool(orb.get("is_placed"))


## Does it put something at this position to sleep right now?
func lulls(point: Vector2) -> bool:
	return is_active() and absf(point.x - global_position.x) <= sleep_radius


func _physics_process(delta: float) -> void:
	var active := is_active()
	if active:
		_rest_sanity(delta)
	_lit = move_toward(_lit, 1.0 if active else 0.0, delta * 2.0)
	_halo.modulate.a = _lit
	_halo.scale = Vector2.ONE * (1.3 + 0.08 * sin(Time.get_ticks_msec() / 600.0))
	_column.modulate = Color(0.85, 0.88, 0.95).lerp(Color(1.15, 1.2, 1.4), _lit)
	for slammer in get_tree().get_nodes_in_group("SlothSlammers"):
		var near := absf(slammer.global_position.x - global_position.x) <= sleep_radius
		if active and near:
			# Let it finish a slam first; it falls asleep once it is back up in the air.
			if not _sleeping_slammers.has(slammer) and int(slammer.get("_state")) == 0:
				_sleeping_slammers[slammer] = true
				slammer.set_physics_process(false)
				slammer.modulate = Color(0.5, 0.55, 0.75)
				var sprite := slammer.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
				if sprite:
					sprite.pause()
		elif _sleeping_slammers.has(slammer):
			_sleeping_slammers.erase(slammer)
			slammer.set_physics_process(true)
			slammer.modulate = Color.WHITE
			var sprite := slammer.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
			if sprite:
				sprite.play()


func _rest_sanity(delta: float) -> void:
	if not is_instance_valid(_hud):
		for node in get_tree().root.find_children("*", "Control", true, false):
			var script: Script = node.get_script()
			if script and script.resource_path.ends_with("player_hud.gd"):
				_hud = node
				break
	if is_instance_valid(_hud) and "sanity" in _hud and float(_hud.get("sanity")) > 0.0:
		_hud.set("sanity", minf(100.0, float(_hud.get("sanity")) + sanity_rest_per_second * delta))
