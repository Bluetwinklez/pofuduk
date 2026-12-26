extends Node
## Autoload "Native": what the game needs from the phone or tablet around it. In the browser that
## is only the safe area, read from the page (the rest of the screen is handled in pack.py).
## 1. Safe area: how far menus and buttons must stay from the notch and the home indicator.
## 2. Picture size: on very dense screens the 3D picture is drawn at 2 pixels per point, as on the web.
## 3. Game controllers: buttons and sticks for the actions Game sets up.

## The safe area may have moved (first layout of the app, phone turned to the other side).
signal safe_area_changed

## Rest zone of the right stick, at the normal value of the setting "pad_rest".
const STICK_DEAD := 0.18
## Rest zone of the left stick of a pad, unless "pad_rest" says otherwise. The touch stick has its own, see touch_controls.gd.
const MOVE_DEAD := 0.2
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

## Padding of the page's hidden #safe-probe (left, top, right, bottom), then where the canvas lies
## and the size of the window, all in CSS pixels. Empty when the page has no probe.
const WEB_PROBE := "(function(){var p=document.getElementById('safe-probe'),c=document.getElementById('canvas');" \
		+ "if(!p||!c)return '';var s=getComputedStyle(p),r=c.getBoundingClientRect();" \
		+ "return [s.paddingLeft,s.paddingTop,s.paddingRight,s.paddingBottom,r.left,r.top,r.width,r.height," \
		+ "window.innerWidth,window.innerHeight].map(function(v){return parseFloat(v)||0}).join(',')})()"

## Tests put a function here that returns [safe Rect2, screen Vector2], both in screen pixels.
var safe_area_source := Callable()

## A finger holds the touch stick now. Set by touch_controls.gd.
var touch_stick := false

var _known := Vector4.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_pad()
	if OS.has_feature("web"):
		_watch_safe_area()  # the browser can change the insets after it has resized the page
	elif OS.has_feature("mobile"):
		Game.settings_changed.connect(_limit_picture)
		_watch_safe_area()


func _watch_safe_area() -> void:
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
		if tilt.length() > STICK_DEAD * float(Game.setting("pad_rest")) / MOVE_DEAD:
			Game.look_input.emit(tilt * pace)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_STICK \
			and Game.is_playing():
		Game.recentre_requested.emit()


## A second rest zone on top of the one of the touch stick would swallow its first third.
func move_dead_zone() -> float:
	return 0.0 if touch_stick or Input.get_connected_joypads().is_empty() else float(Game.setting("pad_rest"))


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
	elif OS.has_feature("web"):
		var page: Variant = JavaScriptBridge.eval(WEB_PROBE, true)
		var given := web_safe_area(page if page is String else "")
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


## [safe Rect2, screen Vector2] of the canvas from what WEB_PROBE gives; empty ones when it gave nothing.
static func web_safe_area(page: String) -> Array:
	var n := page.split_floats(",")
	if n.size() != 10:
		return [Rect2(), Vector2.ZERO]
	var canvas := Rect2(n[4], n[5], n[6], n[7])
	var free := Rect2(n[0], n[1], n[8] - n[0] - n[2], n[9] - n[1] - n[3])
	var safe := canvas.intersection(free)
	safe.position -= canvas.position
	return [safe, canvas.size]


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
