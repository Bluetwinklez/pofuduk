extends Node
## The village in the real game: title, Oyna, village, a gate, the level, "Köye dön", menus, falls.
## Buttons are pressed by touch events, walking goes through the input actions.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/h_hub_flow.tscn

var _fails := 0
var _toasts: Array[String] = []


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(1688, 780)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"level": "meadow", "character": "chick", "hat": "", "hats": [], "bank": 60, "hub_coins": 0, "daily_wish": {},
		"levels": {"meadow": {"best_time": 100.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 5}}}, true)
	# Goals an earlier test left on the board would pay into the wallet counted below.
	Game.save.goals = {}
	Game.toast.connect(func(text: String) -> void: _toasts.append(text))
	await _frames(1)
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _frames(30)

	await _title_to_village()
	await _pause_and_fall()
	await _menus()
	await _coins()
	await _running_across()
	await _gate_and_back()
	await _leave_and_title()
	await _direct_start()

	Game.in_hub = false
	Game.save = saved
	Game._save()
	print("RESULT hub flow: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().paused = false
	get_tree().quit(mini(_fails, 1))


func _title_to_village() -> void:
	print("[title to village]")
	_check(Game.state == Game.State.TITLE and not Game.in_hub, "starts on the title")
	var old := get_tree().current_scene.get_instance_id()
	await _tap(_hud().title_hub_button)
	_check(get_tree().current_scene.get_instance_id() == old, "Köy keeps the scene")
	_check(Game.in_hub and Game.state == Game.State.PLAYING and _level().portals.size() == Game.LEVELS.size(), "Köy leads to the village")
	var hud := _hud()
	_check(hud.wallet.is_visible_in_tree() and hud.pause_button.is_visible_in_tree() and hud.touch.visible, "wallet, pause button and touch controls shown")
	_check(not hud.run_row.is_visible_in_tree() and not hud.treasure_view.is_visible_in_tree(), "no hearts, friends, time or treasures shown")
	await _ticks(30)
	_check(Game.time == 0.0, "no timer")
	_check(Game.player.is_on_floor(), "standing on the lawn")


func _pause_and_fall() -> void:
	print("[pause and fall]")
	var hud := _hud()
	await _tap(hud.pause_button)
	_check(Game.state == Game.State.PAUSED and get_tree().paused and hud.pause_screen.visible, "paused in the village")
	_check(hud.pause_menu_button.is_visible_in_tree() and not hud.pause_hub_button.is_visible_in_tree()
		and not hud.restart_button.is_visible_in_tree() and not hud.pause_stars[0].is_visible_in_tree(), "village pause menu has no level lines")
	await _tap(hud.resume_button)
	_check(Game.is_playing() and not get_tree().paused, "resumed")
	var hearts := Game.hearts
	var bank := Game.bank()
	Game.player.global_position = Vector3(26, 1, 0)
	await _ticks(300)
	_check(Game.player.global_position.distance_to(_level().SPAWN) < 1.0 and Game.is_playing(), "a fall ends at the start: %s" % Game.player.global_position)
	_check(Game.hearts == hearts and Game.bank() == bank and Game.in_hub, "a fall costs nothing")


func _menus() -> void:
	print("[stall and tent]")
	var hud := _hud()
	var village := _level()
	_put(village.stall_spot.global_position)
	await _ticks(90)
	_check(hud.shop_screen.visible and Game.state == Game.State.TITLE, "the stall opens the hat shop")
	var away: float = Game.player.global_position.distance_to(village.stall_spot.global_position)
	_check(away > 1.8 and away < 3.0, "the animal waits outside the ring: %.1f m" % away)
	await _tap(hud.wardrobe.cell_for("cap"))
	_check(Game.hat_id() == Game.HATS[1].id and Game.bank() < 60, "hat bought: %s, wallet %d" % [Game.hat_id(), Game.bank()])
	await _tap(hud.shop_back_button)
	_check(Game.is_playing() and not hud.shop_screen.visible and hud.touch.visible, "back in the village")
	await _ticks(90)
	_check(Game.is_playing(), "the shop does not open again by itself")
	_put(village.tent_spot.global_position)
	await _ticks(90)
	_check(hud.title_screen.visible and hud.animals_done_button.is_visible_in_tree() and hud.next_button.is_visible_in_tree(), "the tent opens the animal choice")
	_check(not hud.play_button.is_visible_in_tree() and not hud.level_next_button.is_visible_in_tree(), "without Oyna and the level arrows")
	await _tap(hud.next_button)
	_check(Game.character_id() == "cat", "animal changed")
	await _tap(hud.prev_button)
	await _tap(hud.prev_button)
	_check(Game.shown_character_id() == "crocodile" and hud.animals_done_button.text == "Geri", "a locked animal can only be looked at")
	await _tap(hud.animals_done_button)
	_check(Game.is_playing() and Game.shown_character_id() == "chick", "back with the last free animal")
	await _ticks(60)
	_check(Game.is_playing(), "the choice does not open again by itself")


## Every coin can be reached by running and jumping from the lawn: roofs over their crate.
func _coins() -> void:
	print("[village coins]")
	var village := _level()
	var places: PackedVector3Array = village.coin_places()
	var bank := Game.bank()
	for i in village.HOUSES.size():
		var house: Vector2 = village.HOUSES[i]
		for attempt in 3:
			await _climb(_crate_near(village.around(house.x, house.y)), places[i * 2])
			if Game.has_hub_coin(i * 2):
				break
		_check(Game.has_hub_coin(i * 2), "roof coin of house %d, player at %s" % [i, Game.player.global_position.snapped(Vector3.ONE * 0.1)])
	for index: int in [10, 11]:
		for attempt in 3:
			await _climb(_crate_near(village.around(village.STALL.x, village.STALL.y)), places[index])
			if Game.has_hub_coin(index):
				break
		_check(Game.has_hub_coin(index), "stall roof coin %d, player at %s" % [index, Game.player.global_position.snapped(Vector3.ONE * 0.1)])
	# Over the gap to the small island and along its three coins.
	_put(Vector3(0, 0, 14))
	for i in 240:
		if not _steer(village.ISLET, 0.4):
			break
		_jump(Game.player.global_position.z > 18.6)
		await get_tree().physics_frame
	for index: int in [17, 19]:
		for i in 120:
			if not _steer(places[index], 0.3):
				break
			await get_tree().physics_frame
	_stop()
	_check(Game.has_hub_coin(17) and Game.has_hub_coin(18) and Game.has_hub_coin(19), "island coins, player at %s" % Game.player.global_position.snapped(Vector3.ONE * 0.1))
	# The rest lies on the lawn, between the buildings and the edge.
	for index: int in [1, 3, 5, 7, 8, 9, 12, 13, 14, 15, 16]:
		_put(places[index])
		await _ticks(12)
		_check(Game.has_hub_coin(index) and Game.player.is_on_floor() and absf(Game.player.global_position.y) < 0.1, "coin %d from the lawn" % index)
	_check(Game.bank() == bank + 20, "20 coins in the wallet: %d" % (Game.bank() - bank))
	_check(_toasts.has("Köydeki bütün altınları buldun!"), "told that all are found")


## The solid crate closest to a building: a small box standing on the lawn.
func _crate_near(foot: Vector3) -> Vector3:
	var best := Vector3.INF
	for node: CollisionShape3D in _level().find_children("*", "CollisionShape3D", true, false):
		var box := node.shape as BoxShape3D
		if box == null or box.size.x > 1.6 or box.size.y > 1.6 or box.size.x < 0.8:
			continue
		var top := node.global_position + Vector3.UP * box.size.y * 0.5
		if Vector2(top.x - foot.x, top.z - foot.z).length() < Vector2(best.x - foot.x, best.z - foot.z).length():
			best = top
	return best


## From the lawn beside the crate onto it, a stand still there, then up to the coin.
func _climb(crate: Vector3, coin: Vector3) -> void:
	var inward := -Vector3(crate.x, 0, crate.z).normalized()
	_put(crate + inward * 2.6)
	await _ticks(20)
	for i in 150:
		if not _steer(crate, 0.35):
			_stop()
		if Game.player.is_on_floor() and Game.player.global_position.y > crate.y - 0.1:
			break
		_jump(i > 3)
		await get_tree().physics_frame
	_stop()
	_jump(false)
	var still := 0
	for i in 120:
		await get_tree().physics_frame
		still = still + 1 if Game.player.is_on_floor() and Game.player.velocity.length() < 0.2 else 0
		if still >= 10:
			break
	for i in 150:
		if not _steer(coin, 0.35):
			break
		_jump(true)
		await get_tree().physics_frame
	_stop()
	_jump(false)
	await _ticks(20)


func _jump(wanted: bool) -> void:
	# On the floor, or hanging on an edge: then the next press climbs up.
	var ready: bool = Game.player.is_on_floor() or Game.player.move == Game.player.Move.LEDGE
	if wanted and ready and not Input.is_action_pressed(&"jump"):
		Input.action_press(&"jump")
	elif not wanted or Game.player.velocity.y <= 0.0:
		Input.action_release(&"jump")


## At full speed over a ring the level must not start.
func _running_across() -> void:
	print("[running across a ring]")
	var gate: Node3D = _level().portals[1]
	_put(gate.to_global(gate.SPOT + Vector3(-4.0, 0.05, 0.3)))
	var most := 0.0
	var goal := gate.to_global(gate.SPOT + Vector3(3.6, 0, 0.3))
	for i in 150:
		most = maxf(most, gate.spot.fill)
		if not _steer(goal, 0.4):
			break
		await get_tree().physics_frame
	_stop()
	_check(most > 0.1 and most < 0.8, "ring lit to %.2f only" % most)
	await _ticks(60)
	_check(Game.in_hub and gate.spot.fill == 0.0, "still in the village, ring out")


func _gate_and_back() -> void:
	print("[gate, level, back]")
	var village := _level()
	var index := 2
	var gate: Node3D = village.portals[index]
	var id: String = Game.LEVELS[index].id
	_check(gate.stars == 0 and village.get_node("Board/Stars").text == "3/%d" % Game.max_stars(), "nothing on the gate of %s yet" % id)
	_put(village.SPAWN)
	await _ticks(10)
	var old := get_tree().current_scene.get_instance_id()
	for point: Vector3 in [Vector3(3.6, 0, 3.0), Vector3(3.6, 0, -2.0), gate.spot.global_position]:
		for i in 400:
			if not _steer(point, 0.5):
				break
			await get_tree().physics_frame
	_stop()
	_check(Game.player.global_position.distance_to(gate.spot.global_position) < 1.2, "walked from the start into the ring")
	await _reloaded(old)
	_check(not Game.in_hub and Game.level_id() == id and Game.is_playing(), "the gate starts %s" % Game.level_id())
	_check(_hud().run_row.is_visible_in_tree() and _hud().treasure_view.is_visible_in_tree(), "level counters are back")
	Game.collect_treasure(1)
	Game.time = 60.0
	Game.friends_rescued = Game.friends_total
	Game.complete_level()
	await get_tree().create_timer(1.6).timeout
	await _tap_and_reload(_hud().result_hub_button)
	_check(Game.in_hub and Game.is_playing(), "Köye dön on the result screen")
	gate = _level().portals[index]
	_check(gate.stars == 7 and gate.treasures == 2 and gate.medal == Game.level_record(id).medal and gate.medal > 0, "gate shows stars %d, treasures %d, medal %d" % [gate.stars, gate.treasures, gate.medal])
	_check(_level().get_node("Board/Stars").text == "6/%d" % Game.max_stars(), "board counts them")
	_check(_level().villagers.count >= 4, "more friends in the village: %d" % _level().villagers.count)


func _leave_and_title() -> void:
	print("[leaving]")
	var gate: Node3D = _level().portals[3]
	var old := get_tree().current_scene.get_instance_id()
	_put(gate.spot.global_position)
	await _reloaded(old)
	_check(Game.level_id() == Game.LEVELS[3].id and not Game.in_hub, "second gate: %s" % Game.level_id())
	await _tap(_hud().pause_button)
	_check(_hud().pause_hub_button.is_visible_in_tree() and not _hud().pause_menu_button.is_visible_in_tree(), "Köye dön in the pause menu")
	await _tap_and_reload(_hud().pause_hub_button)
	_check(Game.in_hub and Game.is_playing() and not get_tree().paused, "back without finishing")
	_check(_level().portals[3].stars == 0, "no star for leaving")
	await _tap(_hud().pause_button)
	await _tap_and_reload(_hud().pause_menu_button)
	_check(not Game.in_hub and Game.state == Game.State.TITLE and _hud().title_screen.visible, "Ana menü leads to the title")


## Tests and links start a level without the village.
func _direct_start() -> void:
	print("[direct start]")
	var old := get_tree().current_scene.get_instance_id()
	Game.set_level("snow", true)
	await _reloaded(old)
	_check(Game.level_id() == "snow" and Game.is_playing() and not Game.in_hub, "set_level starts a level directly")
	old = get_tree().current_scene.get_instance_id()
	Game.enter_hub()
	await _reloaded(old)
	old = get_tree().current_scene.get_instance_id()
	Game.set_level("meadow", true)
	await _reloaded(old)
	_check(Game.level_id() == "meadow" and not Game.in_hub, "also out of the village")


# --- Helpers ------------------------------------------------------------------------------------

func _hud() -> CanvasLayer:
	return get_tree().current_scene.get_node("Hud")


func _level() -> Node3D:
	return get_tree().current_scene.get_node("Level")


func _put(pos: Vector3) -> void:
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.05, pos.z)))


