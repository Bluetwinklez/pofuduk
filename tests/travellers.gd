extends Node

const Fit := preload("res://scripts/wear_fit.gd")
const I18n := preload("res://scripts/i18n.gd")
const Model := preload("res://scripts/player_model.gd")
const Wardrobe := preload("res://scripts/ui/wardrobe_view.gd")
const FIRST := 72
const SKULL_SLACK := 0.004
const SKULL_SHARE := 0.005
const IDS: Array[String] = ["forest_hood", "trail_wrap", "forest_pack", "survey_tie", "survey_satchel",
	"work_helmet", "signal_collar", "tool_pack", "ridge_collar", "ridge_pack", "rune_hood", "star_pendant", "scroll_pack"]

var _errors := 0


func _ready() -> void:
	var texture := load(Wardrobe.ATLAS_PATH) as Texture2D
	var atlas: Image = texture.get_image() if texture else null
	for index: int in IDS.size():
		var id: String = IDS[index]
		var entry: Dictionary = Game.wear_catalog_entry(id)
		var slot: String = entry.get("slot", "")
		var number: int = FIRST + index + 1
		_check(Game.wear_number(slot, id) == number and Game.wear_from_number(slot, number) == id,
			id + " keeps its appended outfit number")
		_check(I18n.EN.has(entry.get("name", "")), id + " has both names")
		var prefix: String = "hat_" if slot == "head" else "acc_"
		var mesh: ArrayMesh = Model.model(prefix + id)
		var vertices: int = mesh.get_faces().size() if mesh else 0
		_check(mesh != null and mesh.get_surface_count() == 1 and vertices >= 3 and vertices <= 350 * 3,
			id + " imports within 350 triangles")
		var tile: int = number - 1
		var origin := Vector2i(tile % Wardrobe.ATLAS_COLUMNS, floori(float(tile) / Wardrobe.ATLAS_COLUMNS)) * Wardrobe.TILE
		var bounds := Rect2i(origin, Vector2i.ONE * Wardrobe.TILE)
		_check(atlas != null and Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(bounds)
			and atlas.get_region(bounds).get_used_rect().has_area(), id + " has a visible atlas tile")
	for animal: Dictionary in Game.CHARACTERS:
		_check_ears(animal.id)
		_check_spots(animal.id)
		_check_skull(animal.id)
	_check_motion()
	print("RESULT travellers: %s" % ("ok" if _errors == 0 else "%d errors" % _errors))
	get_tree().quit(0 if _errors == 0 else 1)


func _check_ears(animal: String) -> void:
	var bare: Node3D = Model.build(animal, {}, "", false)
	for id: String in Fit.TRAVELLER_HEAD_PIECES:
		var dressed: Node3D = Model.build(animal, {"head": id}, "", false, false)
		var hat := dressed.get_node_or_null("Head/Hat") as MeshInstance3D
		var parts: Dictionary = Model.model_parts("hat_" + id)
		var has_ears: bool = bare.has_node("EarL") or bare.has_node("EarR")
		var expected: Mesh = parts.get("Eared_" + animal) if has_ears else Model.model("hat_" + id)
		_check(hat != null and expected != null and hat.mesh.get_faces() == expected.get_faces(),
			"%s %s selects the right crown" % [animal, id])
		for path: String in ["Head", "EarL", "EarR"]:
			var one := bare.get_node_or_null(path) as MeshInstance3D
			var two := dressed.get_node_or_null(path) as MeshInstance3D
			_check((one == null and two == null) or
				(one != null and two != null and one.mesh == two.mesh and one.transform == two.transform),
				"%s %s keeps the bare %s" % [animal, id, path])
		dressed.free()
	bare.free()


func _check_spots(animal: String) -> void:
	var missing: Array = (Fit.TRAVELLER_HEAD_PIECES + Fit.TRAVELLER_NECK_PIECES + Fit.TRAVELLER_BACK_PIECES).filter(
		func(id: String) -> bool: return Fit.spot(animal, id).is_empty())
	_check(missing.is_empty(), "%s has a fit for every traveller piece %s" % [animal, missing])


