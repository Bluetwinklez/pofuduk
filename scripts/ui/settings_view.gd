extends RefCounted
## The settings: tabs, pages of rows that can be scrolled, and the foot with the explanation of the
## row that is touched. What stands on the pages is in setting_rows.gd. The HUD keeps the buttons
## under their setting keys (toggle_buttons, minus_buttons ...), this class makes and moves them.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const I18n := preload("res://scripts/i18n.gd")
const LicenceNotes := preload("res://scripts/ui/licence_notes.gd")
const Rows := preload("res://scripts/ui/setting_rows.gd")
const SegmentBar := preload("res://scripts/ui/segment_bar.gd")
const StepBar := preload("res://scripts/ui/step_bar.gd")
const SwitchRow := preload("res://scripts/ui/switch_row.gd")

const ROW := Vector2(564, 88)
const TAB := Vector2(184, 76)
const ICON := 34  ## on a tab
const GAP := 12.0
const DOWN := 8.0
const CONTROL := 300.0  ## width of a choice or a stepper
const NAME_X := 60.0  ## clear of the round token of the icon
const NAME_WIDTH := ROW.x - NAME_X - CONTROL - 6.0  ## every name fits it in one size
const STEP_BUTTON := 94.0
const LICENCE_FIRST := 2  ## pieces of the licences laid out on opening
const LICENCE_STEP := 1  ## and then per frame
const SWITCH_NAME_WIDTH := 292.0
const ToyBox := preload("res://scripts/ui/toy_box.gd")
const PLATE := ToyBox.Tokens.CREAM
const SLIDE := 90.0
const FOOT := 16.0 + 262.0 + 12.0 + 196.0  ## width of the buttons beside the explanation
const EDGE := 4.0  ## room for the focus ring inside the scrolled area
const CREAM := Color("fff3b0")

var tabs: Array[Button] = []
var pages: Array[GridContainer] = []
var foot: GridContainer
var note: Label
var reset_button: Button
var tab_bar: SegmentBar
var scroll: ScrollContainer
var page := -1
## setting key -> SegmentBar or StepBar
var bars: Dictionary = {}
## key of Rows.ACTIONS -> Button
var actions: Dictionary = {}
var privacy_screen: Control
var privacy_panel: PanelContainer
var privacy_text: Label
var privacy_options: Button
var privacy_back: Button
var licences_screen: Control
var licences_panel: PanelContainer
var licences_scroll: ScrollContainer
var licences_text: Label  ## first piece of the text
var licences_box: VBoxContainer  ## all pieces, one Label each
var licences_ready := false  ## every piece is there
var licences_back: Button

var _hud: CanvasLayer
var _more: Control  ## arrow at the lower edge while there is more below
var _note_key := ""
var _room_name: Button
var _room := Vector2(1140, 620)


class _LicencesCancel extends Control:
	var on_cancel: Callable

	func _unhandled_input(event: InputEvent) -> void:
		if is_visible_in_tree() and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
			on_cancel.call()
			get_viewport().set_input_as_handled()


func build(hud: CanvasLayer, column: VBoxContainer) -> void:
	_hud = hud
	column.add_theme_constant_override("separation", 10)
	var top: HBoxContainer = hud._row(column, 12)
	tab_bar = SegmentBar.new(top, &"Primary", &"")
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 14
	var edge := StyleBoxEmpty.new()
	edge.set_content_margin_all(EDGE)
	scroll.add_theme_stylebox_override("panel", edge)
	column.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(stack)
	for i in Rows.PAGES.size():
		var info := Rows.PAGES[i]
		var tab: Button = hud._button(tab_bar.box, info.name, TAB, func() -> void: turn_to(i))
		SegmentBar.strip(tab)
		tab.icon = Atlas.piece(info.icon)
		tab.add_theme_font_size_override("font_size", 25)
		tab.add_theme_constant_override("icon_max_width", ICON)
		tab.add_theme_constant_override("h_separation", 6)
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.resized.connect(_centre.bind(tab))
		tabs.append(tab)
		var grid: GridContainer = hud._grid(stack, int(GAP), int(DOWN))
		grid.mouse_filter = Control.MOUSE_FILTER_PASS
		pages.append(grid)
		for key: String in info.rows:
			if Rows.useful(key):
				_row(grid, key)
	_more = Control.new()
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.draw.connect(_draw_more)
	scroll.add_child(_more, false, Node.INTERNAL_MODE_BACK)
	scroll.get_v_scroll_bar().value_changed.connect(func(_to: float) -> void: _look_below())
	scroll.get_v_scroll_bar().changed.connect(_look_below)
	# The container puts every child of it, the arrow too, at its own top left without a size.
	scroll.sort_children.connect(_look_below)
	foot = hud._grid(column, 16, 8)
	note = hud._label(foot, "", 25)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var last: HBoxContainer = hud._row(foot, 12)
	reset_button = hud._button(last, "Sayfayı sıfırla", Vector2(262, 86), _reset_page)
	reset_button.icon = Atlas.piece(&"restart")
	reset_button.add_theme_constant_override("icon_max_width", 36)
	reset_button.add_theme_font_size_override("font_size", 25)
	hud.settings_back_button = hud._back_button(last)
	hud.settings_back_button.custom_minimum_size.x = 196.0
	explain("")


