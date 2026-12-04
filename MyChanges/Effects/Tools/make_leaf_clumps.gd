extends SceneTree
## MyChanges/Effects/Tools: cuts the two clumps of leaves out of the team's leaves pictures
## (Assets/Objects/TreeLeaves/tree_leaves1..4.png), each on its own.
##
## The two clumps touch in the middle, so cutting them out with straight rectangles gave every
## canopy a flat side. Here every leaf pixel goes to the clump it grows from (growing out from
## both clumps at once; where they meet is the line between them).
## Writes ../Leaves/clump_<clump>_<frame>.png (all frames of a clump the same size) and
## ../Leaves/clumps.json (each clump's box in the picture, which watching_forest.gd uses).
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Effects/Tools/make_leaf_clumps.gd

const FRAMES := "res://Assets/Objects/TreeLeaves/tree_leaves%d.png"
const OUT := "res://MyChanges/Effects/Leaves"
## A point well inside each clump.
const SEEDS := [Vector2i(600, 350), Vector2i(1400, 350)]
## The cap: how wide a piece of the clump's natural end is taken, and how far past the cut it reaches.
const CAP := 300
const EXTEND := 130
## How far from the other clump the leaves are trimmed back (px).
const TRIM := 90

var _w := 0
var _h := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var images: Array[Image] = []
	var labels: Array[PackedByteArray] = []
	var boxes: Array = [null, null]
	for f in range(1, 5):
		var img := Image.load_from_file(ProjectSettings.globalize_path(FRAMES % f))
		img.convert(Image.FORMAT_RGBA8)
		_w = img.get_width()
		_h = img.get_height()
		var label := _label(img)
		images.append(img)
		labels.append(label)
		for y in _h:
			for x in _w:
				var c := label[y * _w + x]
				if c == 0:
					continue
				var box = boxes[c - 1]
				boxes[c - 1] = Rect2i(x, y, 1, 1) if box == null else (box as Rect2i).expand(Vector2i(x, y))
	var info := {}
	for c in 2:
		var box: Rect2i = boxes[c]
		# Clump 0 was cut on its right, clump 1 on its left. That end gets a real leafy end:
		# the clump's own other end, mirrored, laid over the cut.
		var cut_right := c == 0
		var seam := box.end.x if cut_right else box.position.x
		# The clump is trimmed back from the cut (TRIM): the end goes where it now stops.
		seam += -int(TRIM * 0.6) if cut_right else int(TRIM * 0.6)
		var strip := Rect2i(box.position.x, box.position.y, CAP, box.size.y) if cut_right \
			else Rect2i(box.end.x - CAP, box.position.y, CAP, box.size.y)
		var cap_x := seam + EXTEND - CAP if cut_right else seam - EXTEND
		var dy := 0
		var squash := 1.0
		var dy_bottom := 0
		var dy_squashed := 0
		var layers: Array[Image] = []
		for f in images.size():
			# Trimmed back from where the other clump was (the borrowed end covers it).
			var away := _distance_from(labels[f], 2 - c)
			var layer := Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					if labels[f][y * _w + x] == c + 1:
						var color := images[f].get_pixel(x, y)
						color.a *= smoothstep(float(TRIM) * 0.4, float(TRIM), away[y * _w + x])
						layer.set_pixel(x, y, color)
			var cap := layer.get_region(strip)
			cap.flip_x()
			if f == 0:
				# Line the cap's bottom up with the bottom of the clump just before the cut.
				var near := Rect2i(seam - 160, box.position.y, 160, box.size.y) if cut_right \
					else Rect2i(seam, box.position.y, 160, box.size.y)
				dy = _bottom(layer, near) - (_bottom(cap, Rect2i(Vector2i.ZERO, cap.get_size())) + box.position.y)
				# Not taller than the clump where it joins it: its straight inner side would show.
				var probe := 40 if cut_right else CAP - 41
				var clump_top := _top(layer, cap_x + probe)
				var cap_top := _top(cap, probe) + box.position.y + dy
				var cap_bottom := _bottom(cap, Rect2i(Vector2i.ZERO, cap.get_size())) + box.position.y + dy
				if cap_top < clump_top and cap_bottom > clump_top:
					squash = float(cap_bottom - clump_top) / float(cap_bottom - cap_top)
				dy_bottom = cap_bottom
			if squash < 1.0:
				var h := cap.get_height()
				var local_bottom := dy_bottom - box.position.y - dy
				cap.resize(CAP, maxi(1, roundi(h * squash)), Image.INTERPOLATE_LANCZOS)
				dy_squashed = dy + local_bottom - roundi(local_bottom * squash)
			else:
				dy_squashed = dy
			_lay_cap(layer, cap, Vector2i(cap_x, box.position.y + dy_squashed), cut_right)
			layers.append(layer)
		var used := Rect2i()
		for layer in layers:
			var u := layer.get_used_rect()
			used = u if used.size == Vector2i.ZERO else used.merge(u)
		used = Rect2i(used.position - Vector2i(2, 2), used.size + Vector2i(4, 4)).intersection(Rect2i(0, 0, _w, _h))
		info[str(c)] = [used.position.x, used.position.y, used.size.x, used.size.y]
		for f in layers.size():
			layers[f].get_region(used).save_png(ProjectSettings.globalize_path("%s/clump_%d_%d.png" % [OUT, c, f]))
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "/clumps.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("clumps ", info)
	quit()


