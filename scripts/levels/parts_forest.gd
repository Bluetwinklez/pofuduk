extends RefCounted
## Builds one section of the mushroom forest. Collision comes from level_parts.gd; the looks are
## merged into one mesh per section with at most two surfaces: matt (colours in the vertices) and
## glow (the same colours, unshaded, so they shine in the dusk without post-processing).
## In the Sculta models every material whose name begins with "glow" goes to the glow surface.

const Parts := preload("res://scripts/level_parts.gd")
const LandKit := preload("res://scripts/levels/land_kit.gd")
const WorldStyle := preload("res://scripts/levels/world_style.gd")

const FOREST_NEW := {
	"arena_wall": true, "plants": true, "spin": true,
	"land": true, "stones": true, "mushrooms": true, "platforms": true,
	"mother": true, "depth": true,
}

## Colours with MODEL_ALPHA are smooth: the scenery shader paints no rock on them.
const COLORS := {
	&"moss": Color(0.15, 0.57, 0.45),
	&"moss_deep": Color(0.10, 0.44, 0.41),
	&"moss_light": Color(0.46, 0.70, 0.34),
	&"moss_edge": Color(0.11, 0.45, 0.42),
	&"path": Color(0.87, 0.58, 0.46),
	&"soil": Color(0.44, 0.32, 0.50),
	&"soil_dark": Color(0.31, 0.22, 0.42),
	&"stem": Color(0.96, 0.85, 0.75, Parts.MODEL_ALPHA),
	&"stem_low": Color(0.78, 0.62, 0.70, Parts.MODEL_ALPHA),
	&"wood": Color(0.66, 0.44, 0.38, Parts.MODEL_ALPHA),
	&"lamp": Color(1.0, 0.80, 0.40),
}
## Colours a cap can have (the material "cap" of the models).
const RED := Color(0.90, 0.28, 0.30)
const ORANGE := Color(0.98, 0.55, 0.20)
const VIOLET := Color(0.60, 0.38, 0.84)
const BLUE := Color(0.26, 0.56, 0.94)
const TINTS: Array[Color] = [RED, ORANGE, VIOLET]
const SIDES := 14
## Points on the outline of an island.
const EDGE := 36
## Share of a playable cap inside its darker rim band.
const CAP_BAND := 0.84
## Spots of a playable cap: point of the outline, share of the way out to it, radius in metres.
const CAP_SPOTS: Array[Vector3] = [
	Vector3(2, 0.64, 0.66), Vector3(6, 0.34, 0.40), Vector3(9, 0.68, 0.52), Vector3(13, 0.56, 0.72),
	Vector3(17, 0.72, 0.42), Vector3(20, 0.42, 0.56), Vector3(24, 0.66, 0.68), Vector3(28, 0.36, 0.44),
	Vector3(31, 0.69, 0.54), Vector3(34, 0.50, 0.38),
	Vector3(4, 0.72, 0.44), Vector3(11, 0.42, 0.50), Vector3(15, 0.74, 0.48), Vector3(22, 0.74, 0.40), Vector3(29, 0.60, 0.46),
]
const BARK := Color(0.52, 0.34, 0.36)
const BARK_LOW := Color(0.40, 0.26, 0.36)
const BARK_LIGHT := Color(0.86, 0.64, 0.48)
const WOOD_TOP := Color(0.90, 0.70, 0.54)
const WOOD_RING := Color(0.80, 0.56, 0.45)
## The solid top of a cap is a little smaller than its rounded rim.
const CAP_SOLID := 0.93
const STEM_LENGTH := 16.0
## Colour of the haze far below, for the foot of long stems.
const MIST := Color(0.70, 0.50, 0.66)
## The rock below a forest island (LandKit).
const CLIFF := {
	"rounded_cliff": true, "soil_depth": 0.48, "depth": Vector2(1.90, 9.60), "cliff_overhang": 0.33,
	"cliff_wall": true, "cliff_shelf_depth": 3.8,
	"cliff_rock_width": Vector2(3.8, 6.4), "cliff_bulge": Vector2(0.30, 0.50),
}

static var _glow: StandardMaterial3D
## "model|tint" -> {node name: [legacy matt, glow, baked matt]}, with null for absent meshes.
static var _nodes := {}
static var _whole := {}

## Route drawn as a sandy path on the moss of islands added after it is set (looks only).
var route: Array[PackedVector3Array] = []

var _root: Node3D
var _solid: Parts
var _matt_pieces: Array[Array] = []
var _glow_pieces: Array[Array] = []
## Simple stand-ins that cast the shadows (see level_parts.gd, use_shadow_proxy).
var _shadows: Array[Array] = []


func _init(parent: Node3D, section_name: String) -> void:
	_root = Node3D.new()
	_root.name = section_name
	parent.add_child(_root)
	_solid = Parts.new(_root, "Ground")


## Call once when everything is added: creates the merged mesh.
func finish() -> void:
	var instance := MeshInstance3D.new()
	instance.name = "Looks"
	instance.mesh = join(_matt_pieces, _glow_pieces)
	_root.add_child(instance)
	Parts.use_shadow_proxy(_root, instance, _shadows)
	_shadows.clear()
	_matt_pieces.clear()
	_glow_pieces.clear()


# --- Shared resources ---------------------------------------------------------------------------

static func glow_material() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
	return _glow


## One mesh out of matt and glowing [mesh, &"", Transform3D] pieces; a surface for each kind.
static func join(matt: Array[Array], glow: Array[Array]) -> ArrayMesh:
	var mesh := Parts.merge(matt) if not matt.is_empty() else ArrayMesh.new()
	if not glow.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Parts.merge(glow).surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count() - 1, glow_material())
	return mesh


