extends SceneTree
## MyChanges/ArmTree: cuts your arm-tree pictures (MyChanges/ArmTree/source/arm_tree_0..19.png,
## all 2000 x 2000 on the same canvas) into small frames that line up exactly.
##   Godot --headless --path . --script res://MyChanges/ArmTree/Tools/make_arm_tree_frames.gd
##
## Source pictures: 0 = everything together (example only), 1-2 = the arms on top (two poses),
## 3 = bare trunk, 4 = the figure in front with its arms spread, 5-10 = the figure turning to
## the right and reaching (9 and 10 fully out), 11-13 = sliding back behind the trunk on the
## right, 14 = bare trunk, 15-19 = the figure coming out on the left and reaching (18 and 19
## fully out).
## Writes frames/canopy_N.png and frames/body_N.png (N = source number) and frames/frames.json
## (where each frame goes, in canvas px, relative to the bottom middle of the trunk).

const SOURCE := "res://MyChanges/ArmTree/source/arm_tree_%d.png"
const OUT := "res://MyChanges/ArmTree/frames/"
const CANOPY := [1, 2]
const BODY := [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
## The saved frames are this much smaller than your pictures (still sharp in the game).
const SCALE := 0.5


func _initialize() -> void:
	var anchor := Vector2.ZERO
	var info := {"scale": SCALE}
	for group in [["canopy", CANOPY], ["body", BODY]]:
		var images := {}
		var box := Rect2i()
		for n in group[1]:
			var img := Image.load_from_file(ProjectSettings.globalize_path(SOURCE % n))
			img.convert(Image.FORMAT_RGBA8)
			images[n] = img
			box = img.get_used_rect() if box.size == Vector2i.ZERO else box.merge(img.get_used_rect())
		box = box.grow(4).intersection(Rect2i(0, 0, 2000, 2000))
		if group[0] == "body":
			# The bottom middle of the bare trunk: where it stands on the ground.
			var trunk: Rect2i = images[3].get_used_rect()
			anchor = Vector2(trunk.get_center().x, trunk.end.y)
		var size := Vector2i(roundi(box.size.x * SCALE), roundi(box.size.y * SCALE))
		for n in group[1]:
			var frame: Image = images[n].get_region(box)
			frame.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			frame.save_png(ProjectSettings.globalize_path(OUT + "%s_%d.png" % [group[0], n]))
		info[group[0]] = [box.position.x, box.position.y, box.size.x, box.size.y]
	info["anchor"] = [anchor.x, anchor.y]
	var file := FileAccess.open(OUT + "frames.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("arm tree frames: ", info)
	quit()
