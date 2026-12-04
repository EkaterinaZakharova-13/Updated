extends SceneTree
## MyChanges: builds grabbing_tree_sheet.png from the three drawn poses in source/.
##
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Tutorial/GrabbingTree/make_sheet.gd
##
## What it does:
##  - Turns each pose into a signed distance field (how far each pixel is from the edge).
##    Blending two fields gives a real in-between shape. Where the hands travel, the real
##    drawn hand is slid along the path instead (blending would change its thickness),
##    so 3 drawn poses become 9 smooth frames.
##  - Opens the mouth into a dark hollow with an ember glow and pale fangs, so it reads at
##    game size. It gapes with the arms out and closes as the hands curl.
##  - Repaints the tree in the forest's colours: dark moonlit navy that sinks into a
##    violet-black base, a thin pale-blue rim on the edges facing the moon, dark outline
##    on the shadow side, and a warm amber eye.
##  - Draws at 2x and scales down, for soft edges.

const DIR := "res://MyChanges/Tutorial/GrabbingTree/"
const POSES := ["pose_a", "pose_b", "pose_c"]
## [from pose, to pose, t] for every frame of the sheet, in order.
const FRAMES := [
	[0, 0, 0.0], [0, 1, 0.34], [0, 1, 0.67], [1, 1, 0.0],
	[1, 2, 0.2], [1, 2, 0.4], [1, 2, 0.6], [1, 2, 0.8], [2, 2, 0.0],
]
const COLUMNS := 3
## Region of the 2000x2000 drawings that holds the tree (all poses), with a margin.
const CROP := Rect2i(566, 8, 1262, 1842)
## Height of one frame in the sheet (the game shows it at about half that).
const FRAME_HEIGHT := 620

const FILL_TOP := Color(0.19, 0.225, 0.3)
const FILL_MID := Color(0.11, 0.13, 0.185)
const FILL_BASE := Color(0.075, 0.065, 0.11)
const OUTLINE := Color(0.02, 0.025, 0.045)
const RIM := Color(0.66, 0.76, 0.92)
const EYE := Color(1.0, 0.76, 0.42)
const MOUTH := Color(0.025, 0.015, 0.03)
const TOOTH := Color(0.84, 0.86, 0.88)

## The mouth of each pose, in the drawings coordinates (2000x2000): an outline that starts
## at the front of the upper lip, follows it back to the corner, and returns along the jaw.
## The two drawn mouths were thin slits, too small to see in the game, so these open them up.
const MOUTHS := {
	"pose_a": [Vector2(941, 705), Vector2(961, 713), Vector2(980, 728), Vector2(995, 743), Vector2(1005, 757),
			Vector2(991, 768), Vector2(970, 773), Vector2(951, 768), Vector2(942, 757)],
	"pose_b": [Vector2(941, 705), Vector2(961, 713), Vector2(980, 728), Vector2(995, 742), Vector2(1003, 752),
			Vector2(990, 764), Vector2(970, 770), Vector2(951, 765), Vector2(942, 755)],
	"pose_c": [Vector2(950, 719), Vector2(964, 723), Vector2(978, 730), Vector2(988, 737), Vector2(994, 743),
			Vector2(984, 751), Vector2(968, 755), Vector2(954, 752), Vector2(949, 743)],
}
## Fangs: [mouth point they hang from, direction, length, width] (drawing pixels).
const FANGS := [
	[1, Vector2(0.15, 1.0), 26.0, 11.0], [2, Vector2(0.0, 1.0), 20.0, 9.0],
	[7, Vector2(0.1, -1.0), 15.0, 9.0], [6, Vector2(-0.1, -1.0), 11.0, 7.0],
]
## Direction the moonlight comes from (up and a little left).
const LIGHT := Vector2(-0.35, -0.94)

var _w := 0
var _h := 0


func _initialize() -> void:
	var start := Time.get_ticks_msec()
	_h = FRAME_HEIGHT * 2
	_w = int(round(float(CROP.size.x) * float(_h) / float(CROP.size.y)))
	var poses := []
	for pose_name in POSES:
		poses.append(_load_pose(pose_name))
		print("pose ", pose_name, " (", Time.get_ticks_msec() - start, " ms)")
	var frame_w := floori(_w / 2.0)
	var sheet := Image.create_empty(frame_w * COLUMNS, FRAME_HEIGHT * ceili(float(FRAMES.size()) / COLUMNS), false, Image.FORMAT_RGBA8)
	for i in FRAMES.size():
		var f: Array = FRAMES[i]
		var frame := _paint(poses[f[0]], poses[f[1]], f[2])
		frame.resize(frame_w, FRAME_HEIGHT, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()),
				Vector2i((i % COLUMNS) * frame_w, floori(float(i) / COLUMNS) * FRAME_HEIGHT))
	sheet.save_png(DIR + "grabbing_tree_sheet.png")
	print("saved ", sheet.get_size(), " frame ", Vector2i(frame_w, FRAME_HEIGHT), " in ", Time.get_ticks_msec() - start, " ms")
	quit()


