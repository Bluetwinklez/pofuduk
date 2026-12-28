extends Node

const Backend := preload("res://tests/ads_flow.gd").Backend
const Code := preload("res://scripts/save_code.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := Game.SAVE_PATH
	Game.SAVE_PATH += ".ads_rules"
	var saved := Game.save.duplicate(true)
	var data := {"sessions": 2, "levels": 3, "day": Time.get_date_string_from_system(), "shown_day": 0}
	Game.save.ads = data
	Game.state = Game.State.WON
	var fake := Backend.new()
	Ads.backend = fake
	Ads.levels = 2
	Ads.foreground_at = -Ads.START_GAP_MSEC
	Ads.loaded_at = Time.get_ticks_msec()
	check(Ads.can_break(), "eligible")
	for key in ["sessions", "levels", "shown_day"]:
		var old: int = data[key]
		data[key] = {"sessions": 1, "levels": 2, "shown_day": 8}[key]
		check(not Ads.can_break(), key)
		data[key] = old
	for key in ["brave", "room_active", "room_place"]:
		var old: Variant = Game.get(key)
		Game.set(key, "room" if key == "room_place" else true)
		check(not Ads.can_break(), key)
		Ads._on_level_completed({})
		check(Ads.levels == 2 and data.levels == 3, "excluded finish")
		Game.set(key, old)
	for state in [Game.State.TITLE, Game.State.PAUSED, Game.State.PLAYING]:
		Game.state = state
		check(not Ads.can_break(), "outside result")
	Game.state = Game.State.WON
	for key in ["levels", "shown_session", "foreground_at", "closed_at", "loaded_at", "background", "showing"]:
		var old: Variant = Ads.get(key)
		var now := Time.get_ticks_msec()
		Ads.set(key, {"levels": 1, "shown_session": 4, "foreground_at": now, "closed_at": now,
				"loaded_at": -1, "background": true, "showing": true}[key])
		check(not Ads.can_break(), key)
		Ads.set(key, old)
	fake.available = false
	check(not Ads.can_break(), "unavailable")
	fake.available = true
	check(not Ads._ready_ad(Ads.loaded_at + Ads.AD_MAX_AGE_MSEC + 1), "expired")
	check(Ads._ready_ad(Ads.loaded_at + Ads.AD_MAX_AGE_MSEC), "age boundary")
	data.day = "old"
	data.shown_day = 8
	Ads._reset_day()
	check(data.shown_day == 0 and data.sessions == 2 and data.levels == 3 and Ads.levels == 2, "day reset")
	Ads.backend = null
	check(not Ads.can_break(), "no backend")
	var mode := "pofuduk/ads_mode"
	var id := "pofuduk/ads_interstitial"
	var original_mode: String = ProjectSettings.get_setting(mode)
	var original_id: String = ProjectSettings.get_setting(id)
	ProjectSettings.set_setting(mode, "off")
	check(Ads.mode() == "off" and not Ads._ids_fit_mode(), "off")
	ProjectSettings.set_setting(mode, "test")
	check(Ads._ids_fit_mode() and Ads.unit_id(Ads.KIND) == Ads.TEST_INTERSTITIAL, "test")
	ProjectSettings.set_setting(mode, "live")
	for unit in ["", Ads.TEST_INTERSTITIAL, "unit"]:
		ProjectSettings.set_setting(id, unit)
		check(Ads._valid_live_id(unit) == (unit == "unit"), "live id")
		if OS.is_debug_build():
			check(Ads.mode() == "test" and Ads.unit_id(Ads.KIND) == Ads.TEST_INTERSTITIAL, "debug override")
		else:
			check(Ads._ids_fit_mode() == (unit == "unit"), "live guard")
	ProjectSettings.set_setting(mode, original_mode)
	ProjectSettings.set_setting(id, original_id)
	var code := Code.encode(Game.save)
	check(not code.is_empty() and not Code.decode(code).has("ads"), "local only")
	var tree := get_tree()
	Game.erase_progress()
	check(Game.save.ads == data, "kept on erase")
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	print("RESULT ads_rules failures ", failures)
	tree.quit(failures)
