extends Node2D
## MyChanges: the tutorial at the start of the level.
##
## One quiet line of text at the bottom middle of the screen tells you the next thing to do.
## As soon as you have done it, it fades away and never comes back.
##
##  - walk, jump: small first lines, gone once you have walked / jumped
##  - THE GRABBING TREE: a tree that reaches for you; you can only pass by dashing through it
##  - THE SEALED SHRINE: call your orb (R), give it to the shrine (F): the thorns sink away.
##    Then call the orb back (F) and take it with you.
##  - In the level: the first hunter (lanes), the first box (orb in, push) and the first
##    orb holder on the island.
## The keys are read from the controls, so they stay right after changing them in Settings.

@export var level_path: NodePath = ^"../Main"

@export_group("Layout")
## Where the player starts (x). The original start was at x = 560.
@export var start_x := -2000.0
## An invisible wall this far left of the start.
@export var wall_margin := 160.0
## x of the dash gate (the grabbing tree you have to dash through).
@export var dash_gate_x := -1350.0
## x of the shrine gate (opens when the orb is in the shrine).
@export var shrine_gate_x := -500.0
## Floor height of the middle lane (where the gates and the shrine stand).
@export var floor_y := 520.0
@export var hunter_x := 700.0
@export var crate_path: NodePath = ^"../Main/OrbCrate"
@export var holder_path: NodePath = ^"../Main/LayerManager/Layer3/OrbPlatform2"
## Respawn point just before the water (between the first box and the water). Once you
## have walked past it, falling in the water brings you back here, not to the tutorial start.
@export var checkpoint_x := 1000.0

@export_group("Prompt")
## Height of the prompt on the screen (0 = top, 1 = bottom).
@export_range(0.0, 1.0) var prompt_height := 0.8
@export var text_size := 34
@export var title_size := 15
@export var text_color := Color(0.86, 0.89, 0.95)
@export var title_color := Color(0.93, 0.8, 0.58)
@export var key_color := Color(0.93, 0.95, 1.0)

@export_group("Thorns")
@export var thorn_color := Color(0.03, 0.035, 0.055)
@export var thorn_rim_color := Color(0.6, 0.7, 0.88, 0.32)
@export var seal_color := Color(1.0, 0.74, 0.42)

const FONT_MARCELLUS := "res://Assets/UI/Fonts/Marcellus-Regular.ttf"
const HOLDER_SCENE := preload("res://Scenes/Entities/orb_platform.tscn")
const GRABBING_TREE := preload("res://MyChanges/Tutorial/GrabbingTree/grabbing_tree.gd")
const GATE_WIDTH := 70.0
## What you have learned (MyChanges/Hints): kept through deaths, so nothing is taught twice.
const LEARNED := preload("res://MyChanges/Hints/learned.gd")
const STEP_IDS := ["walk", "jump", "dash", "call_orb", "give_orb", "recall_orb", "lanes",
		"crate_orb", "crate_lane", "crate_push", "holder"]

var _player: Node2D
var _orb: Node2D
var _time := 0.0
var _start_lane := 2
var _crate_start_x := 0.0
var _crate_start_known := false

var _dash_gate: Dictionary = {}
var _shrine_gate: Dictionary = {}
var _shrine: Node2D
var _crate: Node2D
var _holder: Node2D

## Steps that are done never show again.
var _done := {}
## What the prompt shows now: [id, title, text] (id "" = nothing).
var _shown_id := ""
var _prompt_alpha := 0.0
var _prompt_lift := 0.0

var _font_text: FontVariation
var _font_title: FontVariation
var _font_key: FontVariation
var _layer: CanvasLayer
var _prompt: Control
var _shade: TextureRect
var _title_row: HBoxContainer
var _title_label: Label
var _body_row: HBoxContainer


