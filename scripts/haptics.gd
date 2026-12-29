extends RefCounted
## Short vibrations for moments that matter. Haptics.tap(&"stomp") is all a caller needs.
## Only on phones and tablets: the app, or a browser that can vibrate (Safari cannot).
## The setting "haptics" turns all of it off.

## Kind -> [milliseconds, strength 0..1]. Browsers know no strength.
const KINDS := {
	&"coin_streak": [8, 0.35],
	&"checkpoint": [15, 0.5],
	&"stomp": [18, 0.6],
	&"friend": [25, 0.65],
	&"pound": [28, 1.0],
	&"treasure": [30, 0.7],
	&"hurt": [35, 0.9],
	&"goal": [40, 0.8],
}
## Setting "haptic_strength" -> share of the time and of the strength (browsers only know the time).
const STRENGTHS: Array[Array] = [[0.7, 0.6], [1.0, 1.0], [1.5, 1.4]]
## Only a stronger kind can start again within this gap.
const GAP_MSEC := 60

## Tests put a function (milliseconds, strength) here; it then stands in for the device.
static var backend := Callable()
## Tests put a function here that returns the time in milliseconds.
static var clock := Callable()

static var _last := -GAP_MSEC
static var _last_power := 0.0
static var _able := -1  ## can this device vibrate: -1 not asked yet, 0 no, 1 yes


## Returns whether the vibration was started.
static func tap(kind: StringName) -> bool:
	if not KINDS.has(kind) or not Game.setting("haptics"):
		return false
	if not backend.is_valid() and not supported():
		return false
	var now: int = clock.call() if clock.is_valid() else Time.get_ticks_msec()
	var entry: Array = KINDS[kind]
	if now - _last < GAP_MSEC and float(entry[1]) <= _last_power:
		return false
	_last = now
	_last_power = float(entry[1])
	var share := STRENGTHS[clampi(int(Game.setting("haptic_strength")), 0, STRENGTHS.size() - 1)]
	var msec := roundi(entry[0] * share[0])
	var power := minf(entry[1] * share[1], 1.0)
	if backend.is_valid():
		backend.call(msec, power)
	else:
		Input.vibrate_handheld(msec, power)
	return true


static func supported() -> bool:
	if _able < 0:
		_able = 1 if _ask_device() else 0
	return _able == 1


static func _ask_device() -> bool:
	if OS.has_feature("web"):
		return DisplayServer.is_touchscreen_available() \
				and JavaScriptBridge.eval("typeof navigator.vibrate === 'function'", true) == true
	return OS.has_feature("mobile")