## The same mesh with one colour in all vertices.
static func painted(source: Mesh, color: Color) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var from := source.surface_get_arrays(0)
	var colors := PackedColorArray()
	colors.resize((from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		arrays[kind] = from[kind]
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Meshes by node name. `cap_color` replaces the legacy material "cap".
static func model_nodes(model_name: String, cap_color := Color.TRANSPARENT) -> Dictionary:
	var id := "%s|%s" % [model_name, cap_color.to_html()]
	if not _nodes.has(id):
		_nodes[id] = _load_nodes("res://models/%s.glb" % model_name, cap_color)
	return _nodes[id]


static func _load_nodes(path: String, cap_color: Color) -> Dictionary:
	if not ResourceLoader.exists(path):
		push_warning("missing model " + path)
		return {}
	var scene := load(path) as PackedScene
	return {} if scene == null else _nodes_from_scene(scene, cap_color, path.get_file().get_basename())


static func _nodes_from_scene(scene: PackedScene, cap_color: Color, model_name: String) -> Dictionary:
	var out: Dictionary = {}
	var root := scene.instantiate()
	if root == null:
		return out
	var nodes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		nodes.push_front(root)
	for node: MeshInstance3D in nodes:
		if node.mesh == null:
			continue
		var xform := node.transform
		var above := node.get_parent()
		while above is Node3D:
			xform = (above as Node3D).transform * xform
			above = above.get_parent()
		var matt: Array[Array] = []
		var glow: Array[Array] = []
		var baked: Array[Array] = []
		for surface in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(surface) as BaseMaterial3D
			var mat_name := mat.resource_name if mat else ""
			var arrays := node.mesh.surface_get_arrays(surface)
			var one := ArrayMesh.new()
			var coloured := Parts._has_vertex_colors(arrays, model_name, mat)
			one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Parts._srgb_arrays(arrays, mat) if coloured else arrays)
			if coloured:
				(glow if mat_name.begins_with("glow") else baked).append([one, &"", xform])
				continue
			if node == root:
				continue
			var color := mat.albedo_color if mat else Color.WHITE
			if mat_name == "cap" and cap_color.a > 0.0:
				color = cap_color
			color.a = Parts.MODEL_ALPHA
			(glow if mat_name.begins_with("glow") else matt).append([painted(one, color), &"", xform])
		var pair: Array = [null if matt.is_empty() else Parts.merge(matt), null if glow.is_empty() else Parts.merge(glow)]
		if not baked.is_empty():
			pair.append(Parts.merge(baked))
		if node != root or not (baked.is_empty() and glow.is_empty()):
			out[String(node.name)] = pair
	root.free()
	return out


## The matt part of a model with soft normals and shades, like Parts.model.
static func _softened(model_name: String, mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	Parts.paint_model(model_name, arrays[Mesh.ARRAY_VERTEX], colors)
	return Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], Parts.soft_normals(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 64.0), colors, arrays[Mesh.ARRAY_INDEX])


## A whole model: [matt mesh or null, glow mesh or null].
static func model_pair(model_name: String, cap_color := Color.TRANSPARENT) -> Array:
	if model_name == "forest_cap":
		if cap_color == BLUE and FOREST_NEW["spin"]:
			model_name = "forest_spin_wdf"
		elif cap_color != BLUE and FOREST_NEW["platforms"]:
			if cap_color == ORANGE:
				model_name = "forest_cap_amber_wdf"
			elif cap_color == VIOLET:
				model_name = "forest_cap_violet_wdf"
			else:
				model_name = "forest_cap_red_wdf"
	var id := "%s|%s" % [model_name, cap_color.to_html()]
	if not _whole.has(id):
		_whole[id] = _combine_nodes(model_name, model_nodes(model_name, cap_color))
	return _whole[id]


static func _combine_nodes(model_name: String, nodes: Dictionary) -> Array:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	var baked: Array[Array] = []
	for pair: Array in nodes.values():
		if pair[0] != null:
			matt.append([pair[0], &"", Transform3D.IDENTITY])
		if pair[1] != null:
			glow.append([pair[1], &"", Transform3D.IDENTITY])
		if pair.size() > 2:
			baked.append([pair[2], &"", Transform3D.IDENTITY])
	var base: ArrayMesh = null if matt.is_empty() else _softened(model_name, Parts.merge(matt))
	if not baked.is_empty():
		if base != null:
			baked.push_front([base, &"", Transform3D.IDENTITY])
		base = baked[0][0] if baked.size() == 1 else Parts.merge(baked)
	return [base, null if glow.is_empty() else Parts.merge(glow)]


## A whole model as one mesh with one or two surfaces, for things that move on their own.
static func model_mesh(model_name: String, cap_color := Color.TRANSPARENT) -> ArrayMesh:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	add_model(matt, glow, model_name, Transform3D.IDENTITY, cap_color)
	return join(matt, glow)


## Adds a model to two lists of pieces.
static func add_model(matt: Array[Array], glow: Array[Array], model_name: String, xform: Transform3D, cap_color := Color.TRANSPARENT) -> void:
	var pair := model_pair(model_name, cap_color)
	if pair[0]:
		matt.append([pair[0], &"", xform])
	if pair[1]:
		glow.append([pair[1], &"", xform])


