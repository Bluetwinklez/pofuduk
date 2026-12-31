extends RefCounted
## Builds one section of the snow level. Collision comes from level_parts.gd; the looks are
## snow-coloured and merged into one mesh per section with at most two surfaces: everything that
## is matt (colours in the vertices, one material) and everything that is ice (shiny material).
## Looks (*_visual functions) and collision are separate, as in level_parts.gd.

const Parts := preload("res://scripts/level_parts.gd")
const Shapes := preload("res://scripts/levels/parts_meadow.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const SnowDecor := preload("res://scripts/levels/snow_decor.gd")


## One switch per visual group so each replacement can be compared with the previous look.
const SNOW_NEW := {
	"land": true,
	"stones": true,
	"pines": true,
	"arch": true,
	"cabin": true,
	"igloo": true,
	"snowman": true,
	"lamps": false,
	"crystals": true,
	"beacon": true,
	"ice": true,
	"plates": true,
	"far": true,
	"boulders": true,
}

## Solid bodies in this group are slippery for the player (see player.gd).
const ICE_GROUP := &"ice"
## With MODEL_ALPHA: smooth things on which the world shader draws no rock or snow detail.
const COLORS := {
	&"snow": Color("e6edf5"),
	&"snow_smooth": Color(0.902, 0.929, 0.961, Parts.MODEL_ALPHA),
	&"snow_shade": Color(0.663, 0.761, 0.918, Parts.MODEL_ALPHA),
	&"rock": Color(0.365, 0.420, 0.502, Parts.MODEL_ALPHA),
	&"rock_dark": Color(0.275, 0.318, 0.400, Parts.MODEL_ALPHA),
	&"pine": Color(0.184, 0.420, 0.329, Parts.MODEL_ALPHA),
	&"pine_light": Color(0.141, 0.329, 0.247, Parts.MODEL_ALPHA),
	&"bark": Color(0.478, 0.294, 0.180, Parts.MODEL_ALPHA),
	&"coal": Color(0.13, 0.15, 0.22, Parts.MODEL_ALPHA),
	&"carrot": Color(0.98, 0.52, 0.16, Parts.MODEL_ALPHA),
	&"scarf": Color(0.90, 0.24, 0.28, Parts.MODEL_ALPHA),
	&"ice": Color(0.545, 0.757, 0.914),
	&"ice_edge": Color(0.247, 0.455, 0.682),
	&"ice_scratch": Color(0.804, 0.890, 0.980),
	&"ice_streak": Color(0.267, 0.471, 0.690),
	&"icicle": Color(0.647, 0.816, 0.941),
	&"crack": Color(0.165, 0.396, 0.588, Parts.MODEL_ALPHA),
	&"far_rock": Color("5d6b80"),
	&"far_snow": Color("e6edf5"),
}
const ICE_KEYS: Array[StringName] = [&"ice", &"ice_edge", &"ice_scratch", &"ice_streak", &"icicle"]
const SIDES := 14
## Kerb stones along the way: distance from its middle, and from one to the next.
const EDGE_OUT := 1.95
const EDGE_STEP := 1.45
## The kerb stones along the way: two tones of ice for the sides, snow on top.
const EDGE_ICE: Array[Color] = [Color(0.54, 0.75, 0.95, Parts.MODEL_ALPHA), Color(0.64, 0.83, 0.97, Parts.MODEL_ALPHA)]
const EDGE_SNOW := Color(0.86, 0.89, 0.95, Parts.MODEL_ALPHA)
const ARCH_BASE_WIDTH := 4.4

static var _matt: StandardMaterial3D
static var _shiny: StandardMaterial3D


## Islands with free shapes (see parts_meadow.gd) in warm snow and faceted blue ice.
class Land extends "res://scripts/levels/parts_meadow.gd":
	const LIP_SOLID := 0.45
	## Lobes of a low ground the player climbs out of; an island beside it keeps its wall flush.
	var low_ground: Array = []
	func _init(parent: Node3D, section_name: String) -> void:
		super(parent, section_name)
		earth = Color(0.54, 0.78, 0.92)
		earth_dark = Color(0.38, 0.66, 0.86)
		rock = Color(0.43, 0.67, 0.88)
		rock_dark = Color(0.24, 0.50, 0.76)
		skirt_light = Color(0.96, 0.97, 0.99)
		skirt_dark = Color(0.68, 0.80, 0.95)

	## Warm white snow tops with soft blue drifts and cooler blue hollows.
	func _grass_color(noise: FastNoiseLite, point: Vector3, top: Vector3, reach: float) -> Color:
		var flat := Vector2(point.x, point.z)
		var nearest := 100.0
		for leg in route:
			if absf(leg[0].y - top.y) < 0.15 or absf(leg[1].y - top.y) < 0.15:
				nearest = minf(nearest, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z))))
		if not SNOW_NEW["land"]:
			var legacy := Color(0.84, 0.83, 0.89)
			var old_patch := noise.get_noise_2d(point.x, point.z)
			legacy = legacy.lerp(Color(0.73, 0.79, 0.91), smoothstep(0.05, 0.3, old_patch))
			legacy = legacy.lerp(Color(0.88, 0.87, 0.92), smoothstep(0.8, 1.0, reach))
			return legacy.lerp(Color(0.70, 0.71, 0.83), (1.0 - smoothstep(0.75, 1.5, nearest)) * 0.8)
		# Long drifts that lie across the wind.
		var broad_drift := noise.get_noise_2d((point.x + point.z) * 0.6, (point.z - point.x) * 1.5)
		var hollow := noise.get_noise_2d(point.x * 1.5 + 17.0, point.z * 1.5 - 11.0)
		var warm_top := Color("e6edf5")
		var blue_drift := Color("acc5e8")
		var deep_hollow := Color("8faee0")
		var rim_cool := Color("c4d7f0")
		var color := warm_top.lerp(blue_drift, smoothstep(-0.02, 0.30, broad_drift) * 0.95)
		color = color.lerp(deep_hollow, smoothstep(0.12, 0.38, hollow) * 0.75)
		color = color.lerp(rim_cool, smoothstep(0.76, 1.0, reach) * 0.55)
		var trail := 1.0 - smoothstep(0.66, 1.5, nearest)
		return color.lerp(Color("8fa0c4"), trail * 0.9)

	## Builds the frozen solid prisms and shadow proxies identically to land(), then emits the new snow/ice visuals.
	func snow_land(data: Array, key: String, openings: Array[PackedVector3Array], pond: Array) -> void:
		var y: float = data[0]
		var lobes: Array = data[1]
		var kind: String = data[2]
		var depth: float = data[3] if data.size() > 3 else THICK
		for one: Array in lobes:
			_cast(cylinder(0.96, 0.92, depth - 0.2, 12), at(Vector3(one[0], y - 0.1 - depth * 0.5, one[1]), Vector3(one[2], 1, one[3])))
		var rim := outline(lobes)
		# Not PALETTE: inside Land that name is inherited and means the meadow row.
		var style: Dictionary = Style.ROWS["snow"].duplicate()
		style.raised_path = true
		style.path_spacing = 1.75
		style.stone_density = 1.0
		match key:
			"cliff":
				style.cliff_limit = depth
				style.depth = Vector2(1.0, 1.2)
				style.cliff_overhang = 0.0
				style.wedges = 0
				style.boulder_step = 999.0
			"cliff_foot":
				style.cliff_limit = depth
				style.depth = Vector2(1.4, 2.6)
				style.cliff_overhang = 0.0
				style.wedges = 0
				style.boulder_step = 999.0
			"high":
				style.cliff_limit = 4.3
			"floe", "needle", "islet", "ledge", "bed":
				style.cliff_limit = 4.0
				style.wedges = 2
				style.boulder_step = 999.0
			_:
				style.cliff_limit = 6.2
		if kind != "base":
			_look(_top(rim, y), &"", Transform3D.IDENTITY)
			_look(Kit.lip(rim, y, style), &"", Transform3D.IDENTITY)
		var cliff_mesh := Kit.cliff(rim, y, style)
		# Full width only under the walking edge; further down the cliff stops as it is drawn.
		var drawn := cliff_mesh.get_surface_count() > 0
		for one: Array in lobes:
			var flush := not drawn
			for low: Array in low_ground:
				flush = flush or (low[0] != one[0] and not Geometry2D.intersect_polygons(lobe(one), lobe(low)).is_empty())
			var hull := PackedVector3Array()
			for point in lobe(one):
				hull.append(Vector3(point.x - one[0], 0, point.y - one[1]))
				hull.append(Vector3(point.x - one[0], -(depth if flush else LIP_SOLID), point.y - one[1]))
			var shape := ConvexPolygonShape3D.new()
			shape.points = hull
			_add_shape(shape, Vector3(one[0], y, one[1]))
		if drawn:
			solid_under(cliff_mesh, lobes.map(func(one: Array) -> PackedVector2Array: return lobe(one)))
		if not drawn:
			_cliff(rim, y, lobes, kind, depth, true)
		else:
			_look(cliff_mesh, &"", Transform3D.IDENTITY)
		if key not in ["floe", "needle", "islet", "bed", "cliff_foot", "ledge"]:
			_look(Kit.kerbs(rim, y, style, openings), &"", Transform3D.IDENTITY)
		if SNOW_NEW["stones"] and kind != "base" and key not in ["floe", "needle", "islet"]:
			_snow_path_stones(rim, y, pond)

	## Flat stones half buried in the snow along the way, one to two every 2.8 m. Looks only:
	## they stand 4 cm out of the ground.
	func _snow_path_stones(rim: PackedVector2Array, y: float, pond: Array) -> void:
		var pond_pos := Vector2((pond[0] as Vector3).x, (pond[0] as Vector3).z)
		var pond_r := float(pond[1]) + 0.55
		var pond_y := (pond[0] as Vector3).y
		var facets := Shapes.Facets.new()
		var placed := PackedVector2Array()
		for leg in route:
			if absf(leg[0].y - y) >= 0.08 or absf(leg[1].y - y) >= 0.08:
				continue
			var span := leg[0].distance_to(leg[1])
			var side := (leg[1] - leg[0]).normalized().cross(Vector3.UP)
			var count := int(span / 2.8)
			for i in count:
				var point := leg[0].lerp(leg[1], (i + 0.5) / count)
				var mix := absf(sin(point.x * 12.9 + point.z * 7.8))
				for k in (2 if i % 3 == 0 else 1):
					var spot := point + side * (0.3 if (i + k) % 2 == 0 else -0.3) + (leg[1] - leg[0]).normalized() * k * 0.7
					var flat := Vector2(spot.x, spot.z)
					var on_pond := absf(y - pond_y) < 0.2 and flat.distance_to(pond_pos) < pond_r
					if on_pond or not inside(rim, flat) > 0.9:
						continue
					var close := false
					for other in placed:
						close = close or other.distance_to(flat) < 0.9
					if close:
						continue
					placed.append(flat)
					_flat_stone(facets, Vector3(spot.x, y, spot.z), (0.46 if k == 0 else 0.3) + 0.1 * mix, mix * TAU)
		if not facets.colors.is_empty():
			for i in facets.colors.size():
				facets.colors[i].a = Parts.MODEL_ALPHA
			_look(Parts._colored_mesh(facets.verts, facets.normals, facets.colors, PackedInt32Array(range(facets.verts.size()))), &"", Transform3D.IDENTITY)

	func _flat_stone(facets: Shapes.Facets, foot: Vector3, radius: float, yaw: float) -> void:
		var top := PackedVector3Array()
		var low := PackedVector3Array()
		for i in 5:
			var way := Vector3(sin(yaw + TAU * i / 5.0), 0, cos(yaw + TAU * i / 5.0))
			var wide := radius * (0.85 + 0.25 * absf(sin(i * 2.3 + yaw)))
			top.append(foot + way * wide * 0.82 + Vector3.UP * 0.045)
			low.append(foot + way * wide * 1.12 + Vector3.UP * 0.004)
		for i in 5:
			var next := (i + 1) % 5
			var out := (top[i] + top[next]) * 0.5 - foot
			facets.quad(low[i], low[next], top[next], top[i], out + Vector3.UP, Color("d6e1f1"))
		for i in range(1, 4):
			facets.tri(top[0], top[i], top[i + 1], Vector3.UP, Color("67769a"), Color("67769a"), Color("67769a"))


