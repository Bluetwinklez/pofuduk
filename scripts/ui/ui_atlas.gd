extends RefCounted
## One picture with a white disc and every menu icon. Buttons, panels and icons are pieces of it, so
## that the renderer can put many of them into one draw call. The disc is made at once; the icons
## (ui_icons.gd) are drawn into it by the graphics chip in the first frame, once per run of the game.

const UiIcons := preload("res://scripts/ui/ui_icons.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

const CELL := 128
const COLUMNS := 8
const SIDE := CELL * COLUMNS
const DISC := 60.0  ## radius of the disc in the first cell
const ICON := 114.0  ## side of an icon in its cell; the rest is room for the smaller copies
const NAMES: Array[StringName] = [&"", &"heart", &"heart_off", &"coin", &"acorn", &"acorn_off", &"star", &"star_off",
	&"clock", &"paw", &"gear", &"lock", &"arrow_left", &"arrow_right", &"pause", &"play", &"button", &"map",
	&"help", &"back", &"home", &"restart", &"motion", &"sound_on", &"sound_off", &"hat", &"bow", &"camera", &"music",
	&"eye", &"hand", &"buzz", &"speed", &"shield", &"ghost", &"globe", &"size", &"stick", &"across", &"upright",
	&"picture", &"shake", &"pad", &"target", &"sun", &"sparkle", &"bars", &"auto", &"trash", &"far", &"move",
	&"data", &"check", &"card_flame", &"card_star", &"card_hat",
	&"card_book", &"card_help", &"card_gear", &"card_map", &"card_friends"]

static var _texture: ImageTexture
static var _image: Image
static var _added: Dictionary = {}  # cell -> painted picture put into it
static var _cells: Dictionary = {}  # icon -> Rect2 in the picture
static var _pieces: Dictionary = {}  # icon -> AtlasTexture


static func texture() -> ImageTexture:
	if _texture == null:
		for i in NAMES.size():
			_cells[NAMES[i]] = _cell(i)
		var image := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		_put_disc(image)
		image.generate_mipmaps()
		_image = image
		_texture = ImageTexture.create_from_image(image)
		if DisplayServer.get_name() != "headless":
			_bake.call_deferred()
	return _texture


static func _cell(i: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(i % COLUMNS * CELL, i / COLUMNS * CELL, CELL, CELL)


static func has(icon: StringName) -> bool:
	return _pieces.has(icon)


## An icon for Button.icon; `icon_max_width` in the theme gives it its size.
static func piece(icon: StringName) -> AtlasTexture:
	if not _pieces.has(icon):
		var out := AtlasTexture.new()
		out.atlas = texture()
		out.region = _cells[icon]
		_pieces[icon] = out
	return _pieces[icon]


## Painted pictures that move into free cells, to be drawn along with the rest. All at once, so that
## the picture of the menus is remade only one time.
static func add(sources: Dictionary) -> void:
	texture()
	var added := false
	for key: StringName in sources:
		if _pieces.has(key):
			continue
		var cell := _cell(NAMES.size() + _added.size())
		var picture: Image = sources[key].get_image()
		if picture.is_compressed():
			picture.decompress()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(int(ICON), int(ICON), Image.INTERPOLATE_CUBIC)
		_added[cell] = picture
		_cells[key] = cell
		piece(key)
		added = true
	if added:
		_image.clear_mipmaps()
		_put_added(_image)
		_image.generate_mipmaps()
		_texture.update(_image)


static func _put_added(image: Image) -> void:
	for cell: Rect2 in _added:
		var margin := Vector2.ONE * (CELL - ICON) * 0.5
		image.blit_rect(_added[cell], Rect2i(0, 0, int(ICON), int(ICON)), Vector2i(cell.position + margin))


## Draws an icon; `side` as in icons.gd.
static func icon(on: CanvasItem, name: StringName, centre: Vector2, side: float, tint := Color.WHITE) -> void:
	var whole := side * CELL / ICON
	on.draw_texture_rect_region(texture(), Rect2(centre - Vector2.ONE * whole * 0.5, Vector2.ONE * whole), _cells[name], tint)


## A filled box with round corners of any size and colour.
static func box(item: RID, rect: Rect2, radius: float, color: Color) -> void:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 0.0 or color.a <= 0.0:
		return
	var from := texture().get_rid()
	var middle := CELL * 0.5
	var xs := [rect.position.x, rect.position.x + r, rect.end.x - r, rect.end.x]
	var ys := [rect.position.y, rect.position.y + r, rect.end.y - r, rect.end.y]
	var us := [middle - DISC, middle, middle, middle + DISC]
	for row in 3:
		for column in 3:
			var part := Rect2(xs[column], ys[row], xs[column + 1] - xs[column], ys[row + 1] - ys[row])
			if part.size.x > 0.01 and part.size.y > 0.01:
				RenderingServer.canvas_item_add_texture_rect_region(item, part, from,
						Rect2(us[column], us[row], us[column + 1] - us[column], us[row + 1] - us[row]), color, false, false)


## The soft shadow under a face: three layers, no line.
static func shadow(item: RID, rect: Rect2, radius: float) -> void:
	for out: float in [7.0, 4.0, 1.5]:
		box(item, Rect2(rect.position + Vector2(0, 5), rect.size).grow(out), radius + out, Tokens.SHADOW)


## White, with soft edge pixels that are white too.
static func _put_disc(image: Image) -> void:
	image.fill_rect(Rect2i(0, 0, CELL, CELL), Color(1, 1, 1, 0))
	@warning_ignore("integer_division")
	var middle := CELL / 2
	for y in middle:
		var down := y + 0.5
		if down > DISC + 0.5:
			break
		var full := int(sqrt(maxf(pow(DISC - 1.0, 2.0) - down * down, 0.0)))
		for row: int in [middle + y, middle - 1 - y]:
			image.fill_rect(Rect2i(middle - full, row, full * 2, 1), Color.WHITE)
			for x in range(full, ceili(sqrt(maxf(pow(DISC + 1.0, 2.0) - down * down, 0.0)))):
				var soft := Color(1, 1, 1, clampf(DISC - Vector2(x + 0.5, down).length() + 0.5, 0.0, 1.0))
				image.set_pixel(middle + x, row, soft)
				image.set_pixel(middle - 1 - x, row, soft)


static func _bake() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var view := SubViewport.new()
	view.name = "IconBaker"
	view.size = Vector2i(SIDE, SIDE)
	view.transparent_bg = true
	view.disable_3d = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var baker := Control.new()
	baker.size = Vector2(SIDE, SIDE)
	baker.draw.connect(func() -> void:
		for i in range(1, NAMES.size()):
			UiIcons.draw(baker, NAMES[i], _cell(i).get_center(), ICON))
	view.add_child(baker)
	tree.root.add_child(view)
	for i in 2:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(view):
		return
	var image := view.get_texture().get_image()
	view.queue_free()
	if image == null or image.get_size() != Vector2i(SIDE, SIDE):
		return
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	_put_disc(image)
	_put_added(image)
	image.generate_mipmaps()
	_image = image
	_texture.update(image)
