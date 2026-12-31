extends RefCounted
## Helpers that build the static world. One instance = one section of the level: everything added
## to it is merged into one mesh per colour, and all solid shapes go on one StaticBody3D.
## Looks (*_visual functions) and collision (solid_* functions) are separate, so the graphics can
## be replaced without touching the layout.

const COLORS := {
	&"grass": Color(0.45, 0.78, 0.33),
	&"grass_dark": Color(0.33, 0.66, 0.29),
	&"dirt": Color(0.66, 0.47, 0.31),
	&"stone": Color(0.62, 0.62, 0.67),
	&"stone_dark": Color(0.46, 0.46, 0.53),
	&"wood": Color(0.74, 0.52, 0.31),
	&"wood_dark": Color(0.50, 0.33, 0.20),
	&"leaf": Color(0.30, 0.62, 0.32),
	&"gold": Color(1.0, 0.78, 0.18),
	&"red": Color(0.93, 0.32, 0.30),
	&"white": Color(0.97, 0.97, 0.95),
	&"dark": Color(0.16, 0.15, 0.20),
	&"purple": Color(0.52, 0.36, 0.75),
	&"teal": Color(0.20, 0.68, 0.70),
	&"thorn": Color(0.55, 0.20, 0.38),
}
const SIDES := 14
const CAMERA_OBSTACLE_LAYER := 1 << 5
const CAMERA_OBSTACLE_GROUP := &"camera_obstacles"
## The two versions of the shared scenery material; scripts/look.gd picks one and its colours.
const WORLD_SHADER := preload("res://shaders/world_grass.gdshader")
const PLAIN_SHADER := preload("res://shaders/world_plain.gdshader")
## Vertex alpha of Sculta models: tells the shader to leave their colours without ground detail.
const MODEL_ALPHA := 0.98
## Plants that bend in the wind: how far their top goes (1 = about 14 cm). It is kept in the vertex
## alpha, from 0.97 (still) down to 0.5, for the plants of GRASS from 0.48 (still) down to 0.01;
## see shaders/world_grass.gdshader.
const SWAY := {
	"grass_tuft": 0.45, "flower": 0.45, "bush": 0.35, "leaf_puff": 0.35, "tree_round": 0.8, "tree_fruit": 0.8,
	"tree_pine": 0.7, "forest_fern": 0.6, "desert_palm": 1.0, "desert_tuft": 0.45,
	"lantern_blossom": 0.6, "lantern_pine": 0.5, "lantern_bell": 0.4,
	"forest_tall": 0.4, "forest_twin": 0.2,
}
## Ground plants with lighter tips, patchy greens and wind in waves.
const GRASS: Array[String] = ["grass_tuft", "desert_tuft", "forest_fern"]
## Models with these beginnings are round things: their facets are shaded as one soft surface.
const ROUND: Array[String] = ["tree_", "bush", "leaf_puff", "rock_", "pebble", "log", "mushroom", "cloud", "forest_", "grass_tuft", "desert_rock", "desert_palm", "desert_cactus", "sky_", "nest", "egg"]

static var _materials := {}
## Loaded Sculta models by name: one vertex-coloured surface each, null when missing.
static var _models := {}

## Route drawn as a sandy path on the grass of islands added after it is set (looks only).
var route: Array[PackedVector3Array] = []

var _root: Node3D
var _body: StaticBody3D
var _pieces: Array[Array] = []
## Simple stand-ins that cast the section's shadows instead of the detailed mesh.
var _shadows: Array[Array] = []