func _ready() -> void:
	_make_fonts()
	_make_prompt()
	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("Player") as Node2D
	if _player == null or get_node_or_null(level_path) == null:
		return
	_orb = _player.get_node_or_null("Orb") as Node2D
	_start_lane = int(_player.get("current_mask"))
	_move_start()
	_dash_gate = _make_tree_gate(dash_gate_x)
	_shrine_gate = _make_gate(shrine_gate_x, 23, true)
	_shrine = HOLDER_SCENE.instantiate() as Node2D
	_shrine.name = "TutorialShrine"
	add_child(_shrine)
	_shrine.global_position = Vector2(shrine_gate_x - 150.0, floor_y - 2.0)
	_shrine.set("collision_layer", 0)  # decoration you walk past, not a wall
	_shrine.z_as_relative = false
	_shrine.z_index = 2300
	_crate = get_node_or_null(crate_path) as Node2D
	_holder = get_node_or_null(holder_path) as Node2D
	if _crate:
		_remember_crate_start()


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_time += delta
	_update_dash_gate(delta)
	_update_shrine_gate(delta)
	_check_done()
	_update_checkpoint()
	_update_prompt(delta)


## Moves the respawn point to the checkpoint the first time you reach it.
var _checkpoint_reached := false
func _update_checkpoint() -> void:
	if _checkpoint_reached or _player.global_position.x < checkpoint_x - 150.0:
		return
	_checkpoint_reached = true
	if "starting_position" in _player:
		var start: Vector2 = _player.get("starting_position")
		_player.set("starting_position", Vector2(checkpoint_x, start.y))


# ------------------------------------------------------------------ steps

## Marks steps as done when you have done them.
func _check_done() -> void:
	# Learned before (also before a death and reload): not taught again.
	for id in STEP_IDS:
		if LEARNED.knows(id):
			_done[id] = true
	var px := _player.global_position.x
	if absf(px - start_x) > 140.0:
		_done["walk"] = true
	var body := _player as CharacterBody2D
	if body and body.velocity.y < -200.0:
		_done["jump"] = true
	if px > dash_gate_x + GATE_WIDTH * 0.5 + 20.0:
		_done["dash"] = true
	if _orb and bool(_orb.get("is_active")):
		_done["call_orb"] = true
	if _shrine_gate.get("done", false):
		_done["give_orb"] = true
	var orb_in_shrine := is_instance_valid(_shrine) and _shrine.get("placed_orb") != null
	if _done.has("give_orb") and not orb_in_shrine:
		_done["recall_orb"] = true
	if int(_player.get("current_mask")) != _start_lane or px > hunter_x + 250.0:
		_done["lanes"] = true
	if is_instance_valid(_crate):
		if _crate.get("placed_orb") != null:
			_done["crate_orb"] = true
		if _crate_start_known and absf(_crate.global_position.x - _crate_start_x) > 20.0:
			_done["crate_push"] = true
	if is_instance_valid(_holder) and _holder.get("placed_orb") != null:
		_done["holder"] = true
	for id in _done:
		LEARNED.learn(id)
	# Giving the orb to the shrine is the same as giving it to a holder.
	if _done.has("give_orb"):
		LEARNED.learn("holder")


