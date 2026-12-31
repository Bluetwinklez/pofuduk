extends RefCounted
## Builds one section of the mushroom forest. Collision comes from level_parts.gd; the looks are
## merged into one mesh per section with at most two surfaces: matt (colours in the vertices) and
## glow (the same colours, unshaded, so they shine in the dusk without post-processing).
## In the Sculta models every material whose name begins with "glow" goes to the glow surface.

const Parts := preload("res://scripts/level_parts.gd")
const LandKit := preload("res://scripts/levels/land_kit.gd")
const WorldStyle := preload("res://scripts/levels/world_style.gd")

const FOREST_NEW := {"land": true, "stones": true, "spin": true, "platforms": true}

## Colours with MODEL_ALPHA are smooth: the scenery shader paints no rock on them.
const COLORS := {
	&"moss": Color("5e8a3c"),
	&"moss_deep": Color("356446"),
	&"moss_light": Color("84ae51"),
	&"moss_edge": Color("2c6b4a"),
	&"path": Color("b18b59"),
	&"soil": Color("5b4430"),
	&"soil_dark": Color("39291f"),
	&"stem": Color("ead9b4", Parts.MODEL_ALPHA),
	&"stem_low": Color("c9b083", Parts.MODEL_ALPHA),
	&"wood": Color("694939", Parts.MODEL_ALPHA),
	&"lamp": Color(1.0, 0.80, 0.40),
}
## Colours a cap can have (the material "cap" of the models).
const RED := Color("ca4737")
const ORANGE := Color("f2dfb7")
const VIOLET := Color("247568")
const BLUE := Color("348aab")
const SIDES := 14
## Points on the outline of an island.
const EDGE := 36
## Spots of a playable cap: point of the outline, share of the way out to it, radius in metres.
const CAP_SPOTS: Array[Vector3] = [
	Vector3(2, 0.64, 0.66), Vector3(6, 0.34, 0.40), Vector3(9, 0.68, 0.52), Vector3(13, 0.56, 0.72),
	Vector3(17, 0.72, 0.42), Vector3(20, 0.42, 0.56), Vector3(24, 0.66, 0.68), Vector3(28, 0.36, 0.44),
	Vector3(31, 0.69, 0.54), Vector3(34, 0.50, 0.38),
	Vector3(4, 0.72, 0.44), Vector3(11, 0.42, 0.50), Vector3(15, 0.74, 0.48), Vector3(22, 0.74, 0.40), Vector3(29, 0.60, 0.46),
]
const BARK := Color("694939")
const BARK_LOW := Color("39291f")
const BARK_LIGHT := Color("9d704c")
const WOOD_TOP := Color("c99b68")
const WOOD_RING := Color("865538")
## The solid top of a cap is a little smaller than its rounded rim.
const CAP_SOLID := 0.93
const MODEL_ALPHA_SMOOTH := 0.9725
const BARK_BANDS: Array[float] = [1.0, 1.2, 0.87, 1.11, 0.8, 1.06, 0.92]
const STEM_LENGTH := 16.0
## Colour of the haze far below, for the foot of long stems.
const MIST := Color("31645a")
## The rock below a forest island (LandKit).
const CLIFF := {
	"rounded_cliff": true, "soil_depth": 0.48, "depth": Vector2(1.90, 9.60), "cliff_overhang": 0.33,
	"cliff_wall": true, "cliff_shelf_depth": 3.8,
	"cliff_rock_width": Vector2(3.8, 6.4), "cliff_bulge": Vector2(0.30, 0.50),
}

static var reverse_spin := false
static var _glow: StandardMaterial3D
## "model|tint" -> {node name: [legacy matt, glow, baked matt]}, with null for absent meshes.
static var _nodes := {}
static var _whole := {}

## Route drawn as a sandy path on the moss of islands added after it is set (looks only).
var route: Array[PackedVector3Array] = []

