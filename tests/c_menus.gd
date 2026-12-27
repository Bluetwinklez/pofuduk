extends Node
## Menus on top of the real main scene, pressed with touch events: level choice, hat shop,
## settings, result buttons. Level changes reload main.tscn; this node sits beside it.
## With a folder as user argument (needs a window, not --headless) it also saves pictures:
## ... res://tests/c_menus.tscn -- C:/some/folder

var fails := 0
var folder := ""
var hud: CanvasLayer


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func tap(control: Control) -> void:
	check(control.is_visible_in_tree(), "pressing a visible control " + _describe(control))
	var centre := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = get_viewport().get_final_transform() * centre
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames(2)


func _describe(control: Control) -> String:
	return "'%s'" % (control as Button).text if control is Button else str(control.name)


## Waits until a reload has put a new main scene in place.
func reloaded(old: int) -> void:
	for i in 300:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if scene and scene.get_instance_id() != old and scene.has_node("Hud"):
			break
	await frames(10)
	hud = get_tree().current_scene.get_node("Hud")
	check(get_tree().current_scene.get_instance_id() != old, "scene reloaded")


func tap_and_reload(control: Control) -> void:
	var old := get_tree().current_scene.get_instance_id()
	await tap(control)
	await reloaded(old)


func shot(name: String) -> void:
	if folder == "":
		return
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var view := get_viewport().get_visible_rect().size
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s_%dx%d.png" % [folder, name, image.get_width(), image.get_height()])
	print("  picture %s %dx%d (canvas %s)" % [name, image.get_width(), image.get_height(), view])


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
		DirAccess.make_dir_recursive_absolute(folder)
	else:
		get_window().size = Vector2i(1280, 720)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"level": Game.LEVELS[0].id, "levels": {}, "bank": 0, "hats": [], "hat": "",
			"sensitivity": 1.0, "quality": 1, "music": 1.0, "sound": 1.0, "muted": false}, true)
	Game.apply_settings()
	await frames(1)
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await frames(30)
	hud = main.get_node("Hud")

	await test_levels()
	await test_shop()
	await test_settings()
	await test_result()
	await test_stars()

	Game.save = saved
	Game._save()
	Game.apply_settings()
	check(Game.save.level == saved.level, "level put back")
	print("C_MENUS done, failures: ", fails)
	get_tree().paused = false
	get_tree().quit(1 if fails else 0)


## A title card only changes the choice: the same scene stays.
func tap_in_place(control: Control) -> void:
	var old := get_tree().current_scene.get_instance_id()
	await tap(control)
	await frames(10)
	check(get_tree().current_scene.get_instance_id() == old, "scene kept")


func test_levels() -> void:
	print("[levels]")
	var first: String = Game.LEVELS[0].id
	var second: String = Game.LEVELS[1].id
	check(hud.level_label.text == Game.level_name(first) and hud.best_label.text == "Henüz bitmedi"
			and not hud.lock_icon.visible, "title names level 1, no record, no lock")
	Game.save.levels = {second: {"best_time": 83.0, "best_friends": 3, "medal": 2, "done": true}}
	await tap_in_place(hud.level_next_button)
	check(Game.level_id() == second and Game.state == Game.State.TITLE, "> loads level 2, title")
	check(hud.level_label.text == Game.level_name(second)
			and hud.best_label.text == "En iyi: 01:23  •  Gümüş", hud.best_label.text)
	await shot("title_record")
	await tap_in_place(hud.level_prev_button)
	check(Game.level_id() == first and hud.level_label.text == Game.level_name(first), "< goes back")


func shows(text: String, disabled: bool, what: String) -> void:
	var button: Button = hud.hat_action_button
	check(button.text == text and button.disabled == disabled,
			"%s: '%s' disabled=%s" % [what, button.text, button.disabled])