## No part of the skull (ears are separate nodes, the head tuft above TUFT_TOP is meant to poke
## through) may come out through the crown. A ray from the
## middle of the head through each surface sample must meet the cloth, if at all, outside the skull.
## The uncut model is the shell, so bulging out of an ear slot counts too.
func _check_skull(animal: String) -> void:
	for id: String in Fit.TRAVELLER_HEAD_PIECES:
		var model: Node3D = Model.build(animal, {"head": id}, "", false, false)
		var head := model.get_node("Head") as MeshInstance3D
		var hat := head.get_node("Hat") as MeshInstance3D
		var shell: PackedVector3Array = hat.transform * Model.model("hat_" + id).get_faces()
		var faces: PackedVector3Array = head.mesh.get_faces()
		var centre: Vector3 = head.mesh.get_aabb().get_center()
		var covered := 0
		var outside := 0
		for i: int in range(0, faces.size(), 3):
			for u: int in 4:
				for v: int in 4 - u:
					var at: Vector3 = faces[i].lerp(faces[i + 1], u / 3.0) + (faces[i + 2] - faces[i]) * (v / 3.0)
					if head.position.y + at.y > float(Model.TUFT_TOP.get(animal, INF)) + 0.001:
						continue
					var far := _shell_distance(shell, centre, (at - centre).normalized())
					if far >= 0.0:
						covered += 1
						outside += int(centre.distance_to(at) > far + SKULL_SLACK)
		var share: float = float(outside) / maxi(covered, 1)
		_check(covered > 0 and share <= SKULL_SHARE, "%s %s holds the skull (%.4f outside)" % [animal, id, share])
		model.free()


func _shell_distance(shell: PackedVector3Array, from: Vector3, towards: Vector3) -> float:
	var far := -1.0
	for i: int in range(0, shell.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, towards, shell[i], shell[i + 1], shell[i + 2])
		if hit != null:
			far = maxf(far, from.distance_to(hit))
	return far


func _check_motion() -> void:
	var saved: Dictionary = Game.save
	Game.save = saved.duplicate(true)
	Game.save.reduce_motion = false
	var outfit := {"head": "forest_hood", "back": "forest_pack", "neck": "trail_wrap"}
	var model: Node3D = Model.build("cat", outfit, "", false)
	var neck_only: Node3D = Model.build("cat", {"neck": "trail_wrap"}, "", false)
	add_child(model)
	add_child(neck_only)
	var joined := model.get_node("Body/Acc") as MeshInstance3D
	_check(joined.mesh.get_surface_count() == 1 and joined.mesh.get_blend_shape_count() == 1,
		"a layered pack and wrap share a surface and a motion shape")
	if joined.mesh.get_blend_shape_count() == 1:
		var mesh := joined.mesh as ArrayMesh
		var rest: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var bent: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		var split: int = Model.model("acc_forest_pack").surface_get_array_len(0)
		var pack_moves := false
		var wrap_moves := false
		for i: int in rest.size():
			if not rest[i].is_equal_approx(bent[i]):
				if i < split:
					pack_moves = true
				else:
					wrap_moves = true
		_check(pack_moves and wrap_moves, "both layers move on the shared surface")
	model._process(0.11)
	neck_only._process(0.11)
	var pieces: Array[MeshInstance3D] = [model.get_node("Head/Hat"), joined, neck_only.get_node("Body/Acc")]
	for piece: MeshInstance3D in pieces:
		_check(piece.mesh.get_blend_shape_count() == 1 and piece.get_blend_shape_value(0) > 0.0,
			"%s has normal wear motion" % piece.get_path())
	Game.save.reduce_motion = true
	model._process(0.11)
	neck_only._process(0.11)
	for piece: MeshInstance3D in pieces:
		_check(piece.mesh.get_blend_shape_count() == 1 and is_zero_approx(piece.get_blend_shape_value(0)),
			"%s rests with reduced motion" % piece.get_path())
	model.free()
	neck_only.free()
	Game.save = saved


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
	print("ok " if ok else "FAIL ", message)
