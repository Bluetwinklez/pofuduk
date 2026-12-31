extends RefCounted
## The world map: a drawn paper map with the village in the middle and the eight places round it on
## a dotted trail, in play order. A tap on a place opens a paper card with its records and Play.
## Locked places are drawn in grey; an open place not visited yet is in full colour without
## stars. The drawing is one draw call (flat_mesh.gd).

const ToyBox := preload("res://scripts/ui/toy_box.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Anim := preload("res://scripts/ui/ui_anim.gd")
const Motion := preload("res://scripts/motion.gd")
const Island := preload("res://scripts/ui/map_island.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const FocusLook := preload("res://scripts/ui/focus_look.gd")
const Icons := preload("res://scripts/icons.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

## Where the places stand, in shares of the sheet: clockwise from the top.
const WIDE: Array[Vector2] = [Vector2(0.5, 0.17), Vector2(0.72, 0.22), Vector2(0.86, 0.5), Vector2(0.72, 0.78),
	Vector2(0.5, 0.83), Vector2(0.28, 0.78), Vector2(0.14, 0.5), Vector2(0.28, 0.22)]
const UPRIGHT: Array[Vector2] = [Vector2(0.5, 0.17), Vector2(0.79, 0.29), Vector2(0.82, 0.48), Vector2(0.79, 0.67),
	Vector2(0.5, 0.79), Vector2(0.21, 0.67), Vector2(0.18, 0.48), Vector2(0.21, 0.29)]
const PANEL_MARGIN := 12.0
const EDGE := 14.0
const TOUCH := 92.0  ## over 44 points on the narrowest screen

var screen: Control
var panel: PanelContainer
var cards: Array[Button] = []  ## the places of the levels, in play order
var village_button: Button
var back_button: Button
var play_button: Button
var close_button: Button
var card: PanelContainer
var shown := -1  ## the place whose card is open; LEVELS.size() is the village
var _hud: CanvasLayer
var _sheet: Control
var _marker: Marker
var _heading: Label
var _name: Label
var _records: Control
var _time: Label
var _card_box: BoxContainer
var _upright := false
var _selected := 0
var _next := -1
var _scales: Array[float] = []


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(PANEL_MARGIN)
	screen = parts[0]
	panel = parts[1]
	var column: VBoxContainer = parts[2]
	column.custom_minimum_size = Vector2.ZERO
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_sheet)
	_sheet.draw.connect(_draw_map)
	_sheet.resized.connect(_arrange)
	_sheet.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and shown >= 0:
			hide_card())
	screen.get_child(1).resized.connect(_size_sheet)
	for i in Game.LEVELS.size():
		var place := _place(i)
		place.set_meta(&"level_id", Game.LEVELS[i].id)
		cards.append(place)
	village_button = _place(Game.LEVELS.size())
	village_button.set_meta(&"level_id", Game.HUB.id)
	_heading = hud._label(_sheet, "Dünya haritası", Tokens.TEXT_BUTTON, ToyBox.PAPER_INK, true)
	back_button = hud._button(_sheet, "Geri", Vector2(176, TOUCH), hud.close_overlay)
	back_button.theme_type_variation = &"Continue"
	hud._set_icon(back_button, &"back", 32)
	_marker = Marker.new()
	_sheet.add_child(_marker)
	_build_card()
	# It only watches the press of a place, which moves its picture.
	_sheet.get_tree().process_frame.connect(_follow_press)


func _place(index: int) -> Button:
	var button: Button = _hud._button(_sheet, "", Vector2(TOUCH, TOUCH), show_card.bind(index))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", FocusLook.make(70))
	button.focus_entered.connect(func() -> void: _selected = index)
	_pad_press(button, show_card.bind(index))
	_scales.append(1.0)
	return button


## ui_accept has no pad button, so the map answers A itself.
func _pad_press(button: Button, action: Callable) -> void:
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A and event.pressed:
			button.accept_event()
			action.call())


func _build_card() -> void:
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", ToyBox.card(Tokens.RADIUS_PAPER, 18))
	_sheet.add_child(card)
	_card_box = BoxContainer.new()
	_card_box.add_theme_constant_override("separation", 14)
	card.add_child(_card_box)
	var words: VBoxContainer = _hud._column(_card_box, 4)
	words.custom_minimum_size.x = 340.0
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = _hud._label(words, "", Tokens.TEXT_BUTTON, ToyBox.PAPER_INK, true)
	_records = Control.new()
	_records.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_records.custom_minimum_size = Vector2(300, 40)
	_records.draw.connect(_draw_records)
	words.add_child(_records)
	_time = _hud._label(words, "", Tokens.TEXT_CAPTION)
	var buttons: HBoxContainer = _hud._row(_card_box, 14)
	play_button = _hud._button(buttons, "Oyna", Vector2(220, 96), _play)
	_hud._make_primary(play_button)
	_hud._set_icon(play_button, &"play", 34)
	_pad_press(play_button, _play)
	close_button = _hud._button(buttons, "", Vector2(TOUCH, TOUCH), hide_card)
	close_button.theme_type_variation = &"Danger"
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.draw.connect(_draw_cross)
	_pad_press(close_button, hide_card)
	card.visible = false