## The first step that is not done and fits where you are: [id, title, text].
func _current_step() -> Array:
	var px := _player.global_position.x
	var near_shrine := is_instance_valid(_shrine) and absf(px - _shrine.global_position.x) < 420.0
	var orb_in_shrine := is_instance_valid(_shrine) and _shrine.get("placed_orb") != null
	var steps := [
		["walk", "", "[left]  [right]   to walk", px < dash_gate_x - 200.0],
		["jump", "", "[jump]   to jump", _done.has("walk") and px < dash_gate_x - 200.0],
		["dash", "the grabbing tree", "[dash]   dash through it  -  nothing can touch you mid-dash",
				absf(px - dash_gate_x) < 420.0],
		["call_orb", "the sealed shrine", "[orb_toggle]   call your orb", near_shrine],
		["give_orb", "the sealed shrine", "[orb_platform]   give your orb to the shrine", near_shrine],
		["recall_orb", "", "[orb_platform]   call your orb back to you", orb_in_shrine and px > shrine_gate_x],
		["lanes", "the hunter", "[further]  [closer]   step into another lane  -  it only sees its own",
				absf(px - hunter_x) < 450.0 and px < hunter_x + 60.0],
		["crate_orb", "the box", "[orb_platform]   put your orb in the box  -  the water will answer", _near(_crate, 300.0)],
		["crate_lane", "the box", "[further]  [closer]   step into the box's lane  -  only there can you move it",
				_near(_crate, 300.0) and _done.has("crate_orb") and not _done.has("crate_push")
				and not _done.has("lanes")
				and int(_player.get("current_mask")) != int(_crate.get("current_layer"))],
		["crate_push", "the box", "walk into the box to push it",
				_near(_crate, 300.0) and _done.has("crate_orb")],
		["holder", "orb holder", "[orb_platform]   give your orb to the holder  -  a path appears",
				_near(_holder, 260.0)],
	]
	for step in steps:
		if not _done.has(step[0]) and step[3]:
			return [step[0], step[1], step[2]]
	return ["", "", ""]


func _near(target: Node2D, distance: float) -> bool:
	return is_instance_valid(target) and _player.global_position.distance_to(target.global_position) < distance


# ------------------------------------------------------------------ prompt

func _update_prompt(delta: float) -> void:
	var step := _current_step()
	var wanted: String = step[0]
	if wanted != _shown_id:
		# Fade the old line out first (drifting up a little), then show the new one.
		_prompt_alpha = move_toward(_prompt_alpha, 0.0, delta * 2.5)
		_prompt_lift = move_toward(_prompt_lift, 14.0, delta * 30.0)
		if _prompt_alpha <= 0.0:
			_shown_id = wanted
			_set_prompt(step[1], step[2])
			_prompt_lift = -8.0
	else:
		_prompt_alpha = move_toward(_prompt_alpha, 1.0 if wanted != "" else 0.0, delta * 1.6)
		_prompt_lift = move_toward(_prompt_lift, 0.0, delta * 30.0)
	_prompt.modulate.a = _prompt_alpha
	_prompt.visible = _prompt_alpha > 0.0
	var view := get_viewport().get_visible_rect().size
	var size := _prompt.get_combined_minimum_size()
	_prompt.size = size
	_prompt.position = Vector2((view.x - size.x) * 0.5, view.y * prompt_height - size.y * 0.5 - _prompt_lift)
	_shade.size = Vector2(maxf(size.x * 1.6, 700.0), size.y * 3.2)
	_shade.position = _prompt.position + (size - _shade.size) * 0.5
	_shade.modulate.a = _prompt_alpha
	_shade.visible = _prompt.visible


func _make_fonts() -> void:
	# Marcellus has one weight, so the variations only change letter spacing.
	_font_text = FontVariation.new()
	_font_text.base_font = load(FONT_MARCELLUS)
	_font_text.spacing_glyph = 1
	_font_title = FontVariation.new()
	_font_title.base_font = load(FONT_MARCELLUS)
	_font_title.spacing_glyph = 4
	_font_key = FontVariation.new()
	_font_key.base_font = load(FONT_MARCELLUS)
	_font_key.spacing_glyph = 1


func _make_prompt() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_shade = TextureRect.new()
	_shade.texture = _soft_shade()
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_shade)
	_prompt = VBoxContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_constant_override("separation", 6)
	_prompt.visible = false
	_layer.add_child(_prompt)

	_title_row = HBoxContainer.new()
	_title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_row.add_theme_constant_override("separation", 14)
	_title_row.add_child(_line(false))
	_title_label = _label("", _font_title, title_size, title_color)
	_title_row.add_child(_title_label)
	_title_row.add_child(_line(true))
	_prompt.add_child(_title_row)

	_body_row = HBoxContainer.new()
	_body_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_body_row.add_theme_constant_override("separation", 10)
	_prompt.add_child(_body_row)


