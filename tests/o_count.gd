extends Node3D
## Triangles of every mesh of "Fener Vadisi", largest first: where the budget goes.
## User argument "hub": the same for the full village.


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "lantern"
	Game.in_hub = "hub" in OS.get_cmdline_user_args()
	if Game.in_hub:
		for entry in Game.LEVELS:
			Game.save.levels[entry.id] = {"best_time": 90.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	Game.reset_run()
	var level: Node3D = load(Game.HUB.script if Game.in_hub else "res://scripts/levels/level_lantern.gd").new()
	add_child(level)
	await get_tree().physics_frame
	var rows: Array[Array] = []
	var total := 0
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var times := 1
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			times = node.multimesh.instance_count
		if mesh == null:
			continue
		var count := 0
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			count += (index.size() if index != null and index.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
		rows.append([count * times, times, level.get_path_to(node)])
		total += count * times
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for row in rows.slice(0, 45):
		print("%6d  (x%d)  %s" % row)
	print("RESULT count: %d triangles, %d meshes" % [total, rows.size()])
	Game.in_hub = false
	Game.save = saved
	Game._save()
	get_tree().quit()
