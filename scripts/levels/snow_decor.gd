extends RefCounted
## Visual-only Bell Pass model loader and section dressing for Snowy Hills.
## Places pass_*.glb models in uneven wind-leaning groups along edges and turns,
## grounds checkpoint cabins on visual slate outcrops outside walkable rims,
## and merges glowing window surfaces without altering player collision.

const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Style := preload("res://scripts/levels/world_style.gd")

## Boulders and crags: a lighter blue-grey than the cliffs, so that they do not weigh on the picture.
const SLATE := Color("8b9ab6")
const SLATE_DARK := Color("72819e")
const SNOW_CAP := Color("e2eaf4")
const SNOW_RIM := Color("aec6e8")

## [matt_mesh, glow_mesh] cache per model name; null entry means missing model.
static var _pairs: Dictionary = {}


## Loads res://models/<model_name>.glb and splits matt vs glow_window surfaces.
## Preserves authored normals (flat crags stay flat, smooth snow caps stay smooth)
## and tags matt vertices with MODEL_ALPHA so the world shader keeps their colours.
static func model_pair(model_name: String, far := false) -> Array:
	var key := model_name + ("#far" if far else "")
	if _pairs.has(key):
		return _pairs[key]
	var path := "res://models/%s.glb" % model_name
	if not ResourceLoader.exists(path):
		_pairs[key] = [null, null]
		return _pairs[key]
	var scene := load(path) as PackedScene
	if scene == null:
		_pairs[key] = [null, null]
		return _pairs[key]
	var root := scene.instantiate()
	if root == null:
		_pairs[key] = [null, null]
		return _pairs[key]
	var matt_pieces: Array[Array] = []
	var glow_pieces: Array[Array] = []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for node in nodes:
		var instance := node as MeshInstance3D
		# A cabin seen from far off goes without its window bars (110 triangles).
		if instance == null or instance.mesh == null or (far and String(instance.name).begins_with("win_bars")):
			continue
		var xform := instance.transform
		var above := instance.get_parent()
		while above is Node3D and above != root:
			xform = (above as Node3D).transform * xform
			above = above.get_parent()
		for surface in instance.mesh.get_surface_count():
			var mat := instance.mesh.surface_get_material(surface) as BaseMaterial3D
			var mat_name := mat.resource_name if mat else ""
			var arrays := instance.mesh.surface_get_arrays(surface)
			var is_glow := mat_name.begins_with("glow")
			var coloured := Parts._has_vertex_colors(arrays, model_name, mat)
			var one := ArrayMesh.new()
			if coloured:
				one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Parts._srgb_arrays(arrays, mat))
			else:
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var color := mat.albedo_color if mat else Color.WHITE
				color.a = 1.0 if is_glow else Parts.MODEL_ALPHA
				var colors := PackedColorArray()
				colors.resize(points.size())
				colors.fill(color)
				if mat_name.begins_with("slate"):
					var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
					var stone := SLATE_DARK if mat_name == "slate_dark" else SLATE
					for i in colors.size():
						# Every facet its own tone: lit from the upper left.
						var tone := stone.lightened(clampf(normals[i].y * 0.3 - normals[i].x * 0.16 + normals[i].z * 0.05, 0.0, 0.25))
						tone = tone.darkened(clampf(normals[i].x * 0.12, 0.0, 0.12))
						tone.a = Parts.MODEL_ALPHA
						colors[i] = tone
				var copy := arrays.duplicate()
				copy[Mesh.ARRAY_COLOR] = colors
				one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy)
			if is_glow:
				glow_pieces.append([one, &"", xform])
			else:
				matt_pieces.append([one, &"", xform])
	root.free()
	var matt_mesh: ArrayMesh = null if matt_pieces.is_empty() else Parts.merge(matt_pieces)
	var glow_mesh: ArrayMesh = null if glow_pieces.is_empty() else Parts.merge(glow_pieces)
	_pairs[key] = [matt_mesh, glow_mesh]
	return _pairs[key]


## Consistent wind-aligned yaw around 0 rad (+X wind) with small organic variation.
static func wind_yaw(spot: Vector3, max_rad := 0.22) -> float:
	return sin(spot.x * 0.73 + spot.z * 1.19) * max_rad