static func unshaded(color: Color, from_vertices := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = from_vertices
	mat.vertex_color_is_srgb = from_vertices
	return mat


func _cast(mesh: Mesh, xform: Transform3D) -> void:
	_shadows.append([mesh, &"", xform])


func _look(mesh: Mesh, key: StringName, xform: Transform3D) -> void:
	_matt_pieces.append([painted(mesh, COLORS[key]), &"", xform])


func prop(model_name: String, xform: Transform3D, cap_color := Color.TRANSPARENT) -> void:
	add_model(_matt_pieces, _glow_pieces, model_name, xform, cap_color)


## A shared model of level 1 (rocks, logs).
func shared_prop(model_name: String, xform: Transform3D) -> void:
	var mesh := Parts.model(model_name)
	if mesh:
		_matt_pieces.append([mesh, &"", xform])


# --- Ground -------------------------------------------------------------------------------------

## Height of the forest floor far below; it climbs with the way.
static func floor_height(x: float, z: float) -> float:
	return lerpf(-15.0, 3.0, smoothstep(-40.0, -175.0, z)) + 1.6 * sin(x * 0.07 + z * 0.03) + 1.4 * sin(z * 0.08 - x * 0.04)


## Outline of a piece of land, point by point from +Z towards +X. Never smaller than the ellipse.
static func outline(top: Vector3, rx: float, rz: float, style: StringName) -> PackedVector2Array:
	var out := PackedVector2Array()
	var power := 2.6 if style == &"earth" else 2.0
	for i in EDGE:
		var angle := TAU * i / EDGE
		var dir := Vector2(sin(angle), cos(angle))
		var reach := pow(pow(absf(dir.x / rx), power) + pow(absf(dir.y / rz), power), -1.0 / power)
		var rough := 0.0 if style == &"cap" else 0.45
		out.append(dir * (reach + rough * (0.5 + 0.25 * sin(i * 1.3 + top.z) + 0.25 * sin(i * 2.9 + top.x))))
	return out


## Land the player walks on. Styles: "earth" is a hill that grows out of the forest floor, "stump"
## the stump of a gigantic tree, "cap" the head of a gigantic mushroom.
func island(top: Vector3, rx: float, rz: float, style := &"earth", tint := ORANGE) -> void:
	var edge := outline(top, rx, rz, style)
	var points := PackedVector3Array()
	for spot in edge:
		points.append(Vector3(spot.x, 0, spot.y))
		points.append(Vector3(spot.x * (0.9 if style == &"cap" else 1.0), -2.6 if style == &"cap" else -11.5, spot.y * (0.9 if style == &"cap" else 1.0)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_solid._add_shape(shape, top)
	var new_land: bool = FOREST_NEW["land"]
	if new_land and style != &"cap":
		_moss_island(top, edge)
	elif new_land:
		_cap_island(top, edge, tint)
	else:
		_matt_pieces.append([_moss_cap(top, rx, rz, edge, style, tint), &"", Transform3D.IDENTITY])
		_matt_pieces.append([_side(top, edge, style, tint), &"", Transform3D.IDENTITY])
	_cast(Parts.cylinder(0.95, 0.88, 1.9, SIDES), Parts.at(top + Vector3.DOWN * 1.25, Vector3(rx, 1, rz)))
	if new_land:
		return
	if style == &"cap":
		return
	# Small shelf mushrooms that glow on the edge.
	var count := clampi(int((rx + rz) * 0.5), 4, 12)
	for i in count:
		var spot := edge[int(EDGE * (i + 0.4 * (i % 3)) / count) % EDGE]
		var shelf := painted(Parts.cylinder(0.05, 0.42 + 0.14 * (i % 2), 0.2, 7), [Color(1.0, 0.72, 0.36), Color(0.55, 1.0, 0.90), Color(1.0, 0.58, 0.72)][i % 3])
		_glow_pieces.append([shelf, &"", Parts.at(top + Vector3(spot.x, 0, spot.y) * 1.01 + Vector3.DOWN * (1.1 + 0.7 * (i % 3)))])


func _moss_island(top: Vector3, rim: PackedVector2Array) -> void:
	var palette: Dictionary = WorldStyle.ROWS["forest"]
	var noise := FastNoiseLite.new()
	noise.seed = palette.seed
	noise.frequency = 0.16
	var tones := PackedColorArray()
	var lip_tones := PackedColorArray()
	var points := PackedVector3Array([top])
	var normals := PackedVector3Array([Vector3.UP])
	var order := PackedInt32Array()
	var count := rim.size()
	var paint := func(pos: Vector3) -> Color:
		var patch := smoothstep(-0.33, 0.33, noise.get_noise_2d(pos.x, pos.z))
		return (palette.ground_shade as Color).lerp(palette.ground, patch)
	tones.append(paint.call(top))
	for ring: float in [0.25, 0.50, 0.75, 1.0]:
		for corner in rim:
			var pos := top + Vector3(corner.x, 0, corner.y) * ring
			var tone: Color = paint.call(pos)
			if ring == 1.0:
				tone = tone.lerp(palette.lip, 0.52)
				lip_tones.append(tone)
			points.append(pos)
			normals.append(Vector3.UP)
			tones.append(tone)
	for i in count:
		var next := (i + 1) % count
		order.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for ring in 3:
			var inner := 1 + ring * count
			var outer := inner + count
			order.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	_matt_pieces.append([Parts._colored_mesh(points, normals, tones, order), &"", Transform3D.IDENTITY])
	var world_rim := PackedVector2Array()
	for corner in rim:
		world_rim.append(corner + Vector2(top.x, top.z))
	var style := palette.duplicate()
	style.lip_colors = lip_tones
	# The island of the forest: an open rock wall in two shelves under a band of soil. As in the
	# meadow these settings stay here, so that the shared row still builds the closed plain cliff.
	style.merge(CLIFF, true)
	var cliff := LandKit.cliff(world_rim, top.y, style)
	if cliff.get_surface_count() == 0:
		cliff = _side(top, rim, &"earth", ORANGE)
	_matt_pieces.append([cliff, &"", Transform3D.IDENTITY])
	_matt_pieces.append([LandKit.lip(world_rim, top.y, style), &"", Transform3D.IDENTITY])
	_root_kerbs(top, rim, palette.wood)


## Short exposed roots stay below the walking plane, with gaps at arrivals and takeoffs.
func _root_kerbs(top: Vector3, rim: PackedVector2Array, tint: Color) -> void:
	for index in range(1, rim.size(), 4):
		var mid := rim[index]
		var pos := top + Vector3(mid.x, 0, mid.y)
		var clear := true
		for leg in route:
			if Geometry3D.get_closest_point_to_segment(pos, leg[0], leg[1]).distance_to(pos) < 2.4:
				clear = false
				break
		if not clear:
			continue
		var before := rim[index - 1]
		var after := rim[(index + 1) % rim.size()]
		var line := PackedVector3Array([
			top + Vector3(before.x, -0.30, before.y) * Vector3(0.99, 1, 0.99),
			pos + Vector3.DOWN * 0.38,
			top + Vector3(after.x, -0.56, after.y) * Vector3(0.99, 1, 0.99),
		])
		_matt_pieces.append([tube(line, PackedFloat32Array([0.035, 0.18, 0.045]), 5, tint), &"", Transform3D.IDENTITY])


## Large playable caps use the collision outline as the edge of the flat crown.
func _cap_island(top: Vector3, rim: PackedVector2Array, tint: Color) -> void:
	var cream := Color("f3d4b1")
	var band := tint.darkened(0.03)
	var rings: Array[Array] = [
		[0.0, 1.0, band], [0.40, 0.984, tint],
		[1.20, 0.945, tint.darkened(0.11)], [2.35, 0.90, tint.darkened(0.22)],
		[2.6, 0.89, cream], [3.07, 0.37, cream],
	]
	var place := func(i: int, ring: Array) -> Vector3:
		var corner: Vector2 = rim[i % EDGE] * ring[1]
		return top + Vector3(corner.x, -ring[0], corner.y)
	var shell := _wrapped(EDGE, rings, place, true)
	_matt_pieces.append([shell, &"", Transform3D.IDENTITY])
	var panels := LandKit.Facets.new()
	for i in EDGE:
		var a := Vector3(rim[i].x, 0, rim[i].y)
		var b := Vector3(rim[(i + 1) % EDGE].x, 0, rim[(i + 1) % EDGE].y)
		var crown := Color(tint.lightened(0.10), Parts.MODEL_ALPHA)
		var edge := Color(band, Parts.MODEL_ALPHA)
		var inner_a := top + a * CAP_BAND
		var inner_b := top + b * CAP_BAND
		panels.triangle(top, inner_b, inner_a, crown, crown, crown)
		panels.triangle(inner_a, top + b, top + a, edge, edge, edge)
		panels.triangle(inner_a, inner_b, top + b, edge, edge, edge)
	_cap_spots(panels, top, rim)
	_matt_pieces.append([panels.mesh(), &"", Transform3D.IDENTITY])
	stem(top + Vector3.DOWN * 3.0, rim[0].length() * 0.26, maxf(7.0, top.y - floor_height(top.x, top.z) - 2.2))


## Flat cream spots on a playable cap, clear of the way and of its stepping stones.
func _cap_spots(panels: LandKit.Facets, top: Vector3, rim: PackedVector2Array) -> void:
	var cream := Color(Color("fbe6cb"), Parts.MODEL_ALPHA)
	for i in CAP_SPOTS.size():
		var spot: Vector3 = CAP_SPOTS[i]
		var reach := rim[int(spot.x) % EDGE] * spot.y
		var at := top + Vector3(reach.x, 0.012, reach.y)
		var size := spot.z
		var clear := true
		for leg in route:
			if absf(leg[0].y - top.y) > 0.1 and absf(leg[1].y - top.y) > 0.1:
				continue
			var closest := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z))
			if closest.distance_to(Vector2(at.x, at.z)) < size + 0.9:
				clear = false
				break
		if not clear:
			continue
		var corners := PackedVector3Array()
		for k in 6:
			var angle := TAU * k / 6.0 + i * 0.83
			corners.append(at + Vector3(sin(angle), 0, cos(angle)) * size)
		for k in range(1, 5):
			panels.triangle(corners[0], corners[k + 1], corners[k], cream, cream, cream)


## Flat stepping stones follow the existing path in one batch, with a quiet warm edge.
func stone_trail(from: Vector3, to: Vector3, count: int, wide: float) -> void:
	var along := (to - from).normalized()
	var across := along.cross(Vector3.UP)
	var panels := LandKit.Facets.new()
	for i in count:
		var fraction := (i + 0.5) / count
		var pos := from.lerp(to, fraction) + across * sin(i * 2.6) * wide * 0.42
		var span := wide * (0.79 + 0.19 * sin(i * 1.6 + 0.9))
		var run := minf(span * 1.32, from.distance_to(to) / count * 0.44)
		var tone := Color("d5b49b").lerp(Color("efd8b5"), 0.5 + 0.5 * cos(i * 1.85))
		tone.a = Parts.MODEL_ALPHA
		var rim := PackedVector3Array()
		for corner in 7:
			var angle := TAU * corner / 7.0 + i * 0.47
			var reach := 0.94 + 0.06 * sin(i * 1.7 + corner * 3.1)
			rim.append(pos + (across * cos(angle) * span + along * sin(angle) * run) * reach)
		var slab := PackedVector3Array([pos + Vector3.UP * 0.024])
		var tones := PackedColorArray([tone])
		var indices := PackedInt32Array()
		var normals := PackedVector3Array([Vector3.UP])
		for corner in 7:
			slab.append(rim[corner].lerp(pos, 0.11) + Vector3.UP * 0.018)
			slab.append(rim[corner] + Vector3.UP * 0.008)
			tones.append(tone)
			tones.append(tone.darkened(0.14))
			normals.append(Vector3.UP)
			normals.append(Vector3.UP)
		for corner in 7:
			var a := 1 + corner * 2
			var b := 1 + ((corner + 1) % 7) * 2
			indices.append_array(PackedInt32Array([0, b, a, a, b, a + 1, a + 1, b, b + 1]))
		panels.patch(slab, tones, indices, normals)
	_matt_pieces.append([panels.mesh(), &"", Transform3D.IDENTITY])


## The side below the edge: rings as [depth, share of the outline, metres outwards, colour].
static func _side(top: Vector3, edge: PackedVector2Array, style: StringName, tint: Color) -> ArrayMesh:
	var deep := top.y - floor_height(top.x, top.z) + 1.5
	var rings: Array[Array] = []
	match style:
		&"cap":
			var gills: Color = COLORS[&"stem"]
			rings = [
				[0.3, 1.0, -0.05, tint], [1.0, 1.0, 0.45, tint], [1.9, 1.0, 0.15, tint.darkened(0.18)], [2.2, 0.94, 0.0, COLORS[&"stem_low"]],
				[2.7, 0.62, 0.0, gills], [4.2, 0.30, 0.0, gills], [deep * 0.6, 0.26, 0.0, gills], [deep, 0.42, 0.0, COLORS[&"stem_low"]],
			]
		&"stump":
			rings = [
				[0.1, 1.0, 0.0, BARK_LIGHT], [0.9, 1.0, 0.12, BARK_LIGHT], [1.0, 1.0, 0.0, BARK], [4.5, 1.0, 0.25, BARK],
				[deep * 0.6, 1.0, 1.0, BARK_LOW], [deep * 0.85, 1.0, 2.6, BARK_LOW], [deep, 1.0, 6.0, COLORS[&"moss_edge"]],
			]
		_:
			rings = [
				[0.3, 1.0, -0.15, COLORS[&"soil"]], [1.5, 1.0, 0.05, COLORS[&"soil"]], [1.9, 1.0, 0.35, COLORS[&"moss_deep"]], [2.5, 1.0, 0.25, COLORS[&"moss_edge"]],
				[2.7, 1.0, -0.1, COLORS[&"soil_dark"]], [deep * 0.5, 1.0, 0.7, COLORS[&"soil_dark"]], [deep * 0.53, 1.0, 1.3, COLORS[&"moss_edge"]],
				[deep * 0.8, 1.0, 2.0, COLORS[&"soil_dark"]], [deep, 1.0, 5.0, COLORS[&"moss_edge"]],
			]
	if style == &"cap":
		for ring in rings:
			ring[3] = Color(ring[3], Parts.MODEL_ALPHA)
	var place := func(i: int, ring: Array) -> Vector3:
		var spot := edge[i % EDGE]
		var rib := 0.0 if style == &"cap" else (0.45 if i % 3 == 0 else -0.12) * minf(ring[0] / 3.0, 2.2)
		var out: Vector2 = spot * ring[1] + spot.normalized() * (ring[2] + rib)
		return top + Vector3(out.x, -ring[0], out.y)
	return _wrapped(EDGE, rings, place)


## Skin over rings that lie below each other; the first entry is the top one. Flat shaded.
static func _wrapped(sides: int, rings: Array[Array], place: Callable, smooth_tones := false) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in range(1, rings.size()):
		for i in sides:
			var a: Vector3 = place.call(i, rings[k - 1])
			var b: Vector3 = place.call(i + 1, rings[k - 1])
			var c: Vector3 = place.call(i + 1, rings[k])
			var d: Vector3 = place.call(i, rings[k])
			var start := verts.size()
			verts.append_array(PackedVector3Array([a, b, c, d]))
			var normal := (c - a).cross(b - d).normalized()
			var tone := 0.05 * sin(i * 1.7 + k)
			var color: Color = rings[k][2 if smooth_tones else 3]
			color = color.lightened(tone) if tone > 0.0 else color.darkened(-tone)
			for n in 4:
				normals.append(normal)
				var tone_at: Color = rings[k - 1][2] if smooth_tones and n < 2 else (rings[k][2] if smooth_tones else color)
				colors.append(Color(tone_at, Parts.MODEL_ALPHA) if smooth_tones else tone_at)
			indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	return Parts._colored_mesh(verts, normals, colors, indices)


## Round body: [height, radius, colour] from the top down. Smooth, with sharp edges where the
## outline turns by more than about 60 degrees.
static func turned(profile: Array[Array], sides: int) -> ArrayMesh:
	var slopes := PackedVector2Array()
	for k in profile.size() - 1:
		slopes.append(Vector2(profile[k][0] - profile[k + 1][0], profile[k + 1][1] - profile[k][1]).normalized())
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in slopes.size():
		var start := verts.size()
		for end in 2:
			var ring: Array = profile[k + end]
			var slope := slopes[k]
			var other := k - 1 + end * 2
			if other >= 0 and other < slopes.size() and slopes[other].dot(slope) > 0.5:
				slope = (slope + slopes[other]).normalized()
			for i in sides:
				var angle := TAU * i / sides
				verts.append(Vector3(sin(angle) * ring[1], ring[0], cos(angle) * ring[1]))
				normals.append(Vector3(sin(angle) * slope.x, slope.y, cos(angle) * slope.x))
				colors.append(Color(profile[k + 1][2] if end or k == 0 else profile[k][2], Parts.MODEL_ALPHA))
		for i in sides:
			var a := start + i
			var b := start + (i + 1) % sides
			if profile[k][1] > 0.0:
				indices.append_array(PackedInt32Array([a, b, b + sides]))
			if profile[k + 1][1] > 0.0:
				indices.append_array(PackedInt32Array([a, b + sides, a + sides]))
	return Parts._colored_mesh(verts, normals, colors, indices)


## Gigantic mushroom for the distance or as a roof: foot at y = 0.
static func giant(height: float, wide: float, thick: float, tint: Color, pale: Color, sides := 9) -> ArrayMesh:
	var under := height - wide * 0.75
	return turned([
		[height, 0.0, tint], [height - wide * 0.10, wide * 0.42, tint.lightened(0.10)], [height - wide * 0.32, wide * 0.80, tint],
		[under + wide * 0.10, wide, tint.darkened(0.08)], [under, wide * 0.95, tint.darkened(0.25)], [under + wide * 0.06, thick, pale.lerp(Color(1.0, 0.70, 0.40), 0.7)],
		[height * 0.35, thick * 0.9, pale], [0.0, thick * 1.7, pale.darkened(0.2)],
	], sides)


## Distant stems bow below the gills and have a softly flared foot.
static func scenery_mushroom(height: float, wide: float, tint: Color, form: int, distant := false) -> ArrayMesh:
	var crown: float = wide * [0.62, 0.88, 1.12][form]
	var brim := height - crown
	var pale := tint.lerp(Color("dcd0dc"), 0.40) if distant else Color("f3d5b4")
	var gill := pale.lerp(tint, 0.33)
	var sides := 7 if distant else 12
	var top := turned([
		[height, 0.0, tint.lightened(0.26)],
		[height - crown * 0.18, wide * (0.61 if form == 0 else 0.43), tint.lightened(0.16)],
		[brim + crown * 0.42, wide * (0.94 if form == 1 else 0.81), tint],
		[brim + crown * 0.15, wide, tint.darkened(0.07)],
		[brim, wide * 0.94, tint.darkened(0.20)],
		[brim - wide * 0.04, wide * 0.84, gill.darkened(0.09)],
		[brim + wide * 0.09, wide * 0.17, pale],
		[brim, 0.0, pale],
	], sides)
	var line := PackedVector3Array([
		Vector3.ZERO, Vector3(-wide * 0.17, brim * 0.24, wide * 0.04),
		Vector3(-wide * 0.11, brim * 0.66, 0), Vector3(0, brim + wide * 0.12, 0),
	])
	var root := tube(line, PackedFloat32Array([wide * 0.24, wide * 0.15, wide * 0.125, wide * 0.15]), 6, pale)
	return Parts.merge([[top, &"", Transform3D.IDENTITY], [root, &"", Transform3D.IDENTITY]])


## Root or branch along a line of points; `thick` gives the radius at each of them.
static func tube(points: PackedVector3Array, thick: PackedFloat32Array, sides: int, color: Color, steady := false) -> ArrayMesh:
	var last_side := Vector3.ZERO
	var rows: Array[PackedVector3Array] = []
	for k in points.size():
		var ahead := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		var side := ahead.cross(Vector3.UP if absf(ahead.y) < 0.95 else Vector3.RIGHT).normalized()
		# `steady` carries the ring along the line, so that it does not flip where the line turns steep.
		if steady and k > 0:
			side = (last_side - ahead * last_side.dot(ahead)).normalized()
		last_side = side
		var up := side.cross(ahead)
		var row := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			row.append(points[k] + (side * cos(angle) + up * sin(angle)) * thick[k])
		rows.append(row)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in points.size():
		for i in sides:
			verts.append(rows[k][i])
			var normal := (rows[k][i] - points[k]).normalized()
			normals.append(normal)
			colors.append(Color(color.lerp(COLORS[&"moss_deep"], smoothstep(0.5, 0.95, normal.y) * 0.8), Parts.MODEL_ALPHA))
	for k in points.size() - 1:
		for i in sides:
			var a := k * sides + i
			var b := k * sides + (i + 1) % sides
			var quad := [a, b, b + sides, a + sides]
			if (verts[b] - verts[a]).cross(verts[b + sides] - verts[a]).dot(normals[a]) > 0.0:
				quad = [a, a + sides, b + sides, b]
			indices.append_array(PackedInt32Array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]))
	return Parts._colored_mesh(verts, normals, colors, indices)