var trail := PackedVector3Array()
var pools: Array[Vector3] = []
var dapples: Array[Vector3] = []
var trees: Array = []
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
	if _solid._body.get_child_count() == 0:
		_solid._body.free()
	var instance := MeshInstance3D.new()
	instance.name = "Looks"
	instance.mesh = join(_matt_pieces, _glow_pieces)
	_root.add_child(instance)
	instance.mesh = Parts.unseen_left_out(instance.mesh, [], -INF, true)
	Parts.use_shadow_proxy(_root, instance, _shadows, true)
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
			if node == root and not model_name.begins_with("hollow_"):
				continue
			var color := mat.albedo_color if mat else Color.WHITE
			if mat_name == "cap" and cap_color.a > 0.0:
				color = cap_color
			color.a = Parts.MODEL_ALPHA
			var flat := painted(one, color)
			if model_name.begins_with("hollow_"):
				flat = _smooth_paint(flat, mat_name.begins_with("bark"))
			(glow if mat_name.begins_with("glow") else matt).append([flat, &"", xform])
		var pair: Array = [null if matt.is_empty() else Parts.merge(matt), null if glow.is_empty() else Parts.merge(glow)]
		if not baked.is_empty():
			pair.append(Parts.merge(baked))
		if node != root or not (baked.is_empty() and glow.is_empty()):
			out[String(node.name)] = pair
	root.free()
	return out


## In the forest the shader paints rock on greyish browns down to alpha 0.975: a grid of lines
## over the big trunks. These stay below that (and above 0.97, where the wind would take them).
## Bark also gets a warmer brown and a few broad upright bands of tone.
static func _smooth_paint(mesh: ArrayMesh, bark: bool) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var tone := colors[i]
		if bark:
			tone = tone.lerp(Color("85552f"), 0.35) * bark_band(atan2(points[i].x, points[i].z))
		colors[i] = Color(tone, MODEL_ALPHA_SMOOTH)
	return Parts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


## Brightness of the upright band of a trunk that faces `angle`.
static func bark_band(angle: float) -> float:
	return BARK_BANDS[posmod(floori(angle / TAU * BARK_BANDS.size()), BARK_BANDS.size())]


## The matt part of a model with soft normals and shades, like Parts.model.
static func _softened(model_name: String, mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	Parts.paint_model(model_name, arrays[Mesh.ARRAY_VERTEX], colors)
	return Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], Parts.soft_normals(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 64.0), colors, arrays[Mesh.ARRAY_INDEX])


## A whole model: [matt mesh or null, glow mesh or null].
static func model_pair(model_name: String, cap_color := Color.TRANSPARENT) -> Array:
	if model_name == "forest_bounce" and ResourceLoader.exists("res://models/hollow_bounce.glb"):
		var bounce := model_pair("hollow_bounce")
		if bounce[0] != null:
			return bounce
	if model_name == "forest_cap":
		if cap_color == BLUE and FOREST_NEW["spin"]:
			if ResourceLoader.exists("res://models/hollow_spin.glb"):
				var spin := model_pair("hollow_spin")
				if spin[0] != null:
					return spin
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
	var base: ArrayMesh = null
	if not matt.is_empty():
		base = Parts.merge(matt)
		if not model_name.begins_with("hollow_"):
			base = _softened(model_name, base)
	if not baked.is_empty():
		if base != null:
			baked.push_front([base, &"", Transform3D.IDENTITY])
		base = baked[0][0] if baked.size() == 1 else Parts.merge(baked)
	if base != null and model_name.begins_with("forest_cap_") and model_name.ends_with("_wdf"):
		base = _tint_platform(base, model_name)
	if base != null and model_name == "hollow_bounce":
		base = _fit_dome(base)
	return [base, null if glow.is_empty() else Parts.merge(glow)]


## Keep the mechanism's scale. Fit the red dome and the raised cream spots to
## the three sloping bands of the existing bounce surface in local coordinates.
static func _fit_dome(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var point := points[i]
		if point.y < 0.08:
			continue
		var reach := Vector2(point.x, point.z).length()
		var height := 0.42
		if reach > 0.30:
			height = lerpf(0.4116, 0.336, clampf((reach - 0.30) / 0.36, 0, 1))
		if reach > 0.66:
			height = lerpf(0.336, 0.147, clampf((reach - 0.66) / 0.27, 0, 1))
		if reach > 0.93:
			height = lerpf(0.147, 0.0, clampf((reach - 0.93) / 0.02, 0, 1))
		point.y = minf(point.y, height + 0.024)
		points[i] = point
	return Parts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])