## Appends a pass_* model to `matt_out` and `glow_out` (returns matt mesh or null).
static func add_model(matt_out: Array[Array], glow_out: Array[Array], model_name: String, xform: Transform3D, far := false) -> ArrayMesh:
	var pair := model_pair(model_name, far)
	var matt_mesh: ArrayMesh = pair[0]
	var glow_mesh: ArrayMesh = pair[1]
	if matt_mesh != null:
		matt_out.append([matt_mesh, &"", xform])
	if glow_mesh != null:
		glow_out.append([glow_mesh, &"", xform])
	return matt_mesh


## Visual-only slate crag with rounded snow cap to support edge cabins, groups and the bell tower.
static func shelf_crag(top_center: Vector3, rx: float, rz: float, depth: float) -> ArrayMesh:
	var facets := Kit.Facets.new()
	var sides := 7
	var top_ring := PackedVector3Array()
	var lip_ring := PackedVector3Array()
	var mid_ring := PackedVector3Array()
	var tip_ring := PackedVector3Array()
	for i in sides:
		var ang := TAU * i / float(sides)
		var jitter := 0.92 + 0.14 * sin(i * 2.3 + top_center.x * 0.7 + top_center.z * 0.5)
		var dir := Vector3(cos(ang) * rx * jitter, 0.0, sin(ang) * rz * jitter)
		top_ring.append(top_center + dir)
		lip_ring.append(top_center + dir * 1.05 + Vector3.DOWN * 0.36)
		mid_ring.append(top_center + dir * 0.78 + Vector3.DOWN * (depth * 0.52))
		tip_ring.append(top_center + dir * 0.22 + Vector3.DOWN * depth)
	var snow_top := Color(SNOW_CAP, Parts.MODEL_ALPHA)
	var snow_edge := Color(SNOW_RIM, Parts.MODEL_ALPHA)
	var slate_hi := Color(SLATE, Parts.MODEL_ALPHA)
	var slate_lo := Color(SLATE_DARK, Parts.MODEL_ALPHA)
	for i in range(1, sides - 1):
		facets.triangle(top_ring[0], top_ring[i + 1], top_ring[i], snow_top, snow_top, snow_top)
		facets.triangle(tip_ring[0], tip_ring[i], tip_ring[i + 1], slate_lo, slate_lo, slate_lo)
	for i in sides:
		var nxt := (i + 1) % sides
		var tone := 0.93 + 0.08 * sin(i * 3.1 + top_center.x)
		var hi := slate_hi * tone
		var lo := slate_lo * tone
		hi.a = Parts.MODEL_ALPHA
		lo.a = Parts.MODEL_ALPHA
		var mid_c := hi.lerp(lo, 0.45)
		facets.triangle(top_ring[i], lip_ring[nxt], lip_ring[i], snow_top, snow_edge, snow_edge)
		facets.triangle(top_ring[i], top_ring[nxt], lip_ring[nxt], snow_top, snow_top, snow_edge)
		facets.triangle(lip_ring[i], mid_ring[nxt], mid_ring[i], hi, mid_c, mid_c)
		facets.triangle(lip_ring[i], lip_ring[nxt], mid_ring[nxt], hi, hi, mid_c)
		facets.triangle(mid_ring[i], tip_ring[nxt], tip_ring[i], mid_c, lo, lo)
		facets.triangle(mid_ring[i], mid_ring[nxt], tip_ring[nxt], mid_c, mid_c, lo)
	return facets.mesh()


## Visual-only checkpoint cabins grounded on edge outcrops (> 2.6 m outside walkable rims).
## Returns [foot, yaw_rad, scale] for WindowLight snow glow pools.
static func checkpoint_cabins() -> Array[Array]:
	return [
		# Extra village cabin on east outcrop of Start
		[Vector3(19.4, 0.0, -5.5), deg_to_rad(-55.0), 1.0, "pass_cabin_b", 3.2, 3.2, 4.6],
		# Checkpoint 2 (Perch)
		[Vector3(-34.2, 4.2, -72.5), deg_to_rad(-70.0), 1.0, "pass_cabin_b", 3.1, 3.1, 5.2],
		# Checkpoint 3 (High)
		[Vector3(-5.5, 17.0, -101.5), deg_to_rad(15.0), 1.0, "pass_cabin_b", 3.1, 3.1, 5.6],
		# Checkpoint 4 (Gate)
		[Vector3(35.0, 22.6, -110.5), deg_to_rad(-65.0), 1.0, "pass_cabin_a", 3.4, 3.2, 5.8],
		# Checkpoint 5 (Peak)
		[Vector3(5.5, 23.4, -135.5), deg_to_rad(55.0), 1.0, "pass_cabin_b", 3.1, 3.1, 5.8],
	]


