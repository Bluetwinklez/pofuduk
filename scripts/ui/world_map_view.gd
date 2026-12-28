extends RefCounted
## Levels appear in play order. Extra pages and unknown island art use the same level list.

const ToyBox := preload("res://scripts/ui/toy_box.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Island := preload("res://scripts/ui/map_island.gd")
const PAGE_SIZE := 8
const CELL := Vector2(246, 194)

var screen: Control
var panel: PanelContainer
var cards: Array[Button] = []
var back_button: Button
var previous_button: Button
var next_button: Button
var page := 0
var _hud: CanvasLayer
var _grid: GridContainer
var _arts: Array[Island] = []
var _hint: Label
var _page_number: Label
var _selected := 0


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(14.0)
	screen = parts[0]
	panel = parts[1]
	var column: VBoxContainer = parts[2]
	hud._heading(column, "Dünya haritası", 42)
	var sea := PanelContainer.new()
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := Island.Art.plate(Color("2879a5"), 25)
	inset.set_content_margin_all(8)
	sea.add_theme_stylebox_override("panel", inset)
	column.add_child(sea)
	_grid = hud._grid(sea, 14, 14)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.draw.connect(_draw_route)
	_grid.sort_children.connect(_grid.queue_redraw, CONNECT_DEFERRED)
	for i in Game.LEVELS.size():
		var entry: Dictionary = Game.LEVELS[i]
		var card: Button = hud._button(_grid, entry.name, CELL, _choose.bind(i))
		card.add_theme_font_size_override("font_size", 24)
		card.focus_entered.connect(_select.bind(i))
		# ui_accept has no pad button, so the map answers A itself.
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A and event.pressed:
				card.accept_event()
				_choose(i))
		_apply_card_style(card)
		cards.append(card)
		var art := Island.new()
		art.level_id = entry.id
		hud._full(art, card)
		_arts.append(art)
	_hint = hud._label(column, "", 24)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 34)
	var nav: HBoxContainer = hud._row(column, 12)
	previous_button = hud._arrow_button(nav, -1, Vector2(92, 92), _turn.bind(-1))
	_page_number = hud._label(nav, "", 24)
	back_button = hud._button(nav, "Geri", Vector2(186, 92), hud.close_overlay)
	hud._set_icon(back_button, &"back", 32)
	next_button = hud._arrow_button(nav, 1, Vector2(92, 92), _turn.bind(1))


func _apply_card_style(card: Button) -> void:
	for look: Array in [["normal", ToyBox.PAPER], ["hover", Color("fffbec")], ["pressed", Color("ffdf9f")]]:
		var style := Island.Art.plate(look[1], 24)
		style.content_margin_left = 12.0
		style.content_margin_right = 12.0
		style.content_margin_top = 114.0
		style.content_margin_bottom = 40.0
		card.add_theme_stylebox_override(look[0], style)
	card.add_theme_stylebox_override("focus", Island.Art.FocusLook.make(24))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		card.add_theme_color_override(state, ToyBox.PAPER_INK)


func lay_out(upright: bool) -> void:
	_hud._fit_safe_dialog(screen)
	_grid.columns = 2 if upright else 4
	_link_focus()


func open() -> void:
	_selected = maxi(0, Game.LEVELS.find(Game.level_entry()))
	@warning_ignore("integer_division")
	page = _selected / PAGE_SIZE
	_refresh()


func first_button() -> Button:
	return back_button if cards.is_empty() else cards[_selected]


func retranslate() -> void:
	for card in cards:
		Island.Art.fit(card, card.text, CELL.x - 28, 24)
	previous_button.accessibility_name = Game.tr("Önceki sayfa")
	next_button.accessibility_name = Game.tr("Sonraki sayfa")
	_page_number.text = "%d / %d" % [page + 1, _pages()]
	_select(_selected)


func _pages() -> int:
	return maxi(1, ceili(float(cards.size()) / PAGE_SIZE))


func _turn(step: int) -> void:
	_hud._cancel_wait()
	page = posmod(page + step, _pages())
	_selected = page * PAGE_SIZE
	_refresh()
	_hud._focus_later.call_deferred(first_button())


func _refresh() -> void:
	for i in cards.size():
		var entry: Dictionary = Game.LEVELS[i]
		var art := _arts[i]
		art.stars = int(Game.level_record(entry.id).stars)
		art.locked = not Game.level_unlocked(entry.id)
		art.queue_redraw()
		cards[i].visible = i >= page * PAGE_SIZE and i < (page + 1) * PAGE_SIZE
	for control: Control in [previous_button, next_button, _page_number]:
		control.visible = _pages() > 1
	retranslate()
	_link_focus()


func _link_focus() -> void:
	var rows: Array = []
	var line: Array[Button] = []
	for card in cards:
		if not card.visible:
			continue
		line.append(card)
		if line.size() == _grid.columns:
			rows.append(line)
			line = []
	if not line.is_empty():
		rows.append(line)
	rows.append([previous_button, back_button, next_button])
	ToyBox.link_focus(rows)


func _select(index: int) -> void:
	_selected = index
	if cards.is_empty():
		return
	var entry: Dictionary = Game.LEVELS[index]
	if Game.level_unlocked(entry.id):
		_hint.text = Game.tr("%s • Yıldız: %d/3") % [Game.level_name(entry.id), Game.level_stars(entry.id)]
	else:
		_hint.text = "%s • %s" % [Game.level_name(entry.id), Game.tr("Önce: %s") % Game.level_name(entry.needs)]
	cards[index].accessibility_name = _hint.text


func _choose(index: int) -> void:
	_select(index)
	var entry: Dictionary = Game.LEVELS[index]
	if not Game.level_unlocked(entry.id):
		_hud._cancel_wait()
		return
	if not _hud._wait(cards[index], &"wait_for_levels", _choose.bind(index)):
		_hud._change_level(entry.id, true)


func _draw_route() -> void:
	var line: Array[Vector2] = []
	for card in cards:
		if card.visible:
			line.append(card.position + Vector2(card.size.x * 0.5, 75))
	for i in range(1, line.size()):
		if line[i - 1].y != line[i].y:
			continue
		var start := line[i - 1]
		var end := line[i]
		# A trail of soft dots between the cards.
		for step in range(1, 4):
			_grid.draw_circle(start.lerp(end, 0.5) + Vector2((step - 2) * 8.0, 0), 3.0, Color("ffce64"), true, -1.0, true)