func lay_out(upright: bool) -> void:
	_upright = upright
	_card_box.vertical = upright
	_hud._fit_safe_dialog(screen)
	_size_sheet()


func _size_sheet() -> void:
	var room: Vector2 = (screen.get_child(1) as Control).size
	_sheet.custom_minimum_size = (room - Vector2.ONE * 2.0 * (PANEL_MARGIN + 6.0)).max(Vector2(320, 320))
	_arrange()


func open() -> void:
	_selected = maxi(0, Game.LEVELS.find(Game.level_entry()))
	card.visible = false
	shown = -1
	_next = -1
	for i in Game.LEVELS.size():
		if not Game.level_record(Game.LEVELS[i].id).done:
			_next = i
			break
	_size_sheet()
	retranslate()
	_link_focus()
	_sheet.queue_redraw()


func first_button() -> Button:
	return village_button if _selected >= cards.size() else cards[_selected]


func retranslate() -> void:
	for i in cards.size():
		var entry: Dictionary = Game.LEVELS[i]
		cards[i].accessibility_name = Game.tr("%s • Yıldız: %d/3") % [Game.level_name(entry.id), Game.level_stars(entry.id)]
	village_button.accessibility_name = Game.tr(Game.HUB.name)
	close_button.accessibility_name = Game.tr("Kapat")
	if shown >= 0:
		_fill_card()
		_lay_card()
	_arrange.call_deferred()


## The paper card of a place; the village has no records.
func show_card(index: int) -> void:
	_hud._cancel_wait()
	_selected = index
	shown = index
	_fill_card()
	card.visible = true
	_lay_card()
	_link_focus()
	Anim.slide_in(card, Vector2(0, -50 if card.position.y < _sheet.size.y * 0.4 else 50), 0.2)
	_hud._focus_later.call_deferred(play_button)


func hide_card() -> void:
	if shown < 0:
		return
	_hud._cancel_wait()
	shown = -1
	card.visible = false
	_link_focus()
	_hud._focus_later.call_deferred(first_button())


func _fill_card() -> void:
	var village := shown >= cards.size()
	_records.visible = not village
	_time.visible = not village
	if village:
		_name.text = Game.tr(Game.HUB.name)
		return
	var entry: Dictionary = Game.LEVELS[shown]
	var record: Dictionary = Game.level_record(entry.id)
	var best: float = record.best_time
	_name.text = Game.level_name(entry.id)
	_time.text = Game.tr("En iyi süre: %s") % _hud.format_time_exact(best) if best > 0.0 \
			else Game.tr("Bitirildi, rekor yok" if record.done else "Henüz bitmedi")
	_records.queue_redraw()


## On the half of the map where the place is not.
func _lay_card() -> void:
	card.reset_size()
	var size := card.get_combined_minimum_size()
	size.x = minf(maxf(size.x, 640.0), _sheet.size.x - 2.0 * EDGE)
	card.size = size
	var low := first_button().position.y + first_button().size.y * 0.5 > _sheet.size.y * 0.55
	# On an upright screen it stays clear of the button that leads back.
	var floor_line := back_button.position.y - 8.0 if _upright else _sheet.size.y - EDGE
	card.position = Vector2((_sheet.size.x - card.size.x) * 0.5, EDGE if low else floor_line - card.size.y)


func _play() -> void:
	if shown < 0:
		return
	if shown >= cards.size():
		if Game.in_hub and Game.state != Game.State.TITLE:
			_hud.close_overlay()
			Game.set_paused(false)
		elif Game.state != Game.State.TITLE or not _hud._wait(play_button, &"wait_for_world", _play):
			_hud._go_to_village()
		return
	if not _hud._wait(play_button, &"wait_for_levels", _play):
		_hud._change_level(Game.LEVELS[shown].id, true)