## Clusters whose rocks and trunks reach over the edge of walkable land, by their base.
const IN_REACH: Array[Vector3] = [Vector3(-59.8, 4.2, -83.5), Vector3(-47.0, 10.4, -101.8),
	Vector3(39.0, 22.6, -122.0), Vector3(3.2, 23.4, -148.5)]
## The one crag that stands against a ledge.
const CRAG_IN_REACH := Vector3(-47.0, 10.4, -101.8)


## Dresses a section with edge pine/rock/drift clusters, wind markers, flags, fences, and edge cabins.
## Every piece is visual-only and placed safely clear of walkable paths and camera travel volumes.
static func dress_section(section_name: String, matt_out: Array[Array], glow_out: Array[Array], shadows_out: Array[Array], solid: Parts = null) -> void:
	var cabin_map := {
		"Start": [0],
		"Perch": [1],
		"High": [2],
		"Gate": [3],
		"Peak": [4],
	}
	var all_cabins := checkpoint_cabins()
	for idx: int in cabin_map.get(section_name, []):
		var row: Array = all_cabins[idx]
		var foot: Vector3 = row[0]
		var yaw: float = row[1]
		var sz: float = row[2]
		var model_id: String = row[3]
		var rx: float = row[4]
		var rz: float = row[5]
		var depth: float = row[6]
		matt_out.append([shelf_crag(foot, rx, rz, depth), &"", Transform3D.IDENTITY])
		shadows_out.append([Parts.cylinder(rx * 0.9, rx * 0.35, depth * 0.85, 8), &"", Parts.at(foot + Vector3.DOWN * depth * 0.45)])
		var xform := Parts.at(foot, Vector3.ONE * sz, Vector3(0.0, yaw, 0.0))
		if add_model(matt_out, glow_out, model_id, xform, true) == null:
			matt_out.append([Parts.box(Vector3(3.6, 2.5, 3.4)), &"bark", Parts.at(foot + Vector3.UP * 1.25, Vector3.ONE, Vector3(0.0, yaw, 0.0))])
		shadows_out.append([Parts.box(Vector3(3.6, 2.8, 3.4) * sz), &"", Parts.at(foot + Vector3.UP * 1.4 * sz, Vector3.ONE, Vector3(0.0, yaw, 0.0))])

	# Edge clusters: [crag_pos, crag_rx, crag_rz, crag_depth, [[model, offset, scale, yaw_offset], ...]]
	var clusters := _section_clusters(section_name)
	for cluster: Array in clusters:
		var base: Vector3 = cluster[0]
		var rx: float = cluster[1]
		var rz: float = cluster[2]
		var depth: float = cluster[3]
		if rx > 0.0:
			var crag := shelf_crag(base, rx, rz, depth)
			if solid != null and base == CRAG_IN_REACH:
				solid.solid_hulls(crag, Transform3D.IDENTITY)
			matt_out.append([crag, &"", Transform3D.IDENTITY])
			shadows_out.append([Parts.cylinder(rx * 0.85, rx * 0.35, depth * 0.8, 7), &"", Parts.at(base + Vector3.DOWN * depth * 0.42)])
		for item: Array in cluster[4]:
			var model_id: String = item[0]
			var spot := base + (item[1] as Vector3)
			var scale_v: Vector3 = item[2]
			var yaw: float = wind_yaw(spot, 0.16) + float(item[3])
			var xform := Parts.at(spot, scale_v, Vector3(0.0, yaw, 0.0))
			var mesh := add_model(matt_out, glow_out, model_id, xform)
			if mesh == null:
				_fallback_piece(matt_out, model_id, xform)
			elif solid != null and base in IN_REACH:
				# The drift on the crag is a mound to stand on, like the rocks beside it.
				if model_id.begins_with("pass_rock") or (base == CRAG_IN_REACH and model_id.begins_with("pass_drift")):
					solid.solid_hulls(mesh, xform)
				elif model_id.begins_with("pass_pine"):
					solid.solid_prism(spot + Vector3.UP * 3.0 * scale_v.x, 0.22 * scale_v.x, 0.22 * scale_v.x, 3.0 * scale_v.x)

	# Wind markers (pass_wind, thin pole < 0.4 m, windsock blows +X)
	for wind_pos: Vector3 in _section_winds(section_name):
		var xform := Parts.at(wind_pos, Vector3.ONE, Vector3(0.0, wind_yaw(wind_pos, 0.08), 0.0))
		if add_model(matt_out, glow_out, "pass_wind", xform) == null:
			_fallback_piece(matt_out, "pass_wind", xform)

	# Rope-and-flag lines (pass_flags, pennants lean +X)
	for flag_entry: Array in _section_flags(section_name):
		var pos: Vector3 = flag_entry[0]
		var yaw: float = flag_entry[1]
		var sz: float = flag_entry[2]
		var xform := Parts.at(pos, Vector3.ONE * sz, Vector3(0.0, yaw, 0.0))
		if add_model(matt_out, glow_out, "pass_flags", xform) == null:
			_fallback_piece(matt_out, "pass_flags", xform)

	# Fences at turns (pass_fence, height scaled 0.94 m < 1.0 m -> no camera obstacle needed)
	for fence_entry: Array in _section_fences(section_name):
		var pos: Vector3 = fence_entry[0]
		var yaw: float = fence_entry[1]
		var xform := Parts.at(pos, Vector3(1.0, 0.94, 1.0), Vector3(0.0, yaw, 0.0))
		if add_model(matt_out, glow_out, "pass_fence", xform) == null:
			_fallback_piece(matt_out, "pass_fence", xform)


