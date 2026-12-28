extends Node
## Starts a loopback relay and puts the real game in a room with three independent peers.

const Net := preload("res://scripts/net/net.gd")
const World := preload("res://scripts/net/room_world.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Loot := preload("res://scripts/things/coin_loot.gd")
const Treasure := preload("res://scripts/things/treasure.gd")
const Goal := preload("res://scripts/things/goal.gd")
const CaveGoal := preload("res://scripts/things/cave_goal.gd")
const ForestBoss := preload("res://scripts/things/boss.gd")
const Budget := preload("res://scripts/net/room_budget.gd")
const Views := preload("res://tests/q_budget.gd")
const HubViews := preload("res://tests/h_hub_shot.gd")
const LOOPBACK := "127.0.0.1"

var _fails := 0
var _relay := -1
var _url := ""
var _peers: Array[Net] = []
var _anchor := Vector3.ZERO
var _port := 0
var _probe: StreamPeerTCP
var _isolated := false
var _stomps: Array[int] = []
var _emotes: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	await _run_cases()
	if _isolated:
		Game.erase_save_files()
	_stop_relay()
	print("RESULT net_game: %s" % ("ok" if _fails == 0 else "%d FAIL" % _fails))
	tree.quit(int(_fails > 0))


func _run_cases() -> void:
	_check(Game.SAVE_PATH.begins_with("user://pofuduk_save_test"), "test save path")
	var expected := Views.BUDGETS.duplicate()
	if not expected.has("palm"):
		expected["palm"] = [100000, 60000, 80]
	_check(Budget.LIMITS == expected, "room limits match q_budget and the planned palm level")
	for entry: Dictionary in Game.LEVELS:
		_check(Budget.LIMITS.has(entry.id), "room budget exists for " + entry.id)
	if OS.get_cmdline_user_args().has("--save-suffix=14"):
		_check(Game.SAVE_PATH.ends_with("_14.json"), "debug save suffix is used")
	Game.SAVE_PATH = "user://pofuduk_save_test_rooms_%d.json" % OS.get_process_id()
	_isolated = true
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = "snow"
	Game.save.reduce_motion = true
	Game.save.muted = true
	Game.save.auto_quality = false
	Game.save.fps_limit = 1
	Game.net.configure("")
	Game.in_hub = false
	Game.skip_title = false
	if not _check(await _open_main(), "game opens with no relay"):
		return
	var hud: CanvasLayer = _main().get_node("Hud")
	_check(Game.net.state == Net.State.OFF and not Game.net.is_processing() and hud.room_view == null \
		and hud.title_room_button == null and hud.pause_room_button == null \
		and not _main().has_node("RoomWorld") and not hud.toggle_buttons.has("room_players"),
		"no room controls, world node or polling without a relay")
	if not _check(_start_relay() and await _wait(_relay_ready), "loopback relay starts"):
		return
	Game.net.configure(_url)
	Game._enable_room_controls()
	if not _check(await _open_main(), "game opens with room controls"):
		return
	hud = _main().get_node("Hud")
	hud.title_room_button.pressed.emit()
	hud.room_view._create()
	if not _check(await _wait(func() -> bool: return Game.net.is_host() and _loaded("hub")), "create from title"):
		return
	hud = _main().get_node("Hud")
	_check(hud.room_view.screen.visible and Game.state == Game.State.PAUSED and not get_tree().paused,
		"new room opens its roster while the village keeps running")
	hud.close_overlay()
	hud.pause_room_leave.pressed.emit()
	if not _check(await _wait(func() -> bool: return Game.net.state == Net.State.LOBBY), "leave from pause"):
		return
	_check(get_tree().paused, "solo pause resumes after leaving")
	Game.set_paused(false)
	var host := _add_peer(0)
	host.create_room("hub")
	if not _check(await _wait(host.is_host), "peer creates a room"):
		return
	Game.set_character("cat")
	Game.save.coats = {"cat": true}
	Game.room_flow.enter(host.room.code)
	if not _check(await _wait(func() -> bool: return _loaded("hub") and not Game.net.is_host()), "game joins by code"):
		return
	var slot: int = Game.net.room.you
	_check(await _wait(func() -> bool: return host.room.roster().get(slot, PackedInt32Array()).size() == 9),
		"host sees the joining player")
	if not _check(host.room.roster().has(slot) and host.room.roster()[slot][2] == 9, "entry sends the alternate coat"):
		return
	Game.toggle_coat("cat")
	_check(await _wait(func() -> bool: return host.room.roster()[slot][2] == 1), "coat change reaches host")
	Game.set_character("raccoon")
	_check(await _wait(func() -> bool: return host.room.roster()[slot][2] == 6), "animal change reaches host")
	Game.set_character("chick")
	var code: String = host.room.code
	for i: int in [1, 2]:
		var peer := _add_peer(i)
		peer.join_room(code)
		if not _check(await _wait(func() -> bool: return peer.state == Net.State.IN_ROOM), "extra guest joins"):
			return
	host.stomp_received.connect(func(_slot: int, id: int, _pc: int) -> void: _stomps.append(id))
	host.emote_received.connect(func(_slot: int, id: int) -> void: _emotes.append(id))
	set_process(true)
	await _check_place("hub")
	await _check_reconnect()
	var world := _world()
	if not _check(world.guests.has(host.room.you), "host model prepared after reconnect"):
		return
	var previous: Mesh = world.guests[host.room.you].mesh
	host.update_appearance(8)
	_check(await _wait(func() -> bool: return world.guests.has(host.room.you) and \
		world.guests[host.room.you].mesh != previous and world._profiles[host.room.you][2] == 8),
		"guest is rebuilt in place with a new coat")
	host.update_appearance(0)
	for entry: Dictionary in Game.LEVELS:
		if not await _travel(host, entry.id):
			return
		await _check_place(entry.id)
		if entry.id == "cave":
			await _check_cave_goal()
	if not await _travel(host, "meadow"):
		return
	await _check_stomps(host)
	await _check_handoff_and_leave(host)
	await _check_late_join()
	await _check_lost_relay()
	set_process(false)


func _main() -> Node:
	return get_tree().current_scene


func _world() -> World:
	var main := _main()
	return main.get_node_or_null("RoomWorld") as World if is_instance_valid(main) else null


func _open_main() -> bool:
	if get_tree().change_scene_to_file("res://main.tscn") != OK:
		return false
	return await _wait(func() -> bool: return is_instance_valid(_main()) and _main().has_node("Hud"))


func _loaded(place: String) -> bool:
	return is_instance_valid(_world()) and _world().flow.scene_place == place and _world()._loaded()


func _travel(host: Net, place: String, use_button := true) -> bool:
	var before: int = Game.room_flow.loaded_pc
	var old: Node = _main()
	if not _check(host.change_place(place), "host requests " + place):
		return false
	if not _check(await _wait(func() -> bool: return Game.room_flow.pending_place == place and \
		Game.room_flow.follow_until > 0), "guest sees the five-second card"):
		return false
	var hud: CanvasLayer = old.get_node("Hud")
	var remaining: int = Game.room_flow.follow_until - Time.get_ticks_msec()
	_check(hud.room_view.travel.visible and remaining > 4500 and remaining <= 5000, "follow card and deadline")
	if use_button:
		hud.room_view.travel_now.pressed.emit()
	if not _check(await _wait(func() -> bool: return _loaded(place) and Game.room_flow.loaded_pc != before, 7500),
			"guest loads " + place):
		return false
	_check(not is_instance_valid(old) and Game.save.level == "snow", "travel reloads the scene and keeps the saved place")
	_check(not Game.brave and not Game.ghost.visible, "room disables brave mode and ghost")
	return true


func _check_place(place: String) -> void:
	var scene := _main()
	var world := _world()
	var body: CharacterBody3D = Game.player
	body.set_physics_process(false)
	var previous: Camera3D = get_viewport().get_camera_3d()
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 400
	scene.add_child(camera)
	camera.make_current()
	var positions: Array[Array] = [[Game.checkpoint.origin, Vector3.FORWARD]]
	if DisplayServer.get_name() != "headless":
		if place == "hub":
			positions = HubViews.views()
		elif place == "forest":
			positions = Views.FOREST_VIEWS
		else:
			var helper := Views.new()
			positions = helper._along(world.level.get_script().main_path())
			helper.free()
	var appeared := false
	for view: Array in positions:
		_anchor = view[0]
		var ahead: Vector3 = (view[1] as Vector3).normalized()
		body.global_position = _anchor
		body.reset_physics_interpolation()
		camera.global_position = _anchor + Vector3.UP * 3.2 - ahead * 6.0
		camera.look_at(camera.global_position + ahead + Vector3.DOWN * 0.3)
		camera.reset_physics_interpolation()
		_check(await _wait(func() -> bool: return world.guests.size() == 3 and \
			_near_view(world), 2500), "all three guest poses reach " + place)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			_check_view(place)
		appeared = appeared or world._last_drawn > 0
		var limits: Array = Budget.LIMITS[place]
		_check(world._last_triangles <= world._whole_headroom and world._last_drawn <= int(limits[2]),
			"guest reservations fit " + place)
	_check(appeared, "a guest is visible in " + place)
	var headroom := world._whole_headroom
	world._whole_headroom = 0
	_check(await _wait(func() -> bool: return world.guests.values().all( \
		func(guest: MeshInstance3D) -> bool: return not guest.visible)), "no headroom hides every guest in " + place)
	world._whole_headroom = headroom
	for guest: MeshInstance3D in world.guests.values():
		_check(guest.mesh.get_surface_count() == 1 and guest.triangle_cost() in range(1, 701) \
			and guest.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "one <=700 triangle guest surface")
	camera.free()
	if is_instance_valid(previous):
		previous.make_current()
	body.set_physics_process(true)


func _check_cave_goal() -> void:
	var body: CharacterBody3D = Game.player
	var goal := CaveGoal.new()
	goal.position = Vector3(0, 50, 0)
	add_child(goal)
	body.set_physics_process(false)
	Game.set_paused(true)
	body.global_position = goal.global_position
	await _frames(3)
	_check(goal.overlaps_body(body) and goal._paused_entry, "cave remembers a paused entry")
	Game.set_paused(false)
	await _frames(2)
	_check(Game.is_playing(), "cave still requires rescued friends")
	body.global_position += Vector3.RIGHT * 10.0
	await _frames(3)
	Game.friends_rescued = Game.friends_needed
	Game.set_paused(true)
	body.global_position = goal.global_position
	await _frames(3)
	Game.set_paused(false)
	await _frames(2)
	_check(Game.state == Game.State.WON, "cave finishes on resume with the required friends")
	goal.free()
	Game._set_state(Game.State.PLAYING)
	body.global_position = Game.checkpoint.origin
	body.reset_physics_interpolation()
	body.set_physics_process(true)


func _check_reconnect() -> void:
	var world := _world()
	var hud: CanvasLayer = _main().get_node("Hud")
	Game.net._transport.abort()
	_check(await _wait(func() -> bool: return Game.net.state == Net.State.RETRY_WAIT), "unexpected link loss")
	_check(hud.room_view.reconnect.visible and not get_tree().paused and world.guests.is_empty(),
		"reconnect sign leaves local play running")
	_check(await _wait(func() -> bool: return _loaded("hub") and _world() == world and world.guests.size() == 3),
		"reconnect restores guests in the existing place")


func _near_view(world: World) -> bool:
	for slot: int in world.guests:
		var sample := Game.net.room.sample_player(slot) as Dictionary
		if sample.is_empty() or (sample.place as Vector3).distance_to(_anchor) > 3.5:
			return false
	return true


func _check_view(place: String) -> void:
	var viewport := get_viewport()
	var limits: Array = Budget.LIMITS[place]
	var triangles := viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) \
		+ viewport.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var draws := viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) \
		+ viewport.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	_check(triangles <= int(limits[1]) and draws <= int(limits[2]),
		"%s view %d triangles, %d draws" % [place, triangles, draws])


