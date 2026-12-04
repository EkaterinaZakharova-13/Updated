extends SceneTree
## MyChanges/Sloth/Tools: cuts the shade monster sheet (Shade/shade_sheet.webp, black figures on
## a see-through or white background) into separate frames.
##
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Sloth/Tools/make_shade_frames.gd
## It writes Shade/frames/<animation>_<n>.png and Shade/frames/frames.json, which shade.gd reads.
##
## Every frame keeps the size it has on the sheet (shade.gd draws all of them at one scale), and
## for every frame it records where its head is and where the row's ground line is, so the
## frames can be lined up exactly: the head moves smoothly and the feet stay on the ground.

const SHEET := "res://MyChanges/Sloth/Shade/shade_sheet.webp"
const OUT := "res://MyChanges/Sloth/Shade/frames"
## The rows of the sheet from top to bottom, and how many figures each has.
const ROWS := [["idle", 6], ["run", 8], ["lunge", 6]]
## A connected shape with at least this many pixels is a figure; smaller ones (wisps, the tips
## of claws) belong to the nearest figure.
const MIN_FIGURE_PIXELS := 1200
const SOLID := 0.12

var _w := 0
var _h := 0
var _alpha := PackedFloat32Array()


func _initialize() -> void:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(SHEET))
	sheet.convert(Image.FORMAT_RGBA8)
	_w = sheet.get_width()
	_h = sheet.get_height()
	# White background -> see-through. Alpha from how far a pixel is from white (the darkest
	# channel, so the yellow eyes stay solid), then remove the white fringe from the edges.
	_alpha.resize(_w * _h)
	for y in _h:
		for x in _w:
			var c := sheet.get_pixel(x, y)
			if c.a < 0.99:
				# Already see-through on the sheet.
				_alpha[y * _w + x] = c.a
				continue
			var a := clampf((0.93 - minf(c.r, minf(c.g, c.b))) / 0.45, 0.0, 1.0)
			_alpha[y * _w + x] = a
			if a <= 0.0:
				sheet.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				var r := clampf((c.r - (1.0 - a)) / a, 0.0, 1.0)
				var g := clampf((c.g - (1.0 - a)) / a, 0.0, 1.0)
				var b := clampf((c.b - (1.0 - a)) / a, 0.0, 1.0)
				sheet.set_pixel(x, y, Color(r, g, b, a))

	var bands := _find_bands()
	print("bands: ", bands)
	if bands.size() != ROWS.size():
		push_error("expected %d rows, found %d" % [ROWS.size(), bands.size()])
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var info := {}
	for row in ROWS.size():
		var anim: String = ROWS[row][0]
		var figures := _figures_in(bands[row])
		print("%s row %d: %d figures (want %d)" % [anim, row, figures.size(), ROWS[row][1]])
		info[anim] = []
		# The ground line of the row: where the lowest feet are. Frames where it is in the air
		# (running) stay a little above it instead of being pushed down.
		var ground := 0
		for figure in figures:
			ground = maxi(ground, figure.box.end.y)
		for figure in figures:
			var box: Rect2i = figure.box.grow(2).intersection(Rect2i(0, 0, _w, _h))
			var frame := Image.create(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
			var pixels: Dictionary = figure.pixels
			for key in pixels:
				var p := Vector2i(key % _w, key / _w)
				frame.set_pixelv(p - box.position, sheet.get_pixelv(p))
			_fill_eyes(frame)
			# The eyes are the highest bright pixels on the figure (the grin is just below them).
			var bright: Array[Vector2] = []
			var top := INF
			for y in box.size.y:
				for x in box.size.x:
					var c := frame.get_pixel(x, y)
					if c.a > 0.5 and c.r > 0.45 and c.g > 0.4 and c.b <= c.r + 0.02:
						bright.append(Vector2(x, y))
						top = minf(top, y)
			var eye := Vector2.ZERO
			var eye_n := 0.0
			for b in bright:
				if b.y <= top + 5.0:
					eye += b
					eye_n += 1.0
			if eye_n > 0.0:
				eye /= eye_n
				# Steadier than one eye: the middle of the whole head (all the solid pixels close to
				# the eyes), and the eyes' height.
				var head := Vector2.ZERO
				var head_n := 0.0
				for y in range(maxi(0, int(eye.y) - 24), mini(box.size.y, int(eye.y) + 24)):
					for x in range(maxi(0, int(eye.x) - 24), mini(box.size.x, int(eye.x) + 24)):
						if frame.get_pixel(x, y).a > 0.5 and Vector2(x, y).distance_to(eye) < 24.0:
							head.x += x
							head_n += 1.0
				if head_n > 0.0:
					eye.x = head.x / head_n
			var n: int = info[anim].size()
			frame.save_png(ProjectSettings.globalize_path("%s/%s_%d.png" % [OUT, anim, n]))
			info[anim].append({
				"file": "%s_%d.png" % [anim, n],
				"head": [eye.x, eye.y] if eye_n > 1.0 else _head_guess(frame),
				"ground": ground - box.position.y,
				"size": [box.size.x, box.size.y],
			})
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "/frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("done")
	quit()


## No eyes found: the middle of the top part of the figure.
func _head_guess(frame: Image) -> Array:
	var sum := Vector2.ZERO
	var n := 0.0
	for y in int(frame.get_height() * 0.25):
		for x in frame.get_width():
			if frame.get_pixel(x, y).a > 0.5:
				sum += Vector2(x, y)
				n += 1.0
	return [sum.x / maxf(n, 1.0), sum.y / maxf(n, 1.0)]


## Bands of lines that have something on them (one band per row of figures).
func _find_bands() -> Array:
	var bands: Array = []
	var start := -1
	for y in _h + 1:
		var used := false
		if y < _h:
			for x in _w:
				if _alpha[y * _w + x] > 0.5:
					used = true
					break
		if used and start < 0:
			start = y
		elif not used and start >= 0:
			if y - start > 40:
				bands.append(Vector2i(maxi(start - 6, 0), mini(y + 6, _h)))
			start = -1
	return bands


## The figures in a band: connected shapes, big ones are figures, small ones join the nearest.
func _figures_in(band: Vector2i) -> Array:
	var label := {}
	var shapes: Array = []
	for y in range(band.x, band.y):
		for x in _w:
			var key := y * _w + x
			if _alpha[key] < SOLID or label.has(key):
				continue
			# Flood fill one shape.
			var pixels := {}
			var box := Rect2i(x, y, 1, 1)
			var stack := [key]
			label[key] = true
			while not stack.is_empty():
				var k: int = stack.pop_back()
				pixels[k] = true
				var px := k % _w
				var py := floori(float(k) / _w)
				box = box.expand(Vector2i(px, py)).expand(Vector2i(px + 1, py + 1))
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nx: int = px + dx
						var ny: int = py + dy
						if nx < 0 or nx >= _w or ny < band.x or ny >= band.y:
							continue
						var nk := ny * _w + nx
						if not label.has(nk) and _alpha[nk] >= SOLID:
							label[nk] = true
							stack.append(nk)
			shapes.append({"pixels": pixels, "box": box})
	var figures: Array = []
	var bits: Array = []
	for s in shapes:
		(figures if s.pixels.size() >= MIN_FIGURE_PIXELS else bits).append(s)
	for bit in bits:
		var best: Dictionary = {}
		var best_d := INF
		var c: Vector2 = Rect2(bit.box).get_center()
		for f in figures:
			var r := Rect2(f.box)
			var d := Vector2(maxf(maxf(r.position.x - c.x, c.x - r.end.x), 0.0), maxf(maxf(r.position.y - c.y, c.y - r.end.y), 0.0)).length()
			if d < best_d:
				best_d = d
				best = f
		if not best.is_empty() and best_d < 60.0:
			best.pixels.merge(bit.pixels)
			best.box = best.box.merge(bit.box)
	figures.sort_custom(func(a, b): return Rect2(a.box).get_center().x < Rect2(b.box).get_center().x)
	return figures


## White eyes on a white sheet would come out see-through. Small closed holes in the top part
## of the figure (the eyes) are filled in white again; holes elsewhere (between claws) stay open.
func _fill_eyes(frame: Image) -> void:
	var w := frame.get_width()
	var h := frame.get_height()
	var outside := {}
	var stack: Array = []
	for x in w:
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or outside.has(p) or frame.get_pixelv(p).a >= 0.5:
			continue
		outside[p] = true
		stack.append_array([p + Vector2i.RIGHT, p + Vector2i.LEFT, p + Vector2i.DOWN, p + Vector2i.UP])
	var seen := {}
	for y in int(h * 0.3):
		for x in w:
			var start := Vector2i(x, y)
			if seen.has(start) or outside.has(start) or frame.get_pixelv(start).a >= 0.5:
				continue
			var hole: Array[Vector2i] = []
			stack = [start]
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or seen.has(p) or frame.get_pixelv(p).a >= 0.5:
					continue
				seen[p] = true
				hole.append(p)
				stack.append_array([p + Vector2i.RIGHT, p + Vector2i.LEFT, p + Vector2i.DOWN, p + Vector2i.UP])
			if hole.size() <= 600:
				for p in hole:
					frame.set_pixelv(p, Color(0.95, 0.95, 0.92, 1.0))
