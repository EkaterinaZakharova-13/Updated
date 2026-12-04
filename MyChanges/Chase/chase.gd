extends Node2D
## MyChanges/Chase: the end of the level, after the Hollow of Sloth.
##
## Past the Hollow the path goes on. Seven very tall men stand along it, facing
## you, and only watch. Past them lies the last key. Take it and all seven turn and run after
## you. Get to the last door before one of them catches you: jump the thorn hedges, dodge the
## slammers, and climb the floating islands over the dead ends (thorn walls too tall to jump);
## the men run straight through those walls, so every climb costs you your lead.
## Caught = GAME OVER; you start again just past the Hollow (checkpoint in MyChanges/Respawn), with the men standing and the key back in its place.
## The Hollow's old end door is gone; this door ends the game.
## Everything is built when the level loads.

const MAN := preload("res://MyChanges/Chase/tall_man.gd")
const DOOR := preload("res://MyChanges/Chase/final_door.gd")
const SLAMMER := preload("res://Scenes/Entities/box_slammer.tscn")
const HINT := preload("res://Scenes/UI/movement_hint.tscn")
const BRAMBLE := preload("res://Assets/Block_tree.png")
const ROAR := preload("res://MyChanges/Sound/creepy_groan_2.wav")
const WHISPER := preload("res://MyChanges/Sound/creepy_whisper_2.wav")
const EFFECTS := preload("res://MyChanges/Chase/chase_effects.gd")
const WORLD := preload("res://MyChanges/Chase/chase_world.gd")
const GATE := preload("res://MyChanges/Sloth/sloth_gate.gd")
const ISLAND := preload("res://MyChanges/Platforms/floating_island.png")
const ISLAND_SHADER := preload("res://MyChanges/Platforms/platform.gdshader")
## In floating_island.png: middle of the body and the walkable top, and the body's width.
const ISLAND_SURFACE := Vector2(248, 86)
const ISLAND_BODY_WIDTH := 197.0

## Floor tops of the lanes (back, middle, front).
@export var floor_back := 488.0
@export var floor_middle := 520.0
@export var floor_front := 552.0
## Where the seven men stand (world x).
@export var men_x: PackedFloat32Array = [9300, 9520, 9740, 9960, 10180, 10400, 10620]
## Very tall (px). She is 56 tall.
@export var man_height := 380.0
## She runs 220. The dead ends cost her the lead she builds up on the flat.
@export var man_speed := 140.0
## Further behind her than this, they run faster to keep up (MyChanges/Chase/tall_man.gd).
@export var catch_up_after := 1600.0
## After the key is taken they start one after the other, this much apart (s).
@export var start_stagger := 0.12
@export var key_x := 10900.0
## Thorn hedges to jump over, and slammers to dodge, on the way to the door.
@export var hedges_x: PackedFloat32Array = [11250, 12600, 13050, 14300, 14750, 16000, 16450, 17700, 18250, 19400, 19850, 21050, 22800, 23250, 24500, 24950, 26200, 26650, 27900, 28300]
@export var slammers_x: PackedFloat32Array = [11550, 12850, 14520, 16220, 17950, 19620, 21250, 23020, 23450, 24720, 25150, 26420, 28100]
## Dead ends: a wall of thorn trees much too tall to jump. The only way on is up the
## floating islands in front of it and over the top. They run straight through it.
@export var dead_ends_x: PackedFloat32Array = [12200, 13900, 15600, 17300, 19000, 20700, 22400, 24100, 25800, 27500]
@export var dead_end_heights: PackedFloat32Array = [270, 300, 330, 360, 330, 360, 360, 390, 400, 420]
## How the islands go up to each wall (see steps_for): "stairs", "leaps", "tower" (zigzag),
## "switchback" (back two islands, then up to the wall); "-narrow" and "-steep" make it harder.
## They get harder towards the end.
@export var dead_end_styles: PackedStringArray = ["stairs", "leaps", "tower", "stairs", "switchback", "tower-narrow", "leaps-narrow", "switchback-narrow", "tower-narrow-steep", "switchback-narrow-steep"]
@export var door_x := 28700.0

## Sent when the key is taken (the door listens to it).
signal key_collected

var _men: Array = []
var _key: Node2D
var _key_taken := false
var _over := false
var _voice: AudioStreamPlayer2D
var _effects: CanvasLayer
## The lakes, hunters, monsters and staring trees along the way (chase_world.gd).
var _world: Node2D


