extends Control
## The preview has its own world. The scrolling inventory contains only controls.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const ModelFace := preload("res://scripts/model_face.gd")
const Motion := preload("res://scripts/motion.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const SegmentBar := preload("res://scripts/ui/segment_bar.gd")
const FocusLook := preload("res://scripts/ui/focus_look.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")
const ExtraView := preload("res://scripts/ui/wardrobe_extras.gd")
const WearTrail := preload("res://scripts/things/wear_trail.gd")

const ATLAS_PATH := "res://textures/wear_icons.png"
const ATLAS_COLUMNS := 9
const TILE := 96
const CELL := 132
## Taller than wide: a name in two lines and the price below it, at 13 points.
const CELL_HIGH := 156
const GAP := 12
const EDGE := 8
const GUTTER := 24
const DRAG_DISTANCE := 14.0
## Cells made per frame ahead of the first opening, and the frames to let the screen behind settle.
const WARM_CELLS := 3
const WARM_AFTER := 20
const TAB_NAMES: Array[String] = ["Baş", "Yüz", "Boyun", "Sırt"]

var slot: String = "head"
var tabs: Array[Button] = []
var cells: Array[Button] = []
var scroll: ScrollContainer
var grid: GridContainer
var back_button: Button
var clear_button: Button
var extras_button: Button
var extras: ExtraView

var _entries: Array[Dictionary] = []
## Slot -> its cells, made once and only shown or hidden afterwards.
var _pages: Dictionary = {}
var _warm_wait: int = WARM_AFTER
## Selected or not -> the cell's plate and focus ring, shared by all cells.
var _looks: Dictionary = {}
var _bar: SegmentBar
var _atlas: Texture2D
var _preview: SubViewportContainer
var _world: SubViewport
var _camera: Camera3D
var _turntable: Node3D
var _animal: ModelFace
var _trail: WearTrail
var _trail_phase := 0.0
var _frame: Panel
var _pointer: int = -2  # -2 idle, -1 mouse, or a touch index
var _down: Vector2
var _start_scroll: int
var _dragged: bool
var _down_cell: Button


func build(hud: CanvasLayer) -> void:
	name = "Wardrobe"
	if ResourceLoader.exists(ATLAS_PATH, "Texture2D"):
		_atlas = load(ATLAS_PATH) as Texture2D
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.18, 0.70)
	hud._full(shade, self)
	hud._edge_to_edge.append(shade)  # the dimmer reaches past the notch
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", ToyBox.card(30, 10))
	add_child(_frame)
	_build_preview()

	_bar = SegmentBar.new(self, &"ChoiceOn", &"Choice")
	_bar.box.columns = Game.WEAR_SLOTS.size()
	for i: int in Game.WEAR_SLOTS.size():
		var tab: Button = hud._button(_bar.box, TAB_NAMES[i], Vector2(84, 70), turn_to.bind(Game.WEAR_SLOTS[i]))
		tab.clip_text = true
		SegmentBar.strip(tab)
		tabs.append(tab)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	scroll.scroll_vertical_custom_step = CELL_HIGH + GAP
	var padding := StyleBoxEmpty.new()
	padding.set_content_margin_all(EDGE)
	scroll.add_theme_stylebox_override("panel", padding)
	add_child(scroll)

	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	scroll.add_child(grid)

	back_button = hud._button(self, "Geri", Vector2(154, 72), hud.close_overlay)
	hud._set_icon(back_button, &"back", 32)
	clear_button = hud._button(self, "Hepsini çıkar", Vector2(315, 72), Game.clear_wear)
	clear_button.resized.connect(func() -> void: clear_button.position.x = size.x - 60.0 - clear_button.size.x)
	extras_button = hud._button(self, "Ekstralar", Vector2(166, 72), _toggle_extras)
	extras_button.add_theme_font_size_override("font_size", 28)
	extras = ExtraView.new()
	add_child(extras)
	extras.build(hud, extras_button, back_button)
	visibility_changed.connect(_visibility_changed)


