extends SceneTree
## MyChanges: builds grabbing_tree_sheet.png from your drawing in source/.
##   source/grabbing_tree_frames.png: 8 frames in one row (arms out -> hands curl), black.
##
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Tutorial/GrabbingTree/make_sheet.gd
## Writes grabbing_tree_sheet.png (4 x 2 frames) and grabbing_tree_sheet.json (layout, where
## the trunk meets the ground and where the eye is), which grabbing_tree.gd reads.
##
## Repaints the black tree in the forest's colours: dark moonlit navy that sinks into a
## violet-black base, a thin pale-blue rim on the edges facing the moon, a dark outline on the
## shadow side, your drawn lines kept dark, and the eye lit warm amber.

const DIR := "res://MyChanges/Tutorial/GrabbingTree/"
const SOURCE := DIR + "source/grabbing_tree_frames.png"
const FRAMES := 8
const COLUMNS := 4
## The part of every frame that holds the tree (all frames line up).
const CROP := Rect2i(24, 46, 460, 676)

const FILL_TOP := Color(0.19, 0.225, 0.3)
const FILL_MID := Color(0.11, 0.13, 0.185)
const FILL_BASE := Color(0.075, 0.065, 0.11)
const OUTLINE := Color(0.02, 0.025, 0.045)
const RIM := Color(0.66, 0.76, 0.92)
const EYE := Color(1.0, 0.76, 0.42)
## Direction the moonlight comes from (up and a little left).
const LIGHT := Vector2(-0.35, -0.94)

var _w := 0
var _h := 0


