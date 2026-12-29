extends RefCounted
## The pages of the sticker album (scripts/album.gd): stickers, what the pressed one asks for,
## and what the full page gives. Opened from the title and from the pause menu.

const Album := preload("res://scripts/album.gd")
const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const DanceIcon := preload("res://scripts/ui/dance_icon.gd")
const StickerArt := preload("res://scripts/ui/sticker_art.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

const SLOTS := 6
const CELL := Vector2(162, 190)
const ART := 108.0

var screen: Control
var panel: PanelContainer
var prev_button: Button
var next_button: Button
var back_button: Button
var photos_button: Button
var stickers: Array[Button] = []
var page := 0
var chosen := 0

var _hud: CanvasLayer
var _column: VBoxContainer
var _count: Label
var _name: Label
var _grid: GridContainer
var _arts: Array[StickerArt] = []
var _names: Array[Label] = []
var _task: Label
var _reward: Label
var _reward_icon: Control


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(20.0)
	screen = parts[0]
	panel = parts[1]
	_column = parts[2]
	var head: HBoxContainer = hud._row(_column, 14)
	prev_button = hud._arrow_button(head, -1, Vector2(96, 84), func() -> void: turn(-1))
	var lines: VBoxContainer = hud._column(head, -4)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = hud._heading(lines, "", 38)
	_count = hud._label(lines, "", 25)
	next_button = hud._arrow_button(head, 1, Vector2(96, 84), func() -> void: turn(1))
	_grid = hud._grid(_column, 8, 8)
	_grid.columns = 5
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for i in SLOTS:
		var button: Button = hud._button(_grid, "", CELL, choose.bind(i))
		var art := StickerArt.new()
		button.add_child(art)
		art.position = Vector2((CELL.x - ART) * 0.5, 6)
		art.size = Vector2(ART, ART)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 25)
		label.add_theme_constant_override("line_spacing", -9)
		label.add_theme_constant_override("outline_size", 0)  # as on the other buttons
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.clip_text = true
		button.add_child(label)
		label.position = Vector2(2, ART + 6)
		label.size = Vector2(CELL.x - 4, CELL.y - ART - 12)
		stickers.append(button)
		_arts.append(art)
		_names.append(label)
	_task = hud._label(_column, "", 26)
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var reward: HBoxContainer = hud._row(_column, 12)
	_reward_icon = hud._icon(reward, Control.new(), Vector2(56, 56))
	_reward_icon.draw.connect(_draw_reward)
	_reward = hud._label(reward, "", 25)
	var row: HBoxContainer = hud._row(_column, 12)
	back_button = hud._button(row, "Geri", Vector2(260, 84), hud.close_overlay)
	hud._set_icon(back_button, &"back", 36)
	photos_button = hud._button(row, "Fotoğraflarım", Vector2(300, 84), func() -> void: hud.open_photos("album"))
	hud._set_icon(photos_button, &"picture", 36)


## A single row in landscape and up to three stickers per row in portrait.
func lay_out(upright: bool) -> void:
	var wide := 640.0 if upright else 850.0
	_column.custom_minimum_size.x = wide
	_grid.columns = 3 if upright else Album.PAGES[page].stickers.size()
	_task.custom_minimum_size = Vector2(wide - 20.0, 72)


## Opens at the page that was seen last.
func open() -> void:
	Game.album.check(true)  # what was won just now is already in
	_fill()


func turn(step: int) -> void:
	page = posmod(page + step, Album.PAGES.size())
	chosen = 0
	_fill()
	Anim.slide_in(_grid, Vector2(60.0 * step, 0))


func choose(index: int) -> void:
	chosen = index
	Anim.beat(_arts[index], 1.12)
	_fill_task()


func _fill() -> void:
	var entry: Dictionary = Album.PAGES[page]
	var won: Array[String] = Game.album.won()
	_name.text = entry.name
	_count.text = Game.tr("Sayfa %d/%d  •  Çıkartma %d/%d") % [page + 1, Album.PAGES.size(), won.size(), Album.all().size()]
	var count: int = entry.stickers.size()
	if _grid.columns != 3:
		_grid.columns = count
	var cell := Vector2(134, CELL.y) if count == SLOTS else CELL
	var art_size := minf(ART, cell.x - 12.0)
	for i in SLOTS:
		stickers[i].visible = i < count
		if i >= count:
			continue
		stickers[i].custom_minimum_size = cell
		_arts[i].position.x = (cell.x - art_size) * 0.5
		_arts[i].size = Vector2.ONE * art_size
		_names[i].size.x = cell.x - 4.0
		var sticker: Dictionary = entry.stickers[i]
		_arts[i].id = sticker.id
		_arts[i].won = sticker.id in won
		_arts[i].secret = sticker.get("hidden", false)
		_arts[i].pivot_offset = _arts[i].size * 0.5
		_arts[i].queue_redraw()
		var secret: bool = _arts[i].secret and not _arts[i].won
		_names[i].text = "Sürpriz" if secret else sticker.name
	var full: bool = Game.album.page_full(page)
	_reward.text = Game.tr("Senin oldu: %s" if full else "Sayfa dolunca: %s") % Game.tr(Album.reward_name(page))
	_reward_icon.modulate.a = 1.0 if full else 0.6
	_reward_icon.queue_redraw()
	# A reward that is open anyway is only named once the page is full.
	_reward.get_parent().visible = full or not Game.everything_open
	_fill_task()


## "Name: what to do (2/3)"; a surprise shows only its hint.
func _fill_task() -> void:
	var sticker: Dictionary = Album.PAGES[page].stickers[chosen]
	var text := Album.task_text(sticker)
	if Game.album.has(sticker.id):
		_task.text = "%s: %s" % [Game.tr(sticker.name), Game.tr("Tamam!")]
	elif sticker.get("hidden", false):
		_task.text = Game.tr("İpucu: %s") % text
	else:
		var need := Album.need(sticker)
		_task.text = "%s: %s" % [Game.tr(sticker.name), text]
		if need > 1:
			_task.text += "  (%d/%d)" % [Game.album.progress(sticker), need]
	for i in Album.PAGES[page].stickers.size():
		stickers[i].theme_type_variation = &"Primary" if i == chosen else &""
		_names[i].add_theme_color_override("font_color", _hud.INK if i == chosen else Color.WHITE)


func _draw_reward() -> void:
	var reward: Array = Album.PAGES[page].reward
	var side := minf(_reward_icon.size.x, _reward_icon.size.y)
	var centre := _reward_icon.size * 0.5
	# The reward pictures are cream: on the paper they stand on an ink blue token.
	Atlas.box(_reward_icon.get_canvas_item(), Rect2(centre - Vector2.ONE * side * 0.5, Vector2.ONE * side), side * 0.5, ToyBox.BLUE)
	side *= 0.76
	if reward[0] == "dance":
		DanceIcon.paint(_reward_icon, reward[1], centre, side, DanceIcon.CREAM)
	elif reward[0] == "hat":
		Atlas.icon(_reward_icon, &"hat", centre, side)
	else:
		preload("res://scripts/icons.gd").medal(_reward_icon, centre, side, Color("ffc93c"))
