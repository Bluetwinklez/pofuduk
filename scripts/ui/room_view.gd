extends Control
## Room pages share the HUD theme, dialog animation and safe rectangle.

const Client := preload("res://scripts/net/net.gd")
const Codec := preload("res://scripts/net/net_codec.gd")
const Names := preload("res://scripts/net/net_names.gd")
const Flow := preload("res://scripts/net/room_flow.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

enum Page { START, JOIN, WAIT, ERROR, ROOM }

const WAIT_HINT_MS := 5000

var screen: Control
var column: VBoxContainer
var pages: Array[VBoxContainer]
var page := Page.START
var code := ""
var code_boxes: Array[Label] = []
var seat_labels: Array[Label] = []
var seat_pictures: Array[Pet] = []
var place_buttons: Array[Button] = []
var place_chooser: VBoxContainer
var join_button: Button
var delete_button: Button
var invite: Label
var notice: Label
var wait_hint: Label
var wait_hint_ms := WAIT_HINT_MS
var travel: PanelContainer
var travel_label: Label
var travel_now: Button
var reconnect: Label
var _panel: PanelContainer
var _pad: GridContainer
var _seats: GridContainer
var _choices: GridContainer
var _start_buttons: Array[Button] = []
var _pad_buttons: Array[Button] = []
var _join_back_button: Button
var _seat_plates: Array[PanelContainer] = []
var _wait_started := -1
var _travel_allowed := false
var _return_page := Page.START
var _hud: CanvasLayer
var _client: Client
var _flow: Flow


class Pet extends Control:
	const COATS: Array[Color] = [Color("ffce52"), Color("a6a9ec"), Color("fac2d7"),
		Color("87ce62"), Color("ffa35d"), Color("8dbfe5"), Color("a99b91"), Color("9bce52")]
	const INK := Color("222d51")
	var animal := -1
	var host := false

	func _draw() -> void:
		if animal < 0:
			draw_circle(size * 0.5, 18, Color(ToyBox.PAPER_INK, 0.2), true, -1.0, true)
			return
		var at := size * 0.5 + Vector2(0, 4)
		var appearance := Names.known_appearance(animal)
		var species := Names.animal_index(appearance)
		var coat: Color = COATS[species]
		if appearance >= Names.FIRST_COAT:
			coat = Client.Ghost.COAT_TINTS[Names.animal_id(appearance)]
		for sign_x: float in [-1.0, 1.0]:
			match species:
				1, 4:
					draw_colored_polygon(PackedVector2Array([
						at + Vector2(sign_x * 3, -9), at + Vector2(sign_x * 18, -23),
						at + Vector2(sign_x * 21, -3)]), coat)
				2:
					draw_line(at + Vector2(sign_x * 9, -7), at + Vector2(sign_x * 10, -24), coat, 10, true)
					draw_circle(at + Vector2(sign_x * 10, -24), 5, coat, true, -1.0, true)
				6:
					draw_circle(at + Vector2(sign_x * 14, -13), 7, coat, true, -1.0, true)
				3, 7:
					draw_circle(at + Vector2(sign_x * 12, -12), 9, coat, true, -1.0, true)
		draw_circle(at, 19, coat, true, -1.0, true)
		if species == 5 or species == 4:
			draw_circle(at + Vector2(0, 4), 13, Color("fff4d4"), true, -1.0, true)
		if species == 7:
			draw_rect(Rect2(at + Vector2(-16, 1), Vector2(32, 14)), coat)
			draw_line(at + Vector2(-14, 9), at + Vector2(14, 9), INK, 2.0)
		for sign_x: float in [-1.0, 1.0]:
			var eye := at + Vector2(sign_x * 8, -3)
			if species == 6:
				draw_circle(eye, 8, INK, true, -1.0, true)
				draw_circle(eye, 3, Color.WHITE, true, -1.0, true)
			else:
				draw_circle(eye, 2.8, INK, true, -1.0, true)
		if species == 7:
			for x: int in [-8, 8]:
				draw_colored_polygon(PackedVector2Array([at + Vector2(x - 3, 9),
					at + Vector2(x + 3, 9), at + Vector2(x, 14)]), Color.WHITE)
		elif species == 0 or species == 5:
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-6, 3), at + Vector2(6, 3), at + Vector2(0, 11)]), Color("e48136"))
		else:
			draw_arc(at + Vector2(0, 2), 5, 0.15, PI - 0.15, 8, INK, 2.0, true)
		if host:
			var top := at + Vector2(19, -15)
			draw_colored_polygon(PackedVector2Array([top + Vector2(-11, -8), top + Vector2(-5, -4),
				top + Vector2(0, -11), top + Vector2(5, -4), top + Vector2(11, -8),
				top + Vector2(8, 5), top + Vector2(-8, 5)]), Color("ffd052"))