func _build_preview() -> void:
	_preview = SubViewportContainer.new()
	_preview.stretch = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.focus_mode = Control.FOCUS_NONE
	_frame.add_child(_preview)
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_world = SubViewport.new()
	_world.own_world_3d = true
	_world.transparent_bg = true
	_world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_preview.add_child(_world)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0, 0.88, -3.3)
	_world.add_child(_camera)
	_camera.look_at_from_position(_camera.position, Vector3(0, 0.78, 0))
	_camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-26, 150, 0)
	light.light_energy = 1.35
	_world.add_child(light)
	var fill := WorldEnvironment.new()
	fill.environment = Environment.new()
	fill.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fill.environment.ambient_light_color = Color(0.86, 0.91, 1.0)
	fill.environment.ambient_light_energy = 0.65
	_world.add_child(fill)
	_turntable = Node3D.new()
	_turntable.rotation.y = 0.25
	_world.add_child(_turntable)
	_trail = WearTrail.new()
	_world.add_child(_trail)


func lay_out(room: Vector2) -> void:
	const SIDE := 60.0
	var available: float = room.x - 2.0 * SIDE
	var preview_width: float = clampf(available * 0.37, 160.0, maxf(available - 348.0, 160.0))
	var space: float = available - preview_width - 20.0
	var across: int = maxi(1, floori((space - 2 * EDGE - GUTTER + GAP) / (CELL + GAP)))
	# The preview takes what is left over from whole cells: no empty strip beside the grid.
	var grid_width: float = minf(space, across * (CELL + GAP) - GAP + 2 * EDGE + GUTTER)
	preview_width = available - 20.0 - grid_width
	var right: float = SIDE + preview_width + 20.0
	_bar.box.position = Vector2(right, 24)
	_bar.box.size = Vector2(grid_width, 70)
	grid.columns = across
	var rows: int = maxi(1, floori((room.y - 220.0 - 2 * EDGE + GAP) / (CELL_HIGH + GAP)))
	scroll.position = Vector2(right, 108)
	scroll.size = Vector2(grid_width, rows * (CELL_HIGH + GAP) - GAP + 2 * EDGE)
	extras.position = Vector2(right, 24)
	extras.size = Vector2(grid_width, room.y - 132.0)
	_frame.position = Vector2(SIDE, 108)
	_frame.size = Vector2(preview_width, room.y - 218.0)
	_camera.size = maxf(2.05, 1.6 * _frame.size.y / preview_width)
	back_button.position = Vector2(SIDE, room.y - 96.0)
	extras_button.position = back_button.position + Vector2(back_button.size.x + 12.0, 0)
	# Held by its right edge: a longer translation grows to the left, never into the notch.
	clear_button.position = Vector2(room.x - SIDE - clear_button.size.x, room.y - 96.0)
	_link_focus()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused in cells:
		_keep_focus_visible.call_deferred()


func _keep_focus_visible() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused in cells:
		scroll.ensure_control_visible(focused)


func open() -> void:
	_show_extras(false)
	turn_to("head")
	refresh_preview()
	Anim.slide_in(_frame, Vector2(-28, 0))


func _toggle_extras() -> void:
	_show_extras(not extras.visible)
	extras_button.grab_focus()


func _show_extras(shown: bool) -> void:
	_pointer = -2
	_down_cell = null
	_bar.box.visible = not shown
	scroll.visible = not shown
	clear_button.visible = not shown
	extras_button.text = "Kıyafetler" if shown else "Ekstralar"
	if shown:
		extras.open()
	else:
		extras.hide()
		_link_focus()


func turn_to(next_slot: String) -> void:
	if next_slot not in Game.WEAR_SLOTS:
		return
	_pointer = -2
	_down_cell = null
	slot = next_slot
	# The back page starts from behind (with Reduce motion the turntable stands still).
	_turntable.rotation.y = PI - 0.5 if slot == "back" else 0.25
	_bar.choose(Game.WEAR_SLOTS.find(slot))
	_entries = Game.wear_list(slot)
	_fill(slot, _entries.size())
	if cells != _pages[slot]:
		for cell: Button in cells:
			cell.hide()
		cells.assign(_pages[slot])
		for cell: Button in cells:
			cell.show()
	scroll.set_deferred("scroll_vertical", 0)
	_link_focus()
	refresh()
	Anim.slide_in(grid, Vector2.ZERO)
	_show_worn()