func _check_stomps(host: Net) -> void:
	var world := _world()
	if not _check(world.beetles.size() >= 4, "test level has beetles"):
		return
	var other: Enemy = world.beetles[0]
	var own: Enemy = world.beetles[1]
	var saved := Game.save.duplicate(true)
	var loot_before := _loot_count(world.level)
	host.send_stomp(0, host.room.pc)
	_check(await _wait(func() -> bool: return other.defeated), "guest applies host stomp")
	_check(_loot_count(world.level) == loot_before and Game.save == saved, "remote stomp earns no local loot or progress")
	# The peer has no simulated world. Hold its decision until after the local reaction.
	own.hit(Game.player, &"pound")
	own.hit(Game.player, &"pound")
	_check(not own.defeated and not own._look.visible and _loot_count(world.level) == loot_before,
		"immediate response without speculative loot")
	_check(await _wait(func() -> bool: return _stomps.has(1)), "guest stomp reaches host")
	host.send_stomp(1, host.room.pc, Game.net.room.you)
	_check(await _wait(func() -> bool: return own.defeated and _loot_count(world.level) == loot_before + 1),
		"guest earns own stomp loot")
	world._stomp(Game.net.room.you, 1, host.room.pc)
	_check(_loot_count(world.level) == loot_before + 1, "repeated confirmation gives no second coin")
	_check(await _wait(func() -> bool: return Game.bank() == int(saved.bank) + 1), "loot goes to own wallet")
	Game._save()
	var written: Variant = Game._read_save(Game.SAVE_PATH)
	# A file has only floats: compare with what the same levels look like after a file.
	var levels: Variant = JSON.parse_string(JSON.stringify(saved.levels))
	if written is Dictionary and written.levels != levels:
		print("levels written ", written.levels, " expected ", levels)
	_check(written is Dictionary and written.level == "snow" and int(written.bank) == Game.bank() \
		and written.levels == levels, "only own earned progress is written, travel is transient")
	await _frames(30)
	_check(own.defeated and own.collision_layer == 0 and _loot_count(world.level) <= loot_before + 1 \
		and Game.bank() == int(saved.bank) + 1, "a double hit gives one reward and no stuck beetle")
	# A simultaneous host hit wins before the guest request arrives.
	var contested: Enemy = world.beetles[2]
	host.send_stomp(2, host.room.pc)
	contested.hit(Game.player, &"pound")
	_check(await _wait(func() -> bool: return contested._prediction_until == 0 and contested.defeated),
		"host decision settles the simultaneous hit")
	_check(not contested._room_local_defeat and Game.bank() == int(saved.bank) + 1 and
		_loot_count(world.level) <= loot_before, "losing guest earns no second reward")
	var rejected: Enemy = world.beetles[4]
	rejected.hit(Game.player, &"roll")
	rejected._prediction_until = Time.get_ticks_msec()
	await _frames(2)
	_check(not rejected.defeated and rejected._look.visible and rejected.collision_layer == Game.ENEMY
		and not rejected._room_local_defeat, "unconfirmed hit restores the beetle without loot")
	var dance: CanvasLayer = _main().get_node("DanceHud")
	dance.button.show()
	dance.toggle()
	_check(dance.room_cards.size() == 8 and dance.row.visible, "dance button opens eight emotes")
	dance.room_cards[7].pressed.emit()
	_check(await _wait(func() -> bool: return _emotes.has(7)), "one tap sends an emote")


