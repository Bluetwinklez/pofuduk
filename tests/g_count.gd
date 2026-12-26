extends Node3D
## Lists what the triangles of "Bulut Şatosu" are spent on.


func _ready() -> void:
	Game.save.level = "sky"
	var level: Node3D = load("res://scripts/levels/level_sky.gd").new()
	add_child(level)
	var sums := {}
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node is MultiMeshInstance3D else null)
		if mesh == null:
			continue
		var key := "%s/%s" % [node.get_parent().name, node.name]
		sums[key] = mesh.get_faces().size() / 3 * (node.multimesh.instance_count if node is MultiMeshInstance3D else 1)
	var keys := sums.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
	var total := 0
	for key: String in keys:
		total += sums[key]
	for key: String in keys.slice(0, 32):
		print(sums[key], " ", key)
	print("total ", total)
	Game.reset_run()
	get_tree().quit()
