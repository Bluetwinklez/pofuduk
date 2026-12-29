extends Node

const Hud := preload("res://scripts/hud.gd")
const Rows := preload("res://scripts/ui/setting_rows.gd")
const Backend := preload("res://tests/ads_flow.gd").Backend
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var path := Game.SAVE_PATH
	Game.SAVE_PATH += ".ads_ui"
	var saved := Game.save.duplicate(true)
	var url: String = ProjectSettings.get_setting("pofuduk/privacy_url")
	ProjectSettings.set_setting("pofuduk/privacy_url", "")
	check(not Rows.useful("ads_info"), "hidden without URL")
	ProjectSettings.set_setting("pofuduk/privacy_url", url)
	var fake := Backend.new()
	Game.save.ads = {"sessions": 2, "levels": 3}
	Game.save.level = Game.LEVELS[0].id
	Ads._reset_day()
	Ads.foreground_at = -Ads.START_GAP_MSEC
	Ads.levels = 2
	for size in [Vector2i(844, 390), Vector2i(1024, 768)]:
		get_window().size = size
		var safe := Rect2(Vector2(44, 0), Vector2(size) - Vector2(88, 21))
		Native.safe_area_source = func() -> Array: return [safe, size]
		Game.state = Game.State.TITLE
		var hud := Hud.new()
		add_child(hud)
		hud._open_overlay("settings")
		var view = hud.settings_view
		view.turn_to(Rows.page_of("ads_info"), false)
		var row: Button = view.actions.ads_info
		check(row.text == "Gizlilik politikası", "no word about ads without ads: " + row.text)
		row.pressed.emit()
		for i in 20:
			await get_tree().process_frame
		check(view.privacy_screen.visible and not view.privacy_text.visible and not view.privacy_options.visible, "privacy only")
		var scale: float = get_viewport().get_visible_rect().size.x / size.x
		var bounds: Rect2 = Rect2(safe.position * scale, safe.size * scale)
		check(bounds.grow(1).encloses(view.privacy_panel.get_global_rect()), "safe card")
		view.privacy_back.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		check(row.has_focus() and not view.privacy_screen.visible, "focus returned")
		hud.close_overlay()
		Game.state = Game.State.WON
		hud.show_result({"time": 61.0, "coins": 7, "friends": 2, "friends_total": 3, "medal": 3, "best_time": 59.0})
		for i in 20:
			await get_tree().process_frame
		check(bounds.grow(1).encloses(hud.result_panel.get_global_rect()), "safe result")
		check(not Ads.can_break(), "no backend")
		Ads.backend = fake
		Ads.loaded_at = Time.get_ticks_msec()
		check(Ads.can_break(), "ready on result")
		Ads.backend = null
		hud.queue_free()
		await get_tree().process_frame
	Native.safe_area_source = Callable()
	Ads.backend = fake
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	var scene := PackedScene.new()
	var empty := Node.new()
	scene.pack(empty)
	empty.free()
	# "Play again" loads the scene again, so it needs a file.
	var scene_path := "user://ads_ui_scene.tscn"
	ResourceSaver.save(scene, scene_path)
	tree.change_scene_to_file(scene_path)
	await tree.scene_changed
	var retry := Hud.new()
	tree.current_scene.add_child(retry)
	Game.state = Game.State.WON
	Ads.loaded_at = Time.get_ticks_msec()
	retry.again_button.pressed.emit()
	check(fake.shows == 0, "retry")
	await tree.scene_changed
	for key in ["next_level_button", "menu_button", "result_hub_button"]:
		Game.state = Game.State.WON
		Game.in_hub = false
		var hud := Hud.new()
		add_child(hud)
		var button: Button = hud.get(key)
		var count := fake.shows
		button.pressed.emit()
		button.pressed.emit()
		check(fake.shows == count + 1 and hud._leaving, key)
		Ads._then = Callable()
		Ads.showing = false
		Ads.loaded_at = Time.get_ticks_msec()
		fake.available = true
		get_tree().paused = false
		hud.queue_free()
		await get_tree().process_frame
	Ads.backend = null
	DirAccess.remove_absolute(scene_path)
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	AudioServer.set_bus_mute(0, saved.muted)
	print("RESULT ads_ui failures ", failures)
	get_tree().quit(failures)
