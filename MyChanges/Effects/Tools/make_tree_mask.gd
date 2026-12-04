extends SceneTree
## MyChanges/Effects/Tools: which tree every pixel of the team's watching-tree picture belongs to.
##
## The team's picture (Assets/Objects/WatchingTree/tree1..14.png, 1920 x 1080) is five trunks
## side by side, and watching_forest.gd plants each one on its own. Cutting them out with
## straight rectangles sliced off branches and trunk edges, and let a strip of the next tree in.
## This writes:
##   ../watching_tree_mask.png: the tree of every pixel (red = tree number x 50; 0 = none),
##       over all 14 frames, so a tree keeps all of itself while its eyes move.
##   ../watching_tree_mask.json: the box of each tree in the picture.
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Effects/Tools/make_tree_mask.gd
##
## Where two trees touch, the line between them is where growing outwards from both trunks
## at the same time meets, so each keeps its own shape.

const FRAMES := "res://Assets/Objects/WatchingTree/tree%d.png"
const OUT := "res://MyChanges/Effects/watching_tree_mask"
## Each tree (as numbered in watching_forest.gd's KINDS, from 1) and its trunks, low down.
const SEEDS := {1: [216.0], 2: [545.0, 710.0], 3: [1400.0], 4: [1730.0]}
const SEED_Y := 760
const STEP := 50

var _w := 0
var _h := 0


func _initialize() -> void:
	var solid := PackedByteArray()
	for i in range(1, 15):
		var img := Image.load_from_file(ProjectSettings.globalize_path(FRAMES % i))
		img.convert(Image.FORMAT_RGBA8)
		if solid.is_empty():
			_w = img.get_width()
			_h = img.get_height()
			solid.resize(_w * _h)
		var data := img.get_data()
		for k in _w * _h:
			if data[k * 4 + 3] > 8:
				solid[k] = 1
	var label := PackedByteArray()
	label.resize(_w * _h)
	# Grow from every trunk at once, one ring at a time.
	var front := PackedInt32Array()
	for tree in SEEDS:
		for sx in SEEDS[tree]:
			var k := _nearest_solid(solid, int(sx), SEED_Y)
			label[k] = tree
			front.append(k)
	while not front.is_empty():
		var next := PackedInt32Array()
		for k in front:
			var x := k % _w
			for n in [k - 1, k + 1, k - _w, k + _w, k - _w - 1, k - _w + 1, k + _w - 1, k + _w + 1]:
				if n < 0 or n >= _w * _h or absi(n % _w - x) > 1:
					continue
				if solid[n] == 1 and label[n] == 0:
					label[n] = label[k]
					next.append(n)
		front = next
	# Loose bits that touch no trunk (a twig, a leaf): to the tree whose trunk is closest.
	var loose := 0
	for k in _w * _h:
		if solid[k] == 1 and label[k] == 0:
			var x := float(k % _w)
			var best := 0
			var best_d := INF
			for tree in SEEDS:
				for sx in SEEDS[tree]:
					if absf(x - sx) < best_d:
						best_d = absf(x - sx)
						best = tree
			label[k] = best
			loose += 1
	var mask := Image.create_empty(_w, _h, false, Image.FORMAT_L8)
	var boxes := {}
	for y in _h:
		for x in _w:
			var t := label[y * _w + x]
			if t == 0:
				continue
			mask.set_pixel(x, y, Color8(t * STEP, t * STEP, t * STEP))
			var box: Rect2i = boxes.get(t, Rect2i(x, y, 1, 1))
			boxes[t] = box.expand(Vector2i(x, y))
	mask.save_png(ProjectSettings.globalize_path(OUT + ".png"))
	var info := {}
	for t in boxes:
		var box: Rect2i = boxes[t]
		info[str(t)] = [box.position.x, box.position.y, box.size.x + 1, box.size.y + 1]
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("trees ", info, " loose pixels ", loose)
	quit()


func _nearest_solid(solid: PackedByteArray, x: int, y: int) -> int:
	for r in 200:
		for dx in [-r, r]:
			if x + dx >= 0 and x + dx < _w and solid[y * _w + x + dx] == 1:
				return y * _w + x + dx
	push_error("no tree near %d" % x)
	return y * _w + x
