extends Node
## Room guests are only drawn when the level leaves enough of its whole-level triangle limit
## (scripts/net/room_world.gd): three guests of up to 700 triangles need 2100 in every level.
const Budget := preload("res://scripts/net/room_budget.gd")
const NEEDED := 2100


func _ready() -> void:
	await get_tree().process_frame
	var failed := 0
	for place: String in Budget.LIMITS:
		Game.in_hub = place == "hub"
		if place != "hub":
			Game.save.level = place
		Game.reset_run()
		var script: String = "res://scripts/levels/level_hub.gd" if place == "hub" else Game.level_entry(place).script
		var level: Node3D = load(script).new()
		add_child(level)
		for i in 5:
			await get_tree().process_frame
		var whole := Budget.level_triangles(level)
		var left: int = Budget.LIMITS[place][0] - whole
		if left < NEEDED:
			failed += 1
		print("%s %s: whole %d, limit %d, left %d" % ["ok  " if left >= NEEDED else "FAIL", place, whole, Budget.LIMITS[place][0], left])
		level.free()
		await get_tree().process_frame
	print("RESULT room_space: %s" % ("ok" if failed == 0 else "%d failures" % failed))
	get_tree().quit(1 if failed > 0 else 0)