## Fits the pages into the free height. One column of rows where the screen is upright.
func lay_out(room: Vector2, upright: bool) -> void:
	_room = room
	var columns := 1 if upright else 2
	tab_bar.box.columns = 3 if upright else tabs.size()
	foot.columns = columns
	var wide := ROW.x * columns + GAP * (columns - 1)
	note.custom_minimum_size = Vector2(wide if upright else wide - FOOT, 62)
	var most := 0
	for grid in pages:
		grid.columns = columns
		most = maxi(most, ceili(float(_shown_rows(grid)) / columns))
	var need := most * (ROW.y + DOWN) - DOWN
	var tab_rows := ceilf(float(tabs.size()) / tab_bar.box.columns)
	var other := 36.0 + 20.0 + tab_rows * 80.0 + (156.0 if upright else 86.0) + 16.0
	scroll.custom_minimum_size = Vector2(wide, minf(need, maxf(room.y - other, ROW.y * 2.0))) + Vector2.ONE * 2.0 * EDGE
	_look_below()
	_fit_licences()


func _shown_rows(grid: Control) -> int:
	return grid.get_children().filter(func(row: Control) -> bool: return row.visible).size()


## The page slides in from the side of its tab; the panel keeps its size.
func turn_to(index: int, slide := true) -> void:
	var before := page
	page = index
	for i in pages.size():
		pages[i].visible = i == index
	tab_bar.choose(index)
	reset_button.disabled = _page_settings().is_empty()
	if before == index:
		return
	scroll.scroll_vertical = 0
	explain("")
	for grid in pages:
		Anim.settle(grid)
	if slide and before >= 0:
		Anim.slide_in(pages[index], Vector2(SLIDE if index > before else -SLIDE, 0), 0.2)


## Turns to the page on which this setting stands.
func show_row(key: String, slide := false) -> void:
	turn_to(Rows.page_of(key), slide)


func _page_settings() -> Array:
	var keys: Array = Rows.PAGES[page].rows.filter(func(key: String) -> bool: return not Rows.ACTIONS.has(key))
	if "place_buttons" in Rows.PAGES[page].rows:
		keys.append("button_places")
	return keys


func _reset_page() -> void:
	Game.reset_settings(_page_settings())


func explain(key: String) -> void:
	_note_key = key
	note.text = Rows.NOTES[key]


func _add_room_group(grid: GridContainer) -> void:
	var title: Label = _hud._heading(grid, "Birlikte", 30)
	# The ribbon around the name has edges of its own: it, not the name, is as large as a row.
	(title.get_parent() as Control).custom_minimum_size = ROW
	_room_name = _hud._button(grid, "", ROW, Game.reroll_room_name)
	_room_name.add_theme_font_size_override("font_size", 25)
	_room_name.icon = Atlas.piece(&"restart")
	_room_name.add_theme_constant_override("icon_max_width", 34)
	_room_name.focus_entered.connect(explain.bind("room_name"))
	_room_name.button_down.connect(explain.bind("room_name"))