func _ready() -> void:
	_hint(Vector2(9150, 380), "They only watch.")
	for i in men_x.size():
		var man := MAN.new()
		man.name = "TallMan%d" % (i + 1)
		man.set("height", man_height * (0.96 + 0.04 * float(i % 3)))
		man.set("speed", man_speed + float(i % 3) * 8.0)
		man.set("shade", 0.78 + 0.07 * float(i % 3))
		man.set("far", catch_up_after)
		man.position = Vector2(men_x[i], floor_back)
		man.caught.connect(_on_caught)
		add_child(man)
		_men.append(man)
	_world = WORLD.new()
	_world.name = "ChaseWorld"
	_world.set("floor_back", floor_back)
	_world.set("floor_middle", floor_middle)
	_world.set("floor_front", floor_front)
	_world.set("men", _men)
	add_child(_world)
	_world.call("build", self)
	_build_key()
	_hint(Vector2(key_x, 360), "Take the key. Then run.")
	# Not in the lakes (chase_world.gd): there the stones are the obstacle.
	for x in hedges_x:
		if not _world.call("in_lake", x, 80.0):
			_hedge(x)
	for x in slammers_x:
		if not _world.call("in_lake", x, 80.0):
			_slammer(x)
	for i in dead_ends_x.size():
		_dead_end(dead_ends_x[i], dead_end_heights[i], dead_end_styles[i])
	_hint(Vector2(dead_ends_x[0] - 520.0, 380), "A dead end. Climb!")
	_hint(Vector2(dead_ends_x[4] - 700.0, 380), "Sometimes the way up goes back.")
	_hint(Vector2(13990, 380), "Something waits in the ground. Change lanes!")
	_hint(Vector2(15770, 380), "The water is deep. Use the stones.")
	_build_door()
	_effects = EFFECTS.new()
	_effects.name = "ChaseEffects"
	add_child(_effects)
	_voice = AudioStreamPlayer2D.new()
	_voice.max_distance = 3000.0
	add_child(_voice)
	# After the Hollow has wired its doors (it does that deferred too).
	_rewire_end_doors.call_deferred()


# --- The key ------------------------------------------------------------------------------

func _build_key() -> void:
	_key = Node2D.new()
	_key.name = "LastKey"
	_key.position = Vector2(key_x, floor_back)
	# In front of the ground and the grass, like the other things you can pick up.
	_key.z_as_relative = false
	_key.z_index = 2500
	add_child(_key)
	var stone := Polygon2D.new()
	stone.polygon = PackedVector2Array([Vector2(-16, 0), Vector2(16, 0), Vector2(12, -30), Vector2(-12, -30)])
	stone.color = Color(0.22, 0.24, 0.3)
	_key.add_child(stone)
	var glow := Sprite2D.new()
	glow.name = "Glow"
	glow.texture = _soft_circle(Color(1.0, 0.85, 0.5, 0.55))
	glow.scale = Vector2.ONE * 0.9
	glow.position = Vector2(0, -52)
	_key.add_child(glow)
	var gem := Polygon2D.new()
	gem.name = "Gem"
	gem.polygon = PackedVector2Array([Vector2(0, -12), Vector2(8, -2), Vector2(5, 10), Vector2(0, 13), Vector2(-5, 10), Vector2(-8, -2)])
	gem.color = Color(0.94, 0.77, 0.37)
	gem.position = Vector2(0, -52)
	_key.add_child(gem)
	var facet := Polygon2D.new()
	facet.polygon = PackedVector2Array([Vector2(0, -12), Vector2(0, 13), Vector2(-5, 10), Vector2(-8, -2)])
	facet.color = Color(1, 0.94, 0.69, 0.9)
	gem.add_child(facet)
	# Picked up from any lane: tall enough for the back, middle and front lane.
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 7
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 150)
	shape.shape = rect
	shape.position = Vector2(0, -20)
	area.add_child(shape)
	_key.add_child(area)
	area.body_entered.connect(_on_key_touched)


func _on_key_touched(body: Node2D) -> void:
	if _key_taken or not body.is_in_group("Player"):
		return
	_key_taken = true
	_key.get_node("Gem").visible = false
	var glow := _key.get_node("Glow") as Sprite2D
	create_tween().tween_property(glow, "modulate:a", 0.0, 0.4)
	key_collected.emit()
	_effects.set("men", _men)
	_effects.call("start")
	# They all turn at once, the nearest ones first.
	_voice.global_position = Vector2(key_x - 300.0, floor_back - 200.0)
	_world.call("crows", key_x)
	_voice.stream = ROAR
	_voice.pitch_scale = 0.55
	_voice.play()
	var order := _men.duplicate()
	order.sort_custom(func(a, b): return a.global_position.x > b.global_position.x)
	for i in order.size():
		order[i].start_chase(0.2 + start_stagger * float(i))