func _loot_count(level: Node) -> int:
	return level.get_children().filter(func(child: Node) -> bool: return child is Loot).size()


func _check_handoff_and_leave(host: Net) -> void:
	var world := _world()
	var beetle: Enemy = world.beetles.get(3)
	if not is_instance_valid(beetle):
		_check(false, "handoff beetle exists")
		return
	var record := beetle.room_record(3)
	var xz: Vector2 = record.xz
	record.xz = xz + Vector2(0.5, 0)
	host.submit_beetles(host.room.pc, [record])
	_check(await _wait(func() -> bool: return beetle._room_positioned), "guest draws host beetle puppet")
	var before := beetle.global_position
	host.leave_room()
	_check(await _wait(func() -> bool: return Game.net.is_host() and not beetle._room_puppet), "host transfers to the real game")
	_check(beetle.global_position.distance_to(before) < 0.6, "beetle continues without a jump")
	Input.action_press("move_forward")
	await _frames(20)
	Game.set_paused(true)
	_check(Game.state == Game.State.PAUSED and not get_tree().paused and beetle.can_process(), "pause menu leaves room world running")
	var clock := Game.time
	await _frames(60)
	var body: CharacterBody3D = Game.player
	_check(Game.time > clock and Vector2(body.velocity.x, body.velocity.z).length() < 0.5, "paused player stands, level clock runs")
	Input.action_release("move_forward")
	Game.set_paused(false)
	await _frames(20)
	_check(Vector2(body.velocity.x, body.velocity.z).length() < 0.5 and not Input.is_action_pressed("move_forward"), "no input stays stuck")
	await _check_paused_contacts(body)
	body.set_physics_process(true)
	body.global_position = Game.checkpoint.origin
	body.reset_physics_interpolation()
	Game.set_paused(true)
	var hud: CanvasLayer = _main().get_node("Hud")
	hud.pause_room_leave.pressed.emit()
	_check(await _wait(func() -> bool: return Game.net.state == Net.State.LOBBY and world.guests.is_empty()),
		"pause leave clears guests")
	_check(not beetle._room_puppet and not beetle.room_stomp.is_valid() and get_tree().paused,
		"beetle is solo again and normal pause is restored")
	var remote_defeat: Enemy = world.beetles[0]
	_check(not remote_defeat.defeated and not remote_defeat._room_puppet, "shared defeat is cleared in solo play")
	Game.set_paused(false)