func _initialize() -> void:
	var source := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	source.convert(Image.FORMAT_RGBA8)
	var cell_w := floori(source.get_width() / float(FRAMES))
	_w = CROP.size.x
	_h = CROP.size.y
	var rows := ceili(float(FRAMES) / COLUMNS)
	var sheet := Image.create_empty(_w * COLUMNS, _h * rows, false, Image.FORMAT_RGBA8)
	var eye_sum := Vector2.ZERO
	var eye_weight := 0.0
	for i in FRAMES:
		var frame := source.get_region(Rect2i(CROP.position + Vector2i(i * cell_w, 0), CROP.size))
		var painted := _paint(frame)
		sheet.blit_rect(painted.image, Rect2i(Vector2i.ZERO, painted.image.get_size()),
				Vector2i((i % COLUMNS) * _w, floori(i / float(COLUMNS)) * _h))
		eye_sum += painted.eye_sum
		eye_weight += painted.eye_weight
	sheet.save_png(ProjectSettings.globalize_path(DIR + "grabbing_tree_sheet.png"))
	var eye := eye_sum / maxf(eye_weight, 1.0)
	var info := {
		"columns": COLUMNS, "rows": rows, "frames": FRAMES,
		"trunk_x": _trunk_x(source.get_region(Rect2i(CROP.position, CROP.size))) / float(_w),
		"eye": [eye.x / float(_w), eye.y / float(_h)],
	}
	var file := FileAccess.open(ProjectSettings.globalize_path(DIR + "grabbing_tree_sheet.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("saved ", sheet.get_size(), " ", info)
	quit()


## Where the trunk meets the ground: the middle of the trunk a little above the roots.
func _trunk_x(frame: Image) -> float:
	var y := int(_h * 0.78)
	var best_start := 0
	var best_len := 0
	var start := -1
	for x in _w + 1:
		var solid := x < _w and frame.get_pixel(x, y).a > 0.5
		if solid and start < 0:
			start = x
		elif not solid and start >= 0:
			if x - start > best_len:
				best_len = x - start
				best_start = start
			start = -1
	return best_start + best_len * 0.5


func _paint(frame: Image) -> Dictionary:
	var n := _w * _h
	var inside := PackedByteArray()
	inside.resize(n)
	var lum := PackedFloat32Array()
	lum.resize(n)
	var alpha := PackedFloat32Array()
	alpha.resize(n)
	for y in _h:
		for x in _w:
			var c := frame.get_pixel(x, y)
			var i := y * _w + x
			alpha[i] = c.a
			inside[i] = 1 if c.a >= 0.5 else 0
			lum[i] = c.get_luminance()
	var depth := _distance(inside, 0)  # inside: how far from the edge
	var image := Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
	var eye_sum := Vector2.ZERO
	var eye_weight := 0.0
	# The eye is the one lighter shape in the drawing; it glows warm on the face around it.
	var eye := PackedFloat32Array()
	eye.resize(n)
	for i in n:
		eye[i] = alpha[i] * clampf((lum[i] - 0.2) / 0.1, 0.0, 1.0) if depth[i] > 3.0 else 0.0
		if eye[i] > 0.5:
			eye_sum += Vector2(i % _w, floori(i / float(_w)))
			eye_weight += 1.0
	var glow := _blur(eye, 3, 14)
	var lx := roundi(LIGHT.x * 5.0)
	var ly := roundi(LIGHT.y * 5.0)
	for y in _h:
		var v := float(y) / float(_h)
		var fill := FILL_TOP.lerp(FILL_MID, smoothstep(0.05, 0.5, v)).lerp(FILL_BASE, smoothstep(0.5, 0.95, v))
		var rim_strength := lerpf(0.95, 0.35, smoothstep(0.1, 0.9, v))
		for x in _w:
			var i := y * _w + x
			if alpha[i] <= 0.01:
				image.set_pixel(x, y, Color(OUTLINE, 0.0))
				continue
			var d := depth[i] if inside[i] else 0.0
			# How much this edge faces the moon: is a pixel a few steps toward the light outside?
			var sx := clampi(x + lx, 0, _w - 1)
			var sy := clampi(y + ly, 0, _h - 1)
			var lit := 1.0 - alpha[sy * _w + sx]
			var color := fill.darkened(clampf(d / 120.0, 0.0, 0.18))
			color = color.lerp(EYE.darkened(0.35), clampf(glow[i] * 2.2, 0.0, 0.45))
			# Your drawn lines (darker than the body, away from the very edge) stay dark.
			var line := clampf((0.09 - lum[i]) / 0.05, 0.0, 1.0) * smoothstep(2.0, 4.0, d)
			color = color.lerp(OUTLINE, line * 0.9)
			# The edge: pale rim where it faces the moon, dark outline elsewhere.
			var edge := 1.0 - smoothstep(1.5, 3.0, d)
			color = color.lerp(OUTLINE.lerp(RIM, lit * rim_strength), edge * lerpf(1.0, 0.85, lit))
			var sheen := (1.0 - smoothstep(3.0, 7.0, d)) * (1.0 - edge) * lit * rim_strength * 0.22
			color = color.lerp(RIM, sheen)
			color = color.lerp(EYE, clampf(eye[i] * 1.3, 0.0, 1.0))
			color.a = alpha[i]
			image.set_pixel(x, y, color)
	return {"image": image, "eye_sum": eye_sum, "eye_weight": eye_weight}


## Distance from every pixel to the nearest pixel whose mask value is `target`
## (two-pass chamfer, close enough to round for shading; outside the picture counts as target).
func _distance(mask: PackedByteArray, target: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_w * _h)
	var big := 1e6
	for i in _w * _h:
		out[i] = 0.0 if mask[i] == target else big
	var w := _w
	for y in _h:
		for x in w:
			var i := y * w + x
			if out[i] == 0.0:
				continue
			var d := out[i]
			d = minf(d, (out[i - 1] if x > 0 else 0.0) + 1.0)
			d = minf(d, (out[i - w] if y > 0 else 0.0) + 1.0)
			d = minf(d, (out[i - w - 1] if x > 0 and y > 0 else 0.0) + 1.4142)
			d = minf(d, (out[i - w + 1] if x < w - 1 and y > 0 else 0.0) + 1.4142)
			out[i] = d
	for y in range(_h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			if out[i] == 0.0:
				continue
			var d := out[i]
			d = minf(d, (out[i + 1] if x < w - 1 else 0.0) + 1.0)
			d = minf(d, (out[i + w] if y < _h - 1 else 0.0) + 1.0)
			d = minf(d, (out[i + w + 1] if x < w - 1 and y < _h - 1 else 0.0) + 1.4142)
			d = minf(d, (out[i + w - 1] if x > 0 and y < _h - 1 else 0.0) + 1.4142)
			out[i] = d
	return out


## Simple separable box blur, `passes` times (3 passes looks like a gaussian).
func _blur(values: PackedFloat32Array, passes: int, radius := 7) -> PackedFloat32Array:
	var a := values
	for p in passes:
		var b := PackedFloat32Array()
		b.resize(a.size())
		for y in _h:
			var sum := 0.0
			for x in range(-radius, _w + radius):
				if x + radius < _w: sum += a[y * _w + x + radius]
				if x - radius - 1 >= 0: sum -= a[y * _w + x - radius - 1]
				if x >= 0 and x < _w: b[y * _w + x] = sum / float(radius * 2 + 1)
		var c := PackedFloat32Array()
		c.resize(a.size())
		for x in _w:
			var sum := 0.0
			for y in range(-radius, _h + radius):
				if y + radius < _h: sum += b[(y + radius) * _w + x]
				if y - radius - 1 >= 0: sum -= b[(y - radius - 1) * _w + x]
				if y >= 0 and y < _h: c[y * _w + x] = sum / float(radius * 2 + 1)
		a = c
	return a
