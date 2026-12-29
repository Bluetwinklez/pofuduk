extends Control
## Help after several falls in a row: a button for one shield heart or for the next checkpoint, and
## the blue heart while the shield is held. The rules are in game.gd ("Fall assist").
## The buttons of play are pressed with any finger, so this one reads the touches itself.

const ToyBox := preload("res://scripts/ui/toy_box.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const SHOW_SECONDS := 12.0
const WIDTH := 372.0
const DRAG_LIMIT := 40.0  ## a finger that moves further turns the camera and presses nothing
const TEXTS := {
	"shield": ["Kalkan al", "Bir kalbini korur"],
	"skip": ["Sonraki noktaya geç", "Bu turda altın madalya yok"],
}

var button: Button
var note: Label
var offer_box: VBoxContainer
var shield_view: ShieldIcon

var _left := 0.0
var _finger := -1
var _finger_from := Vector2.ZERO


class ShieldIcon extends Control:
	func _draw() -> void:
		var points := PackedVector2Array()
		for step in 32:
			var t := TAU * step / 32.0
			var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
			points.append(size * 0.5 + Vector2(16.0 * pow(sin(t), 3.0), y) * 1.05)
		var mesh := FlatMesh.new()
		mesh.add(Transform2D(0.0, Vector2(0, 3)) * points, Color(Tokens.INK, 0.3))
		mesh.add(points, Color("55b0e8"))
		mesh.draw(self)


## `side` and `top`: room at the edges, see hud.gd.
func setup(side: float, top: float) -> void:
	name = "Assist"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	offer_box = VBoxContainer.new()
	offer_box.mouse_filter = MOUSE_FILTER_IGNORE
	offer_box.add_theme_constant_override("separation", 2)
	add_child(offer_box)
	# Under the pause button, above the round buttons.
	offer_box.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	offer_box.offset_left = -side - WIDTH
	offer_box.offset_right = -side
	offer_box.offset_top = top + 180.0
	button = Button.new()
	button.custom_minimum_size = Vector2(WIDTH, 80)
	button.focus_mode = FOCUS_NONE
	button.mouse_filter = MOUSE_FILTER_IGNORE
	button.pressed.connect(_accept)
	offer_box.add_child(button)
	note = Label.new()
	note.mouse_filter = MOUSE_FILTER_IGNORE
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", Tokens.TEXT_CAPTION)
	note.add_theme_color_override("font_color", Tokens.INK)
	note.add_theme_constant_override("outline_size", 0)
	var chip := ToyBox.plate(Tokens.PAPER, 22)
	chip.shadow = true
	note.add_theme_stylebox_override("normal", chip)
	note.size_flags_horizontal = SIZE_SHRINK_CENTER
	offer_box.add_child(note)
	shield_view = ShieldIcon.new()
	shield_view.mouse_filter = MOUSE_FILTER_IGNORE
	shield_view.position = Vector2(side + 134.0, top + 59.0)
	shield_view.size = Vector2(40, 40)
	add_child(shield_view)
	Game.assist_changed.connect(_on_assist_changed)
	Game.state_changed.connect(func(_state: int) -> void: _refresh())
	Game.settings_changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	if _left > 0.0 and Game.is_playing():
		_left -= delta
		if _left <= 0.0:
			_refresh()


func _on_assist_changed() -> void:
	_left = SHOW_SECONDS if Game.assist_offer() != "" else 0.0
	_refresh()


func _refresh() -> void:
	var offer: String = Game.assist_offer()
	offer_box.visible = _left > 0.0 and offer != "" and Game.is_playing()
	shield_view.visible = Game.shield and Game.is_playing()
	if not offer_box.visible:
		_finger = -1
		return
	var pad := "  (Y)" if not Input.get_connected_joypads().is_empty() else ""
	button.text = tr(TEXTS[offer][0]) + pad
	note.text = TEXTS[offer][1]


func _accept() -> void:
	if offer_box.visible:
		Sfx.play(&"click")
		Game.accept_assist()


func _input(event: InputEvent) -> void:
	if not offer_box.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0 and _hit(event.position):
			_finger = event.index
			_finger_from = event.position
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			_finger = -1
			get_viewport().set_input_as_handled()
			if not event.canceled and event.position.distance_to(_finger_from) < DRAG_LIMIT:
				button.pressed.emit()
	elif event is InputEventScreenDrag and event.index == _finger:
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _hit(event.position):
		get_viewport().set_input_as_handled()
		button.pressed.emit()
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y and event.pressed:
		get_viewport().set_input_as_handled()
		button.pressed.emit()


func _hit(point: Vector2) -> bool:
	return button.get_global_rect().has_point(point)