## Keep the authored bands and spots, including the caps grown by the boss.
static func _tint_platform(mesh: ArrayMesh, model_name: String) -> ArrayMesh:
	var tint := RED
	if model_name.contains("amber"):
		tint = ORANGE
	elif model_name.contains("violet"):
		tint = VIOLET
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var original := colors[i]
		var shade := tint
		if original.g > 0.88:
			shade = Color("fff1d0")
		elif original.g > 0.58 and original.b > 0.5:
			shade = COLORS[&"stem_low"]
		elif original.g < 0.29:
			shade = BARK
		elif original.g < 0.37:
			shade = tint.darkened(0.16)
		elif original.g > 0.53 or (original.g > 0.47 and original.b > 0.7):
			shade = tint.lightened(0.13)
		colors[i] = Color(shade, original.a)
	return Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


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
		var mesh: ArrayMesh = pair[0]
		if model_name == "forest_cap" and cap_color == BLUE and reverse_spin:
			mesh = _mirror_spin(mesh)
		matt.append([mesh, &"", xform])
	if pair[1]:
		glow.append([pair[1], &"", xform])


## Reflect the local arrow winding, keeping the cap scale and the body's rotation intact.
static func _mirror_spin(mesh: ArrayMesh) -> ArrayMesh:
	if not _whole.has("spin_cw"):
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in points.size():
			points[i].x = -points[i].x
			normals[i].x = -normals[i].x
		for i in range(0, order.size(), 3):
			var first := order[i]
			order[i] = order[i + 1]
			order[i + 1] = first
		_whole["spin_cw"] = Parts._colored_mesh(points, normals, arrays[Mesh.ARRAY_COLOR], order)
	return _whole["spin_cw"]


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
	if style == &"cap":
		_cap_island(top, edge, tint)
	else:
		_moss_island(top, edge)
	_cast(Parts.cylinder(0.95, 0.88, 1.9, SIDES), Parts.at(top + Vector3.DOWN * 1.25, Vector3(rx, 1, rz)))


## Sample the same horizontal plane as the convex hull, with extra rings near the path.
func _paint_floor(top: Vector3, rim: PackedVector2Array, cap_tint := Color.TRANSPARENT) -> PackedColorArray:
	var style: Dictionary = WorldStyle.ROWS["forest"].duplicate()
	var world_rim := PackedVector2Array()
	for corner in rim:
		world_rim.append(corner + Vector2(top.x, top.z))
	var line := PackedVector2Array()
	for point in trail:
		line.append(Vector2(point.x, point.z))
	var cap := cap_tint.a > 0.0
	if cap:
		style.ground = cap_tint.lerp(Color("638742"), 0.65)
		style.ground_shade = cap_tint.darkened(0.24)
		style.path = Color("c09c6c")
	if top.z == -38.0 and top.x == 33.0:
		style.ground = Color("356446")
		style.path = Color("886b48")
	if top.z == -150.0:
		style.ground = Color("7c8950")
		style.path = Color("ad8b5e")
	var count := rim.size()
	var rings := 10 if not cap else 8
	if top.z == -150.0:
		rings = 13
	var surface := LandKit.Facets.new()
	surface.points.append(top)
	surface.normals.append(Vector3.UP)
	surface.colors.append(Color.WHITE)
	for ring in range(1, rings + 1):
		for corner in rim:
			var point := top + Vector3(corner.x, 0, corner.y) * (float(ring) / rings)
			surface.points.append(point)
			surface.normals.append(Vector3.UP)
			surface.colors.append(Color.WHITE)
	for i in count:
		var next := (i + 1) % count
		surface.indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for ring in rings - 1:
			var inner := 1 + ring * count
			var outer := inner + count
			surface.indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	LandKit.paint_ground(surface, world_rim, line, style)
	var lip_tones := PackedColorArray()
	for i in surface.points.size():
		var point := surface.points[i]
		var flat := Vector2(point.x, point.z)
		var tone := surface.colors[i]
		var cover := 0.0
		for tree: Array in trees:
			var radius := float(tree[3]) * (6.0 if tree[4] == "a" else 4.5)
			var distance := flat.distance_to(Vector2(float(tree[0]), float(tree[1])))
			cover = maxf(cover, 1.0 - smoothstep(radius - 2.5, radius + 1.5, distance))
		tone = tone.lerp(Color("493b29"), 0.43 * cover)
		if top.z == -150.0:
			tone = tone.lerp(Color("c6b56a"), 0.25 * (1.0 - smoothstep(1.0, 10.0, flat.distance_to(Vector2(top.x, top.z)))))
		for pool in pools:
			if absf(pool.y - top.y) < 0.1:
				var distance := flat.distance_to(Vector2(pool.x, pool.z))
				tone = tone.lerp(Color("dfc47d"), 0.48 * (1.0 - smoothstep(0.3, 3.4, distance)))
		for spot: Vector3 in dapples:
			if absf(spot.y - top.y) < 0.1:
				tone = tone.lerp(Color("f0c96a"), 0.55 * (1.0 - smoothstep(0.4, 2.4, flat.distance_to(Vector2(spot.x, spot.z)))))
		if i >= surface.points.size() - count:
			tone = tone.lerp(cap_tint.darkened(0.14) if cap else style.lip, 0.54)
			lip_tones.append(tone)
		surface.colors[i] = tone
	_matt_pieces.append([surface.mesh(), &"", Transform3D.IDENTITY])
	return lip_tones


