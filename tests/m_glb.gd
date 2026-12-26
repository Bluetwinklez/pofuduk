extends Node
func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		extra = " aabb=%s surfaces=%d" % [mi.get_aabb(), mi.mesh.get_surface_count()]
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				extra += " mat[%s %s]" % [m.resource_name, (m as BaseMaterial3D).albedo_color]
	print("  ".repeat(depth), n.name, " (", n.get_class(), ")", extra)
	for c in n.get_children():
		_dump(c, depth + 1)
func _ready() -> void:
	var ps: PackedScene = load("res://models/tree_test.glb")
	var inst := ps.instantiate()
	add_child(inst)
	_dump(inst, 0)
	get_tree().quit()
