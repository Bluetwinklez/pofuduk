extends RefCounted
## Loads Night of Lanterns (`models/night_*.glb`) models, separating `glow_paper` from shaded
## geometry, and builds the warm river-stone and cold outline meshes for swap platforms and posts.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const LooksScript := preload("res://scripts/things/lantern_looks.gd")

const SWAY_WEIGHTS := {
	"night_pine_a": 0.45,
	"night_pine_b": 0.45,
	"night_blossom": 0.55,
	"night_reeds": 0.40,
}

const AMBER_SCALE := Vector3(1.15, 0.80, 1.38)
## Exact 10-point pebble footprints from art/v3/night_river_{a,b}.sculta mapped to Godot XZ (x, -y).
static var RIVER_A_RIM := PackedVector2Array([
	Vector2(1.28, -0.06), Vector2(1.06, -0.68), Vector2(0.44, -1.04), Vector2(-0.36, -1.08), Vector2(-1.04, -0.74),
	Vector2(-1.30, -0.10), Vector2(-1.12, 0.62), Vector2(-0.42, 1.06), Vector2(0.38, 1.04), Vector2(1.08, 0.64),
])
static var RIVER_B_RIM := PackedVector2Array([
	Vector2(0.98, 0.08), Vector2(0.86, -0.52), Vector2(0.28, -0.85), Vector2(-0.42, -0.80), Vector2(-0.90, -0.44),
	Vector2(-1.00, 0.14), Vector2(-0.74, 0.68), Vector2(-0.10, 0.85), Vector2(0.56, 0.74), Vector2(0.94, 0.42),
])

static var _pairs := {}
static var _swap_meshes := {}


## Returns `[matt: ArrayMesh, glow: ArrayMesh]`; either element may be null.
static func model_pair(model_name: String) -> Array:
	if _pairs.has(model_name):
		return _pairs[model_name]
	var path := "res://models/%s.glb" % model_name
	if not ResourceLoader.exists(path):
		_pairs[model_name] = [null, null]
		return _pairs[model_name]
	var scene := load(path) as PackedScene
	if scene == null:
		_pairs[model_name] = [null, null]
		return _pairs[model_name]
	var pair := _extract_pair(scene, model_name)
	_pairs[model_name] = pair
	return pair


static func _extract_pair(scene: PackedScene, model_name: String) -> Array:
	var root := scene.instantiate()
	if root == null:
		return [null, null]
	var nodes: Array[Node] = []
	if root is MeshInstance3D:
		nodes.append(root)
	nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	var matt_pieces: Array[Array] = []
	var glow_pieces: Array[Array] = []
	for node in nodes:
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var xform := _node_transform(instance, root)
		for s in instance.mesh.get_surface_count():
			var mat := instance.mesh.surface_get_material(s) as BaseMaterial3D
			var mat_name := mat.resource_name if mat != null else ""
			var arrays := instance.mesh.surface_get_arrays(s)
			var is_glow := mat_name.begins_with("glow")
			var one := _surface_to_colored(arrays, mat, 1.0 if is_glow else Parts.MODEL_ALPHA)
			if one == null:
				continue
			if is_glow:
				glow_pieces.append([one, &"", xform])
			else:
				matt_pieces.append([one, &"", xform])
	root.free()
	var matt_mesh: ArrayMesh = null
	if not matt_pieces.is_empty():
		matt_mesh = Parts.merge(matt_pieces)
		if SWAY_WEIGHTS.has(model_name):
			matt_mesh = _apply_sway(matt_mesh, float(SWAY_WEIGHTS[model_name]))
	var glow_mesh: ArrayMesh = null
	if not glow_pieces.is_empty():
		glow_mesh = Parts.merge(glow_pieces)
		glow_mesh.surface_set_material(0, ForestParts.glow_material())
	return [matt_mesh, glow_mesh]


static func _node_transform(instance: MeshInstance3D, root: Node) -> Transform3D:
	if instance == root:
		return Transform3D.IDENTITY
	var xform := instance.transform
	var above := instance.get_parent()
	while above is Node3D and above != root:
		xform = (above as Node3D).transform * xform
		above = above.get_parent()
	return xform


static func _surface_to_colored(arrays: Array, mat: BaseMaterial3D, target_alpha: float) -> ArrayMesh:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts == null or verts.is_empty():
		return null
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if norms == null or norms.is_empty():
		norms = PackedVector3Array()
		norms.resize(verts.size())
		norms.fill(Vector3.UP)
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if order.is_empty():
		order.resize(verts.size())
		for i in verts.size():
			order[i] = i
	var raw_colors: Variant = arrays[Mesh.ARRAY_COLOR]
	var colors := PackedColorArray()
	if raw_colors != null and not (raw_colors as PackedColorArray).is_empty():
		var src: PackedColorArray = raw_colors
		var convert := mat != null and mat.resource_name == "vertex_colour"
		colors.resize(verts.size())
		for i in verts.size():
			var c := src[i].linear_to_srgb() if convert else src[i]
			c.a = target_alpha
			colors[i] = c
	else:
		var fill := mat.albedo_color if mat != null else Color.WHITE
		fill.a = target_alpha
		colors.resize(verts.size())
		colors.fill(fill)
	return Parts._colored_mesh(verts, norms, colors, order)


