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
## The leaves fade out over this many px toward the other clump.
const FADE := 40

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
		box = Rect2i(box.position - Vector2i(2, 2), box.size + Vector2i(5, 5)).intersection(Rect2i(0, 0, _w, _h))
		info[str(c)] = [box.position.x, box.position.y, box.size.x, box.size.y]
		for f in images.size():
			var out := Image.create_empty(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
			for y in box.size.y:
				for x in box.size.x:
					var k := (box.position.y + y) * _w + box.position.x + x
					if labels[f][k] == c + 1:
						var color := images[f].get_pixel(box.position.x + x, box.position.y + y)
						# Fade out toward the other clump, so the line between them is soft.
						color.a *= smoothstep(0.0, float(FADE), _distance_to_other(labels[f], k, c + 1))
						out.set_pixel(x, y, color)
			out.save_png(ProjectSettings.globalize_path("%s/clump_%d_%d.png" % [OUT, c, f]))
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "/clumps.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("clumps ", info)
	quit()


## How far (px, along the row and up/down) to the nearest pixel of the other clump, up to FADE.
func _distance_to_other(label: PackedByteArray, k: int, own: int) -> float:
	var x := k % _w
	var y := k / _w
	var best := float(FADE)
	for d in range(1, FADE):
		for o in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d)]:
			var px: int = x + o.x
			var py: int = y + o.y
			if px < 0 or py < 0 or px >= _w or py >= _h:
				continue
			var other := label[py * _w + px]
			if other != 0 and other != own:
				return float(d)
	return best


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
