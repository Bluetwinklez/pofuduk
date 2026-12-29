extends "res://tests/ui_base.gd"
## Settings -> Data -> Licences: row exists, dialog opens and closes with Back and ui_cancel,
## legal text stays untranslated and includes Godot Engine, MIT, every copyright line from THIRD_PARTY.md
## and the engine's third-party copyright lines and licence texts; its end can be scrolled to and
## neither the first open nor a frame while the rest is written is slow.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/z_licences.tscn

const LicenceNotes := preload("res://scripts/ui/licence_notes.gd")
const SLOW_MS := 150.0  ## about 100 ms is the aim; some room for a busy machine


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_begin()
	Game.state = Game.State.TITLE
	_hud = HudScript.new()
	add_child(_hud)
	await _frames(6)
	await _test_licences()
	_hud.free()
	_end("z_licences")


func _test_licences() -> void:
	_hud._open_overlay("settings")
	var view: RefCounted = _hud.settings_view
	view.turn_to(Rows.page_of("licences"), false)
	await _frames(3)
	_check(Rows.useful("licences"), "licences row is useful")
	_check(view.actions.has("licences"), "licences action button exists")
	var row: Button = view.actions.licences
	_check(row.is_visible_in_tree(), "licences row is visible")
	_check(row.atr(row.text) == "Lisanslar", "row label in Turkish")
	Game.set_setting("language", "en")
	await _frames(2)
	_check(row.atr(row.text) == "Licences", "row label in English")
	Game.set_setting("language", "tr")
	await _frames(2)
	view.scroll.ensure_control_visible(row)
	await _frames(2)
	_check(view.licences_screen == null, "dialog text built lazily on first open")

	# Opened through the signal of the row, so that only its own work is measured. Another program can
	# hold up a single frame: a slow one is measured again, and what the page itself does stays slow.
	var open_ms := 0.0
	var worst := 0.0
	for attempt in 3:
		if attempt > 0:
			for label in view.licences_box.get_children():
				label.free()
			view.licences_ready = false
			await _frames(3)
		var start := Time.get_ticks_usec()
		if attempt == 0:
			row.pressed.emit()
		else:
			view._write_licences(LicenceNotes.chunks())
		open_ms = (Time.get_ticks_usec() - start) / 1000.0
		worst = 0.0
		var frames := 0
		start = Time.get_ticks_usec()
		while not view.licences_ready and frames < 2000:
			var before := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
			frames += 1
		print("     first open %.1f ms, %d pieces, %d frames, longest frame %.1f ms, all after %.0f ms" % [open_ms,
				view.licences_box.get_child_count(), frames, worst, (Time.get_ticks_usec() - start) / 1000.0])
		if open_ms < SLOW_MS and worst < SLOW_MS:
			break
	_check(view.licences_ready, "the whole text is written")
	_check(open_ms < SLOW_MS, "first open is not slow: %.1f ms" % open_ms)
	_check(worst < SLOW_MS, "no frame stands still while the rest is written: %.1f ms" % worst)
	await _frames(3)
	_check(view.licences_screen != null and view.licences_screen.visible, "licences dialog opens")
	_check(not _hud.settings_screen.visible, "settings hidden while licences dialog is open")
	_check(view.licences_back.has_focus(), "focus on licences back button")
	_check(view.licences_text.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED, "legal text does not auto-translate")
	_check(view.licences_text.get_theme_font_size("font_size") == 20, "legal text uses font size 20")
	_check(view.licences_text.autowrap_mode != TextServer.AUTOWRAP_OFF, "legal text autowraps")

	var body := _body(view)
	print("     %d characters" % body.length())
	_check(body == LicenceNotes.text(), "the pieces give the whole text, nothing lost")
	_check(body.contains("Godot Engine"), "text contains Godot Engine")
	_check(body.contains("MIT"), "text contains MIT")
	var notices := FileAccess.get_file_as_string("res://THIRD_PARTY.md")
	var copyrights := 0
	for line: String in notices.split("\n"):
		var clean := line.strip_edges()
		if clean.begins_with("Copyright "):
			copyrights += 1
			_check(body.contains(clean), "contains notice: %s" % clean)
	_check(copyrights >= 3, "THIRD_PARTY.md contains at least 3 copyright lines: %d" % copyrights)

	Game.set_setting("language", "en")
	await _frames(2)
	_check(_body(view) == body, "legal text stays English when language changes")
	Game.set_setting("language", "tr")
	await _frames(2)

	_engine_notices(body)
	await _to_the_end(view)

	for screen: Array in [SCREENS[1], SCREENS[4]]:
		await _screen(screen)
		var view_rect := get_viewport().get_visible_rect()
		var scale_x: float = view_rect.size.x / float(screen[0].x)
		var bounds := Rect2(Vector2(screen[1].x, screen[1].y) * scale_x,
				Vector2(float(screen[0].x) - screen[1].x - screen[1].z, float(screen[0].y) - screen[1].y - screen[1].w) * scale_x)
		_check(bounds.grow(1.0).encloses(view.licences_panel.get_global_rect()), "dialog fits safe area on %s" % [screen[0]])
	await _screen(SCREENS[1])

	await _tap(view.licences_back)
	await _frames(3)
	_check(not view.licences_screen.visible and _hud.settings_screen.visible and _hud._overlay == "settings", "back closes licences dialog")
	_check(row.has_focus(), "focus returns to licences row")

	view.scroll.ensure_control_visible(row)
	await _frames(2)
	await _tap(row)
	await _frames(3)
	_check(view.licences_screen.visible and not _hud.settings_screen.visible, "licences dialog reopens")
	await _send_cancel()
	await _frames(3)
	_check(not view.licences_screen.visible and _hud.settings_screen.visible and _hud._overlay == "settings", "ui_cancel closes licences and keeps settings")
	_check(row.has_focus(), "focus returns to licences row on ui_cancel")

	await _send_cancel()
	await _frames(3)
	_check(not _hud.settings_screen.visible and _hud._overlay == "", "second ui_cancel closes settings")