## 1 or 2 for the clump of every leaf pixel, 0 for none.
func _label(img: Image) -> PackedByteArray:
	var data := img.get_data()
	var label := PackedByteArray()
	label.resize(_w * _h)
	var front := PackedInt32Array()
	for i in SEEDS.size():
		var k: int = SEEDS[i].y * _w + SEEDS[i].x
		label[k] = i + 1
		front.append(k)
	while not front.is_empty():
		var next := PackedInt32Array()
		for k in front:
			var x := k % _w
			for n in [k - 1, k + 1, k - _w, k + _w, k - _w - 1, k - _w + 1, k + _w - 1, k + _w + 1]:
				if n < 0 or n >= _w * _h or absi(n % _w - x) > 1:
					continue
				if label[n] == 0 and data[n * 4 + 3] > 4:
					label[n] = label[k]
					next.append(n)
		front = next
	return label


## Lowest row with leaves in `area` of `img`.
func _bottom(img: Image, area: Rect2i) -> int:
	for y in range(area.end.y - 1, area.position.y - 1, -1):
		for x in range(area.position.x, area.end.x, 2):
			if img.get_pixel(x, y).a > 0.5:
				return y
	return area.end.y


## Lays the mirrored end over the cut. Its inner side blends into the clump where the clump has
## leaves (so there is no seam), and shows fully where it has none (its own round edge).
func _lay_cap(layer: Image, cap: Image, at: Vector2i, cut_right: bool) -> void:
	var blend_width := float(CAP - EXTEND - 30)
	# Under the outer part of the new end, the clump's own leftovers that hang below it go: the
	# new end's outline is the edge there.
	for x in cap.get_width():
		var tx := at.x + x
		if tx < 0 or tx >= _w:
			continue
		var inner := float(x) if cut_right else float(cap.get_width() - 1 - x)
		var w := smoothstep(0.0, blend_width, inner)
		if w <= 0.0:
			continue
		var top_y := _top(cap, x)
		var bottom_y := _bottom(cap, Rect2i(x, 0, 1, cap.get_height()))
		for ty in _h:
			var y := ty - at.y
			if y <= bottom_y or top_y >= cap.get_height():
				continue
			var under := layer.get_pixel(tx, ty)
			if under.a > 0.0:
				under.a *= 1.0 - smoothstep(0.15, 0.35, w)
				layer.set_pixel(tx, ty, under)
	for y in cap.get_height():
		for x in cap.get_width():
			var tx := at.x + x
			var ty := at.y + y
			if tx < 0 or ty < 0 or tx >= _w or ty >= _h:
				continue
			var top := cap.get_pixel(x, y)
			if top.a <= 0.0:
				continue
			var inner := float(x) if cut_right else float(cap.get_width() - 1 - x)
			var under := layer.get_pixel(tx, ty)
			var w := smoothstep(0.0, blend_width, inner)
			# The very inner edge always fades, so its straight cut never shows.
			var a := top.a * (w + (1.0 - w) * (1.0 - under.a)) * smoothstep(0.0, 60.0, inner)
			var out_a := a + under.a * (1.0 - a)
			var rgb := (Color(top.r, top.g, top.b) * a + Color(under.r, under.g, under.b) * under.a * (1.0 - a)) / maxf(out_a, 0.0001)
			layer.set_pixel(tx, ty, Color(rgb.r, rgb.g, rgb.b, out_a))


## Highest row with leaves in column x of `img` (its height if none).
func _top(img: Image, x: int) -> int:
	for y in img.get_height():
		if img.get_pixel(x, y).a > 0.5:
			return y
	return img.get_height()


## Distance (px, about) from every pixel to the nearest pixel of clump `other` (two-pass chamfer).
func _distance_from(label: PackedByteArray, other: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_w * _h)
	for i in _w * _h:
		out[i] = 0.0 if label[i] == other else 1e6
	var w := _w
	for y in _h:
		for x in w:
			var i := y * w + x
			var d := out[i]
			if d == 0.0:
				continue
			if x > 0: d = minf(d, out[i - 1] + 1.0)
			if y > 0:
				d = minf(d, out[i - w] + 1.0)
				if x > 0: d = minf(d, out[i - w - 1] + 1.4142)
				if x < w - 1: d = minf(d, out[i - w + 1] + 1.4142)
			out[i] = d
	for y in range(_h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var d := out[i]
			if d == 0.0:
				continue
			if x < w - 1: d = minf(d, out[i + 1] + 1.0)
			if y < _h - 1:
				d = minf(d, out[i + w] + 1.0)
				if x < w - 1: d = minf(d, out[i + w + 1] + 1.4142)
				if x > 0: d = minf(d, out[i + w - 1] + 1.4142)
			out[i] = d
	return out
