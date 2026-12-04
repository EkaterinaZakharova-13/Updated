extends SceneTree
## MyChanges/Deer: cuts your 7 deer pictures (MyChanges/Deer/source/deer_0..6.png, 2000 x 2000,
## head turning from the sky to you) to the same box and size, so the body never jumps.
##   Godot --headless --path . --script res://MyChanges/Deer/Tools/make_deer_frames.gd
## Writes MyChanges/Deer/frames/deer_0..6.png.

const COUNT := 7
const HEIGHT := 720  # px of the saved frames (the deer is drawn smaller in the game)

func _initialize() -> void:
	var images: Array[Image] = []
	var box := Rect2i()
	for i in COUNT:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://MyChanges/Deer/source/deer_%d.png" % i))
		img.convert(Image.FORMAT_RGBA8)
		images.append(img)
		var used := img.get_used_rect()
		box = used if i == 0 else box.merge(used)
	box = box.grow(6).intersection(Rect2i(Vector2i.ZERO, images[0].get_size()))
	var width := roundi(box.size.x * float(HEIGHT) / box.size.y)
	for i in COUNT:
		var frame := images[i].get_region(box)
		frame.resize(width, HEIGHT, Image.INTERPOLATE_LANCZOS)
		frame.save_png(ProjectSettings.globalize_path("res://MyChanges/Deer/frames/deer_%d.png" % i))
	print("deer frames: ", COUNT, " x ", Vector2i(width, HEIGHT), " from box ", box)
	quit()
