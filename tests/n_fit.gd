extends Node
## Do hats and wearables fit every animal?
## Headless: every animal x hat x wearable builds, nothing leaks, eyes stay visible.
##   bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/n_fit.tscn
## With a window it also saves contact sheets per animal to build/shots/fit/ (look at them by eye):
##   bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/n_fit.tscn
## Add "-- chick,frog" to draw only some animals.

const PlayerModel := preload("res://scripts/player_model.gd")
const WearFit := preload("res://scripts/wear_fit.gd")
const WearMotion := preload("res://scripts/wear_motion.gd")
const LEGACY_COUNT := 26
const TOP_TRIANGLES := 900
const FOLDER := "res://build/shots/fit"
const CELL := Vector2(1.3, 1.75)
const COLS := 6
const CELL_PIXELS := 230

var _failed := 0
var _view := SubViewport.new()
var _camera := Camera3D.new()


func _ready() -> void:
	_check_all()
	_check_catalog()
	_check_motion()
	if DisplayServer.get_name() != "headless":
		await _sheets()
	else:
		_view.free()
		_camera.free()
	print("ALL OK" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(0 if _failed == 0 else 1)


func _ids(list: Array) -> Array:
	return list.map(func(entry: Dictionary) -> String: return entry.id)


func _check_all() -> void:
	var legacy: Array = Game.WEAR.slice(0, LEGACY_COUNT)
	var hats: Array = [""] + _ids(legacy.filter(func(entry: Dictionary) -> bool: return entry.slot == "head" and not entry.get("earned", false)))
	var accessories: Array = [""] + _ids(legacy.filter(func(entry: Dictionary) -> bool: return entry.slot != "head" and not entry.get("earned", false)))
	# Fill the caches first, then nothing may stay behind.
	for animal: String in _ids(Game.CHARACTERS):
		for hat: String in hats:
			PlayerModel.build(animal, hat).free()
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var built := 0
	for animal: String in _ids(Game.CHARACTERS):
		for hat: String in hats:
			for acc: String in accessories:
				var model: Node3D = PlayerModel.build(animal, hat, acc, true, false)
				add_child(model)
				_check_one(model, animal, hat, acc)
				model.free()
				built += 1
	_expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, "no nodes left behind")
	_expect(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans, "no orphan nodes")
	print("built %d combinations" % built)
	# A fit works on a copy: afterwards the bare animal is as it was.
	for animal: String in _ids(Game.CHARACTERS):
		var bare: Node3D = PlayerModel.build(animal)
		for entry: Dictionary in PlayerModel._cache[animal]:
			var node := bare.get_node(String(entry.name)) as MeshInstance3D
			_expect(node.mesh == entry.mesh and node.position == entry.pivot and node.visible,
				"%s: %s unchanged without clothes" % [animal, entry.name])
		bare.free()


func _check_one(model: Node3D, animal: String, hat: String, acc: String) -> void:
	var label := "%s + %s + %s" % [animal, hat, acc]
	for part: String in ["Body", "Head", "Tail", "FootL", "FootR", "Head/Lids"]:
		_expect(model.get_node_or_null(part) is MeshInstance3D, label + ": " + part)
	var hat_node := model.get_node_or_null("Head/Hat") as MeshInstance3D
	_expect((hat_node != null) == (hat != ""), label + ": hat")
	if hat_node:
		var box := hat_node.global_transform * hat_node.get_aabb()
		# Headphones hang down beside the face: there only the bow has to be over the eyes.
		var low := box.end.y - 0.12 if hat == "headphones" else box.position.y
		var eyes: float = PlayerModel.FACES[animal].at.y
		_expect(low >= eyes, "%s: hat down to %.3f, eyes at %.3f" % [label, low, eyes])
	var tail := model.get_node("Tail") as MeshInstance3D
	if tail.visible:
		var low := (tail.global_transform * tail.get_aabb()).position.y
		_expect(low >= -0.01, "%s: tail down to %.3f, below the ground" % [label, low])
	if acc != "":
		_expect(PlayerModel.WEAR_SPOTS.has(animal), label + ": wear spot")
		var on := "Head/Acc" if acc == "glasses" else "Body/Acc"
		var masked: bool = acc == "glasses" and hat in PlayerModel.HIDES.face
		_expect((model.get_node_or_null(on) is MeshInstance3D) != masked, label + ": " + on)


