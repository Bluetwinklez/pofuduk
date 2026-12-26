extends Node
## Autoload "Native": what only the phone or tablet app needs. Does nothing extra in the browser,
## where the page around the game takes care of the screen (see pack.py).
## 1. Safe area: how far menus and buttons must stay from the notch and the home indicator.
## 2. Picture size: on very dense screens the 3D picture is drawn at 2 pixels per point, as on the web.
## 3. Game controllers: buttons and sticks for the actions Game sets up.

## The safe area may have moved (first layout of the app, phone turned to the other side).
signal safe_area_changed

const STICK_DEAD := 0.18
## Camera drag of the fully tilted right stick, in touch pixels per second.
const STICK_LOOK := 900.0
const PAD_BUTTONS := {
	"jump": [JOY_BUTTON_A],
	"attack": [JOY_BUTTON_X],
	"roll": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER],
	"pause": [JOY_BUTTON_START],
}
const PAD_STICK := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
}

## Tests put a function here that returns [safe Rect2, screen Vector2], both in screen pixels.
var safe_area_source := Callable()

var _known := Vector4.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_pad()
	if OS.has_feature("mobile"):
		Game.settings_changed.connect(_limit_picture)
		var timer := Timer.new()
		timer.wait_time = 0.5
		timer.autostart = true
		timer.timeout.connect(_look_again)
		add_child(timer)


func _process(delta: float) -> void:
	if not Game.is_playing():
		return
	var pace := STICK_LOOK * stick_pace(delta)
	for pad in Input.get_connected_joypads():
		var tilt := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if tilt.length() > STICK_DEAD:
			Game.look_input.emit(tilt * pace)


## The camera turns every drag by the touch setting; the stick has a setting of its own. A slower
## world does not slow the hand.
func stick_pace(delta: float) -> float:
	return delta / Game.play_speed() * float(Game.setting("pad_sensitivity")) / float(Game.setting("sensitivity"))


## Room to keep free at the left, top, right and bottom, in units of a view of this size.
func safe_insets(view: Vector2) -> Vector4:
	var safe: Rect2
	var screen: Vector2
	if safe_area_source.is_valid():
		var given: Array = safe_area_source.call()
		safe = given[0]
		screen = given[1]
	elif OS.has_feature("mobile"):
		safe = DisplayServer.get_display_safe_area()
		screen = DisplayServer.window_get_size()
	if screen.x <= 0.0 or screen.y <= 0.0 or not safe.has_area():
		return Vector4.ZERO
	var unit := view / screen
	return Vector4(
			maxf(safe.position.x * unit.x, 0.0), maxf(safe.position.y * unit.y, 0.0),
			maxf((screen.x - safe.end.x) * unit.x, 0.0), maxf((screen.y - safe.end.y) * unit.y, 0.0))


func _look_again() -> void:
	var now := safe_insets(get_viewport().get_visible_rect().size)
	if not now.is_equal_approx(_known):
		_known = now
		safe_area_changed.emit()


## Runs after Game.apply_settings, which only knows the screen density of a browser.
func _limit_picture() -> void:
	var density := DisplayServer.screen_get_scale()
	var scale: float = Game.QUALITY_SCALE[clampi(int(Game.setting("quality")), 0, 2)]
	get_tree().root.scaling_3d_scale = scale * (clampf(2.0 / density, 0.5, 1.0) if density > 2.0 else 1.0)


func _setup_pad() -> void:
	for action: String in PAD_BUTTONS:
		for button: int in PAD_BUTTONS[action]:
			var press := InputEventJoypadButton.new()
			press.device = -1
			press.button_index = button
			InputMap.action_add_event(action, press)
	for action: String in PAD_STICK:
		var push := InputEventJoypadMotion.new()
		push.device = -1
		push.axis = PAD_STICK[action][0]
		push.axis_value = PAD_STICK[action][1]
		InputMap.action_add_event(action, push)
