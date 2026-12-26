extends Node3D
## Touch controls: sizes on the glass at four screens, stick numbers, several fingers at once,
## sliding off, fixed stick, mirrored layout, double tap, controller in and out, "Takıldım".
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/r_touch.tscn

const HudScript := preload("res://scripts/hud.gd")
const TouchScale := preload("res://scripts/touch_scale.gd")
## Screen in points, room for notch and home indicator (left, top, right, bottom).
const SCREENS := {
	"844x390": [Vector2i(844, 390), Vector4(47, 0, 47, 21)],
	"932x430": [Vector2i(932, 430), Vector4(59, 0, 59, 21)],
	"667x375": [Vector2i(667, 375), Vector4.ZERO],
	"1180x820": [Vector2i(1180, 820), Vector4(0, 24, 0, 20)],
}
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]

var _fails := 0
var _hud: CanvasLayer
var _touch: Control
var _looks: Array[Vector2] = []
var _recentred := 0
var _safe: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	for key: String in ["left_handed", "button_size", "button_opacity", "fixed_stick", "invert_x", "invert_y"]:
		Game.save[key] = Game.SETTING_DEFAULTS[key]
	Game.in_hub = false
	Game.reset_run()
	Native.safe_area_source = func() -> Array: return _safe
	_safe = [Rect2(0, 0, 844, 390), Vector2(844, 390)]
	get_window().size = Vector2i(844, 390)
	_hud = HudScript.new()
	add_child(_hud)
	_touch = _hud.touch
	Game.start_level()
	Game.look_input.connect(func(delta: Vector2) -> void: _looks.append(delta))
	Game.recentre_requested.connect(func() -> void: _recentred += 1)
	await _frames()
	_curve()
	for screen: String in SCREENS:
		await _sizes(screen)
	await _screen("844x390")
	_opacity()
	for left: bool in [false, true]:
		await _set_up("left_handed", left)
		_fingers(left)
		_stick(left)
		await _fixed(left)
	await _set_up("left_handed", false)
	_double_tap()
	await _pad()
	await _unstuck()
	Native.safe_area_source = Callable()
	Game.save = saved
	Game._save()
	print("RESULT r_touch: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", text])


func _frames(count := 3) -> void:
	for i in count:
		await get_tree().process_frame


func _set_up(key: String, value: Variant) -> void:
	Game.set_setting(key, value)
	await _frames()


func _screen(screen: String) -> void:
	var size: Vector2i = SCREENS[screen][0]
	var room: Vector4 = SCREENS[screen][1]
	_safe = [Rect2(room.x, room.y, size.x - room.x - room.z, size.y - room.y - room.w), Vector2(size)]
	get_window().size = size
	await _frames()
	_hud._fit_root()
	await _frames()


func _middle(control: Control) -> Vector2:
	return control.position + control.size * 0.5


## Local point of the controls -> place of a finger.
func _at(local: Vector2) -> Vector2:
	return _touch.get_global_transform() * local


func _button(action: StringName) -> Vector2:
	return _middle(_touch.buttons[action])


func _down(index: int, local: Vector2) -> void:
	_send(index, local, true)


func _up(index: int, local: Vector2) -> void:
	_send(index, local, false)