func test_shop() -> void:
	print("[shop]")
	await shot("title")
	await tap(hud.shop_button)
	check(hud.shop_screen.visible and not hud.title_screen.visible and hud.wallet.visible, "shop open")
	shows("Takılı", true, "no hat")
	await tap(hud.hat_next_button)
	check(hud.hat_name_label.text == "Kasket", "browse to Kasket")
	shows("Yetersiz altın", true, "empty wallet")
	await tap(hud.hat_action_button)
	check(not Game.owns_hat("cap") and Game.bank() == 0 and Game.hat_id() == "", "refused")
	await shot("shop_poor")
	Game.save.bank = 100
	Game.bank_changed.emit(100)
	await frames()
	check(hud.wallet_label.text == "100", "wallet follows bank_changed")
	shows("Satın al: 40", false, "enough coins")
	await shot("shop_buy")
	await tap(hud.hat_action_button)
	check(Game.owns_hat("cap") and Game.hat_id() == "cap" and Game.bank() == 60
			and hud.wallet_label.text == "60", "bought and worn, 60 left")
	shows("Takılı", true, "after buying")
	await tap(hud.hat_next_button)
	check(Game.hat_id() == "cap", "browsing an unowned hat does not wear it")
	await tap(hud.hat_next_button)
	shows("Satın al: 60", false, "Hasır exactly affordable")
	await tap(hud.hat_next_button)
	shows("Yetersiz altın", true, "Çiçek Tacı too dear")
	await tap(hud.hat_prev_button)
	await tap(hud.hat_prev_button)
	await tap(hud.hat_prev_button)
	await tap(hud.hat_prev_button)
	check(hud.hat_name_label.text == "Şapkasız", "back to no hat")
	shows("Çıkar", false, "can be taken off")
	await tap(hud.hat_action_button)
	check(Game.hat_id() == "", "hat taken off")
	await tap(hud.hat_next_button)
	shows("Tak", false, "owned cap")
	await tap(hud.hat_action_button)
	check(Game.hat_id() == "cap" and Game.bank() == 60, "cap worn again, free")
	await tap(hud.hat_prev_button)
	await tap(hud.hat_prev_button)
	check(hud.hat_name_label.text == "Kuş Yuvası", "wraps to the last hat, the one from the album")
	await tap(hud.shop_back_button)
	check(hud.title_screen.visible and not hud.shop_screen.visible, "Geri to title")


func test_settings() -> void:
	print("[settings]")
	await tap(hud.settings_button)
	check(hud.settings_screen.visible and not hud.title_screen.visible, "settings open from title")
	hud.settings_view.show_row("sensitivity")
	await get_tree().process_frame
	await tap(hud.plus_buttons["sensitivity"])
	check(is_equal_approx(Game.setting("sensitivity"), 1.2)
			and hud.value_labels["sensitivity"].text == "1.2", "sensitivity + = %s" % Game.setting("sensitivity"))
	for i in 6:
		await tap(hud.minus_buttons["sensitivity"])
	check(is_equal_approx(Game.setting("sensitivity"), 0.4)
			and hud.minus_buttons["sensitivity"].disabled, "sensitivity stops at 0.4")
	hud.settings_view.show_row("quality")
	await get_tree().process_frame
	for i in 3:
		await tap(hud.quality_buttons[i])
		check(Game.setting("quality") == i, "quality %d" % i)
	await tap(hud.quality_buttons[0])
	check(Game.setting("quality") == 0, "quality back to 0")
	hud.settings_view.show_row("music")
	await get_tree().process_frame
	for key in ["music", "sound"]:
		check(hud.plus_buttons[key].disabled, key + " + off at full")
		for i in 3:
			await tap(hud.minus_buttons[key])
		check(is_equal_approx(Game.setting(key), 0.7) and hud.value_labels[key].text == "%70",
				"%s - = %s" % [key, Game.setting(key)])
		await tap(hud.plus_buttons[key])
		check(is_equal_approx(Game.setting(key), 0.8), key + " +")
	await shot("settings")
	await tap(hud.settings_back_button)
	check(hud.title_screen.visible, "Geri to title")

	# Oyna leads to the village (tests/h_hub_flow.gd); this starts the level itself.
	Game.start_level()
	await frames(20)
	await tap(hud.pause_button)
	check(Game.state == Game.State.PAUSED, "paused")
	await shot("pause")
	await tap(hud.pause_settings_button)
	check(hud.settings_screen.visible and not hud.pause_screen.visible and get_tree().paused,
			"settings from pause, still paused")
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "pause"
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames()
	check(hud.pause_screen.visible and not hud.settings_screen.visible
			and Game.state == Game.State.PAUSED, "pause key leaves settings, not the pause")
	await tap(hud.pause_settings_button)
	await tap(hud.settings_back_button)
	check(hud.pause_screen.visible and not hud.wallet.visible, "Geri to pause")
	await tap(hud.resume_button)
	check(Game.state == Game.State.PLAYING, "resumed")


func filled(stars: Array) -> Array:
	return stars.map(func(s) -> bool: return s.filled)


func set_record(stars: int) -> void:
	Game.save.levels = {} if stars == 0 else {Game.level_id(): {"best_time": 101.0,
			"best_friends": 5, "medal": 2, "done": true, "stars": stars}}