func _moss_island(top: Vector3, rim: PackedVector2Array) -> void:
	var palette: Dictionary = WorldStyle.ROWS["forest"]
	var lip_tones := _paint_floor(top, rim)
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
	# The rim already carries the painted dark edge, including the light pools.
	style.dark_lip = false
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
	_paint_floor(top, rim, tint)
	var panels := LandKit.Facets.new()
	_cap_spots(panels, top, rim)
	if not panels.points.is_empty():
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
		var tone := Color("9b754c").lerp(Color("c3a36c"), 0.5 + 0.5 * cos(i * 1.85))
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
	if not panels.points.is_empty():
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
			var color: Color = rings[k][2 if smooth_tones else 3]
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
			colors.append(Color(color.lerp(COLORS[&"moss_deep"], smoothstep(0.5, 0.95, normal.y) * 0.8), MODEL_ALPHA_SMOOTH))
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
	var bark := LandKit.Facets.new()
	var last := PackedVector3Array()
	for i in line.size():
		var tangent := (line[mini(i + 1, pieces)] - line[maxi(i - 1, 0)]).normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		var edge := side * (radius * 0.85)
		var surface := line[i] + Vector3.UP * 0.025
		var ring := PackedVector3Array([surface - edge, surface + edge,
			surface + edge * 1.18 + Vector3.DOWN * 0.44, surface + edge * 0.54 + Vector3.DOWN * 0.96,
			surface - edge * 0.66 + Vector3.DOWN * 1.03, surface - edge * 1.14 + Vector3.DOWN * 0.44])
		if i > 0:
			for k in ring.size():
				var next := (k + 1) % ring.size()
				var shade := WOOD_TOP if k == 0 else (BARK if k in [1, 5] else BARK_LOW)
				bark.triangle(last[k], ring[k], last[next], shade, shade, shade)
				bark.triangle(last[next], ring[k], ring[next], shade, shade, shade)
		last = ring
	var look := bark.mesh()
	_matt_pieces.append([look, &"", Transform3D.IDENTITY])
	_cast(look, Transform3D.IDENTITY)
	for i in pieces:
		var way := line[i + 1] - line[i]
		var shape := BoxShape3D.new()
		shape.size = Vector3(radius * 1.45, 0.6, way.length() + 0.1)
		_solid._add_shape(shape, (line[i] + line[i + 1]) * 0.5 + Vector3.DOWN * 0.3)
		(_solid._body.get_child(-1) as Node3D).basis = Basis.looking_at(way.normalized())


