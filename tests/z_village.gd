extends "res://tests/q_budget.gd"
## Only the village of q_budget (same views, same limits), and pictures of the real game: arrival,
## in front of every gate, the stall, the boards, and the layout from above. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/z_village.tscn -- <folder> [mid|complete]

const VillageScript := preload("res://scripts/levels/level_hub.gd")
const Progress := preload("res://tests/z_hub_progress.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")
const PerfScript := preload("res://scripts/perf.gd")
const VILLAGE_TRIANGLE_LIMIT: int = 76000
const VILLAGE_DRAW_LIMIT: int = 75

var _worst: Vector2i = Vector2i.ZERO
var _diet_only: bool = false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 else "res://build/shots/village/now"
	var state := args[1] if args.size() > 1 else "complete"
	_diet_only = args.size() > 2 and args[2] == "diet-only"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	var windowed := DisplayServer.get_name() != "headless"
	var saved := Game.save.duplicate(true)
	Game.save.quality = 1
	Game.save.hat = ""
	Game.save.face = ""
	Game.save.neck = ""
	Game.save.back = ""
	Game.save.character = "chick"
	Game.save.level = "forest"
	Game.save.hub_coins = 0
	Game.save.muted = true
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"best_time": 90.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	Game.in_hub = true
	await _level(Game.HUB, windowed)
	if windowed:
		print("P5 hub worst view: %d triangles, %d draws (water %s)" % [_worst.x, _worst.y, "hidden" if _diet_only else "on"])
		_check(_worst.x <= VILLAGE_TRIANGLE_LIMIT, "village view triangles exceed P5 limit of %d" % VILLAGE_TRIANGLE_LIMIT)
		_check(_worst.y <= VILLAGE_DRAW_LIMIT, "village view draw calls exceed P5 limit of %d" % VILLAGE_DRAW_LIMIT)
		if not _diet_only:
			await _real_game(state)
	Game.in_hub = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT village: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _count(level: Node3D) -> int:
	var water: MeshInstance3D = level.get_node_or_null("FountainWater") as MeshInstance3D
	_check(water != null, "village is missing its water mesh")
	if water != null:
		water.visible = not _diet_only
	return super(level)


func _view(player: Node3D, view: Array, picture: String) -> Vector2i:
	var found: Vector2i = await super(player, view, picture)
	_worst = Vector2i(maxi(_worst.x, found.x), maxi(_worst.y, found.y))
	return found


func _real_game(state: String) -> void:
	Progress.apply_save(state)
	Game.save.muted = true
	Game.save.quality = 2
	Game.save.hub_party = true
	Game.apply_settings()
	Game.skip_title = true
	Game.in_hub = true
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	var hub: Node3D = main.get_node("Level")
	await _shoot("real_arrival", 1.6)
	_check_water_warmup(main)
	for gate: Node3D in hub.portals:
		_put(gate.to_global(Vector3(0, 0, 5.4)), -gate.global_basis.z)
		await _shoot("real_gate_%s" % gate.entry.id, 1.3)
	var stall := VillageScript.around(VillageScript.STALL.x, VillageScript.STALL.y - 6.0)
	_put(stall, VillageScript.around(VillageScript.STALL.x, VillageScript.STALL.y) - stall)
	await _shoot("real_stall", 1.3)
	var tent := VillageScript.around(VillageScript.TENT.x, VillageScript.TENT.y - 6.0)
	_put(tent, tent)
	await _shoot("real_tent", 1.3)
	for board: Node3D in [hub.get_node("Board"), hub.goal_board]:
		_put(board.to_global(Vector3(0, 0, 3.6)), -board.global_basis.z)
		await _shoot("real_board_%s" % board.name, 1.3)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 50
	main.get_node("Hud").visible = false
	eye.position = Vector3(0, 30, 21)
	eye.look_at(Vector3(0, 0, 0.8))
	eye.make_current()
	await _shoot("real_above", 0.4)
	eye.position = Vector3(0, 9, 17)
	eye.look_at(Vector3(0, 1.0, -4))
	await _shoot("real_wide", 0.4)
	eye.position = Vector3(3.2, 2.5, 4.7)
	eye.look_at(Vector3.UP * 1.1)
	await _shoot("real_fountain_a", 0.4)
	await _shoot("real_fountain_b", 0.21)
	eye.free()
	main.free()
	Game.reset_run()


func _check_water_warmup(main: Node) -> void:
	var perf: PerfScript = main.get_node_or_null("Perf") as PerfScript
	_check(perf != null, "village has no shader warm-up")
	if perf == null:
		return
	perf.warm_up()
	var holder: Node = main.find_child("WarmUp", true, false)
	var found: bool = false
	if holder != null:
		for node: Node in holder.get_children():
			var item: MeshInstance3D = node as MeshInstance3D
			if item != null and item.material_override is ShaderMaterial:
				var material: ShaderMaterial = item.material_override as ShaderMaterial
				found = found or material.shader == Decor.WATER_SHADER
	if found:
		print("  warm-up includes shaders/fountain.gdshader")
	_check(found, "village shader warm-up skipped the fountain")


func _put(pos: Vector3, look: Vector3) -> void:
	look.y = 0.0
	Game.respawn_requested.emit(Transform3D(Basis.looking_at(look.normalized()), Vector3(pos.x, 0.05, pos.z)))


func _shoot(picture: String, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	print("  %s: %d triangles, %d draw calls (real game)" % [picture, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
