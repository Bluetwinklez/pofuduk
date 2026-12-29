extends "res://tests/ui_base.gd"
## The "more below" arrow of the settings stands at the lower edge of the list, and the short
## message covers no text and no button of the pause card, the result card and the photo mode,
## on every screen shape with a notch and in both languages.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 40000 res://tests/z_ui_places.tscn
## With a window and the word "shots" after "--" it also saves pictures to build/places/.

const MESSAGE := "Akıcı olsun diye görüntü kalitesi düşürüldü"

var _shoot := false


func _ready() -> void:
	Game.SAVE_PATH = "user://z_ui_places_%d_test.json" % OS.get_process_id()
	_shoot = "shots" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	_begin()
	Game.save.reduce_motion = true
	var had_flow: bool = Game.room_flow != null
	Game.net.configure("ws://127.0.0.1:1")
	Game._enable_room_controls()
	var main: Node = preload("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	Game.skip_title = true
	add_child(main)
	_hud = main.get_node("Hud")
	await _frames(60)
	for language: String in ["tr", "en"]:
		Game.save.language = language
		Game.apply_language()
		for screen: Array in SCREENS:
			await _screen(screen)
			await _one(screen, "%s %dx%d" % [language, screen[0].x, screen[0].y])
	main.free()
	Game.net.configure("")
	if not had_flow and Game.room_flow != null:
		Game.room_flow.free()
		Game.room_flow = null
	Game.erase_save_files()
	_end("z_ui_places")


func _one(screen: Array, label: String) -> void:
	var hud: CanvasLayer = _hud
	Game.set_paused(true)
	await _rest(0.5)
	await _message(screen, hud.pause_screen, label + " pause")
	hud.open_photo()
	await _rest(0.3)
	_check(hud.photo_view.visible, label + " photo mode opens")
	await _message(screen, hud.photo_view, label + " photo")
	hud.close_overlay()
	hud._open_overlay("settings")
	await _rest(0.3)
	await _arrow(label)
	hud.close_overlay()
	Game.set_paused(false)
	await _frames(2)
	Game.complete_level()
	await _rest(3.5)
	await _message(screen, hud.result_screen, label + " result")
	# Not restart_level: that loads the running scene again, and the running scene is this test.
	Game._set_state(Game.State.PLAYING)
	await _frames(20)


func _arrow(label: String) -> void:
	var view: RefCounted = _hud.settings_view
	var scroll: ScrollContainer = view.scroll
	var more: Control = view._more
	var bar := scroll.get_v_scroll_bar()
	view.turn_to(0, false)
	await _frames(4)
	if bar.max_value - bar.page > 4.0:
		var at := more.get_global_rect()
		var list := scroll.get_global_rect()
		_check(more.visible and absf(at.get_center().x - list.get_center().x) < 1.0
				and absf(at.end.y - list.end.y) < 1.0 and at.size.y > 30.0, label + " arrow at the bottom centre")
		_check(more.mouse_filter == Control.MOUSE_FILTER_IGNORE, label + " arrow lets touches pass")
		await _picture(label + " settings")
		scroll.scroll_vertical = int(bar.max_value)
		await _frames(4)
		_check(not more.visible, label + " no arrow at the end")
		scroll.scroll_vertical = 0
		await _frames(4)
		_check(more.visible and absf(more.get_global_rect().end.y - scroll.get_global_rect().end.y) < 1.0,
				label + " arrow is back at the top of the list")


func _message(screen: Array, on: Control, label: String) -> void:
	var hud: CanvasLayer = _hud
	hud._toast_queue.clear()
	hud._toast_left = 0.0
	hud._on_toast(MESSAGE)
	await _rest(0.4)
	var toast: Rect2 = hud.toast_panel.get_global_rect()
	_check(hud.toast_panel.is_visible_in_tree(), label + " message shows")
	var view := Vector2(screen[0])
	var inset: Vector4 = screen[1]
	var unit := get_viewport().get_visible_rect().size / view
	var safe := Rect2(Vector2(inset.x, inset.y) * unit, (view - Vector2(inset.x + inset.z, inset.y + inset.w)) * unit)
	_check(safe.grow(1.0).encloses(toast), "%s message inside the safe area %s %s" % [label, toast, safe])
	var covered: Array[String] = []
	var places: Array[Node] = [on]
	if on == hud.pause_screen:
		places.append(hud.top_bar)
	for place in places:
		for node: Node in place.find_children("*", "Control", true, false):
			var control := node as Control
			var shows: bool = control is BaseButton or (control is Label and control.text != "") \
					or control is HudScript.StarIcon
			# A counter behind the card is covered by the card already.
			if place == hud.top_bar and hud.pause_panel.get_global_rect().encloses(control.get_global_rect()):
				continue
			# The heading steps back while a message stands in its place.
			if control == hud._covered_title and control.self_modulate.a == 0.0:
				continue
			if shows and control.is_visible_in_tree() and control.get_global_rect().intersects(toast):
				covered.append("%s %s %s" % [control.get_class(), control.get("text"), control.get_global_rect()])
	_check(covered.is_empty(), "%s message covers nothing %s %s" % [label, toast, covered])
	var heading: Label = hud._covered_title
	if heading != null:
		hud._toast_left = 0.01
		await _rest(0.2)
		_check(not hud.toast_panel.visible and heading.self_modulate.a == 1.0, label + " heading is back after the message")
	await _picture(label)
	hud._toast_left = 0.0
	hud.toast_panel.visible = false
	await _frames(2)


func _picture(label: String) -> void:
	if not _shoot:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/places/"))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/places/%s.png" % label.replace(" ", "_"))