## The original pillars remain solid. Only the open span and upper branches obstruct the camera.
func root_arch(foot: Vector3, wide: float, high: float, thick := 0.55) -> void:
	var pair := model_pair("hollow_arch")
	if pair[0] == null:
		for side: float in [-1.0, 1.0]:
			shaft(foot + Vector3(side * (wide + 0.1), 0, 0.1), thick * 1.1, high * 0.4)
	if pair[0] != null:
		# The drawn legs curve inward: spread them so that at head height they stay over the solid
		# pillars, else they hang over the animal and pull the camera down onto it.
		var frame := Parts.at(foot, Vector3((wide + 0.55) / 4.36, 1.41, 0.92))
		var mesh: ArrayMesh = pair[0]
		_matt_pieces.append([mesh, &"", frame])
		_solid_legs(mesh, frame, foot.y + high * 0.4 + 0.25)
		Parts.camera_mesh(_root, mesh, frame, foot.y + high * 0.4 + 0.25)
		_cast(Parts.cylinder(0.45, 0.57, 4.0, 6), Parts.at(foot + Vector3(-wide, 2, 0)))
		_cast(Parts.cylinder(0.45, 0.57, 4.0, 6), Parts.at(foot + Vector3(wide, 2, 0)))
		return
	for side: float in [-1.0, 1.0]:
		var line := bend([foot + Vector3(side * (wide + 0.5), -0.6, 0.3), foot + Vector3(side * wide, 4.0, 0), foot + Vector3(side * wide * 0.55, 7.8, -0.2), foot + Vector3(-side * wide * 0.25, 9.1, 0.15 * side)] as Array[Vector3], 9)
		var sizes := PackedFloat32Array()
		for i in line.size():
			sizes.append(lerpf(thick * 1.25, thick * 0.3, i / float(line.size() - 1)))
		var look := tube(line, sizes, 6, COLORS[&"wood"], true)
		_matt_pieces.append([look, &"", Transform3D.IDENTITY])
		Parts.camera_mesh(_root, look, Transform3D.IDENTITY, foot.y + high * 0.4 + 0.25)
		_cast(look, Transform3D.IDENTITY)


## The legs of an arch, solid as they are drawn up to the height where the camera takes over.
func _solid_legs(mesh: ArrayMesh, frame: Transform3D, top: float) -> void:
	var faces := mesh.get_faces()
	var low := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var corners := [frame * faces[i], frame * faces[i + 1], frame * faces[i + 2]]
		if minf(corners[0].y, minf(corners[1].y, corners[2].y)) < top:
			low.append_array(PackedVector3Array(corners))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(low)
	_solid._add_shape(shape, Vector3.ZERO)


## Fallen tree trunk to climb on: both ends of its axis.
func log_trunk(from: Vector3, to: Vector3, radius: float) -> void:
	var way := to - from
	var turn := Basis.looking_at(way.normalized())
	var pair := model_pair("hollow_log")
	var center := (from + to) * 0.5
	var drawn := PackedVector3Array()
	if pair[0] != null:
		var mesh: ArrayMesh = pair[0]
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var point := points[i]
			# Widen the upper stave to the solid's walkable width and press down the moss.
			var flat := smoothstep(1.0, 1.4, point.y)
			point.z *= lerpf(1.0, 2.1, flat)
			if point.y >= 1.4 and absf(point.z) > 0.4:
				point.z = signf(point.z) * maxf(0.76, absf(point.z))
			point.y = minf(1.0, point.y / 1.4)
			points[i] = point
		var shell := Parts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])
		var frame := Parts.at(center - Vector3.UP * radius, Vector3(way.length() / 5.0, radius * 2.0 - 0.03, radius), Vector3(0, atan2(-way.z, way.x), 0))
		_matt_pieces.append([shell, &"", frame])
		drawn = frame * shell.get_faces()
	else:
		var look := tube(PackedVector3Array([from, to]), PackedFloat32Array([radius, radius]), 12, COLORS[&"wood"])
		_matt_pieces.append([look, &"", Transform3D.IDENTITY])
	_cast(Parts.cylinder(radius, radius, way.length(), 8), Transform3D(turn * Basis(Vector3.RIGHT, PI / 2), center))
	# The hollow ends are round: the collision is the drawing itself.
	if not drawn.is_empty():
		var hollow := ConcavePolygonShape3D.new()
		hollow.backface_collision = true
		hollow.set_faces(drawn)
		_solid._add_shape(hollow, Vector3.ZERO)
		return
	var shape := BoxShape3D.new()
	shape.size = Vector3(radius * 1.5, radius * 2.0 - 0.06, way.length())
	_solid._add_shape(shape, (from + to) * 0.5)
	(_solid._body.get_child(-1) as Node3D).basis = turn


