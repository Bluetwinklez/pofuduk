extends "res://tests/z_close_save.gd"

const FOLDER := "res://build/astra/shots/"
const Hud := preload("res://scripts/hud.gd")

func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	var place := args[0] if not args.is_empty() else "hub"
	var windowed := DisplayServer.get_name() != "headless"
	if windowed:
		get_window().size = Vector2i(1024, 768) if place == "tablet" else Vector2i(844, 390)
		check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER)) == OK, "picture folder")
	Game.skip_title = place != "menus" and place != "tablet"
	Game.in_hub = place == "hub"
	Game.save.level = place if Game.skip_title and not Game.in_hub else "meadow"
	Game.brave = place == "meadow"
	Game.save.reduce_motion = true
	var had_flow: bool = Game.room_flow != null
	if not Game.skip_title:
		Game.net.configure("ws://127.0.0.1:1")
		Game._enable_room_controls()
	var main: Node = preload("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	var hud: Hud = main.get_node("Hud")
	await frames(18)
	if not Game.skip_title:
		await shot(place + "_title", hud.title_screen.is_visible_in_tree())
		hud._open_overlay("shop")
		await shot(place + "_wardrobe", hud.shop_screen.is_visible_in_tree())
		if place == "menus":
			hud.wardrobe.extras_button.pressed.emit()
			await shot("outfit_presets", hud.wardrobe.extras.visible)
		hud.close_overlay()
		if place == "menus":
			hud._open_overlay("settings")
			for i in hud.settings_view.pages.size():
				hud.settings_view.turn_to(i)
				await shot("settings_%d" % i, hud.settings_view.pages[i].is_visible_in_tree())
			hud.settings_action("show_code")
			await shot("save_code", hud.save_code_view.screen.visible)
			hud.close_overlay()
			for panel: String in ["map", "album"]:
				hud._open_overlay(panel)
				await shot(panel, hud.world_map.screen.is_visible_in_tree() if panel == "map" else hud.album_view.screen.is_visible_in_tree())
				hud.close_overlay()
			hud.title_room_button.pressed.emit()
			await shot("room", hud.room_view.screen.visible)
			hud.close_overlay()
	else:
		await frames(110)
		await shot(place + ("_brave" if Game.brave else ""), Game.is_playing())
		if place in ["snow", "sky", "forest"]:
			var boss: Node3D = main.get_node_or_null("Level/Boss")
			check(boss != null, place + " boss")
			if boss:
				var camera := Camera3D.new()
				main.add_child(camera)
				camera.global_position = boss.global_position + Vector3(4, 3, 6)
				camera.look_at(boss.global_position + Vector3.UP)
				camera.make_current()
				await shot(place + "_boss", boss.is_visible_in_tree())
		if place == "lantern":
			Game.set_paused(true)
			await shot("pause", Game.state == Game.State.PAUSED)
			hud.open_photo()
			await shot("photo", hud._overlay == "photo")
			hud.close_overlay()
			Game.set_paused(false)
			Game.complete_level()
			await frames(100)
			await shot("result_chest", hud.result_panel.is_visible_in_tree())
	main.free()
	if place in ["menus", "tablet"]:
		Game.net.configure("")
		if not had_flow and Game.room_flow != null:
			Game.room_flow.free()
			Game.room_flow = null

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func shot(label: String, visible: bool) -> void:
	check(visible, label + " visible")
	await frames(10)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	check(picture != null and picture.get_size() == get_window().size and picture.save_png(FOLDER + label + ".png") == OK, label + " captured")