## Smooth line through the given points.
static func bend(points: Array[Vector3], pieces: int) -> PackedVector3Array:
	var curve := Curve3D.new()
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -way, way)
	var out := PackedVector3Array()
	for i in pieces + 1:
		out.append(curve.sample_baked(curve.get_baked_length() * i / pieces, true))
	return out


## Root to walk on: `points` lie on its upper side.
func root_bridge(points: Array[Vector3], radius: float, pieces: int) -> void:
	var line := bend(points, pieces)
	var axis := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in line.size():
		thick.append(radius * (1.0 + 0.12 * sin(i * 2.3)))
		axis.append(line[i] + Vector3.DOWN * (thick[i] - 0.06))
	var look := tube(axis, thick, 7, COLORS[&"wood"])
	_matt_pieces.append([look, &"", Transform3D.IDENTITY])
	_cast(look, Transform3D.IDENTITY)
	for i in pieces:
		var way := line[i + 1] - line[i]
		var shape := BoxShape3D.new()
		shape.size = Vector3(radius * 1.7, 0.6, way.length() + 0.25)
		_solid._add_shape(shape, (line[i] + line[i + 1]) * 0.5 + Vector3.DOWN * 0.3)
		(_solid._body.get_child(-1) as Node3D).basis = Basis.looking_at(way.normalized())


