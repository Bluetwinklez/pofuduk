extends Node
## Animal indices, appearance assets and the formats that keep the chosen look.

const PlayerModel := preload("res://scripts/player_model.gd")
const Code := preload("res://scripts/save_code.gd")
const Ghost := preload("res://scripts/things/ghost.gd")
const Names := preload("res://scripts/net/net_names.gd")
const Remote := preload("res://scripts/things/remote_player.gd")

var _errors := 0


func _ready() -> void:
	var saved: Dictionary = Game.save
	var was_open: bool = Game.everything_open
	Game.save = Game._fresh.duplicate(true)
	Game.everything_open = false
	var ids: Array = Game.CHARACTERS.map(func(entry: Dictionary) -> String: return entry.id)
	_expect(ids == ["chick", "cat", "rabbit", "frog", "fox", "penguin", "raccoon", "crocodile"], "append-only animal order")
	for i: int in ids.size():
		_expect(Names.animal_id(i) == ids[i], "network species index %d" % i)
	var coats := ids.filter(func(id: String) -> bool: return not Game.coat_name(id).is_empty())
	_expect(coats.size() == 6, "one alternate for each of the original animals")
	_check_coats(coats)
	_check_progress()
	_check_ghost()
	Game.save = saved
	Game.everything_open = was_open
	print("RESULT r16_animals: " + ("ok" if _errors == 0 else "%d errors" % _errors))
	get_tree().quit(int(_errors > 0))


func _check_coats(ids: Array) -> void:
	for id: String in ids:
		var bare: Node3D = PlayerModel.build(id, {"head": "cap", "neck": "scarf"})
		var alternate: Node3D = PlayerModel.build(id, {"head": "cap", "neck": "scarf"}, "", true, true, true)
		_expect(alternate.get_meta(&"alternate") and bare.get_meta(&"outfit") == alternate.get_meta(&"outfit"),
			id + " has a separate coat and keeps its outfit")
		var base: MeshInstance3D = bare.get_node("Body")
		var tinted: MeshInstance3D = alternate.get_node("Body")
		var original: Array = base.mesh.surface_get_arrays(0)
		var recoloured: Array = tinted.mesh.surface_get_arrays(0)
		# The importer may order the two files' vertices differently: compare them as sets.
		_expect(_sorted(original, false) == _sorted(recoloured, false)
			and _sorted(original, true) != _sorted(recoloured, true), id + " changes the body colour at the same size")
		bare.free()
		alternate.free()
		var appearance := Names.appearance_of(id, true)
		var guest := Remote.new()
		_expect(appearance >= Names.FIRST_COAT and Names.animal_id(appearance) == id and guest.set_appearance(appearance)
			and guest.mesh.get_faces().size() <= Remote.MAX_TRIANGLES * 3, id + " has a remote coat in budget")
		guest.free()


func _sorted(arrays: Array, painted: bool) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := []
	for i: int in points.size():
		out.append([points[i], arrays[Mesh.ARRAY_COLOR][i]] if painted else [points[i]])
	out.sort()
	return out


func _check_progress() -> void:
	var legacy := Code.progress(Game.save)
	legacy.erase("coats")
	var loaded := Code.decode(Code.pack(legacy))
	_expect(loaded.get("coats", {"chick": true}).is_empty(), "old save code defaults to natural colours")
	Game.save.coats = {"cat": true, "frog": true}
	Game._apply_save_data(legacy)
	_expect(Game.save.coats.is_empty(), "old local save defaults to natural colours")
	Game._apply_save_data({"coats": {"cat": true, "frog": true, "raccoon": true, "fox": "yes"}})
	_expect(Game.save.coats == {"cat": true, "frog": true}, "local save keeps only valid coat choices")
	Game.save.levels = {"meadow": {"treasures": 7}, "snow": {"treasures": 7}, "forest": {"treasures": 3}}
	_expect(Game.character_free("raccoon") and not Game.character_free("crocodile"), "eight treasures open the raccoon")
	Game.save.levels["desert"] = {"treasures": 3}
	for id: String in ["raccoon", "crocodile"]:
		Game.save.character = id
		var decoded := Code.decode(Code.encode(Game.save))
		_expect(decoded.get("character") == id and decoded.get("coats") == Game.save.coats, id + " and both coats travel together")


func _check_ghost() -> void:
	var samples := PackedByteArray()
	samples.resize(2 * Ghost.SAMPLE_BYTES)
	for id: String in ["penguin", "raccoon", "crocodile"]:
		var run := {"animal": id, "time": 5.0, "origin": Vector3.ZERO, "data": samples}
		_expect(Ghost.unpack(Ghost.pack(run)) == run, id + " survives the plain replay format")
	var coated := {"animal": "cat", "time": 5.0, "origin": Vector3.ZERO, "data": samples,
		"wear": {"head": "cap", "face": "", "neck": "", "back": "cape"}, "alternate": true}
	var encoded := Ghost.pack(coated)
	_expect(encoded[4] == Ghost.COAT_VERSION and Ghost.unpack(encoded) == coated, "new replay carries the coat and fitted outfit")
	coated.erase("alternate")
	_expect(Ghost.unpack(Ghost.pack(coated)) == coated, "old dressed replay still round-trips")


func _expect(ok: bool, description: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", description)
