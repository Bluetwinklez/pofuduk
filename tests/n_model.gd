extends Node
## Builds every animal with every hat and checks parts, height, ground contact and budgets.

const PlayerModel := preload("res://scripts/player_model.gd")
const FaceScript := preload("res://scripts/model_face.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const PARTS: Array[String] = ["Body", "Head", "Tail", "FootL", "FootR"]
const ARMS: Array[String] = ["ArmL", "ArmR"]
const EARS: Array[String] = ["EarL", "EarR"]
## Hats and wearables that exist as models but may not be in Game.HATS yet.
const HATS: Array[String] = ["pirate", "wizard", "chef", "flowers", "explorer", "propeller", "cowboy",
	"bucket", "pompom", "mushroom", "headphones", "knight"]
const WEAR: Array[String] = ["scarf", "cape", "backpack", "bowtie", "bandana", "glasses"]

var _failed := 0


func _ready() -> void:
	for animal in Game.CHARACTERS:
		for hat in Game.HATS:
			_check(animal.id, hat.id)
		for hat in HATS:
			_check(animal.id, hat)
		for acc in WEAR:
			_check_wear(animal.id, acc)
		_check_face(animal.id)
		_check_friend(animal.id)
	_check_others()
	# The built-in animals must still work when a model file is missing.
	for animal in Game.CHARACTERS:
		var parts: Array = PlayerModel._bake(PlayerModel._parts_for(animal.id))
		_expect(parts.size() >= 4, animal.id + " fallback")
	_expect(PlayerModel._load_parts("nothing").is_empty(), "missing file gives no parts")
	print("RESULT n_model: ", "ok" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(0 if _failed == 0 else 1)


func _check(id: String, hat: String) -> void:
	var model: Node3D = PlayerModel.build(id, hat)
	add_child(model)
	var label := "%s + %s" % [id, hat if hat != "" else "no hat"]
	var box := AABB()
	var feet := 10.0
	var triangles := 0
	var surfaces := 0
	var wanted := PARTS + ARMS
	if id in ["cat", "rabbit", "fox", "raccoon"]:
		wanted += EARS
	for part in wanted:
		var node := model.get_node_or_null(part) as MeshInstance3D
		_expect(node != null, label + ": part " + part)
		if node == null:
			continue
		_expect(node.position != Vector3.ZERO, label + ": pivot of " + part)
		var part_box := node.global_transform * node.get_aabb()
		box = part_box if box.size == Vector3.ZERO else box.merge(part_box)
		if part.begins_with("Ear") or part.begins_with("Arm"):
			_expect((part_box.get_center().x < 0) == part.ends_with("L"), label + ": side of " + part)
			_expect(part_box.grow(0.03).has_point(node.global_position), label + ": pivot at the root of " + part)
		if part.begins_with("Foot"):
			feet = minf(feet, part_box.position.y)
			_expect(absf(part_box.position.y) < 0.03, label + ": " + part + " on the ground")
			_expect((part_box.get_center().x < 0) == (part == "FootL"), label + ": side of " + part)
		triangles += _triangles(node.mesh)
		surfaces += node.mesh.get_surface_count()
	_expect(box.end.y > 0.9 and box.end.y < 1.40, label + ": height %.2f" % box.end.y)
	_expect(PlayerModel._cache[id].size() == wanted.size(), label + ": loaded from the model file")
	_expect(triangles <= 2600, label + ": %d triangles" % triangles)
	var line := "%-20s height %.2f width %.2f depth %.2f feet %.3f  triangles %d surfaces %d" % [
		label, box.end.y, box.size.x, box.size.z, feet, triangles, surfaces]
	var hat_node := model.get_node_or_null("Head/Hat") as MeshInstance3D
	_expect((hat_node != null) == (hat != ""), label + ": hat on the head")
	if hat_node:
		line += "  hat triangles %d surfaces %d" % [_triangles(hat_node.mesh), hat_node.mesh.get_surface_count()]
		_expect(_triangles(hat_node.mesh) <= 660, label + ": hat triangles")
	print(line)
	model.free()


func _check_wear(id: String, acc: String) -> void:
	var model: Node3D = PlayerModel.build(id, "", acc)
	var node := model.find_child("Acc", true, false) as MeshInstance3D
	_expect(node != null and node.get_parent().name == (&"Head" if acc == "glasses" else &"Body"), "%s wears %s" % [id, acc])
	if node:
		_expect(_triangles(node.mesh) <= 600, "triangles of " + acc)
	model.free()


## The eyes blink without any call, and a mood stays until it ends.
func _check_face(id: String) -> void:
	var model: Node3D = PlayerModel.build(id)
	var lids := model.get_node("Head/Lids") as MeshInstance3D
	_expect(model.get_script() == FaceScript and not lids.visible, id + ": eyes open at first")
	_expect(model.looks.is_empty(), id + ": face meshes are lazy")
	var seen := 0
	for i in 60 * 20:
		var before := lids.visible
		model._process(1.0 / 60.0)
		if lids.visible and not before:
			seen += 1
	_expect(seen >= 3 and seen <= 20, "%s: %d blinks in 20 s" % [id, seen])
	for mood: StringName in PlayerModel.LOOKS:
		model.set_mood(mood, 0.5)
		_expect(lids.visible and lids.mesh.get_surface_count() == 1, "%s looks %s in one surface" % [id, mood])
		_expect(_triangles(lids.mesh) <= 900, "%s %s: lids %d triangles" % [id, mood, _triangles(lids.mesh)])
		model._process(0.3)
		_expect(lids.visible, "%s still looks %s" % [id, mood])
		model._process(0.3)
		_expect(not lids.visible, "%s stopped looking %s" % [id, mood])
	model.set_mood(&"unknown")
	_expect(not lids.visible, id + ": unknown mood is the normal face")
	_expect(_triangles(lids.mesh) <= 900, "%s: lids %d triangles" % [id, _triangles(lids.mesh)])
	model.free()


func _check_friend(id: String) -> void:
	var meshes: Array = PlayerModel.friend(id)
	print("friend %-8s near %d far %d" % [id, _triangles(meshes[0]), _triangles(meshes[1])])
	_expect(_triangles(meshes[0]) <= 1300 and _triangles(meshes[1]) <= 520, id + ": friend triangles")
	_expect(meshes[0].get_surface_count() == 1, id + ": friend in one surface")
	# Without its file the friend is put together from the animal.
	var kept: Dictionary = PlayerModel._models["friend_" + id]
	PlayerModel._models["friend_" + id] = {}
	PlayerModel._friends.erase(id)
	var whole := 0
	var model: Node3D = PlayerModel.build(id)
	for part in model.get_children():
		if part is MeshInstance3D:
			whole += _triangles(part.mesh)
	model.free()
	var made: Array = PlayerModel.friend(id)
	print("friend %-8s without a file: near %d far %d, animal %d" % [id, _triangles(made[0]), _triangles(made[1]), whole])
	_expect(made[0] != meshes[0] and _triangles(made[0]) == whole and whole > _triangles(meshes[0]), id + ": friend without a file")
	_expect(made[1] != meshes[1] and _triangles(made[1]) > 0, id + ": far friend without a file")
	PlayerModel._models["friend_" + id] = kept
	PlayerModel._friends.erase(id)


func _check_others() -> void:
	for spiky: bool in [false, true]:
		var id := "spiky" if spiky else "beetle"
		var mesh: Mesh = Enemy.beetle_mesh(spiky)
		print("%s %d triangles, %s" % [id, _triangles(mesh), mesh.get_aabb()])
		_expect(mesh == PlayerModel.model(id) and _triangles(mesh) <= 1250, id + " model")
		PlayerModel._models[id] = {}
		Enemy._meshes.clear()
		var plain: Mesh = Enemy.beetle_mesh(spiky)
		_expect(plain != null and plain != mesh, id + " without a file")
		PlayerModel._models.erase(id)
		Enemy._meshes.clear()
	var boss: Dictionary = PlayerModel.model_parts("forest_boss")
	var total := 0
	for part: String in ["Body", "Cap", "Head", "EyesOpen", "EyesDizzy", "FeetA", "FeetB"]:
		_expect(boss.has(part), "boss part " + part)
		if boss.has(part) and part != "EyesDizzy":
			total += _triangles(boss[part])
	print("boss %d triangles in view" % total)
	_expect(total <= 4000, "boss triangles")


func _triangles(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL ", what)
