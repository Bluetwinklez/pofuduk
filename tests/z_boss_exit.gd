extends "res://tests/z_close_save.gd"

const Probe := preload("res://tests/boss_arenas.gd").Probe
const Boss := preload("res://scripts/things/boss_base.gd")

func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if not args.is_empty() else "snow"
	Game.save.level = id
	Game.in_hub = false
	Game.brave = true
	Game.reset_run()
	var level: Node3D = load(Game.level_entry(id).script).new()
	add_child(level)
	var boss: Boss = level.get_node("Boss")
	var player := Probe.new()
	add_child(player)
	Game.player = player
	Game.start_level()
	player.global_position = boss.center + Vector3.RIGHT * 5
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(boss.is_fighting(), id + " fight starts")
	player.global_position = boss.center + Vector3.RIGHT * 40
	for frame in 240:
		await get_tree().physics_frame
	check(not boss.is_fighting() and not level.get_node("Goal").monitoring, id + " leaving resets fight and locks goal")
	player.global_position = boss.center + Vector3.RIGHT * 5
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(boss.is_fighting() and boss.hits == 0, id + " re-entry starts fresh")
	player.free()
	level.free()
