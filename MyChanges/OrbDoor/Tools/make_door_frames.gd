extends SceneTree
## MyChanges/OrbDoor: cuts your 22 door pictures (source/door_0..21.png, 2000x2000) down to
## the door itself and saves them as frames/door_0..21.png, all with the same crop, so the door
## stays in place. Only the dark door is kept: everything white is see-through.
## Run: Godot --headless --path . --script res://MyChanges/OrbDoor/Tools/make_door_frames.gd

const SOURCE := "res://MyChanges/OrbDoor/source/door_%d.png"
const OUT := "res://MyChanges/OrbDoor/frames/door_%d.png"
const COUNT := 22
## Saved frames are this share of the source size.
const SCALE := 0.6


func _initialize() -> void:
	var images: Array[Image] = []
	for i in COUNT:
		var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE % i))
		image.convert(Image.FORMAT_RGBA8)
		images.append(image)
	# The door's box in the first picture (the whole closed door).
	var first := images[0]
	var box := Rect2i()
	for y in first.get_height():
		for x in first.get_width():
			if _ink(first.get_pixel(x, y)) > 0.05:
				box = Rect2i(x, y, 1, 1) if box.size == Vector2i.ZERO else box.expand(Vector2i(x, y))
	box = box.grow(6).intersection(Rect2i(Vector2i.ZERO, first.get_size()))
	print("door box ", box)
	for i in COUNT:
		var crop := images[i].get_region(box)
		for y in crop.get_height():
			for x in crop.get_width():
				var c := crop.get_pixel(x, y)
				var ink := _ink(c)
				# The door keeps its own (dark to grey) colour, see-through where it is light.
				crop.set_pixel(x, y, Color(c.r, c.g, c.b, ink))
		var size := Vector2i(int(box.size.x * SCALE), int(box.size.y * SCALE))
		crop.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		crop.save_png(ProjectSettings.globalize_path(OUT % i))
	var info := {"box": [box.position.x, box.position.y, box.size.x, box.size.y], "scale": SCALE}
	var file := FileAccess.open(ProjectSettings.globalize_path("res://MyChanges/OrbDoor/frames/frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	quit()


## How much of the door a pixel is: 1 = solid black door, 0 = white light or nothing.
func _ink(c: Color) -> float:
	return c.a * clampf(1.0 - c.get_luminance(), 0.0, 1.0)