static func _section_clusters(section_name: String) -> Array:
	match section_name:
		"Start":
			return [
				[Vector3(-19.0, 0.0, 3.2), 3.6, 3.2, 4.4, [
					["pass_pine_a", Vector3(-0.4, 0.0, -0.5), Vector3.ONE * 1.10, 0.0],
					["pass_pine_c", Vector3(1.1, 0.0, 1.2), Vector3.ONE * 1.44, 0.05],
					["pass_rock_a", Vector3(-1.4, 0.0, 1.1), Vector3.ONE * 0.85, 0.1],
					["pass_drift_a", Vector3(0.8, 0.0, -1.6), Vector3(0.85, 0.85, 0.85), 0.0],
				]],
				[Vector3(16.2, 0.0, -12.0), 3.2, 2.8, 4.2, [
					["pass_pine_a", Vector3(0.2, 0.0, -0.3), Vector3.ONE * 1.05, 0.0],
					["pass_pine_c", Vector3(-1.2, 0.0, 0.8), Vector3.ONE * 1.0, 0.0],
					["pass_rock_b", Vector3(1.2, 0.0, 0.9), Vector3.ONE * 1.1, -0.15],
					["pass_drift_b", Vector3(-0.4, 0.0, -1.4), Vector3.ONE * 1.0, 0.0],
				]],
				# Ice bridge corner framing (> 2.6 m outside ICE_SLABS[0..1] corner)
				[Vector3(4.5, 0.5, -46.2), 2.5, 2.3, 4.5, [
					["pass_rock_b", Vector3(-0.5, 0.0, 0.4), Vector3.ONE * 1.0, 0.1],
					["pass_pine_c", Vector3(0.8, 0.0, -0.3), Vector3.ONE * 0.95, 0.0],
					["pass_drift_b", Vector3(0.2, 0.0, 0.9), Vector3.ONE * 0.85, 0.0],
				]],
				# Low drifts on safe outer edges of Start
				[Vector3(10.5, 0.0, 6.2), 0.0, 0.0, 0.0, [
					["pass_drift_b", Vector3.ZERO, Vector3(0.95, 0.95, 0.95), 0.0],
					["pass_drift_b", Vector3(-1.8, 0.0, 2.1), Vector3(0.70, 0.80, 0.70), 0.08],
				]],
			]
		"Camp":
			return [
				[Vector3(-33.2, 0.5, -56.0), 3.2, 3.0, 4.2, [
					["pass_pine_a", Vector3(-0.4, 0.0, -0.4), Vector3.ONE * 1.08, 0.0],
					["pass_pine_c", Vector3(0.9, 0.0, 1.1), Vector3.ONE * 1.52, -0.06],
					["pass_rock_a", Vector3(-0.8, 0.0, 0.6), Vector3.ONE * 0.6, 0.12],
				]],
				[Vector3(-12.2, 1.8, -53.5), 2.9, 2.7, 4.4, [
					["pass_pine_c", Vector3(0.2, 0.0, 0.0), Vector3.ONE * 1.68, 0.0],
					["pass_rock_b", Vector3(-0.9, 0.0, -0.8), Vector3.ONE * 1.0, 0.1],
					["pass_drift_b", Vector3(0.8, 0.0, 1.1), Vector3.ONE * 0.95, 0.0],
				]],
				[Vector3(-61.8, 1.8, -38.5), 3.2, 3.0, 4.6, [
					["pass_pine_a", Vector3(-0.2, 0.0, -0.4), Vector3.ONE * 1.05, 0.0],
					["pass_pine_c", Vector3(1.1, 0.0, 0.9), Vector3.ONE * 1.0, 0.0],
					["pass_rock_a", Vector3(-1.0, 0.0, 0.9), Vector3.ONE * 0.82, -0.1],
					["pass_drift_a", Vector3(0.5, 0.0, -1.2), Vector3.ONE * 0.78, 0.0],
				]],
				[Vector3(-42.0, 1.8, -50.8), 0.0, 0.0, 0.0, [
					["pass_drift_b", Vector3.ZERO, Vector3(0.95, 0.90, 0.95), 0.0],
					["pass_drift_b", Vector3(-1.8, 0.0, -0.8), Vector3(0.68, 0.75, 0.68), 0.05],
				]],
			]
		"Perch":
			return [
				[Vector3(-59.8, 4.2, -83.5), 3.1, 2.8, 4.8, [
					["pass_pine_a", Vector3(-1.2, 0.0, -2.2), Vector3.ONE * 1.0, 0.0],
					["pass_rock_a", Vector3(0.8, 0.0, 0.9), Vector3.ONE * 0.85, 0.1],
					["pass_drift_b", Vector3(-0.6, 0.0, 1.2), Vector3.ONE * 0.95, 0.0],
				]],
				[Vector3(-47.0, 10.4, -101.8), 3.0, 2.7, 5.2, [
					["pass_rock_a", Vector3(-0.5, 0.0, 0.0), Vector3.ONE * 0.9, -0.1],
					["pass_rock_b", Vector3(1.1, 0.0, 0.6), Vector3.ONE * 1.0, 0.12],
					["pass_drift_a", Vector3(0.2, 0.0, -1.0), Vector3.ONE * 0.80, 0.0],
				]],
				[Vector3(-40.5, 4.2, -82.5), 3.2, 2.2, 4.8, []],
			]
		"High":
			return [
				[Vector3(-1.8, 17.0, -80.2), 3.0, 2.6, 5.0, [
					["pass_pine_a", Vector3(0.0, 0.0, -0.4), Vector3.ONE * 1.05, 0.0],
					["pass_pine_c", Vector3(-1.1, 0.0, 0.6), Vector3.ONE * 1.47, 0.05],
					["pass_rock_b", Vector3(1.1, 0.0, 0.8), Vector3.ONE * 1.0, -0.12],
				]],
				[Vector3(27.8, 16.5, -94.0), 2.6, 2.4, 5.0, [
					["pass_rock_a", Vector3(-0.4, 0.0, 0.2), Vector3.ONE * 0.85, 0.05],
					["pass_drift_b", Vector3(0.7, 0.0, -0.7), Vector3.ONE * 0.9, 0.0],
				]],
			]
		"Gate":
			return [
				[Vector3(4.2, 22.6, -113.5), 3.2, 2.8, 5.4, [
					["pass_pine_a", Vector3(-0.3, 0.0, -0.2), Vector3.ONE * 1.05, 0.0],
					["pass_pine_c", Vector3(0.9, 0.0, 1.0), Vector3.ONE * 1.44, 0.05],
					["pass_rock_a", Vector3(-1.1, 0.0, 1.1), Vector3.ONE * 0.85, -0.1],
					["pass_drift_a", Vector3(0.8, 0.0, -1.2), Vector3.ONE * 0.78, 0.0],
				]],
				[Vector3(39.0, 22.6, -122.0), 3.0, 2.7, 5.4, [
					["pass_pine_a", Vector3(0.3, 0.0, -0.3), Vector3.ONE * 1.0, 0.0],
					["pass_rock_b", Vector3(-0.9, 0.0, 0.7), Vector3.ONE * 1.05, 0.1],
					["pass_drift_b", Vector3(0.2, 0.0, 1.1), Vector3.ONE * 0.95, 0.0],
				]],
			]
		"Peak":
			return [
				[Vector3(3.2, 23.4, -148.5), 3.1, 2.9, 5.8, [
					["pass_pine_a", Vector3(-0.3, 0.0, -1.7), Vector3.ONE * 1.05, 0.0],
					["pass_pine_c", Vector3(0.9, 0.0, 1.0), Vector3.ONE * 1.44, 0.05],
					["pass_rock_a", Vector3(-1.1, 0.0, 1.0), Vector3.ONE * 0.88, -0.1],
				]],
				[Vector3(39.5, 23.4, -150.5), 3.0, 2.8, 5.8, [
					["pass_pine_a", Vector3(0.2, 0.0, -0.2), Vector3.ONE * 1.0, 0.0],
					["pass_rock_b", Vector3(-0.9, 0.0, 0.7), Vector3.ONE * 1.0, 0.1],
					["pass_drift_a", Vector3(0.5, 0.0, -1.0), Vector3.ONE * 0.78, 0.0],
				]],
			]
	return []