static func _apply_sway(mesh: ArrayMesh, sway: float) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	var low := INF
	var high := -INF
	for p in verts:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	var span := maxf(high - low, 0.001)
	for i in verts.size():
		var part := clampf((verts[i].y - low) / span, 0.0, 1.0)
		var c := colors[i]
		# Keep alpha >= 0.50 so world_grass.gdshader bends it as a tree/plant, not ground grass.
		c.a = 0.97 - 0.47 * sway * part * part
		colors[i] = c
	return Parts._colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


## Use the same footprint as the stone and its outline, in platform metres.
static func amber_rim() -> PackedVector2Array:
	var rim := PackedVector2Array()
	if model_pair("night_river_a")[0] != null:
		for point in RIVER_A_RIM:
			rim.append(point * Vector2(AMBER_SCALE.x, AMBER_SCALE.z))
	return rim


## Populates LanternLooks._shared with the warm river-stone solids, cold outline ghosts,
## and night_post meshes before LanternField._ready() runs.
static func prepare_swap_looks() -> void:
	if _swap_meshes.is_empty():
		_build_swap_meshes()
	for key: String in _swap_meshes:
		LooksScript._shared[key] = _swap_meshes[key]


static func _build_swap_meshes() -> void:
	_swap_meshes["tray_amber"] = _solid_river_stone("night_river_a", AMBER_SCALE, 0.0, 1.48)
	_swap_meshes["tray_moon"] = _solid_river_stone("night_river_b", Vector3(1.65, 0.80, 1.94), 0.42, 1.65)
	_swap_meshes["trace_amber"] = _ghost_outline(RIVER_A_RIM, Vector2(AMBER_SCALE.x, AMBER_SCALE.z), 0.0)
	_swap_meshes["trace_moon"] = _ghost_outline(RIVER_B_RIM, Vector2(1.65, 1.94), 0.42)
	var post_parts := _extract_post_parts()
	_swap_meshes["post"] = post_parts["post"]
	_swap_meshes["light_true"] = post_parts["light_true"]
	_swap_meshes["light_false"] = post_parts["light_false"]
	_swap_meshes["halo_true"] = _make_halo(Color("ff9a3c"), 0.40)
	_swap_meshes["halo_false"] = _make_halo(Color("72c4ff"), 0.24)


## Warm glowing filled river stone: dark wet belly, warm stone slope, glowing amber-gold rim.
static func _solid_river_stone(model_name: String, scale_vec: Vector3, yaw: float, rim_radius: float) -> ArrayMesh:
	var pair := model_pair(model_name)
	var source: ArrayMesh = pair[0]
	if source == null:
		return Parts.merge([[Parts.box(Vector3(2.8, 0.4, 2.8)), &"stone", Transform3D.IDENTITY]])
	var xform := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale_vec), Vector3(0.0, -0.40, 0.0))
	var merged := Parts.merge([[source, &"", xform]])
	var arrays := merged.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	var belly_dark := Color("4f362d")
	var side_warm := Color("a85f28")
	var top_warm := Color("df8a34")
	var rim_glow := Color("ffd97d")
	for i in verts.size():
		var p := verts[i]
		var n := norms[i]
		var radial := Vector2(p.x, p.z).length() / maxf(rim_radius, 0.5)
		var h := clampf((p.y + 0.40) / 0.40, 0.0, 1.0)
		var tone := belly_dark.lerp(side_warm, smoothstep(0.15, 0.85, h))
		if n.y > 0.55 and p.y > -0.05:
			var edge_glow := smoothstep(0.55, 0.86, radial)
			tone = top_warm.lerp(rim_glow, edge_glow * 0.92)
		elif p.y > -0.11:
			tone = side_warm.lerp(rim_glow, smoothstep(-0.11, -0.01, p.y) * 0.72)
		colors[i] = Color(tone, 1.0)
	var mesh := ArrayMesh.new()
	var out_arrays := arrays.duplicate()
	out_arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays)
	mesh.surface_set_material(0, _unshaded_mat(1.0, false))
	return mesh