## Pushes the stick towards the point as seen by the camera. False once it is closer than `near`.
func _steer(point: Vector3, near: float) -> bool:
	var way: Vector3 = point - Game.player.global_position
	way.y = 0.0
	if way.length() < near:
		return false
	var yaw := get_viewport().get_camera_3d().global_rotation.y
	var stick := way.normalized().rotated(Vector3.UP, -yaw)
	_press(&"move_right", stick.x)
	_press(&"move_left", -stick.x)
	_press(&"move_back", stick.z)
	_press(&"move_forward", -stick.z)
	return true


func _press(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _stop() -> void:
	for action: StringName in [&"move_right", &"move_left", &"move_back", &"move_forward"]:
		Input.action_release(action)


func _tap(control: Control) -> void:
	_check(control.is_visible_in_tree(), "pressing '%s'" % (control as Button).text)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = get_viewport().get_final_transform() * control.get_global_rect().get_center()
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(2)


func _tap_and_reload(control: Control) -> void:
	var old := get_tree().current_scene.get_instance_id()
	await _tap(control)
	await _reloaded(old)


func _reloaded(old: int) -> void:
	for i in 400:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if scene and scene.get_instance_id() != old and scene.has_node("Hud"):
			await _frames(10)
			return
	_check(false, "scene reloaded")


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)