func _check_catalog() -> void:
	var heaviest: Dictionary = {}
	var max_tris: Dictionary = {}
	for entry: Dictionary in Game.WEAR:
		var id: String = entry.id
		var slot: String = entry.slot
		var prefix: String = "hat_" if slot == "head" else "acc_"
		var mesh: Mesh = PlayerModel.model(prefix + id)
		_expect(mesh != null and not Game.wear_entry(slot, id).is_empty(), id + " imports and is selectable")
		if mesh == null:
			continue
		var count: int = mesh.get_faces().size() / 3
		if not heaviest.has(slot) or (count > max_tris[slot] and id not in PlayerModel.HIDES.face):
			heaviest[slot] = id
			max_tris[slot] = count
	for animal: String in _ids(Game.CHARACTERS):
		for entry: Dictionary in Game.WEAR:
			var slot: String = entry.slot
			var id: String = entry.id
			if Game.WEAR.find(entry) >= LEGACY_COUNT:
				_expect(not WearFit.spot(animal, id).is_empty(), "%s %s fitted spot" % [animal, id])
			_check_layers(animal, {slot: id})
		for hat: String in _ids(Game.wear_list("head")).slice(1):
			for face: String in _ids(Game.wear_list("face")).slice(1):
				_check_layers(animal, {"head": hat, "face": face})
			for high: String in PlayerModel.HIDES.ears:
				_check_layers(animal, {"head": hat, "back": high})
		for neck: String in _ids(Game.wear_list("neck")).slice(1):
			for back: String in _ids(Game.wear_list("back")).slice(1):
				_check_layers(animal, {"neck": neck, "back": back})
		if heaviest.size() == Game.WEAR_SLOTS.size():
			_check_layers(animal, heaviest)
			_check_layers(animal, heaviest.merged({"head": "propeller"}, true))
		if animal in ["cat", "fox"]:
			for back: String in PlayerModel.HIDES.tail:
				_check_tail_room(animal, back)
		if WearFit.TRAVELLER_TAIL.has(animal):
			for back: String in WearFit.TRAVELLER_BACK_PIECES:
				_check_tail_room(animal, back)
	print("checked every slot and layer on every animal; heaviest open outfit: ", heaviest, " ", max_tris)


func _check_layers(animal: String, outfit: Dictionary) -> void:
	var label: String = "%s %s" % [animal, outfit]
	var separate: Node3D = PlayerModel.build(animal, outfit, "", false, false)
	var merged: Node3D = PlayerModel.build(animal, outfit, "", false)
	var hat_id: String = outfit.get("head", "")
	var back_id: String = outfit.get("back", "")
	var hid_face: bool = hat_id in PlayerModel.HIDES.face
	var face_expected: bool = outfit.has("face") and not hid_face
	var neck_path: String = "Body/Acc" if back_id.is_empty() else "Body/NeckWear"
	var paths: Array[String] = ["Head/Hat", "Head/Acc", neck_path, "Body/Acc"]
	var present: Array[bool] = [outfit.has("head"), face_expected, outfit.has("neck"), outfit.has("back")]
	var raw_count: int = 0
	for i: int in paths.size():
		if i == 3 and back_id.is_empty():
			continue
		var piece := separate.get_node_or_null(paths[i]) as MeshInstance3D
		_expect((piece != null) == present[i], label + " " + paths[i])
		if piece == null:
			continue
		var bounds: AABB = _wear_bounds(piece)
		var count: int = piece.mesh.get_faces().size() / 3
		_expect(count > 0 and bounds.position.y >= -0.02 and bounds.end.y < 1.95, label + " wearable volume")
		if i == 0 and not hid_face and hat_id != "headphones":
			if hat_id in WearFit.TRAVELLER_HEAD_PIECES:
				_expect(_open_brow(piece, animal), label + " eyes visible from the front and both sides")
			else:
				_expect(bounds.position.y >= float(PlayerModel.FACES[animal].at.y), label + " crown clears eyes")
		if i == 1:
			_expect(bounds.position.z < float(PlayerModel.FACES[animal].at.z), label + " face sits ahead of the eyes")
		if i == 3 and PlayerModel.HIDES.ears.has(back_id):
			_expect(bounds.get_center().z > 0.21, label + " tall back stays behind the head")
			if PlayerModel.EAR_FITS.has(animal):
				var fitted_at: Vector3 = WearFit.SPOTS[animal + "/" + back_id].at
				var parent := piece.get_parent() as Node3D
				_expect(is_equal_approx(fitted_at.y - parent.position.y - piece.position.y,
					float(PlayerModel.HIDES.ears[back_id])), label + " tall back lowers for ears")
		raw_count += count
	var raw_blades := separate.get_node_or_null("Head/Blades") as MeshInstance3D
	if raw_blades:
		raw_count += raw_blades.mesh.get_faces().size() / 3
	_check_layer_volume(separate, neck_path, hat_id, back_id, label)
	var triangles: int = 0
	var draws: int = 0
	for path: String in ["Head/Hat", "Head/Acc", "Head/Blades", "Body/Acc", "Body/NeckWear"]:
		var piece := merged.get_node_or_null(path) as MeshInstance3D
		if piece:
			draws += piece.mesh.get_surface_count()
			triangles += piece.mesh.get_faces().size() / 3
	var head_draws: int = 1 if outfit.has("head") or face_expected else 0
	var body_draws: int = 1 if outfit.has("neck") or outfit.has("back") else 0
	_expect(draws == head_draws + body_draws + int(hat_id == "propeller"), label + " outfit draw count")
	_expect(triangles <= TOP_TRIANGLES and triangles == raw_count, label + " outfit triangles %d" % triangles)
	var tail := merged.get_node("Tail") as MeshInstance3D
	var raw_tail := separate.get_node("Tail") as MeshInstance3D
	_expect(tail.mesh == raw_tail.mesh and tail.transform == raw_tail.transform and tail.visible == raw_tail.visible,
		label + " joining leaves the tail fit intact")
	if tail.visible:
		_expect((tail.transform * tail.get_aabb()).position.y >= -0.01, label + " tail clears ground")
	separate.free()
	merged.free()


