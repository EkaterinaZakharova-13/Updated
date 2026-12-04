extends SceneTree
## MyChanges/OrbDoor: cuts the door frame pictures (same 2000x2000 canvas as the door, so they
## line up with it) down to what is drawn, and saves:
##  - frames/post.png: the short post on the left of the door (one picture, it does not move);
##  - frames/tree_0..8.png: the tree on the right whose leaves arch over the door (the wind
##    pictures), all with the same crop so the trunk stays in place.
## Where each crop sits on the canvas goes to frames/tree.json.
## Run: Godot --headless --path . --script res://MyChanges/OrbDoor/Tools/make_tree_frames.gd

const SOURCE := "res://MyChanges/OrbDoor/source/"
const OUT := "res://MyChanges/OrbDoor/frames/"
const TREE_COUNT := 9
## Saved frames are this share of the source size (same as the door).
const SCALE := 0.6


func _initialize() -> void:
	var post := _load("post.png")
	var post_box := _box([post])
	_save(post, post_box, "post.png")
	var trees: Array[Image] = []
	for i in TREE_COUNT:
		trees.append(_load("tree_%d.webp" % i))
	var tree_box := _box(trees)
	for i in TREE_COUNT:
		_save(trees[i], tree_box, "tree_%d.png" % i)
	print("post ", post_box, " tree ", tree_box)
	var info := {
		"post": [post_box.position.x, post_box.position.y, post_box.size.x, post_box.size.y],
		"tree": [tree_box.position.x, tree_box.position.y, tree_box.size.x, tree_box.size.y],
		"scale": SCALE,
	}
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT + "tree.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	quit()


func _load(file_name: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE + file_name))
	image.convert(Image.FORMAT_RGBA8)
	# The see-through parts get the tree's dark colour, so shrinking leaves no light edge.
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a == 0.0:
				image.set_pixel(x, y, Color(0.11, 0.14, 0.2, 0.0))
	return image


## The smallest box holding everything drawn in all these pictures.
func _box(images: Array[Image]) -> Rect2i:
	var box := Rect2i()
	for image in images:
		var used := image.get_used_rect()
		box = used if box.size == Vector2i.ZERO else box.merge(used)
	return box.grow(4).intersection(Rect2i(Vector2i.ZERO, images[0].get_size()))


func _save(image: Image, box: Rect2i, file_name: String) -> void:
	var crop := image.get_region(box)
	crop.resize(int(box.size.x * SCALE), int(box.size.y * SCALE), Image.INTERPOLATE_LANCZOS)
	crop.save_png(ProjectSettings.globalize_path(OUT + file_name))