## Shelf mushroom on the side of a big stem.
func shelf(top: Vector3, radius: float, tint: Color) -> void:
	_solid.solid_prism(top, radius * 0.95, radius * 0.95, 0.6)
	if FOREST_NEW["platforms"]:
		prop("forest_cap", Parts.at(top, Vector3(radius * (0.95 / 0.93), 0.6 / 0.324, radius * (0.95 / 0.93))), tint)
	else:
		_matt_pieces.append([turned([[0.0, 0.0, tint], [0.0, radius * 0.8, tint.lightened(0.12)], [-0.16, radius, tint], [-0.42, radius * 1.02, tint.darkened(0.12)], [-0.6, radius * 0.9, COLORS[&"stem_low"]], [-1.3, 0.2, COLORS[&"stem"]]], 11), &"", Parts.at(top)])
	_cast(Parts.cylinder(radius, radius * 0.9, 0.5, 9), Parts.at(top + Vector3.DOWN * 0.3))


## Round water with glowing leaves on it, flat enough to walk through.
func pond(center: Vector3, rx: float, rz: float) -> void:
	_look(Parts.cylinder(1.0, 1.0, 0.06, 18), &"soil_dark", Parts.at(center + Vector3.UP * 0.01, Vector3(rx + 0.3, 1, rz + 0.3)))
	_matt_pieces.append([painted(Parts.cylinder(1.0, 1.0, 0.06, 18), Color("2f8f86")), &"", Parts.at(center + Vector3.UP * 0.03, Vector3(rx, 1, rz))])
	for i in 6:
		var angle := i * 2.4
		_glow_pieces.append([painted(Parts.cylinder(0.3, 0.34, 0.05, 7), [Color(0.55, 1.0, 0.90), Color("7cf5d0")][i % 2]), &"", Parts.at(center + Vector3(sin(angle) * rx, 0.08 / 1.0, cos(angle) * rz) * Vector3(0.45 + 0.07 * i, 1, 0.45 + 0.07 * i))])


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
	var ramp := LandKit.Facets.new()
	for i in 4:
		var a := front + Vector3(0, size.y * i / 4.0, run * (1.0 - i / 4.0))
		var b := front + Vector3(0, size.y * (i + 1) / 4.0, run * (1.0 - (i + 1) / 4.0))
		var side := Vector3.RIGHT * size.x * 0.35
		var tone := BARK_LIGHT if i % 2 else WOOD_TOP
		ramp.triangle(a - side, b - side, a + side, tone, tone, tone)
		ramp.triangle(b - side, b + side, a + side, tone, tone, tone)
	_matt_pieces.append([ramp.mesh(), &"", Transform3D.IDENTITY])


## Giant mushroom to walk on. `top` is the centre of its flat top.
func cap(top: Vector3, radius: float, color: Color) -> void:
	_solid.solid_prism(top, radius * CAP_SOLID, radius * CAP_SOLID, 0.9)
	prop("forest_cap", Parts.at(top, cap_scale(radius), Vector3(0, top.x + top.z, 0)), color)
	var thick := cap_scale(radius).y * 0.16
	_cast(Parts.cylinder(radius * 0.92, radius * 0.85, thick, 12), Parts.at(top + Vector3.DOWN * (0.05 + thick * 0.5)))
	var trunk := clampf(radius * 0.22, 0.45, 1.2)
	_cast(Parts.cylinder(trunk * 0.95, trunk, 5.6, 6), Parts.at(top + Vector3.DOWN * 3.6))
	stem(top + Vector3.DOWN * 0.8, clampf(radius * 0.22, 0.45, 1.2), top.y - floor_height(top.x, top.z))


static func cap_scale(radius: float) -> Vector3:
	return Vector3(radius, clampf(radius * 0.75, 1.7, 4.0), radius)


## Long stem that fades into the depth.
func stem(top: Vector3, radius: float, length := STEM_LENGTH) -> void:
	for piece in stem_pieces(top, radius, length):
		_matt_pieces.append(piece)


