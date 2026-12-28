extends Node

const Kit := preload("res://scripts/levels/land_kit.gd")
const Styles := preload("res://scripts/levels/world_style.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Forest := preload("res://scripts/levels/parts_forest.gd")
const EPSILON := 0.0001
const COLOR_STEP := 1.0 / 255.0
const STONE_TRIANGLES := 28
const FLAT_Y := 3.0
const BRIDGE_WIDTH := 3.0
const BRIDGE_RISE := 1.5
const BRIDGE_LENGTH := 12.0
const ROUTE_LENGTH := 30.0

var _fails: int = 0


func _ready() -> void:
	var rim := PackedVector2Array([
		Vector2(-10, -7), Vector2(6, -8), Vector2(10, -3), Vector2(6, 0),
		Vector2(10, 7), Vector2(-2, 8), Vector2(-9, 5), Vector2(-10, -7),
	])
	var round_rim := PackedVector2Array()
	for i in 24:
		var angle := -TAU * i / 24.0
		round_rim.append(Vector2(cos(angle) * 8.0, sin(angle) * 6.0))
	var places: Array[String] = [Game.HUB.id]
	for entry: Dictionary in Game.LEVELS:
		places.append(entry.id)
	_check("one style and switch per place", Styles.V2.size() == places.size() and Styles.ROWS.size() == places.size())
	for place in places:
		_check(place + " has a boolean switch", Styles.V2.has(place) and typeof(Styles.V2[place]) == TYPE_BOOL)
		if Styles.ROWS.has(place):
			_island(rim, Styles.ROWS[place], place)
	var meadow: Dictionary = Styles.ROWS.meadow
	_island(round_rim, meadow, "reverse winding")
	_island(PackedVector2Array([Vector2(-8, -5), Vector2(8, -5), Vector2(8, 5), Vector2(-8, 5)]), meadow, "four corners")
	_bridge_and_far(meadow)
	_loader()
	_baked_colour()
	_sway()
	print("RESULT world_kit: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _island(rim: PackedVector2Array, style: Dictionary, key: String) -> void:
	var rim_length := 0.0
	for i in rim.size():
		rim_length += rim[i].distance_to(rim[(i + 1) % rim.size()])
	var cliff := Kit.cliff(rim, FLAT_Y, style)
	var faces := cliff.get_faces()
	_check(key + " cliff is closed and within its triangle cap",
		not faces.is_empty() and _closed(faces) and faces.size() <= floori(rim_length * Kit.CLIFF_TRIS_PER_METRE) * 3)
	_check(key + " cliff is below the walk plane", not faces.is_empty() and _at_or_below(faces, FLAT_Y))
	_check(key + " cliff alpha and flat normals", _cliff_material(cliff))
	_check(key + " cliff repeats with the same seed", faces == Kit.cliff(rim, FLAT_Y, style).get_faces())
	var variant_style: Dictionary = style.duplicate()
	variant_style.seed = int(style.seed) + 1
	_check(key + " seed varies the wedges", faces != Kit.cliff(rim, FLAT_Y, variant_style).get_faces())

	var lip := Kit.lip(rim, FLAT_Y, style).get_faces()
	_check(key + " lip stays out of the walk volume", not lip.is_empty() and _at_or_below(lip, FLAT_Y))
	var closed_rim := rim.duplicate()
	if closed_rim[0] == closed_rim[-1]:
		closed_rim.resize(closed_rim.size() - 1)
	var opening := Vector3(closed_rim[0].x, FLAT_Y, closed_rim[0].y).lerp(
		Vector3(closed_rim[1].x, FLAT_Y, closed_rim[1].y), 0.5)
	var skip: Array[PackedVector3Array] = [PackedVector3Array([opening])]
	var kerbs := Kit.kerbs(rim, FLAT_Y, style).get_faces()
	var open_kerbs := Kit.kerbs(rim, FLAT_Y, style, skip).get_faces()
	var cover: bool = not kerbs.is_empty() and kerbs.size() <= floori(rim_length / Kit.KERB_SPACING) * STONE_TRIANGLES * 3
	_check(key + " kerb cap and no kerb across the rim", cover and _clear_of_rim(kerbs, closed_rim))
	_check(key + " route exclusions remove nearby kerbs",
		open_kerbs.size() < kerbs.size() and _clear_of_opening(open_kerbs, opening))

	var route := PackedVector3Array([Vector3(0.0, FLAT_Y, 0.0), Vector3(ROUTE_LENGTH, FLAT_Y, 0.0)])
	var paving := style
	if key == "palm":
		# The beach uses sand. Exercise the optional stone geometry separately.
		_check("palm keeps its sandy path", style.stone_density == 0.0 and Kit.path_stones(route, style).get_faces().is_empty())
		paving = style.duplicate()
		paving.stone_density = 1.0
	var path := Kit.path_stones(route, paving).get_faces()
	var max_stones := floori(ROUTE_LENGTH / Kit.PATH_SPACING)
	print("  %s: %d cliff triangles / %.2f m, %d kerbs, %d stones / %.2f m route" %
		[key, faces.size() / 3.0, rim_length, kerbs.size() / (3.0 * STONE_TRIANGLES),
			path.size() / (3.0 * STONE_TRIANGLES), ROUTE_LENGTH])
	_check(key + " path stone cap and flush surface",
		not path.is_empty() and path.size() <= max_stones * STONE_TRIANGLES * 3 and _at_or_below(path, FLAT_Y))
	var slope := PackedVector3Array([Vector3.ZERO, Vector3(ROUTE_LENGTH, ROUTE_LENGTH * 4.0, 0.0)])
	var sloping_path := Kit.path_stones(slope, paving).get_faces()
	var clear := not sloping_path.is_empty()
	for p in sloping_path:
		clear = clear and p.y <= p.x * 4.0 + EPSILON
	_check(key + " stone undersides clear a sloping walk plane", clear)


func _bridge_and_far(style: Dictionary) -> void:
	var bridge := Kit.deck(Vector3.ZERO, Vector3.RIGHT * BRIDGE_LENGTH, BRIDGE_WIDTH, BRIDGE_RISE, style).get_faces()
	var clear := not bridge.is_empty()
	var railing := false
	for i in range(0, bridge.size(), 3):
		var a := bridge[i]
		var b := bridge[i + 1]
		var c := bridge[i + 2]
		var crosses_deck := minf(a.z, minf(b.z, c.z)) < BRIDGE_WIDTH * 0.5 and maxf(a.z, maxf(b.z, c.z)) > -BRIDGE_WIDTH * 0.5
		for p: Vector3 in [a, b, c]:
			var walk_y := p.x * BRIDGE_RISE / BRIDGE_LENGTH
			if p.y > walk_y + EPSILON:
				railing = true
				clear = clear and not crosses_deck
	_check("planks are flush and raised faces stay outside the deck", clear and railing)
	var landmarks := PackedVector3Array([Vector3(60, -5, -10), Vector3(-110, -7, 5), Vector3(5, -9, -200)])
	var far := Kit.far_ring(landmarks, style)
	_check("one deterministic horizon surface", far.get_surface_count() == 1
		and far.get_faces() == Kit.far_ring(landmarks, style).get_faces())
	var minimum := INF
	var maximum := 0.0
	for p in far.get_faces():
		var distance := Vector2(p.x, p.z).length()
		minimum = minf(minimum, distance)
		maximum = maxf(maximum, distance)
	_check("horizon covers near and far depth bands", minimum >= 40.0 and minimum <= 70.0 and maximum >= 180.0)


func _closed(faces: PackedVector3Array) -> bool:
	var ids: Dictionary = {}
	var uses: Dictionary = {}
	var winding: Dictionary = {}
	for i in range(0, faces.size(), 3):
		for e in 3:
			var p := faces[i + e]
			var q := faces[i + (e + 1) % 3]
			for v: Vector3 in [p, q]:
				if not ids.has(v):
					ids[v] = ids.size()
			var a: int = ids[p]
			var b: int = ids[q]
			if a == b:
				return false
			var edge := Vector2i(mini(a, b), maxi(a, b))
			uses[edge] = int(uses.get(edge, 0)) + 1
			winding[edge] = int(winding.get(edge, 0)) + (1 if a < b else -1)
	for edge: Vector2i in uses:
		if uses[edge] != 2 or winding[edge] != 0:
			return false
	return true


func _at_or_below(points: PackedVector3Array, height: float) -> bool:
	for p in points:
		if p.y > height + EPSILON:
			return false
	return true


func _clear_of_rim(faces: PackedVector3Array, rim: PackedVector2Array) -> bool:
	for i in range(0, faces.size(), 3):
		var triangle := PackedVector2Array()
		for j in 3:
			var p := Vector2(faces[i + j].x, faces[i + j].z)
			if Geometry2D.is_point_in_polygon(p, rim):
				return false
			triangle.append(p)
		if absf((triangle[1] - triangle[0]).cross(triangle[2] - triangle[0])) > EPSILON:
			if not Geometry2D.intersect_polygons(triangle, rim).is_empty():
				return false
	return true


func _clear_of_opening(faces: PackedVector3Array, opening: Vector3) -> bool:
	for p in faces:
		if Vector2(p.x - opening.x, p.z - opening.z).length() < 0.5:
			return false
	return true


func _cliff_material(mesh: ArrayMesh) -> bool:
	if mesh.get_surface_count() != 1:
		return false
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in range(0, points.size(), 3):
		var face := (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).normalized()
		for j in 3:
			if normals[i + j].dot(face) < 0.999 or absf(colors[i + j].a - Parts.MODEL_ALPHA) > COLOR_STEP:
				return false
	return true


func _loader() -> void:
	var points := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(0.0, 0.2, 1.0),
		Vector3.ZERO, Vector3.RIGHT, Vector3(0.0, 0.55, 1.0)])
	var tip := Vector3(0.0, 0.94, 0.34).normalized()
	var normals := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, tip, tip, tip])
	var colors := PackedColorArray([Color(0.7, 0.2, 0.1, 0.98), Color(0.6, 0.3, 0.2, 0.97),
		Color(0.4, 0.7, 0.1, 0.55), Color(0.6, 0.3, 0.2, 0.86), Color(0.6, 0.2, 0.4, 0.81),
		Color(0.2, 0.4, 0.7, 0.49)])
	var order := PackedInt32Array(range(points.size()))
	var colored := Parts._colored_mesh(points, normals, colors, order)
	var raw := colored.surface_get_arrays(0)
	var cap := StandardMaterial3D.new()
	cap.resource_name = "cap"
	cap.albedo_color = Color.DARK_ORANGE
	var mixed := ArrayMesh.new()
	var plain := raw.duplicate()
	plain[Mesh.ARRAY_COLOR] = null
	mixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain)
	mixed.surface_set_material(0, cap)
	mixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, raw)
	mixed.surface_set_material(1, cap)
	var scene := PackedScene.new()
	var root := Node3D.new()
	var prop := MeshInstance3D.new()
	prop.name = "Prop"
	prop.mesh = mixed
	prop.transform = Transform3D(Basis(Vector3.UP, 0.63).scaled(Vector3(1.2, 0.8, 1.1)), Vector3(2, 3, 4))
	var xform := prop.transform
	root.add_child(prop)
	prop.owner = root
	var status := scene.pack(root)
	root.free()
	_check("mixed-surface scene packed", status == OK)
	if status != OK:
		return
	var expected := Parts.merge([[colored, &"", xform]]).surface_get_arrays(0)
	var shared := Parts._model_from_scene(scene, "forest_tall")
	_check("shared loader preserves authored RGB, alpha and transformed normals", _same_baked(shared, expected))
	var pair := Forest._combine_nodes("forest_tall", Forest._nodes_from_scene(scene, Color.SEA_GREEN, "forest_tall"))
	var forest_mesh := pair[0] as ArrayMesh
	_check("forest loader preserves authored RGB, alpha and transformed normals", _same_baked(forest_mesh, expected))
	if forest_mesh != null and forest_mesh.get_surface_count() > 0:
		var forest_colors: PackedColorArray = forest_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		_check("legacy forest cap still tints and sways", forest_colors.size() > points.size() and forest_colors[0].g > forest_colors[0].r
			and forest_colors[5].a < forest_colors[0].a)
	var legacy_pod := Forest.model_nodes("forest_pod")
	var pod_legacy := not legacy_pod.is_empty()
	for pod_piece: Array in legacy_pod.values():
		pod_legacy = pod_legacy and pod_piece.size() == 2
	_check("the existing boss pod keeps its legacy palette and normals", pod_legacy)