func _set_prompt(title: String, text: String) -> void:
	_title_row.visible = not title.is_empty()
	_title_label.text = title.to_upper()
	for child in _body_row.get_children():
		_body_row.remove_child(child)
		child.queue_free()
	var regex := RegEx.create_from_string("\\[([a-z_]+)\\]")
	var last := 0
	for found in regex.search_all(text):
		_add_words(text.substr(last, found.get_start() - last))
		_body_row.add_child(_key_cap(_key_name(found.get_string(1))))
		last = found.get_end()
	_add_words(text.substr(last))
	_prompt.reset_size()


func _add_words(words: String) -> void:
	words = words.strip_edges()
	if words.is_empty():
		return
	# "-" splits a line into the instruction and a quieter afterthought.
	var parts := words.split("  -  ")
	_body_row.add_child(_label(parts[0], _font_text, text_size, text_color))
	if parts.size() > 1:
		_body_row.add_child(_label("·", _font_text, text_size, Color(title_color, 0.6)))
		_body_row.add_child(_label(parts[1], _font_text, text_size - 6, Color(text_color, 0.62)))


func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A key as a thin, rounded outline with the key name in small capitals.
func _key_cap(key: String) -> Control:
	var cap := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.06, 0.35)
	style.border_color = Color(key_color, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 0
	style.content_margin_bottom = 2
	cap.add_theme_stylebox_override("panel", style)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(_label(key.to_upper(), _font_key, text_size - 9, key_color))
	return cap


## A thin golden line that fades out at one end (around the title).
func _line(fade_right: bool) -> Control:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(title_color, 0.55 if fade_right else 0.0))
	gradient.set_color(1, Color(title_color, 0.0 if fade_right else 0.55))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 1
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = Vector2(70, 1)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Very soft dark oval behind the text, so it reads over bright trees.
func _soft_shade() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.01, 0.02, 0.55))
	gradient.set_color(1, Color(0.0, 0.01, 0.02, 0.0))
	gradient.add_point(0.5, Color(0.0, 0.01, 0.02, 0.3))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 64
	return texture


## The first keyboard key of an action, as the player has set it.
func _key_name(action: String) -> String:
	if not InputMap.has_action(action):
		return action
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
			return OS.get_keycode_string(code)
	for event in InputMap.action_get_events(action):
		return event.as_text()
	return action


# ------------------------------------------------------------------ start

func _move_start() -> void:
	var start := Vector2(start_x, _player.global_position.y)
	_player.global_position = start
	if "starting_position" in _player:
		_player.set("starting_position", start)  # respawn here too
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.limit_left = int(start_x - wall_margin - 120.0)
	var wall := _make_wall(Vector2(start_x - wall_margin, floor_y), 40.0)
	wall.name = "TutorialStartWall"


func _make_wall(bottom_center: Vector2, width: float) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.collision_layer = 7  # every lane
	wall.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 3000.0)
	shape.shape = rect
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = bottom_center + Vector2(0, 40.0 - 1500.0)
	return wall


# ------------------------------------------------------------------ gates

func _update_dash_gate(delta: float) -> void:
	var gate := _dash_gate
	var px := _player.global_position.x
	var dashing := _player.has_method("is_invulnerable") and bool(_player.call("is_invulnerable"))
	var inside := absf(px - dash_gate_x) < GATE_WIDTH * 0.5 + 12.0
	var open := dashing or inside
	if open != gate.open:
		gate.open = open
		gate.shape.set_deferred("disabled", open)
	# The tree shakes when you push into it, and flinches back while you dash through.
	var touching := not open and absf(px - (dash_gate_x - GATE_WIDTH * 0.5 - 15.0)) < 6.0
	gate.rustle = move_toward(gate.rustle, 1.0 if touching else 0.0, delta * 4.0)
	gate.part = move_toward(gate.part, 1.0 if (dashing and inside) else 0.0, delta * 6.0)
	var tree: GRABBING_TREE = gate.tree
	tree.rustle = gate.rustle
	tree.part = gate.part
	tree.near = clampf(1.0 - (absf(px - dash_gate_x) - 80.0) / 400.0, 0.0, 1.0)