func _check_paused_contacts(body: CharacterBody3D) -> void:
	var start := Vector3(0, 50, 0)
	var treasure := Treasure.new()
	var goal := Goal.new()
	treasure.position = start
	goal.position = start + Vector3.RIGHT * 10.0
	add_child(treasure)
	add_child(goal)
	body.set_physics_process(false)
	Game.set_paused(true)
	body.global_position = treasure.global_position
	await _frames(3)
	_check(treasure.overlaps_body(body) and not treasure._taken, "paused entry waits for resume")
	body.global_position = goal.global_position
	await _frames(3)
	_check(goal.overlaps_body(body) and Game.state == Game.State.PAUSED, "paused goal does not finish")
	Game.set_paused(false)
	await _frames(1)
	_check(not treasure._taken and Game.state == Game.State.WON, "resume finishes only the overlapping goal")
	goal.free()
	Game._set_state(Game.State.PLAYING)
	Game.set_paused(true)
	body.global_position = treasure.global_position
	await _frames(3)
	Game.set_paused(false)
	_check(treasure._taken and Game.has_treasure("meadow", treasure.index), "resume collects overlapping treasure")
	treasure.free()


func _check_late_join() -> void:
	var host: Net = _peers[1]
	if not _check(await _wait(host.is_host), "peer takes over"):
		return
	host.change_place("forest")
	if not _check(await _wait(func() -> bool: return host.room.place == "forest"), "peer moves before late join"):
		return
	Game.room_flow.enter(host.room.code)
	if not _check(await _wait(func() -> bool: return _loaded("forest")), "late guest loads the room place"):
		return
	_check(Game.player.global_position.distance_to(Game.checkpoint.origin) < 0.5, "late guest starts at first checkpoint")
	if not await _travel(host, "forest", false):
		return
	var world := _world()
	var leaving: Net = _peers[2]
	var slot := leaving.room.you
	if _check(await _wait(func() -> bool: return world.guests.has(slot)), "guest present for forest fight"):
		var guest_ref := weakref(world.guests[slot]) as WeakRef
		var boss := world.level.get_node("Boss") as ForestBoss
		boss.set_physics_process(false)
		boss._enter(ForestBoss.State.INTRO)
		boss._enter(ForestBoss.State.DIZZY)
		boss.hit(Game.player, &"dive")
		leaving.leave_room()
		_check(await _wait(func() -> bool: return guest_ref.get_ref() == null and not world.guests.has(slot)),
			"departing guest is freed during the fight")
		_check(boss.hits == 1 and boss.is_fighting() and world.level.get_node("Exit").closed,
			"departure preserves the local fight and exit")
		boss.reset()
		boss.set_physics_process(true)
	Game.set_paused(true)
	var hud: CanvasLayer = _main().get_node("Hud")
	hud.pause_menu_button.pressed.emit()
	_check(await _wait(func() -> bool: return Game.state == Game.State.TITLE and Game.net.room.code.is_empty()),
		"quitting to title leaves the room")
	_check(Game.save.level == "snow" and Game.room_place.is_empty() and not get_tree().paused, "title restores solo selection")


