extends Node

class Backend extends RefCounted:
	signal loaded(kind: StringName)
	signal load_failed(kind: StringName)
	signal shown(kind: StringName)
	signal show_failed(kind: StringName)
	signal closed(kind: StringName)

	var available := true
	var loads := 0
	var shows := 0
	var muted := false
	var saved := false

	func start(_config: Dictionary) -> void:
		pass

	func load_ad(_kind: StringName, _id: String) -> void:
		loads += 1

	func is_ready(_kind: StringName) -> bool:
		return available

	func show(_kind: StringName) -> void:
		shows += 1
		available = false
		var data: Variant = Game._read_save(Game.SAVE_PATH)
		saved = data != null and data.ads.levels == 3

	func set_muted(value: bool) -> void:
		muted = value

	func privacy_options_needed() -> bool:
		return false

	func show_privacy_options() -> void:
		pass


var calls := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func proceed() -> void:
	calls += 1


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var path := Game.SAVE_PATH
	Game.SAVE_PATH += ".ads_flow"
	var saved := Game.save.duplicate(true)
	var fake := Backend.new()
	Game.state = Game.State.WON
	Game.save.ads = {"sessions": 2, "levels": 3}
	Ads._reset_day()
	Ads.foreground_at = -Ads.START_GAP_MSEC
	Ads.levels = 2
	Ads.level_break(proceed)
	check(calls == 1, "no backend")
	Ads.backend = fake
	Ads._connect_backend()
	Ads.level_break(proceed)
	check(calls == 2 and fake.shows == 0, "not loaded")
	for result in ["closed", "failed", "timeout", "missing_close"]:
		var before := calls
		var muted: bool = result == "closed"
		Game.save.muted = muted
		get_tree().paused = muted
		Ads.levels = 2
		Ads.closed_at = -Ads.GAP_MSEC
		fake.available = true
		fake.loaded.emit(Ads.KIND)
		Game._unsaved = true
		Ads.level_break(proceed)
		check(fake.saved and fake.muted == muted and get_tree().paused and AudioServer.is_bus_mute(0), "before show")
		check(calls == before and Ads.showing, "waiting")
		if result == "closed" or result == "missing_close":
			fake.shown.emit(Ads.KIND)
		if result == "closed":
			fake.closed.emit(Ads.KIND)
		elif result == "failed":
			fake.show_failed.emit(Ads.KIND)
		else:
			var limit := Ads.CLOSE_TIMEOUT_MSEC if result == "missing_close" else Ads.SHOW_TIMEOUT_MSEC
			check(abs(Ads.deadline - Time.get_ticks_msec() - limit) < 100, "watch duration")
			Ads.deadline = 0
			Ads._process(0)
		fake.closed.emit(Ads.KIND)
		check(calls == before + 1 and not Ads.showing, result)
		check(get_tree().paused == muted and AudioServer.is_bus_mute(0) == muted, "restored")
	check(Ads.shown_session == 2 and Game.save.ads.shown_day == 2, "only shown ads count")
	for delay in [30000, 60000, 120000, 240000, 480000, 600000, 600000]:
		fake.load_failed.emit(Ads.KIND)
		check(abs(Ads.retry_at - Time.get_ticks_msec() - delay) < 100, "retry")
		Ads.retry_at = 0
		var before := fake.loads
		Ads._notification(NOTIFICATION_APPLICATION_PAUSED)
		Ads._process(0)
		Ads._notification(NOTIFICATION_APPLICATION_RESUMED)
		Game.state = Game.State.PLAYING
		Ads._process(0)
		check(fake.loads == before, "no load in background or play")
		Game.state = Game.State.PAUSED
		Ads._process(0)
		check(fake.loads == before + 1, "retry in pause")
	Ads.backend = null
	get_tree().paused = false
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	AudioServer.set_bus_mute(0, saved.muted)
	print("RESULT ads_flow failures ", failures)
	get_tree().quit(failures)