func _open_brow(hat: MeshInstance3D, animal: String) -> bool:
	# Hood hems can hang behind the eyes. Trace the visible part of each eye toward the camera.
	var head := hat.get_parent() as Node3D
	var points: PackedVector3Array = (head.transform * hat.transform) * hat.mesh.get_faces()
	var model := head.get_parent() as Node3D
	for path: String in ["EarL", "EarR"]:
		var ear := model.get_node_or_null(path) as MeshInstance3D
		if ear and _crosses(ear.transform * ear.mesh.get_faces(), points):
			return false
	var face: Dictionary = PlayerModel.FACES[animal]
	var offsets: Array[Vector2] = [Vector2.ZERO, Vector2(-0.32, 0), Vector2(0.32, 0),
		Vector2(0, 0.45), Vector2(0, -0.45)]
	for side: float in [-1.0, 1.0]:
		for offset: Vector2 in offsets:
			var eye: Vector3 = face.at * Vector3(side, 1, 1) + Vector3(offset.x, offset.y, -0.02) * float(face.size)
			for view: float in [-0.27, 0.0, 0.27]:
				var from: Vector3 = eye + Vector3(view, 0.10, -0.65)
				for i: int in range(0, points.size(), 3):
					if Geometry3D.segment_intersects_triangle(from, eye, points[i], points[i + 1], points[i + 2]) != null:
						return false
	return true


func _check_layer_volume(model: Node3D, neck_path: String, hat_id: String, back_id: String, label: String) -> void:
	var hat := model.get_node_or_null("Head/Hat") as MeshInstance3D
	var face := model.get_node_or_null("Head/Acc") as MeshInstance3D
	var back: MeshInstance3D = model.get_node_or_null("Body/Acc") as MeshInstance3D if not back_id.is_empty() else null
	var neck: MeshInstance3D = model.get_node_or_null(neck_path) as MeshInstance3D if neck_path != "Body/Acc" else null
	if hat and face:
		_expect(_wear_bounds(hat).end.y > _wear_bounds(face).get_center().y, label + " room for the face piece below the hat")
	if neck and back:
		_expect(_wear_bounds(neck).position.z < _wear_bounds(back).get_center().z, label + " neck reaches the front")
	if hat and back and back_id in PlayerModel.HIDES.ears:
		var crown: AABB = _wear_bounds(hat)
		var pack: AABB = _wear_bounds(back)
		_expect(pack.end.y < crown.position.y or pack.end.z > crown.get_center().z + 0.10 or hat_id in PlayerModel.HIDES.face,
			label + " tall piece sits behind the crown")


func _check_tail_room(animal: String, back: String) -> void:
	var model: Node3D = PlayerModel.build(animal, {"back": back}, "", false, false)
	var tail := model.get_node("Tail") as MeshInstance3D
	var piece := model.get_node_or_null("Body/Acc") as MeshInstance3D
	if piece:
		var parent := piece.get_parent() as Node3D
		var piece_faces: PackedVector3Array = (parent.transform * piece.transform) * piece.mesh.get_faces()
		var tail_faces: PackedVector3Array = tail.mesh.get_faces()
		var turns: Array[Vector3] = [Vector3.ZERO, Vector3(6, 6, 0), Vector3(-6, -6, 0), Vector3(6, -6, 0), Vector3(-6, 6, 0)]
		for angles: Vector3 in turns:
			var pose := Transform3D(Basis.from_euler(angles * PI / 180.0), tail.position)
			_expect(not _crosses(pose * tail_faces, piece_faces), "%s %s clears tail at %s" % [animal, back, angles])
	model.free()


