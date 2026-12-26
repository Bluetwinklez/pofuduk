extends Control
## On-screen controls: floating movement stick (left half), three round buttons (bottom right),
## camera drag (rest of the right half). The setting "left_handed" swaps the sides, "button_size"
## scales the three buttons. Multi-touch by touch index; a finger keeps one role from touch down
## to touch up. The mouse arrives here too (emulated as touch).

const MARGIN := 24.0
## Room left and right for phone notches and rounded corners.
const SIDE := 60.0
const TOP_BAR := 110.0
## Share of the width where a touch grabs the stick.
const STICK_AREA := 0.5
const STICK_RADIUS := 90.0
const KNOB_RADIUS := 40.0
const DEAD_ZONE := 0.12
## Extra reach around a button for touching it, and for staying on it.
const PRESS_SLOP := 8.0
const HOLD_SLOP := 28.0
## Setting "button_size" -> scale of the buttons and of the room between them.
const SIZES: Array[float] = [0.82, 1.0, 1.2]
const MIN_FONT := 21
const PRESSED_SCALE := 0.92

enum Role { NONE, STICK, BUTTON, CAMERA, PAUSE }

## Set by the HUD: taps on it pause and never reach the camera.
var pause_button: BaseButton

var buttons: Dictionary = {}  # action -> RoundButton
var stick_base: Control
var stick_knob: Control

## touch index -> {role, action, last}
var _fingers: Dictionary = {}
## actions this node is currently pressing (never release what the keyboard holds)
var _pressed: Dictionary = {}
var _stick_origin := Vector2.ZERO


class Disc extends Control:
	var fill := Color(1, 1, 1, 0.2)
	var rim := Color(1, 1, 1, 0.6)
	## Dark crescent along the lower edge, as on the menu buttons. 0 = none.
	var underside := 0.0

	func _draw() -> void:
		var r := size.x * 0.5
		draw_circle(size * 0.5, r, fill, true, -1.0, true)
		if underside > 0.0:
			var points := PackedVector2Array()
			for i in 25:
				points.append(size * 0.5 + Vector2.RIGHT.rotated(PI * i / 24.0) * (r - 2.0))
			for i in range(23, 0, -1):
				var angle := PI * i / 24.0
				points.append(size * 0.5 + Vector2.RIGHT.rotated(angle) * (r - 2.0) + Vector2.UP * sin(angle) * r * underside)
			draw_colored_polygon(points, Color(0.05, 0.08, 0.2, 0.35))
		draw_circle(size * 0.5, r - 2.0, rim, false, 4.0, true)


class RoundButton extends Disc:
	var color := Color.WHITE
	var down := false
	## Diameter and text size at the normal button size.
	var base := 100.0
	var base_font := 28
	var label: Label
	var _spring: Tween

	func set_down(value: bool) -> void:
		var changed := down != value
		down = value
		fill = Color(color, 0.95) if down else Color(color, 0.62)
		rim = Color(1, 1, 1, 1.0 if down else 0.75)
		underside = 0.06 if down else 0.15
		pivot_offset = size * 0.5
		if changed and is_inside_tree():
			if _spring:
				_spring.kill()
			_spring = create_tween()
			if down:
				_spring.tween_property(self, "scale", Vector2.ONE * PRESSED_SCALE, 0.05)
			else:
				_spring.tween_property(self, "scale", Vector2.ONE, 0.22) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func resize_to(factor: float) -> void:
		size = Vector2.ONE * base * factor
		pivot_offset = size * 0.5
		label.add_theme_font_size_override("font_size", maxi(roundi(base_font * factor), MIN_FONT))
		queue_redraw()


func _ready() -> void:
	name = "TouchControls"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_button(&"jump", "Zıpla", 148.0, Color("3fbf5f"), 34)
	_add_button(&"attack", "Vur", 116.0, Color("f0643c"), 28)
	_add_button(&"roll", "Yuvarlan", 116.0, Color("4a90e2"), 23)
	stick_base = _disc(STICK_RADIUS * 2.0)
	stick_knob = _disc(KNOB_RADIUS * 2.0)
	stick_knob.fill = Color(1, 1, 1, 0.75)
	resized.connect(_layout)
	Game.state_changed.connect(_on_state_changed)
	Game.settings_changed.connect(_layout)
	_layout()
	visible = Game.is_playing()


func _disc(diameter: float) -> Disc:
	var disc := Disc.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.size = Vector2(diameter, diameter)
	add_child(disc)
	return disc


func _add_button(action: StringName, text: String, diameter: float, color: Color, font_size: int) -> void:
	var button := RoundButton.new()
	button.name = String(action)
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.size = Vector2(diameter, diameter)
	button.color = color
	button.base = diameter
	button.base_font = font_size
	add_child(button)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("outline_size", 8)
	button.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.label = label
	button.set_down(false)
	buttons[action] = button


func left_handed() -> bool:
	return bool(Game.setting("left_handed"))


func _layout() -> void:
	var k: float = SIZES[clampi(int(Game.setting("button_size")), 0, SIZES.size() - 1)]
	for button: RoundButton in buttons.values():
		button.resize_to(k)
	var jump_center := size - Vector2(SIDE + 74.0 * k, MARGIN + 74.0 * k)
	_center_on(buttons[&"jump"], _side(jump_center))
	_center_on(buttons[&"attack"], _side(jump_center + Vector2(-158.0, 14.0) * k))
	_center_on(buttons[&"roll"], _side(jump_center + Vector2(-62.0, -150.0) * k))
	if _finger_with(Role.STICK) < 0:
		_show_idle_stick()