## Arch of two grown together roots over the way, with a lantern. `foot` is the middle below it.
func root_arch(foot: Vector3, wide: float, high: float, thick := 0.55) -> void:
	var crown := maxf(high, 8.9) if FOREST_NEW["land"] else high
	for side: float in [-1.0, 1.0]:
		var line := bend([foot + Vector3(side * (wide + 0.5), -0.6, 0.3), foot + Vector3(side * wide, crown * 0.45, 0), foot + Vector3(side * wide * 0.55, crown * 0.88, -0.2), foot + Vector3(-side * wide * 0.25, crown * 1.02, 0.15 * side)] as Array[Vector3], 9)
		var sizes := PackedFloat32Array()
		for i in line.size():
			sizes.append(lerpf(thick * 1.25, thick * 0.3, i / float(line.size() - 1)))
		var look := tube(line, sizes, 6, COLORS[&"wood"], FOREST_NEW["land"])
		_matt_pieces.append([look, &"", Transform3D.IDENTITY])
		_cast(look, Transform3D.IDENTITY)
		shaft(foot + Vector3(side * (wide + 0.1), 0, 0.1), thick * 1.1, high * 0.4)
	lantern(foot + Vector3.UP * (crown * 0.98 - thick), 0.9)


## Glowing drop on a thread.
func lantern(from: Vector3, long: float) -> void:
	_look(Parts.cylinder(0.03, 0.03, long, 4), &"soil_dark", Parts.at(from + Vector3.DOWN * long * 0.5))
	_glow_pieces.append([turned([[0.34, 0.05, COLORS[&"lamp"]], [0.12, 0.24, COLORS[&"lamp"]], [-0.12, 0.26, Color(1.0, 0.92, 0.62)], [-0.34, 0.05, Color(1.0, 0.92, 0.62)]], 7), &"", Parts.at(from + Vector3.DOWN * (long + 0.3))])


