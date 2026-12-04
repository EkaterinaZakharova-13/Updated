extends SceneTree
## MyChanges/Sloth/Tools: cuts your column picture (Sloth/source/reliquary_column_src.png) out of its
## white background and trims it, for the Reliquary of Slumber (Sloth/reliquary_column.png).
## Run from the project folder:
##   Godot --headless --path . --script res://MyChanges/Sloth/Tools/make_column.gd

const SRC := "res://MyChanges/Sloth/source/reliquary_column_src.png"
const OUT := "res://MyChanges/Sloth/reliquary_column.png"


func _initialize() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	img.convert(Image.FORMAT_RGBA8)
	var opaque := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			# White paper around it: see-through, with a soft edge where it meets the stone.
			var whiteness := minf(c.r, minf(c.g, c.b))
			var a := c.a * (1.0 - smoothstep(0.82, 0.95, whiteness))
			if a > 0.0 and a < 1.0:
				# Undo the white mixed into the edge pixels.
				var k := clampf(a, 0.05, 1.0)
				c = Color((c.r - (1.0 - k)) / k, (c.g - (1.0 - k)) / k, (c.b - (1.0 - k)) / k)
			c.a = a
			img.set_pixel(x, y, c)
			if a > 0.5:
				opaque += 1
	var used := img.get_used_rect()
	used = used.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(used).save_png(ProjectSettings.globalize_path(OUT))
	print("column ", used, " opaque px ", opaque)
	quit()