var _root: Node3D
var _solid: Land
var _pieces: Array[Array] = []
var _glow_pieces: Array[Array] = []
var _bell_glow: Array[Array] = []
## Simple stand-ins that cast the shadows (see level_parts.gd, use_shadow_proxy).
var _shadows: Array[Array] = []


func take_glow() -> Array[Array]:
	var out := _glow_pieces.duplicate()
	_glow_pieces.clear()
	return out


func take_bell_glow() -> Array[Array]:
	var out := _bell_glow.duplicate()
	_bell_glow.clear()
	return out


func _init(parent: Node3D, section_name: String) -> void:
	_root = Node3D.new()
	_root.name = section_name
	parent.add_child(_root)
	_solid = Land.new(_root, "Ground")


## Call once when everything is added: creates the merged mesh.
func finish() -> void:
	_pieces.append_array(_solid._pieces)
	_shadows.append_array(_solid._shadows)
	var instance := MeshInstance3D.new()
	instance.name = "Looks"
	instance.mesh = merge(_pieces)
	_root.add_child(instance)
	Parts.use_shadow_proxy(_root, instance, _shadows, true)
	_pieces.clear()
	_shadows.clear()


# --- Shared resources ---------------------------------------------------------------------------

static func matt() -> StandardMaterial3D:
	if _matt == null:
		_matt = StandardMaterial3D.new()
		_matt.vertex_color_use_as_albedo = true
		_matt.vertex_color_is_srgb = true
		_matt.roughness = 0.95
	return _matt


static func shiny() -> StandardMaterial3D:
	if _shiny == null:
		_shiny = StandardMaterial3D.new()
		_shiny.vertex_color_use_as_albedo = true
		_shiny.vertex_color_is_srgb = true
		_shiny.roughness = 0.12
		_shiny.metallic_specular = 0.8
	return _shiny


## A copy of the mesh's first surface moved by `xform`, with normals turned correctly.
## SurfaceTool.append_from turns normals with the plain basis, which is wrong for squashed pieces.
static func _placed(mesh: Mesh, xform: Transform3D) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	arrays[Mesh.ARRAY_VERTEX] = xform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var turn := Transform3D(xform.basis.inverse().transposed(), Vector3.ZERO)
		var normals: PackedVector3Array = turn * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for i in normals.size():
			normals[i] = normals[i].normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var placed := ArrayMesh.new()
	placed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return placed


## Merges [mesh, colour key, Transform3D] pieces: one surface for matt colours, one for ice.
## The key &"" keeps the mesh's own colours.
static func merge(pieces: Array[Array]) -> ArrayMesh:
	var by_color := {}
	for piece in pieces:
		var key: StringName = piece[1]
		if not by_color.has(key):
			by_color[key] = SurfaceTool.new()
		(by_color[key] as SurfaceTool).append_from(_placed(piece[0], piece[2]), 0, Transform3D.IDENTITY)
	var matt_tool: SurfaceTool
	var ice_tool: SurfaceTool
	for key: StringName in by_color:
		var colored := _paint((by_color[key] as SurfaceTool).commit_to_arrays(), COLORS.get(key, Parts.COLORS.get(key, Color.WHITE)), key == &"")
		if ICE_KEYS.has(key):
			if ice_tool == null:
				ice_tool = SurfaceTool.new()
			ice_tool.append_from(colored, 0, Transform3D.IDENTITY)
		else:
			if matt_tool == null:
				matt_tool = SurfaceTool.new()
			matt_tool.append_from(colored, 0, Transform3D.IDENTITY)
	var mesh := ArrayMesh.new()
	if matt_tool:
		matt_tool.commit(mesh)
		mesh.surface_set_material(0, Parts.vertex_material())
	if ice_tool:
		ice_tool.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, shiny())
	return mesh