func _row(grid: GridContainer, key: String) -> void:
	if key == "room_name":
		_add_room_group(grid)
		return
	var row: Control
	if Rows.TOGGLES.has(key):
		row = _switch(grid, key)
	elif Rows.ACTIONS.has(key):
		row = _action(grid, key)
	else:
		row = Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.draw.connect(func() -> void:
			Atlas.box(row.get_canvas_item(), Rect2(Vector2.ZERO, row.size), 24.0, PLATE)
			Atlas.box(row.get_canvas_item(), Rect2(6.0, row.size.y * 0.5 - 22.0, 44.0, 44.0), 22.0, ToyBox.BLUE)
			Atlas.icon(row, Rows.ICONS[key], Vector2(28.0, row.size.y * 0.5), 31.0))
		grid.add_child(row)
		_name(row, Rows.name_of(key), NAME_WIDTH)
		var control := _stepper(row, key) if not Rows.step_info(key).is_empty() else _choice(row, key)
		control.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		control.offset_left = -CONTROL - 4.0
		control.offset_right = -4.0
		control.offset_top = 1.0
		control.offset_bottom = -1.0
	row.custom_minimum_size = ROW
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			explain(key))
	for button: Button in row.find_children("*", "Button", true, false) + ([row] if row is Button else []):
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.focus_entered.connect(explain.bind(key))
		button.button_down.connect(explain.bind(key))