static func _section_winds(section_name: String) -> Array[Vector3]:
	match section_name:
		"Perch":
			return [Vector3(-44.0, 4.2, -80.0), Vector3(-41.5, 10.4, -94.2)]
		"Needle":
			return [Vector3(-28.4, 13.6, -93.1)]
		"High":
			return [Vector3(23.5, 17.0, -99.8)]
		"Gate":
			return [Vector3(24.2, 22.6, -109.2)]
		"Peak":
			return [Vector3(28.5, 23.4, -152.5)]
	return []


static func _section_flags(section_name: String) -> Array[Array]:
	match section_name:
		"Start":
			return [[Vector3(4.5, 0.5, -46.2), deg_to_rad(15.0), 0.78]]
		"Perch":
			return [
				[Vector3(-40.5, 4.2, -82.5), deg_to_rad(18.0), 0.82],
				[Vector3(-47.0, 10.4, -101.8), deg_to_rad(-12.0), 0.85],
			]
		"High":
			return [
				[Vector3(-1.8, 17.0, -80.2), deg_to_rad(-15.0), 0.82],
				[Vector3(27.8, 16.5, -94.0), deg_to_rad(-18.0), 0.75],
			]
		"Gate":
			return [[Vector3(4.2, 22.6, -113.5), deg_to_rad(75.0), 0.80]]
		"Peak":
			return [
				[Vector3(12.5, 23.4, -135.8), deg_to_rad(35.0), 0.82],
				[Vector3(3.2, 23.4, -148.5), deg_to_rad(75.0), 0.80],
			]
	return []


