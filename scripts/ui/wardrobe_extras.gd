extends ScrollContainer

const Extras := preload("res://scripts/extras.gd")
const Goals := preload("res://scripts/goals.gd")

var buttons: Array[Button] = []
var _titles: Array[Label] = []
var _wear: Array[Button] = []
var _clear: Array[Button] = []
var _save_buttons: Array[Button] = []
var _trails: Dictionary[String, Button] = {}
var _treats: Dictionary[String, Button] = {}
var _wish_label: Label
var _date_poll := 0.0
var _page_button: Button
var _back_button: Button


func build(hud: CanvasLayer, page_button: Button, back: Button) -> void:
	_page_button = page_button
	_back_button = back
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	follow_focus = true
	var padding := StyleBoxEmpty.new()
	padding.set_content_margin_all(8)
	add_theme_stylebox_override("panel", padding)
	var column: VBoxContainer = hud._column(self, 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading(hud, column, "Günün Dileği")
	_wish_label = hud._label(column, "", 25)
	_wish_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_wish_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wish_label.add_theme_constant_override("outline_size", 0)
	_heading(hud, column, "Kayıtlı Kıyafetler")
	for number: int in Extras.PRESET_COUNT:
		var title: Label = hud._label(column, "", 25)
		title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		title.add_theme_constant_override("outline_size", 0)
		_titles.append(title)
		var row: HBoxContainer = hud._row(column, 6)
		_save_buttons.append(_make_button(hud, row, "Kaydet", _save_preset.bind(number, false)))
		_wear.append(_make_button(hud, row, "Giy", Extras.wear_preset.bind(number)))
		_clear.append(_make_button(hud, row, "Sil", _save_preset.bind(number, true)))
	_make_button(hud, column, "Sürpriz", Extras.surprise)
	_heading(hud, column, "Koşu ve Zıplama İzleri")
	for id: String in Extras.TRAILS:
		var button := _make_button(hud, column, Extras.TRAILS[id], Extras.set_trail.bind(id))
		_trails[id] = button
	_heading(hud, column, "Köy Süsleri")
	for id: String in Extras.TREATS:
		var button := _make_button(hud, column, "", Extras.toggle_treat.bind(id))
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size.y = 72.0
		_treats[id] = button
	Game.goals.wish_changed.connect(refresh)
	Game.trail_changed.connect(refresh)
	Game.village_treats_changed.connect(refresh)
	hide()


## On the dark dimmer: light words without a line round them.
func _heading(hud: CanvasLayer, column: Node, text: String) -> void:
	hud._heading(column, text, 28).add_theme_constant_override("outline_size", 0)


func _make_button(hud: CanvasLayer, parent: Container, caption: String, action: Callable) -> Button:
	var button: Button = hud._button(parent, caption, Vector2(0, 58), action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.theme_type_variation = &"Choice"
	button.add_theme_font_size_override("font_size", 25)
	# The wardrobe routes taps and drags so the gesture never presses a tile while scrolling.
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.append(button)
	return button


func open() -> void:
	show()
	scroll_vertical = 0
	Game.goals.daily_wish(true)
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	var presets: Array = Extras.presets(Game.save.outfit_presets)
	for i: int in Extras.PRESET_COUNT:
		var outfit: Dictionary = presets[i]
		var animal: String = tr("Boş") if outfit.is_empty() else Game.character_name(outfit.animal)
		_titles[i].text = tr("Kıyafet %d • %s") % [i + 1, animal]
		_wear[i].disabled = not Extras.can_wear(outfit)
		_clear[i].disabled = outfit.is_empty()
	for id: String in _trails:
		_trails[id].theme_type_variation = &"ChoiceOn" if Extras.trail_id() == id else &"Choice"
	for id: String in _treats:
		var entry: Dictionary = Extras.TREATS[id]
		var bought := Extras.owns_treat(id)
		var button: Button = _treats[id]
		var status: String = tr("Açık") if Extras.treat_on(id) else tr("Kapalı")
		if not Game.everything_open and not bought:
			status = tr("%d altın") % int(entry.price)
		button.text = "%s\n%s" % [tr(entry.name), status]
		button.disabled = not Game.everything_open and not bought and Game.bank() < int(entry.price)
		button.theme_type_variation = &"ChoiceOn" if Extras.treat_on(id) else &"Choice"
	_refresh_wish()
	_link_focus()


func _refresh_wish() -> void:
	var wish: Dictionary = Game.goals.daily_wish()
	if wish.is_empty():
		_wish_label.text = tr("Bugün dilek yok.")
	elif wish.paid:
		_wish_label.text = tr("Dilek tamamlandı • +%d altın") % Goals.WISH_REWARD
	else:
		var goal: Dictionary = wish.goal
		var count := Goals.progress_text(goal)
		var task := Goals.task_text(goal)
		_wish_label.text = "%s • %s\n%s" % [Goals.place_name(goal), tr("%d altın") % Goals.WISH_REWARD,
			task if count.is_empty() else "%s (%s)" % [task, count]]


func _save_preset(index: int, clear: bool) -> void:
	Extras.save_preset(index, clear)
	refresh()
	if clear:
		# Clearing disables the button that was just pressed.
		_save_buttons[index].grab_focus()


func _link_focus() -> void:
	var order: Array[Button] = [_page_button]
	for button: Button in buttons:
		if not button.disabled:
			order.append(button)
	order.append(_back_button)
	for i: int in order.size():
		var button: Button = order[i]
		button.focus_next = button.get_path_to(order[posmod(i + 1, order.size())])
		button.focus_previous = button.get_path_to(order[posmod(i - 1, order.size())])
		button.focus_neighbor_left = button.focus_previous
		button.focus_neighbor_right = button.focus_next
		button.focus_neighbor_top = button.focus_previous
		button.focus_neighbor_bottom = button.focus_next


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_date_poll -= delta
		if _date_poll <= 0.0:
			_date_poll = 1.0
			_refresh_wish()