func _name(row: Control, text: String, width: float) -> void:
	var label: Label = _hud._label(row, text, 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Long names get a smaller font, the same in both languages.
	var wide := maxf(_text_width(text), _text_width(I18n.EN.get(text, "")))
	if wide > width:
		label.add_theme_font_size_override("font_size", maxi(floori(26.0 * width / wide), ToyBox.Tokens.TEXT_CAPTION))
	# Still too long in the smallest size: two lines, the row is high enough.
	if floori(26.0 * width / maxf(wide, 1.0)) < ToyBox.Tokens.TEXT_CAPTION:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("line_spacing", -2)
	label.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	label.offset_left = NAME_X
	label.offset_right = NAME_X + width


func _text_width(text: String) -> float:
	return ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x


func _action(grid: GridContainer, key: String) -> Control:
	var press: Callable = _open_licences if key == "licences" else func() -> void: _hud.settings_action(key)
	var button: Button = _hud._button(grid, Rows.name_of(key), ROW, press)
	button.icon = Atlas.piece(Rows.ACTIONS[key].icon)
	button.add_theme_font_size_override("font_size", 27)
	if key == "erase_progress":
		button.theme_type_variation = &"Danger"
	actions[key] = button
	return button


func open_privacy() -> Button:
	if not privacy_screen:
		var parts: Array = _hud._build_dialog(30.0)
		privacy_screen = parts[0]
		privacy_panel = parts[1]
		var column: VBoxContainer = parts[2]
		privacy_text = _hud._label(column, "Bu oyun ücretsizdir ve Google reklamları gösterir. Reklamlar kişiye göre seçilmez. Uygunsuz bir reklam görürseniz reklamın köşesindeki bilgi işaretine dokunup bildirebilirsiniz.", 27)
		privacy_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		privacy_text.custom_minimum_size = Vector2(660, 150)
		privacy_options = _hud._button(column, "Reklam tercihleri", Vector2(320, 86), func() -> void:
			Ads.backend.show_privacy_options())
		var row: HBoxContainer = _hud._row(column, 16)
		privacy_back = _hud._back_button(row)
		_hud._button(row, "Gizlilik politikası", Vector2(340, 92), func() -> void:
			OS.shell_open(Rows.privacy_url()))
	privacy_text.visible = OS.get_name() == "iOS" and Ads.mode() in ["test", "live"]
	privacy_options.visible = privacy_text.visible and Ads.backend != null and Ads.backend.privacy_options_needed()
	return privacy_back


func open_licences() -> Button:
	if not licences_screen:
		var parts: Array = _hud._build_dialog(30.0)
		licences_screen = parts[0]
		licences_panel = parts[1]
		var column: VBoxContainer = parts[2]
		licences_scroll = ScrollContainer.new()
		licences_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		licences_scroll.scroll_deadzone = 14
		column.add_child(licences_scroll)
		licences_box = VBoxContainer.new()
		licences_box.add_theme_constant_override("separation", 0)
		licences_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		licences_scroll.add_child(licences_box)
		licences_back = _hud._back_button(column)
		for conn: Dictionary in licences_back.pressed.get_connections():
			licences_back.pressed.disconnect(conn.callable)
		licences_back.pressed.connect(func() -> void:
			Sfx.play(&"click")
			close_licences())
		var cancel := _LicencesCancel.new()
		cancel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cancel.on_cancel = close_licences
		licences_screen.add_child(cancel)
		Game.state_changed.connect(func(_state: int) -> void:
			if is_instance_valid(licences_screen) and licences_screen.visible:
				licences_screen.visible = false)
		_fit_licences()
		_write_licences(LicenceNotes.chunks())
	licences_scroll.scroll_vertical = 0
	return licences_back


## The text is long: what fills the window comes at once, the rest a little every frame, so that
## nothing stands still on a phone.
func _write_licences(pieces: PackedStringArray) -> void:
	var tree := _hud.get_tree()
	for i in pieces.size():
		if i >= LICENCE_FIRST and (i - LICENCE_FIRST) % LICENCE_STEP == 0:
			await tree.process_frame
			if not is_instance_valid(licences_box):
				return
		var label: Label = _hud._label(licences_box, pieces[i], 20)
		label.add_theme_font_size_override("font_size", 20)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(_licences_width(), 0.0)
		if i == 0:
			licences_text = label
	licences_ready = true


func _licences_width() -> float:
	return licences_scroll.custom_minimum_size.x - 24.0


func _open_licences() -> void:
	Sfx.play(&"ui_open")
	var back := open_licences()
	_fit_licences()
	_hud.settings_screen.visible = false
	licences_screen.visible = true
	Anim.settle(licences_screen.get_child(0))
	Anim.open(licences_panel, licences_panel.get_child(0))
	_hud._focus_later.call_deferred(back)


func close_licences() -> void:
	if not licences_screen or not licences_screen.visible:
		return
	Sfx.play(&"ui_close")
	licences_screen.visible = false
	Anim.settle(licences_panel)
	for child: Control in licences_panel.get_child(0).get_children():
		Anim.settle(child)
	if _hud._overlay == "settings":
		_hud.settings_screen.visible = true
		Anim.open(_hud.settings_panel, _hud.settings_panel.get_child(0))
		_hud._focus_later.call_deferred(actions["licences"])


func _fit_licences() -> void:
	if not is_instance_valid(licences_screen):
		return
	_hud._fit_safe_dialog(licences_screen)
	var wide := clampf(_room.x - 100.0, 360.0, 760.0)
	var high := clampf(_room.y - 220.0, 200.0, 460.0)
	licences_scroll.custom_minimum_size = Vector2(wide, high)
	for label: Label in licences_box.get_children():
		label.custom_minimum_size = Vector2(_licences_width(), 0.0)


func _switch(grid: GridContainer, key: String) -> Control:
	var row := SwitchRow.new()
	row.icon_name = Rows.ICONS[key]
	row.pressed.connect(func() -> void:
		var on := not _is_on(key)
		if key == "muted":
			Game.set_muted(on)
			_hud._refresh_settings()
		else:
			Game.set_setting(key, on)
		Sfx.play(&"click", 1.12 if on else 0.9))
	grid.add_child(row)
	_name(row, Rows.name_of(key), SWITCH_NAME_WIDTH)
	_hud.toggle_buttons[key] = row
	return row


func _is_on(key: String) -> bool:
	return bool(Game.save.muted if key == "muted" else Game.setting(key))


func _stepper(row: Control, key: String) -> Control:
	var bar := StepBar.new(row)
	bars[key] = bar
	var extra := Rows.COMFORT_STEPS.has(key)
	var minus: Dictionary = _hud.comfort_minus if extra else _hud.minus_buttons
	var plus: Dictionary = _hud.comfort_plus if extra else _hud.plus_buttons
	minus[key] = _hud._button(bar.box, "−", Vector2(STEP_BUTTON, 86), func() -> void: _hud._step_setting(key, -1))
	bar.label = _hud._label(bar.box, "", 30, Color.WHITE, true)
	bar.label.add_theme_color_override("font_color", Color.WHITE)
	bar.label.custom_minimum_size = Vector2(CONTROL - 2.0 * STEP_BUTTON, 78)
	bar.label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_hud.value_labels[key] = bar.label
	plus[key] = _hud._button(bar.box, "+", Vector2(STEP_BUTTON, 86), func() -> void: _hud._step_setting(key, 1))
	for button: Button in [minus[key], plus[key]]:
		button.add_theme_font_size_override("font_size", 44)
	return bar.box


func _choice(row: Control, key: String) -> Control:
	var bar := SegmentBar.new(row)
	bars[key] = bar
	if key == "language":
		for code: String in I18n.LANGUAGES:
			var button: Button = _hud._button(bar.box, I18n.LANGUAGE_NAMES[code], Vector2(CONTROL * 0.5, 86),
					func() -> void: Game.set_setting("language", code))
			SegmentBar.strip(button)
			_hud.language_buttons[code] = button
		return bar.box
	var values: Array = Rows.CHOICES[key].values
	var buttons: Array[Button] = _hud._choice_buttons(key)
	var offered := Rows.offered(key)
	for i: int in offered:
		var button: Button = _hud._button(bar.box, values[i], Vector2(CONTROL / offered.size(), 86),
				func() -> void: Game.set_setting(key, i))
		SegmentBar.strip(button)
		if offered.size() > 2:
			button.add_theme_font_size_override("font_size", 25)
		buttons.append(button)
	return bar.box


## Puts the icon and the word of a tab into its middle, side by side.
func _centre(tab: Button) -> void:
	var words := tab.get_theme_font(&"font").get_string_size(tab.tr(tab.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	var margin := maxf((tab.size.x - ICON - 6.0 - words) * 0.5, 4.0)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		tab.get_theme_stylebox(state).content_margin_left = margin


## Every control shows the value of its setting.
func refresh() -> void:
	if is_instance_valid(_room_name):
		_room_name.text = _room_name.tr("Yeni ad: %s") % Game.room_display_name()
		# A long name gets a smaller font, or the row would push the page out of the screen.
		var wide := _text_width(_room_name.text)
		_room_name.add_theme_font_size_override("font_size", mini(25, floori(26.0 * (ROW.x - 90.0) / wide)))
	for tab in tabs:
		_centre(tab)
	for key: String in bars:
		var info := Rows.step_info(key)
		if key == "language":
			(bars[key] as SegmentBar).choose(I18n.LANGUAGES.find(Game.language()))
		elif info.is_empty():
			var offered := Rows.offered(key)
			var place := offered.find(int(Game.setting(key)))
			(bars[key] as SegmentBar).choose(place if place >= 0 else offered.size() - 1)
		else:
			var value := float(Game.setting(key))
			var extra := Rows.COMFORT_STEPS.has(key)
			var label: Label = _hud.value_labels[key]
			label.text = "%.1f" % value if key in Rows.FACTORS else label.tr("%%%d") % roundi(value * 100.0)
			(_hud.comfort_minus if extra else _hud.minus_buttons)[key].disabled = value <= info.min + 0.001
			(_hud.comfort_plus if extra else _hud.plus_buttons)[key].disabled = value >= info.max - 0.001
			(bars[key] as StepBar).set_share(inverse_lerp(info.min, info.max, value))
	for key: String in _hud.toggle_buttons:
		(_hud.toggle_buttons[key] as SwitchRow).set_on(_is_on(key))


## A small arrow at the lower edge tells that the page goes on.
func _look_below() -> void:
	var bar := scroll.get_v_scroll_bar()
	var below := bar.max_value - bar.page - bar.value > 4.0 and scroll.size.y > 0.0
	_more.visible = below
	if below:
		_more.size = Vector2(scroll.size.x, 34)
		_more.position = Vector2(0, scroll.size.y - 34.0)
		_more.queue_redraw()


func _draw_more() -> void:
	var at := Vector2(_more.size.x * 0.5, 17.0)
	Atlas.box(_more.get_canvas_item(), Rect2(at - Vector2(44, 17), Vector2(88, 34)), 17.0, Color(0.07, 0.1, 0.24, 0.9))
	_more.draw_set_transform(at, PI * 0.5)
	Atlas.icon(_more, &"arrow_right", Vector2.ZERO, 26.0)
	_more.draw_set_transform(Vector2.ZERO)
