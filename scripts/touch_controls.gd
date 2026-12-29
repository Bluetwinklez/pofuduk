extends Control
## On-screen controls: movement stick (left half), three round buttons (bottom right), camera drag
## (rest of the right half; a double tap there puts the camera behind the player). Multi-touch by
## touch index; a finger keeps one role from touch down to touch up. The mouse arrives here too
## (emulated as touch). Settings: left_handed, button_size, button_opacity, fixed_stick, stick_size
## and button_places (see ui/touch_places.gd; the screen for it is ui/place_view.gd).
## The size on the glass is kept between limits, whatever the screen (see touch_scale.gd).
## With a game controller in use the controls hide; the next touch brings them back.

const TouchScale := preload("res://scripts/touch_scale.gd")
const Icons := preload("res://scripts/icons.gd")
const Places := preload("res://scripts/ui/touch_places.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

const MARGIN := 24.0
## Room left and right for phone notches and rounded corners.
const SIDE := 60.0
const TOP_BAR := 110.0
## Share of the width where a touch grabs the stick.
const STICK_AREA := 0.5
const STICK_RADIUS := 90.0
const KNOB_RADIUS := 40.0
## Share of the radius without effect, share with the full value, and the bend between them: above 1
## is finer near the middle. The player runs at full speed from 0.893 on (STICK_GAIN), which is a
## push of 85 % of the radius.
const DEAD_ZONE := 0.10
const FULL_ZONE := 0.92
const CURVE := 1.25
## In the fixed place the stick can be grabbed this many radii from its middle.
const FIXED_REACH := 1.8
## Extra reach around a button for touching it, and for staying on it.
const PRESS_SLOP := 24.0
const HOLD_SLOP := 48.0
## A double tap: longest touch, longest pause between the two, farthest slide and distance apart,
## and how far from the buttons it must be (a missed button is no double tap).
const TAP_MSEC := 220
const TAP_PAUSE_MSEC := 320
const TAP_SLIDE := 16.0
const TAP_APART := 110.0
const TAP_CLEAR := 70.0
## Setting "button_size" -> scale of the buttons and of the room between them.
const SIZES: Array[float] = [0.82, 1.0, 1.2]
## Setting "stick_size" -> size of the stick.
const STICK_SIZES: Array[float] = [0.82, 1.0, 1.2]
const MIN_FONT := 13.0
const MIN_SIDE_BUTTON := 0.9
const PRESSED_SCALE := 0.92
## A button, in shares of its diameter: side and middle of the glyph, the widest and tallest word
## under it, and where the label starts (its text sits in the middle of the rest). A word that does
## not fit at 13 points is left out: the glyph says it alone, larger and in the middle.
const GLYPH_SIDE := 0.42
const GLYPH_Y := 0.30
const ALONE_SIDE := 0.56
const WORD_WIDTH := 0.94
const WORD_HEIGHT := 0.34
const WORD_TOP := 0.34
## Hit and Roll are painted this much wider than the place a finger hits, so that the longest word
## keeps clear of the round edge. The hit areas and positions do not change.
const SIDE_PAINT := 1.16
const SIDE_WORD_RISE := 0.14  ## their word sits higher, where the disc is wider
## Height of the darker underside of a token, in shares of its diameter.
const DEPTH := 0.055
## Setting "button_opacity" -> strength of the button face, its light and its glyph, and of the resting stick.
const FACES: Array[Array] = [[0.28, 0.45, 0.7, 0.6], [0.62, 0.75, 1.0, 1.0], [0.92, 1.0, 1.0, 1.7]]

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
var _unit := 1.0  ## correction for the size of the screen
var _pad := false  ## a controller is in use
var _tap_at := Vector2.INF
var _tap_msec := 0
## The buttons are being moved around: they are shown at `places` and hear no finger.
var arranging := false
var places := {}
var _spots := {}  ## key -> middle in the right-handed layout, see touch_places.gd


class Disc extends Control:
	var fill := Color(1, 1, 1, 0.24)

	## Soft: a faint shadow round it instead of a line.
	func _draw() -> void:
		var middle := size * 0.5
		var mesh := FlatMesh.new()
		mesh.add(FlatMesh.disc(middle + Vector2(0, 3), size.x * 0.5, 40), Color(Tokens.INK, 0.12 * fill.a / 0.24), 5.0)
		mesh.add(FlatMesh.disc(middle, size.x * 0.5, 40), fill)
		mesh.draw(self)


class RoundButton extends Disc:
	var color := Color.WHITE
	var down := false
	var face: Array = FACES[1]
	## Diameter and text size at the normal button size.
	var base := 100.0
	var base_font := 28
	## How much wider than its hit area the token is painted.
	var paint := 1.0
	var label: Label
	var _min_font := 0
	var _spring: Tween
	var _wave := 1.0  ## the ring that runs outwards after a press: 0 start, 1 gone
	var _wave_run: Tween

	## A painted token: a flat face on a darker underside, a light on top.
	func _draw() -> void:
		var middle := size * 0.5
		var deep := size.x * (DEPTH * 0.35 if down else DEPTH)
		var r := size.x * 0.5 - deep * 0.5
		draw_set_transform(middle * (1.0 - paint), 0.0, Vector2.ONE * paint)
		var top := middle - Vector2(0, deep * 0.5)
		var mesh := FlatMesh.new()
		if _wave < 1.0:
			mesh.add(FlatMesh.disc(middle, size.x * lerpf(0.5, 0.68, _wave), 40),
					Color(color.lightened(0.45), 0.3 * (1.0 - _wave)), 3.0)
		mesh.add(FlatMesh.disc(top + Vector2(0, deep + 4.0), r, 40), Color(Tokens.INK, 0.1), 7.0)
		# The underside only where it shows below the face, so that a faint face stays faint.
		var under := FlatMesh.arc(top + Vector2(0, deep), r, 0.0, PI, 24)
		var back := FlatMesh.arc(top, r, 0.0, PI, 24)
		back.reverse()
		under.append_array(back.slice(1, back.size() - 1))
		mesh.add(under, Color(color.darkened(0.34), fill.a))
		mesh.add(FlatMesh.disc(top, r, 40), fill)
		mesh.add(FlatMesh.stroke(FlatMesh.arc(top, r * 0.8, PI * 1.12, PI * 1.42, 8), r * 0.09),
				Color(1, 1, 1, 0.3 * float(face[1])))
		mesh.draw(self)
		var opacity: float = 1.0 if down else float(face[2])
		var side := size.x * (GLYPH_SIDE if label.visible else ALONE_SIDE) / paint
		if label.visible:
			top.y += size.y * (GLYPH_Y - 0.5)
		match name:
			&"jump":
				Icons.jump(self, top, side, opacity, false, Tokens.INK)
			&"attack":
				Icons.hit(self, top, side, opacity, false)
			&"roll":
				Icons.roll(self, top, side, opacity, false)

	## Puts the word under the glyph in the largest size that fits, never below the smallest text.
	func fit_label() -> void:
		var font := label.get_theme_font("font")
		var word := label.tr(label.text)
		var fitted := maxi(roundi(base_font * size.x / base), _min_font)
		while fitted > _min_font and (font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > size.x * paint * WORD_WIDTH \
				or font.get_height(fitted) > size.y * WORD_HEIGHT):
			fitted -= 1
		label.visible = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x <= size.x * paint * WORD_WIDTH
		label.add_theme_font_size_override("font_size", fitted)
		label.offset_left = 0.0
		label.offset_right = 0.0
		label.offset_top = size.y * WORD_TOP
		label.offset_bottom = -size.y * SIDE_WORD_RISE if paint > 1.0 else 0.0
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED and label:
			fit_label()

	func set_down(value: bool) -> void:
		var changed := down != value
		down = value
		fill = Color(color.lightened(0.15), 0.95) if down else Color(color, face[0])
		label.modulate.a = 1.0 if down else face[2]
		pivot_offset = size * 0.5
		if changed and is_inside_tree():
			if _spring:
				_spring.kill()
			if preload("res://scripts/motion.gd").reduced():
				scale = Vector2.ONE  # the colour above already shows the press
				queue_redraw()
				return
			_spring = create_tween()
			if down:
				_spring.tween_property(self, "scale", Vector2.ONE * PRESSED_SCALE, 0.05)
				_send_wave()
			else:
				_spring.tween_property(self, "scale", Vector2.ONE, 0.22) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func _send_wave() -> void:
		if _wave_run:
			_wave_run.kill()
		_wave_run = create_tween()
		_wave_run.tween_method(func(way: float) -> void:
			_wave = way
			queue_redraw(), 0.0, 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

	func resize_to(factor: float, min_font: int) -> void:
		size = Vector2.ONE * base * factor
		pivot_offset = size * 0.5
		_min_font = min_font
		fit_label()


func _ready() -> void:
	name = "TouchControls"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_button(&"jump", "Zıpla", 148.0, Tokens.GOLD, 34)
	_add_button(&"attack", "Vur", 116.0, Tokens.INK_BLUE, 28)
	_add_button(&"roll", "Yuvarlan", 116.0, Tokens.INK_BLUE, 25)
	stick_base = _disc(STICK_RADIUS * 2.0)
	stick_knob = _disc(KNOB_RADIUS * 2.0)
	stick_knob.fill = Color(1, 1, 1, 0.75)
	resized.connect(_layout)
	Game.state_changed.connect(_on_state_changed)
	Game.settings_changed.connect(_layout)
	Input.joy_connection_changed.connect(_on_pad_connection)
	_pad = not Input.get_connected_joypads().is_empty()
	_layout()
	_show()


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
	add_child(button)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Tokens.INK if action == &"jump" else Color.WHITE)
	label.add_theme_constant_override("outline_size", 0)
	button.base_font = font_size
	button.paint = 1.0 if action == &"jump" else SIDE_PAINT
	button.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.label = label
	button.set_down(false)
	buttons[action] = button


func left_handed() -> bool:
	return bool(Game.setting("left_handed"))


func _layout() -> void:
	_unit = TouchScale.correction(get_viewport(), 148.0 * get_global_transform().get_scale().x) if is_inside_tree() else 1.0
	var k := _button_scale()
	var face: Array = FACES[clampi(int(Game.setting("button_opacity")), 0, FACES.size() - 1)]
	for button: RoundButton in buttons.values():
		var factor := k if button == buttons[&"jump"] else maxf(k, MIN_SIDE_BUTTON * _unit)
		button.resize_to(factor, ceili(MIN_FONT * minf(TouchScale.units_per_point(get_viewport()), 2.1)))
		button.face = face
		button.set_down(button.down)
	stick_base.size = Vector2.ONE * stick_radius() * 2.0
	stick_knob.size = Vector2.ONE * KNOB_RADIUS / STICK_RADIUS * stick_radius() * 2.0
	if not arranging:
		places = Game.setting("button_places")
	_spots = _usual_spots()
	if not places.is_empty():
		var wanted := _spots.duplicate()
		for key: String in places:
			wanted[key] += Vector2(places[key][0], places[key][1]) * _place_unit(key)
		var free := Places.settle(wanted, _radii(), size)
		if not free.is_empty():
			_spots = free
	for action: StringName in buttons:
		_center_on(buttons[action], _side(_spots[String(action)]))
	if _finger_with(Role.STICK) < 0:
		_show_idle_stick()


func _button_scale() -> float:
	return SIZES[clampi(int(Game.setting("button_size")), 0, SIZES.size() - 1)] * _unit


## The places without a wish of the player, for the right hand.
func _usual_spots() -> Dictionary:
	var k := _button_scale()
	var jump := size - Vector2(SIDE + 74.0 * k, MARGIN + 74.0 * k)
	return {"jump": jump, "attack": jump + Vector2(-158.0, 14.0) * k, "roll": jump + Vector2(-62.0, -150.0) * k,
		"stick": Vector2(SIDE + 130.0 * _unit, size.y - MARGIN - 130.0 * _unit)}


## The saved distances grow with the buttons.
func _place_unit(key: String) -> float:
	return _unit if key == "stick" else _button_scale()


func _radii() -> Dictionary:
	var out := {"stick": stick_radius()}
	for action: StringName in buttons:
		out[String(action)] = buttons[action].size.x * 0.5
	return out


## Shows the controls for moving them (place_view.gd), or goes back to the saved places.
func arrange(on: bool, from := {}) -> void:
	release_all()
	arranging = on
	places = from.duplicate(true)
	_layout()
	_show()


## What lies under a point while arranging, "" = nothing.
func spot_at(point: Vector2) -> String:
	var found := ""
	var least := PRESS_SLOP * _unit
	var radii := _radii()
	for key: String in _spots:
		var off: float = _side(point).distance_to(_spots[key]) - radii[key]
		if off < least:
			least = off
			found = key
	return found


func spot(key: String) -> Vector2:
	return _side(_spots[key])


## Moves one of them as near to a point as it may stand. Returns whether it could.
func move_spot(key: String, point: Vector2) -> bool:
	var wanted := _spots.duplicate()
	wanted[key] = _side(point)
	var free := Places.settle(wanted, _radii(), size, key)
	if free.is_empty():
		return false
	var off: Vector2 = (free[key] - _usual_spots()[key]) / _place_unit(key)
	places[key] = [off.x, off.y]
	places = Places.clean(places)
	_layout()
	return true


## A point of the right-handed layout, mirrored for the left-handed one.
func _side(point: Vector2) -> Vector2:
	return Vector2(size.x - point.x, point.y) if left_handed() else point


func stick_radius() -> float:
	return STICK_RADIUS * _unit * STICK_SIZES[clampi(int(Game.setting("stick_size")), 0, STICK_SIZES.size() - 1)]


## Middle of the resting stick, for the side it is on.
func stick_home() -> Vector2:
	return _side(_spots.stick if not places.is_empty() else _usual_spots().stick)


## Left and right end of the room between the resting stick and the buttons.
func free_span() -> Vector2:
	var stick := stick_home().x
	var span := Vector2(0.0, stick - stick_radius()) if left_handed() else Vector2(stick + stick_radius(), size.x)
	for button: Control in buttons.values():
		if left_handed():
			span.x = maxf(span.x, button.position.x + button.size.x)
		else:
			span.y = minf(span.y, button.position.x)
	return span


## Upper edge of the highest button.
func buttons_top() -> float:
	return buttons.values().map(func(button: Control) -> float: return button.position.y).min()


## Puts the middle of a control on a point.
func _center_on(control: Control, center: Vector2) -> void:
	control.position = center - control.size * 0.5


func _show_idle_stick() -> void:
	var rest := stick_home()
	_center_on(stick_base, rest)
	_center_on(stick_knob, rest)
	var strength: float = FACES[clampi(int(Game.setting("button_opacity")), 0, FACES.size() - 1)][3]
	stick_base.modulate.a = 0.35 * strength
	stick_knob.modulate.a = 0.3 * strength
	if arranging:
		stick_base.modulate.a = 1.0
		stick_knob.modulate.a = 1.0


func _on_pad_connection(_device: int, _connected: bool) -> void:
	_use_pad(not Input.get_connected_joypads().is_empty())


func _use_pad(pad: bool) -> void:
	if _pad == pad:
		return
	_pad = pad
	if pad:
		release_all()
	_show()


func _show() -> void:
	visible = arranging or (Game.is_playing() and not _pad)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_use_pad(false)
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_use_pad(true)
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
	_tap_at = Vector2.INF
	visible = arranging or (state == Game.State.PLAYING and not _pad)


func release_all() -> void:
	for action: StringName in _pressed.keys():
		_release(action)
	_fingers.clear()
	Native.touch_stick = false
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


## Distance of a point from the edge of a button; negative inside. The corner of the screen behind
## the jump button belongs to it, as long as it stands in that corner.
func _off_button(action: StringName, point: Vector2) -> float:
	var button: Control = buttons[action]
	var away := point - (button.position + button.size * 0.5)
	if action == &"jump" and not places.has("jump"):
		var outward := -away.x if left_handed() else away.x
		if outward > 0.0 and away.y > 0.0:
			return -1.0
	return away.length() - button.size.x * 0.5


## The button a new finger means: the nearest one in reach. &"" = none.
func button_at(point: Vector2, slop := PRESS_SLOP) -> StringName:
	var found := &""
	var least := slop * _unit
	for action: StringName in buttons:
		var off := _off_button(action, point)
		if off <= least:
			least = off
			found = action
	return found


func _touch_down(index: int, screen: Vector2) -> void:
	if _fingers.has(index):
		_touch_up(index, screen, true)
	var point := _to_local_point(screen)
	var finger := {"role": Role.NONE, "action": &"", "last": screen, "from": screen, "since": Time.get_ticks_msec()}
	_fingers[index] = finger
	if pause_button and pause_button.is_visible_in_tree() \
			and pause_button.get_global_rect().grow(10.0).has_point(screen):
		finger.role = Role.PAUSE
		return
	var hit := button_at(point)
	if hit != &"":
		finger.role = Role.BUTTON
		finger.action = hit
		buttons[hit].set_down(true)
		_press(hit, 1.0)
		return
	if _side(point).x < size.x * STICK_AREA:
		if point.y > TOP_BAR and _finger_with(Role.STICK) < 0:
			var fixed := bool(Game.setting("fixed_stick"))
			if fixed and point.distance_to(stick_home()) > stick_radius() * FIXED_REACH:
				return
			finger.role = Role.STICK
			Native.touch_stick = true
			_stick_origin = stick_home() if fixed else point
			stick_base.modulate.a = 1.0
			stick_knob.modulate.a = 1.0
			_move_stick(point)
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
			if _off_button(action, _to_local_point(screen)) > HOLD_SLOP * _unit:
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
			Native.touch_stick = false
			_show_idle_stick()
		Role.CAMERA:
			if not canceled:
				_notice_tap(finger, screen)
		Role.BUTTON:
			_let_go_button(finger.action)
		Role.PAUSE:
			if not canceled and pause_button.get_global_rect().grow(10.0).has_point(screen):
				pause_button.pressed.emit()


## Two quick taps at one place of the camera side: the camera goes behind the player.
func _notice_tap(finger: Dictionary, screen: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var point := _to_local_point(screen)
	if now - int(finger.since) > TAP_MSEC or screen.distance_to(finger.from) > TAP_SLIDE \
			or button_at(point, TAP_CLEAR) != &"":
		_tap_at = Vector2.INF
		return
	if int(finger.since) - _tap_msec <= TAP_PAUSE_MSEC and screen.distance_to(_tap_at) < TAP_APART:
		_tap_at = Vector2.INF
		Game.recentre_requested.emit()
		return
	_tap_at = screen
	_tap_msec = now


func _let_go_button(action: StringName) -> void:
	for other: Dictionary in _fingers.values():
		if other.role == Role.BUTTON and other.action == action:
			return
	buttons[action].set_down(false)
	_release(action)


## Strength for a push of this share of the radius.
static func curve(push: float) -> float:
	return pow(clampf((push - DEAD_ZONE) / (FULL_ZONE - DEAD_ZONE), 0.0, 1.0), CURVE)


## The base follows a thumb that goes past the edge, so turning back works at once. In its fixed
## place it stays.
func _move_stick(point: Vector2) -> void:
	var radius := stick_radius()
	var offset := point - _stick_origin
	if offset.length() > radius:
		offset = offset.limit_length(radius)
		if not Game.setting("fixed_stick"):
			_stick_origin = point - offset
	_center_on(stick_base, _stick_origin)
	_center_on(stick_knob, _stick_origin + offset)
	var value := offset.normalized() * curve(offset.length() / radius)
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
