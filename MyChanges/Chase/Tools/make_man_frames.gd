extends SceneTree
## MyChanges/Chase/Tools: cuts your tall man pictures into frames for tall_man.gd.
##   source/tall_man_sheet.webp: 3 rows (standing 6, running 6, attacking 6), side view.
##   source/tall_man_front.webp: one tall man facing you (how they stand and watch).
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Chase/Tools/make_man_frames.gd
## Writes frames/<animation>_<n>.png, frames/front.png and frames/frames.json.
##
## The white background is removed from the outside in (only white that touches the edge of
## the picture), so the grey face and ribs inside the figure stay solid.

const SHEET := "res://MyChanges/Chase/source/tall_man_sheet.webp"
const FRONT := "res://MyChanges/Chase/source/tall_man_front.webp"
const OUT := "res://MyChanges/Chase/frames"
const ROWS := [["stand", 6], ["run", 6], ["attack", 6]]
const MIN_FIGURE_PIXELS := 1500
## Lighter than this (darkest channel) counts as background when it touches the outside.
const WHITE := 0.86

var _w := 0
var _h := 0
var _solid := PackedByteArray()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var info := {}
	# The front picture: one figure.
	var front := _cut_out(Image.load_from_file(ProjectSettings.globalize_path(FRONT)))
	var box := _used_box()
	var front_frame := front.get_region(box)
	front_frame.save_png(ProjectSettings.globalize_path(OUT + "/front.png"))
	info["front"] = [{"file": "front.png", "head": [box.size.x * 0.5, 0.0], "ground": box.size.y, "size": [box.size.x, box.size.y]}]
	print("front: ", box.size)

	var sheet := _cut_out(Image.load_from_file(ProjectSettings.globalize_path(SHEET)))
	var bands := _find_bands()
	print("bands: ", bands)
	if bands.size() != ROWS.size():
		push_error("expected %d rows, found %d" % [ROWS.size(), bands.size()])
		quit(1)
		return
	for row in ROWS.size():
		var anim: String = ROWS[row][0]
		var figures := _figures_in(bands[row])
		print("%s: %d figures (want %d)" % [anim, figures.size(), ROWS[row][1]])
		info[anim] = []
		var ground := 0
		for figure in figures:
			ground = maxi(ground, figure.box.end.y)
		for figure in figures:
			var fb: Rect2i = figure.box.grow(2).intersection(Rect2i(0, 0, _w, _h))
			var frame := Image.create(fb.size.x, fb.size.y, false, Image.FORMAT_RGBA8)
			for key in figure.pixels:
				var p := Vector2i(key % _w, key / _w)
				frame.set_pixelv(p - fb.position, sheet.get_pixelv(p))
			var n: int = info[anim].size()
			frame.save_png(ProjectSettings.globalize_path("%s/%s_%d.png" % [OUT, anim, n]))
			info[anim].append({
				"file": "%s_%d.png" % [anim, n],
				"head": _head(frame),
				"ground": ground - fb.position.y,
				"size": [fb.size.x, fb.size.y],
			})
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "/frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("done")
	quit()


## Removes the white background (flood fill from the picture's edge). Pixels at the border of
## the figure get a soft edge from how light they are.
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
	_solid.resize(_w * _h)
	for y in _h:
		for x in _w:
			var k := y * _w + x
			if outside[k] == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				_solid[k] = 0
				continue
			_solid[k] = 1
			# Next to the background: soft edge.
			var edge := (x > 0 and outside[k - 1] == 1) or (x < _w - 1 and outside[k + 1] == 1) \
				or (y > 0 and outside[k - _w] == 1) or (y < _h - 1 and outside[k + _w] == 1)
			if edge:
				var c := img.get_pixel(x, y)
				var a := clampf((0.97 - minf(c.r, minf(c.g, c.b))) / 0.5, 0.15, 1.0)
				img.set_pixel(x, y, Color(c.r * 0.5, c.g * 0.5, c.b * 0.5, a))
	return img


func _used_box() -> Rect2i:
	var box := Rect2i()
	var found := false
	for y in _h:
		for x in _w:
			if _solid[y * _w + x] == 1:
				box = Rect2i(x, y, 1, 1) if not found else box.expand(Vector2i(x, y))
				found = true
	return box.grow(1).intersection(Rect2i(0, 0, _w, _h))


## The middle of the head: the top part of the figure.
func _head(frame: Image) -> Array:
	var top := frame.get_height()
	for y in frame.get_height():
		for x in frame.get_width():
			if frame.get_pixel(x, y).a > 0.5:
				top = y
				break
		if top < frame.get_height():
			break
	var sum := Vector2.ZERO
	var n := 0.0
	for y in range(top, mini(top + 40, frame.get_height())):
		for x in frame.get_width():
			if frame.get_pixel(x, y).a > 0.5:
				sum += Vector2(x, y)
				n += 1.0
	return [sum.x / maxf(n, 1.0), sum.y / maxf(n, 1.0)]


func _find_bands() -> Array:
	var bands: Array = []
	var start := -1
	for y in _h + 1:
		var used := false
		if y < _h:
			for x in _w:
				if _solid[y * _w + x] == 1:
					used = true
					break
		if used and start < 0:
			start = y
		elif not used and start >= 0:
			if y - start > 40:
				bands.append(Vector2i(maxi(start - 4, 0), mini(y + 4, _h)))
			start = -1
	return bands


## Connected shapes in a band; small bits join the nearest big one.
func _figures_in(band: Vector2i) -> Array:
	var seen := {}
	var shapes: Array = []
	for y in range(band.x, band.y):
		for x in _w:
			var key := y * _w + x
			if _solid[key] == 0 or seen.has(key):
				continue
			var pixels := {}
			var box := Rect2i(x, y, 1, 1)
			var stack := [key]
			seen[key] = true
			while not stack.is_empty():
				var k: int = stack.pop_back()
				pixels[k] = true
				var px := k % _w
				var py := floori(k / float(_w))
				box = box.expand(Vector2i(px, py))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var nx: int = px + d.x
					var ny: int = py + d.y
					if nx < 0 or nx >= _w or ny < band.x or ny >= band.y:
						continue
					var nk := ny * _w + nx
					if _solid[nk] == 1 and not seen.has(nk):
						seen[nk] = true
						stack.append(nk)
			box.size += Vector2i.ONE
			shapes.append({"pixels": pixels, "box": box})
	var figures: Array = []
	var bits: Array = []
	for s in shapes:
		(figures if s.pixels.size() >= MIN_FIGURE_PIXELS else bits).append(s)
	for b in bits:
		var best: Dictionary = {}
		var best_d := INF
		var c := Vector2(b.box.get_center())
		for f in figures:
			var d := Vector2(f.box.get_center()).distance_to(c)
			if d < best_d:
				best_d = d
				best = f
		if not best.is_empty() and best_d < 220.0:
			best.pixels.merge(b.pixels)
			best.box = best.box.merge(b.box)
	figures.sort_custom(func(a, b): return a.box.position.x < b.box.position.x)
	return figures