func _update_shrine_gate(delta: float) -> void:
	var gate := _shrine_gate
	if is_instance_valid(_shrine) and _shrine.get("placed_orb") != null:
		gate.done = true  # once opened, the shrine gate stays open
	gate.progress = move_toward(gate.progress, 1.0 if gate.done else 0.0, delta * 0.8)
	var open: bool = gate.progress > 0.35
	if open != gate.open:
		gate.open = open
		gate.shape.set_deferred("disabled", open)
	for thorns in gate.thorns:
		thorns.open_amount = gate.progress
		thorns.time = _time
		thorns.queue_redraw()


## The dash gate: an invisible wall with the grabbing tree standing on it. Its trunk is on
## the wall, its arms reach left toward you as you come.
func _make_tree_gate(x: float) -> Dictionary:
	var wall := _make_wall(Vector2(x, floor_y), GATE_WIDTH)
	wall.name = "TutorialGate"
	var tree := GRABBING_TREE.new()
	tree.name = "GrabbingTree"
	tree.height = 300.0  # as tall as the thorn bush it replaced
	tree.z_as_relative = false
	tree.z_index = 2300  # behind the player: you pass through it
	add_child(tree)
	tree.global_position = Vector2(x, floor_y + 40.0)
	return {"shape": wall.get_child(0), "tree": tree, "open": false, "rustle": 0.0, "part": 0.0}


func _make_gate(x: float, seed_value: int, sealed: bool) -> Dictionary:
	var wall := _make_wall(Vector2(x, floor_y), GATE_WIDTH)
	wall.name = "TutorialGate"
	var back := Thorns.new()
	back.setup(seed_value, GATE_WIDTH + 30.0, 300.0, 13, thorn_color.lightened(0.12),
			Color(thorn_rim_color, thorn_rim_color.a * 0.6), sealed, seal_color)
	back.z_as_relative = false
	back.z_index = 2300  # behind the player
	add_child(back)
	back.global_position = Vector2(x, floor_y + 40.0)
	var front := Thorns.new()
	front.setup(seed_value + 7, GATE_WIDTH, 230.0, 7, thorn_color, thorn_rim_color, false, seal_color)
	front.z_as_relative = false
	front.z_index = 3100  # in front of the player: you pass THROUGH the thorns
	add_child(front)
	front.global_position = Vector2(x + 6.0, floor_y + 44.0)
	return {"shape": wall.get_child(0), "thorns": [back, front], "open": false, "done": false,
			"rustle": 0.0, "part": 0.0, "progress": 0.0}


# ------------------------------------------------------------------ thorns