## One pose: {sdf, lines, eye} at the working size.
func _load_pose(pose_name: String) -> Dictionary:
	var path := ProjectSettings.globalize_path(DIR + "source/" + pose_name + ".webp")
	var image := Image.load_from_file(path)
	image.convert(Image.FORMAT_RGBA8)
	image = image.get_region(CROP)
	image.resize(_w, _h, Image.INTERPOLATE_LANCZOS)
	var n := _w * _h
	var alpha := PackedFloat32Array()
	alpha.resize(n)
	var lines := PackedFloat32Array()
	lines.resize(n)
	var eye := PackedFloat32Array()
	eye.resize(n)
	var inside := PackedByteArray()
	inside.resize(n)
	for y in _h:
		for x in _w:
			var c := image.get_pixel(x, y)
			var i := y * _w + x
			alpha[i] = c.a
			inside[i] = 1 if c.a >= 0.5 else 0
			var lum := c.get_luminance()
			lines[i] = c.a * clampf((0.13 - lum) / 0.07, 0.0, 1.0)
			eye[i] = c.a * clampf((lum - 0.3) / 0.12, 0.0, 1.0)
	var outside_dist := _distance(inside, 1)  # for outside pixels: distance to the shape
	var inside_dist := _distance(inside, 0)   # for inside pixels: distance to the outside
	var sdf := PackedFloat32Array()
	sdf.resize(n)
	for i in n:
		# Negative inside. The source's soft alpha nudges the edge to sub-pixel accuracy.
		if inside[i]:
			sdf[i] = -inside_dist[i] + 0.5 - (alpha[i] - 0.5)
		else:
			sdf[i] = outside_dist[i] - 0.5 - (alpha[i] - 0.5)
	return {"sdf": sdf, "lines": lines, "eye": _blur(eye, 3), "hands": HANDS[pose_name], "mouth": _to_work(MOUTHS[pose_name])}


## Distance from every pixel to the nearest pixel whose mask value is `target`
## (8SSEDT: two sweeps carrying the offset to the nearest seed).
func _distance(mask: PackedByteArray, target: int) -> PackedFloat32Array:
	var n := _w * _h
	var ox := PackedInt32Array()
	var oy := PackedInt32Array()
	ox.resize(n)
	oy.resize(n)
	for i in n:
		if mask[i] == target:
			ox[i] = 0
			oy[i] = 0
		else:
			ox[i] = 4000
			oy[i] = 4000
	var w := _w
	var h := _h
	# Forward sweep.
	for y in h:
		for x in w:
			var i := y * w + x
			var bx := ox[i]
			var by := oy[i]
			var best := bx * bx + by * by
			if x > 0:
				var cx := ox[i - 1] - 1
				var cy := oy[i - 1]
				var d := cx * cx + cy * cy
				if d < best: best = d; bx = cx; by = cy
			if y > 0:
				var j := i - w
				var cx := ox[j]
				var cy := oy[j] - 1
				var d := cx * cx + cy * cy
				if d < best: best = d; bx = cx; by = cy
				if x > 0:
					cx = ox[j - 1] - 1
					cy = oy[j - 1] - 1
					d = cx * cx + cy * cy
					if d < best: best = d; bx = cx; by = cy
				if x < w - 1:
					cx = ox[j + 1] + 1
					cy = oy[j + 1] - 1
					d = cx * cx + cy * cy
					if d < best: best = d; bx = cx; by = cy
			ox[i] = bx
			oy[i] = by
		for x in range(w - 2, -1, -1):
			var i := y * w + x
			var cx := ox[i + 1] + 1
			var cy := oy[i + 1]
			if cx * cx + cy * cy < ox[i] * ox[i] + oy[i] * oy[i]:
				ox[i] = cx
				oy[i] = cy
	# Backward sweep.
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var bx := ox[i]
			var by := oy[i]
			var best := bx * bx + by * by
			if x < w - 1:
				var cx := ox[i + 1] + 1
				var cy := oy[i + 1]
				var d := cx * cx + cy * cy
				if d < best: best = d; bx = cx; by = cy
			if y < h - 1:
				var j := i + w
				var cx := ox[j]
				var cy := oy[j] + 1
				var d := cx * cx + cy * cy
				if d < best: best = d; bx = cx; by = cy
				if x > 0:
					cx = ox[j - 1] - 1
					cy = oy[j - 1] + 1
					d = cx * cx + cy * cy
					if d < best: best = d; bx = cx; by = cy
				if x < w - 1:
					cx = ox[j + 1] + 1
					cy = oy[j + 1] + 1
					d = cx * cx + cy * cy
					if d < best: best = d; bx = cx; by = cy
			ox[i] = bx
			oy[i] = by
		for x in range(1, w):
			var i := y * w + x
			var cx := ox[i - 1] - 1
			var cy := oy[i - 1]
			if cx * cx + cy * cy < ox[i] * ox[i] + oy[i] * oy[i]:
				ox[i] = cx
				oy[i] = cy
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = sqrt(float(ox[i] * ox[i] + oy[i] * oy[i]))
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


