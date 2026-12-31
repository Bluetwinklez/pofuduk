extends Node
## HUD, menus, touch controls and sound, without the level or the player.

const HudScript := preload("res://scripts/hud.gd")

var hud: CanvasLayer
var tc: Control
var fails := 0
var looks: Array[Vector2] = []
var saved_file := ""
var had_file := false


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


## Local point of a control -> viewport pixels, like a real touch position.
func at(control: Control, local: Vector2) -> Vector2:
	return control.get_global_transform() * local


func centre(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	tc._input(ev)


func drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	tc._input(ev)


## Through the whole engine input pipeline (window pixels), like a browser tap.
func real_tap(pos: Vector2, index := 0) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = index
		ev.position = get_viewport().get_final_transform() * pos
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames()


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	had_file = FileAccess.file_exists(Game.SAVE_PATH)
	if had_file:
		saved_file = FileAccess.get_file_as_string(Game.SAVE_PATH)
	var saved := Game.save.duplicate(true)
	Game.save.level = Game.LEVELS[0].id
	Game.save.levels = {}  # no treasures: frog, fox and penguin are locked
	Game.look_input.connect(func(d: Vector2) -> void: looks.append(d))

	test_sfx()
	Game.reset_run()
	Game.register_friend()
	get_window().size = Vector2i(1280, 720)
	hud = HudScript.new()
	add_child(hud)
	tc = hud.touch
	await frames(4)

	await test_title()
	await test_top_bar()
	await test_toasts()
	await test_touch()
	await test_pause()
	await test_result()
	await test_layout(Vector2i(1280, 720))
	await test_layout(Vector2i(2532, 1170))
	await test_layout(Vector2i(720, 1280))
	await test_touch()

	Game.save = saved
	if had_file:
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(saved_file)
	else:
		Game.erase_save_files()
	print("C_UI done, failures: ", fails)
	get_tree().quit(1 if fails else 0)


func test_sfx() -> void:
	print("[sfx]")
	print("  effects generated in %.1f ms" % Sfx.generation_msec)
	var names := ["jump", "land", "attack", "roll", "dive", "pound", "walljump", "grab", "hurt",
			"coin", "cage", "friend", "enemy", "spring", "checkpoint", "gate", "win", "click"]
	var bad: Array = []
	for n: String in names:
		var wav: AudioStreamWAV = Sfx.streams.get(StringName(n))
		if wav == null or wav.data.is_empty() or wav.get_length() < 0.03 or wav.get_length() > 1.3:
			bad.append("%s %.2f s" % [n, wav.get_length() if wav else 0.0])
			continue
		var peak := 0
		for i in range(0, wav.data.size(), 2):
			peak = maxi(peak, absi(wav.data.decode_s16(i)))
		if peak < 3000 or peak >= 32000:
			bad.append("%s peak %d" % [n, peak])
		Sfx.play(StringName(n))
	check(bad.is_empty(), "18 sounds have data, 0.03-1.3 s, audible, unclipped %s" % [bad])
	Sfx.play(&"no_such_sound")
	check(true, "unknown name ignored")
	var began := Time.get_ticks_usec()
	Sfx.finish_music()
	print("  music generated in %.1f ms (remaining bars)" % ((Time.get_ticks_usec() - began) / 1000.0))
	check(Sfx.music_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
			and Sfx.music_stream.loop_end == Sfx.music_stream.data.size() / 2,
			"music loops whole buffer, %.1f s" % Sfx.music_stream.get_length())


func test_title() -> void:
	print("[title]")
	check(hud.title_screen.visible and not hud.top_bar.visible and not tc.visible, "only title shown")
	check(not Sfx.music_player.playing, "no music before first play")
	Game.set_character("chick")
	check(hud.character_label.text == "Civciv", "name shows Civciv")
	await real_tap(centre(hud.next_button))
	check(Game.character_id() == "cat" and hud.character_label.text == "Kedi",
			"tap > picks Kedi (got %s)" % Game.character_id())
	var had_coat: bool = Game.has_coat("cat")
	await real_tap(centre(hud.coat_button))
	check(Game.has_coat("cat") != had_coat and Game.character_id() == "cat", "tap changes the coat under Kedi")
	await real_tap(centre(hud.coat_button))
	check(Game.has_coat("cat") == had_coat, "tap brings the original choice back")
	await real_tap(centre(hud.prev_button))
	await real_tap(centre(hud.prev_button))
	check(Game.shown_character_id() == "crocodile" and hud.character_label.text == "Timsah", "tap < wraps to Timsah")
	check(Game.character_id() == "chick" and hud.play_button.disabled, "Timsah is locked, Civciv stays chosen")
	await real_tap(centre(hud.next_button))
	var font: Font = hud.character_label.get_theme_font("font")
	var missing := ""
	for c in "çÇğĞıİöÖşŞüÜ•<>":
		if not font.has_char(c.unicode_at(0)):
			missing += c
	check(missing.is_empty(), "default font has Turkish glyphs %s" % missing)
	# Oyna reloads the scene as the village (tests/h_hub_flow.gd); here only this HUD exists.
	check(not hud.play_button.disabled, "Oyna is on again")
	Game.start_level()
	check(Game.state == Game.State.PLAYING, "level starts")
	check(hud.top_bar.visible and tc.visible and not hud.title_screen.visible, "playing UI shown")
	check(Sfx.music_player.playing, "music started")


func test_top_bar() -> void:
	print("[top bar]")
	Game.add_coins(3)
	check(hud.coin_label.text == "3", "coins 3")
	Game.register_friend()
	Game.rescue_friend()
	check(hud.friends_label.text == "1/2", "friends " + hud.friends_label.text)
	Game.damage(1)
	check(hud.hearts_view.count == 2 and hud.flash.modulate.a > 0.9, "heart lost, red flash")
	Game.heal(1)
	check(hud.hearts_view.count == 3, "heart healed")
	# The clock follows a signal, sent when a full second has passed.
	Game.time = 124.99
	await get_tree().create_timer(0.1).timeout
	check(hud.time_label.text == "02:05", "timer " + hud.time_label.text)


func test_toasts() -> void:
	print("[toasts]")
	Game.toast.emit("Bir")
	Game.toast.emit("İki")
	Game.toast.emit("Üç")
	var seen: Array[String] = []
	for i in 120:
		if hud.toast_panel.visible and (seen.is_empty() or seen.back() != hud.toast_label.text):
			seen.append(hud.toast_label.text)
		hud._update_toast(0.1)
	check(seen == ["Kapı için 2 dost daha", "Bir", "İki", "Üç"], "toasts in order %s" % [seen])
	check(not hud.toast_panel.visible, "toast gone afterwards")


func test_touch() -> void:
	print("[touch] viewport ", get_viewport().get_visible_rect().size)
	if Game.state != Game.State.PLAYING:
		Game.start_level()
	await frames()
	var origin := at(tc, Vector2(tc.size.x * 0.2, tc.size.y - 250.0))
	var k: float = hud.root.scale.x
	touch(0, origin, true)
	drag(0, origin + Vector2(-200, 0) * k)
	check(is_equal_approx(Input.get_action_strength("move_left"), 1.0)
			and not Input.is_action_pressed("move_right"), "drag left = full move_left")
	# The base has followed the thumb: a new touch starts from its own place again.
	touch(0, origin, false)
	touch(0, origin, true)
	k *= tc._unit
	drag(0, origin + Vector2(40, -40) * k)
	var right := Input.get_action_strength("move_right")
	check(right > 0.3 and right < 0.6 and Input.get_action_strength("move_forward") > 0.3
			and not Input.is_action_pressed("move_left"), "analog up-right %.2f" % right)
	drag(0, origin + Vector2(5, 3) * k)
	check(not Input.is_action_pressed("move_right"), "dead zone")
	drag(0, origin + Vector2(0, 90) * k)
	check(Input.is_action_pressed("move_back"), "drag down = move_back")
	touch(0, origin, false)
	var any := false
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		any = any or Input.is_action_pressed(a)
	check(not any, "lift releases stick")

	looks.clear()
	for action: StringName in tc.buttons:
		touch(1, centre(tc.buttons[action]), true)
		var held: bool = Input.is_action_pressed(action) and tc.buttons[action].down
		touch(1, centre(tc.buttons[action]), false)
		check(held and not Input.is_action_pressed(action), "button %s press/release" % action)
	touch(1, centre(tc.buttons[&"jump"]), true)
	drag(1, centre(tc.buttons[&"jump"]) + Vector2(-10, -300))
	check(not Input.is_action_pressed("jump"), "slide off releases jump")
	touch(1, Vector2.ZERO, false)
	check(looks.is_empty(), "buttons never move the camera")

	var free := at(tc, Vector2(tc.size.x * 0.7, tc.size.y * 0.35))
	touch(2, free, true)
	drag(2, free + Vector2(30, -12))
	check(looks.size() == 1 and looks[0].is_equal_approx(Vector2(30, -12)), "camera delta %s" % [looks])
	touch(2, free, false)

	looks.clear()
	touch(0, origin, true)
	drag(0, origin + Vector2(0, -90) * k)
	touch(1, centre(tc.buttons[&"jump"]), true)
	touch(2, free, true)
	drag(2, free + Vector2(8, 4))
	check(Input.is_action_pressed("move_forward") and Input.is_action_pressed("jump")
			and looks == [Vector2(8, 4)], "stick + jump + camera together")
	Game.set_paused(true)
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("jump")
			and tc._fingers.is_empty(), "leaving PLAYING releases everything")
	drag(2, free + Vector2(50, 50))
	check(looks.size() == 1, "no camera while paused")
	Game.set_paused(false)

	Input.action_press("jump")  # stands for the keyboard
	Game.set_paused(true)
	check(Input.is_action_pressed("jump"), "does not release actions it did not press")
	Input.action_release("jump")
	Game.set_paused(false)