static func _paint(arrays: Array, color: Color, keep := false) -> ArrayMesh:
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	var painted := []
	painted.resize(Mesh.ARRAY_MAX)
	painted[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
	painted[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	painted[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	painted[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR] if keep and arrays[Mesh.ARRAY_COLOR] != null else colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, painted)
	return mesh


func _cast(mesh: Mesh, xform: Transform3D) -> void:
	_shadows.append([mesh, &"", xform])


func _look(mesh: Mesh, key: StringName, xform: Transform3D) -> void:
	_pieces.append([mesh, key, xform])


# --- Ground -------------------------------------------------------------------------------------

## One piece of land, data as in parts_meadow.gd.
func land(data: Array, legs: Array[PackedVector3Array], key := "", openings: Array[PackedVector3Array] = [], pond: Array = [Vector3.ZERO, 0.0]) -> void:
	_solid.route = legs
	if Style.V2["snow"] and SNOW_NEW["land"] and not key.is_empty():
		_solid.snow_land(data, key, openings, pond)
		return
	_solid.land(data)
	if data[2] in ["base", "wall"]:
		return
	var legacy_rim := Shapes._even(Shapes.outline(data[1]), 2.6)
	var legacy_icicle := Parts.cylinder(0.17, 0.0, 1.0, 5)
	for i in legacy_rim.size():
		var long := 0.9 + 0.6 * sin(i * 1.9)
		if long > 0.6:
			_look(legacy_icicle, &"icicle", Parts.at(Vector3(legacy_rim[i].x, float(data[0]) - 0.45 - long * 0.5, legacy_rim[i].y), Vector3(1, long, 1)))


## A hanging spike without a lid: the top is always against the land.
static func _icicle(radius: float, sides: int) -> CylinderMesh:
	var mesh := Parts.cylinder(radius, 0.0, 1.0, sides)
	mesh.cap_top = false
	mesh.cap_bottom = false
	return mesh


## Climbable rock with a snow cap. `base` is the centre of its foot.
func block(base: Vector3, size: Vector3) -> void:
	_solid.solid_box(base + Vector3.UP * size.y * 0.5, size)
	_cast(Parts.box(size - Vector3.ONE * 0.04), Parts.at(base + Vector3.UP * size.y * 0.5))
	if SNOW_NEW["land"]:
		_add_facets(_slate_rock_block(base, size), Parts.MODEL_ALPHA)
		_block_snow(base, size)
		return
	# Four rough faces: a net of points that bulge out a little.
	var facets := Shapes.Facets.new()
	var rows := maxi(roundi(size.y / 1.6), 2)
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI / 2)
		var wide := size.x if face % 2 == 0 else size.z
		var out := (size.z if face % 2 == 0 else size.x) * 0.5
		var net: Array[PackedVector3Array] = []
		for row in rows + 1:
			var line := PackedVector3Array()
			for k in 4:
				var edge := k == 0 or k == 3
				var bulge := 0.02 if edge else 0.02 + 0.13 * absf(sin(row * 2.3 + k * 1.7 + face))
				line.append(base + turn * Vector3((k / 3.0 - 0.5) * wide * 1.02, row * size.y / rows, out + bulge))
			net.append(line)
		for row in rows:
			for k in 3:
				facets.quad(net[row][k], net[row][k + 1], net[row + 1][k + 1], net[row + 1][k], turn * Vector3.BACK, COLORS[&"rock"] * (0.94 + 0.1 * sin(row * 3.1 + k * 2.3 + face)))
	_add_facets(facets)
	_block_snow(base, size)


## Courses of blue-grey stones over a darker backing. The stones stand at most 9 cm out of the solid.
func _slate_rock_block(base: Vector3, size: Vector3) -> Shapes.Facets:
	var facets := Shapes.Facets.new()
	var rows := maxi(roundi(size.y / 0.95), 2)
	var high := size.y / rows
	var tones: Array[Color] = [Color("8797b3"), Color("98a8c3"), Color("7d8ca9"), Color("91a0ba")]
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI / 2)
		var wide := size.x if face % 2 == 0 else size.z
		var out := (size.z if face % 2 == 0 else size.x) * 0.5
		var facing := turn * Vector3.BACK
		var half := wide * 0.5
		facets.quad(base + turn * Vector3(-half, 0, out - 0.02), base + turn * Vector3(half, 0, out - 0.02), base + turn * Vector3(half, size.y, out - 0.02), base + turn * Vector3(-half, size.y, out - 0.02), facing, Color("5b6984"))
		var count := maxi(roundi(wide / 1.4), 1)
		for row in rows:
			var joints := PackedFloat32Array([-half - 0.03])
			var shift := 0.5 if row % 2 == 1 else 0.0
			for k in range(1, count + (1 if row % 2 == 1 else 0)):
				joints.append(-half + wide * (k - shift + 0.2 * sin(row * 2.9 + k * 4.1 + face)) / count)
			joints.append(half + 0.03)
			for k in joints.size() - 1:
				var u0 := joints[k] + 0.03
				var u1 := joints[k + 1] - 0.03
				var v0 := row * high + 0.03 + (0.17 * sin(row * 4.7 + face) if row > 0 else 0.0)
				var v1 := (row + 1) * high - 0.03 + (0.17 * sin((row + 1) * 4.7 + face) if row < rows - 1 else 0.0)
				var deep := out + 0.055 + 0.03 * absf(sin(row * 1.7 + k * 2.3 + face * 3.1))
				var bevel := minf(0.12, (u1 - u0) * 0.2)
				var back: Array[Vector3] = [base + turn * Vector3(u0, v0, out - 0.01), base + turn * Vector3(u1, v0, out - 0.01), base + turn * Vector3(u1, v1, out - 0.01), base + turn * Vector3(u0, v1, out - 0.01)]
				var front: Array[Vector3] = [base + turn * Vector3(u0 + bevel, v0 + bevel, deep), base + turn * Vector3(u1 - bevel, v0 + bevel, deep), base + turn * Vector3(u1 - bevel, v1 - bevel, deep), base + turn * Vector3(u0 + bevel, v1 - bevel, deep)]
				var tone := tones[(row * 3 + k + face) % tones.size()]
				facets.quad(front[0], front[1], front[2], front[3], facing, tone)
				# Light from above: the upper bevel pale, the lower one in shade.
				var shades: Array[Color] = [tone.darkened(0.22), tone.darkened(0.08), tone.lightened(0.22), tone.darkened(0.08)]
				var ways: Array[Vector3] = [Vector3.DOWN, turn * Vector3.RIGHT, Vector3.UP, turn * Vector3.LEFT]
				for edge in 4:
					var next := (edge + 1) % 4
					facets.quad(back[edge], back[next], front[next], front[edge], facing + ways[edge], shades[edge])
	return facets


func _block_snow(base: Vector3, size: Vector3) -> void:
	_look(Parts.box(Vector3(size.x + 0.16, 0.34, size.z + 0.16)), &"snow_smooth" if SNOW_NEW["land"] else &"snow", Parts.at(base + Vector3.UP * (size.y - 0.16)))
	if SNOW_NEW["land"]:
		_snow_drips(base, size)
	for i in 4:
		var angle := TAU * (i + 0.4) / 4.0
		_look(Parts.ball(1.0, 5), &"snow_shade", Parts.at(base + Vector3(sin(angle) * size.x * 0.52, 0.02, cos(angle) * size.z * 0.52), Vector3(0.85, 0.32, 0.85)))


## The snow of the cap hangs down over the edges in uneven tongues.
func _snow_drips(base: Vector3, size: Vector3) -> void:
	var facets := Shapes.Facets.new()
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI / 2)
		var wide := (size.x if face % 2 == 0 else size.z) + 0.2
		var out := (size.z if face % 2 == 0 else size.x) * 0.5 + 0.1
		var parts := maxi(roundi(wide / 0.55), 3)
		var upper := PackedVector3Array()
		var lower := PackedVector3Array()
		for k in parts + 1:
			var u := -wide * 0.5 + wide * k / parts
			var hang := 0.42 + (0.34 * absf(sin(k * 2.6 + face * 1.3)) if k % 2 == 1 else 0.0)
			upper.append(base + turn * Vector3(u, size.y - 0.14, out))
			lower.append(base + turn * Vector3(u, size.y - hang, out))
		for k in parts:
			facets.quad(lower[k], lower[k + 1], upper[k + 1], upper[k], turn * Vector3.BACK, Color("dfe8f5"))
	_add_facets(facets, Parts.MODEL_ALPHA)


func _add_facets(facets: Shapes.Facets, alpha := 1.0) -> void:
	for i in facets.colors.size():
		facets.colors[i].a = alpha
	_solid._add_facets(facets)


## Round snow-covered step.
func step(top: Vector3, radius: float) -> void:
	_solid.solid_prism(top, radius, radius, 0.6)
	_cast(Parts.cylinder(radius * 0.97, radius * 0.5, 1.2, 10), Parts.at(top + Vector3.DOWN * 0.65))
	_look(Parts.cylinder(radius, radius, 0.3, SIDES), &"snow_smooth" if SNOW_NEW["land"] else &"snow", Parts.at(top + Vector3.DOWN * 0.15))
	_look(Parts.cylinder(radius * 0.94, radius * 0.4, 1.0, SIDES), &"rock", Parts.at(top + Vector3.DOWN * 0.8))


# --- Ice ----------------------------------------------------------------------------------------

## Long slab of ice. `top` is the centre of its upper face, `size` its width, height and depth.
func ice_slab(top: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_ice_body(shape, top + Vector3.DOWN * size.y * 0.5)
	_cast(Parts.box(size - Vector3.ONE * 0.1), Parts.at(top + Vector3.DOWN * size.y * 0.5))
	if SNOW_NEW["ice"]:
		# Calm blue sheet with crisp pale bevel and dark ice border so its edge reads clearly.
		var inner := Vector2(size.x - 0.5, size.z - 0.5)
		_look(Parts.box(Vector3(inner.x, 0.1, inner.y)), &"ice", Parts.at(top + Vector3.DOWN * 0.05))
		_look(_bevel_ring(inner, Vector2(size.x, size.z), 0.16), &"ice_scratch", Parts.at(top))
		_look(Parts.box(Vector3(size.x - 0.04, 0.2, size.z - 0.04)), &"ice", Parts.at(top + Vector3.DOWN * 0.26))
		_look(Parts.box(Vector3(size.x - 0.32, maxf(size.y - 0.34, 0.2), size.z - 0.32)), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.34 + maxf(size.y - 0.34, 0.2) * 0.5)))
		_ice_cracks_rect(top, size.x, size.z)
	else:
		_look(Parts.box(Vector3(size.x, 0.3, size.z)), &"ice", Parts.at(top + Vector3.DOWN * 0.15))
		_look(Parts.box(Vector3(size.x - 0.2, size.y - 0.3, size.z - 0.2)), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.3 + (size.y - 0.3) * 0.5)))
		_scratches(top, Vector2(size.x, size.z) * 0.36, int(size.x * size.z / 7.0))
	# Icicles along the two long sides.
	var icicle := _icicle(0.18, 4) if SNOW_NEW["ice"] else Parts.cylinder(0.18, 0.0, 1.0, 5)
	var along_x := size.x > size.z
	var length := maxf(size.x, size.z)
	var spacing := 2.2 if SNOW_NEW["ice"] else 1.3
	for i in int(length / spacing):
		var run := -length * 0.5 + (i + 0.5) * spacing
		var side := (minf(size.x, size.z) * 0.5 - 0.3) * (1.0 if i % 2 == 0 else -1.0)
		var long := 1.0 + 0.6 * sin(i * 2.3)
		var spot := Vector3(run, 0, side) if along_x else Vector3(side, 0, run)
		_look(icicle, &"icicle", Parts.at(top + spot + Vector3.DOWN * (size.y + long * 0.5), Vector3(1, long, 1)))