static func _section_fences(section_name: String) -> Array[Array]:
	match section_name:
		"Start":
			return [
				[Vector3(4.5, 1.0, -25.0), deg_to_rad(-55.0)],
				[Vector3(-4.8, 1.0, -24.8), deg_to_rad(55.0)],
			]
		"Camp":
			return [
				[Vector3(-18.5, 1.8, -37.8), deg_to_rad(30.0)],
				[Vector3(-27.2, 1.8, -47.2), deg_to_rad(15.0)],
				[Vector3(-54.2, 1.8, -47.2), deg_to_rad(45.0)],
				[Vector3(-43.2, 1.8, -49.2), deg_to_rad(-70.0)],
			]
		"Perch":
			return [
				[Vector3(-43.5, 4.2, -69.5), deg_to_rad(-35.0)],
				[Vector3(-52.0, 10.4, -85.5), deg_to_rad(45.0)],
				[Vector3(-42.8, 10.4, -96.5), deg_to_rad(-40.0)],
			]
		"High":
			return [
				[Vector3(-11.0, 17.0, -98.0), deg_to_rad(-15.0)],
			]
		"Gate":
			return [
				[Vector3(16.0, 22.6, -110.0), deg_to_rad(-30.0)],
				[Vector3(26.2, 22.6, -126.5), deg_to_rad(65.0)],
			]
		"Peak":
			return [
				[Vector3(15.5, 23.4, -133.2), deg_to_rad(-35.0)],
				[Vector3(27.5, 23.4, -134.5), deg_to_rad(40.0)],
				[Vector3(27.5, 23.4, -148.5), deg_to_rad(80.0)],
			]
	return []