func test_pause() -> void:
	print("[pause]")
	looks.clear()
	touch(0, at(tc, Vector2(tc.size.x * 0.2, tc.size.y - 250.0)), true)
	await real_tap(centre(hud.pause_button), 1)
	check(Game.state == Game.State.PAUSED and get_tree().paused and hud.pause_screen.visible,
			"second finger on pause button pauses")
	check(looks.is_empty(), "pause tap emits no look_input")
	check(Sfx.music_player.stream_paused, "music paused")
	Game.set_muted(false)
	hud._refresh_sound_button()
	await real_tap(centre(hud.sound_button))
	check(Game.save.muted and Sfx.muted and hud.sound_button.text == "Ses: Kapalı", "sound off")
	await real_tap(centre(hud.sound_button))
	check(not Game.save.muted and not Sfx.muted and hud.sound_button.text == "Ses: Açık", "sound on")
	await real_tap(centre(hud.resume_button))
	check(Game.state == Game.State.PLAYING and not get_tree().paused and not hud.pause_screen.visible,
			"Devam resumes")
	check(not Sfx.music_player.stream_paused, "music resumed")
	await real_tap(centre(hud.pause_button))
	check(Game.state == Game.State.PAUSED, "first finger / mouse on pause button pauses")
	Game.set_paused(false)
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await frames()
	check(Game.state == Game.State.PAUSED, "pause action pauses")
	ev = ev.duplicate()
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await frames()
	check(Game.state == Game.State.PLAYING, "pause action resumes")
	Input.action_release("pause")


