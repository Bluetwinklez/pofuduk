extends Node
## Random touch tester: the real game under seeded random fingers, menu presses, lost focus and
## app pauses. Seeds come from the user arguments (default 1 2 3 4 5), 60 s of game time each.
## After every second: no action stays pressed, the player is somewhere sensible, the node count
## does not run away, and a few close presses lead back to the game or the title.
## Never reaches outside: the privacy link is switched off, erasing progress, the rooms and the
## clipboard are disabled, and the save is a test file of its own.

const SAVE := "user://pofuduk_save_test_monkey.json"
const SECONDS := 60
const STEPS_PER_SECOND := 10
const FRAMES_PER_STEP := 6  ## 100 ms at --fixed-fps 60
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back",
	&"jump", &"attack", &"roll"]
const MOST_CLOSES := 6
## Share of each kind of step, in this order.
const KINDS := {"tap": 18, "swipe": 14, "button": 20, "back": 8, "hold": 24, "cancel": 6, "focus": 6,
	"pause": 4}


## Errors of the engine and of scripts, so that they get a seed and a second.
class Errors extends Logger:
	var found: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != Logger.ERROR_TYPE_WARNING:
			found.append("error %s:%d %s" % [file, line, rationale if rationale else code])


var _errors := Errors.new()
var _rng := RandomNumberGenerator.new()
var _held := {}  ## finger -> where it is, canvas units
var _seed := 0
var _second := 0
var _failed := false
var _told := {}
var _seen := {}  ## "state/overlay" -> seconds in which it was met
var _count := {}  ## what was really done


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Game._is_test_run() or not "photos_test" in preload("res://scripts/photo_store.gd").folder \
			or Game.net.state != Game.net.State.OFF:
		print("FAIL z_monkey: not a test run, or a room server is set")
		print("RESULT z_monkey: FAIL")
		get_tree().quit(1)
		return
	Game.SAVE_PATH = SAVE
	# Without an address there is no privacy row and so no way to the browser.
	ProjectSettings.set_setting("pofuduk/privacy_url", "")
	OS.add_logger(_errors)
	get_window().size = Vector2i(1280, 720)
	get_tree().process_frame.connect(_guard)
	_run.call_deferred()


func _run() -> void:
	# The game reloads "the current scene": that has to be main.tscn, not this node.
	get_tree().current_scene = null
	var seeds: Array[int] = []
	for argument in OS.get_cmdline_user_args():
		if argument.is_valid_int():
			seeds.append(int(argument))
	if seeds.is_empty():
		seeds.assign([1, 2, 3, 4, 5])
	for value in seeds:
		await _play(value)
	OS.remove_logger(_errors)
	Game.erase_save_files()
	print("met (state/overlay: seconds): ", _seen)
	print("done: ", _count)
	print("RESULT z_monkey: ", "FAIL" if _failed else "ok")
	get_tree().quit(1 if _failed else 0)


func _play(value: int) -> void:
	_seed = value
	_second = 0
	_told = {}
	_rng.seed = value
	seed(value)
	var began := Time.get_ticks_msec()
	# Every seed starts from a new game.
	Game.erase_save_files()
	Game.save = Game._fresh.duplicate(true)
	Game.brave = false
	Game.in_hub = false
	Game.skip_title = false
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main.tscn")
	await _frames(30)
	Game.start_level()
	await _frames(10)
	var most_nodes := 0.0
	var failed_before := _failed
	_failed = false
	for second in range(1, SECONDS + 1):
		_second = second
		for step in STEPS_PER_SECOND:
			await _step()
		for finger: int in _held.keys():
			_lift(finger, false)
		await _frames(2)
		_check_released("after all fingers were lifted")
		_check_player()
		var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		if second == 1:
			most_nodes = nodes * 1.5 + 400.0
		elif nodes > most_nodes:
			_fail("nodes", "%d nodes, more than %d" % [nodes, most_nodes])
		var place := "%s/%s" % [Game.State.keys()[Game.state], _overlay()]
		_seen[place] = int(_seen.get(place, 0)) + 1
		await _way_out()
		for text in _errors.found:
			_fail(text, text)
		_errors.found.clear()
	print("seed %d: %s, %.0f s" % [value, "FAIL" if _failed else "ok", (Time.get_ticks_msec() - began) * 0.001])
	_failed = _failed or failed_before


