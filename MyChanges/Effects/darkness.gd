extends CanvasLayer
## MyChanges/Effects: a darker, creepier picture. Darkens the world (the lights still glow),
## adds a slowly breathing vignette and fine grain (see darkness.gdshader). The lower your
## sanity, the more the darkness closes in.
## It draws over the level but under the HUD, the tutorial and the menus.

const SHADER := preload("res://MyChanges/Effects/darkness.gdshader")

## How bright the dark parts stay (1 = no change).
@export_range(0.0, 1.0) var brightness := 0.68
@export_range(0.0, 1.0) var vignette_strength := 0.75
@export_range(0.0, 1.0) var desaturate := 0.35
@export_range(0.0, 0.2) var grain := 0.035
## How much the details (bark, leaves, grass) stand out.
@export_range(0.0, 3.0) var detail := 1.1

var _material: ShaderMaterial
var _hud: Node
var _dread := 0.0


func _ready() -> void:
	layer = 1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	rect.material = _material
	add_child(rect)
	_apply()
	_lift_hud.call_deferred()


func _apply() -> void:
	_material.set_shader_parameter("brightness", brightness)
	_material.set_shader_parameter("vignette_strength", vignette_strength)
	_material.set_shader_parameter("desaturate", desaturate)
	_material.set_shader_parameter("grain", grain)
	_material.set_shader_parameter("detail", detail)


## The HUD is on layer 1 too; move it above the darkness so it stays readable.
func _lift_hud() -> void:
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node == self:
			continue
		var script: Script = node.get_script()
		var is_hud := node.name == "PlayerHUD" or (script != null and script.resource_path.ends_with("player_hud.gd"))
		if is_hud or node.get_node_or_null("Vignette") != null:
			(node as CanvasLayer).layer = maxi((node as CanvasLayer).layer, 2)


func _process(delta: float) -> void:
	if not is_instance_valid(_hud):
		for node in get_tree().root.find_children("*", "", true, false):
			var script: Script = node.get_script()
			if script and script.resource_path.ends_with("player_hud.gd"):
				_hud = node
				break
	var target := 0.0
	if is_instance_valid(_hud) and "sanity" in _hud:
		# Below half sanity the darkness starts closing in.
		target = clampf(1.0 - float(_hud.get("sanity")) / 50.0, 0.0, 1.0)
	_dread = move_toward(_dread, target, delta * 0.5)
	_material.set_shader_parameter("dread", _dread)
