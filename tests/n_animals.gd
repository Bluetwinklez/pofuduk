extends Node
## The playable animals: height, triangle count and lids that cover the whole eye.
## Run headless: res://tests/n_animals.tscn

const PlayerModel := preload("res://scripts/player_model.gd")
## Height in metres; the game's camera, hats and cages count on it.
const HEIGHTS := {"chick": 1.272, "cat": 1.320, "rabbit": 1.348, "frog": 1.116, "fox": 1.318, "penguin": 1.256, "raccoon": 1.273, "crocodile": 1.128}

var _bad := 0


func _ready() -> void:
	for entry: Dictionary in Game.CHARACTERS:
		_check(entry.id)
	print("RESULT n_animals: ", "FAIL %d" % _bad if _bad else "ALL OK")
	get_tree().quit(1 if _bad else 0)


func _check(id: String) -> void:
	var root := PlayerModel.build(id)
	var top := 0.0
	var low := 9.0
	var triangles := 0
	for node in root.get_children():
		if node is MeshInstance3D and node.mesh and String(node.name) in PlayerModel.PARTS + PlayerModel.EXTRA_PARTS:
			var box: AABB = node.mesh.get_aabb()
			top = maxf(top, node.position.y + box.end.y)
			low = minf(low, node.position.y + box.position.y)
			triangles += node.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	var head := root.get_node("Head") as MeshInstance3D
	var arrays := head.mesh.surface_get_arrays(0)
	var face: Dictionary = PlayerModel.FACES[id]
	var size: float = face.size
	var lid := Vector3(size * 1.12, size * 1.34, float(face.far) * size * 2.0) * 0.5
	var turn := Basis.from_euler(Vector3(deg_to_rad(face.pitch), -deg_to_rad(face.yaw), 0))
	var ink := 0
	var worst := 0.0
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var color: Color = arrays[Mesh.ARRAY_COLOR][i]
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i] + head.position - face.at
		if maxf(color.r, color.b) > 0.3 or color.g > 0.2 or at.length() > size * 0.75:
			continue
		var local := turn.inverse() * at
		if local.z > 0.0:
			continue  # inside the head
		ink += 1
		worst = maxf(worst, (local / lid).length())
	var friend := PlayerModel.friend(id)
	var counts: Array[int] = []
	for mesh: Mesh in friend:
		counts.append(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3)
	print("%s: %.3f m, lowest %.3f, %d triangles, friend %s, %d eye points, reach %.2f of the lid" % [id, top, low, triangles, counts, ink, worst])
	_expect(absf(top - HEIGHTS[id]) < 0.002 and absf(low) < 0.01, id + " height")
	_expect(triangles < 1500, id + " triangles")
	_expect(counts[0] <= 1100 and counts[1] <= 520, id + " friend triangles")
	_expect(ink > 5 and worst < 1.0, id + " lid covers the eye")
	root.free()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL ", what)