## The relay dies under a playing child: the game goes on, gives up after the retry time and says so.
func _check_lost_relay() -> void:
	var host: Net = _peers[1]
	Game.room_flow.enter(host.room.code)
	if not _check(await _wait(func() -> bool: return _loaded("forest")), "joins again before the relay dies"):
		return
	var said: Array[String] = []
	var listen := func(text: String) -> void: said.append(text)
	Game.toast.connect(listen)
	var kept := Game.bank()
	_stop_relay()
	_check(await _wait(func() -> bool: return Game.net.state == Net.State.RETRY_WAIT), "relay loss starts the retries")
	_main().get_node("Hud").close_overlay()
	Game.set_paused(false)
	var at := Time.get_ticks_msec()
	var frames := Engine.get_process_frames()
	_check(await _wait(func() -> bool: return not Game.room_active, Net.RETRY_WINDOW_MS + 8000), "retries end")
	_check(Engine.get_process_frames() - frames > (Time.get_ticks_msec() - at) / 200 and not get_tree().paused, "game never froze")
	_check(Game.net.state == Net.State.IDLE and _world().guests.is_empty() and Game.bank() == kept, "solo again, nothing lost")
	_check(said.has("Odadan bağlantın koptu."), "the child is told")
	Game.toast.disconnect(listen)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _process(_delta: float) -> void:
	for i: int in _peers.size():
		var peer: Net = _peers[i]
		if peer.state == Net.State.IN_ROOM:
			peer.submit_player(peer.room.pc, _anchor + Vector3(float(i - 1), 0, -2.5), 0.0, 0)


