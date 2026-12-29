extends Node
## "Reduce motion": default and saving, then every effect with the setting off and on, and the
## settings page on four phone sizes in both languages. With a window it also saves pictures.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/r_motion.tscn

const Fx := preload("res://scripts/fx.gd")
const Motion := preload("res://scripts/motion.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Fireworks := preload("res://scripts/things/hub_fireworks.gd")
const PHONES: Array[Vector2i] = [Vector2i(667, 375), Vector2i(844, 390), Vector2i(932, 430), Vector2i(1180, 820)]
const SHOTS := "res://build/shots/motion/"

var _fails := 0
var _main: Node
var _hud: CanvasLayer
var _rig: Node3D
var _p: CharacterBody3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var had := FileAccess.file_exists(Game.SAVE_PATH)
	var file := FileAccess.get_file_as_string(Game.SAVE_PATH) if had else ""
	var saved := Game.save.duplicate(true)
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.level = "meadow"
	Game.in_hub = false
	_saving()
	Game.skip_title = true
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	_rig = _main.get_node("CameraRig")
	_p = _main.get_node("Player")
	await _ticks(60)
	for calm: bool in [false, true]:
		print("[reduce motion %s]" % ("on" if calm else "off"))
		Game.set_setting("reduce_motion", calm)
		await _ticks(30)
		await _camera(calm)
		await _freeze(calm)
		await _particles(calm)
		await _hurt(calm)
		await _ui(calm)
	await _fireworks()
	_own_shake_setting()
	await _pages()
	get_tree().paused = false
	_main.free()
	Game.skip_title = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	Game.apply_language()
	if had:
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(file)
	else:
		Game.erase_save_files()
	print("RESULT r_motion: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _frames(count := 3) -> void:
	for i in count:
		await get_tree().process_frame


func _saving() -> void:
	print("[saving]")
	_check(Game.SETTING_DEFAULTS.reduce_motion == false and not Motion.reduced(), "off by default")
	Game.set_setting("reduce_motion", true)
	Game.save.reduce_motion = false
	Game._load()
	_check(typeof(Game.save.reduce_motion) == TYPE_BOOL and Game.save.reduce_motion, "saved and loaded")
	var old: Dictionary = Game.save.duplicate(true)
	old.erase("reduce_motion")
	old.bank = 77
	FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(old))
	Game.save.reduce_motion = false
	Game._load()
	_check(Game.save.bank == 77 and not Game.save.reduce_motion, "a save without it loads, setting off")
	Game._save()


func _camera(calm: bool) -> void:
	Game.shake.emit(1.0)
	_p.impact.emit(1.0)
	var moved := 0.0
	var rolled := 0.0
	for i in 20:
		await get_tree().process_frame
		moved = maxf(moved, _rig.camera.position.length())
		rolled = maxf(rolled, absf(_rig.camera.rotation.z))
	_check((moved < 0.001 and rolled < 0.001) if calm else moved > 0.05, "shake and landing dip: %.3f m, %.3f rad" % [moved, rolled])
	await _ticks(90)
	# Airborne, falling fast and high up: the values the view would tip and pull back by.
	_rig._air = 1.0
	_rig._high = 1.0
	_rig._fall_tilt = 1.0
	_rig._pull = 1.0
	_rig._steep = 0.0
	_rig._update_view(0.0)
	var tipped: float = rad_to_deg(_rig.pitch - _rig.rotation.x)
	_check(absf(tipped) < 1.0 if calm else tipped > 15.0, "airborne tilt %.1f degrees" % tipped)
	_rig._intro = 1.0
	_rig._intro_wait = 10.0
	_rig._update_fov()
	var zoomed: float = _rig.camera.fov
	_rig._intro = 0.0
	_rig._intro_wait = 0.0
	_rig._update_fov()
	_check(is_equal_approx(zoomed, _rig.camera.fov) == calm, "intro zoom: %.1f against %.1f" % [zoomed, _rig.camera.fov])
	_rig._intro = 1.0
	_rig._intro_time = 1.8
	_rig._run_intro(0.02, 0.0)
	_check(_rig.is_intro_running() != calm, "intro end: %s" % ("cut" if calm else "flight"))
	_rig._intro = 0.0
	# Automatic turning while running sideways.
	_rig._since_look = 100.0
	_rig.yaw = 0.0
	var kept := _p.velocity
	_p.velocity = Vector3(7, 0, 0)
	_rig._auto_turn(0.1)
	_p.velocity = kept
	var turned := absf(_rig.yaw)
	_check(is_equal_approx(turned, 1.1 * 0.1 * (Motion.TURN_SHARE if calm else 1.0)), "automatic turn %.4f rad in 0.1 s" % turned)


func _freeze(calm: bool) -> void:
	await _ticks(Fx.STOP_GAP_TICKS + 5)
	var before := Engine.time_scale
	Fx.hit_stop(self, 0.05)
	var during := Engine.time_scale
	await get_tree().create_timer(0.3, true, false, true).timeout
	_check((during == before) if calm else during < before * 0.1, "hit-stop time scale %.2f" % during)
	_check(Engine.time_scale == before, "time scale back")


func _particles(calm: bool) -> void:
	Fx.goal(self, _p.global_position + Vector3.UP * 2.0)
	var pool := get_tree().current_scene.find_child(Fx.POOL_NAME + "*", false, false)
	# The pool is made anew after a switch: the newest one holds the emitters.
	var confetti: int = Fx._emitters[&"confetti"][0].amount
	var stars: int = Fx._emitters[&"stars"][0].amount
	# The lowest quality (which the game may pick by itself in a window) already halves them.
	var full := [8, 4] if Fx._low else [16, 7]
	_check(confetti == Motion.count(full[0]) and stars == Motion.count(full[1]) and (confetti < full[0]) == calm, "confetti %d, stars %d per burst" % [confetti, stars])
	var holder := Node3D.new()
	_main.add_child(holder)
	Parts.puff(holder, _p.global_position, Color.WHITE, 18, 5.0)
	var puffs: int = holder.get_child(0).amount
	_check(puffs == (6 if calm else 18), "puff of %d" % puffs)
	holder.queue_free()


func _hurt(calm: bool) -> void:
	await _ticks(100)
	Game.hearts = 3
	var flash: Control = _hud.flash
	flash.set_meta(&"flashed", -10000)
	var hidden := false
	var shown := true
	var toggles := 0
	var peak := 0.0
	var rise := 0.0
	var last := flash.modulate.a
	var tinted := false
	_p.take_hit(_p.global_position + Vector3.FORWARD)
	for i in 110:
		await get_tree().process_frame
		var now: bool = _p._visual.visible
		if now != shown:
			toggles += 1
		shown = now
		hidden = hidden or not now
		tinted = tinted or not _p._tinted.is_empty()
		peak = maxf(peak, flash.modulate.a)
		rise = maxf(rise, flash.modulate.a - last)
		last = flash.modulate.a
		if calm and i == 14:
			await _shot("hurt_soft")
	var rate := toggles * 0.5 / 1.2
	if calm:
		_check(not hidden and tinted and _p._tinted.is_empty() and _p._flash_kept.is_empty(), "hurt: no blink, a tint that goes away")
		_check(peak <= 0.41 and rise < 0.1, "red edge peak %.2f, largest step %.3f" % [peak, rise])
		flash.set_meta(&"flashed", -10000)
		var again := Motion.may_flash(flash)
		_check(again and not Motion.may_flash(flash), "no second flash within a third of a second")
	else:
		_check(hidden, "hurt blink as before: about %.1f a second (MORE THAN 3)" % rate)
		_check(peak > 0.9, "red flash %.2f" % peak)
	Game.hearts = 3
	Game.hearts_changed.emit(3, 3)
	await _ticks(30)


func _ui(calm: bool) -> void:
	_hud.coin_label.remove_meta(&"flashed")
	_hud._pop(_hud.coin_label)
	_check(is_equal_approx(_hud.coin_label.scale.x, 1.0 if calm else 1.25) and (_hud.coin_label.modulate.a < 1.0) == calm,
			"counter: scale %.2f, alpha %.2f" % [_hud.coin_label.scale.x, _hud.coin_label.modulate.a])
	var button: Button = _hud.shop_button
	_hud._scale_to(button, 0.92, 0.05, false)
	await _ticks(20)
	_check(is_equal_approx(button.scale.x, 1.0 if calm else 0.92), "held button: scale %.2f, shade %.2f" % [button.scale.x, button.modulate.r])
	_hud._scale_to(button, 1.0, 0.1, false)
	await _ticks(20)
	_check(button.modulate == Color.WHITE and is_equal_approx(button.scale.x, 1.0), "released button")
	_hud.show_result({"time": 75.0, "coins": 3, "friends": 1, "friends_total": 5, "medal": 1,
			"best_time": 75.0, "new_best": true, "stars": 1, "stars_best": 1, "new_stars": 1})
	_check(is_equal_approx(_hud.result_panel.scale.x, 1.0 if calm else 0.6), "result panel starts at %.2f" % _hud.result_panel.scale.x)
	await _ticks(120)
	_check(_hud.result_stars[0].modulate.a == 1.0 and is_equal_approx(_hud.result_stars[0].scale.x, 1.0), "result star in place")
	Game._set_state(Game.State.PLAYING)
	await _ticks(10)


func _fireworks() -> void:
	print("[fireworks]")
	for calm: bool in [false, true]:
		Game.set_setting("reduce_motion", calm)
		var show := Fireworks.new()
		add_child(show)
		var most := 0
		var ticks := 0
		var bursts := 0
		while is_instance_valid(show) and ticks < 1500:
			await get_tree().process_frame
			ticks += 1
			if is_instance_valid(show):
				most = maxi(most, show._multi.visible_instance_count)
				bursts = maxi(bursts, show.shots)
		_check(bursts == (4 if calm else 12) and (most <= 24 if calm else most >= 80), "%s: %d bursts, at most %d sparks" % ["on" if calm else "off", bursts, most])


func _own_shake_setting() -> void:
	print("[shake setting]")
	Game.set_setting("reduce_motion", false)
	Game.set_setting("shake", false)
	_check(not Motion.shake() and Motion.freeze() and Motion.camera_move() == 1.0, "shake off alone: only the shake is off")
	Game.set_setting("shake", true)
	_check(Motion.shake(), "shake on again")


func _pages() -> void:
	print("[settings page]")
	Game.set_setting("reduce_motion", false)
	Game.set_paused(true)
	_hud.pause_settings_button.pressed.emit()
	for language: String in ["tr", "en"]:
		Game.set_setting("language", language)
		for phone in PHONES:
			get_window().size = phone
			await _frames(6)
			var heights: Array[float] = []
			for tab: Button in _hud.settings_view.tabs:
				tab.pressed.emit()
				await _ticks(20)
				heights.append(_hud.settings_panel.size.y)
			_hud.settings_view.show_row("reduce_motion")
			await _ticks(5)
			var view := get_viewport().get_visible_rect()
			var problems: Array[String] = []
			if not view.encloses(_hud.settings_panel.get_global_rect()):
				problems.append("panel outside %s" % _hud.settings_panel.get_global_rect())
			for control: Control in _hud.settings_view.pages[_hud.Rows.page_of("reduce_motion")].find_children("*", "Control", true, false) + [_hud.settings_back_button]:
				if not (control is Label or control is Button):
					continue
				if not view.encloses(control.get_global_rect()):
					problems.append("%s outside" % control.text)
				var need := control.get_minimum_size()
				if control is Label and control.autowrap_mode != TextServer.AUTOWRAP_OFF:
					need.x = 0.0
					if control.get_visible_line_count() < control.get_line_count():
						problems.append("hidden lines: %s" % control.text)
				if need.x > control.size.x + 0.5 or need.y > control.size.y + 0.5:
					problems.append("cut: %s" % control.text)
			_check(_hud.toggle_buttons.reduce_motion.is_visible_in_tree() and problems.is_empty()
					and heights.max() - heights.min() < 0.5, "%s %s: panel %s of %.0f %s" % [language, phone, heights, view.size.y, problems])
			await _shot("comfort_%s_%dx%d" % [language, phone.x, phone.y])
	_hud.toggle_buttons.reduce_motion.pressed.emit()
	await _ticks(10)
	_check(Game.save.reduce_motion and _hud.toggle_buttons.reduce_motion.text == "Açık", "the button switches it on")
	await _shot("comfort_on")
	_hud.close_overlay()
	Game.set_paused(false)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(SHOTS)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(SHOTS + name + ".png")