## Left and up go back along the trail, right and down go on.
func _link_focus() -> void:
	var line: Array[Button] = [play_button, close_button]
	if shown < 0:
		line = cards.duplicate()
		line.append(village_button)
		line.append(back_button)
	for i in line.size():
		var button := line[i]
		var before := button.get_path_to(line[posmod(i - 1, line.size())])
		var after := button.get_path_to(line[(i + 1) % line.size()])
		button.focus_previous = before
		button.focus_neighbor_left = before
		button.focus_neighbor_top = before
		button.focus_next = after
		button.focus_neighbor_right = after
		button.focus_neighbor_bottom = after


func _side() -> float:
	var size := _sheet.size
	return clampf(minf(size.x * (0.25 if _upright else 0.16), size.y * 0.28), TOUCH, 196.0)


func _spot(index: int) -> Vector2:
	if index >= Game.LEVELS.size():
		return _sheet.size * Vector2(0.5, 0.49 if _upright else 0.5)
	var table := UPRIGHT if _upright else WIDE
	return _sheet.size * table[index % table.size()]


func _arrange() -> void:
	var side := _side()
	for i in cards.size() + 1:
		var button := village_button if i == cards.size() else cards[i]
		var wide := side * (1.3 if i == cards.size() else 1.0)
		button.size = Vector2(wide, wide)
		button.position = _spot(i) - button.size * 0.5
		button.pivot_offset = button.size * 0.5
	_heading.reset_size()
	_heading.position = Vector2(EDGE + 18.0, EDGE + 2.0)
	back_button.reset_size()
	back_button.position = Vector2(EDGE, _sheet.size.y - back_button.size.y - EDGE)
	_marker.visible = _next >= 0
	if _next >= 0:
		_marker.radius = side * 0.17
		_marker.home = _spot(_next) + Vector2(side * 0.36, -side * 0.3)
		_marker.position = _marker.home
		_marker.queue_redraw()
	if shown >= 0:
		_lay_card()
	_sheet.queue_redraw()


func _follow_press() -> void:
	if not is_instance_valid(screen) or not screen.visible:
		return
	for i in _scales.size():
		var button := village_button if i == cards.size() else cards[i]
		if not is_equal_approx(_scales[i], button.scale.x):
			_scales[i] = button.scale.x
			_sheet.queue_redraw()


# --- Drawing ---------------------------------------------------------------------------------------

func _draw_map() -> void:
	var mesh := FlatMesh.new()
	var size := _sheet.size
	var side := _side()
	var middle := size * 0.5
	mesh.add(FlatMesh.pill(Rect2(Vector2.ZERO, size), 22.0), Color("4f9fd6"))
	mesh.add(_blob(middle, size * Vector2(0.495, 0.49), 0.0), Color("8fcbe8"))
	mesh.add(_blob(middle, size * Vector2(0.475, 0.47), 0.0), Color("dff0b4"))
	mesh.add(_blob(middle, size * Vector2(0.46, 0.452), 0.0), Color("9ccd5c"))
	mesh.add(_blob(middle, size * Vector2(0.3, 0.27), 1.7), Color("a9d668"))
	for wave: Vector2 in [Vector2(0.05, 0.17), Vector2(0.93, 0.12), Vector2(0.95, 0.83), Vector2(0.06, 0.73), Vector2(0.9, 0.93)]:
		var at := size * wave
		var path := PackedVector2Array()
		for i in 9:
			path.append(at + Vector2(i * 5.0 - 20.0, sin(i * PI * 0.5) * 3.5))
		mesh.add(FlatMesh.stroke(path, 4.5), Color(1, 1, 1, 0.75))
	_draw_trail(mesh, side)
	for i in Game.LEVELS.size() + 1:
		_draw_place(mesh, i, side)
	# The paper tag under the heading.
	var tag := Rect2(_heading.position - Vector2(18, 2), _heading.size + Vector2(36, 8))
	mesh.add(FlatMesh.pill(Rect2(tag.position + Vector2(0, 4), tag.size), tag.size.y * 0.5), Color(Tokens.INK, 0.16))
	mesh.add(FlatMesh.pill(tag, tag.size.y * 0.5), Tokens.PAPER)
	mesh.draw(_sheet)


