extends CanvasLayer
## Base of the small screen parts beside the HUD: lies in the same safe area, with the same theme,
## and presses its buttons with any finger while others steer (as in assist.gd).

const DRAG_LIMIT := 40.0  ## a finger that moves further turns the camera and presses nothing

var hud: CanvasLayer
var root: Control
var buttons: Array[Button] = []

var _finger := -1
var _finger_from := Vector2.ZERO
var _held: Button


## Call before adding to the tree, after the HUD was added.
func setup(the_hud: CanvasLayer) -> void:
	hud = the_hud


func _ready() -> void:
	layer = 9  # under every menu of the HUD
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = hud.root.theme
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	get_viewport().size_changed.connect(_fit, CONNECT_DEFERRED)
	Native.safe_area_changed.connect(_fit, CONNECT_DEFERRED)
	Game.settings_changed.connect(_fit, CONNECT_DEFERRED)
	_build()
	_fit.call_deferred()


func _build() -> void:
	pass


func _fit() -> void:
	root.scale = hud.root.scale
	root.position = hud.root.position
	root.size = hud.root.size
	_lay_out()


func _lay_out() -> void:
	pass


## The room at the lower edge between the stick and the round buttons.
func free_span() -> Vector2:
	return hud.touch.free_span()


func _button(parent: Node, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.pressed.connect(pressed)
	parent.add_child(button)
	buttons.append(button)
	return button


func _label(parent: Node, font_size: int, color := Color.WHITE, display := false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", maxi(font_size, 25))
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)
	if display:
		label.theme_type_variation = &"Display"
	parent.add_child(label)
	return label


func _input(event: InputEvent) -> void:
	if not Game.is_playing():
		_finger = -1
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_held = _at(event.position)
			if _held != null:
				_finger = event.index
				_finger_from = event.position
				get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			_finger = -1
			get_viewport().set_input_as_handled()
			if not event.canceled and event.position.distance_to(_finger_from) < DRAG_LIMIT and _held.is_visible_in_tree():
				_held.pressed.emit()
	elif event is InputEventScreenDrag and event.index == _finger:
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _at(event.position) != null:
		get_viewport().set_input_as_handled()
		_at(event.position).pressed.emit()


func _at(point: Vector2) -> Button:
	for button in buttons:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			return button
	return null
