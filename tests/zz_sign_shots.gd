extends Node
## Temporary: pictures of the village and the screen places of its signs. Args: folder.

const Progress := preload("res://tests/z_hub_progress.gd")
const HubScript := preload("res://scripts/levels/level_hub.gd")


func _ready() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var want: PackedStringArray = OS.get_cmdline_user_args()[1].split("x")
	get_window().borderless = true
	get_window().position = Vector2i.ZERO
	get_window().size = Vector2i(int(want[0]), int(want[1]))
	for k in 8:
		await get_tree().process_frame
	print("window ", get_window().size, " screen ", DisplayServer.screen_get_size())
	var saved := Game.save.duplicate(true)
	var size := get_window().size
	for language: String in ["tr", "en"]:
		Progress.apply_save("fresh")
		Game.save.merge({"muted": true, "quality": 2, "language": language, "hub_party": true}, true)
		Game.apply_settings()
		Game.skip_title = true
		Game.in_hub = true
		var main: Node = load("res://main.tscn").instantiate()
		add_child(main)
		var hub: Node3D = main.get_node("Level")
		var tag := "%dx%d_%s" % [size.x, size.y, language]
		await _wait(3.0)
		await _picture(folder, tag + "_1_arrival", hub, main)
		for spot: Array in [["2_half", Vector3(0, 0, 5.2), Vector3(0, 0, -1)], ["3_board", Vector3(2.3, 0, 9.6), Vector3(0.55, 0, -0.85)]]:
			Game.respawn_requested.emit(Transform3D(Basis.looking_at((spot[2] as Vector3).normalized()), spot[1]))
			await _wait(2.0)
			await _picture(folder, tag + "_" + spot[0], hub, main)
		main.free()
		Game.reset_run()
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game.apply_settings()
	Game._save()
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(folder: String, picture: String, hub: Node3D, main: Node) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, picture])
	var camera := get_viewport().get_camera_3d()
	var canvas := get_viewport().get_visible_rect().size
	var hud: CanvasLayer = main.get_node("Hud")
	print("%s: %d triangles, %d draws; canvas %s camera %s" % [picture, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), canvas, camera.global_position.snapped(Vector3.ONE * 0.01)])
	var covers := {"coins": (hud.coin_label as Control).get_parent().get_parent().get_global_rect(), "coin": (hud.coin_label as Control).get_parent().get_global_rect(), "pause": (hud.pause_button as Control).get_global_rect()}
	print("  covers ", covers)
	for gate: Node3D in hub.portals:
		var rect := Rect2()
		var first := true
		# The blue board with the name, without its marks.
		for corner: Vector2 in [Vector2(-2.74, 0.1), Vector2(2.74, 0.1), Vector2(-2.74, 0.9), Vector2(2.74, 0.9)]:
			var label := gate.get_node("NameLabel") as Node3D
			var at := camera.unproject_position(label.global_position + gate.global_basis.x * corner.x * 0.86 + Vector3.UP * (corner.y - 0.5) * 0.86)
			rect = Rect2(at, Vector2.ZERO) if first else rect.expand(at)
			first = false
		var name_label := gate.get_node("NameLabel") as Label3D
		var wide := ThemeDB.fallback_font.get_string_size(name_label.tr(name_label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * name_label.pixel_size
		var a := camera.unproject_position(name_label.global_position - gate.global_basis.x * wide * 0.5)
		var b := camera.unproject_position(name_label.global_position + gate.global_basis.x * wide * 0.5)
		var text := Rect2(a, Vector2.ZERO).expand(b)
		text = text.grow_individual(0, name_label.pixel_size * 48.0 / wide * text.size.x, 0, name_label.pixel_size * 48.0 / wide * text.size.x)
		var under: Array = covers.keys().filter(func(key: String) -> bool: return key != "coins" and (covers[key] as Rect2).intersects(text))
		var off := not Rect2(Vector2.ZERO, canvas).encloses(text)
		print("  %s text %s%s%s" % [gate.entry.id, Rect2i(text), " UNDER %s" % [under] if under else "", " OFF SCREEN" if off else ""])