## Round plate of ice. `height` 0.06 makes a frozen pond that lies on an island; a `standing` one
## reaches straight down to the ground instead of floating.
func ice_disc(top: Vector3, radius: float, height := 0.6, standing := false) -> void:
	var points := PackedVector3Array()
	for i in SIDES:
		var rim := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES)) * radius
		points.append(rim)
		points.append(rim + Vector3.DOWN * maxf(height, 0.3))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_ice_body(shape, top)
	if height > 0.3:
		# Not the frozen pond: it lies flat on the ground.
		var deep := height if standing else height + 0.5
		_cast(Parts.cylinder(radius * 0.96, radius * (0.96 if standing else 0.45), deep, 10), Parts.at(top + Vector3.DOWN * (0.05 + deep * 0.5)))
	if SNOW_NEW["ice"]:
		if height <= 0.14:
			# Frozen pond: flush blue ice sheet with a crisp dark-blue rim and pale bevel separating it from snow.
			_look(Parts.cylinder(radius - 0.24, radius - 0.24, 0.06, SIDES), &"ice", Parts.at(top + Vector3.DOWN * 0.03))
			_look(_pond_rim(radius - 0.26, radius + 0.18), &"", Parts.at(top))
		else:
			_look(Parts.cylinder(radius - 0.26, radius - 0.26, 0.08, SIDES), &"ice", Parts.at(top + Vector3.DOWN * 0.038))
			_look(Parts.cylinder(radius - 0.24, radius, 0.14, SIDES), &"ice_scratch", Parts.at(top + Vector3.DOWN * 0.072))
			_look(Parts.cylinder(radius, radius, minf(height, 0.3) - 0.13, SIDES), &"ice", Parts.at(top + Vector3.DOWN * (0.14 + (minf(height, 0.3) - 0.13) * 0.5)))
	else:
		_look(Parts.cylinder(radius, radius, minf(height, 0.25), SIDES), &"ice", Parts.at(top + Vector3.DOWN * minf(height, 0.25) * 0.5))
	if standing:
		_look(Parts.cylinder(radius * 0.95, radius * 1.02, height - 0.25, SIDES), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.25 + (height - 0.25) * 0.5)))
	elif height > 0.3:
		_look(Parts.cylinder(radius * 0.93, radius * 0.35, height + 0.5, SIDES), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.45 + height * 0.5)))
	if SNOW_NEW["ice"]:
		_ice_cracks_disc(top, radius)
	else:
		_scratches(top, Vector2(radius, radius) * 0.45, maxi(int(radius * radius * 0.45), 3))