static func stem_pieces(top: Vector3, radius: float, length := STEM_LENGTH) -> Array[Array]:
	if length > 0.0:
		var line := PackedVector3Array([
			top, top + Vector3(radius * 0.48, -length * 0.17, 0),
			top + Vector3(radius * 1.24, -length * 0.57, radius * 0.37),
			top + Vector3(-radius * 0.15, -length, radius * 0.71),
		])
		var sizes := PackedFloat32Array([radius, radius * 0.85, radius * 1.08, radius * 1.65])
		var skin := tube(line, sizes, 8, Color("ead9b4"))
		if length >= 9.0:
			skin = _misted(skin, top.y - length, length * 0.55)
		return [[skin, &"", Transform3D.IDENTITY]]
	return []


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


# --- Undergrowth --------------------------------------------------------------------------------

const SHROOM_CREAM := Color("f6e7c8")
## Caps of the small mushrooms: red, gold, cream, teal.
const SHROOM_CAPS: Array[Color] = [Color("d8432f"), Color("e6a93c"), Color("f0d9a8"), Color("2f8f86")]


## A small mushroom of about 50 triangles; `height` stays below 1 m, so it needs no collision.
static func shroom(matt: Array[Array], foot: Vector3, height: float, kind: int, turn: float) -> void:
	var tint: Color = SHROOM_CAPS[kind]
	# 0 and 3 are round, 1 is a tall bell, 2 a flat plate.
	var wide := height * ([0.50, 0.36, 0.58, 0.48][kind] as float)
	var brim: float = [0.58, 0.45, 0.72, 0.60][kind]
	var mesh := turned([
		[height, 0.0, tint.lightened(0.12)], [height * lerpf(brim, 1.0, 0.72), wide * 0.66, tint.lightened(0.06)],
		[height * brim, wide, tint.darkened(0.06)], [height * (brim + 0.03), wide * 0.26, SHROOM_CREAM.darkened(0.2)],
		[0.0, wide * 0.36, SHROOM_CREAM],
	], 7)
	var place := Parts.at(foot, Vector3.ONE, Vector3(0.09 * sin(turn * 2.0), turn, 0.09 * cos(turn * 3.0)))
	matt.append([mesh, &"", place])
	if kind != 0:
		return
	var spots := LandKit.Facets.new()
	var cream := Color(SHROOM_CREAM, Parts.MODEL_ALPHA)
	for k in 3:
		var angle := TAU * k / 3.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var side := out.cross(Vector3.UP) * wide * 0.14
		var high := Vector3.UP * (height * lerpf(brim, 1.0, 0.72) + 0.012) + out * wide * 0.66
		var low := Vector3.UP * (height * lerpf(brim, 1.0, 0.30) + 0.02) + out * wide * 0.88
		var mid := (high + low) * 0.5 + out * 0.012
		spots.triangle(high, mid + side, mid - side, cream, cream, cream)
		spots.triangle(mid - side, mid + side, low, cream, cream, cream)
	matt.append([spots.mesh(), &"", place])


## A rosette of pointed leaves, seen from both sides.
static func frond(matt: Array[Array], foot: Vector3, size: float, turn: float) -> void:
	var leaves := LandKit.Facets.new()
	for k in 7:
		var angle := turn + TAU * k / 7.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var side := out.cross(Vector3.UP) * size * 0.14
		var tip := foot + out * size + Vector3.UP * size * (0.42 + 0.18 * (k % 3))
		var mid := foot.lerp(tip, 0.5) + Vector3.UP * size * 0.28
		var tone := Color(Color("2f6b45").lerp(Color("7fae4a"), (k % 3) / 2.0), Parts.MODEL_ALPHA)
		for face: PackedVector3Array in [PackedVector3Array([foot, mid + side, mid - side]), PackedVector3Array([mid - side, mid + side, tip])]:
			leaves.triangle(face[0], face[1], face[2], tone, tone, tone)
			leaves.triangle(face[0], face[2], face[1], tone, tone, tone)
	matt.append([leaves.mesh(), &"", Transform3D.IDENTITY])


# --- Decoration ---------------------------------------------------------------------------------

