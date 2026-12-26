extends Node3D
## Lists the triangles of a level by node (desert, or forest as user argument). For tuning only.

func _ready() -> void:
	var id := "forest" if "forest" in OS.get_cmdline_user_args() else "desert"
	var level: Node3D = load("res://scripts/levels/level_%s.gd" % id).new()
	add_child(level)
	await get_tree().physics_frame
	var sums := {}
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var copies := 1
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			copies = node.multimesh.instance_count
		if mesh == null:
			continue
		var top: Node = node
		while top.get_parent() != level:
			top = top.get_parent()
		var key := String(top.name).rstrip("0123456789") if not String(top.name).begins_with("Desert") and not String(top.name).begins_with("Forest") else String(top.name)
		key += "/" + ("Shadows" if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else "looks")
		sums[key] = sums.get(key, 0) + mesh.get_faces().size() / 3 * copies
	var keys := sums.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
	for key: String in keys:
		print("%7d %s" % [sums[key], key])
	Game.reset_run()
	get_tree().quit()