func _ice_body(shape: Shape3D, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Game.WORLD
	body.collision_mask = 0
	body.add_to_group(ICE_GROUP)
	var node := CollisionShape3D.new()
	node.shape = shape
	body.add_child(node)
	body.position = pos
	_root.add_child(body)


## The sloped rim from the flat top (size `inner`) down to the outer edge (size `outer`).
static func _bevel_ring(inner: Vector2, outer: Vector2, drop: float) -> ArrayMesh:
	var facets := Shapes.Facets.new()
	var corners: Array[Vector2] = [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var out := Vector3(a.x + b.x, 1.0, a.y + b.y)
		facets.quad(Vector3(a.x * inner.x, 0, a.y * inner.y), Vector3(b.x * inner.x, 0, b.y * inner.y),
			Vector3(b.x * outer.x, -drop, b.y * outer.y), Vector3(a.x * outer.x, -drop, a.y * outer.y), out, Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = facets.verts
	arrays[Mesh.ARRAY_NORMAL] = facets.normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(facets.verts.size()))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Flush pond edge ring separating slippery ice from snow without raising a step.
static func _pond_rim(inner_r: float, outer_r: float) -> ArrayMesh:
	var facets := Kit.Facets.new()
	var mid_r := lerpf(inner_r, outer_r, 0.48)
	var edge_col := COLORS[&"ice_edge"]
	var lip_col := COLORS[&"ice_scratch"]
	var snow_col := Color("b6cbe6")
	for i in SIDES:
		var nxt := (i + 1) % SIDES
		var a0 := TAU * float(i) / float(SIDES)
		var a1 := TAU * float(nxt) / float(SIDES)
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		var i0 := d0 * inner_r + Vector3.DOWN * 0.002
		var i1 := d1 * inner_r + Vector3.DOWN * 0.002
		var m0 := d0 * mid_r + Vector3.DOWN * 0.008
		var m1 := d1 * mid_r + Vector3.DOWN * 0.008
		var o0 := d0 * outer_r + Vector3.DOWN * 0.062
		var o1 := d1 * outer_r + Vector3.DOWN * 0.062
		facets.triangle(i0, m1, m0, lip_col, edge_col, edge_col)
		facets.triangle(i0, i1, m1, lip_col, lip_col, edge_col)
		facets.triangle(m0, o1, o0, edge_col, snow_col, snow_col)
		facets.triangle(m0, m1, o1, edge_col, edge_col, snow_col)
	return facets.mesh()


## Two or three long zig-zag cracks across a rectangular ice field.
func _ice_cracks_rect(top: Vector3, sx: float, sz: float) -> void:
	var along_x := sx > sz
	var length := maxf(sx, sz)
	var width := minf(sx, sz)
	var crack_sets: Array[Array] = [
		[Vector2(-0.38, -0.22), Vector2(-0.10, 0.04), Vector2(0.16, -0.10), Vector2(0.40, 0.14)],
		[Vector2(-0.32, 0.24), Vector2(-0.04, 0.08), Vector2(0.24, 0.28)],
		[Vector2(-0.18, -0.34), Vector2(0.08, -0.16), Vector2(0.32, -0.30)],
	]
	var count := 3 if length >= 10.0 else 2
	for c in count:
		var pts: Array = crack_sets[c]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var pa := Vector3(a.x * length, 0.004, a.y * width) if along_x else Vector3(a.y * width, 0.004, a.x * length)
			var pb := Vector3(b.x * length, 0.004, b.y * width) if along_x else Vector3(b.y * width, 0.004, b.x * length)
			_add_crack_seg(top + pa, top + pb, 0.085)


## Two or three long cracks across a round ice disc or pond.
func _ice_cracks_disc(top: Vector3, radius: float) -> void:
	var crack_sets: Array[Array] = [
		[Vector2(-0.74, -0.20), Vector2(-0.22, 0.06), Vector2(0.28, -0.14), Vector2(0.72, 0.18)],
		[Vector2(-0.56, 0.42), Vector2(-0.12, 0.22), Vector2(0.38, 0.48)],
		[Vector2(-0.42, -0.52), Vector2(0.08, -0.32), Vector2(0.54, -0.44)],
	]
	var count := 3 if radius >= 3.0 else 2
	for c in count:
		var pts: Array = crack_sets[c]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var pa := Vector3(a.x * radius, 0.004, a.y * radius)
			var pb := Vector3(b.x * radius, 0.004, b.y * radius)
			_add_crack_seg(top + pa, top + pb, 0.075)


func _add_crack_seg(from: Vector3, to: Vector3, width: float) -> void:
	var along := to - from
	var length := along.length()
	if length < 0.05:
		return
	var yaw := atan2(-along.z, along.x)
	var mid := (from + to) * 0.5
	_look(_strip(length + 0.04, width), &"ice_streak", Parts.at(mid + Vector3.UP * 0.002, Vector3.ONE, Vector3(0.0, yaw, 0.0)))
	_look(_strip(length + 0.04, width * 0.55), &"ice_scratch", Parts.at(mid + Vector3(0.03, 0.004, 0.03), Vector3.ONE, Vector3(0.0, yaw, 0.0)))


## Flat strip that lies on the ice.
static func _strip(length: float, width: float) -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(length, width)
	return mesh


## Pale skating marks, so that the surface reads as ice even without reflections.
func _scratches(top: Vector3, half: Vector2, count: int) -> void:
	for i in count:
		var spot := Vector3(sin(i * 2.4 + 0.7) * half.x, 0.005, cos(i * 3.7) * half.y)
		var long := 0.75 + 0.55 * absf(sin(i * 1.3))
		_look(Parts.box(Vector3(long, 0.012, 0.08)), &"ice_scratch", Parts.at(top + spot, Vector3.ONE, Vector3(0, 0.6 + 0.5 * sin(i * 5.1), 0)))


# --- The last mountain --------------------------------------------------------------------------

## The mountain that carries the summit: steep dark slate, with white snow on top.
func summit(base: Vector3, top: Vector3, foot: float, neck: float, radius: float) -> void:
	var height := top.y - base.y - 1.0
	_solid.solid_prism(top, radius, radius, 1.2)
	_cast(Parts.cylinder(neck * 0.95, foot * 0.9, height, 9), Parts.at(base + Vector3.UP * height * 0.5))
	_cast(Parts.cylinder(radius * 0.97, neck * 0.95, 3.3, 12), Parts.at(top + Vector3.DOWN * 1.7))
	const RINGS := 6
	const CORNERS := 15
	var rings: Array[PackedVector3Array] = []
	for k in RINGS + 1:
		var ring := PackedVector3Array()
		for i in CORNERS:
			var angle := TAU * (i + 0.5 * (k % 2)) / CORNERS
			var wide := lerpf(foot, neck, k / float(RINGS)) + (0.28 * sin(i * 2.7 + k * 1.9) if k > 0 else 0.3)
			ring.append(base + Vector3(sin(angle) * wide, height * k / RINGS + (0.3 * sin(i * 3.9 + k) if k > 0 and k < RINGS else 0.0), cos(angle) * wide))
		rings.append(ring)
	var facets := Shapes.Facets.new()
	var slate_top := Color("5d6b80") if SNOW_NEW["land"] else COLORS[&"rock"]
	var slate_deep := Color("465166") if SNOW_NEW["land"] else COLORS[&"rock_dark"]
	for k in RINGS:
		for i in CORNERS:
			var next := (i + 1) % CORNERS
			var out := (rings[k][i] - base).slide(Vector3.UP)
			var snowy := not SNOW_NEW["land"] and sin(i * 1.7 + k * 2.6) > 0.45
			var tier_rock := slate_deep.lerp(slate_top, k / float(RINGS))
			var base_color: Color = COLORS[&"snow"] if snowy else tier_rock
			var color: Color = base_color * (0.97 + 0.04 * sin(i * 4.3 + k))
			var dark := color * (0.94 + 0.03 * sin(i * 2.1 + k * 3.0))
			color.a = Parts.MODEL_ALPHA if SNOW_NEW["land"] else 1.0
			dark.a = Parts.MODEL_ALPHA if SNOW_NEW["land"] else 1.0
			if k % 2 == 0:
				facets.tri(rings[k][i], rings[k][next], rings[k + 1][i], out, color, color, color)
				facets.tri(rings[k][next], rings[k + 1][next], rings[k + 1][i], out, dark, dark, dark)
			else:
				facets.tri(rings[k][i], rings[k + 1][next], rings[k + 1][i], out, color, color, color)
				facets.tri(rings[k][i], rings[k][next], rings[k + 1][next], out, dark, dark, dark)
	_add_facets(facets, Parts.MODEL_ALPHA if SNOW_NEW["land"] else 1.0)
	# The mountain stops where its rock is drawn.
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(facets.verts)
	_solid._add_shape(shape, Vector3.ZERO)
	_look(Parts.cylinder(radius * 0.93, neck * 0.98, 2.6, SIDES), &"rock", Parts.at(top + Vector3.DOWN * 1.9))
	_look(Parts.cylinder(radius, radius * 0.97, 0.8, SIDES), &"snow_smooth" if SNOW_NEW["land"] else &"snow", Parts.at(top + Vector3.DOWN * 0.4))
	for i in 12:
		var angle := TAU * i / 12.0
		var rim := Vector3(sin(angle), 0, cos(angle)) * radius * 0.88
		_look(Parts.ball(1.0, 5), &"snow_smooth" if SNOW_NEW["land"] else &"snow", Parts.at(top + rim + Vector3.DOWN * 0.56, Vector3(0.95, 0.46, 0.95)))


## Crown of ice needles around the summit and the Bell Tower landmark on the north crag.
func crown(top: Vector3, radius: float, open_to: float, gap: float) -> void:
	var bell_pair := SnowDecor.model_pair("pass_bell") if SNOW_NEW["beacon"] else [null, null]
	var bell_matt: ArrayMesh = bell_pair[0]
	var bell_glow: ArrayMesh = bell_pair[1]
	var beacon_mesh: ArrayMesh = bell_matt if bell_matt != null else (Parts.model("snow_beacon_wds") if SNOW_NEW["beacon"] else null)
	for i in 13:
		var degrees := open_to + gap + (360.0 - gap * 2.0) * i / 12.0
		var way := Vector3(sin(deg_to_rad(degrees)), 0, cos(deg_to_rad(degrees)))
		# Beside the beacon no needle is drawn, so nothing may stop there.
		if beacon_mesh != null and (i <= 1 or i >= 11):
			continue
		_solid.solid_prism(top + way * radius + Vector3.UP * 3.0, 0.6, 0.6, 3.0)
		var long := 5.4 + 3.4 * (0.5 + 0.5 * sin(i * 2.2 + 0.6))
		if beacon_mesh != null:
			long *= 0.58
		_shard(top + way * radius, 0.75, long, way * 0.16)
	if bell_matt != null:
		var foot := top + Vector3(-2.8, -2.0, -7.8)
		var place := Parts.at(foot, Vector3.ONE, Vector3(0.0, deg_to_rad(-16.0), 0.0))
		_look(SnowDecor.shelf_crag(foot, 3.6, 3.6, 9.5), &"", Transform3D.IDENTITY)
		_cast(Parts.cylinder(3.2, 1.4, 8.5, 7), Parts.at(foot + Vector3.DOWN * 4.5))
		_look(bell_matt, &"", place)
		# Its frame stands on the rim of the summit, where no needle of the crown is.
		_solid.solid_mesh(bell_matt, place)
		if bell_glow != null:
			_bell_glow.append([bell_glow, &"", place])
		Parts.camera_mesh(_root, bell_matt, place, top.y + 0.6)
		_cast(Parts.cylinder(1.4, 2.4, 14.0, 6), Parts.at(foot + Vector3.UP * 7.0))
	elif beacon_mesh != null:
		var foot := top + Vector3(-1.4, -1.8, -6.2)
		var pose := Parts.at(foot, Vector3.ONE * 1.15, Vector3(0.0, -0.14, 0.0))
		_look(beacon_mesh, &"", pose)
		_solid.solid_mesh(beacon_mesh, pose)
		_cast(Parts.cylinder(0.6, 1.7, 13.0, 6), Parts.at(foot + Vector3.UP * 6.5))


func _shard(foot: Vector3, wide: float, long: float, lean: Vector3) -> void:
	var up := (Vector3.UP + lean).normalized()
	var turn := Basis(Quaternion(Vector3.UP, up))
	_look(Parts.cylinder(wide * 0.72, wide, long * 0.68, 6), &"ice", Transform3D(turn, foot + up * (long * 0.34 - 0.2)))
	_look(Parts.cylinder(0.0, wide * 0.72, long * 0.32, 6), &"icicle", Transform3D(turn, foot + up * (long * 0.84 - 0.2)))
	_cast(Parts.cylinder(0.0, wide * 0.8, long * 0.95, 5), Transform3D(turn, foot + up * long * 0.45))


## Group of ice crystals that grow out of the ground.
func crystals(foot: Vector3, size: float) -> void:
	var mesh: ArrayMesh = Parts.model("snow_crystal_wds") if SNOW_NEW["crystals"] else null
	if mesh != null:
		var yaw := fposmod(foot.x * 2.1 + foot.z * 1.3, TAU)
		var pose := Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0))
		_look(mesh, &"", pose)
		_solid.solid_hulls(mesh, pose)
		_cast(Parts.cylinder(0.0, 0.65 * size, 2.6 * size, 5), Parts.at(foot + Vector3.UP * 1.3 * size))
		return
	_solid.solid_prism(foot + Vector3.UP * 2.0 * size, 0.7 * size, 0.7 * size, 2.0 * size)
	_shard(foot, 0.5 * size, 2.9 * size, Vector3(0.08, 0, 0.05))
	_shard(foot + Vector3(0.45, 0, 0.3) * size, 0.34 * size, 1.8 * size, Vector3(0.5, 0, 0.3))
	_shard(foot + Vector3(-0.45, 0, 0.1) * size, 0.3 * size, 1.5 * size, Vector3(-0.55, 0, 0.2))
	_look(Parts.ball(1.0, 7), &"snow", Parts.at(foot, Vector3(1.0, 0.3, 0.9) * size))