## Tall mushroom that stands in for a tree, about 4 m at size 1.
func tall(foot: Vector3, size: float, color: Color) -> void:
	_solid.solid_box(foot + Vector3.UP * 1.25 * size, Vector3(0.5, 2.5, 0.5) * size)
	var pair := model_pair("hollow_bell_a" if color == RED else "hollow_bell_b")
	var angle := foot.x * 1.7 + foot.z
	var frame := Parts.at(foot, Vector3(0.69, 0.76, 0.69) * size, Vector3(0, angle, 0))
	if pair[0] != null:
		var mesh: ArrayMesh = pair[0]
		_matt_pieces.append([mesh, &"", frame])
		Parts.camera_mesh(_root, mesh, frame, foot.y + 2.5 * size + 0.12)
	else:
		var fallback := turned([[4.1, 0.0, color], [3.9, 0.5, color], [2.8, 0.94, color],
			[2.7, 0.78, BARK_LIGHT], [2.8, 0.27, COLORS[&"stem"]], [0.0, 0.33, COLORS[&"stem_low"]]], 10)
		_matt_pieces.append([fallback, &"", Parts.at(foot, Vector3.ONE * size)])
		Parts.camera_mesh(_root, fallback, Parts.at(foot, Vector3.ONE * size), foot.y + 2.5 * size + 0.12)
	_cast(Parts.cylinder(0.17, 0.19, 2.6, 5), Parts.at(foot + Vector3.UP * 1.3 * size, Vector3.ONE * size))
	_cast(Parts.cylinder(0.4, 1.0, 1.1, 8), Parts.at(foot + Vector3.UP * 3.05 * size, Vector3.ONE * size))


## A shelf cluster grows against the short trunk. Its cut top follows the old prism.
func twin(foot: Vector3, size: float, color: Color) -> void:
	_solid.solid_prism(foot + Vector3.UP * 1.5 * size, 0.55 * size, 0.55 * size, 1.5 * size)
	var place := Parts.at(foot, Vector3.ONE * size, Vector3(0, foot.x + foot.z * 2.0, 0))
	var crown := turned([[1.5, 0.0, color], [1.5, 0.56, color], [1.41, 0.61, BARK_LIGHT],
		[1.23, 0.5, BARK], [0.24, 0.51, BARK], [0.0, 0.61, BARK_LOW]], 14)
	_matt_pieces.append([crown, &"", place])
	prop("hollow_shelf", place.translated_local(Vector3(0, 0, 0.46)).scaled_local(Vector3(0.58, 0.56, 0.68)))
	_cast(Parts.cylinder(0.5, 0.53, 1.48, 7), place.translated_local(Vector3.UP * 0.74))


func stump(foot: Vector3, size := 1.0) -> void:
	_solid.solid_prism(foot + Vector3.UP * 1.1 * size, 0.8 * size, 0.8 * size, 1.1 * size)
	var pair := model_pair("hollow_stump")
	if pair[0] != null:
		var mesh: ArrayMesh = pair[0]
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i].y = minf(points[i].y, 1.1)
		var top := Parts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])
		_matt_pieces.append([top, &"", Parts.at(foot, Vector3.ONE * size, Vector3(0, foot.z, 0))])
	else:
		prop("forest_stump_wdf", Parts.at(foot, Vector3.ONE * size))
	_cast(Parts.cylinder(0.74, 0.8, 1.06, 8), Parts.at(foot + Vector3.UP * 0.53 * size, Vector3.ONE * size))


## Low round wall of stumps with openings to the south and north. The solid part is low, so that
## the camera looks over it.
func arena_wall(center: Vector3, radius: float, opening: float) -> void:
	var middle := radius + 0.9
	var pieces := 36
	for i in pieces:
		var angle := TAU * (i + 0.5) / pieces
		var spot := Vector3(sin(angle), 0, cos(angle)) * middle
		if absf(spot.x) < opening * 0.5 + 0.6:
			continue
		var shape := BoxShape3D.new()
		# Beside an opening the drawn stumps end sooner than a whole piece.
		var ending := absf(spot.x) < opening * 0.5 + 1.2
		shape.size = Vector3(1.4 if ending else TAU * middle / pieces + 0.1, 0.9, 1.1)
		_solid._add_shape(shape, center + spot + Vector3.UP * 0.45)
		(_solid._body.get_child(-1) as Node3D).rotation.y = angle
		var scale := Vector3(1.42, 0.88, 1.0)
		var frame := Parts.at(center + spot, scale, Vector3(0, angle, 0))
		prop("forest_wall_wdf", frame)
		_cast(Parts.cylinder(0.7, 0.74, 0.85, 7), frame.translated_local(Vector3.UP * 0.43))