## A clump of thorny vines, drawn in code: dark stems with a thin moonlit rim and thorns.
## They sway a little, rustle when you push into them, part when you dash through, and
## (on the shrine gate) sink into the ground when the gate opens.
class Thorns extends Node2D:
	var time := 0.0
	var rustle := 0.0
	var part := 0.0
	var open_amount := 0.0
	var _stems: Array[Dictionary] = []
	var _color := Color.BLACK
	var _rim := Color.WHITE
	var _sealed := false
	var _seal_color := Color.WHITE
	var _height := 300.0

	func setup(seed_value: int, width: float, height: float, count: int, color: Color, rim: Color,
			sealed: bool, seal_color: Color) -> void:
		_color = color
		_rim = rim
		_sealed = sealed
		_seal_color = seal_color
		_height = height
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in count:
			var side := (float(i) / maxf(1.0, float(count - 1))) - 0.5
			_stems.append({
				"x": side * width + rng.randf_range(-8.0, 8.0),
				"height": rng.randf_range(0.55, 1.0) * height,
				"lean": rng.randf_range(-45.0, 45.0) - side * 40.0,
				"phase": rng.randf() * TAU,
				"width": rng.randf_range(6.0, 11.0),
			})

	func _draw() -> void:
		visible = open_amount < 0.98
		var grow := 1.0 - open_amount
		var fade := 1.0 - open_amount * 0.85
		for stem in _stems:
			var points := _points(stem, grow)
			_draw_stem(points, stem.width, Color(_rim, _rim.a * fade), Vector2(-1.5, -1.5), 2.0)
			_draw_stem(points, stem.width, Color(_color, _color.a * fade), Vector2.ZERO, 0.0)
		# Mound of roots at the bottom.
		var mound := PackedVector2Array()
		for i in 13:
			var a := PI + PI * float(i) / 12.0
			mound.append(Vector2(cos(a) * 60.0, sin(a) * 26.0 * maxf(grow, 0.2)))
		draw_colored_polygon(mound, Color(_color, _color.a * fade))
		if _sealed:
			_draw_seal(grow)

	func _points(stem: Dictionary, grow: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		var steps := 16
		var stem_x: float = stem.x
		var side := signf(stem_x) if absf(stem_x) > 4.0 else 1.0
		for s in steps + 1:
			var t := float(s) / float(steps)
			var sway := sin(t * 4.0 + float(stem.phase) + time * 0.9) * 7.0 * t
			var shake := sin(time * 38.0 + float(stem.phase)) * rustle * 5.0 * t
			var spread := side * part * 55.0 * t * t  # stems bend away while you dash through
			var x: float = stem_x + float(stem.lean) * t * t + sway + shake + spread
			var y: float = -t * float(stem.height) * grow
			points.append(Vector2(x, y))
		return points

	func _draw_stem(points: PackedVector2Array, base_width: float, color: Color, offset: Vector2, extra: float) -> void:
		var count := points.size()
		for i in count - 1:
			var t := float(i) / float(count - 1)
			var w := lerpf(base_width, 1.5, t) + extra
			draw_line(points[i] + offset, points[i + 1] + offset, color, w, true)
			# Thorns on every other point, on alternating sides.
			if i % 2 == 1 and i < count - 2:
				var direction := (points[i + 1] - points[i]).normalized()
				var normal := Vector2(-direction.y, direction.x) * (1.0 if i % 4 == 1 else -1.0)
				var length := lerpf(11.0, 5.0, t) + extra
				var tip := points[i] + offset + normal * (w * 0.5 + length) + direction * 4.0
				draw_colored_polygon(PackedVector2Array([
					points[i] + offset + normal * w * 0.3 - direction * 3.0,
					points[i] + offset + normal * w * 0.3 + direction * 3.0,
					tip]), color)

	func _draw_seal(grow: float) -> void:
		var center := Vector2(0, -_height * 0.45 * maxf(grow, 0.0))
		var pulse := 0.8 + 0.2 * sin(time * 2.2)
		var strength := maxf(0.0, 1.0 - open_amount * 1.6)
		# When the seal breaks, a ring of light grows and fades.
		if open_amount > 0.0 and open_amount < 0.7:
			var k := open_amount / 0.7
			draw_arc(center, 30.0 + k * 140.0, 0.0, TAU, 64, Color(_seal_color, 0.6 * (1.0 - k)), 3.0 * (1.0 - k) + 1.0, true)
		for i in 6:
			var r := 16.0 + float(i) * 14.0
			draw_circle(center, r * pulse, Color(_seal_color, 0.07 * strength * (6.0 - float(i)) / 6.0))
		draw_circle(center, 9.0 * pulse, Color(_seal_color, 0.85 * strength))
		draw_arc(center, 24.0, time * 0.6, time * 0.6 + TAU * 0.7, 32, Color(_seal_color, 0.55 * strength), 1.5, true)
		draw_arc(center, 36.0, -time * 0.4, -time * 0.4 + TAU * 0.45, 32, Color(_seal_color, 0.35 * strength), 1.2, true)


## MyChanges/Crates moves the box a few frames after the level loads: remember where it
## starts after that, or it would count as pushed already.
func _remember_crate_start() -> void:
	for i in 8:
		await get_tree().physics_frame
	if is_instance_valid(_crate):
		_crate_start_x = _crate.global_position.x
		_crate_start_known = true