## Fallen tree trunk to climb on: both ends of its axis.
func log_trunk(from: Vector3, to: Vector3, radius: float) -> void:
	var way := to - from
	var look := tube(bend([from, (from + to) * 0.5, to] as Array[Vector3], 3), PackedFloat32Array([radius * 1.06, radius, radius * 0.97, radius * 0.92]), 10, COLORS[&"wood"])
	_matt_pieces.append([look, &"", Transform3D.IDENTITY])
	_cast(look, Transform3D.IDENTITY)
	var turn := Basis.looking_at(way.normalized())
	for end: float in [0.0, 1.0]:
		var disc := painted(Parts.cylinder(radius * 0.93, radius * 0.93, 0.12, 10), BARK_LIGHT)
		_matt_pieces.append([disc, &"", Transform3D(turn * Basis(Vector3.RIGHT, PI / 2), from + way * end)])
		_matt_pieces.append([painted(Parts.cylinder(radius * 0.6, radius * 0.6, 0.18, 9), COLORS[&"soil_dark"]), &"", Transform3D(turn * Basis(Vector3.RIGHT, PI / 2), from + way * end)])
	var shape := BoxShape3D.new()
	shape.size = Vector3(radius * 1.5, radius * 2.0 - 0.06, way.length())
	_solid._add_shape(shape, (from + to) * 0.5)
	(_solid._body.get_child(-1) as Node3D).basis = turn


## Shelf mushroom on the side of a big stem.
func shelf(top: Vector3, radius: float, tint: Color) -> void:
	_solid.solid_prism(top, radius * 0.95, radius * 0.95, 0.6)
	_cap_camera_boxes(top, radius, 0.75)
	if FOREST_NEW["platforms"]:
		prop("forest_cap_violet_wdf", Parts.at(top, Vector3(radius * (0.95 / 0.93), 0.6 / 0.324, radius * (0.95 / 0.93))))
	else:
		_matt_pieces.append([turned([[0.0, 0.0, tint], [0.0, radius * 0.8, tint.lightened(0.12)], [-0.16, radius, tint], [-0.42, radius * 1.02, tint.darkened(0.12)], [-0.6, radius * 0.9, COLORS[&"stem_low"]], [-1.3, 0.2, COLORS[&"stem"]]], 11), &"", Parts.at(top)])
	_cast(Parts.cylinder(radius, radius * 0.9, 0.5, 9), Parts.at(top + Vector3.DOWN * 0.3))


## Round water with glowing leaves on it, flat enough to walk through.
func pond(center: Vector3, rx: float, rz: float) -> void:
	_look(Parts.cylinder(1.0, 1.0, 0.06, 18), &"soil_dark", Parts.at(center + Vector3.UP * 0.01, Vector3(rx + 0.3, 1, rz + 0.3)))
	_matt_pieces.append([painted(Parts.cylinder(1.0, 1.0, 0.06, 18), Color(0.20, 0.62, 0.78)), &"", Parts.at(center + Vector3.UP * 0.03, Vector3(rx, 1, rz))])
	for i in 6:
		var angle := i * 2.4
		_glow_pieces.append([painted(Parts.cylinder(0.3, 0.34, 0.05, 7), [Color(0.55, 1.0, 0.90), Color(0.80, 1.0, 0.66)][i % 2]), &"", Parts.at(center + Vector3(sin(angle) * rx, 0.08 / 1.0, cos(angle) * rz) * Vector3(0.45 + 0.07 * i, 1, 0.45 + 0.07 * i))])