## Cold thin hollow pebble outline matching the solid stone's silhouette.
static func _ghost_outline(rim: PackedVector2Array, scale_xz: Vector2, yaw: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var count := rim.size()
	var cold := Color("84d2ff")
	var cold_edge := Color("58a8e8")
	var rot := Basis(Vector3.UP, yaw)
	for i in count:
		var pt: Vector2 = rim[i] * scale_xz * 0.93
		var v := rot * Vector3(pt.x, 0.0, pt.y)
		var dir := Vector3(v.x, 0.0, v.z).normalized()
		var outer := v - Vector3.UP * 0.02
		var inner := v - dir * 0.13 - Vector3.UP * 0.02
		var drop := v - Vector3.UP * 0.085
		verts.append_array(PackedVector3Array([outer, inner, drop]))
		norms.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, dir]))
		colors.append_array(PackedColorArray([cold, cold, cold_edge]))
	for i in count:
		var a := i * 3
		var b := ((i + 1) % count) * 3
		indices.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))
		indices.append_array(PackedInt32Array([a, a + 2, b + 2, a, b + 2, b]))
	var mesh := Parts._colored_mesh(verts, norms, colors, indices)
	mesh.surface_set_material(0, _unshaded_mat(0.56, true))
	return mesh


static func _unshaded_mat(alpha: float, transparent: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _extract_post_parts() -> Dictionary:
	var has_offset := Parts.model("lantern_post_v2") != null
	var scene := load("res://models/night_post.glb") as PackedScene
	var frame_pieces: Array[Array] = []
	var lit_pieces: Array[Array] = []
	var out_pieces: Array[Array] = []
	if scene != null:
		var root := scene.instantiate()
		var nodes: Array[Node] = []
		if root is MeshInstance3D:
			nodes.append(root)
		nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
		for node in nodes:
			var instance := node as MeshInstance3D
			if instance == null or instance.mesh == null:
				continue
			var xform := _node_transform(instance, root)
			for s in instance.mesh.get_surface_count():
				var mat := instance.mesh.surface_get_material(s) as BaseMaterial3D
				var mat_name := mat.resource_name if mat != null else ""
				var arrays := instance.mesh.surface_get_arrays(s)
				if mat_name in ["dark_rib", "glow_paper"]:
					var lit_one := _surface_to_colored(arrays, mat, 1.0)
					if lit_one != null:
						lit_pieces.append([lit_one, &"", xform])
						if mat_name == "glow_paper":
							out_pieces.append([_tint_cold_paper(lit_one), &"", xform])
						else:
							out_pieces.append([lit_one, &"", xform])
				else:
					var post_one := _surface_to_colored(arrays, mat, Parts.MODEL_ALPHA)
					if post_one != null:
						frame_pieces.append([post_one, &"", xform])
		root.free()
	var post_mesh: ArrayMesh
	if frame_pieces.is_empty():
		post_mesh = Parts.merge([[Parts.box(Vector3(0.24, 2.4, 0.24)), &"wood_dark", Parts.at(Vector3(0, 1.2, 0))]])
	else:
		var raw_post := Parts.merge(frame_pieces)
		post_mesh = _align_post_frame(raw_post, has_offset)
	var center := Transform3D(Basis.from_scale(Vector3.ONE * 0.78), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(-0.88, -2.08, 0.0))
	var light_true: ArrayMesh = _merge_unshaded(lit_pieces, center) if not lit_pieces.is_empty() else Parts.ball(0.32, 8)
	var light_false: ArrayMesh = _merge_unshaded(out_pieces, center) if not out_pieces.is_empty() else Parts.ball(0.32, 8)
	return {"post": post_mesh, "light_true": light_true, "light_false": light_false}


static func _align_post_frame(raw: ArrayMesh, has_offset: bool) -> ArrayMesh:
	var merged := Parts.merge([[raw, &"", Parts.at(Vector3.ZERO, Vector3.ONE * 0.78)]])
	var arrays := merged.surface_get_arrays(0)
	var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var shift := -0.18 if has_offset else -0.69
	for i in verts.size():
		if verts[i].y > 1.9 and verts[i].x > 0.14:
			verts[i].x += shift
	return Parts._colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])


static func _tint_cold_paper(source: ArrayMesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var colors: PackedColorArray = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	for i in colors.size():
		var c := colors[i]
		var tone := smoothstep(0.45, 0.96, c.r * 0.34 + c.g * 0.66)
		colors[i] = Color("284068").lerp(Color("72c2f5"), tone)
	return Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


static func _merge_unshaded(pieces: Array[Array], xform: Transform3D) -> ArrayMesh:
	var moved: Array[Array] = []
	for p: Array in pieces:
		moved.append([p[0], &"", xform * (p[2] as Transform3D)])
	var mesh := Parts.merge(moved)
	mesh.surface_set_material(0, _unshaded_mat(1.0, false))
	return mesh


static func _make_halo(color: Color, strength: float) -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.5
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var soft := GradientTexture2D.new()
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.disable_receive_shadows = true
	paint.albedo_texture = soft
	paint.albedo_color = Color(color.r, color.g, color.b, strength)
	quad.material = paint
	return quad