## Runs on the title screen (test_result ends there).
func test_stars() -> void:
	print("[stars]")
	var other: String = Game.LEVELS[0].id if Game.level_id() != Game.LEVELS[0].id else Game.LEVELS[1].id
	var max_text := "/%d" % Game.max_stars()
	for bits: int in [0, 1, 5, 6, 7]:
		set_record(bits)
		hud._refresh_level()
		var want := [bits & 1 != 0, bits & 2 != 0, bits & 4 != 0]
		var count := want.count(true)
		check(filled(hud.title_stars) == want and hud.total_label.text == str(count) + max_text,
				"title record %d: stars %s total %s" % [bits, filled(hud.title_stars), hud.total_label.text])
	set_record(3)
	Game.save.levels[other] = {"best_time": 50.0, "done": true, "stars": 7}
	hud._refresh_level()
	check(hud.total_label.text == "5" + max_text, "total over two levels " + hud.total_label.text)
	set_record(0)
	hud._refresh_level()
	await shot("title_stars0")
	set_record(3)
	hud._refresh_level()
	await shot("title_stars2")

	Game.start_level()
	await frames(10)
	var saved_friends := [Game.friends_rescued, Game.friends_total]
	hud._toast_queue.clear()
	hud._toast_left = 0.0
	Game.friends_changed.emit(2, 3)
	check(hud._toast_left <= 0.0, "no toast while a friend is missing")
	Game.friends_changed.emit(3, 3)
	Game.friends_changed.emit(3, 3)
	var told := "Bütün arkadaşlar kurtuldu!"
	check(hud._toast_queue.count(told + " ★") + int(hud.toast_label.text == told and hud._toast_left > 0.0)
			== 1, "all friends toast queued once %s" % [hud._toast_queue])
	# The gate of the level may speak first; let the queue run up to our message.
	for i in 90:
		if hud.toast_label.text == told:
			break
		hud._update_toast(0.1)
	check(hud.toast_label.text == told and hud.toast_star.visible, "toast shows a drawn star")
	await shot("toast_friends")
	Game.friends_changed.emit(saved_friends[0], saved_friends[1])

	set_record(5)
	await tap(hud.pause_button)
	check(filled(hud.pause_stars) == [true, false, true], "pause line holds %s" % [filled(hud.pause_stars)])
	check(hud.pause_goal_labels.map(func(l) -> String: return l.text) == Array(Game.STAR_NAMES),
			"pause line names the three goals")
	await shot("pause_stars")
	await tap(hud.resume_button)

	# [stars this run, held, new]
	for c: Array in [[1, 1, 1], [1, 7, 0], [3, 7, 4], [1, 3, 0], [7, 7, 7], [0, 0, 0]]:
		hud.show_result({"time": 61.0, "coins": 7, "friends": 2, "friends_total": 3, "medal": 2,
				"best_time": 59.0, "new_best": false, "stars": c[0], "stars_best": c[1], "new_stars": c[2]})
		var held := [c[1] & 1 != 0, c[1] & 2 != 0, c[1] & 4 != 0]
		var fresh := [c[2] & 1 != 0, c[2] & 2 != 0, c[2] & 4 != 0]
		var marked: Array = hud.result_stars.map(func(s) -> bool: return s.fresh)
		check(filled(hud.result_stars) == held and marked == fresh,
				"result %s: filled %s new %s" % [c, filled(hud.result_stars), marked])
	hud._on_state_changed(Game.State.PLAYING)
	# Two new stars next to one held before, as the game itself reports it.
	set_record(1)
	Game.time = 100.0
	Game.friends_rescued = Game.friends_total
	Game.complete_level()
	var new_ones: Array = hud.result_stars.map(func(s) -> bool: return s.fresh)
	check(new_ones == [false, true, true] and filled(hud.result_stars) == [true, true, true],
			"complete_level: new %s" % [new_ones])
	await get_tree().create_timer(2.0).timeout
	check(hud.result_stars.all(func(s) -> bool: return not s.waiting and s.scale.is_equal_approx(Vector2.ONE)),
			"pop-in finished")
	await shot("result_stars")


func finish() -> void:
	Game.time = 100.0
	Game.complete_level()
	await get_tree().create_timer(1.2).timeout


func test_result() -> void:
	print("[result]")
	var first: String = Game.LEVELS[0].id
	var second: String = Game.LEVELS[1].id
	await finish()
	check(hud.next_level_button.visible and hud.next_level_button.has_focus(),
			"level 1 done: Sonraki bölüm shown and focused")
	await shot("result_next")
	await tap_and_reload(hud.next_level_button)
	check(Game.level_id() == second and Game.state == Game.State.PLAYING, "plays level 2")
	await finish()
	# More levels may follow level 2; the button only has to agree with that.
	check(hud.next_level_button.visible == (Game.next_level_id() != ""), "Sonraki bölüm matches next level")
	var current := Game.level_id()
	Game.save.level = Game.LEVELS[-1].id
	hud.show_result({"time": 100.0})
	await get_tree().create_timer(1.2).timeout
	check(not hud.next_level_button.visible and hud.again_button.has_focus(),
			"last level: no Sonraki bölüm")
	Game.save.level = current
	await shot("result_last")
	await tap_and_reload(hud.again_button)
	check(Game.level_id() == second and Game.state == Game.State.PLAYING, "Tekrar oyna restarts")
	await finish()
	await tap_and_reload(hud.menu_button)
	check(Game.level_id() == second and Game.state == Game.State.TITLE
			and hud.title_screen.visible, "Ana menü: title, same level")
	if folder != "":
		# No level can be locked today; this only shows how the lock would look.
		hud.lock_icon.visible = true
		await shot("title_lockmark")
