extends Node

const Fit := preload("res://scripts/wear_fit.gd")
const I18n := preload("res://scripts/i18n.gd")
const Model := preload("res://scripts/player_model.gd")
const Wardrobe := preload("res://scripts/ui/wardrobe_view.gd")
const FIRST := 72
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
		var expected: Mesh = parts.get("Hat") if has_ears else Model.model("hat_" + id)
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
