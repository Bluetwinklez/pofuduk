extends Node
## Regression checks for brief 21-C: title/village flow, map colours, assisted and medal rules,
## hint cancellation and pause toast clearing, brave pause, raised pool water, and cave/palm music.

const Brave := preload("res://scripts/brave.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const Fx := preload("res://scripts/fx.gd")
const HintScript := preload("res://scripts/things/hint.gd")
const Hud := preload("res://scripts/hud.gd")
const Main := preload("res://scripts/main.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

var _fails := 0
var _toasts: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var saved_path: String = Game.SAVE_PATH
	var saved_save: Dictionary = Game.save.duplicate(true)
	var saved_open: bool = Game.everything_open
	var saved_locale: String = Game.device_locale
	var saved_unsaved: bool = Game._unsaved
	var saved_saved_at: int = Game._saved_at
	var saved_in_hub: bool = Game.in_hub
	var saved_skip: bool = Game.skip_title
	var saved_brave: bool = Game.brave
	var saved_water_y: float = Fx.water_y
	var saved_surface: Callable = Fx.surface

	Game.SAVE_PATH = "user://z_rules21_%d.json" % OS.get_process_id()
	Game.device_locale = "tr"
	Game.save = Game._fresh.duplicate(true)
	Game.save.language = "tr"
	Game.save.muted = true
	Game.apply_language()
	Game.toast.connect(_on_toast)

	await _test_title_and_village()
	await _test_waits()
	await _test_rules()
	await _test_raised_pool()
	_test_music()

	_cleanup_scene()
	Game.toast.disconnect(_on_toast)
	Game.erase_save_files()
	Game.SAVE_PATH = saved_path
	Game.save = saved_save
	Game.everything_open = saved_open
	Game.device_locale = saved_locale
	Game._unsaved = saved_unsaved
	Game._saved_at = saved_saved_at
	Game.in_hub = saved_in_hub
	Game.skip_title = saved_skip
	Game.brave = saved_brave
	Game.kill_y = -25.0
	Fx.water_y = saved_water_y
	Fx.surface = saved_surface
	get_tree().paused = false
	Game.reset_run()
	Game.apply_settings()
	print("RESULT z_rules21: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_toast(text: String) -> void:
	_toasts.append(text)


func _test_title_and_village() -> void:
	print("[title, village and map]")
	Game.everything_open = false
	Game.save = Game._fresh.duplicate(true)
	Game.save.language = "tr"
	Game.save.muted = true
	Game.in_hub = false
	Game.skip_title = false
	var main: Node = await _open_main()
	var hud: CanvasLayer = main.get_node("Hud")
	_check(not Game.is_hub_seen() and hud.level_label.text == Game.HUB.name,
		"fresh save shows village on title card")
	_check(not hud.level_prev_button.visible and not hud.level_next_button.visible
		and not hud.title_stars[0].is_visible_in_tree() and not hud.title_hub_button.visible,
		"fresh save hides level arrows, stars and Koy button")
	hud.play_button.pressed.emit()
	var waited := 0
	while not (Game.is_playing() and Game.in_hub) and waited < 600:
		await get_tree().process_frame
		waited += 1
	_check(Game.is_playing() and Game.in_hub and bool(Game.save.hub_seen),
		"fresh save Oyna enters the village and marks hub_seen")

	# With hub_seen: Oyna starts the shown level.
	Game.in_hub = false
	Game.skip_title = false
	main = await _open_main()
	hud = main.get_node("Hud")
	_check(Game.is_hub_seen() and hud.level_prev_button.visible and hud.title_hub_button.visible,
		"seen save shows level arrows and Koy button")
	hud.level_next_button.pressed.emit()
	await _frames(3)
	var shown_id: String = Game.LEVELS[hud._level_shown].id
	_check(shown_id == "snow", "stepped to unlocked level snow")
	var before_id: int = get_tree().current_scene.get_instance_id()
	hud.play_button.pressed.emit()
	var reloaded: bool = await _wait_reload(before_id)
	_check(reloaded and not Game.in_hub and Game.is_playing() and Game.level_id() == "snow",
		"hub_seen Oyna starts the shown level")

	# Koy button enters the village.
	Game.in_hub = false
	Game.skip_title = false
	main = await _open_main()
	hud = main.get_node("Hud")
	hud.title_hub_button.pressed.emit()
	waited = 0
	while not (Game.is_playing() and Game.in_hub) and waited < 600:
		await get_tree().process_frame
		waited += 1
	_check(Game.is_playing() and Game.in_hub, "Koy button enters the village")

	# Map: no island grey when everything_open is true, even with empty levels.
	Game.everything_open = true
	Game.save.levels = {}
	Game.in_hub = false
	Game.skip_title = false
	main = await _open_main()
	hud = main.get_node("Hud")
	hud._open_overlay("map")
	await _frames(3)
	var grey_found := false
	var all_unlocked := true
	for i: int in Game.LEVELS.size():
		var id: String = Game.LEVELS[i].id
		if not Game.level_unlocked(id):
			all_unlocked = false
		var mesh := FlatMesh.new()
		hud.world_map._draw_place(mesh, i, 100.0)
		if Color("ece5d0") in mesh.colors or not (Tokens.PAPER in mesh.colors):
			grey_found = true
	_check(all_unlocked and not grey_found, "no island grey on map with everything_open")
	_cleanup_scene()


func _test_waits() -> void:
	print("[staged title and old saves]")
	Game.everything_open = false
	Game.save = Game._fresh.duplicate(true)
	Game.save.language = "tr"
	Game.save.muted = true
	Game.save.bank = 1
	_check(Game.is_hub_seen(), "old wallet counts as a visit")
	Game.save.bank = 0
	Game.save.levels = {"meadow": {"done": true}}
	_check(Game.is_hub_seen(), "old completed level counts as a visit")
	Game.in_hub = false
	Game.skip_title = false
	Main.force_staged = true
	# No frames: the staged steps must still be pending when Oyna is pressed.
	var main: Node = await _open_main(0)
	Main.force_staged = false
	var hud: CanvasLayer = main.get_node("Hud")
	hud.play_button.pressed.emit()
	_check(hud._wait_button == hud.play_button and not main._wait_for_warmth,
		"Play waits only for level scripts")
	hud.level_next_button.pressed.emit()
	_check(hud._wait_button == null and not main._waiting.is_valid(), "changing levels cancels Play")
	hud.level_next_button.pressed.emit()
	# No level has a "needs" today; a locked animal is what still stops Oyna.
	var animal: String = Game.save.character
	Game.save.character = Game.CHARACTER_TREASURES.keys().back()
	hud._refresh_play()
	_check(hud.play_button.disabled, "locked animal disables Play")
	Game.save.character = animal
	hud._refresh_play()
	hud.title_hub_button.pressed.emit()
	hud.level_prev_button.pressed.emit()
	_check(hud._wait_button == hud.title_hub_button and main._wait_for_warmth,
		"Village keeps waiting for the world across level changes")
	for i in 600:
		if Game.is_playing():
			break
		await get_tree().process_frame
	_check(Game.is_playing() and Game.in_hub and hud._wait_button == null, "Village starts once ready")
	_cleanup_scene()


func _test_rules() -> void:
	print("[rules: assisted, clock/medal, hints, pause]")
	Game.everything_open = false
	Game.save = Game._fresh.duplicate(true)
	Game.save.language = "tr"
	Game.save.muted = true
	Game.save.hub_seen = true
	Game.in_hub = false
	Game.skip_title = true
	Game.save.level = "meadow"
	var main: Node = await _open_main()
	var hud: CanvasLayer = main.get_node("Hud")

	# Assisted finish keeps best_time and ghost untouched.
	var stats: Dictionary = {}
	var listen_won := func(s: Dictionary) -> void:
		stats.clear()
		stats.merge(s)
	Game.level_completed.connect(listen_won)
	Game.save.levels["meadow"] = {"best_time": 100.0, "ghost_time": 110.0, "best_friends": 2,
		"medal": 2, "done": true, "stars": 5, "treasures": 0}
	Game.save.best_time = 100.0
	Game.assisted = true
	Game.time = 50.0
	Game.complete_level()
	hud._result_show.finish()
	await _frames(3)
	_check(not stats.get("new_best", true) and not stats.get("new_ghost", true)
		and is_equal_approx(Game.level_record("meadow").best_time, 100.0)
		and is_equal_approx(Game.level_record("meadow").ghost_time, 110.0)
		and is_equal_approx(Game.save.best_time, 100.0) and stats.get("medal", 0) == 2,
		"assisted finish keeps best_time, new_best=false, new_ghost=false, caps medal at silver")
	_check(hud.result_medal_note.visible and hud.result_medal_note.text == "Yardımla bitirdin: rekor sayılmadı",
		"assisted result note shown without medal gap")

	# A level finished only with help is not shown as unfinished.
	Game.save.levels["meadow"] = {"best_time": 0.0, "best_friends": 0, "medal": 2, "done": true, "stars": 1, "treasures": 0}
	hud.show_gate("meadow")
	_check(hud.gate_best.text == "Bitirildi, rekor yok  •  Gümüş", "gate card after an assisted-only finish: " + hud.gate_best.text)
	Game.save.language = "en"
	Game.apply_language()
	hud.show_gate("meadow")
	_check(hud.gate_best.text == "Finished, no record yet  •  Silver", "gate card in English: " + hud.gate_best.text)
	Game.save.language = "tr"
	Game.apply_language()
	hud._level_shown = 0
	hud._refresh_level()
	_check(hud.best_label.text == "Bitirildi, rekor yok  •  Gümüş", "title card after an assisted-only finish: " + hud.best_label.text)

	# Exact time and gap to next medal.
	_check(Hud.format_time_exact(95.0) == "01:35.0"
		and Hud.format_time_exact(95.01) == "01:35.1"
		and Hud.format_time_exact(95.6) == "01:35.6",
		"format_time_exact rounds tenths up")
	Game.medal_times = [95.0, 140.0, 200.0]
	Game.save.levels["meadow"] = {"best_time": 0.0, "best_friends": 0, "medal": 0, "done": false, "stars": 0, "treasures": 0}
	Game.assisted = false
	Game.state = Game.State.PLAYING
	Game.time = 95.0
	Game.complete_level()
	hud._result_show.finish()
	await _frames(3)
	_check(stats.get("medal", 0) == 3 and hud.result_time.text.contains("01:35.0")
		and hud.medal_label.text == "Altın" and not hud.result_medal_note.visible,
		"95.0 -> 01:35.0 gold with no gap note")
	Game.state = Game.State.PLAYING
	Game.time = 95.01
	Game.complete_level()
	hud._result_show.finish()
	await _frames(3)
	_check(stats.get("medal", 0) == 2 and hud.result_time.text.contains("01:35.1")
		and hud.medal_label.text == "Gümüş"
		and hud.result_medal_note.visible and hud.result_medal_note.text == "Altın için 0.1 sn daha hızlı",
		"95.01 -> 01:35.1 silver and 'Altın için 0.1 sn daha hızlı'")
	Game.level_completed.disconnect(listen_won)

	# Hint skipped when cage already open, and cancelled while visible.
	Game.reset_run()
	Game.start_level()
	Game.friends_needed = 3
	Game.friends_total = 5
	hud._clear_toasts()
	_toasts.clear()
	var hint: Area3D = HintScript.new()
	hint.text = "Kafese vur!"
	main.add_child(hint)
	Game.friends_rescued = 1
	hint._show()
	_check(not hint.shown and not _toasts.has("Kafese vur!"),
		"hint skipped after a cage is already open")
	hint.queue_free()

	Game.friends_rescued = 0
	var hint2: Area3D = HintScript.new()
	hint2.text = "Kafese vur!"
	main.add_child(hint2)
	hint2._show()
	await _frames(2)
	_check(hud.toast_panel.visible and hud.toast_label.text == "Kafese vur!",
		"hint shown before first rescue")
	_toasts.clear()
	Game.rescue_friend()
	await _frames(2)
	_check(_toasts.has("Kapı için 2 dost daha"),
		"first rescue emits 'Kapı için 2 dost daha'")
	_check(hud.toast_label.text != "Kafese vur!" and not ("Kafese vur!" in hud._toast_queue),
		"friends_changed cancels 'Kafese vur!' toast")
	hint2.queue_free()

	# Toast cleared on pause and does not return on resume.
	hud._clear_toasts()
	Game.toast.emit("Geçici mesaj")
	await _frames(2)
	_check(hud.toast_panel.visible and hud._toast_left > 0.0, "toast visible before pause")
	Game.set_paused(true)
	await _frames(2)
	_check(not hud.toast_panel.visible and hud._toast_queue.is_empty() and hud._toast_left == 0.0,
		"toast cleared and hidden on pause")
	Game.set_paused(false)
	await _frames(3)
	_check(not hud.toast_panel.visible and hud._toast_left == 0.0,
		"toast does not come back on resume")

	# Brave pause has no star row and hides strip treasures.
	_cleanup_scene()
	Game.save.levels["meadow"] = {"best_time": 95.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 0}
	Game.save.brave = {}
	Game.brave = true
	Game.in_hub = false
	Game.skip_title = true
	main = await _open_main()
	hud = main.get_node("Hud")
	_check(not hud.treasure_view.is_visible_in_tree(), "brave run hides strip treasures")
	Game.set_paused(true)
	await _frames(2)
	_check(not hud.pause_level_info.visible and not hud.pause_stars[0].is_visible_in_tree()
		and hud.pause_brave_label.visible
		and hud.pause_brave_label.text == "Cesur mod: 2 kalp. Ödül: %d altın" % Brave.REWARD,
		"brave pause hides star row and shows reward line")
	Game.save.brave = {"meadow": {"done": true, "best_time": 62.34}}
	hud._refresh_pause_brave()
	_check(hud.pause_brave_label.text == "Cesur mod • En iyi: 01:02.4",
		"brave pause shows exact best time when done")
	Game.set_paused(false)
	Game.brave = false
	_cleanup_scene()


func _test_raised_pool() -> void:
	print("[raised pool water]")
	Game.in_hub = false
	Game.brave = false
	Game.kill_y = -25.0
	Game.reset_run()
	Fx.water_y = -INF
	Fx.surface = Callable()

	var pool := Node3D.new()
	pool.add_to_group(&"pools")
	pool.set_meta(&"pool", [Rect2(-5.0, -5.0, 10.0, 10.0), 19.28])
	add_child(pool)

	_check(is_equal_approx(Fx.water_at(self, Vector3(0.0, 20.0, 0.0)), 19.28)
		and Fx.water_at(self, Vector3(10.0, 20.0, 0.0)) == -INF,
		"Fx.water_at returns 19.28 inside pool and -INF outside")

	Game.checkpoint = Transform3D(Basis.IDENTITY, Vector3(0.0, 22.0, 0.0))
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 21.0, 0.0))
	# Observe the crossing before the player's own signal handler moves it back.
	var fall_frame := [-1]
	var on_respawn := func(_xform: Transform3D) -> void:
		if fall_frame[0] < 0 and player.global_position.y < 18.28:
			fall_frame[0] = Engine.get_physics_frames()
	Game.respawn_requested.connect(on_respawn)
	add_child(player)
	player.set_physics_process(false)

	await get_tree().process_frame
	# Wait for Fx.warm_up emitters to become idle before dropping the player.
	for i: int in 90:
		var busy := false
		for emitter: CPUParticles3D in Fx._emitters.get(&"splash", []):
			if emitter.visible:
				busy = true
		if not busy and i >= 45:
			break
		await get_tree().physics_frame

	player.global_position = Vector3(0.0, 21.0, 0.0)
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	Game.start_level()

	var emitters: Array = Fx._emitters.get(&"splash", [])
	var prev_vis: Array[bool] = []
	prev_vis.resize(emitters.size())
	prev_vis.fill(false)
	var splash_count := 0
	var splash_y := -INF
	var cross_frame := -1
	for i: int in 180:
		await get_tree().physics_frame
		for k: int in emitters.size():
			var emitter := emitters[k] as CPUParticles3D
			var vis := emitter != null and emitter.visible
			if vis and not prev_vis[k]:
				splash_count += 1
				splash_y = emitter.global_position.y
			prev_vis[k] = vis
		if cross_frame < 0 and player.global_position.y < 18.28:
			cross_frame = Engine.get_physics_frames() - 1
		if fall_frame[0] >= 0:
			if cross_frame < 0:
				cross_frame = fall_frame[0]
			break

	Game.respawn_requested.disconnect(on_respawn)
	_check(splash_count == 1 and absf(splash_y - 19.28) < 0.01,
		"one splash at 19.28 (count=%d, y=%.3f)" % [splash_count, splash_y])
	var elapsed := float(fall_frame[0] - cross_frame) / Engine.physics_ticks_per_second
	_check(cross_frame >= 0 and fall_frame[0] >= cross_frame and elapsed <= 0.3,
		"fall_out within 0.3 s of crossing 18.28 (%.3f s)" % elapsed)
	player.free()
	pool.free()


func _test_music() -> void:
	print("[cave and palm music]")
	Game.in_hub = false
	Game.state = Game.State.PLAYING
	var ids: Array[StringName] = []
	for name: String in ["lantern", "cave", "palm"]:
		Game.save.level = name
		var id: StringName = Sfx._desired_theme_id()
		ids.append(id)
		Sfx._music_cache.erase(id)
		Sfx.finish_music()
		var built: bool = Sfx._music_cache.has(id)
		var wav: AudioStreamWAV = Sfx._music_cache.get(id)
		var peak: float = _wav_peak(wav) if wav != null else 99.0
		_check(built and peak <= 0.68, "%s built within guard with peak %.3f <= 0.68" % [name, peak])
		if wav != null:
			var samples := wav.data
			var first := samples.decode_s16(wav.loop_begin * 2)
			var last := samples.decode_s16((wav.loop_end - 1) * 2)
			print("%s peak %.6f, loop %d -> %d, jump %d" % [name, peak, last, first, absi(first - last)])
	_check(ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2],
		"three distinct theme ids: %s" % [ids])

	var themes: Dictionary = Sfx._themes
	for pair: Array in [["cave", "lantern"], ["palm", "lantern"], ["cave", "palm"]]:
		print("%s / %s: %.2f%% different steps" % [pair[0], pair[1],
			100.0 * _melody_diff(themes[pair[0]].melody, themes[pair[1]].melody)])
	_check(themes.cave.roots != themes.lantern.roots
		and themes.palm.roots != themes.lantern.roots
		and themes.cave.roots != themes.palm.roots,
		"all three root rows differ")
	_check(_melody_diff(themes.cave.melody, themes.lantern.melody) >= 0.7
		and _melody_diff(themes.palm.melody, themes.lantern.melody) >= 0.7
		and _melody_diff(themes.cave.melody, themes.palm.melody) >= 0.7,
		"melodies differ by at least 70 percent")


static func _melody_diff(a: Array, b: Array) -> float:
	var diff := 0
	var total := 0
	for bar: int in a.size():
		for step: int in a[bar].size():
			total += 1
			if a[bar][step] != b[bar][step]:
				diff += 1
	return float(diff) / float(maxi(total, 1))


static func _wav_peak(wav: AudioStreamWAV) -> float:
	var data := wav.data
	var count := data.size() / 2
	var peak := 0.0
	for i: int in count:
		peak = maxf(peak, absf(float(data.decode_s16(i * 2)) / 32768.0))
	return peak


func _open_main(frames := 20) -> Node:
	_cleanup_scene()
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _frames(frames)
	return main


func _cleanup_scene() -> void:
	get_tree().paused = false
	var current := get_tree().current_scene
	if is_instance_valid(current) and current != self:
		current.free()
	get_tree().current_scene = self
	Game.reset_run()


func _wait_reload(old_id: int) -> bool:
	for i: int in 400:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if is_instance_valid(scene) and scene.get_instance_id() != old_id and scene.has_node("Hud"):
			await _frames(10)
			return true
	return false


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1