## Centres of the upper and lower hand in each pose (working size), measured from the drawings.
const HANDS := {
	"pose_a": [Vector2(77, 477), Vector2(60, 630)],
	"pose_b": [Vector2(77, 477), Vector2(60, 630)],
	"pose_c": [Vector2(115, 500), Vector2(120, 600)],
}
## Rows the hands move in (working size).
const HAND_Y := Vector2i(380, 720)
## The arm area that follows the hands when they move: full at x < ARM_X.x, none at x > ARM_X.y.
const ARM_X := Vector2(120.0, 290.0)


func _to_work(points: Array) -> PackedVector2Array:
	var scale := float(_h) / float(CROP.size.y)
	var out := PackedVector2Array()
	for p in points:
		out.append((p - Vector2(CROP.position)) * scale)
	return out


## Mouth coverage (x) and fang coverage (y) per pixel, 4x4 samples per pixel for soft edges.
func _mouth(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var mouth := PackedVector2Array()
	for k in a.mouth.size():
		mouth.append(a.mouth[k].lerp(b.mouth[k], t))
	var scale := float(_h) / float(CROP.size.y)
	var fangs := []
	for fang in FANGS:
		var fang_root: Vector2 = mouth[fang[0]]
		var dir: Vector2 = fang[1].normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x) * fang[3] * 0.5 * scale
		var tip: Vector2 = fang_root + dir * fang[2] * scale
		fangs.append(PackedVector2Array([fang_root - side - dir * 3.0, fang_root + side - dir * 3.0, tip]))
	var box := Rect2(mouth[0], Vector2.ZERO)
	for p in mouth:
		box = box.expand(p)
	box = box.grow(2.0)
	var cover := {}
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			var m := 0.0
			var f := 0.0
			for sy in 4:
				for sx in 4:
					var p := Vector2(x + (sx + 0.5) / 4.0, y + (sy + 0.5) / 4.0)
					if Geometry2D.is_point_in_polygon(p, mouth):
						m += 1.0
						for fang in fangs:
							if Geometry2D.is_point_in_polygon(p, fang):
								f += 1.0
								break
			if m > 0.0:
				cover[y * _w + x] = Vector2(m / 16.0, f / 16.0)
	# The ember glows deepest at the back corner of the mouth.
	return {"cover": cover, "corner": mouth[4], "front": (mouth[0] + mouth[8]) * 0.5}


## How far the arm at `p` moves from pose a to pose b.
func _arm_move(p: Vector2, a: Dictionary, b: Dictionary) -> Vector2:
	var reach := smoothstep(ARM_X.y, ARM_X.x, p.x)
	if reach <= 0.0:
		return Vector2.ZERO
	var up_a: Vector2 = a.hands[0]
	var low_a: Vector2 = a.hands[1]
	var up_move: Vector2 = b.hands[0] - up_a
	var low_move: Vector2 = b.hands[1] - low_a
	var s := smoothstep(up_a.y, low_a.y, p.y)
	var band := smoothstep(HAND_Y.x - 80.0, HAND_Y.x, p.y) * smoothstep(HAND_Y.y + 80.0, HAND_Y.y, p.y)
	return up_move.lerp(low_move, s) * reach * band


func _sample(values: PackedFloat32Array, p: Vector2) -> float:
	var x := clampf(p.x, 0.0, _w - 1.001)
	var y := clampf(p.y, 0.0, _h - 1.001)
	var x0 := int(x)
	var y0 := int(y)
	var fx := x - x0
	var fy := y - y0
	var i := y0 * _w + x0
	var top := lerpf(values[i], values[i + 1], fx)
	var bottom := lerpf(values[i + _w], values[i + _w + 1], fx)
	return lerpf(top, bottom, fy)