func build(hud: CanvasLayer) -> void:
	_hud = hud
	_client = Game.net
	_flow = Game.room_flow
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parts: Array = hud._build_dialog(24)
	screen = parts[0]
	screen.name = "RoomScreen"
	_panel = parts[1]
	column = parts[2]
	column.custom_minimum_size.x = 994
	for i: int in Page.size():
		var view: VBoxContainer = hud._column(column, 10)
		view.name = "Page%d" % i
		pages.append(view)
		hud._heading(view, "Birlikte", 38)
	_build_start()
	_build_join()
	_build_wait()
	_build_error()
	_build_roster()
	_build_signs()
	_client.state_changed.connect(_state)
	_client.roster_changed.connect(refresh)
	_flow.status_changed.connect(_status)
	_flow.follow_changed.connect(_follow)
	# Deferred: the children do not count as visible yet while the screen reports the change.
	screen.visibility_changed.connect(_focus_page, CONNECT_DEFERRED)
	_show(Page.START)


func _key(parent: Node, title: String, size_hint: Vector2, action: Callable) -> Button:
	var button: Button = _hud._button(parent, title, size_hint, action)
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_stylebox_override("normal", ToyBox.key(ToyBox.BLUE, 7, 0, 8))
	button.add_theme_stylebox_override("hover", ToyBox.key(ToyBox.BLUE.lightened(0.035), 7, 0, 8))
	button.add_theme_stylebox_override("pressed", ToyBox.key(ToyBox.BLUE.darkened(0.08), 7, 4, 8))
	return button


## A button alone in a column keeps its own width.
func _centred(button: Button) -> void:
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _build_start() -> void:
	var view: VBoxContainer = pages[Page.START]
	var row: HBoxContainer = _hud._row(view, 18)
	_start_buttons.append(_key(row, "Oda kur", Vector2(340, 100), _create))
	_start_buttons.append(_key(row, "Kodla katıl", Vector2(340, 100), _show.bind(Page.JOIN)))
	_centred(_key(view, "Geri", Vector2(180, 80), _hud.close_overlay))


func _build_join() -> void:
	var view: VBoxContainer = pages[Page.JOIN]
	var boxes: HBoxContainer = _hud._row(view, 12)
	for i: int in 4:
		var plate: PanelContainer = _hud._card(boxes, Vector2(90, 74))
		var box: Label = _hud._label(plate, "", 50, Color("fff3b0"), true)
		box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_boxes.append(box)
	_pad = _hud._grid(view, 10, 9)
	_pad.columns = 9
	_pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for letter: String in Codec.CODE_CHARS:
		_pad_buttons.append(_key(_pad, letter, Vector2(97, 83), _append.bind(letter)))
	var foot: HBoxContainer = _hud._row(view, 12)
	_join_back_button = _key(foot, "Geri", Vector2(214, 85), _show.bind(Page.START))
	delete_button = _key(foot, "Sil", Vector2(214, 85), _delete)
	join_button = _key(foot, "Katıl", Vector2(250, 85), _join)
	_update_code()


func _build_wait() -> void:
	var view: VBoxContainer = pages[Page.WAIT]
	_hud._heading(view, "Bağlanıyor…", 36)
	wait_hint = _hud._label(view, "Sunucu uyanıyor olabilir, bir dakika sürebilir.", 24)
	wait_hint.hide()
	_centred(_key(view, "Vazgeç", Vector2(240, 86), _cancel))


func _build_error() -> void:
	var view: VBoxContainer = pages[Page.ERROR]
	notice = _hud._heading(view, "", 34)
	_centred(_key(view, "Geri", Vector2(240, 86), _back_from_error))