## Steps of bark up to a platform of bark. `front` is the middle of the platform's front edge at its foot.
func bark_dais(front: Vector3, size: Vector3, run: float) -> void:
	_solid.solid_box(front + Vector3(0, size.y * 0.5, -size.z * 0.5), size)
	var box := Parts.box(size)
	_matt_pieces.append([painted(box, COLORS[&"wood"]), &"", Parts.at(front + Vector3(0, size.y * 0.5 - 0.04, -size.z * 0.5))])
	_matt_pieces.append([painted(Parts.box(Vector3(size.x + 0.3, 0.22, size.z + 0.2)), BARK_LIGHT), &"", Parts.at(front + Vector3(0, size.y - 0.11, -size.z * 0.5))])
	_cast(box, Parts.at(front + Vector3(0, size.y * 0.5, -size.z * 0.5)))
	var way := Vector3(0, size.y, -run)
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x * 0.7, 0.6, way.length())
	var turn := Basis.looking_at(way.normalized())
	_solid._add_shape(shape, front + Vector3(0, size.y * 0.5, run * 0.5) - turn.y * 0.3)
	(_solid._body.get_child(-1) as Node3D).basis = turn
	for i in 4:
		var high := size.y * (i + 1) / 4.0
		_matt_pieces.append([painted(Parts.box(Vector3(size.x * 0.7, high, run / 4.0 + 0.02)), BARK_LIGHT if i % 2 else COLORS[&"wood"]), &"", Parts.at(front + Vector3(0, high * 0.5 - 0.02, run - (i + 0.5) * run / 4.0))])


## Top with the given outline: moss, the path and a wavy edge; on a stump the rings of the tree.
func _moss_cap(top: Vector3, rx: float, rz: float, edge: PackedVector2Array, style: StringName, tint: Color) -> ArrayMesh:
	var count := edge.size()
	var rings := clampi(ceili(maxf(rx, rz) / 0.95), 3, 14)
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.15
	var rim: Color = {&"earth": COLORS[&"moss_edge"], &"stump": BARK_LIGHT, &"cap": tint}[style]
	var paint := func(point: Vector3, reach: float) -> Color:
		var color := _moss_color(noise, point, top)
		if style == &"stump":
			var ring := sin(reach * maxf(rx, rz) * 2.6 + noise.get_noise_2d(point.x, point.z) * 3.0)
			var wood := WOOD_TOP.lerp(WOOD_RING, smoothstep(-0.2, 0.8, ring))
			color = wood if rx > 12.0 else wood.lerp(color, smoothstep(-0.05, 0.12, noise.get_noise_2d(point.x * 1.3, point.z * 1.3 + 40.0)))
		return color.lerp(rim, smoothstep(0.84, 1.0, reach))
	var verts := PackedVector3Array([top])
	var normals := PackedVector3Array([Vector3.UP])
	var colors := PackedColorArray([paint.call(top, 0.0)])
	var indices := PackedInt32Array()
	for k in range(1, rings + 1):
		var reach := k / float(rings)
		for spot in edge:
			var point := top + Vector3(spot.x, 0, spot.y) * reach
			verts.append(point)
			normals.append(Vector3.UP)
			colors.append(paint.call(point, reach))
	for i in count:
		var next := (i + 1) % count
		indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for k in range(1, rings):
			var inner := 1 + (k - 1) * count
			var outer := 1 + k * count
			indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	var skirt := verts.size()
	for i in count:
		var flat := Vector3(edge[i].x, 0, edge[i].y)
		var out := flat.normalized()
		var hang := (0.35 if style != &"earth" else 0.36 + 0.34 * (0.5 + 0.5 * sin(i * 1.9)))
		verts.append(top + flat)
		verts.append(top + flat + out * 0.03 + Vector3.DOWN * hang)
		for k in 2:
			normals.append((out + Vector3.UP * 0.25).normalized())
			colors.append(rim if k == 0 else rim.darkened(0.15))
	for i in count:
		var here := skirt + i * 2
		var there := skirt + ((i + 1) % count) * 2
		indices.append_array(PackedInt32Array([here, there, there + 1, here, there + 1, here + 1]))
	return Parts._colored_mesh(verts, normals, colors, indices)


func _moss_color(noise: FastNoiseLite, point: Vector3, top: Vector3) -> Color:
	var color: Color = COLORS[&"moss"]
	var patch := noise.get_noise_2d(point.x, point.z)
	color = color.lerp(COLORS[&"moss_deep"], smoothstep(0.08, 0.28, patch))
	color = color.lerp(COLORS[&"moss_light"], smoothstep(0.12, 0.34, -patch))
	var nearest := 100.0
	var flat := Vector2(point.x, point.z)
	for leg in route:
		if absf(leg[0].y - top.y) > 0.1 and absf(leg[1].y - top.y) > 0.1:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(flat, Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z))
		nearest = minf(nearest, flat.distance_to(closest))
	nearest += noise.get_noise_2d(point.z * 3.0, point.x * 3.0) * 0.5
	return color.lerp(COLORS[&"path"], (1.0 - smoothstep(0.75, 1.5, nearest)) * 0.9)


## Giant mushroom to walk on. `top` is the centre of its flat top.
func cap(top: Vector3, radius: float, color: Color) -> void:
	_solid.solid_prism(top, radius * CAP_SOLID, radius * CAP_SOLID, 0.9)
	_cap_camera_boxes(top, radius, cap_scale(radius).y * 0.42)
	prop("forest_cap", Parts.at(top, cap_scale(radius), Vector3(0, top.x + top.z, 0)), color)
	var thick := cap_scale(radius).y * 0.16
	_cast(Parts.cylinder(radius * 0.92, radius * 0.85, thick, 12), Parts.at(top + Vector3.DOWN * (0.05 + thick * 0.5)))
	var trunk := clampf(radius * 0.22, 0.45, 1.2)
	_cast(Parts.cylinder(trunk * 0.95, trunk, 5.6, 6), Parts.at(top + Vector3.DOWN * 3.6))
	stem(top + Vector3.DOWN * 0.8, clampf(radius * 0.22, 0.45, 1.2), top.y - floor_height(top.x, top.z))


func _cap_camera_boxes(top: Vector3, radius: float, depth: float) -> void:
	var size := Vector3(radius * 1.96, depth, radius * 1.22)
	for yaw: float in [0.0, PI * 0.25, PI * 0.5, PI * 0.75]:
		Parts.camera_box(_root, top - Vector3.UP * depth * 0.5, size, yaw)


static func cap_scale(radius: float) -> Vector3:
	return Vector3(radius, clampf(radius * 0.75, 1.7, 4.0), radius)


## Long stem that fades into the depth.
func stem(top: Vector3, radius: float, length := STEM_LENGTH) -> void:
	for piece in stem_pieces(top, radius, length):
		_matt_pieces.append(piece)


