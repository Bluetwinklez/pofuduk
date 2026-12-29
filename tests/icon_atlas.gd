extends Node
## Tool: draws the picture of the menu icons (textures/ui/menu_icons.png) and compares it with the
## stored one. With "write" it stores the fresh drawing; import the project afterwards. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --quit-after 20000 res://tests/icon_atlas.tscn -- [write]

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const UiIcons := preload("res://scripts/ui/ui_icons.gd")
## Another graphics chip rounds edge pixels a little differently.
const CLOSE := 8


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("RESULT icon_atlas: 1 FAILED (needs a window)")
		get_tree().quit(1)
		return
	var image := await _draw_all()
	var fails := 0
	if "write" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Atlas.PICTURE.get_base_dir()))
		fails = 0 if image.save_png(Atlas.PICTURE) == OK else 1
		print("written ", Atlas.PICTURE)
	else:
		fails = _compare(image)
	print("RESULT icon_atlas: %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(mini(fails, 1))


func _draw_all() -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(Atlas.SIDE, Atlas.SIDE)
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := Control.new()
	sheet.size = view.size
	sheet.draw.connect(func() -> void:
		for i in range(1, Atlas.NAMES.size()):
			UiIcons.draw(sheet, Atlas.NAMES[i], Atlas._cell(i).get_center(), Atlas.ICON))
	view.add_child(sheet)
	add_child(view)
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	# The empty pixels beside an edge get its colour, so the smaller copies have no dark rim.
	image.fix_alpha_edges()
	_put_disc(image)
	return image


## White, with soft edge pixels that are white too.
func _put_disc(image: Image) -> void:
	image.fill_rect(Rect2i(0, 0, Atlas.CELL, Atlas.CELL), Color(1, 1, 1, 0))
	@warning_ignore("integer_division")
	var middle := Atlas.CELL / 2
	var radius := Atlas.DISC
	for y in middle:
		var down := y + 0.5
		if down > radius + 0.5:
			break
		var full := int(sqrt(maxf(pow(radius - 1.0, 2.0) - down * down, 0.0)))
		for row: int in [middle + y, middle - 1 - y]:
			image.fill_rect(Rect2i(middle - full, row, full * 2, 1), Color.WHITE)
			for x in range(full, ceili(sqrt(maxf(pow(radius + 1.0, 2.0) - down * down, 0.0)))):
				var soft := Color(1, 1, 1, clampf(radius - Vector2(x + 0.5, down).length() + 0.5, 0.0, 1.0))
				image.set_pixel(middle + x, row, soft)
				image.set_pixel(middle - 1 - x, row, soft)


## Only what can be seen counts: colour times alpha, and alpha.
func _compare(fresh: Image) -> int:
	var stored: Image = (load(Atlas.PICTURE) as Image).duplicate()
	stored.convert(Image.FORMAT_RGBA8)
	if stored.get_size() != fresh.get_size():
		print("FAIL the stored picture has another size")
		return 1
	var a := stored.get_data()
	var b := fresh.get_data()
	var differing := 0
	var far := 0
	var most := 0
	for i in range(0, a.size(), 4):
		var off := absi(a[i + 3] - b[i + 3])
		for c in 3:
			off = maxi(off, absi(a[i + c] * a[i + 3] / 255 - b[i + c] * b[i + 3] / 255))
		differing += 1 if off > 0 else 0
		far += 1 if off > CLOSE else 0
		most = maxi(most, off)
	print("fresh drawing against the stored picture: %d pixels differ, %d by more than %d, at most %d" % [differing, far, CLOSE, most])
	if far > 0:
		print("FAIL remake the picture: -- write")
	return 1 if far > 0 else 0