## Arch of ice blocks to walk through, `width` wide inside.
func ice_arch(foot: Vector3, width: float, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var reach := width * 0.5 + 0.5
	for s: float in [-1.0, 1.0]:
		_solid.solid_prism(foot + turn * Vector3(reach * s, 2.2, 0), 0.6, 0.6, 2.2)
	var pair := SnowDecor.model_pair("pass_arch") if SNOW_NEW["arch"] else [null, null]
	var pass_mesh: ArrayMesh = pair[0]
	if pass_mesh != null:
		var stretch := width / 5.08
		var place := Parts.at(foot, Vector3(stretch, 1.0, 1.0), Vector3(0.0, yaw, 0.0))
		_look(pass_mesh, &"", place)
		Parts.camera_mesh(_root, pass_mesh, place, foot.y + 2.4)
		_cast(Parts.box(Vector3(width + 1.6, 0.8, 1.2)), Transform3D(turn, foot + Vector3.UP * 5.2))
		return
	var mesh: ArrayMesh = Parts.model("snow_arch_wds") if SNOW_NEW["arch"] else null
	if mesh != null:
		var stretch := width / ARCH_BASE_WIDTH
		var place := Parts.at(foot, Vector3(stretch, 1.0, 1.0), Vector3(0.0, yaw, 0.0))
		_look(mesh, &"", place)
		Parts.camera_mesh(_root, mesh, place, foot.y + 2.4)
		_cast(Parts.box(Vector3(width + 1.6, 0.6, 0.8)), Transform3D(turn, foot + Vector3.UP * 4.0))
		return
	const BLOCKS := 9
	for i in BLOCKS:
		var angle := PI * (i + 0.5) / BLOCKS
		var spot := Vector3(-cos(angle) * reach, 1.3 + sin(angle) * (reach * 0.85), 0)
		var piece := Transform3D(turn * Basis(Vector3.BACK, PI / 2 - angle), foot + turn * spot)
		_look(Parts.box(Vector3(reach * PI / BLOCKS * 0.98, 0.85 + 0.12 * sin(i * 2.6), 1.0)), &"ice" if i % 2 == 0 else &"ice_edge", piece)
		if i > 1 and i < BLOCKS - 2:
			_look(Parts.ball(1.0, 7), &"snow", Parts.at(piece.origin + Vector3.UP * 0.42, Vector3(0.75, 0.26, 0.65)))
	for s: float in [-1.0, 1.0]:
		_look(Parts.box(Vector3(1.0, 1.5, 1.1)), &"ice_edge", Parts.at(foot + turn * Vector3(reach * s, 0.7, 0), Vector3.ONE, Vector3(0, yaw, 0)))
		_look(Parts.ball(1.0, 7), &"snow", Parts.at(foot + turn * Vector3(reach * s, 0, 0), Vector3(1.0, 0.35, 1.0)))
	_cast(Parts.box(Vector3(width + 1.6, 0.6, 0.8)), Transform3D(turn, foot + Vector3.UP * (1.3 + reach * 0.8)))


## Frozen waterfall: a row of long icicles from `a` to `b` that ends about 2 m above the ground,
## so the player can walk through below. No collision.
func ice_curtain(a: Vector3, b: Vector3, drop: float) -> void:
	var count := roundi(a.distance_to(b) / 0.42)
	for i in count + 1:
		var spot := a.lerp(b, i / float(count)) + Vector3(0, 0, 0.18 * sin(i * 2.9))
		var long := drop * (0.66 + 0.34 * sin(i * 1.7) * sin(i * 0.9))
		_look(Parts.cylinder(0.32, 0.03, long, 5), &"icicle" if i % 3 != 0 else &"ice", Parts.at(spot + Vector3.DOWN * long * 0.5))


# --- Decoration ---------------------------------------------------------------------------------

static func _trunk_shadow() -> CylinderMesh:
	var mesh := Parts.cylinder(0.16, 0.22, 1.2, 5)
	mesh.cap_top = false
	mesh.cap_bottom = false
	return mesh


func pine(foot: Vector3, size := 1.0) -> void:
	_solid.solid_box(foot + Vector3.UP * 1.5 * size, Vector3(0.6, 3.0, 0.6) * size)
	var pair := SnowDecor.model_pair("pass_pine_c") if SNOW_NEW["pines"] else [null, null]
	var pass_mesh: ArrayMesh = pair[0]
	if pass_mesh != null:
		var yaw := SnowDecor.wind_yaw(foot, 0.18)
		_look(pass_mesh, &"", Parts.at(foot, Vector3.ONE * size * 1.12, Vector3(0.0, yaw, 0.0)))
		_cast(_trunk_shadow(), Parts.at(foot + Vector3.UP * 0.6 * size, Vector3.ONE * size))
		_cast(Parts.cylinder(0.0, 0.68, 2.2, 6), Parts.at(foot + Vector3.UP * 2.1 * size, Vector3.ONE * size))
		return
	var mesh: ArrayMesh = Parts.model("snow_pine_wds") if SNOW_NEW["pines"] else null
	if mesh != null:
		var yaw := SnowDecor.wind_yaw(foot, 0.18)
		_look(mesh, &"", Parts.at(foot, Vector3(0.86, 1.0, 0.86) * size, Vector3(0.0, yaw, 0.0)))
		_cast(Parts.cylinder(0.2, 0.26, 1.0, 5), Parts.at(foot + Vector3.UP * 0.45 * size, Vector3.ONE * size))
		_cast(Parts.cylinder(0.0, 1.15, 2.8, 6), Parts.at(foot + Vector3.UP * 2.2 * size, Vector3.ONE * size))
		return
	_look(Parts.cylinder(0.2, 0.28, 1.0, 6), &"bark", Parts.at(foot + Vector3.UP * 0.45 * size, Vector3.ONE * size))
	_cast(Parts.cylinder(0.2, 0.26, 1.0, 5), Parts.at(foot + Vector3.UP * 0.45 * size, Vector3.ONE * size))
	for i in 3:
		var radius := 1.45 - i * 0.38
		var middle := 1.35 + i * 0.95
		var key: StringName = &"pine" if i % 2 == 0 else &"pine_light"
		_cast(Parts.cylinder(0.0, radius * 0.93, 1.4, 8), Parts.at(foot + Vector3.UP * (middle - 0.05) * size, Vector3.ONE * size))
		_look(Parts.cylinder(0.0, radius, 1.5, 8), key, Parts.at(foot + Vector3.UP * middle * size, Vector3.ONE * size))
		_look(Parts.cylinder(0.0, radius * 0.80, 1.2, 8), &"snow_smooth", Parts.at(foot + Vector3.UP * (middle + 0.24) * size, Vector3.ONE * size))


func rock(foot: Vector3, radius: float, height: float) -> void:
	var big := height >= 2.1 or radius >= 1.4
	var pair := SnowDecor.model_pair("pass_rock_a" if big else "pass_rock_b") if SNOW_NEW["boulders"] else [null, null]
	var pass_mesh: ArrayMesh = pair[0]
	if pass_mesh != null:
		var yaw := SnowDecor.wind_yaw(foot, 0.28)
		var fit := Vector3(radius / 1.55, height / 2.6, radius / 1.35) if big else Vector3(radius / 0.88, height / 1.32, radius / 0.72)
		var pose := Parts.at(foot, fit, Vector3(0.0, yaw, 0.0))
		_look(pass_mesh, &"", pose)
		_solid.solid_hulls(pass_mesh, pose)
		_cast(Parts.ball(1.0, 5), Parts.at(foot + Vector3.UP * height * 0.45, Vector3(radius * 0.85, height * 0.52, radius * 0.85)))
		return
	_solid.solid_prism(foot + Vector3.UP * height, radius * 0.8, radius * 0.8, height)
	var mesh: ArrayMesh = Parts.model("snow_boulder_wds") if SNOW_NEW["boulders"] else null
	if mesh != null:
		var yaw := SnowDecor.wind_yaw(foot, 0.28)
		_look(mesh, &"", Parts.at(foot, Vector3(radius, height, radius), Vector3(0.0, yaw, 0.0)))
		_cast(Parts.ball(1.0, 6), Parts.at(foot + Vector3.UP * height * 0.45, Vector3(radius * 0.9, height * 0.55, radius * 0.9)))
		return
	_look(Parts.ball(1.0, 7), &"rock", Parts.at(foot + Vector3.UP * height * 0.35, Vector3(radius, height * 0.62, radius)))
	_cast(Parts.ball(1.0, 6), Parts.at(foot + Vector3.UP * height * 0.45, Vector3(radius * 0.9, height * 0.55, radius * 0.9)))
	_look(Parts.ball(1.0, 8), &"snow_smooth" if SNOW_NEW["land"] else &"snow", Parts.at(foot + Vector3.UP * height * 0.72, Vector3(radius * 0.78, height * 0.32, radius * 0.78)))


func snowman(foot: Vector3, yaw := 0.0) -> void:
	_solid.solid_prism(foot + Vector3.UP * 1.9, 0.6, 0.6, 1.9)
	for part: Vector2 in [Vector2(0.72, 0.6), Vector2(0.5, 1.45), Vector2(0.36, 2.1)]:
		_cast(Parts.ball(part.x, 5), Parts.at(foot + Vector3.UP * part.y))
	var mesh: ArrayMesh = Parts.model("snowman_wds") if SNOW_NEW["snowman"] else null
	if mesh != null:
		_look(mesh, &"", Parts.at(foot, Vector3.ONE, Vector3(0.0, yaw, 0.0)))
		return
	var turn := Basis(Vector3.UP, yaw)
	_look(Parts.ball(0.75, 10), &"snow_smooth", Parts.at(foot + Vector3.UP * 0.6))
	_look(Parts.ball(0.52, 10), &"snow_smooth", Parts.at(foot + Vector3.UP * 1.45))
	_look(Parts.ball(0.38, 10), &"snow_smooth", Parts.at(foot + Vector3.UP * 2.1))
	_look(Parts.cylinder(0.42, 0.46, 0.2, 10), &"scarf", Parts.at(foot + Vector3.UP * 1.82))
	_look(Parts.cylinder(0.36, 0.4, 0.1, 10), &"coal", Parts.at(foot + Vector3.UP * 2.42))
	_look(Parts.cylinder(0.25, 0.25, 0.35, 10), &"coal", Parts.at(foot + Vector3.UP * 2.6))
	var nose := Parts.cylinder(0.0, 0.08, 0.45, 6)
	_look(nose, &"carrot", Parts.at(foot + turn * Vector3(0, 2.08, 0.55), Vector3.ONE, Vector3(PI / 2, yaw, 0)))
	for spot: Vector3 in [Vector3(-0.14, 2.2, 0.34), Vector3(0.14, 2.2, 0.34), Vector3(0, 1.6, 0.5), Vector3(0, 1.35, 0.52)]:
		_look(Parts.ball(0.055, 6), &"coal", Parts.at(foot + turn * spot))


## Log cabin. The door looks along +Z turned by `yaw`.
func cabin(foot: Vector3, yaw: float) -> void:
	# The camp cabin is the narrower model: each is as solid as it is drawn.
	var narrow := foot.x > -20.0 and foot.z < -40.0
	var walls := Vector3(3.44, 2.7, 3.44) if narrow else Vector3(4.38, 2.7, 3.5)
	_solid.solid_turned(foot + Vector3.UP * walls.y * 0.5, walls, yaw)
	var half := Vector2(2.0, 1.94) if narrow else Vector2(2.46, 1.94)
	var eaves := 1.94 if narrow else 2.04
	var ridge := 5.26 if narrow else 4.3
	var points := PackedVector3Array()
	for z: float in [-half.y, half.y]:
		points.append_array(PackedVector3Array([Vector3(-half.x, eaves, z), Vector3(half.x, eaves, z), Vector3(0, ridge, z)]))
	var roof := ConvexPolygonShape3D.new()
	roof.points = points
	_solid._add_shape(roof, foot)
	(_solid._body.get_child(_solid._body.get_child_count() - 1) as Node3D).rotation.y = yaw
	var xform := Parts.at(foot, Vector3.ONE, Vector3(0, yaw, 0))
	var model_id := "pass_cabin_b" if narrow else "pass_cabin_a"
	if SNOW_NEW["cabin"] and SnowDecor.add_model(_pieces, _glow_pieces, model_id, xform) != null:
		_cast(Parts.box(Vector3(3.8, 3.2, 3.6)), Parts.at(foot + Vector3.UP * 1.6, Vector3.ONE, Vector3(0, yaw, 0)))
		return
	if SNOW_NEW["cabin"] and _solid.prop("snow_cabin_wds", xform):
		return
	if not _solid.prop("snow_cabin", xform):
		_look(Parts.box(Vector3(4.2, 2.7, 3.6)), &"bark", Parts.at(foot + Vector3.UP * 1.35, Vector3.ONE, Vector3(0, yaw, 0)))
		_look(Parts.cylinder(0.1, 3.2, 1.8, 4), &"snow", Parts.at(foot + Vector3.UP * 3.5, Vector3.ONE, Vector3(0, yaw + PI / 4, 0)))


## Small models without collision (fences, markers).
func prop(model_name: String, foot: Vector3, yaw: float, size := 1.0) -> void:
	if model_name == "fence" or model_name == "pass_fence":
		var xf := Parts.at(foot, Vector3(size, size * 0.94, size), Vector3(0.0, yaw, 0.0))
		if SnowDecor.add_model(_pieces, _glow_pieces, "pass_fence", xf) != null:
			return
	elif model_name.begins_with("pass_"):
		var xf := Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0))
		if SnowDecor.add_model(_pieces, _glow_pieces, model_name, xf) != null:
			return
	var chosen := model_name
	if model_name == "hub_lamp" and SNOW_NEW["lamps"] and Parts.model("snow_lamp_wds") != null:
		chosen = "snow_lamp_wds"
	_solid.prop(chosen, Parts.at(foot, Vector3.ONE * size, Vector3(0, yaw, 0)))