func _crosses(first: PackedVector3Array, second: PackedVector3Array) -> bool:
	var boxes: Array[AABB] = []
	for j: int in range(0, second.size(), 3):
		boxes.append(AABB(second[j], Vector3.ZERO).expand(second[j + 1]).expand(second[j + 2]))
	for i: int in range(0, first.size(), 3):
		var bounds: AABB = AABB(first[i], Vector3.ZERO).expand(first[i + 1]).expand(first[i + 2])
		for j: int in boxes.size():
			if not bounds.intersects(boxes[j]):
				continue
			var offset: int = j * 3
			for k: int in 3:
				var next: int = (k + 1) % 3
				if Geometry3D.segment_intersects_triangle(first[i + k], first[i + next], second[offset], second[offset + 1], second[offset + 2]) != null:
					return true
				if Geometry3D.segment_intersects_triangle(second[offset + k], second[offset + next], first[i], first[i + 1], first[i + 2]) != null:
					return true
	return false


func _wear_bounds(piece: MeshInstance3D) -> AABB:
	var parent := piece.get_parent() as Node3D
	var fit: Transform3D = parent.transform * piece.transform
	var points: PackedVector3Array = piece.mesh.get_faces()
	var bounds := AABB(fit * points[0], Vector3.ZERO)
	for point: Vector3 in points:
		bounds = bounds.expand(fit * point)
	return bounds


func _check_motion() -> void:
	for id: String in WearMotion.RATES:
		var on_head: bool = id == "raincloud"
		var outfit: Dictionary = {"head": id, "face": "heartglasses"} if on_head else {"back": id, "neck": "bowtie"}
		var model: Node3D = PlayerModel.build("rabbit", outfit, "", false)
		var piece := model.get_node("Head/Hat" if on_head else "Body/Acc") as MeshInstance3D
		var mesh := piece.mesh as ArrayMesh
		_expect(mesh.get_surface_count() == 1 and mesh.get_blend_shape_count() == 1, id + " animates its joined surface")
		_expect(mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED, id + " shape holds places")
		if mesh.get_blend_shape_count() == 1:
			var arrays: Array = mesh.surface_get_arrays(0)
			var shapes: Array = mesh.surface_get_blend_shape_arrays(0)
			var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bent: PackedVector3Array = shapes[0][Mesh.ARRAY_VERTEX]
			var base_model: String = ("hat_" if on_head else "acc_") + id
			var base_mesh: ArrayMesh = PlayerModel.model(base_model)
			var held: bool = true
			var moves: bool = false
			for i: int in rest.size():
				if i < base_mesh.surface_get_array_len(0):
					moves = moves or not rest[i].is_equal_approx(bent[i])
				else:
					held = held and rest[i].is_equal_approx(bent[i])
			_expect(moves and held, id + " moves without dragging the other slot")
		model.free()


func _sheets() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	_build_stage()
	var animals := _ids(Game.CHARACTERS)
	if not OS.get_cmdline_user_args().is_empty():
		animals = Array(OS.get_cmdline_user_args()[0].split(","))
	var hats := _ids(Game.HATS).slice(1)
	var wear := _ids(Game.ACCS).slice(1)
	for animal: String in animals:
		for side: Array in [["front", PI], ["side", PI * 0.5]]:
			var cells := hats.map(func(hat: String) -> Array: return [hat, "", side[1]])
			await _sheet("%s_hats_%s" % [animal, side[0]], animal, cells)
		var worn := []
		for turn: float in [PI * 0.93, PI * 0.5, 0.12]:
			for acc: String in wear:
				worn.append(["", acc, turn])
		await _sheet("%s_wear" % animal, animal, worn)


## One animal in a grid; a cell is [hat, wearable, turn].
func _sheet(title: String, animal: String, cells: Array) -> void:
	var rows := ceili(cells.size() / float(COLS))
	var all := Node3D.new()
	_view.add_child(all)
	for i in cells.size():
		var model: Node3D = PlayerModel.build(animal, cells[i][0], cells[i][1])
		model.position = Vector3((i % COLS - (COLS - 1) * 0.5) * CELL.x, (rows - 1 - i / COLS) * CELL.y, 0)
		model.rotation.y = cells[i][2]
		all.add_child(model)
	_view.size = Vector2i(COLS * CELL_PIXELS, int(rows * CELL_PIXELS * CELL.y / CELL.x))
	_camera.size = rows * CELL.y
	var middle := Vector3(0, rows * CELL.y * 0.5 - 0.08, 0)
	_camera.position = middle + Vector3(0, sin(0.2), cos(0.2)) * 20.0
	_camera.look_at(middle)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := _view.get_texture().get_image().save_png(FOLDER.path_join(title + ".png"))
	print("%s: %s" % [title, "saved" if error == OK else "NOT SAVED"])
	all.free()


func _build_stage() -> void:
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	_view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.60, 0.80, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.environment.ambient_light_energy = 0.5
	_view.add_child(env)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		if _failed <= 40:
			print("FAIL ", what)
