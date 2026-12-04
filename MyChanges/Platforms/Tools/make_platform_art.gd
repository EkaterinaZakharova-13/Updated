extends SceneTree
## MyChanges/Platforms/Tools: cuts your platform pictures out of their white background.
##   source/small_platforms_sheet.png: several small floating platforms (the orb steps).
##   source/bridge.png: one long platform (the orb crate's bridge).
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Platforms/Tools/make_platform_art.gd
## Writes art/step_<n>.png, art/bridge.png and art/art.json (for each picture: its size and
## the walkable top, the first row of the slab, in picture pixels).
##
## Every platform is one slab plus loose drops under it; drops close to a slab belong to it.

const SMALL := "res://MyChanges/Platforms/source/small_platforms_sheet.png"
const BRIDGE := "res://MyChanges/Platforms/source/bridge.png"
const OUT := "res://MyChanges/Platforms/art"
const WHITE := 0.86
## Pieces closer than this (px) are one platform.
const JOIN := 45
const MIN_PIXELS := 2500

var _w := 0
var _h := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var info := {"steps": [], "bridge": {}}
	var small := _cut_out(Image.load_from_file(ProjectSettings.globalize_path(SMALL)))
	var boxes := _platforms(small)
	# Reading order: row by row, left to right.
	boxes.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return a.position.x < b.position.x if absi(a.position.y - b.position.y) < 80 else a.position.y < b.position.y)
	for i in boxes.size():
		var name := "step_%d.png" % i
		info.steps.append(_save(small, boxes[i], name))
	var bridge := _cut_out(Image.load_from_file(ProjectSettings.globalize_path(BRIDGE)))
	var bridge_boxes := _platforms(bridge)
	bridge_boxes.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_area() > b.get_area())
	info.bridge = _save(bridge, bridge_boxes[0], "bridge.png")
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "/art.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("steps: ", boxes.size(), " ", info)
	quit()


func _save(img: Image, box: Rect2i, file_name: String) -> Dictionary:
	var crop := img.get_region(box.grow(2).intersection(Rect2i(0, 0, img.get_width(), img.get_height())))
	crop.save_png(ProjectSettings.globalize_path(OUT + "/" + file_name))
	# The walkable top: the first row that is solid across the middle of the slab.
	var top := 0
	var mid := floori(crop.get_width() / 2.0)
	for y in crop.get_height():
		if crop.get_pixel(mid, y).a > 0.5:
			top = y
			break
	# The slab: how far down it is solid across most of its width (under it hang the drips).
	var slab_bottom := top
	for y in range(top, crop.get_height()):
		var solid := 0
		for x in range(0, crop.get_width(), 4):
			if crop.get_pixel(x, y).a > 0.5:
				solid += 1
		if solid < floori(crop.get_width() / 4.0) * 0.75:
			break
		slab_bottom = y
	return {"file": file_name, "size": [crop.get_width(), crop.get_height()], "top": top, "slab_bottom": slab_bottom}


## Boxes of the platforms: solid pieces, joined when close.
func _platforms(img: Image) -> Array[Rect2i]:
	var seen := PackedByteArray()
	seen.resize(_w * _h)
	var pieces: Array = []
	for start in _w * _h:
		if seen[start] == 1 or img.get_pixel(start % _w, floori(start / float(_w))).a < 0.5:
			continue
		var box := Rect2i(start % _w, floori(start / float(_w)), 1, 1)
		var count := 0
		var stack := PackedInt32Array([start])
		seen[start] = 1
		while not stack.is_empty():
			var k := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			count += 1
			var x := k % _w
			var y := floori(k / float(_w))
			box = box.expand(Vector2i(x, y))
			for n in [k - 1, k + 1, k - _w, k + _w]:
				if n < 0 or n >= _w * _h or seen[n] == 1:
					continue
				if (n == k - 1 and x == 0) or (n == k + 1 and x == _w - 1):
					continue
				if img.get_pixel(n % _w, n / _w).a < 0.5:
					continue
				seen[n] = 1
				stack.append(n)
		pieces.append({"box": Rect2i(box.position, box.size + Vector2i.ONE), "count": count})
	# Join pieces that are close (the drops to their slab).
	var joined := true
	while joined:
		joined = false
		for i in pieces.size():
			for j in range(i + 1, pieces.size()):
				if pieces[i].box.grow(JOIN).intersects(pieces[j].box):
					pieces[i].box = pieces[i].box.merge(pieces[j].box)
					pieces[i].count += pieces[j].count
					pieces.remove_at(j)
					joined = true
					break
			if joined:
				break
	var result: Array[Rect2i] = []
	for piece in pieces:
		if piece.count >= MIN_PIXELS:
			result.append(piece.box)
	return result


## Removes the white background (flood fill from the picture's edge), with a soft edge.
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