## Low kerb stones as the edge of a way: [middle on the ground, yaw, size]. Looks only: they have no
## collision, so they are low enough for feet to pass over. Two tones for the sides, one for the top.
static func edge_mesh(blocks: Array[Array], sides: Array[Color], cap: Color) -> ArrayMesh:
	var facets := Shapes.Facets.new()
	for block_data in blocks:
		var turn := Basis(Vector3.UP, block_data[1])
		var half: Vector3 = block_data[2] * 0.5
		var rings: Array[PackedVector3Array] = []
		for level: Array in [[-0.1, 1.0], [half.y * 1.45, 0.94], [half.y * 2.0, 0.74]]:
			var ring := PackedVector3Array()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				ring.append(block_data[0] + turn * Vector3(corner.x * half.x * lerpf(1.0, level[1], 0.6), level[0], corner.y * half.z * level[1]))
			rings.append(ring)
		for i in 4:
			var next := (i + 1) % 4
			var out: Vector3 = (rings[0][i] + rings[0][next]) * 0.5 - block_data[0]
			facets.quad(rings[0][i], rings[0][next], rings[1][next], rings[1][i], out, sides[i % 2])
			facets.quad(rings[1][i], rings[1][next], rings[2][next], rings[2][i], out + Vector3.UP, cap)
		facets.quad(rings[2][0], rings[2][1], rings[2][2], rings[2][3], Vector3.UP, cap)
	return Parts._colored_mesh(facets.verts, facets.normals, facets.colors, PackedInt32Array(range(facets.verts.size())))


## Places for edge_mesh along both sides of the legs that lie at height `y`, never on another leg.
## `free` says whether a place is still empty.
static func edge_places(legs: Array[PackedVector3Array], y: float, free: Callable) -> Array[Array]:
	var own: Array[PackedVector3Array] = []
	for leg in legs:
		if absf(leg[0].y - y) < 0.15 or absf(leg[1].y - y) < 0.15:
			own.append(leg)
	var blocks: Array[Array] = []
	for leg in own:
		var along := Vector3(leg[1].x - leg[0].x, 0, leg[1].z - leg[0].z)
		var side := along.normalized().cross(Vector3.UP)
		for i in int(along.length() / EDGE_STEP) + 1:
			for s: float in [-1.0, 1.0]:
				var spot := Vector3(leg[0].x, y, leg[0].z) + along.normalized() * (i + 0.5) * EDGE_STEP + side * s * EDGE_OUT
				if own.any(func(other: PackedVector3Array) -> bool: return off_line(spot, other[0], other[1]) < EDGE_OUT - 0.1):
					continue
				if not free.call(spot) or blocks.any(func(other: Array) -> bool: return other[0].distance_to(spot) < EDGE_STEP * 0.72):
					continue
				blocks.append(edge_block(spot, atan2(-along.z, along.x)))
	return blocks


static func edge_block(spot: Vector3, yaw: float) -> Array:
	var mix := absf(sin(spot.x * 12.9 + spot.z * 78.2))
	return [spot, yaw + (mix - 0.5) * 0.35, Vector3(0.95 + mix * 0.3, 0.09 + 0.045 * fposmod(mix * 7.0, 1.0), 0.34 + 0.1 * mix)]


## Distance from this place to the line from `a` to `b`, seen from above.
static func off_line(spot: Vector3, a: Vector3, b: Vector3) -> float:
	var flat := Vector2(spot.x, spot.z)
	return flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2(a.x, a.z), Vector2(b.x, b.z)))


func edge_blocks(blocks: Array[Array]) -> void:
	if not blocks.is_empty():
		_look(edge_mesh(blocks, EDGE_ICE, EDGE_SNOW), &"", Transform3D.IDENTITY)


## Faceted snow shelf mesh (for far shelves in sections or in Backdrop).
static func far_shelf_pieces(top: Vector3, radius: float, yaw: float, haze_mix := 0.0) -> Array[Array]:
	var out: Array[Array] = []
	var turn := Basis(Vector3.UP, yaw)
	var scale_xz := Vector3(1.0, 1.0, 0.8)
	var facets := Kit.Facets.new()
	var sides := 8
	var top_ring := PackedVector3Array()
	var lip_ring := PackedVector3Array()
	var mid_ring := PackedVector3Array()
	var tip_ring := PackedVector3Array()
	for i in sides:
		var ang := TAU * i / sides
		var dir := turn * Vector3(sin(ang) * scale_xz.x, 0.0, cos(ang) * scale_xz.z)
		var jitter := 0.94 + 0.10 * sin(i * 2.3 + top.x)
		top_ring.append(top + dir * radius * jitter)
		lip_ring.append(top + dir * radius * (jitter + 0.04) + Vector3.DOWN * 0.55)
		mid_ring.append(top + dir * radius * 0.62 * jitter + Vector3.DOWN * (0.65 + radius * 0.42))
		tip_ring.append(top + dir * radius * 0.14 + Vector3.DOWN * (0.75 + radius * 0.98))
	var haze := Color("b8dafa")
	var snow_col := Color("e6edf5").lerp(haze, haze_mix)
	var lip_col := Color("aec6e8").lerp(haze, haze_mix)
	var slate_hi := Color("5d6b80").lerp(haze, haze_mix)
	var slate_lo := Color("465166").lerp(haze, haze_mix)
	snow_col.a = Parts.MODEL_ALPHA
	lip_col.a = Parts.MODEL_ALPHA
	slate_hi.a = Parts.MODEL_ALPHA
	slate_lo.a = Parts.MODEL_ALPHA
	for i in range(1, sides - 1):
		facets.triangle(top_ring[0], top_ring[i + 1], top_ring[i], snow_col, snow_col, snow_col)
		facets.triangle(tip_ring[0], tip_ring[i], tip_ring[i + 1], slate_lo, slate_lo, slate_lo)
	for i in sides:
		var nxt := (i + 1) % sides
		var shade := 0.94 + 0.08 * sin(i * 3.1)
		facets.triangle(top_ring[i], lip_ring[nxt], lip_ring[i], snow_col, lip_col, lip_col)
		facets.triangle(top_ring[i], top_ring[nxt], lip_ring[nxt], snow_col, snow_col, lip_col)
		var hi := slate_hi * shade
		var lo := slate_lo * shade
		hi.a = Parts.MODEL_ALPHA
		lo.a = Parts.MODEL_ALPHA
		var mid_c := hi.lerp(lo, 0.5)
		facets.triangle(lip_ring[i], mid_ring[nxt], mid_ring[i], hi, mid_c, mid_c)
		facets.triangle(lip_ring[i], lip_ring[nxt], mid_ring[nxt], hi, hi, mid_c)
		facets.triangle(mid_ring[i], tip_ring[nxt], tip_ring[i], mid_c, lo, lo)
		facets.triangle(mid_ring[i], mid_ring[nxt], tip_ring[nxt], mid_c, mid_c, lo)
	out.append([facets.mesh(), &"", Transform3D.IDENTITY])
	var pine_small: ArrayMesh = SnowDecor.model_pair("pass_pine_c")[0]
	var legacy_pine := Parts.model("snow_pine_far_wds")
	if legacy_pine == null:
		legacy_pine = Parts.model("snow_pine_wds")
	for spot: Array in [[Vector3(-0.72, 0, -0.42), 1.05], [Vector3(-0.35, 0, -0.62), 0.85], [Vector3(0.78, 0, 0.12), 0.95], [Vector3(0.12, 0, -0.58), 0.80]]:
		var foot := top + turn * ((spot[0] as Vector3) * radius)
		var size: float = spot[1]
		var chosen := pine_small if pine_small != null else legacy_pine
		if chosen != null:
			out.append([chosen, &"", Parts.at(foot, Vector3.ONE * size * (1.9 if chosen == pine_small else 1.0), Vector3(0.0, SnowDecor.wind_yaw(foot, 0.15), 0.0))])
		else:
			for i in 2:
				out.append([Parts.cylinder(0.0, 1.5 - i * 0.45, 2.0, 6), &"pine", Parts.at(foot + Vector3.UP * (1.2 + i * 1.3) * size, Vector3.ONE * size)])
				out.append([Parts.cylinder(0.0, 1.1 - i * 0.35, 1.45, 6), &"snow_smooth", Parts.at(foot + Vector3.UP * (1.56 + i * 1.3) * size, Vector3.ONE * size)])
	return out


