extends Node
## The title that goes on screen before its world: the village follows in steps. A button that needs
## it and is pressed earlier waits and then acts by itself; the others act at once.

const Main := preload("res://scripts/main.gd")
const MainScene := preload("res://main.tscn")
const WAIT_FRAMES := 600

var _fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var saved := Game.save.duplicate(true)
	Game.save.character = "chick"
	Game.save.hub_seen = true
	Main.force_staged = true

	# Left alone: the card first, then the world.
	var main := _open()
	_check(main.get_node_or_null("Hud") != null and main.get_node_or_null("TitleScene") != null,
			"the card and the picture are there at once")
	_check(main.get_node_or_null("Level") == null and Game.player == null, "the world is not built yet")
	var frames := 0
	while not main._steps.is_empty() and frames < WAIT_FRAMES:
		await tree.process_frame
		frames += 1
	_check(main._steps.is_empty(), "every step is done (%d frames)" % frames)
	_check_world(main)
	var level := main.get_node("Level") as Node3D
	_check(not level.visible and Game.title_village == level and Game.state == Game.State.TITLE,
			"the village waits hidden behind the title")
	_check(get_viewport().get_camera_3d() == main._picture.camera, "the title keeps its own camera")
	_check(main._hud._preview_light != null, "the chosen animal is lit")
	await _close(main)

	# Köy on the very first frame: the button waits, a second press changes nothing, and the
	# village is entered by itself.
	main = _open()
	await tree.process_frame
	_check(main.get_node_or_null("Level") == null, "still no world on the first frame")
	var entered := [0]
	var count := func(state: int) -> void:
		if state == Game.State.PLAYING:
			entered[0] += 1
	Game.state_changed.connect(count)
	var hub: Button = main._hud.title_hub_button
	hub.pressed.emit()
	_check(hub.text == "Hazırlanıyor…" and main._needed > 0 and Game.state == Game.State.TITLE,
			"early Koy: the button says that the game is getting ready")
	hub.pressed.emit()
	var progress := [0.0, true]
	await _until(func() -> bool:
		var now: float = main.wait_progress()
		progress[1] = progress[1] and now >= progress[0]
		progress[0] = now
		return Game.is_playing())
	_check(progress[1] and progress[0] > 0.9, "the bar of done steps only grows")
	_check_world(main)
	_check(Game.in_hub and Game.is_playing() and main.get_node("Level").visible
			and get_viewport().get_camera_3d() == main._rig.camera, "early Koy ends in the village")
	_check(hub.text == "Köy" and main._hud._wait_button == null, "the button is as before")
	var spawn := Game.checkpoint.origin
	for i in 30:
		await tree.physics_frame
	_check(entered[0] == 1 and tree.current_scene == main
			and Game.player.global_position.distance_to(spawn) < 1.0,
			"entered once, in the same scene, and the animal stands on the ground")
	Game.state_changed.disconnect(count)
	await _close(main)

	# A touch does not stop the picture, and Settings opens before the world is there.
	main = _open()
	await tree.process_frame
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(2, 2)
	touch.pressed = true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	_check(main.get_node_or_null("Level") == null, "a touch builds nothing at once")
	main._hud.title_hub_button.pressed.emit()
	main._hud.settings_button.pressed.emit()
	_check(main._hud._overlay == "settings" and main._needed > 0 and main._hud._wait_button == null,
			"Settings opens at once and ends the wait for Koy")
	await _until(func() -> bool: return main._steps.is_empty())
	_check_world(main)
	_check(main._hud._overlay == "settings" and Game.state == Game.State.TITLE
			and not main.get_node("Level").visible, "the world is finished behind Settings")
	await _close(main)

	# The language changes while Koy waits.
	var language: String = Game.save.language
	main = _open()
	await tree.process_frame
	Game.set_setting("language", "tr")
	main._hud.title_hub_button.pressed.emit()
	Game.set_setting("language", "en")
	hub = main._hud.title_hub_button
	_check(hub.text == "Hazırlanıyor…" and hub.tr(hub.text) == "Getting ready…",
			"the waiting button follows the language")
	await _until(func() -> bool: return Game.is_playing())
	_check(Game.in_hub and Game.is_playing(), "and the village is entered")
	await _close(main)
	Game.set_setting("language", language)

	# The wardrobe keeps the staged world handoff.
	main = _open()
	await tree.process_frame
	var hats: Button = main._hud.shop_button
	hats.pressed.emit()
	_check(hats.text == "Hazırlanıyor…" and main._hud._overlay == "", "early Wardrobe waits too")
	await _until(func() -> bool: return main._hud._overlay == "shop")
	_check_world(main)
	_check(main._hud._overlay == "shop" and hats.text == "Gardırop" and main.get_node("Level").visible
			and get_viewport().get_camera_3d() == main._rig.camera, "then the shop shows the animal")
	await _close(main)

	# Brave mode needs the scripts of a level, not the village.
	main = _open()
	await tree.process_frame
	var brave: Button = main._hud.brave_view.title_button
	if brave.visible and not brave.disabled:
		brave.pressed.emit()
		_check(brave.text == "Hazırlanıyor…" and main.get_node_or_null("Level") == null,
				"early brave mode waits")
		await _until(_replaced.bind(main.get_instance_id()))
		_check(Game.brave and Game.is_playing() and not Game.in_hub, "then the brave level starts")
		await _close(tree.current_scene)
	else:
		_check(false, "brave mode is offered on the title")

	# Another level chosen and started before the world is there.
	main = _open()
	await tree.process_frame
	Game.save.level = String(Game.LEVELS[0].id)
	Game.start_level()
	await tree.process_frame
	_check_world(main)
	_check(Game.is_playing() and not Game.in_hub and main.get_node_or_null("Level") != null
			and main.get_node_or_null("Compass") != null, "an early level start has its level and screen parts")
	await _close(main)

	Main.force_staged = false
	Game.save = saved
	Game._save()
	print("RESULT boot staged: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	tree.quit(mini(_fails, 1))


func _open() -> Node3D:
	Game.in_hub = false
	Game.skip_title = false
	Game.brave = false
	var main := MainScene.instantiate() as Node3D
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	return main


func _close(main: Node3D) -> void:
	get_tree().current_scene = null
	main.queue_free()
	for i in 3:
		await get_tree().process_frame


func _until(done: Callable) -> void:
	for i in WAIT_FRAMES:
		if done.call():
			return
		await get_tree().process_frame


func _replaced(old: int) -> bool:
	var now := get_tree().current_scene
	return Game.is_playing() and is_instance_valid(now) and now.get_instance_id() != old


func _check_world(main: Node3D) -> void:
	var names: Array = main.get_children().slice(0, 3).map(func(child: Node) -> StringName: return child.name)
	_check(names == [&"Level", &"Player", &"CameraRig"] and Game.player == main.get_node_or_null("Player")
			and main.get_node_or_null("DanceHud") != null and main.get_node_or_null("Perf") != null,
			"level, player, camera, dances and performance helper are there")


func _check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ", label)
	if not ok:
		_fails += 1
