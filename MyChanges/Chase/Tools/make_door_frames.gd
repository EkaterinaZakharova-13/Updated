extends SceneTree
## MyChanges/Chase/Tools: cuts your final door picture into the frames of its opening.
##   source/final_door_sheet.webp: 8 pictures, 2 rows of 4 (closed ... wide open).
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Chase/Tools/make_door_frames.gd
## Writes frames/door_<n>.png (all the same size, lined up on the door frame) and
## frames/door.json (where the bottom middle of the doorway is in the frames).
##
## The white background is removed from the outside in, so the black doorway stays solid.

const SHEET := "res://MyChanges/Chase/source/final_door_sheet.webp"
const OUT := "res://MyChanges/Chase/frames"
const COLUMNS := 4
const ROWS := 2
## Lighter than this (darkest channel) counts as background when it touches the outside.
const WHITE := 0.86

var _w := 0
var _h := 0


func _initialize() -> void:
	var sheet := _cut_out(Image.load_from_file(ProjectSettings.globalize_path(SHEET)))
	var cell := Vector2i(floori(_w / float(COLUMNS)), floori(_h / float(ROWS)))
	# Each picture's used box. The door frame (the stone arch and its right post) does not move
	# while the door swings open, so the pictures are lined up on its top and right side.
	var boxes: Array[Rect2i] = []
	for row in ROWS:
		for col in COLUMNS:
			boxes.append(_used_box(sheet, Rect2i(Vector2i(col, row) * cell, cell)))
	var left := 0
	var below := 0
	for box in boxes:
		left = maxi(left, box.end.x - box.position.x)
		below = maxi(below, box.end.y - box.position.y)
	var size := Vector2i(left + 4, below + 4)
	for i in boxes.size():
		var box: Rect2i = boxes[i]
		var origin := Vector2i(box.end.x + 2 - size.x, box.position.y - 2)
		var frame := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		frame.blit_rect(sheet, Rect2i(origin, size), Vector2i.ZERO)
		frame.save_png(ProjectSettings.globalize_path("%s/door_%d.png" % [OUT, i]))
	# The closed door: its bottom middle is where it stands.
	var closed: Rect2i = boxes[0]
	var closed_origin := Vector2i(closed.end.x + 2 - size.x, closed.position.y - 2)
	var info := {
		"count": boxes.size(),
		"size": [size.x, size.y],
		"foot": [closed.get_center().x - closed_origin.x, closed.end.y - closed_origin.y],
		"door_width": closed.size.x,
		"door_height": closed.size.y,
	}
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "/door.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("door frames: ", boxes.size(), " size ", size, " ", info)
	quit()


func _used_box(img: Image, area: Rect2i) -> Rect2i:
	var box := Rect2i()
	var found := false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if img.get_pixel(x, y).a > 0.5:
				box = Rect2i(x, y, 1, 1) if not found else box.expand(Vector2i(x, y))
				found = true
	return Rect2i(box.position, box.size + Vector2i.ONE)


## Removes the white background (flood fill from the picture's edge), soft edge on the door.
func _cut_out(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	_w = img.get_width()
	_h = img.get_height()
	var outside := PackedByteArray()
	outside.resize(_w * _h)
	var stack := PackedInt32Array()
	for x in _w:
		stack.append(x)
		stack.append((_h - 1) * _w + x)
	for y in _h:
		stack.append(y * _w)
		stack.append(y * _w + _w - 1)
	while not stack.is_empty():
		var k := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		if outside[k] == 1:
			continue
		var c := img.get_pixel(k % _w, floori(k / float(_w)))
		if minf(c.r, minf(c.g, c.b)) < WHITE and c.a > 0.5:
			continue
		outside[k] = 1
		var x := k % _w
		var y := floori(k / float(_w))
		if x > 0: stack.append(k - 1)
		if x < _w - 1: stack.append(k + 1)
		if y > 0: stack.append(k - _w)
		if y < _h - 1: stack.append(k + _w)
	for y in _h:
		for x in _w:
			var k := y * _w + x
			if outside[k] == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var edge := (x > 0 and outside[k - 1] == 1) or (x < _w - 1 and outside[k + 1] == 1) \
				or (y > 0 and outside[k - _w] == 1) or (y < _h - 1 and outside[k + _w] == 1)
			if edge:
				var c := img.get_pixel(x, y)
				var a := clampf((0.97 - minf(c.r, minf(c.g, c.b))) / 0.5, 0.15, 1.0)
				img.set_pixel(x, y, Color(c.r * 0.5, c.g * 0.5, c.b * 0.5, a))
	return img