func _body(view: RefCounted) -> String:
	var pieces := PackedStringArray()
	for label: Label in view.licences_box.get_children():
		pieces.append(label.text)
	return "\n".join(pieces)


## Copyright lines of the engine's parts and the text of every licence; villager voices before the list.
func _engine_notices(body: String) -> void:
	var wanted := {"freetype": 0, "zlib": 0, "mbed": 0}
	var missing := 0
	for entry: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in entry.parts:
			for owner: String in part.copyright:
				if not body.contains(owner):
					missing += 1
				for name: String in wanted:
					if str(entry.name).to_lower().contains(name) and body.contains(owner):
						wanted[name] += 1
	_check(missing == 0, "every copyright line of the engine's parts is there, %d missing" % missing)
	for name: String in wanted:
		_check(wanted[name] > 0, "%s copyright lines: %d" % [name, wanted[name]])
	var texts := Engine.get_license_info()
	var without := texts.values().filter(func(text: String) -> bool: return not body.contains(text.strip_edges()))
	_check(texts.size() > 1 and without.is_empty(), "full text of all %d licences" % texts.size())
	var voices := body.find("Villager voices")
	_check(voices >= 0 and voices < body.find("Third-party components"), "villager voices come before the engine's list")


func _to_the_end(view: RefCounted) -> void:
	var scroll: ScrollContainer = view.licences_scroll
	scroll.scroll_vertical = 1 << 30
	await _frames(3)
	var box: VBoxContainer = view.licences_box
	var last: Label = box.get_child(box.get_child_count() - 1)
	var end := last.get_global_rect().end.y
	_check(scroll.scroll_vertical > 10000 and end <= scroll.get_global_rect().end.y + 1.0 and end > scroll.get_global_rect().position.y,
			"the end of the text can be scrolled to: %d" % scroll.scroll_vertical)
	_check(last.get_visible_line_count() == last.get_line_count(), "the last piece shows all its lines")
	# A finger moves it too.
	var at := scroll.get_global_rect().get_center()
	var before := scroll.scroll_vertical
	_finger(at, true)
	await _frames(2)
	for i in 4:
		at.y += 40.0
		# A ScrollContainer follows the movement, so the event has to carry it.
		var event := InputEventScreenDrag.new()
		event.position = get_viewport().get_final_transform() * at
		event.relative = get_viewport().get_final_transform().basis_xform(Vector2(0, 40))
		event.screen_relative = event.relative
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(1)
	_finger(at, false)
	await _frames(20)
	_check(scroll.scroll_vertical < before, "a finger scrolls the text: %d -> %d" % [before, scroll.scroll_vertical])
	scroll.scroll_vertical = 0
	await _frames(2)


func _send_cancel() -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = pressed
		get_viewport().push_input(ev, true)
		await _frames(1)