func _on_caught() -> void:
	if _over:
		return
	_over = true
	for man in _men:
		man.stop()
	var restarter := get_tree().get_first_node_in_group("LevelRestarter")
	if restarter and restarter.has_method("_die"):
		restarter.call("_die")


func _process(_delta: float) -> void:
	if _key and not _key_taken:
		var gem := _key.get_node("Gem") as Node2D
		gem.position.y = -52.0 + sin(Time.get_ticks_msec() / 400.0) * 3.0


# --- Obstacles ------------------------------------------------------------------------------

## A low hedge of thorns across every lane: jump over it. One solid piece per lane, each 40 px
## above that lane's floor, so the jump is the same in every lane.
func _hedge(x: float) -> void:
	var hedge := Node2D.new()
	hedge.name = "ThornHedge%d" % int(x)
	hedge.position = Vector2(x, 0)
	add_child(hedge)
	var lanes := [[floor_back, 1], [floor_middle, 2], [floor_front, 4]]
	for i in lanes.size():
		var body := StaticBody2D.new()
		body.collision_layer = lanes[i][1]
		body.collision_mask = 0
		body.position = Vector2(0, lanes[i][0])
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(30, 40)
		shape.shape = rect
		shape.position = Vector2(0, -20)
		body.add_child(shape)
		hedge.add_child(body)
		# Thorny bramble: a small twisted tree lying low, one in each lane.
		var bush := Sprite2D.new()
		bush.texture = BRAMBLE
		var s := 58.0 / BRAMBLE.get_height()
		bush.scale = Vector2(s * (1.0 if i != 1 else -1.0) * 1.5, s)
		bush.offset = Vector2(0, -BRAMBLE.get_height() * 0.5)
		bush.position = Vector2(-4.0 + 4.0 * i, float(lanes[i][0]) + 6.0)
		var tint := 0.5 - 0.08 * i
		bush.modulate = Color(tint, tint * 1.08, tint * 1.3)
		bush.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bush.z_as_relative = false
		bush.z_index = (i + 1) * 1024 + int(lanes[i][0]) - 2
		hedge.add_child(bush)


## A thorn wall across every lane at x, `height` tall (a jump is only ~100 px), and the
## islands that lead up and over it. The islands are solid only from above, so you jump up
## through them from any lane. Their tops: the first is 82 px above the front lane floor.
func _dead_end(x: float, height: float, style: String) -> void:
	var wall := GATE.new()
	wall.name = "DeadEnd%d" % int(x)
	wall.position = Vector2(x, floor_front + 4.0)
	wall.set("height", height)
	add_child(wall)
	# Thicker than the Hollow's gates: a whole thicket, so it reads as a dead end.
	var wall_shape := wall.get("_shape") as CollisionShape2D
	(wall_shape.shape as RectangleShape2D).size.x = 64.0
	var thicket := [[-30.0, 0.92, -1.0, 0.5], [30.0, 0.85, 1.0, 0.44], [10.0, 1.08, -1.0, 0.36], [-12.0, 0.75, 1.0, 0.56]]
	for t in thicket:
		var tree := Sprite2D.new()
		tree.texture = BRAMBLE
		var s := (height + 30.0) * float(t[1]) / BRAMBLE.get_height()
		tree.scale = Vector2(s * float(t[2]), s)
		tree.offset = Vector2(0.0, -BRAMBLE.get_height() * 0.5)
		tree.position = Vector2(float(t[0]), 4.0)
		tree.modulate = Color(float(t[3]) * 1.2, float(t[3]) * 1.28, float(t[3]) * 1.5)
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tree.show_behind_parent = float(t[3]) < 0.45
		wall.add_child(tree)
	var wall_top := floor_front + 4.0 - height
	var first := floor_front - 82.0
	steps_for(x, wall_top, style, first).map(func(r: Rect2) -> void: _island(r))