func _fail(key: String, what: String) -> void:
	_failed = true
	if not _told.has(key):
		_told[key] = true
		print("FAIL seed %d second %d: %s" % [_seed, _second, what])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _hud() -> CanvasLayer:
	var main := get_tree().current_scene
	return main.get_node_or_null("Hud") if is_instance_valid(main) else null


func _overlay() -> String:
	var hud := _hud()
	return String(hud.get(&"_overlay")) if hud else ""


## Buttons that may not be pressed by chance.
func _guard() -> void:
	var hud := _hud()
	if hud == null or not hud.is_node_ready():
		return
	var forbidden: Array = [hud.title_room_button, hud.pause_room_button,
		hud.save_code_view.copy_button, hud.save_code_view.paste_button,
		hud.settings_view.actions.get("erase_progress")]
	for button: Variant in forbidden:
		if is_instance_valid(button):
			button.disabled = true
	if hud.confirm_card.get(&"_kind") == "erase_progress":
		hud.confirm_card.yes_button.disabled = true


# --- one step of 100 ms ----------------------------------------------------

## Always six draws, so that a seed gives the same list of steps again.
func _step() -> void:
	var draws: Array[float] = []
	for i in 6:
		draws.append(_rng.randf())
	var kind := _kind(draws[0])
	var view := get_viewport().get_visible_rect().size
	var from := Vector2(draws[1], draws[2]) * view
	var to := Vector2(draws[3], draws[4]) * view
	var done := 0
	_count[kind] = int(_count.get(kind, 0)) + 1
	match kind:
		"tap":
			var finger := _free_finger()
			_touch(finger, from, true)
			await _frames(2)
			done = 2
			_touch(finger, from, false)
		"swipe":
			var finger := _free_finger()
			_touch(finger, from, true)
			var last := from
			for i in range(1, 6):
				await _frames(1)
				var at := from.lerp(to, i / 5.0)
				_drag(finger, at, at - last)
				last = at
			await _frames(1)
			done = 6
			_touch(finger, last, false)
		"button":
			var buttons := _buttons()
			if not buttons.is_empty():
				var at := _centre(buttons[int(draws[5] * buttons.size()) % buttons.size()])
				var finger := _free_finger()
				_touch(finger, at, true)
				await _frames(2)
				done = 2
				_touch(finger, at, false)
		"back":
			_back(true)
			await _frames(2)
			done = 2
			_back(false)
		"hold":
			var finger := int(draws[5] * 4.0)
			if not _held.has(finger):
				done = 1
				await _hold(finger, draws)
			elif draws[3] < 0.5:
				var at := (Vector2(_held[finger]) + (to - view * 0.5) * 0.3).clamp(Vector2.ZERO, view)
				_drag(finger, at, at - Vector2(_held[finger]))
				_held[finger] = at
			else:
				_lift(finger, false)
		"cancel":
			if _held.is_empty():
				var finger := _free_finger()
				_touch(finger, from, true)
				await _frames(2)
				done = 2
				_touch(finger, from, false, true)
			else:
				_lift(_held.keys()[int(draws[5] * _held.size()) % _held.size()], true)
		"focus":
			await _lose_focus(draws)
			done = 3
		"pause":
			get_tree().notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
			await _frames(3)
			done = 3
			get_tree().notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	await _frames(maxi(FRAMES_PER_STEP - done, 0))


func _kind(draw: float) -> String:
	var total := 0
	for share: int in KINDS.values():
		total += share
	var left := draw * total
	for kind: String in KINDS:
		left -= KINDS[kind]
		if left < 0.0:
			return kind
	return "tap"


