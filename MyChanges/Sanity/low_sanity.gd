extends CanvasLayer
## MyChanges/Sanity: what losing your mind feels like. Reads `sanity` (0..100) from the team's HUD
## (Scenes/UI/player_hud.gd); nothing of theirs is changed.
##
## Above `start_at` (50 %) nothing happens. Below it, as sanity runs down to 0:
##  - Your low-sanity sound (low_sanity.mp3, looping) fades in and grows louder.
##  - The edges of the screen slowly darken and close in, breathing a little.
##  - The camera slowly zooms in a little on her.
## All of it eases in and out slowly, so it creeps up on you and lets go when sanity comes back.

const SOUND := preload("res://MyChanges/Sound/low_sanity.mp3")

## Sanity (%) where it starts.
@export var start_at := 50.0
## How loud the sound is at 0 sanity (dB). The sound itself is about -12 dB.
@export var loudest_db := -4.0
## Zoom at 0 sanity: 0.08 = 8 % closer.
@export var zoom_in := 0.08
## How dark the edges get at 0 sanity (0..1).
@export var edge_darkness := 0.85
## How fast it follows sanity (higher = quicker).
@export var ease_speed := 0.8

const EDGE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;   // 0..1
uniform float inner = 0.8;      // where the dark starts (from the middle, 1 = corner)
uniform vec2 aspect = vec2(1.777, 1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * aspect / length(aspect);
	float d = length(p) * 1.41421;
	float dark = smoothstep(inner, inner + 0.75, d);
	COLOR = vec4(0.0, 0.0, 0.0, dark * strength);
}
"""

var _hud: Node
var _level := 0.0       # 0 = sane, 1 = no sanity left (eased)
var _time := 0.0
var _edges: ColorRect
var _material: ShaderMaterial
var _sound: AudioStreamPlayer
var _base_zoom := Vector2.ZERO


func _ready() -> void:
	# Over the level and the darkness (layer 1, this node comes after it), under the HUD (2).
	layer = 1
	_edges = ColorRect.new()
	_edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = EDGE_SHADER
	_material.shader = shader
	_edges.material = _material
	add_child(_edges)
	var stream := SOUND.duplicate() as AudioStreamMP3
	stream.loop = true
	_sound = AudioStreamPlayer.new()
	_sound.stream = stream
	_sound.volume_db = -80.0
	add_child(_sound)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_hud):
		_find_hud()
	var sanity := 100.0
	if is_instance_valid(_hud):
		sanity = float(_hud.get("sanity"))
	var target := clampf((start_at - sanity) / start_at, 0.0, 1.0)
	_level = move_toward(_level, target, delta * ease_speed * (0.5 + absf(target - _level)))

	# The sound: comes in quietly at 50 % and grows; a curve, so it creeps in.
	if _level > 0.001:
		_sound.volume_db = loudest_db + linear_to_db(pow(_level, 1.6))
		if not _sound.playing:
			_sound.play()
	elif _sound.playing:
		_sound.stop()

	# The edges close in and breathe.
	var breath := 0.5 + 0.5 * sin(_time * lerpf(1.2, 2.4, _level))
	_material.set_shader_parameter("strength", edge_darkness * _level * (0.9 + 0.1 * breath))
	_material.set_shader_parameter("inner", lerpf(0.85, 0.25, _level) - 0.04 * breath * _level)
	var size := get_viewport().get_visible_rect().size
	_material.set_shader_parameter("aspect", Vector2(size.x / maxf(size.y, 1.0), 1.0))

	_update_zoom()


## The HUD eases the camera toward its own "normal" zoom (times its dash/orb zoom). Moving that
## normal zoom in makes the HUD carry this zoom along smoothly, together with its own.
func _update_zoom() -> void:
	if not is_instance_valid(_hud) or not bool(_hud.get("camera_zoom_initialized")):
		return
	if _base_zoom == Vector2.ZERO:
		_base_zoom = _hud.get("normal_camera_zoom")
	_hud.set("normal_camera_zoom", _base_zoom * (1.0 + zoom_in * smoothstep(0.0, 1.0, _level)))


func _find_hud() -> void:
	_base_zoom = Vector2.ZERO
	for node in get_tree().root.find_children("*", "Control", true, false):
		var script: Script = node.get_script()
		if script and script.resource_path.ends_with("player_hud.gd"):
			_hud = node
			return