func _build_roster() -> void:
	var view: VBoxContainer = pages[Page.ROOM]
	invite = _hud._heading(view, "", 58)
	_seats = _hud._grid(view, 12, 8)
	_seats.columns = 2
	_seats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for i: int in 4:
		var plate: PanelContainer = _hud._card(_seats, Vector2(465, 66))
		_seat_plates.append(plate)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		plate.add_child(row)
		var picture := Pet.new()
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.custom_minimum_size = Vector2(72, 54)
		row.add_child(picture)
		var label: Label = _hud._label(row, "", 24)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seat_pictures.append(picture)
		seat_labels.append(label)
	place_chooser = _hud._column(view, 6)
	_hud._heading(place_chooser, "Yer seç", 25)
	_choices = _hud._grid(place_chooser, 8, 7)
	_choices.columns = 5
	_choices.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for place: Dictionary in [Game.HUB] + Game.LEVELS:
		var id: String = place.id
		var button := _key(_choices, place.name, Vector2(190, 76), _choose.bind(id))
		button.add_theme_font_size_override("font_size", 25)
		button.set_meta(&"place", id)
		place_buttons.append(button)
	var foot: HBoxContainer = _hud._row(view, 12)
	_key(foot, "Geri", Vector2(228, 82), _hud.close_overlay)
	_key(foot, "Odadan çık", Vector2(228, 82), _leave)


func _build_signs() -> void:
	travel = _hud._card(_hud.root, Vector2(580, 90))
	travel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = _hud._row(travel, 12)
	travel_label = _hud._label(row, "", 25)
	travel_now = _key(row, "Şimdi git", Vector2(164, 75), _flow.follow_now)
	reconnect = _hud._label(_hud.root, "Yeniden bağlanıyor…", 25)
	var chip := ToyBox.plate(ToyBox.PAPER, 20)
	chip.shadow = true
	reconnect.add_theme_stylebox_override("normal", chip)
	reconnect.add_theme_color_override("font_color", ToyBox.PAPER_INK)
	reconnect.add_theme_constant_override("outline_size", 0)
	reconnect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	travel.hide()
	reconnect.hide()
	set_process(false)


func _create() -> void:
	_return_page = Page.START
	_show(Page.WAIT)
	if not _flow.enter():
		_state(_client.state)


func _join() -> void:
	if Codec.valid_code(code):
		_return_page = Page.JOIN
		_show(Page.WAIT)
		if not _flow.enter(code):
			_state(_client.state)


func _append(letter: String) -> void:
	if code.length() < 4 and letter.length() == 1 and Codec.CODE_CHARS.contains(letter):
		code += letter
		_update_code()


func _delete() -> void:
	code = code.left(maxi(code.length() - 1, 0))
	_update_code()
	if delete_button.disabled and delete_button.has_focus():
		_focus_page()


func _update_code() -> void:
	for i: int in 4:
		code_boxes[i].text = code[i] if i < code.length() else "·"
	join_button.disabled = not Codec.valid_code(code)
	delete_button.disabled = code.is_empty()
	if page == Page.JOIN:
		_link_focus()


func _cancel() -> void:
	_flow.leave()
	_show(_return_page)


func _leave() -> void:
	_flow.leave()
	code = ""
	_return_page = Page.START
	_update_code()
	_show(Page.START)


func _choose(id: String) -> void:
	_flow.choose(id)


func _back_from_error() -> void:
	_show(_return_page)
	_flow._set_status("")


func open() -> void:
	_state(_client.state)
	refresh()


func _state(next: int) -> void:
	match next:
		Client.State.IN_ROOM: _show(Page.ROOM)
		Client.State.CONNECTING, Client.State.HANDSHAKE, Client.State.ENTERING, Client.State.RETRY_WAIT:
			_show(Page.ROOM if Game.room_active else Page.WAIT)
		_:
			if page == Page.WAIT or page == Page.ROOM:
				_show(_return_page)


func _status() -> void:
	if _flow.status != "" and not Game.room_active:
		notice.text = _flow.status
		_show(Page.ERROR)
	refresh()
	_follow()


func refresh() -> void:
	var roster := _client.room.roster()
	invite.text = _client.room.code
	place_chooser.visible = _client.is_host()
	for button: Button in place_buttons:
		button.disabled = not _flow.can_choose(str(button.get_meta(&"place")))
	for i: int in 4:
		var row: PackedInt32Array = roster.get(i, PackedInt32Array())
		var filled := not row.is_empty()
		var picture: Pet = seat_pictures[i]
		picture.animal = Names.known_appearance(row[2]) if filled else -1
		picture.host = filled and i == _client.room.host
		picture.queue_redraw()
		var label: Label = seat_labels[i]
		label.text = Names.display(row[1], picture.animal, label.tr) if filled else tr("Boş yer")
		if filled and (row[8] == 0 or (i == _client.room.you and _client.state != Client.State.IN_ROOM)):
			label.text += " · " + tr("Bağlanıyor…")
	_link_focus()


