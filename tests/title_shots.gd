extends Node
## Pictures of the title in every screen shape and language, and what they cost. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/title_shots.tscn -- <folder> [all|quick|bare|animals|menus|map|toast]

const SIZES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(1024, 768), Vector2i(1334, 750), Vector2i(932, 430), Vector2i(390, 844)]

var _folder := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://build/s")
	var what := args[1] if args.size() > 1 else "all"
	DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	Game.device_locale = "tr"
	Game.in_hub = false
	Game.skip_title = false
	Game.save.merge({"quality": 1, "hat": "", "face": "", "neck": "", "back": "", "character": "chick", "muted": true, "level": "meadow", "language": "tr"}, true)
	Game.save.levels = {"meadow": {"best_time": 83.0, "best_friends": 3, "medal": 2, "done": true, "stars": 3, "treasures": 7},
			"snow": {"best_time": 0.0, "stars": 1, "treasures": 2}}
	Game.apply_language()
	Game.apply_settings()
	await get_tree().process_frame
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	var hud: CanvasLayer = main.get_node("Hud")
	match what:
		"animals":
			for entry: Dictionary in Game.CHARACTERS:
				Game.set_character(entry.id)
				await _shot("844x390_" + entry.id, 1.4)
		"bare":
			hud.visible = false
			await _shot("bare")
			get_window().size = SIZES[1]
			await _shot("bare_tablet")
		"toast":
			await _toasts(main)
		"map":
			hud._open_overlay("map")
			await _shot("map")
			get_window().size = SIZES[4]
			await _shot("map_upright")
		"menus":
			hud._open_overlay("shop")
			await _shot("shop")
			hud.close_overlay()
			hud._open_overlay("settings")
			await _shot("settings")
			hud.close_overlay()
			Game.set_setting("quality", 0)
			await _shot("low")
		_:
			for size in (SIZES.slice(0, 1) if what == "quick" else SIZES):
				get_window().size = size
				await get_tree().process_frame
				for language: String in (["tr"] if what == "quick" else ["tr", "en"]):
					Game.save.language = language
					Game.apply_language()
					await _shot("%dx%d_%s" % [size.x, size.y, language])
					if what == "all":
						var inset := Vector4(47, 0, 47, 21) if size.x > size.y else Vector4(0, 47, 0, 34)
						if size == Vector2i(1024, 768):
							inset = Vector4(0, 24, 0, 20)
						var safe := Rect2(inset.x, inset.y, size.x - inset.x - inset.z, size.y - inset.y - inset.w)
						Native.safe_area_source = func() -> Array: return [safe, Vector2(size)]
						hud._fit_root()
						await _shot("%dx%d_%s_safe" % [size.x, size.y, language])
						Native.safe_area_source = Callable()
						hud._fit_root()
	Game.save = saved
	Game._save()
	Game.apply_language()
	Game.apply_settings()
	get_tree().quit()


## The village with the notice of the lowered quality while somebody speaks, at every gate.
func _toasts(old: Node) -> void:
	old.free()
	preload("res://tests/z_hub_progress.gd").apply_save("complete")
	Game.save.hub_party = true
	Game.in_hub = true
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().create_timer(1.5).timeout
	for language: String in ["tr", "en"]:
		Game.save.language = language
		Game.apply_language()
		for gate: Node3D in main.get_node("Level").portals:
			var ahead := -gate.global_basis.z
			var spot := gate.to_global(Vector3(0, 0, 5.4))
			Game.respawn_requested.emit(Transform3D(Basis.looking_at(Vector3(ahead.x, 0, ahead.z).normalized()), Vector3(spot.x, 0.05, spot.z)))
			await get_tree().create_timer(2.6).timeout
			Game.toast.emit(preload("res://scripts/perf.gd").MESSAGE)
			await _shot("toast_%s_%s" % [gate.entry.id, language], 0.9)
	Game.in_hub = false


func _shot(picture: String, wait := 1.2) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	print("%s: %d triangles, %d draw calls" % [picture, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