## Makes the page's cells (hidden) until it has `count` of them.
func _fill(page_slot: String, count: int) -> void:
	var page: Array = _pages.get_or_add(page_slot, [])
	var entries: Array[Dictionary] = Game.wear_list(page_slot)
	for i: int in range(page.size(), mini(count, entries.size())):
		var entry: Dictionary = entries[i]
		var id: String = entry.id
		var cell := Button.new()
		cell.name = "None" if id.is_empty() else id
		cell.visible = false
		cell.custom_minimum_size = Vector2(CELL, CELL_HIGH)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.focus_mode = Control.FOCUS_ALL
		cell.pressed.connect(_choose.bind(id))
		cell.draw.connect(_draw_mark.bind(cell))
		grid.add_child(cell)
		page.append(cell)
		var label := Label.new()
		label.name = "Caption"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.add_theme_font_size_override("font_size", 25)
		label.add_theme_constant_override("line_spacing", -7)
		label.add_theme_constant_override("outline_size", 0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(label)
		label.position = Vector2(3, 5)
		label.size = Vector2(CELL - 6, CELL_HIGH - 20)
		_add_icon(cell, label, entry)


func _draw_mark(cell: Button) -> void:
	if cell.get_meta(&"selected", false):
		Atlas.icon(cell, &"check", Vector2(CELL - 19, 18), 23)


## A few cells a frame until every page is there, so that opening does not hitch.
func _warm() -> void:
	if _warm_wait > 0:
		_warm_wait -= 1
		return
	for page_slot: String in Game.WEAR_SLOTS:
		var made: int = _pages.get(page_slot, []).size()
		if made < Game.wear_list(page_slot).size():
			_fill(page_slot, made + WARM_CELLS)
			return
	_warm_wait = -1
	# The preview's first picture compiles its shaders and uploads the outfit: draw it once now.
	# Without a display nothing is ever drawn, and the wait below would not end.
	if not is_visible_in_tree() and DisplayServer.get_name() != "headless":
		_animal = PlayerModel.build(Game.character_id(), Game.worn(), "", false, true, Game.has_coat(Game.character_id())) as ModelFace
		_turntable.add_child(_animal)
		_world.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		_world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		if not is_visible_in_tree() and is_instance_valid(_animal):
			_animal.free()
			_animal = null


## The cell of what is worn on this page ("Yok" when nothing is).
func worn_cell() -> Button:
	var cell: Button = cell_for(Game.wear_id(slot))
	return cell if cell != null else cells[0]


## A worn piece far down a long page is on screen as soon as the page is.
func _show_worn() -> void:
	var cell: Button = worn_cell()
	await get_tree().process_frame  # the grid has no places before it is sorted
	if is_instance_valid(cell) and cell.is_inside_tree() and cell != cells[0]:
		scroll.ensure_control_visible(cell)


func _add_icon(cell: Button, label: Label, entry: Dictionary) -> void:
	if _atlas == null or entry.id == "":
		return
	var index: int = Game.WEAR.find(entry)
	var icon := AtlasTexture.new()
	icon.atlas = _atlas
	icon.filter_clip = true
	icon.region = Rect2((index % ATLAS_COLUMNS) * TILE, floori(float(index) / ATLAS_COLUMNS) * TILE, TILE, TILE)
	var image := TextureRect.new()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture = icon
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cell.add_child(image)
	_place_caption(cell, false)


## Icon above, caption below. A price or lock takes a third line: the icon makes room. The text
## keeps the size that is still readable on a small phone.
func _place_caption(cell: Button, priced: bool) -> void:
	if cell.get_child_count() < 2:
		return
	var label: Label = cell.get_node("Caption")
	var image: TextureRect = cell.get_child(1)
	label.position.x = -4  # the longest single names reach into the gap beside the cell
	label.size.x = CELL + 8
	image.position = Vector2(32, 4) if priced else Vector2(32, 6)
	image.size = Vector2(68, 40 if priced else 62)
	label.position.y = 45 if priced else 72
	label.size.y = 107 if priced else 78


func cell_for(id: String) -> Button:
	for i: int in _entries.size():
		if _entries[i].id == id:
			return cells[i]
	return null


func refresh() -> void:
	extras.refresh()
	var worn: String = Game.wear_id(slot)
	for i: int in cells.size():
		var cell: Button = cells[i]
		var entry: Dictionary = _entries[i]
		var id: String = entry.id
		var selected: bool = worn == id
		var label: Label = cell.get_node("Caption")
		var title: String = Game.tr(entry.name)
		var status: String = ""
		if not Game.owns_wear(slot, id):
			status = Game.tr("Kilitli") if entry.get("earned", false) else Game.tr("%d altın") % int(entry.price)
		cell.tooltip_text = title if status.is_empty() else title + "\n" + status
		cell.accessibility_name = Game.tr("%s • Üzerinde") % cell.tooltip_text if selected else cell.tooltip_text
		label.text = cell.tooltip_text if _atlas != null and not id.is_empty() else title
		_fit_words(label)
		_place_caption(cell, not status.is_empty())
		if cell.has_meta(&"selected") and cell.get_meta(&"selected") == selected:
			continue
		cell.set_meta(&"selected", selected)
		cell.queue_redraw()
		var look: Array = _look(selected)
		for style: String in ["normal", "hover", "pressed"]:
			cell.add_theme_stylebox_override(style, look[0])
		label.add_theme_color_override("font_color", ToyBox.PAPER_INK if selected else Color.WHITE)
		cell.add_theme_stylebox_override("focus", look[1])


## No word is broken in two: a very long one gets a little smaller.
func _fit_words(label: Label) -> void:
	var size := 25
	for word: String in label.text.split(" "):
		for part: String in word.split("\n"):
			while size > 21 and label.get_theme_font("font").get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > CELL + 8:
				size -= 1
	label.add_theme_font_size_override("font_size", size)


func _look(selected: bool) -> Array:
	if not _looks.has(selected):
		var color: Color = ToyBox.YELLOW if selected else ToyBox.BLUE
		_looks[selected] = [ToyBox.key(color, 8.0, 0.0, 4.0), FocusLook.make(26)]
	return _looks[selected]


func refresh_preview() -> void:
	if not is_visible_in_tree():
		return
	if is_instance_valid(_animal):
		_animal.free()
	_animal = PlayerModel.build(Game.character_id(), Game.worn(), "", false, true, Game.has_coat(Game.character_id())) as ModelFace
	_turntable.add_child(_animal)


func _choose(id: String) -> void:
	var cell: Button = cell_for(id)
	if cell == null:
		return
	Sfx.play(&"click")
	if Game.owns_wear(slot, id):
		Game.set_wear(slot, id)
	elif not Game.buy_wear(slot, id):
		Anim.shake(cell)
		return
	if is_instance_valid(_animal):
		_animal.set_mood(&"happy", 1.4)


func _visibility_changed() -> void:
	if is_visible_in_tree():
		return
	_pointer = -2
	_down_cell = null
	_trail.clear()
	if is_instance_valid(_animal):
		_animal.free()
		_animal = null


func _process(delta: float) -> void:
	if _warm_wait >= 0:
		_warm()
	if is_visible_in_tree() and not Motion.reduced():
		_turntable.rotate_y(delta * 0.65)
		_trail_phase = fposmod(_trail_phase + delta * 2.8, TAU)
		var point := Vector3(sin(_trail_phase) * 0.60, 0.18 + absf(cos(_trail_phase)) * 0.52, -0.55)
		_trail.sample(delta, point, true)


func _link_focus() -> void:
	if cells.is_empty() or extras.visible:
		return
	var order: Array[Button] = []
	order.append_array(tabs)
	order.append_array(cells)
	order.append_array([clear_button, extras_button, back_button])
	for i: int in order.size():
		var button: Button = order[i]
		button.focus_next = button.get_path_to(order[posmod(i + 1, order.size())])
		button.focus_previous = button.get_path_to(order[posmod(i - 1, order.size())])
	for i: int in tabs.size():
		var tab: Button = tabs[i]
		tab.focus_neighbor_left = tab.get_path_to(tabs[maxi(i - 1, 0)])
		tab.focus_neighbor_right = tab.get_path_to(tabs[mini(i + 1, tabs.size() - 1)])
		tab.focus_neighbor_bottom = tab.get_path_to(cells[mini(i, mini(grid.columns, cells.size()) - 1)])
		tab.focus_neighbor_top = tab.get_path_to(tab)
	for i: int in cells.size():
		var cell: Button = cells[i]
		var col: int = i % grid.columns
		var left: Button = cells[i - 1] if col > 0 else cell
		var right: Button = cells[i + 1] if col + 1 < grid.columns and i + 1 < cells.size() else cell
		var up: Button = cells[i - grid.columns] if i >= grid.columns else tabs[mini(col, tabs.size() - 1)]
		var down: Button = cells[mini(i + grid.columns, cells.size() - 1)] if i - col + grid.columns < cells.size() else clear_button
		cell.focus_neighbor_left = cell.get_path_to(left)
		cell.focus_neighbor_right = cell.get_path_to(right)
		cell.focus_neighbor_top = cell.get_path_to(up)
		cell.focus_neighbor_bottom = cell.get_path_to(down)
	clear_button.focus_neighbor_top = clear_button.get_path_to(cells[-1])
	clear_button.focus_neighbor_left = clear_button.get_path_to(extras_button)
	extras_button.focus_neighbor_left = extras_button.get_path_to(back_button)
	extras_button.focus_neighbor_right = extras_button.get_path_to(clear_button)
	extras_button.focus_neighbor_top = extras_button.get_path_to(cells[0])
	extras_button.focus_neighbor_bottom = extras_button.get_path_to(extras_button)
	back_button.focus_neighbor_top = back_button.get_path_to(cells[0])
	back_button.focus_neighbor_right = back_button.get_path_to(extras_button)


## Catch the original pointer events before the buttons or synthesized mouse/touch see them.
## Mouse wheel and the vertical scrollbar are still handled by the scroll container.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse:
			var point: Vector2 = event.get("position")
			if _pointer != -2 or _cell_rect().has_point(point):
				get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.canceled and event.index == _pointer:
			_pointer = -2
			_down_cell = null
			get_viewport().set_input_as_handled()
		else:
			_pointer_button(event.index, event.position, event.pressed)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_button(-1, event.position, event.pressed)
	elif event is InputEventScreenDrag and event.index == _pointer:
		_pointer_move(event.position)
	elif event is InputEventMouseMotion and _pointer == -1:
		_pointer_move(event.position)


func _cell_rect() -> Rect2:
	var rect: Rect2 = _active_scroll().get_global_rect()
	rect.size.x -= GUTTER * get_global_transform_with_canvas().get_scale().x
	return rect


func _active_scroll() -> ScrollContainer:
	return extras if extras.visible else scroll


func _pointer_button(index: int, point: Vector2, pressed: bool) -> void:
	if pressed:
		if _pointer != -2 or not _cell_rect().has_point(point):
			return
		_pointer = index
		_down = point
		_start_scroll = _active_scroll().scroll_vertical
		_dragged = false
		_down_cell = _at(point)
	elif index == _pointer:
		_pointer_move(point)
		var cell: Button = _down_cell
		_pointer = -2
		_down_cell = null
		if not _dragged and is_instance_valid(cell) and not cell.disabled and _at(point) == cell:
			cell.grab_focus()
			cell.pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()


func _pointer_move(point: Vector2) -> void:
	var shift: Vector2 = (point - _down) / get_global_transform_with_canvas().get_scale()
	_dragged = _dragged or shift.length() >= DRAG_DISTANCE
	if _dragged:
		_active_scroll().scroll_vertical = _start_scroll - roundi(shift.y)
	get_viewport().set_input_as_handled()


func _at(point: Vector2) -> Button:
	if _cell_rect().has_point(point):
		var shown: Array[Button] = extras.buttons if extras.visible else cells
		for cell: Button in shown:
			if cell.get_global_rect().has_point(point):
				return cell
	return null