## A point of the right-handed layout, mirrored for the left-handed one.
func _side(point: Vector2) -> Vector2:
	return Vector2(size.x - point.x, point.y) if left_handed() else point


## Left and right end of the room between the resting stick and the buttons.
func free_span() -> Vector2:
	var stick := SIDE + 130.0 + STICK_RADIUS
	var attack: Control = buttons[&"attack"]
	if left_handed():
		return Vector2(attack.position.x + attack.size.x, size.x - stick)
	return Vector2(stick, attack.position.x)


## Puts the middle of a control on a point.
func _center_on(control: Control, center: Vector2) -> void:
	control.position = center - control.size * 0.5


func _show_idle_stick() -> void:
	var rest := _side(Vector2(SIDE + 130.0, size.y - MARGIN - 130.0))
	_center_on(stick_base, rest)
	_center_on(stick_knob, rest)
	stick_base.modulate.a = 0.35
	stick_knob.modulate.a = 0.25


func _input(event: InputEvent) -> void:
	if not Game.is_playing():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index, event.position, event.canceled)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


func _exit_tree() -> void:
	release_all()


func _on_state_changed(state: int) -> void:
	release_all()
	visible = state == Game.State.PLAYING


func release_all() -> void:
	for action: StringName in _pressed.keys():
		_release(action)
	_fingers.clear()
	for button: RoundButton in buttons.values():
		button.set_down(false)
	if stick_base:
		_show_idle_stick()


func _to_local_point(screen: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * screen


func _finger_with(role: Role) -> int:
	for index: int in _fingers:
		if _fingers[index].role == role:
			return index
	return -1


func _on_button(button: Control, point: Vector2, slop: float) -> bool:
	return point.distance_to(button.position + button.size * 0.5) <= button.size.x * 0.5 + slop


func _touch_down(index: int, screen: Vector2) -> void:
	if _fingers.has(index):
		_touch_up(index, screen, true)
	var point := _to_local_point(screen)
	var finger := {"role": Role.NONE, "action": &"", "last": screen}
	_fingers[index] = finger
	if pause_button and pause_button.is_visible_in_tree() \
			and pause_button.get_global_rect().grow(10.0).has_point(screen):
		finger.role = Role.PAUSE
		return
	for action: StringName in buttons:
		if _on_button(buttons[action], point, PRESS_SLOP):
			finger.role = Role.BUTTON
			finger.action = action
			buttons[action].set_down(true)
			_press(action, 1.0)
			return
	if _side(point).x < size.x * STICK_AREA:
		if point.y > TOP_BAR and _finger_with(Role.STICK) < 0:
			finger.role = Role.STICK
			_stick_origin = point
			_center_on(stick_base, point)
			_center_on(stick_knob, point)
			stick_base.modulate.a = 1.0
			stick_knob.modulate.a = 1.0
	else:
		finger.role = Role.CAMERA


func _touch_move(index: int, screen: Vector2) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	var delta: Vector2 = screen - finger.last
	finger.last = screen
	match finger.role:
		Role.STICK:
			_move_stick(_to_local_point(screen))
		Role.CAMERA:
			if delta != Vector2.ZERO:
				Game.look_input.emit(delta)
		Role.BUTTON:
			var action: StringName = finger.action
			if not _on_button(buttons[action], _to_local_point(screen), HOLD_SLOP):
				finger.role = Role.NONE
				_let_go_button(action)


func _touch_up(index: int, screen: Vector2, canceled: bool) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	_fingers.erase(index)
	match finger.role:
		Role.STICK:
			for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
				_release(action)
			_show_idle_stick()
		Role.BUTTON:
			_let_go_button(finger.action)
		Role.PAUSE:
			if not canceled and pause_button.get_global_rect().grow(10.0).has_point(screen):
				pause_button.pressed.emit()


func _let_go_button(action: StringName) -> void:
	for other: Dictionary in _fingers.values():
		if other.role == Role.BUTTON and other.action == action:
			return
	buttons[action].set_down(false)
	_release(action)


func _move_stick(point: Vector2) -> void:
	var offset := (point - _stick_origin).limit_length(STICK_RADIUS)
	_center_on(stick_knob, _stick_origin + offset)
	var value := offset / STICK_RADIUS
	var length := value.length()
	if length < DEAD_ZONE:
		value = Vector2.ZERO
	else:
		value = value / length * ((length - DEAD_ZONE) / (1.0 - DEAD_ZONE))
	_axis(&"move_left", &"move_right", value.x)
	_axis(&"move_forward", &"move_back", value.y)


func _axis(negative: StringName, positive: StringName, value: float) -> void:
	if value < 0.0:
		_release(positive)
		_press(negative, -value)
	elif value > 0.0:
		_release(negative)
		_press(positive, value)
	else:
		_release(negative)
		_release(positive)


func _press(action: StringName, strength: float) -> void:
	_pressed[action] = true
	Input.action_press(action, minf(strength, 1.0))


func _release(action: StringName) -> void:
	if _pressed.erase(action):
		Input.action_release(action)
