extends Node
## The menu icons are there from the first frame: every name has its drawing in texture(), also
## without a screen; the stored picture fits NAMES and the cells for added pictures are free.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 2000 res://tests/z_icons.tscn

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
## Pixels of an icon that can clearly be seen; the smallest has some thousands.
const LEAST := 600

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL ", what)


func _ready() -> void:
	# No waiting: this is the first frame.
	var image := Atlas.texture().get_image()
	check(Engine.get_process_frames() == 0, "looked at in the first frame")
	check(image.get_size() == Vector2i(Atlas.SIDE, Atlas.SIDE), "the picture's size fits the cells")
	check(image.has_mipmaps(), "the picture has its smaller copies")
	var cells: int = Atlas.COLUMNS * Atlas.COLUMNS
	check(Atlas.NAMES.size() <= cells, "all names have a cell")
	var fewest := Atlas.CELL * Atlas.CELL
	for i in range(1, Atlas.NAMES.size()):
		var seen := _seen(image, i)
		fewest = mini(fewest, seen)
		check(seen >= LEAST, "'%s' is drawn (%d pixels); after a change: tests/icon_atlas.tscn -- write" % [Atlas.NAMES[i], seen])
	for i in range(Atlas.NAMES.size(), cells):
		check(image.get_region(Atlas._cell(i)).is_invisible(), "cell %d is free" % i)
	_disc(image)
	_adding()
	print("fewest pixels of an icon: %d" % fewest)
	print("RESULT z_icons: %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(mini(fails, 1))


func _seen(image: Image, i: int) -> int:
	var cell := image.get_region(Atlas._cell(i))
	var seen := 0
	for y in Atlas.CELL:
		for x in Atlas.CELL:
			seen += 1 if cell.get_pixel(x, y).a > 0.5 else 0
	return seen


## White everywhere, also where it cannot be seen: the soft edge must not turn grey.
func _disc(image: Image) -> void:
	var grey := 0
	for y in Atlas.CELL:
		for x in Atlas.CELL:
			var c := image.get_pixel(x, y)
			grey += 0 if c.r8 == 255 and c.g8 == 255 and c.b8 == 255 else 1
	check(grey == 0, "the disc is white (%d pixels are not)" % grey)
	check(image.get_pixel(Atlas.CELL / 2, Atlas.CELL / 2).a8 == 255 and image.get_pixel(1, 1).a8 == 0, "the first cell holds the disc")


## A painted picture moves into the first free cell and the icons stay.
func _adding() -> void:
	var paint := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	paint.fill(Color.RED)
	var before := Atlas._image.get_region(Atlas._cell(1))
	Atlas.add({&"z_icons": ImageTexture.create_from_image(paint)})
	# Without a screen texture.update() does nothing: look at the picture that is given to it.
	var image := Atlas._image
	check(Atlas.has(&"z_icons") and Atlas.piece(&"z_icons").region == Atlas._cell(Atlas.NAMES.size()), "an added picture has its piece")
	check(_seen(image, Atlas.NAMES.size()) > LEAST, "an added picture is in its cell")
	check(image.get_region(Atlas._cell(1)).get_data() == before.get_data(), "the icons stay as they are")