func test_result() -> void:
	print("[result]")
	var words := ["", "Bronz", "Gümüş", "Altın"]
	for medal in 4:
		hud.show_result({"time": 61.0, "coins": 7, "friends": 2, "friends_total": 3,
				"medal": medal, "best_time": 59.0, "new_best": medal == 3})
		check(hud.medal_label.text == words[medal] and hud.medal_label.visible == (medal > 0)
				and hud.record_label.visible == (medal == 3), "medal %d -> '%s'" % [medal, words[medal]])
	check(hud.result_time.text == "Süre: 01:01.0" and hud.result_friends.text.ends_with("2/3")
			and hud.result_best.text.ends_with("00:59.0"), "result texts")
	Game.save.best_time = 0.0
	Game.save.levels = {}  # a record left by a bot run would make this "not a new best"
	Game.time = 100.0
	Game.complete_level()
	check(hud.result_screen.visible and hud.medal_label.text == "Altın" and hud.record_label.visible
			and not tc.visible, "complete_level shows result")
	await get_tree().create_timer(1.3).timeout
	check(is_equal_approx(hud.result_panel.scale.x, 1.0) and hud.next_level_button.has_focus(), "animation done, Sonraki bölüm focused")


func test_layout(window: Vector2i) -> void:
	get_window().size = window
	await frames(4)
	var view := get_viewport().get_visible_rect()
	print("[layout] window %s viewport %s ui scale %.1f" % [window, view.size, hud.root.scale.x])
	var groups := {}
	# title
	Game.state = Game.State.TITLE
	hud._on_state_changed(Game.state)
	tc._on_state_changed(Game.state)
	await frames(3)
	groups["title"] = [hud.wallet, hud.level_prev_button, hud.best_label.get_parent().get_parent(),
			hud.level_next_button, hud.prev_button, hud.character_label.get_parent().get_parent(), hud.next_button,
			hud.shop_button, hud.play_button, hud.settings_button, hud.total_panel]
	check_rects("title", groups.title, view)
	hud._open_overlay("shop")
	await frames(3)
	var shop: Array = [hud.wallet, hud.wardrobe._frame, hud.wardrobe.scroll,
		hud.shop_back_button, hud.wardrobe.clear_button]
	shop.append_array(hud.wardrobe.tabs)
	check_rects("shop", shop, view)
	hud.close_overlay()
	hud._open_overlay("settings")
	await frames(30)  # the panel has popped up
	for i in hud.settings_view.pages.size():
		hud.settings_view.turn_to(i)
		await frames(3)
		var settings: Array = [hud.settings_back_button]
		settings.append_array(hud.settings_view.tabs)
		settings.append_array(hud.settings_view.pages[i].find_children("*", "Button", true, false))
		check_rects("settings %d" % (i + 1), settings, view)
	check_rects("settings panel", [hud.settings_panel], view)
	hud.close_overlay()
	Game.start_level()
	Game.toast.emit("Kapıyı açmak için üç dost kurtar!")
	await frames(3)
	check_rects("playing", [hud.treasure_view, hud.hearts_view, hud.coin_label.get_parent(), hud.friends_label,
			hud.time_label, hud.pause_button, hud.toast_panel, tc.buttons[&"jump"],
			tc.buttons[&"attack"], tc.buttons[&"roll"], tc.stick_base], view)
	Game.set_paused(true)
	await frames(3)
	check_rects("pause", [hud.pause_treasure_label.get_parent(), hud.resume_button, hud.restart_button, hud.pause_hub_button, hud.pause_settings_button, hud.sound_button], view)
	Game.set_paused(false)
	hud.show_result({"time": 61.0, "coins": 7, "friends": 2, "friends_total": 3, "medal": 3,
			"best_time": 59.0, "new_best": true})
	await get_tree().create_timer(0.6).timeout
	check_rects("result", [hud.result_panel], view)
	check_rects("result stars", hud.result_stars + [hud.medal_disc, hud.result_time, hud.result_treasure_label.get_parent(), hud.next_level_button], view)
	check_rects("result buttons", [hud.next_level_button, hud.result_hub_button, hud.again_button, hud.menu_button], view)
	hud._on_state_changed(Game.State.PLAYING)


func check_rects(label: String, controls: Array, view: Rect2) -> void:
	var problems: Array = []
	for i in controls.size():
		var a: Rect2 = controls[i].get_global_rect()
		if not view.grow(0.5).encloses(a):
			problems.append("%d off screen %s" % [i, a])
		for j in range(i + 1, controls.size()):
			if a.grow(-1.0).intersects(controls[j].get_global_rect()):
				problems.append("%d overlaps %d" % [i, j])
	check(problems.is_empty(), "%s: on screen, no overlap %s" % [label, problems])