## A model of the bake tool stores linear colours: the known sRGB colour must come out of both loaders.
func _baked_colour() -> void:
	var known := Color(0.42, 0.76, 0.29, 0.98)
	var stored := known.srgb_to_linear()
	stored.a = known.a
	var points := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK])
	var normals := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	var mesh := Parts._colored_mesh(points, normals, PackedColorArray([stored, stored, stored]), PackedInt32Array([0, 1, 2]))
	var material := StandardMaterial3D.new()
	material.resource_name = "vertex_colour"
	mesh.surface_set_material(0, material)
	var root := Node3D.new()
	var prop := MeshInstance3D.new()
	prop.name = "Prop"
	prop.mesh = mesh
	root.add_child(prop)
	prop.owner = root
	var scene := PackedScene.new()
	_check("baked colour scene packed", scene.pack(root) == OK)
	root.free()
	var pair := Forest._combine_nodes("tree_test", Forest._nodes_from_scene(scene, Color.TRANSPARENT, "tree_test"))
	for row: Array in [["shared", Parts._model_from_scene(scene, "tree_test")], ["forest", pair[0]]]:
		var colors: PackedColorArray = (row[1] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var got := colors[0]
		_check("%s loader turns a baked linear colour into sRGB once, alpha kept" % row[0],
			absf(got.r - known.r) < 0.012 and absf(got.g - known.g) < 0.012 and absf(got.b - known.b) < 0.012
			and absf(got.a - known.a) <= COLOR_STEP)


func _same_baked(mesh: ArrayMesh, expected: Array) -> bool:
	if mesh == null or mesh.get_surface_count() != 1:
		return false
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var wanted_colors: PackedColorArray = expected[Mesh.ARRAY_COLOR]
	var wanted_normals: PackedVector3Array = expected[Mesh.ARRAY_NORMAL]
	var count := wanted_colors.size()
	if colors.size() != count * 2 or normals.size() != colors.size():
		return false
	for i in count:
		var a := colors[i + count]
		var b := wanted_colors[i]
		if absf(a.r - b.r) > COLOR_STEP or absf(a.g - b.g) > COLOR_STEP or absf(a.b - b.b) > COLOR_STEP or absf(a.a - b.a) > COLOR_STEP:
			return false
		if normals[i + count].dot(wanted_normals[i]) < 0.99999:
			return false
	return true


func _sway() -> void:
	for model_name: String in ["lantern_blossom", "lantern_pine", "lantern_bell", "forest_tall", "forest_twin"]:
		var mesh := Parts.model(model_name)
		var bent := false
		if mesh != null and mesh.get_surface_count() == 1:
			var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			for color in colors:
				bent = bent or color.a < 0.96
		_check(model_name + " carries a wind gradient", bent)


func _check(text: String, good: bool) -> void:
	if not good:
		_fails += 1
	print("ok   " if good else "FAIL ", text)