func _show(next: Page) -> void:
	var was := page
	page = next
	for i: int in pages.size():
		pages[i].visible = i == page
	if page == Page.WAIT:
		if was != Page.WAIT:
			_wait_started = Time.get_ticks_msec()
			wait_hint.hide()
	else:
		_wait_started = -1
		if wait_hint != null:
			wait_hint.hide()
	if page == Page.ROOM:
		refresh()
	_update_process()
	if was != page or page == Page.ROOM:
		_focus_page()


func _buttons() -> Array[Button]:
	var found: Array[Button] = []
	for node: Node in pages[page].find_children("*", "Button", true, false):
		var button: Button = node
		if button.is_visible_in_tree() and not button.disabled:
			found.append(button)
	return found


func _link_focus() -> Array[Button]:
	var buttons := _buttons()
	for i: int in buttons.size():
		var b: Button = buttons[i]
		b.focus_next = b.get_path_to(buttons[(i + 1) % buttons.size()])
		b.focus_previous = b.get_path_to(buttons[posmod(i - 1, buttons.size())])
	return buttons


func _focus_page() -> void:
	var buttons := _link_focus()
	if not buttons.is_empty():
		_hud._focus_later.call_deferred(buttons[0])


func allow_signs(allowed: bool) -> void:
	_travel_allowed = allowed
	_follow()


func _update_process() -> void:
	var waiting_hint := page == Page.WAIT and wait_hint != null and not wait_hint.visible
	set_process((travel != null and travel.visible) or waiting_hint)


func _follow() -> void:
	travel.visible = _travel_allowed and _flow.follow_until > 0 and _client.state == Client.State.IN_ROOM
	reconnect.visible = _travel_allowed and Game.room_active and _client.state != Client.State.IN_ROOM
	_update_process()
	_lay_signs()


func lay_out(upright: bool) -> void:
	_hud._fit_safe_dialog(screen)
	column.custom_minimum_size.x = 680.0 if upright else 994.0
	var start_width: float = 328.0 if upright else 340.0
	for button: Button in _start_buttons:
		button.custom_minimum_size.x = start_width
	_pad.columns = 6 if upright else 9
	var key_width: float = 104.0 if upright else 97.0
	for button: Button in _pad_buttons:
		button.custom_minimum_size.x = key_width
	_join_back_button.custom_minimum_size.x = 206.0 if upright else 214.0
	delete_button.custom_minimum_size.x = 206.0 if upright else 214.0
	join_button.custom_minimum_size.x = 244.0 if upright else 250.0
	wait_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if upright else TextServer.AUTOWRAP_OFF
	wait_hint.custom_minimum_size.x = 640.0 if upright else 0.0
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if upright else TextServer.AUTOWRAP_OFF
	notice.custom_minimum_size.x = 540.0 if upright else 0.0
	# Lying down, the host's page with all places is as high as the safe area.
	pages[Page.ROOM].add_theme_constant_override("separation", 10 if upright else 4)
	invite.add_theme_font_size_override("font_size", 58 if upright else 50)
	_seats.columns = 1 if upright else 2
	var seat_width: float = 620.0 if upright else 465.0
	for plate: PanelContainer in _seat_plates:
		plate.custom_minimum_size.x = seat_width
	_choices.columns = 3 if upright else 5
	var place_width: float = 220.0 if upright else 190.0
	for button: Button in place_buttons:
		button.custom_minimum_size.x = place_width
	_panel.reset_size()
	_lay_signs()


func _lay_signs() -> void:
	var width: float = _hud.root.size.x
	travel.reset_size()
	var top := 110.0 if Game.in_hub else 208.0
	travel.position = Vector2((width - travel.size.x) * 0.5, top)
	reconnect.reset_size()
	reconnect.position = Vector2((width - reconnect.size.x) * 0.5, top)


func update_wait_hint(now_ms: int = Time.get_ticks_msec()) -> void:
	if page == Page.WAIT and _wait_started >= 0 and now_ms - _wait_started >= wait_hint_ms:
		wait_hint.show()
		_update_process()


func _process(_delta: float) -> void:
	if travel.visible:
		var place := tr(Game.HUB.name) if _flow.pending_place == Game.HUB.id else Game.level_name(_flow.pending_place)
		var seconds := maxi(1, ceili(float(_flow.follow_until - Time.get_ticks_msec()) / 1000.0))
		var text := tr("%s · %d sn") % [place, seconds]
		if travel_label.text != text:
			travel_label.text = text
			_lay_signs()
	if page == Page.WAIT and not wait_hint.visible:
		update_wait_hint(Time.get_ticks_msec())