## Piece of land in the distance, out of reach and without collision: a frozen pond, pines and,
## if wanted, a cabin.
func far_shelf(top: Vector3, radius: float, with_cabin: bool, yaw := 0.0) -> void:
	var turn := Basis(Vector3.UP, yaw)
	if SNOW_NEW["far"]:
		for piece: Array in far_shelf_pieces(top, radius, yaw):
			_look(piece[0], piece[1], piece[2])
	else:
		_look(Parts.cylinder(radius, radius * 1.02, 0.8, 11), &"snow", Parts.at(top + Vector3.DOWN * 0.4, Vector3(1, 1, 0.8), Vector3(0, yaw, 0)))
		_look(Parts.cylinder(radius * 0.96, radius * 0.5, radius * 0.55, 9), &"rock", Parts.at(top + Vector3.DOWN * (0.6 + radius * 0.27), Vector3(1, 1, 0.8), Vector3(0, yaw, 0)))
		_look(Parts.cylinder(radius * 0.5, 0.0, radius * 0.6, 7), &"rock_dark", Parts.at(top + Vector3.DOWN * (0.6 + radius * 0.85), Vector3(1, 1, 0.8), Vector3(0, yaw, 0)))
		for spot: Array in [[Vector3(-0.72, 0, -0.42), 1.5], [Vector3(-0.35, 0, -0.62), 1.15], [Vector3(0.78, 0, 0.12), 1.3], [Vector3(0.12, 0, -0.58), 0.9]]:
			var foot := top + turn * ((spot[0] as Vector3) * radius)
			var size: float = spot[1]
			for i in 2:
				_look(Parts.cylinder(0.0, 1.5 - i * 0.45, 2.0, 6), &"pine", Parts.at(foot + Vector3.UP * (1.2 + i * 1.3) * size, Vector3.ONE * size))
				_look(Parts.cylinder(0.0, 1.1 - i * 0.35, 1.45, 6), &"snow_smooth", Parts.at(foot + Vector3.UP * (1.56 + i * 1.3) * size, Vector3.ONE * size))
	var pond := Parts.model("snow_pond")
	if pond:
		_look(pond, &"", Parts.at(top + turn * Vector3(-radius * 0.28, 0.02, radius * 0.18), Vector3(0.85, 1, 0.85), Vector3(0, yaw, 0)))
	if with_cabin:
		var cabin_xform := Parts.at(top + turn * Vector3(radius * 0.42, 0, -radius * 0.2), Vector3.ONE * 1.1, Vector3(0, yaw, 0))
		if SNOW_NEW["cabin"] and SnowDecor.add_model(_pieces, _glow_pieces, "pass_cabin_a", cabin_xform, true) != null:
			return
		var cabin_model: ArrayMesh = Parts.model("snow_cabin_wds") if SNOW_NEW["cabin"] else null
		if cabin_model == null:
			cabin_model = Parts.model("snow_cabin")
		if cabin_model:
			_look(cabin_model, &"", cabin_xform)


## Warm light in the snow before the door of each cabin ([foot, yaw, size]). One mesh for all.
static func window_light(places: Array[Array]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for place in places:
		var base := Parts.at(place[0], Vector3.ONE * place[2], Vector3(0, place[1], 0))
		_glow(tool, base * Parts.at(Vector3(-0.3, 0.05, 2.35), Vector3(2.4, 1.5, 1.0), Vector3(-PI / 2, 0, 0)), Color(1.0, 0.68, 0.26, 0.48))
	var mesh := tool.commit()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, paint)
	return mesh


## Round patch that fades to nothing at its rim, one unit in radius, facing +Z.
static func _glow(tool: SurfaceTool, xform: Transform3D, color: Color) -> void:
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		tool.set_color(color)
		tool.add_vertex(xform.origin)
		tool.set_color(Color(color, 0.0))
		tool.add_vertex(xform * Vector3(sin(a), cos(a), 0))
		tool.set_color(Color(color, 0.0))
		tool.add_vertex(xform * Vector3(sin(b), cos(b), 0))


## Snow hut. The door looks along +Z turned by `yaw`. Solid all the way through.
func igloo(foot: Vector3, radius: float, yaw := 0.0) -> void:
	# The collision follows the dome: rings of [radius, height] in units of `radius`.
	var points := PackedVector3Array()
	for ring: Vector2 in [Vector2(0.9, 0.0), Vector2(0.9, 0.3), Vector2(0.62, 0.65), Vector2(0.3, 0.8)]:
		for i in SIDES:
			var a := TAU * i / SIDES
			points.append(Vector3(cos(a) * ring.x, ring.y, sin(a) * ring.x) * radius)
	var dome := ConvexPolygonShape3D.new()
	dome.points = points
	_solid._add_shape(dome, foot)
	_cast(Parts.ball(radius * 0.96, 8), Parts.at(foot))
	var mesh: ArrayMesh = Parts.model("igloo_wds") if SNOW_NEW["igloo"] else null
	if mesh != null:
		var pose := Parts.at(foot, Vector3.ONE * radius, Vector3(0.0, yaw, 0.0))
		_look(mesh, &"", pose)
		# The entrance tunnel; the dome has its rings above.
		_solid.solid_hulls(mesh, pose, 0.8, 1.5)
		return
	var out := Basis(Vector3.UP, yaw) * Vector3.BACK
	_look(Parts.ball(radius, 14), &"snow", Parts.at(foot))
	for i in 2:
		var ring_height := radius * (0.3 + i * 0.32)
		var ring := sqrt(radius * radius - ring_height * ring_height) + 0.02
		_look(Parts.cylinder(ring, ring, 0.07, 14), &"snow_shade", Parts.at(foot + Vector3.UP * ring_height))
	_look(Parts.cylinder(0.75, 0.75, 1.2, 10), &"snow_shade", Parts.at(foot + out * radius * 0.85 + Vector3.UP * 0.2, Vector3.ONE, Vector3(PI / 2, yaw, 0)))
	_look(Parts.cylinder(0.52, 0.52, 0.1, 10), &"coal", Parts.at(foot + out * (radius * 0.85 + 0.58) + Vector3.UP * 0.2, Vector3.ONE, Vector3(PI / 2, yaw, 0)))


## Mesh of a cracked ice floe plate (things/crumble_plate.gd), walkable top at y = 0.
static func plate_mesh(size: float) -> ArrayMesh:
	var pair := SnowDecor.model_pair("pass_floe") if SNOW_NEW["plates"] else [null, null]
	var floe_mesh: ArrayMesh = pair[0]
	if floe_mesh != null:
		var scale_xz := size / 2.84
		var scale_y := 0.70
		var xform := Parts.at(Vector3(0.0, -0.50 * scale_y, 0.0), Vector3(scale_xz, scale_y, scale_xz))
		return merge([[floe_mesh, &"", xform]])
	var pieces: Array[Array] = [
		[Parts.box(Vector3(size, 0.22, size)), &"snow_shade", Parts.at(Vector3.DOWN * 0.11)],
		[Parts.box(Vector3(size * 0.86, 0.3, size * 0.86)), &"rock", Parts.at(Vector3.DOWN * 0.34)],
	]
	var crack_key: StringName = &"crack" if SNOW_NEW["plates"] else &"rock_dark"
	var crack_width := 0.14 if SNOW_NEW["plates"] else 0.10
	var bends: Array[Vector2] = [Vector2(-0.48, -0.3), Vector2(-0.2, -0.12), Vector2(-0.1, 0.14), Vector2(0.16, 0.02), Vector2(0.26, 0.26), Vector2(0.48, 0.3)]
	for flip: float in [1.0, -1.0]:
		for i in bends.size() - 1:
			var a := bends[i] * size
			var b := bends[i + 1] * size
			var from := Vector3(a.x, 0.005, a.y * flip)
			var to := Vector3(b.x, 0.005, b.y * flip)
			var along := to - from
			pieces.append([Parts.box(Vector3(along.length() + 0.08, 0.016, crack_width)), crack_key, Parts.at((from + to) * 0.5, Vector3.ONE, Vector3(0, atan2(-along.z, along.x), 0))])
	return merge(pieces)
