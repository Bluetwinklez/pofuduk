extends Node
## Treasures and locked animals in the menus of the real main scene, pressed with touch events.
## With a folder as user argument (needs a window, not --headless) it also saves pictures.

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
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = get_viewport().get_final_transform() * control.get_global_rect().get_center()
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames(2)


func shot(title: String, wait := 1.2) -> void:
	if folder == "":
		return
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("  picture ", title)


func filled(icons: Array) -> Array:
	return icons.map(func(s) -> bool: return s.filled)



func overlaps(controls: Array) -> Array:
	var problems := []
	var view := get_viewport().get_visible_rect()
	for i in controls.size():
		var a: Rect2 = controls[i].get_global_rect()
		if a.position.x < 59.0 or a.end.x > view.size.x - 59.0 or not view.encloses(a):
			problems.append("%d too near the edge %s" % [i, a])
		for j in range(i + 1, controls.size()):
			if a.grow(-1.0).intersects(controls[j].get_global_rect()):
				problems.append("%d overlaps %d" % [i, j])
	if not problems.is_empty():
		print(problems)
	return problems


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		get_window().size = Vector2i(1688, 780)
	else:
		folder = args[0]
	var saved := Game.save.duplicate(true)
	Game.save.level = "meadow"
	Game.save.levels = {"meadow": {"best_time": 83.0, "best_friends": 3, "medal": 2, "done": true, "stars": 3, "treasures": 5},
			"snow": {"best_time": 0.0, "stars": 0, "treasures": 2}}
	Game.save.character = "chick"
	await frames(1)
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await frames(30)
	hud = main.get_node("Hud")

	print("[title]")
	check(filled(hud.title_treasures) == [true, false, true], "marks of the record %s" % [filled(hud.title_treasures)])
	check(hud.total_treasure_label.text == "3/%d" % Game.max_treasures(), "total " + hud.total_treasure_label.text)
	check(not hud.play_button.disabled and not hud.character_lock.visible and not hud.character_need_row.visible, "Civciv is free")
	await tap(hud.prev_button)
	check(hud.character_label.text == "Timsah" and hud.character_lock.visible and hud.character_need_row.is_visible_in_tree()
			and hud.character_need.text == "7 hazine daha", "locked crocodile: '%s'" % hud.character_need.text)
	check(hud.play_button.disabled and hud.play_button.text == "Kilitli" and Game.character_id() == "chick", "Oyna is off, the save keeps Civciv")
	await tap(hud.play_button)
	check(Game.state == Game.State.TITLE, "tap on it starts nothing")
	check(overlaps([hud.level_prev_button, hud.best_label.get_parent().get_parent(), hud.level_next_button, hud.prev_button,
			hud.character_need_row.get_parent(), hud.next_button, hud.shop_button, hud.play_button, hud.settings_button,
			hud.total_panel, hud.wallet]).is_empty(), "title: no overlap, edges free")
	await shot("title_locked")
	await tap(hud.prev_button)
	check(hud.character_label.text == "Rakun" and hud.character_need.text == "5 hazine daha", "raccoon needs five more")
	await tap(hud.shop_button)
	check(Game.shown_character_id() == "chick", "the hat shop shows the animal that is played")
	await tap(hud.shop_back_button)
	check(hud.character_label.text == "Civciv" and not hud.play_button.disabled, "back from the shop with Civciv")
	Game.set_character("frog")
	await frames()
	check(Game.character_id() == "frog" and not hud.play_button.disabled and not hud.character_lock.visible, "frog is open with 3")
	await shot("title_frog")
	Game.set_character("chick")

	print("[playing]")
	# Oyna leads to the village (tests/h_hub_flow.gd); this starts the level itself.
	Game.start_level()
	await frames(10)
	check(Game.state == Game.State.PLAYING and filled(hud.treasure_slots) == [true, false, true], "counter %s" % [filled(hud.treasure_slots)])
	var touch: Control = hud.touch
	check(overlaps([hud.treasure_view, hud.hearts_view, hud.coin_label.get_parent(), hud.friends_label, hud.time_label,
			hud.pause_button]).is_empty(), "counter clear of the top row")
	var clear := true
	for control: Control in [hud.toast_panel, touch.stick_base] + touch.buttons.values():
		clear = clear and not hud.treasure_view.get_global_rect().intersects(control.get_global_rect())
	check(clear, "counter clear of toast, stick and buttons")
	hud._toast_queue.clear()
	hud._toast_left = 0.0
	Game.collect_treasure(1)
	check(filled(hud.treasure_slots) == [true, true, true], "third slot filled")
	var texts: Array = [hud.toast_label.text] + hud._toast_queue
	check(texts.has("Gizli hazine! 3/3") and texts.has("Yeni hayvan: Tilki!"), "toasts %s" % [texts])
	await shot("play_pickup", 0.15)
	await shot("play_hud", 1.0)
	await tap(hud.pause_button)
	check(filled(hud.pause_treasures) == [true, true, true] and hud.pause_treasure_label.text == "Gizli hazine: 3/3", hud.pause_treasure_label.text)
	await shot("pause")
	await tap(hud.resume_button)
	Game.save.levels.meadow.treasures = 3
	Game.time = 100.0
	Game.complete_level()
	check(filled(hud.result_treasures) == [true, true, false] and hud.result_treasure_label.text == "Gizli hazine: 2/3", hud.result_treasure_label.text)
	await shot("result", 2.0)

	Game.save = saved
	Game._save()
	print("RESULT treasure menus: ", "ok" if fails == 0 else "%d FAILED" % fails)
	get_tree().paused = false
	get_tree().quit(mini(fails, 1))