static func stem_pieces(top: Vector3, radius: float, length := STEM_LENGTH) -> Array[Array]:
	var spin_post := is_equal_approx(top.y, 0.2) and is_equal_approx(radius, 0.42)
	if (spin_post and FOREST_NEW["spin"]) or (not spin_post and FOREST_NEW["mushrooms"]):
		var line := PackedVector3Array([
			top, top + Vector3(radius * 0.48, -length * 0.17, 0),
			top + Vector3(radius * 1.24, -length * 0.57, radius * 0.37),
			top + Vector3(-radius * 0.15, -length, radius * 0.71),
		])
		var sizes := PackedFloat32Array([radius, radius * 0.85, radius * 1.08, radius * 1.65])
		var skin := tube(line, sizes, 8, Color("f3d8ba"))
		if length >= 9.0:
			skin = _misted(skin, top.y - length, length * 0.55)
		return [[skin, &"", Transform3D.IDENTITY]]
	var upper := length * 0.4
	return [
		[painted(Parts.cylinder(radius, radius * 1.15, upper, 9), COLORS[&"stem"]), &"", Parts.at(top + Vector3.DOWN * upper * 0.5)],
		[painted(Parts.cylinder(radius * 1.15, radius * 1.7, length - upper, 9), COLORS[&"stem_low"]), &"", Parts.at(top + Vector3.DOWN * (upper + (length - upper) * 0.5))],
		[painted(Parts.cylinder(radius * 1.15, radius * 2.0, 0.6, 11), COLORS[&"stem_low"]), &"", Parts.at(top + Vector3.DOWN * 1.9)],
	]


## The lower part of a long stem turns into the colour of the mist it stands in.
static func _misted(mesh: ArrayMesh, foot: float, reach: float) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var high := smoothstep(0.1, 1.0, (verts[i].y - foot) / reach)
		colors[i] = Color(MIST.lerp(colors[i], high), colors[i].a)
	return Parts._colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


## Solid piece of a stem, for places where the player can reach it.
func shaft(foot: Vector3, radius: float, height: float) -> void:
	_solid.solid_prism(foot + Vector3.UP * height, radius, radius, height)


## Stem as wide as its cap, so its side can be climbed up to the edge.
func fat_stem(foot: Vector3, radius: float, height: float) -> void:
	shaft(foot, radius, height)
	_cast(Parts.cylinder(radius * 0.94, radius * 0.96, height, SIDES), Parts.at(foot + Vector3.UP * height * 0.5))
	_look(Parts.cylinder(radius * 0.97, radius, height, SIDES), &"stem", Parts.at(foot + Vector3.UP * height * 0.5))
	_look(Parts.cylinder(radius * 1.02, radius * 1.12, 0.35, SIDES), &"stem_low", Parts.at(foot + Vector3.UP * 0.17))


# --- Decoration ---------------------------------------------------------------------------------

## Tall mushroom that stands in for a tree, about 4 m at size 1.
func tall(foot: Vector3, size: float, color: Color) -> void:
	_solid.solid_box(foot + Vector3.UP * 1.25 * size, Vector3(0.5, 2.5, 0.5) * size)
	var model_name := "forest_tall"
	if FOREST_NEW["mushrooms"]:
		var variant := "violet" if color == VIOLET else "orange"
		if color == RED:
			variant = "pink" if foot.x < 0.0 else "red"
		model_name = "forest_tall_%s_wdf" % variant
	prop(model_name, Parts.at(foot, Vector3.ONE * size, Vector3(0, foot.x * 1.7 + foot.z, 0)), color)
	_cast(Parts.cylinder(0.17, 0.19, 2.6, 5), Parts.at(foot + Vector3.UP * 1.3 * size, Vector3.ONE * size))
	_cast(Parts.cylinder(0.4, 1.25, 1.1, 8), Parts.at(foot + Vector3.UP * 3.05 * size, Vector3.ONE * size))


## Group of round mushrooms, about 1.6 m at size 1.
func twin(foot: Vector3, size: float, color: Color) -> void:
	_solid.solid_prism(foot + Vector3.UP * 1.5 * size, 0.55 * size, 0.55 * size, 1.5 * size)
	var place := Parts.at(foot, Vector3.ONE * size, Vector3(0, foot.x + foot.z * 2.0, 0))
	prop("forest_twin_wdf" if FOREST_NEW["mushrooms"] else "forest_twin", place, color)
	_cast(Parts.cylinder(0.15, 0.19, 1.0, 5), place.translated_local(Vector3.UP * 0.5))
	# The three caps of the model: foot of the cap and its radius.
	for head: Array in [[Vector3(0, 0.95, 0), 0.72], [Vector3(0.62, 0.56, -0.22), 0.46], [Vector3(-0.48, 0.38, -0.34), 0.36]]:
		var wide: float = head[1]
		_cast(Parts.cylinder(wide * 0.4, wide * 0.95, wide * 0.55, 7), place.translated_local(head[0] + Vector3.UP * wide * 0.3))


func stump(foot: Vector3, size := 1.0) -> void:
	_solid.solid_prism(foot + Vector3.UP * 1.1 * size, 0.8 * size, 0.8 * size, 1.1 * size)
	stump_visual(foot, size)


func stump_visual(foot: Vector3, size := 1.0, model_name := "forest_stump") -> void:
	var chosen := model_name
	if model_name == "forest_stumpwall" and FOREST_NEW["arena_wall"]:
		chosen = "forest_wall_wdf"
	elif model_name == "forest_stump" and FOREST_NEW["mushrooms"]:
		chosen = "forest_stump_wdf"
	prop(chosen, Parts.at(foot, Vector3.ONE * size, Vector3(0, foot.x * 2.0 + foot.z, 0)))
	if chosen.ends_with("_wdf"):
		# Stays inside the new model: a caster on its skin draws fine stripes all over it.
		_cast(Parts.cylinder(0.64, 0.74, 0.94, 8), Parts.at(foot + Vector3.UP * 0.45 * size, Vector3.ONE * size))
	else:
		_cast(Parts.cylinder(0.74, 0.9, 1.08, 8), Parts.at(foot + Vector3.UP * 0.53 * size, Vector3.ONE * size))


## Low round wall of stumps with openings to the south and north. The solid part is low, so that
## the camera looks over it.
func arena_wall(center: Vector3, radius: float, opening: float) -> void:
	var middle := radius + 0.9
	var count := int(TAU * middle / 2.05)
	for i in count:
		var angle := TAU * i / count
		var out := Vector3(sin(angle), 0, cos(angle))
		if absf(out.x) * middle < opening * 0.5 + 0.9:
			continue
		stump_visual(center + out * middle, 1.05 + 0.12 * sin(i * 2.1), "forest_stumpwall")
	var pieces := 36
	for i in pieces:
		var angle := TAU * (i + 0.5) / pieces
		var spot := Vector3(sin(angle), 0, cos(angle)) * middle
		if absf(spot.x) < opening * 0.5 + 0.6:
			continue
		var shape := BoxShape3D.new()
		shape.size = Vector3(TAU * middle / pieces + 0.5, 0.9, 1.6)
		_solid._add_shape(shape, center + spot + Vector3.UP * 0.45)
		(_solid._body.get_child(-1) as Node3D).rotation.y = angle