## Puts a finger down to stay: often on a game button or as a pushed stick, so that something is
## really held.
func _hold(finger: int, draws: Array[float]) -> void:
	var view := get_viewport().get_visible_rect().size
	var at := Vector2(draws[1], draws[2]) * view
	var hud := _hud()
	var stick := false
	if draws[3] < 0.35 and hud and hud.touch.is_visible_in_tree():
		at = _centre(hud.touch.buttons[hud.touch.buttons.keys()[int(draws[4] * 3.0) % 3]])
	elif draws[3] < 0.7:
		at = Vector2(0.05 + 0.35 * draws[1], 0.3 + 0.65 * draws[2]) * view
		stick = true
	_touch(finger, at, true)
	_held[finger] = at
	await _frames(1)
	if stick:
		var pushed := at + Vector2.from_angle(draws[4] * TAU) * 100.0
		_drag(finger, pushed, pushed - at)
		_held[finger] = pushed


## The app loses the focus with fingers down and never hears that they were lifted: nothing may
## stay pressed. Then the focus comes back, and the late cancel of the system with it.
func _lose_focus(draws: Array[float]) -> void:
	# Mostly with a thumb on the stick: the case that matters.
	if _held.is_empty() and draws[5] < 0.75:
		await _hold(0, draws)
		await _frames(1)
	for action in ACTIONS:
		if Input.is_action_pressed(action):
			_count["focus lost while pressed"] = int(_count.get("focus lost while pressed", 0)) + 1
			break
	get_tree().notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check_released("at once after the app lost the focus")
	await _frames(3)
	get_tree().notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	for finger: int in _held.keys():
		_lift(finger, true)


# --- input -----------------------------------------------------------------

func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _touch(finger: int, at: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = get_viewport().get_final_transform() * at
	event.pressed = pressed
	event.canceled = canceled
	_send(event)


func _drag(finger: int, at: Vector2, moved: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = get_viewport().get_final_transform() * at
	event.relative = get_viewport().get_final_transform().basis_xform(moved)
	_send(event)


func _lift(finger: int, canceled: bool) -> void:
	_touch(finger, _held[finger], false, canceled)
	_held.erase(finger)


## The lowest finger that is not down, as a phone numbers them.
func _free_finger() -> int:
	var finger := 0
	while _held.has(finger):
		finger += 1
	return finger


func _back(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = pressed
	_send(event)


func _centre(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _buttons() -> Array:
	_guard()
	var view := get_viewport().get_visible_rect()
	return get_tree().root.find_children("*", "BaseButton", true, false).filter(
			func(button: BaseButton) -> bool:
				return button.is_visible_in_tree() and not button.disabled and view.has_point(_centre(button)))


# --- checks ----------------------------------------------------------------

func _check_released(when: String) -> void:
	for action in ACTIONS:
		if Input.is_action_pressed(action):
			_fail("pressed " + action + when, "%s still pressed %s" % [action, when])


func _check_player() -> void:
	var player: Node3D = Game.player if is_instance_valid(Game.player) else null
	if player == null or not player.is_inside_tree():
		return
	var at := player.global_position
	if not at.is_finite() or at.y <= Game.kill_y - 5.0:
		_fail("player", "player at %s, kill height %.1f" % [at, Game.kill_y])


func _home() -> bool:
	return (Game.state == Game.State.PLAYING or Game.state == Game.State.TITLE) and _overlay() == "" \
			and _hud() != null


## Back to the game or the title with close presses only: back in an open page, "go on" in the pause
## menu, "menu" on the result card.
func _way_out() -> void:
	for i in MOST_CLOSES:
		if _home():
			return
		var hud := _hud()
		var button: BaseButton = null
		if hud and _overlay() == "" and Game.state == Game.State.PAUSED:
			button = hud.resume_button
		elif hud and _overlay() == "" and Game.state == Game.State.WON:
			button = hud.menu_button
		if button and button.is_visible_in_tree():
			_touch(0, _centre(button), true)
			await _frames(2)
			_touch(0, _centre(button), false)
		else:
			_back(true)
			await _frames(2)
			_back(false)
		await _frames(20)
	if not _home():
		_fail("stuck", "still in %s with page \"%s\" after %d close presses"
				% [Game.State.keys()[Game.state], _overlay(), MOST_CLOSES])