func _add_peer(animal: int) -> Net:
	var peer := Net.new()
	peer.configure(_url)
	var outfit := PackedInt32Array()
	for slot: String in Game.WEAR_SLOTS:
		var catalog := Game.wear_list(slot)
		var id: String = catalog[1].id if catalog.size() > 1 else ""
		outfit.append(Game.wear_number(slot, id))
	peer.set_profile(animal, animal, outfit, 0)
	add_child(peer)
	_peers.append(peer)
	return peer


func _start_relay() -> bool:
	var reserve := TCPServer.new()
	if reserve.listen(0, LOOPBACK) != OK:
		return false
	_port = reserve.get_local_port()
	reserve.stop()
	if _port <= 0:
		return false
	_url = "ws://%s:%d" % [LOOPBACK, _port]
	var executable := "node"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--net-node="):
			executable = arg.substr(11)
	_relay = OS.create_process(executable, PackedStringArray([
		ProjectSettings.globalize_path("res://server/relay.mjs"), "--bind", LOOPBACK, "--port", str(_port)]))
	return _relay > 0


func _relay_ready() -> bool:
	if not OS.is_process_running(_relay):
		return false
	if _probe == null or _probe.get_status() == StreamPeerTCP.STATUS_ERROR:
		_probe = StreamPeerTCP.new()
		if _probe.connect_to_host(LOOPBACK, _port) != OK:
			_probe = null
			return false
	_probe.poll()
	if _probe.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	_probe.disconnect_from_host()
	_probe = null
	return true


func _wait(predicate: Callable, timeout := 5000) -> bool:
	var until := Time.get_ticks_msec() + timeout
	while Time.get_ticks_msec() < until:
		if predicate.call():
			return true
		await get_tree().process_frame
	return false


func _check(ok: bool, label: String) -> bool:
	if not ok:
		_fails += 1
		print("FAIL net_game: ", label)
	return ok


func _stop_relay() -> void:
	if _relay > 0 and OS.is_process_running(_relay):
		_check(OS.kill(_relay) == OK, "stop test relay")
	_relay = -1


func _exit_tree() -> void:
	_stop_relay()