## The islands of one dead end, in the order you climb them (also used by the tests).
##  style: "stairs" | "leaps" | "tower" | "switchback", and harder versions with
##  "-narrow" (smaller islands, longer jumps) and/or "-steep" (higher steps).
##  tower:      up in a zigzag, next to the wall, one back, next to the wall ...
##  switchback: further back still: next to the wall, one back, two back, one back ...
##  The last island is always right next to the wall, to jump over it from.
static func steps_for(x: float, wall_top: float, style: String, first: float) -> Array:
	var parts := style.split("-")
	var kind := parts[0]
	var narrow := parts.has("narrow")
	var steep := parts.has("steep")
	var rise := 50.0 if kind == "leaps" else 62.0
	if steep:
		rise = 72.0
	var stride := 170.0 if kind == "leaps" else 150.0
	var width := 100.0 if kind == "leaps" else 120.0
	if narrow:
		width = 80.0 if kind == "leaps" else 85.0
	# Enough steps that the last one is at most 60 px below the top of the wall.
	var count := 1
	while first - rise * (count - 1) > wall_top + 60.0:
		count += 1
	if kind == "tower":
		count = maxi(count, 3)
	elif kind == "switchback":
		count = maxi(count, 5)
	var steps: Array = []
	for i in count:
		var top := first - rise * i
		var from_top := count - 1 - i
		var right := x - 40.0
		if kind == "tower":
			right = x - 40.0 - 170.0 * (from_top % 2)
		elif kind == "switchback":
			right = x - 40.0 - 170.0 * [0, 1, 2, 1][from_top % 4]
		else:
			right = x - 40.0 - stride * from_top
		steps.append(Rect2(right - width, top, width, 24.0))
	return steps


func _island(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.name = "ChaseIsland"
	body.collision_layer = 7
	body.collision_mask = 0
	# Standing on it you can't step to the front lane (like the other platforms).
	body.add_to_group("LayerDownLocked")
	body.position = rect.get_center()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.one_way_collision = true
	body.add_child(shape)
	add_child(body)
	# Painted like the level's other floating islands (MyChanges/Platforms).
	var settings := get_node_or_null("../Platforms")
	var sprite := Sprite2D.new()
	sprite.texture = ISLAND
	sprite.centered = false
	sprite.offset = -ISLAND_SURFACE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.z_as_relative = false
	# In front of the thicket walls (z 1400), so the island next to the wall is never hidden.
	sprite.z_index = 1450
	var width_scale := rect.size.x / ISLAND_BODY_WIDTH
	var height_scale := sqrt(width_scale * 80.0 / ISLAND_BODY_WIDTH)
	sprite.scale = Vector2(width_scale, height_scale)
	sprite.position = Vector2(0.0, -rect.size.y * 0.5 + 2.0)
	if settings:
		var material := ShaderMaterial.new()
		material.shader = ISLAND_SHADER
		for p in ["tint", "fog", "fog_color", "water_color", "underwater_visibility", "highlight"]:
			material.set_shader_parameter(p, settings.get(p))
		material.set_shader_parameter("surface_y", rect.position.y)
		material.set_shader_parameter("in_water", false)
		sprite.material = material
	body.add_child(sprite)


func _slammer(x: float) -> void:
	var slammer := SLAMMER.instantiate()
	slammer.position = Vector2(x, 330)
	slammer.set("layer_number", 2)
	slammer.set("visual_layer_number", 3)
	slammer.set("slam_distance", 300.0)
	slammer.set("slam_speed", 1500.0)
	slammer.set("rise_speed", 260.0)
	slammer.set("cooldown_seconds", 0.35)
	slammer.set("airborne_pause_seconds", 0.35)
	slammer.set("damage_percent", 15.0)
	add_child(slammer)


# --- The last door --------------------------------------------------------------------------

func _build_door() -> void:
	var door := DOOR.new()
	door.name = "LastDoor"
	door.position = Vector2(door_x, floor_back)
	door.set("key_source", self)
	door.set("floor_back", floor_back)
	add_child(door)
	door.entered.connect(func() -> void:
		_over = true
		_effects.call("stop")
		for man in _men:
			man.stop())


## No door shows the HUD's "THE END" wipe any more: the last door has its own ending (it
## walks her into the dark and the screen goes black, see final_door.gd).
func _rewire_end_doors() -> void:
	await get_tree().process_frame
	var hud: Node = null
	for node in get_tree().root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script and script.resource_path.ends_with("player_hud.gd"):
			hud = node
			break
	for door in get_tree().get_nodes_in_group("EndDoors"):
		door.remove_from_group("EndDoors")
		if hud and door.is_connected("door_crossed", Callable(hud, "_show_ending_screen")):
			door.disconnect("door_crossed", Callable(hud, "_show_ending_screen"))


func _hint(at: Vector2, text: String) -> void:
	var hint := HINT.instantiate()
	hint.set("hint_text", text)
	hint.position = at
	hint.set("invisible_distance", 360.0)
	add_child(hint)


func _soft_circle(color: Color) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var gradient := Gradient.new()
	gradient.set_color(0, color)
	gradient.set_color(1, Color(color.r, color.g, color.b, 0.0))
	texture.gradient = gradient
	return texture