## An invisible obstacle for the play camera. Share one body per scenery section.
static func camera_box(parent: Node3D, center: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = center
	node.rotation.y = yaw
	_camera_body(parent).add_child(node)


## The same in the form of the drawn model, for arches: stone overhead with an opening below it.
## Only what reaches higher than `above` (world height) counts: below it the solid sides already
## hold the camera, and an animal standing against them would have it pulled onto its back.
static func camera_mesh(parent: Node3D, mesh: Mesh, xform: Transform3D, above := -INF) -> void:
	var drawn := mesh.get_faces()
	var faces := PackedVector3Array()
	for i in range(0, drawn.size(), 3):
		var a := xform * drawn[i]
		var b := xform * drawn[i + 1]
		var c := xform * drawn[i + 2]
		if maxf(a.y, maxf(b.y, c.y)) > above:
			faces.append_array(PackedVector3Array([a, b, c]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var node := CollisionShape3D.new()
	node.shape = shape
	_camera_body(parent).add_child(node)


static func _camera_body(parent: Node3D) -> StaticBody3D:
	var body := parent.get_node_or_null(^"CameraObstacles") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "CameraObstacles"
		body.collision_layer = CAMERA_OBSTACLE_LAYER
		body.collision_mask = 0
		body.add_to_group(CAMERA_OBSTACLE_GROUP)
		parent.add_child(body)
	return body


func _init(parent: Node3D, section_name: String) -> void:
	_root = Node3D.new()
	_root.name = section_name
	parent.add_child(_root)
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_body.collision_layer = Game.WORLD
	_body.collision_mask = 0
	_root.add_child(_body)


## Call once when everything is added: creates the merged mesh.
func finish() -> void:
	var instance := MeshInstance3D.new()
	instance.name = "Looks"
	instance.mesh = merge(_pieces)
	_root.add_child(instance)
	use_shadow_proxy(_root, instance, _shadows, true)
	_pieces.clear()
	_shadows.clear()


## The detailed mesh casts no shadow; an unseen mesh of a few simple solids does it instead. The
## shadow pass then draws a fraction of the triangles, in one draw call.
## `still`: the section never turns, so faces turned away from the sun can be left out.
static func use_shadow_proxy(root: Node3D, looks: MeshInstance3D, pieces: Array[Array], still := false) -> void:
	looks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if pieces.is_empty():
		return
	var proxy := MeshInstance3D.new()
	proxy.name = "Shadows"
	proxy.mesh = merge(pieces)
	if still:
		proxy.mesh = _sunlit(proxy.mesh, root.get_parent())
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	root.add_child(proxy)


## The shadow pass culls the faces that look away from the sun. Leaving them out of the mesh gives
## the same shadow and fewer triangles. Without a sun in the level the mesh stays whole.
static func _sunlit(mesh: ArrayMesh, level: Node) -> ArrayMesh:
	var suns := level.find_children("*", "DirectionalLight3D", false, false) if level != null else []
	if suns.size() != 1 or mesh == null:
		return mesh
	var to_sun: Vector3 = (suns[0] as DirectionalLight3D).basis.z
	var lit := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var normal := (a - points[indices[i + 2]]).cross(a - points[indices[i + 1]])
			# A little past edge-on is kept, so that rounding never opens a shadow.
			if normal.dot(to_sun) > -0.02 * normal.length():
				kept.append_array(indices.slice(i, i + 3))
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		lit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		lit.surface_set_material(lit.get_surface_count() - 1, mesh.surface_get_material(surface))
	return lit


## Neighbouring sections share one shadow mesh, which saves a draw call in the shadow pass for each
## of the others. `groups` are lists of section names; the sections stand at the origin of the level.
static func share_shadows(level: Node3D, groups: Array) -> void:
	for names: Array in groups:
		var pieces: Array[Array] = []
		var first: MeshInstance3D = null
		for section_name: String in names:
			var proxy := level.get_node_or_null(section_name + "/Shadows") as MeshInstance3D
			if proxy == null:
				continue
			pieces.append([proxy.mesh, &"", Transform3D.IDENTITY])
			if first == null:
				first = proxy
			else:
				proxy.free()
		if pieces.size() > 1:
			first.mesh = merge(pieces)


func _cast(mesh: Mesh, xform: Transform3D) -> void:
	_shadows.append([mesh, &"", xform])


## The same picture with fewer triangles (room guests and dressed animals need the margin): leaves
## out those with two corners in one place (tips of cones, poles of balls), those wholly under
## `sea_bed`, and the bottoms of things that stand on flat land (`grounds`: [rim, height]), which
## face into the ground. With `sunk` also every bottom that has a top side of the same mesh just
## above it.
static func unseen_left_out(mesh: ArrayMesh, grounds: Array[Array] = [], sea_bed := -INF, sunk := false) -> ArrayMesh:
	var tops := _level_tops(mesh) if sunk else {}
	var slim := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var b := points[indices[i + 1]]
			var c := points[indices[i + 2]]
			if a == b or b == c or c == a or maxf(a.y, maxf(b.y, c.y)) < sea_bed:
				continue
			var normal := (a - c).cross(a - b)
			if normal.y < -0.99 * normal.length() and (_on_land((a + b + c) / 3.0, grounds) or (sunk and _under_top(a, b, c, tops))):
				continue
			kept.append_array(indices.slice(i, i + 3))
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		slim.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		slim.surface_set_material(slim.get_surface_count() - 1, mesh.surface_get_material(surface))
	return slim


## The level triangles that face up, by squares of TOP_CELL metres of the ground.
const TOP_CELL := 2.0


static func _level_tops(mesh: ArrayMesh) -> Dictionary:
	var out := {}
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var b := points[indices[i + 1]]
			var c := points[indices[i + 2]]
			var normal := (a - c).cross(a - b)
			if normal.y <= 0.99 * normal.length():
				continue
			for x in range(floori(minf(a.x, minf(b.x, c.x)) / TOP_CELL), floori(maxf(a.x, maxf(b.x, c.x)) / TOP_CELL) + 1):
				for z in range(floori(minf(a.z, minf(b.z, c.z)) / TOP_CELL), floori(maxf(a.z, maxf(b.z, c.z)) / TOP_CELL) + 1):
					var key := Vector2i(x, z)
					if not out.has(key):
						out[key] = []
					out[key].append(PackedVector3Array([a, b, c]))
	return out


## Whether all three corners lie under top sides no more than a little above them.
static func _under_top(a: Vector3, b: Vector3, c: Vector3, tops: Dictionary) -> bool:
	var middle := (a + b + c) / 3.0
	for corner: Vector3 in [a, b, c, middle]:
		# A hair inward, so that a corner on the seam of two ground triangles counts.
		var spot := corner.lerp(middle, 0.02)
		var flat := Vector2(spot.x, spot.z)
		var covered := false
		for top: PackedVector3Array in tops.get(Vector2i(floori(spot.x / TOP_CELL), floori(spot.z / TOP_CELL)), []):
			if top[0].y >= corner.y + 0.005 and top[0].y <= corner.y + 0.3 and Geometry2D.point_is_inside_triangle(flat,
					Vector2(top[0].x, top[0].z), Vector2(top[1].x, top[1].z), Vector2(top[2].x, top[2].z)):
				covered = true
				break
		if not covered:
			return false
	return true


static func _on_land(spot: Vector3, grounds: Array[Array]) -> bool:
	for ground: Array in grounds:
		var height: float = ground[1]
		if spot.y <= height + 0.03 and spot.y >= height - 0.4 \
				and Geometry2D.is_point_in_polygon(Vector2(spot.x, spot.z), ground[0]):
			return true
	return false


# --- Shared resources ---------------------------------------------------------------------------

static func material(key: StringName) -> StandardMaterial3D:
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COLORS[key]
		mat.roughness = 0.9
		_materials[key] = mat
	return _materials[key]


## Merges [mesh, colour key, Transform3D] pieces into one mesh with a single vertex-coloured
## surface, so a whole merged object is one draw call. The key &"" keeps the mesh's own colours.
static func merge(pieces: Array[Array]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for piece in pieces:
		var source: Mesh = piece[0]
		var key: StringName = piece[1]
		var xform: Transform3D = piece[2]
		var turn := Transform3D(xform.basis.inverse().transposed(), Vector3.ZERO)
		for surface in source.get_surface_count():
			var arrays := source.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var first := verts.size()
			verts.append_array(xform * points)
			var turned: PackedVector3Array = turn * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			for i in turned.size():
				turned[i] = turned[i].normalized()
			normals.append_array(turned)
			if key == &"" and arrays[Mesh.ARRAY_COLOR] != null:
				colors.append_array(arrays[Mesh.ARRAY_COLOR])
			else:
				var fill := PackedColorArray()
				fill.resize(points.size())
				fill.fill(COLORS.get(key, Color.WHITE))
				colors.append_array(fill)
			var order := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				order = arrays[Mesh.ARRAY_INDEX]
			if order.is_empty():
				order.resize(points.size())
				for i in points.size():
					order[i] = i
			var at_index := indices.size()
			indices.resize(at_index + order.size())
			for i in order.size():
				indices[at_index + i] = order[i] + first
	return _colored_mesh(verts, normals, colors, indices)


static func _colored_mesh(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, vertex_material())
	return mesh


## The one material shared by everything that carries its colours in the vertices. Plain colours
## until scripts/look.gd gives it the paint of a place.
static func vertex_material() -> ShaderMaterial:
	if not _materials.has(&"vertex"):
		var mat := ShaderMaterial.new()
		mat.shader = WORLD_SHADER
		_materials[&"vertex"] = mat
		Game.settings_changed.connect(_still_wind)
		_still_wind()
	return _materials[&"vertex"]


## "Reduce motion" stills the plants. The plain shader of the lowest quality has no wind at all.
static func _still_wind() -> void:
	var calm := bool(Game.setting("reduce_motion"))
	(_materials[&"vertex"] as ShaderMaterial).set_shader_parameter("wind_amount", 0.0 if calm else 1.0)


## A Sculta model from models/<model_name>.glb as one mesh, its material colours baked into the
## vertices. Null when it cannot be loaded; callers then draw the primitive version.
static func model(model_name: String) -> ArrayMesh:
	if not _models.has(model_name):
		_models[model_name] = _load_model("res://models/%s.glb" % model_name)
	return _models[model_name]


static func _load_model(path: String) -> ArrayMesh:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	return _model_from_scene(scene, path.get_file().get_basename())


static func _has_vertex_colors(arrays: Array, model_name: String, material: BaseMaterial3D) -> bool:
	# The existing boss pod ships with an older palette that the scenery loaders paint over.
	# A replacement with the new baked material is handled like any other coloured surface.
	if model_name == "forest_pod" and material != null and material.resource_name == "vertex":
		return false
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	return not colors.is_empty()


## The model tool writes COLOR_0 in linear light, as glTF asks, and the importer passes it on
## unchanged; the scenery shader takes sRGB. Alpha is motion data and stays.
static func _srgb_arrays(arrays: Array, material: BaseMaterial3D) -> Array:
	if material == null or material.resource_name != "vertex_colour":
		return arrays
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR].duplicate()
	for i in colors.size():
		var srgb := colors[i].linear_to_srgb()
		srgb.a = colors[i].a
		colors[i] = srgb
	var out := arrays.duplicate()
	out[Mesh.ARRAY_COLOR] = colors
	return out


static func _model_from_scene(scene: PackedScene, model_name: String) -> ArrayMesh:
	var root := scene.instantiate()
	if root == null:
		return null
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var baked: Array[Array] = []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for node in nodes:
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var xform := instance.transform
		var above := instance.get_parent()
		while above is Node3D:
			xform = (above as Node3D).transform * xform
			above = above.get_parent()
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var mat := instance.mesh.surface_get_material(surface) as BaseMaterial3D
			var one := ArrayMesh.new()
			var coloured := _has_vertex_colors(arrays, model_name, mat)
			one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _srgb_arrays(arrays, mat) if coloured else arrays)
			if coloured:
				baked.append([one, &"", xform])
				continue
			var part := merge([[one, &"", xform]]).surface_get_arrays(0)
			var first := verts.size()
			verts.append_array(part[Mesh.ARRAY_VERTEX])
			normals.append_array(part[Mesh.ARRAY_NORMAL])
			var fill := PackedColorArray()
			fill.resize((part[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			fill.fill(Color(mat.albedo_color if mat else Color.WHITE, MODEL_ALPHA))
			colors.append_array(fill)
			for index: int in part[Mesh.ARRAY_INDEX]:
				indices.append(index + first)
	root.free()
	if verts.is_empty():
		return null if baked.is_empty() else merge(baked)
	if model_name != "coin":  # it has a shader of its own
		normals = soft_normals(verts, normals, indices, 64.0 if is_round(model_name) else 40.0)
		paint_model(model_name, verts, colors)
	var legacy := _colored_mesh(verts, normals, colors, indices)
	if baked.is_empty():
		return legacy
	baked.push_front([legacy, &"", Transform3D.IDENTITY])
	return merge(baked)


static func is_round(model_name: String) -> bool:
	return ROUND.any(func(start: String) -> bool: return model_name.begins_with(start))


## Normals averaged over the triangles that meet in a point, as far as they lie within `limit`
## degrees of each other: round things become smooth, real edges stay.
static func soft_normals(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, limit: float) -> PackedVector3Array:
	var weights := PackedFloat32Array()
	weights.resize(verts.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var area := (verts[b] - verts[a]).cross(verts[c] - verts[a]).length()
		weights[a] += area
		weights[b] += area
		weights[c] += area
	# Points in the same place, as chains: the last one of each place and the one before each.
	var last := {}
	var before := PackedInt32Array()
	before.resize(verts.size())
	for i in verts.size():
		var key := Vector3i((verts[i] * 2000.0).round())
		before[i] = last.get(key, -1)
		last[key] = i
	var out := normals.duplicate()
	var near := cos(deg_to_rad(limit))
	for end: int in last.values():
		if before[end] < 0:
			continue
		var i := end
		while i >= 0:
			var own := normals[i]
			var sum := Vector3.ZERO
			var k := end
			while k >= 0:
				if own.dot(normals[k]) > near:
					sum += normals[k] * weights[k]
				k = before[k]
			if sum.length_squared() > 0.0:
				out[i] = sum.normalized()
			i = before[i]
	return out


## Darker and cooler at the foot, lighter at the top, and how far each point bends in the wind.
static func paint_model(model_name: String, verts: PackedVector3Array, colors: PackedColorArray) -> void:
	var low := INF
	var high := -INF
	for point in verts:
		low = minf(low, point.y)
		high = maxf(high, point.y)
	var foot := Color(0.76, 0.78, 0.90) if is_round(model_name) else Color(0.86, 0.86, 0.94)
	var top := Color(1.07, 1.06, 1.0)
	var sway: float = SWAY.get(model_name, 0.0)
	var still := 0.48 if model_name in GRASS else 0.97
	for i in verts.size():
		var part := (verts[i].y - low) / maxf(high - low, 0.001)
		var shade := foot.lerp(top, smoothstep(0.0, 0.9, part))
		var alpha := colors[i].a
		if sway > 0.0:
			alpha = still - 0.47 * sway * part * part
		colors[i] = Color(minf(colors[i].r * shade.r, 1.0), minf(colors[i].g * shade.g, 1.0), minf(colors[i].b * shade.b, 1.0), alpha)


## Adds a model to the section's merged mesh. False when the model is missing.
func prop(model_name: String, xform: Transform3D) -> bool:
	var mesh := model(model_name)
	if mesh == null:
		return false
	_look(mesh, &"", xform)
	# Trees and rocks get a simple stand-in; the other props are small and cast as they are.
	# A stand-in stays well inside its model: where it sticks out, the model is shaded by it.
	var at_foot := xform
	match model_name:
		"tree_round", "tree_fruit":
			_cast(cylinder(0.2, 0.3, 2.2, 5), at_foot.translated_local(Vector3.UP * 1.1))
			_cast(ball(0.9, 8), at_foot.translated_local(Vector3.UP * 2.8))
		"tree_pine":
			_cast(cylinder(0.2, 0.3, 1.0, 5), at_foot.translated_local(Vector3.UP * 0.5))
			_cast(cylinder(0.0, 0.85, 2.8, 7), at_foot.translated_local(Vector3.UP * 2.2))
		"leaf_puff":
			_cast(ball(1.3, 8), xform)
		"rock_a", "rock_b":
			_cast(ball(0.6, 7), at_foot.translated_local(Vector3.UP * 0.25))
		"bush":
			var bounds := mesh.get_aabb()
			_cast(ball(0.5, 6), xform * at(bounds.get_center(), bounds.size * 0.9))
		"pebble":
			pass
		_:
			_cast(mesh, xform)
	return true


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func cylinder(top: float, bottom: float, height: float, sides := 8) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return mesh


static func ball(radius: float, segments := 10) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	# The tiniest balls are specks on the screen: two bands are enough.
	mesh.rings = 1 if segments <= 5 else maxi(segments / 2 - 1, 3)
	return mesh


static func at(pos: Vector3, scale := Vector3.ONE, euler := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(euler) * Basis.from_scale(scale), pos)


## One-shot burst of small balls. Frees itself.
static func puff(parent: Node, pos: Vector3, color := Color.WHITE, count := 10, speed := 4.0) -> void:
	var burst := CPUParticles3D.new()
	burst.mesh = _puff_mesh()
	burst.amount = preload("res://scripts/motion.gd").count(count)
	burst.lifetime = 0.6
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 80.0
	burst.initial_velocity_min = speed * 0.5
	burst.initial_velocity_max = speed
	burst.gravity = Vector3(0, -6, 0)
	burst.scale_amount_min = 0.5
	burst.color = color
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(burst)
	burst.global_position = pos
	burst.emitting = true
	burst.finished.connect(burst.queue_free)


static func _puff_mesh() -> Mesh:
	if not _materials.has(&"puff_mesh"):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		var mesh := ball(0.13, 6)
		mesh.material = mat
		_materials[&"puff_mesh"] = mesh
	return _materials[&"puff_mesh"]


# --- Solid shapes (collision only) --------------------------------------------------------------

func solid_box(center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_add_shape(shape, center)


## Upright prism with an elliptic outline. `top` is the centre of the top face.
func solid_prism(top: Vector3, rx: float, rz: float, height: float) -> void:
	var points := PackedVector3Array()
	for i in SIDES:
		var angle := TAU * i / SIDES
		var rim := Vector3(sin(angle) * rx, 0, cos(angle) * rz)
		points.append(rim)
		points.append(rim + Vector3.DOWN * height)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, top)


## Collision that follows a drawing: one hull round each separate part of the mesh whose height, as
## placed, lies between `from` and `to`. Lower parts stay passable, taller ones have their own shape.
func solid_hulls(mesh: Mesh, pose: Transform3D, from := 0.6, to := INF) -> void:
	for part: PackedVector3Array in mesh_parts(mesh):
		var placed := pose * part
		var box := AABB(placed[0], Vector3.ZERO)
		for point in placed:
			box = box.expand(point)
		if box.size.y < from or box.size.y > to:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = placed
		_add_shape(shape, Vector3.ZERO)


## The drawn surface itself, for a frame with open sides that no hull would leave open.
func solid_mesh(mesh: Mesh, pose: Transform3D) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(pose * mesh.get_faces())
	_add_shape(shape, Vector3.ZERO)


## The land below its walking edge as it is drawn: the sides of a cliff draw in under the lip, and a
## body standing lower must not stop in the open air there. One hull round what `mesh` draws over each
## of the `areas` (outlines in x/z).
func solid_under(mesh: Mesh, areas: Array) -> void:
	var drawn := mesh.get_faces()
	for area: PackedVector2Array in areas:
		var grown := Geometry2D.offset_polygon(area, 0.4)[0]
		var points := PackedVector3Array()
		var seen := {}
		for point in drawn:
			if not seen.has(point) and Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), grown):
				seen[point] = true
				points.append(point)
		if points.size() >= 4:
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			_add_shape(shape, Vector3.ZERO)


## The corners of each connected part of a mesh.
static func mesh_parts(mesh: Mesh) -> Array[PackedVector3Array]:
	var faces := mesh.get_faces()
	var ids := {}  ## corner -> number
	var parent := PackedInt32Array()
	var corners := PackedInt32Array()
	for point in faces:
		var key := Vector3i((point * 200.0).round())
		if not ids.has(key):
			ids[key] = parent.size()
			parent.append(parent.size())
		corners.append(ids[key])
	var root := func(i: int) -> int:
		while parent[i] != i:
			i = parent[i]
		return i
	for i in range(0, corners.size(), 3):
		var first: int = root.call(corners[i])
		for k in [1, 2]:
			parent[root.call(corners[i + k])] = first
	var groups := {}
	for i in faces.size():
		var key: int = root.call(corners[i])
		if not groups.has(key):
			groups[key] = {}
		groups[key][faces[i]] = true
	var out: Array[PackedVector3Array] = []
	for group: Dictionary in groups.values():
		out.append(PackedVector3Array(group.keys()))
	return out


func _add_shape(shape: Shape3D, pos: Vector3) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = pos
	_body.add_child(node)


func _look(mesh: Mesh, key: StringName, xform: Transform3D) -> void:
	_pieces.append([mesh, key, xform])


# --- Terrain ------------------------------------------------------------------------------------

func island(top: Vector3, rx: float, rz: float) -> void:
	solid_prism(top, rx, rz, 2.2)
	island_visual(top, rx, rz)


func island_visual(top: Vector3, rx: float, rz: float) -> void:
	var wide := Vector3(rx, 1, rz)
	var depth := minf(rx, rz) * 0.7
	_look(_grass_cap(top, rx, rz), &"", Transform3D.IDENTITY)
	_look(cylinder(0.97, 0.93, 1.9, SIDES), &"dirt", at(top + Vector3.DOWN * 1.25, wide))
	_cast(cylinder(0.95, 0.9, 1.9, SIDES), at(top + Vector3.DOWN * 1.25, wide))
	_look(cylinder(0.93, 0.25, depth, SIDES), &"stone_dark", at(top + Vector3.DOWN * (2.2 + depth * 0.5), wide))
	# A few stones poking out of the earth.
	var stones := clampi(int((rx + rz) * 0.4), 2, 8)
	for i in stones:
		var angle := TAU * (i + 0.37 * (i % 3)) / stones + top.z
		var spot := Vector3(sin(angle) * rx * 0.91, -1.05 - 0.45 * (i % 2), cos(angle) * rz * 0.91)
		_look(ball(0.3 + 0.08 * (i % 3), 6), &"stone", at(top + spot, Vector3(1.0, 0.7, 1.0)))


## Grass top with the outline of solid_prism(): darker rim, soft patches, the path, and a
## scalloped edge hanging over the earth.
func _grass_cap(top: Vector3, rx: float, rz: float) -> ArrayMesh:
	const STEPS := 4
	var outline: Array[Vector3] = []
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		for j in STEPS:
			outline.append(Vector3(sin(a) * rx, 0, cos(a) * rz).lerp(Vector3(sin(b) * rx, 0, cos(b) * rz), j / float(STEPS)))
	var count := outline.size()
	var rings := clampi(ceili(maxf(rx, rz) / 0.85), 3, 18)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.16
	var verts := PackedVector3Array([top])
	var normals := PackedVector3Array([Vector3.UP])
	var colors := PackedColorArray([_grass_color(noise, top, top, 0.0)])
	var indices := PackedInt32Array()
	for k in range(1, rings + 1):
		var reach := k / float(rings)
		for i in count:
			var point := top + outline[i] * reach
			verts.append(point)
			normals.append(Vector3.UP)
			colors.append(_grass_color(noise, point, top, reach))
	for i in count:
		var next := (i + 1) % count
		indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for k in range(1, rings):
			var inner := 1 + (k - 1) * count
			var outer := 1 + k * count
			indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	var skirt := verts.size()
	for i in count:
		var out := Vector3(outline[i].x / (rx * rx), 0, outline[i].z / (rz * rz)).normalized()
		var hang := 0.36 + 0.26 * sin(PI * (i % STEPS) / STEPS)
		verts.append(top + outline[i])
		verts.append(top + outline[i] * 0.965 + Vector3.DOWN * hang)
		for k in 2:
			normals.append((out + Vector3.UP * 0.25).normalized())
			colors.append(Color(0.30, 0.54, 0.25) if k == 0 else Color(0.25, 0.46, 0.23))
	for i in count:
		var here := skirt + i * 2
		var there := skirt + ((i + 1) % count) * 2
		indices.append_array(PackedInt32Array([here, there, there + 1, here, there + 1, here + 1]))
	return _colored_mesh(verts, normals, colors, indices)


func _grass_color(noise: FastNoiseLite, point: Vector3, top: Vector3, reach: float) -> Color:
	var color := Color(0.39, 0.64, 0.28)
	var patch := noise.get_noise_2d(point.x, point.z)
	color = color.lerp(Color(0.32, 0.57, 0.28), smoothstep(0.08, 0.28, patch))
	color = color.lerp(Color(0.47, 0.68, 0.29), smoothstep(0.12, 0.34, -patch))
	color = color.lerp(Color(0.30, 0.54, 0.26), smoothstep(0.78, 0.98, reach))
	var nearest := 100.0
	var flat := Vector2(point.x, point.z)
	for leg in route:
		if absf(leg[0].y - top.y) > 0.1 and absf(leg[1].y - top.y) > 0.1:
			continue
		var from := Vector2(leg[0].x, leg[0].z)
		var to := Vector2(leg[1].x, leg[1].z)
		nearest = minf(nearest, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, from, to)))
	nearest += noise.get_noise_2d(point.z * 3.0, point.x * 3.0) * 0.5
	return color.lerp(Color(0.72, 0.57, 0.37), (1.0 - smoothstep(0.75, 1.5, nearest)) * 0.92)


## Small round step. `height` reaches down to the ground when it should look like a stump.
func disc(top: Vector3, radius: float, height := 0.5) -> void:
	solid_prism(top, radius, radius, height)
	disc_visual(top, radius, height)


func disc_visual(top: Vector3, radius: float, height: float) -> void:
	_look(cylinder(radius, radius, 0.2, SIDES), &"wood", at(top + Vector3.DOWN * 0.1))
	_cast(cylinder(radius * 0.96, radius * 0.8, height - 0.05, 10), at(top + Vector3.DOWN * (0.05 + height * 0.5)))
	# Tree rings (only their tops and edges are ever seen) and a bark edge.
	_look(_ring_top(radius * 0.72), &"wood_dark", at(top + Vector3.DOWN * 0.006))
	_look(_ring_top(radius * 0.62), &"wood", at(top + Vector3.DOWN * 0.002))
	_look(_ring_top(radius * 0.32), &"wood_dark", at(top + Vector3.UP * 0.002))
	_look(_ring_top(radius * 0.22), &"wood", at(top + Vector3.UP * 0.006))
	_look(cylinder(radius * 0.96, radius * 0.8, height - 0.2, SIDES), &"wood_dark", at(top + Vector3.DOWN * (0.1 + height * 0.5)))


static func _ring_top(radius: float) -> CylinderMesh:
	var mesh := cylinder(radius, radius, 0.02, SIDES)
	mesh.cap_bottom = false
	return mesh


## Climbable block of rock. `base` is the centre of its foot.
func block(base: Vector3, size: Vector3) -> void:
	solid_box(base + Vector3.UP * size.y * 0.5, size)
	block_visual(base, size)


func block_visual(base: Vector3, size: Vector3) -> void:
	_look(box(size), &"stone", at(base + Vector3.UP * size.y * 0.5))
	_cast(box(size - Vector3.ONE * 0.04), at(base + Vector3.UP * size.y * 0.5))
	_look(box(Vector3(size.x + 0.06, 0.25, size.z + 0.06)), &"grass_dark", at(base + Vector3.UP * (size.y - 0.115)))
	# Set stones on the four sides and grass hanging over the edge; both nearly flush.
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI / 2)
		var wide := size.x if face % 2 == 0 else size.z
		var out := (size.z if face % 2 == 0 else size.x) * 0.5
		for row in int(size.y / 1.1):
			var across := wide * (0.22 if (row + face) % 2 == 0 else -0.2)
			var spot := turn * Vector3(across, 0.55 + row * 1.1, out)
			_look(box(Vector3(wide * 0.36, 0.55, 0.05)), &"stone_dark", Transform3D(turn, base + spot))
		for k in int(wide / 0.9):
			var x := -wide * 0.5 + 0.5 + k * 0.9
			var long := 0.22 + 0.14 * ((k + face) % 3)
			_look(box(Vector3(0.34, long, 0.05)), &"grass_dark", Transform3D(turn, base + turn * Vector3(x, size.y - 0.22 - long * 0.5, out + 0.01)))


## The great tree in the middle of the last island: a straight trunk that carries the crown.
func great_tree(base: Vector3, radius: float, height: float) -> void:
	solid_prism(base + Vector3.UP * height, radius, radius, height)
	great_tree_visual(base, radius, height)


func great_tree_visual(base: Vector3, radius: float, height: float) -> void:
	_look(cylinder(radius, radius, height, SIDES), &"wood_dark", at(base + Vector3.UP * height * 0.5))
	_cast(cylinder(radius * 0.96, radius * 0.96, height, 10), at(base + Vector3.UP * height * 0.5))
	for i in 5:
		var angle := TAU * i / 5.0
		var out := Vector3(sin(angle), 0, cos(angle))
		_look(cylinder(0.1, 0.8, 2.0, 6), &"wood_dark", at(base + out * radius + Vector3.UP))
		var crown := base + out * 3.2 + Vector3.UP * (height - 3.4)
		if not prop("leaf_puff", at(crown, Vector3.ONE, Vector3(0, angle, 0))):
			_look(ball(2.0), &"leaf", at(crown))
	# Bark ridges, flush enough to keep the climb around the trunk clear.
	for i in 9:
		var angle := TAU * i / 9.0 + 0.2
		var out := Vector3(sin(angle), 0, cos(angle))
		var long := height * (0.35 + 0.12 * (i % 3))
		_look(cylinder(0.08, 0.16, long, 4), &"wood", at(base + out * (radius - 0.06) + Vector3.UP * (1.0 + long * 0.5 + 1.3 * (i % 2))))


# --- Decoration ---------------------------------------------------------------------------------

func tree(foot: Vector3, size := 1.0) -> void:
	solid_box(foot + Vector3.UP * 1.1 * size, Vector3(0.5, 2.2, 0.5) * size)
	tree_visual(foot, size)


func tree_visual(foot: Vector3, size: float) -> void:
	# The kind and turn follow from the position, so a layout always looks the same.
	var mix := absi(roundi(foot.x * 2.0) * 5 + roundi(foot.z * 2.0) * 3)
	var kinds: Array[String] = ["tree_round", "tree_pine", "tree_fruit"]
	if prop(kinds[mix % 3], at(foot, Vector3.ONE * size, Vector3(0, mix * 0.7, 0))):
		return
	_look(cylinder(0.2 * size, 0.32 * size, 2.2 * size, 7), &"wood_dark", at(foot + Vector3.UP * 1.1 * size))
	_look(ball(1.3 * size, 9), &"leaf", at(foot + Vector3.UP * 2.8 * size))
	_look(ball(0.9 * size, 8), &"grass_dark", at(foot + Vector3(0.6, 3.6, 0.3) * size))


## Round boulder that can hide things behind it.
func boulder(foot: Vector3, radius: float, height: float) -> void:
	solid_prism(foot + Vector3.UP * height, radius * 0.85, radius * 0.85, height)
	boulder_visual(foot, radius, height)


func boulder_visual(foot: Vector3, radius: float, height: float) -> void:
	var mix := absi(roundi(foot.x) + roundi(foot.z))
	if prop("rock_a" if mix % 2 == 0 else "rock_b", at(foot, Vector3(radius, height, radius), Vector3(0, mix * 1.3, 0))):
		return
	_look(ball(1.0, 8), &"stone", at(foot + Vector3.UP * height * 0.35, Vector3(radius, height * 0.7, radius)))


## Pebble without collision.
func pebble_visual(foot: Vector3, size: float) -> void:
	if prop("pebble", at(foot, Vector3.ONE * size, Vector3(0, foot.x * 3.0 + foot.z, 0))):
		return
	_look(ball(size, 6), &"stone", at(foot, Vector3(1.2, 0.7, 1.0)))