## Paints one frame: pose `a` blended into pose `b` by `t`. The arms are first slid toward
## each other (a moved by t, b moved back by 1 - t), so the hands travel instead of melting.
func _paint(a: Dictionary, b: Dictionary, t: float) -> Image:
	var n := _w * _h
	var sdf := PackedFloat32Array()
	sdf.resize(n)
	var lines := PackedFloat32Array()
	lines.resize(n)
	var eye := PackedFloat32Array()
	eye.resize(n)
	for y in _h:
		for x in _w:
			var i := y * _w + x
			var p := Vector2(x, y)
			var move := _arm_move(p, a, b) if a != b else Vector2.ZERO
			if move == Vector2.ZERO:
				sdf[i] = lerpf(a.sdf[i], b.sdf[i], t)
				lines[i] = lerpf(a.lines[i], b.lines[i], t)
			else:
				var pa := p - move * t
				var pb := p + move * (1.0 - t)
				var sa := _sample(a.sdf, pa)
				var sb := _sample(b.sdf, pb)
				var la := _sample(a.lines, pa)
				var lb := _sample(b.lines, pb)
				# Where the hands travel, use one real drawn hand (pose a for the first half,
				# pose b after) carried along the path: blending two different hands made
				# them grow thicker and thinner. Near the shoulder, where it hardly moves, blend.
				var carry := clampf(move.length() / 12.0, 0.0, 1.0)
				var pick := t < 0.5
				sdf[i] = lerpf(lerpf(sa, sb, t), sa if pick else sb, carry)
				lines[i] = lerpf(lerpf(la, lb, t), la if pick else lb, carry)
			eye[i] = lerpf(a.eye[i], b.eye[i], t)
	var glow := _blur(eye, 3, 18)
	var mouth := _mouth(a, b, t)
	var mouth_cover: Dictionary = mouth.cover
	var corner: Vector2 = mouth.corner
	var depth := corner.distance_to(mouth.front)
	var image := Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
	var lx := roundi(LIGHT.x * 7.0)
	var ly := roundi(LIGHT.y * 7.0)
	for y in _h:
		var v := float(y) / float(_h)
		# Lit from above: lighter branches, the trunk sinks into a violet-black base.
		var fill := FILL_TOP.lerp(FILL_MID, smoothstep(0.05, 0.5, v)).lerp(FILL_BASE, smoothstep(0.5, 0.95, v))
		var rim_strength := lerpf(0.95, 0.35, smoothstep(0.1, 0.9, v))
		for x in _w:
			var i := y * _w + x
			var d := sdf[i]
			var coverage := clampf(0.5 - d, 0.0, 1.0)
			if coverage <= 0.0:
				image.set_pixel(x, y, Color(OUTLINE, 0.0))
				continue
			# How much this edge faces the moon: is the pixel a few steps toward the light outside?
			var sx := clampi(x + lx, 0, _w - 1)
			var sy := clampi(y + ly, 0, _h - 1)
			var lit := smoothstep(-1.0, 3.0, sdf[sy * _w + sx])
			var color := fill
			# Faint bark texture: the fill darkens slightly toward the inside of the shape.
			color = color.darkened(clampf(-d / 160.0, 0.0, 0.18))
			# Warm glow from the eye on the face around it.
			color = color.lerp(EYE.darkened(0.35), clampf(glow[i] * 1.6, 0.0, 0.45))
			# Inner lines from the drawing (not at the very edge: the outline is redrawn below).
			var inner := lines[i] * smoothstep(-3.0, -7.0, d)
			color = color.lerp(OUTLINE, inner * 0.9)
			# The edge: pale rim where it faces the moon, dark outline elsewhere.
			var edge := smoothstep(-6.0, -3.5, d)
			var edge_color := OUTLINE.lerp(RIM, lit * rim_strength)
			color = color.lerp(edge_color, edge * lerpf(1.0, 0.85, lit))
			# A softer second band of moonlight just inside the rim.
			var sheen := smoothstep(-12.0, -6.0, d) * (1.0 - edge) * lit * rim_strength * 0.22
			color = color.lerp(RIM, sheen)
			# The open mouth: a dark hollow with an ember glowing at the back, and pale fangs.
			if mouth_cover.has(i):
				var mc: Vector2 = mouth_cover[i]
				var ember := 1.0 - clampf(Vector2(x, y).distance_to(corner) / depth, 0.0, 1.0)
				var inside := MOUTH.lerp(EYE.darkened(0.15), ember * ember * 0.85)
				color = color.lerp(inside, mc.x)
				color = color.lerp(TOOTH.darkened(0.25 * (1.0 - ember)), mc.y)
			# The eye.
			color = color.lerp(EYE, clampf(eye[i] * 1.3, 0.0, 1.0))
			color.a = coverage
			image.set_pixel(x, y, color)
	return image
