extends Node

const MIN_SESSION := 2
const MIN_LEVELS_EVER := 3
const LEVELS_BETWEEN := 2
const GAP_MSEC := 180000
const START_GAP_MSEC := 90000
const SESSION_CAP := 4
const DAY_CAP := 8
const AD_MAX_AGE_MSEC := 3300000
const SHOW_TIMEOUT_MSEC := 4000
const CLOSE_TIMEOUT_MSEC := 120000
const TEST_INTERSTITIAL := "ca-app-pub-3940256099942544/4411468910"
const TEST_PUBLISHER := "3940256099942544"
const KIND := &"interstitial"

var backend: Object
var showing := false
var levels := 0
var shown_session := 0
var foreground_at := Time.get_ticks_msec()
var closed_at := -GAP_MSEC
var background := false
var loaded_at := -1
var retry_at := 0
var retry_delay := 30000
var loading := false
var deadline := 0
var _shown := false
var _paused := false
var _then: Callable
var _selftest := false
var _title_at := -1
var _selftest_showing := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Game.level_completed.connect(_on_level_completed)
	Game.state_changed.connect(_on_state_changed)
	if Game._is_test_run() or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var data: Dictionary = Game.save.ads
	data.sessions = int(data.get("sessions", 0)) + 1
	_reset_day()
	Game._save()
	backend = _make_backend()
	if backend:
		_selftest = mode() == "test" and ProjectSettings.get_setting("pofuduk/ads_selftest", false)
		_connect_backend()
		backend.start({"mode": mode()})
		_on_state_changed(Game.state)
	else:
		set_process(false)


func mode() -> String:
	var value: String = ProjectSettings.get_setting("pofuduk/ads_mode", "off")
	return "test" if value == "live" and OS.is_debug_build() else value


func unit_id(kind: StringName) -> String:
	if kind != KIND:
		return ""
	if mode() == "test":
		return TEST_INTERSTITIAL
	return ProjectSettings.get_setting("pofuduk/ads_interstitial", "") if mode() == "live" else ""


func _ids_fit_mode() -> bool:
	return mode() == "test" or (mode() == "live" and _valid_live_id(unit_id(KIND)))


func _valid_live_id(id: String) -> bool:
	return not id.strip_edges().is_empty() and not id.contains(TEST_PUBLISHER)


func _make_backend() -> Object:
	if OS.get_name() != "iOS" or Game._is_test_run() or DisplayServer.get_name() == "headless":
		return null
	if not Engine.has_singleton("PoingGodotAdMob") or not _ids_fit_mode():
		return null
	if Game.save.ads.get("sessions", 0) < MIN_SESSION:
		return null
	return load("res://scripts/ads_ios.gd").new()


func _connect_backend() -> void:
	backend.loaded.connect(_loaded)
	backend.load_failed.connect(_load_failed)
	backend.shown.connect(_on_shown)
	backend.show_failed.connect(func(_kind: StringName) -> void: _finish(&"failed"))
	backend.closed.connect(_finish)


func _reset_day() -> void:
	var data: Dictionary = Game.save.ads
	var today := Time.get_date_string_from_system()
	if data.get("day") != today:
		data.day = today
		data.shown_day = 0


func _solo() -> bool:
	return not Game.brave and not Game.room_active and Game.room_place.is_empty()


func _on_level_completed(_stats: Dictionary) -> void:
	if not _solo() or Game.in_hub or (Game._is_test_run() and not backend):
		return
	levels += 1
	var data: Dictionary = Game.save.ads
	data.levels = int(data.get("levels", 0)) + 1
	_reset_day()
	Game._save()


func _ready_ad(now: int) -> bool:
	return backend != null and loaded_at >= 0 and now - loaded_at <= AD_MAX_AGE_MSEC and backend.is_ready(KIND)


func can_break() -> bool:
	var now := Time.get_ticks_msec()
	var data: Dictionary = Game.save.ads
	return Game.state == Game.State.WON and not Game.in_hub and _solo() and not background and not showing \
			and data.get("sessions", 0) >= MIN_SESSION and data.get("levels", 0) >= MIN_LEVELS_EVER \
			and levels >= LEVELS_BETWEEN and now - closed_at >= GAP_MSEC and now - foreground_at >= START_GAP_MSEC \
			and shown_session < SESSION_CAP and (data.get("day") != Time.get_date_string_from_system() or data.get("shown_day", 0) < DAY_CAP) \
			and _ready_ad(now)


func level_break(then: Callable) -> void:
	if can_break():
		_show(then)
	else:
		then.call()


func _show(then: Callable) -> void:
	Game._save_if_changed()
	_then = then
	showing = true
	_shown = false
	loaded_at = -1
	_paused = get_tree().paused
	get_tree().paused = true
	AudioServer.set_bus_mute(0, true)
	backend.set_muted(Game.save.muted)
	deadline = Time.get_ticks_msec() + SHOW_TIMEOUT_MSEC
	backend.show(KIND)


func _on_shown(_kind: StringName) -> void:
	if not showing or _shown:
		return
	_shown = true
	deadline = Time.get_ticks_msec() + CLOSE_TIMEOUT_MSEC
	if _selftest_showing:
		print("ads: shown")


func _finish(_kind: StringName) -> void:
	if not showing:
		return
	showing = false
	if _kind == &"timeout" and backend.has_method("discard"):
		backend.discard()
	if _shown:
		_reset_day()
		var data: Dictionary = Game.save.ads
		data.shown_day = int(data.get("shown_day", 0)) + 1
		shown_session += 1
		levels = 0
		closed_at = Time.get_ticks_msec()
	if _selftest_showing:
		_selftest_showing = false
		if _shown and _kind == KIND:
			print("ads: closed")
	AudioServer.set_bus_mute(0, Game.save.muted)
	get_tree().paused = _paused
	Game._save()
	var then := _then
	_then = Callable()
	_on_state_changed(Game.state)
	then.call()


func _loaded(_kind: StringName) -> void:
	loading = false
	loaded_at = Time.get_ticks_msec()
	retry_delay = 30000
	if _selftest and _title_at != -2:
		print("ads: loaded")


func _load_failed(_kind: StringName) -> void:
	loading = false
	retry_at = Time.get_ticks_msec() + retry_delay
	retry_delay = mini(retry_delay * 2, 600000)


func _on_state_changed(state: int) -> void:
	if not backend or background or showing or loading or (state == Game.State.PLAYING and not Game.in_hub):
		return
	var now := Time.get_ticks_msec()
	if _selftest and _title_at == -1 and state == Game.State.TITLE and not Game.in_hub:
		_title_at = now
	if now >= retry_at and not _ready_ad(now):
		loaded_at = -1
		loading = true
		backend.load_ad(KIND, unit_id(KIND))


func _process(_delta: float) -> void:
	if not backend or background:
		return
	var now := Time.get_ticks_msec()
	if showing:
		if now >= deadline:
			_finish(&"timeout")
		return
	if _selftest and _title_at >= 0 and now - _title_at >= 20000 and Game.state == Game.State.TITLE and not Game.in_hub and _solo() and _ready_ad(now):
		_selftest_showing = true
		_title_at = -2
		_show(func() -> void: pass)
	elif not loading and (loaded_at < 0 or now - loaded_at > AD_MAX_AGE_MSEC) and now >= retry_at:
		_on_state_changed(Game.state)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		background = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		background = false
		foreground_at = Time.get_ticks_msec()
		if showing and _shown:
			deadline = foreground_at + CLOSE_TIMEOUT_MSEC