## A coast that waves a little.
func _blob(middle: Vector2, radii: Vector2, phase: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 72:
		var angle := TAU * i / 72.0
		var wave := 0.965 + 0.025 * sin(angle * 7.0 + phase) + 0.012 * sin(angle * 13.0 + 2.0 + phase)
		# A little squarer than an oval, as the sheet is.
		var out_to := Vector2(signf(cos(angle)) * pow(absf(cos(angle)), 0.8), signf(sin(angle)) * pow(absf(sin(angle)), 0.8))
		out.append(middle + out_to * radii * wave)
	return out


## Dots along a smooth way through the places, from the first to the last and home again.
func _draw_trail(mesh: FlatMesh, side: float) -> void:
	var count := Game.LEVELS.size()
	var left := 0.0
	for i in count:
		var p0 := _spot(posmod(i - 1, count))
		var p1 := _spot(i)
		var p2 := _spot((i + 1) % count)
		var p3 := _spot((i + 2) % count)
		var before := p1
		for k in range(1, 41):
			var at := p1.cubic_interpolate(p2, p0, p3, k / 40.0)
			left -= before.distance_to(at)
			before = at
			if left <= 0.0 and at.distance_to(p1) > side * 0.55 and at.distance_to(p2) > side * 0.55:
				left = 22.0
				mesh.add(FlatMesh.disc(at, 5.5, 10), Color("fff6d8"))


func _draw_place(mesh: FlatMesh, index: int, side: float) -> void:
	var village := index >= Game.LEVELS.size()
	var button := village_button if village else cards[index]
	var at := _spot(index)
	var wide := side * (1.3 if village else 1.0) * button.scale.x
	var id: String = Game.HUB.id if village else Game.LEVELS[index].id
	var record: Dictionary = Game.level_record(id)
	var grey: bool = not village and not Game.level_unlocked(id)
	mesh.add(FlatMesh.oval(at + Vector2(0, wide * 0.05), Vector2(0.49, 0.46) * wide, 40), Color(Tokens.INK, 0.14))
	mesh.add(FlatMesh.oval(at, Vector2(0.49, 0.46) * wide, 40), Color("ece5d0") if grey else Tokens.PAPER)
	Island.landmark(mesh, id, at - Vector2(0, wide * 0.015), wide * 0.92, grey)
	if village or not (record.done or record.stars > 0):
		return
	for i in 3:
		var star := at + Vector2((i - 1) * wide * 0.23, wide * (0.43 if i == 1 else 0.4))
		var points := PackedVector2Array()
		for k in 10:
			points.append(star + Vector2.from_angle(-PI * 0.5 + PI * k / 5.0) * wide * (0.125 if k % 2 == 0 else 0.066))
		var lit: bool = record.stars & (1 << i) != 0
		mesh.add(Transform2D(0.0, Vector2(0, 3)) * points, Color("b9751a") if lit else Icons.MUTED_SHADE)
		mesh.add(points, Tokens.GOLD if lit else Icons.MUTED_LIGHT)


## Stars and acorns of the place on the card.
func _draw_records() -> void:
	if shown < 0 or shown >= cards.size():
		return
	var record: Dictionary = Game.level_record(Game.LEVELS[shown].id)
	var middle := _records.size * 0.5
	for i in 3:
		Atlas.icon(_records, &"star" if record.stars & (1 << i) != 0 else &"star_off",
				middle + Vector2(-126 + i * 40, 0), 38.0)
		Atlas.icon(_records, &"acorn" if record.treasures & (1 << i) != 0 else &"acorn_off",
				middle + Vector2(46 + i * 40, 0), 36.0)


func _draw_cross() -> void:
	var mesh := FlatMesh.new()
	var middle := close_button.size * 0.5 - Vector2(0, Tokens.THICKNESS * 0.5)
	for turn: float in [1.0, -1.0]:
		var arm := Vector2(15, 15 * turn)
		mesh.add(FlatMesh.stroke(PackedVector2Array([middle - arm, middle + arm]), 10.0), Color.WHITE)
	mesh.draw(close_button)


## The paw that shows the next place; it bobs.
class Marker extends Node2D:
	var home := Vector2.ZERO
	var radius := 30.0
	var _time := 0.0

	func _draw() -> void:
		var mesh := FlatMesh.new()
		mesh.add(FlatMesh.disc(Vector2(0, 5), radius, 28), Color(Tokens.INK, 0.25))
		mesh.add(FlatMesh.disc(Vector2.ZERO, radius, 28), Tokens.CORAL)
		var unit := radius * 1.25
		mesh.add(FlatMesh.oval(Vector2(0, 0.2) * unit, Vector2(0.28, 0.22) * unit, 20), Color.WHITE)
		for toe: Vector2 in [Vector2(-0.34, -0.06), Vector2(-0.13, -0.29), Vector2(0.13, -0.29), Vector2(0.34, -0.06)]:
			mesh.add(FlatMesh.disc(toe * unit, 0.11 * unit, 14), Color.WHITE)
		mesh.draw(self)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		position = home if Motion.reduced() else home + Vector2(0, -absf(sin(_time * 3.2)) * radius * 0.35)
