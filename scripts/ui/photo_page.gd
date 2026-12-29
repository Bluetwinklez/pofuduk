extends RefCounted
## The player's pictures: small copies of the last twelve, and one of them large, with a button that
## deletes it after a question. Says in plain words where the pictures are (photo_store.gd).
## Only one full picture is ever in memory: opening the next or closing lets go of it first.

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Store := preload("res://scripts/photo_store.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

const THUMB := Vector2(204, 115)
const LARGE := 400.0  ## height of the large picture

var screen: Control
var panel: PanelContainer
var grid: GridContainer
var thumbs: Array[Button] = []  ## the newest first
var numbers: Array[int] = []
var back_button: Button
var share_button: Button
var delete_button: Button
var no_button: Button
var yes_button: Button
var shown := 0  ## number of the large picture, 0 = the page with all
var picture: TextureRect

var _hud: CanvasLayer
var _column: VBoxContainer
var _head: Label
var _empty: Label
var _text: Label
var _row: HBoxContainer
var _ask_row: HBoxContainer


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(18.0)
	screen = parts[0]
	panel = parts[1]
	var column: VBoxContainer = parts[2]
	_column = column
	column.add_theme_constant_override("separation", 10)
	_head = hud._heading(column, "Fotoğraflarım", 38)
	_empty = hud._label(column, "Henüz fotoğraf yok. Oyunu duraklat ve Fotoğraf'a bas!", 26)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid = hud._grid(column, 10, 10)
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture = TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(picture)
	_text = hud._label(column, "", 22, hud.CREAM)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_row = hud._row(column, 12)
	back_button = hud._button(_row, "Geri", Vector2(224, 84), hud.close_overlay)
	hud._set_icon(back_button, &"back", 36)
	delete_button = hud._button(_row, "Sil", Vector2(224, 84), _ask)
	hud._set_icon(delete_button, &"trash", 36)
	share_button = hud._button(_row, "Paylaş", Vector2(224, 84), func() -> void: Store.share(shown))
	if OS.has_feature("web"):
		hud._make_primary(share_button)
	_ask_row = hud._row(column, 12)
	no_button = hud._button(_ask_row, "Vazgeç", Vector2(290, 84), show_picture_buttons)
	yes_button = hud._button(_ask_row, "Evet, sil", Vector2(290, 84), _delete)
	hud._set_icon(yes_button, &"trash", 36)
	yes_button.theme_type_variation = &"Danger"


## Three small pictures in a row on a high and narrow screen, four on others.
func lay_out(upright: bool) -> void:
	var wide := 640.0 if upright else 846.0
	_column.custom_minimum_size.x = wide
	grid.columns = 3 if upright else 4
	picture.custom_minimum_size = Vector2(wide, 440.0 if upright else LARGE)
	_empty.custom_minimum_size = Vector2(wide - 40.0, 220)
	_text.custom_minimum_size.x = wide - 20.0


## Shows all pictures, or at once the one just taken.
func open(number := 0) -> void:
	_load_thumbs()
	if number > 0:
		show_one(number)
	else:
		show_all()


## Nothing stays in memory while the page is closed.
func close() -> void:
	Store.Share.release()
	picture.texture = null
	shown = 0
	numbers.clear()
	_clear_thumbs()


## The button to press first with keys or a pad.
func first_button() -> Button:
	return back_button if shown > 0 or thumbs.is_empty() else thumbs[0]


## True when the page went back from the large picture to all of them.
func step_back() -> bool:
	if _ask_row.visible:
		show_picture_buttons()
		return true
	if shown == 0:
		return false
	show_all()
	return true


func show_all() -> void:
	shown = 0
	picture.texture = null
	picture.visible = false
	_head.visible = true
	grid.visible = not numbers.is_empty()
	_empty.visible = numbers.is_empty()
	_text.text = Store.where_text()
	_ask_row.visible = false
	_row.visible = true
	delete_button.visible = false
	share_button.visible = false
	back_button.custom_minimum_size.x = 224
	delete_button.custom_minimum_size.x = 224


func show_one(number: int) -> void:
	picture.texture = null  # the one before goes first
	var image := Store.picture(number)
	if image == null:
		show_all()
		return
	shown = number
	picture.texture = ImageTexture.create_from_image(image)
	picture.visible = true
	_head.visible = false
	grid.visible = false
	_empty.visible = false
	_row.visible = true
	show_picture_buttons()


func show_picture_buttons() -> void:
	_text.text = Store.where_text()
	_ask_row.visible = false
	_row.visible = true
	delete_button.visible = true
	share_button.visible = Store.can_share()
	# In the app the three are narrower, so that they also fit an upright screen.
	var width := 196.0 if share_button.visible and not OS.has_feature("web") else 224.0
	for button: Button in [back_button, delete_button, share_button]:
		button.custom_minimum_size.x = width
	_hud._focus_later.call_deferred(back_button)


func _ask() -> void:
	_text.text = "Bu fotoğraf silinsin mi? Geri getirilemez."
	_row.visible = false
	_ask_row.visible = true
	_hud._focus_later.call_deferred(no_button)


func _delete() -> void:
	Store.forget(shown)
	picture.texture = null
	_load_thumbs()
	show_all()
	_hud._focus_later.call_deferred(first_button())


func _clear_thumbs() -> void:
	for button in thumbs:
		grid.remove_child(button)
		button.queue_free()
	thumbs.clear()


func _load_thumbs() -> void:
	_clear_thumbs()
	numbers = Store.list()
	for number: int in numbers.slice(0, Store.MOST):
		var button: Button = _hud._button(grid, "", THUMB, func() -> void: show_one(number))
		var image := Store.thumb(number)
		if image:
			var small := TextureRect.new()
			small.mouse_filter = Control.MOUSE_FILTER_IGNORE
			small.texture = ImageTexture.create_from_image(image)
			small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			button.add_child(small)
			small.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
			small.offset_bottom = -13.0
		thumbs.append(button)