## Builds the lower start-frame focal ridge in Backdrop (seen straight ahead from SPAWN).
static func dress_backdrop(matt_out: Array[Array], glow_out: Array[Array]) -> void:
	var center := Vector3(6.5, 4.5, -66.0)
	matt_out.append([shelf_crag(center, 7.2, 6.2, 9.5), &"", Transform3D.IDENTITY])
	var cabin_xf := Parts.at(center + Vector3(0.4, 0.0, 0.4), Vector3.ONE * 1.15, Vector3(0.0, deg_to_rad(-18.0), 0.0))
	if add_model(matt_out, glow_out, "pass_cabin_b", cabin_xf, true) == null:
		matt_out.append([Parts.box(Vector3(4.2, 3.0, 4.2)), &"bark", cabin_xf.translated_local(Vector3.UP * 1.5)])
	for item: Array in [
		["pass_pine_c", Vector3(-3.6, 0.0, -1.2), Vector3.ONE * 2.7],
		["pass_pine_c", Vector3(-2.1, 0.0, -2.6), Vector3.ONE * 1.68],
		["pass_pine_c", Vector3(3.8, 0.0, -1.6), Vector3.ONE * 2.5],
		["pass_rock_a", Vector3(-4.2, 0.0, 1.4), Vector3.ONE * 1.1],
		["pass_flags", Vector3(2.8, 0.0, 2.2), Vector3.ONE * 1.0],
	]:
		var spot := center + (item[1] as Vector3)
		var xf := Parts.at(spot, item[2], Vector3(0.0, wind_yaw(spot, 0.14), 0.0))
		if add_model(matt_out, glow_out, item[0], xf) == null:
			_fallback_piece(matt_out, item[0], xf)


## Minimal geometric fallback if a pass_*.glb cannot be loaded.
static func _fallback_piece(matt_out: Array[Array], model_id: String, xform: Transform3D) -> void:
	match model_id:
		"pass_pine_a", "pass_pine_b", "pass_pine_c":
			matt_out.append([Parts.cylinder(0.0, 1.2, 3.8, 6), &"pine", xform.translated_local(Vector3.UP * 2.2)])
		"pass_rock_a", "pass_rock_b":
			matt_out.append([Parts.ball(1.1, 6), &"rock", xform.translated_local(Vector3.UP * 0.6)])
		"pass_drift_a", "pass_drift_b":
			matt_out.append([Parts.ball(1.2, 6), &"snow_smooth", xform.scaled_local(Vector3(1.5, 0.45, 1.0))])
		"pass_wind":
			matt_out.append([Parts.cylinder(0.11, 0.14, 3.2, 6), &"bark", xform.translated_local(Vector3.UP * 1.6)])
		"pass_flags":
			matt_out.append([Parts.cylinder(0.12, 0.14, 2.4, 6), &"bark", xform.translated_local(Vector3(-2.95, 1.2, 0.0))])
			matt_out.append([Parts.cylinder(0.12, 0.14, 2.4, 6), &"bark", xform.translated_local(Vector3(2.95, 1.2, 0.0))])
		"pass_fence":
			matt_out.append([Parts.box(Vector3(3.0, 0.18, 0.18)), &"bark", xform.translated_local(Vector3.UP * 0.6)])
