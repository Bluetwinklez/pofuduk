extends Node
## Before/after pictures of the graphics: the same spots in every place with the full look, one on the
## lowest quality, and the title with each animal. Also prints triangles and draw calls WITH the look
## and everything it adds (tests/q_budget.gd builds levels without it). Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --fixed-fps 60 --quit-after 30000 res://tests/gfx_shots.tscn -- C:/some/folder [place ... | title]

const PlayerScript := preload("res://scripts/player.gd")
const Look := preload("res://scripts/look.gd")
const I18n := preload("res://scripts/i18n.gd")
const Budget := preload("res://tests/q_budget.gd")
const PICTURES := [0, 3, 6, 8]

var _folder := ""
var _camera: Camera3D


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_folder = args.pop_front()
	DirAccess.make_dir_recursive_absolute(_folder)
	args.erase("all")
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "face": "", "neck": "", "back": "", "character": "chick", "hub_coins": 0, "muted": true}, true)
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"best_time": 90.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	for place: String in Look.PLACES:
		if args.is_empty() or place in args:
			await _place(place)
	if args.is_empty() or "title" in args:
		await _titles()
	Game.in_hub = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT gfx_shots: ok")
	get_tree().quit()


func _place(place: String) -> void:
	Game.in_hub = place == "hub"
	if not Game.in_hub:
		Game.save.level = place
	Game.save.quality = 1
	Game.reset_run()
	var script: Script = load(Game.HUB.script if Game.in_hub else Game.level_entry().script)
	var level: Node3D = script.new()
	add_child(level)
	var budget := Budget.new()
	var views: Array[Array] = budget.FOREST_VIEWS
	if Game.in_hub:
		views = budget.HubShot.views()
	elif place != "forest":
		views = budget._along(script.main_path())
	budget.free()
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Game.checkpoint
	add_child(player)
	player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	_camera.make_current()
	Look.apply(level)
	I18n.fit_signs(level)  # as main.gd does
	Game.apply_settings()
	await _view(player, views[0], "")
	for k in 60:
		await get_tree().process_frame
	var worst := Vector2i.ZERO
	for i in views.size():
		var cost := await _view(player, views[i], "%s_%d" % [place, i] if i in PICTURES else "")
		worst = Vector2i(maxi(worst.x, cost.x), maxi(worst.y, cost.y))
		if "all" in OS.get_cmdline_user_args():
			print("  %s %d: %s" % [place, i, cost])
	print("%s with the look: worst view %d triangles, %d draw calls" % [place, worst.x, worst.y])
	Game.save.quality = 0
	Game.apply_settings()
	print("%s low: %s" % [place, await _view(player, views[0], "%s_low" % place)])
	Game.save.quality = 1
	level.free()
	player.free()
	_camera.free()
	await get_tree().process_frame


func _view(player: Node3D, view: Array, picture: String) -> Vector2i:
	var pos: Vector3 = view[0]
	var look: Vector3 = (view[1] as Vector3).normalized()
	player.global_position = pos
	player.rotation.y = atan2(-look.x, -look.z)
	player.reset_physics_interpolation()
	player._update_shadow()
	_camera.global_position = pos + Vector3.UP * 3.2 - look * 6.0
	_camera.look_at(_camera.global_position + look + Vector3.DOWN * 0.3)
	_camera.reset_physics_interpolation()
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if picture != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	return Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))


## The real game on its title, in another level for each animal; the last one also in play.
func _titles() -> void:
	Game.in_hub = false
	var places: Array = Look.PLACES.keys()
	for i in Game.CHARACTERS.size():
		var id: String = Game.CHARACTERS[i].id
		Game.save.character = id
		Game.save.level = places[i % 5]
		Game.state = Game.State.TITLE
		var main: Node = load("res://main.tscn").instantiate()
		add_child(main)
		for k in 90:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/title_%s.png" % [_folder, id])
		main.free()
		await get_tree().process_frame