func _send(index: int, local: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _at(local)
	event.pressed = pressed
	_touch._input(event)


func _move(index: int, local: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _at(local)
	_touch._input(event)


func _strength() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.0)


func _curve() -> void:
	print("[curve]")
	var line := ""
	for push: float in [0.05, 0.1, 0.15, 0.25, 0.4, 0.5, 0.6, 0.7, 0.85, 0.92, 1.0]:
		line += "%d%%=%.2f  " % [roundi(push * 100), minf(_touch.curve(push) * 1.12, 1.0)]
	print("      push of the radius = share of the run speed: ", line)
	_check(_touch.curve(0.099) == 0.0 and _touch.curve(0.12) > 0.0, "nothing up to 10 %, then from zero on")
	_check(absf(_touch.curve(0.85) * 1.12 - 1.0) < 0.01 and _touch.curve(1.0) == 1.0, "full run at 85 %%: %.3f" % (_touch.curve(0.85) * 1.12))
	var grows := true
	for i in range(11, 92):
		grows = grows and _touch.curve(i / 100.0) > _touch.curve((i - 1) / 100.0)
	_check(grows and _touch.curve(0.4) < 0.4, "always rising, gentle near the middle (40 %% push = %.2f)" % _touch.curve(0.4))


func _sizes(screen: String) -> void:
	print("[%s]" % screen)
	await _screen(screen)
	var points: Vector2 = Vector2(SCREENS[screen][0])
	var unit := points.x / get_viewport().get_visible_rect().size.x
	var safe: Rect2 = _safe[0]
	for left: bool in [false, true]:
		Game.set_setting("left_handed", left)
		for size in 3:
			await _set_up("button_size", size)
			var line := ""
			var inside := true
			var apart := true
			var actions: Array = _touch.buttons.keys()
			for i in actions.size():
				var rect: Rect2 = _touch.buttons[actions[i]].get_global_rect()
				line += "%s %.0f  " % [actions[i], rect.size.x * unit]
				inside = inside and safe.grow(0.5).encloses(Rect2(rect.position * unit, rect.size * unit))
				for k in range(i + 1, actions.size()):
					var other: Control = _touch.buttons[actions[k]]
					var gap: float = _button(actions[i]).distance_to(_middle(other)) - (rect.size.x + other.size.x) * 0.5
					apart = apart and gap * unit >= 8.0
			var stick := _touch.stick_base.get_global_rect() as Rect2
			inside = inside and safe.encloses(Rect2(stick.position * unit, stick.size * unit))
			var jump: float = _touch.buttons[&"jump"].size.x * unit
			var small: float = _touch.buttons[&"attack"].size.x * unit
			var least: float = [64.0, 79.9, 95.0][size]
			_check(inside and apart and jump >= least and jump <= 116.0 and small >= 44.0,
					"%s, size %d: %s stick radius %.0f points" % ["left-handed" if left else "right-handed", size, line, _touch.stick_radius() * unit])
	Game.set_setting("button_size", 1)
	Game.set_setting("left_handed", false)
	await _frames()
	# A finger that lands beside the art still counts, and always for the nearest button.
	var jump_at := _button(&"jump")
	var reach: float = _touch.buttons[&"jump"].size.x * 0.5 + 22.0 * _touch._unit
	_check(_touch.button_at(jump_at + Vector2(0.2, -1).normalized() * reach) == &"jump"
			and _touch.button_at(_touch.size - Vector2(4, 4)) == &"jump", "jump hit %.0f points beside the art and in the corner" % (22.0 * _touch._unit * unit))


func _opacity() -> void:
	print("[opacity]")
	var seen: Array[float] = []
	for i in 3:
		Game.set_setting("button_opacity", i)
		seen.append(_touch.buttons[&"jump"].fill.a)
	Game.set_setting("button_opacity", 1)
	_check(seen[0] < 0.4 and seen[1] > 0.5 and seen[2] > 0.85, "button faces %s" % [seen])


func _fingers(left: bool) -> void:
	print("[fingers, left-handed %s]" % left)
	var side := -1.0 if left else 1.0
	var stick: Vector2 = _touch._side(Vector2(_touch.size.x * 0.2, _touch.size.y * 0.6))
	var view: Vector2 = _touch._side(Vector2(_touch.size.x * 0.6, _touch.size.y * 0.35))
	_looks.clear()
	_down(0, stick)
	_move(0, stick + Vector2(0, -80))
	_down(1, _button(&"jump"))
	_down(2, view)
	_move(2, view + Vector2(30, -12))
	_check(_strength().y < -0.7 and Input.is_action_pressed(&"jump") and _looks == [Vector2(30, -12)], "stick, jump and camera at once: %s, looks %s" % [_strength(), _looks])
	_looks.clear()
	_move(1, _button(&"jump") + Vector2(-side * 20, 5))
	_check(Input.is_action_pressed(&"jump") and _looks.is_empty(), "a rolling thumb keeps jump and does not turn the camera")
	_down(3, _button(&"attack"))
	_check(Input.is_action_pressed(&"attack") and Input.is_action_pressed(&"jump"), "two buttons at once")
	_up(3, _button(&"attack"))
	_move(1, _button(&"jump") + Vector2(-side * 300, -300))
	_move(1, _button(&"jump") + Vector2(-side * 340, -300))
	_check(not Input.is_action_pressed(&"jump") and _looks.is_empty() and not _touch.buttons[&"jump"].down, "sliding off lets go, and never turns the camera")
	_move(1, _button(&"jump"))
	_check(not Input.is_action_pressed(&"jump"), "sliding back does not jump again")
	_down(4, stick + Vector2(60, 60))
	_move(4, stick + Vector2(300, 60))
	_check(_strength().y < -0.7 and absf(_strength().x) < 0.05 and _looks.is_empty(), "a second finger on the stick side is ignored")
	_up(0, stick)
	_check(_strength() == Vector2.ZERO, "stick released")
	_up(4, stick)
	_down(5, stick + Vector2(90, 40))
	_move(5, stick + Vector2(170, 40))
	_check(_strength().x > 0.7, "the next finger takes the stick where it lands")
	_touch.release_all()
	_check(_strength() == Vector2.ZERO and not Input.is_action_pressed(&"jump"), "all let go")


func _stick(left: bool) -> void:
	var from: Vector2 = _touch._side(Vector2(_touch.size.x * 0.2, _touch.size.y * 0.6))
	var radius: float = _touch.stick_radius()
	_down(0, from)
	_check(_middle(_touch.stick_base).is_equal_approx(from) and _strength() == Vector2.ZERO and _touch.stick_base.modulate.a == 1.0, "base and knob appear under the thumb")
	_move(0, from + Vector2(radius * 0.09, 0))
	_check(_strength() == Vector2.ZERO, "rest zone")
	_move(0, from + Vector2(radius * 0.85, 0))
	_check(absf(_strength().x * 1.12 - 1.0) < 0.01, "full run at 85 %")
	_move(0, from + Vector2(radius * 3.0, 0))
	_check(_middle(_touch.stick_base).is_equal_approx(from + Vector2(radius * 2.0, 0)) and _middle(_touch.stick_knob).is_equal_approx(from + Vector2(radius * 3.0, 0)), "the base follows the thumb")
	_move(0, from + Vector2(radius * 1.4, 0))
	_check(_strength().x < -0.3, "turning back works after %.1f radii instead of 3" % 1.6)
	_up(0, from)
	_check(_middle(_touch.stick_base).is_equal_approx(_touch.stick_home()) and (_touch.stick_home().x > _touch.size.x * 0.5) == left, "home again")


func _fixed(_left: bool) -> void:
	await _set_up("fixed_stick", true)
	var home: Vector2 = _touch.stick_home()
	var radius: float = _touch.stick_radius()
	_down(0, home + Vector2(radius * 0.9, 0))
	_check(_strength().x > 0.9 and _middle(_touch.stick_base).is_equal_approx(home), "fixed stick: the push counts from its middle")
	_move(0, home + Vector2(0, -radius * 3.0))
	_check(_strength().y < -0.99 and _middle(_touch.stick_base).is_equal_approx(home), "fixed stick stays")
	_up(0, home)
	_down(0, home + Vector2(0, -radius * 2.5))
	_check(_strength() == Vector2.ZERO, "fixed stick: a touch far from it does nothing")
	_up(0, home)
	await _set_up("fixed_stick", false)


func _double_tap() -> void:
	print("[double tap]")
	var spot := Vector2(_touch.size.x * 0.62, _touch.size.y * 0.35)
	_recentred = 0
	for i in 2:
		_down(0, spot)
		_up(0, spot)
	_check(_recentred == 1, "two taps put the camera behind the player")
	_down(0, spot)
	_up(0, spot)
	_down(0, spot)
	_move(0, spot + Vector2(80, 0))
	_up(0, spot + Vector2(80, 0))
	_check(_recentred == 1, "a tap and a drag do not")
	var near: Vector2 = _button(&"attack") + Vector2(-1, -1).normalized() * (_touch.buttons[&"attack"].size.x * 0.5 + 40.0 * _touch._unit)
	for i in 2:
		_down(0, near)
		_up(0, near)
	_check(_recentred == 1, "missed buttons do not")


func _pad() -> void:
	print("[controller]")
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	await _frames()
	_check(not _touch.visible, "touch buttons hide")
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	_down(0, _button(&"jump"))
	_check(_touch.visible and Input.is_action_pressed(&"jump"), "the first touch shows them and counts")
	_up(0, _button(&"jump"))
	var drift := InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.12
	Input.parse_input_event(drift)
	Input.flush_buffered_events()
	_check(_touch.visible, "a drifting stick does not hide them")
	_recentred = 0
	press = InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_RIGHT_STICK
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	await _frames()
	_check(_recentred == 1, "right stick pressed: camera behind the player")
	_down(0, Vector2(_touch.size.x * 0.6, 200))
	_up(0, Vector2(_touch.size.x * 0.6, 200))


func _unstuck() -> void:
	print("[unstuck]")
	var sent: Array[Transform3D] = []
	Game.respawn_requested.connect(func(place: Transform3D) -> void: sent.append(place))
	Game.checkpoint = Transform3D(Basis.IDENTITY, Vector3(3, 2, 1))
	Game.set_paused(true)
	await _frames()
	_check(_hud.unstuck_button.is_visible_in_tree(), "button in the pause menu")
	var before := [Game.hearts, Game.falls, Game.coins]
	_hud.unstuck_button.pressed.emit()
	await _frames()
	_check(Game.is_playing() and not get_tree().paused and sent == [Game.checkpoint] and before == [Game.hearts, Game.falls, Game.coins], "back to the checkpoint, no heart, fall or coin lost")
