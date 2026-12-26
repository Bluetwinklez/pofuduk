extends RefCounted
## Builds one section of the snow level. Collision comes from level_parts.gd; the looks are
## snow-coloured and merged into one mesh per section with at most two surfaces: everything that
## is matt (colours in the vertices, one material) and everything that is ice (shiny material).
## Looks (*_visual functions) and collision are separate, as in level_parts.gd.

const Parts := preload("res://scripts/level_parts.gd")
const Shapes := preload("res://scripts/levels/parts_meadow.gd")

## Solid bodies in this group are slippery for the player (see player.gd).
const ICE_GROUP := &"ice"
## With MODEL_ALPHA: smooth things on which the world shader draws no rock or snow detail.
const COLORS := {
	&"snow": Color(0.85, 0.84, 0.90),
	&"snow_smooth": Color(0.85, 0.84, 0.90, Parts.MODEL_ALPHA),
	&"snow_shade": Color(0.66, 0.76, 0.90),
	&"rock": Color(0.52, 0.51, 0.64),
	&"rock_dark": Color(0.36, 0.36, 0.51),
	&"pine": Color(0.08, 0.42, 0.27, Parts.MODEL_ALPHA),
	&"pine_light": Color(0.12, 0.50, 0.31, Parts.MODEL_ALPHA),
	&"bark": Color(0.42, 0.29, 0.25, Parts.MODEL_ALPHA),
	&"coal": Color(0.13, 0.13, 0.19, Parts.MODEL_ALPHA),
	&"carrot": Color(0.98, 0.52, 0.16, Parts.MODEL_ALPHA),
	&"scarf": Color(0.88, 0.22, 0.30, Parts.MODEL_ALPHA),
	&"ice": Color(0.20, 0.76, 0.91),
	&"ice_edge": Color(0.12, 0.58, 0.84),
	&"ice_scratch": Color(0.80, 0.98, 1.0),
	&"icicle": Color(0.66, 0.89, 1.0),
	&"far_rock": Color(0.47, 0.49, 0.88),
	&"far_snow": Color(0.88, 0.94, 1.0),
}
const ICE_KEYS: Array[StringName] = [&"ice", &"ice_edge", &"ice_scratch", &"icicle"]
const SIDES := 14
## Kerb stones along the way: distance from its middle, and from one to the next.
const EDGE_OUT := 1.95
const EDGE_STEP := 1.45
## The kerb stones along the way: two tones of ice for the sides, snow on top.
const EDGE_ICE: Array[Color] = [Color(0.50, 0.70, 0.93, Parts.MODEL_ALPHA), Color(0.60, 0.79, 0.96, Parts.MODEL_ALPHA)]
const EDGE_SNOW := Color(0.88, 0.89, 0.95, Parts.MODEL_ALPHA)

static var _matt: StandardMaterial3D
static var _shiny: StandardMaterial3D


## Islands with free shapes (see parts_meadow.gd) in snow and blue rock.
class Land extends "res://scripts/levels/parts_meadow.gd":
	func _init(parent: Node3D, section_name: String) -> void:
		super(parent, section_name)
		earth = Color(0.60, 0.58, 0.72)
		earth_dark = Color(0.50, 0.49, 0.65)
		rock = Color(0.45, 0.44, 0.60)
		rock_dark = Color(0.30, 0.34, 0.50)
		skirt_light = Color(0.86, 0.86, 0.92)
		skirt_dark = Color(0.70, 0.79, 0.92)

	## Fresh snow with soft blue hollows; the way is trodden snow.
	func _grass_color(noise: FastNoiseLite, point: Vector3, top: Vector3, reach: float) -> Color:
		var color := Color(0.84, 0.83, 0.89)
		var patch := noise.get_noise_2d(point.x, point.z)
		color = color.lerp(Color(0.73, 0.79, 0.91), smoothstep(0.05, 0.3, patch))
		color = color.lerp(Color(0.88, 0.87, 0.92), smoothstep(0.8, 1.0, reach))
		var flat := Vector2(point.x, point.z)
		var nearest := 100.0
		for leg in route:
			if absf(leg[0].y - top.y) < 0.15 or absf(leg[1].y - top.y) < 0.15:
				nearest = minf(nearest, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z))))
		return color.lerp(Color(0.70, 0.71, 0.83), (1.0 - smoothstep(0.75, 1.5, nearest)) * 0.8)


var _root: Node3D
var _solid: Land
var _pieces: Array[Array] = []
## Simple stand-ins that cast the shadows (see level_parts.gd, use_shadow_proxy).
var _shadows: Array[Array] = []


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
	Parts.use_shadow_proxy(_root, instance, _shadows)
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
		mesh.surface_set_material(0, matt())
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

## One piece of land, data as in parts_meadow.gd. Icicles hang from the edge.
func land(data: Array, legs: Array[PackedVector3Array]) -> void:
	_solid.route = legs
	_solid.land(data)
	if data[2] in ["base", "wall"]:
		return
	var rim := Shapes._even(Shapes.outline(data[1]), 2.6)
	var icicle := Parts.cylinder(0.17, 0.0, 1.0, 5)
	for i in rim.size():
		var long := 0.9 + 0.6 * sin(i * 1.9)
		if long > 0.6:
			_look(icicle, &"icicle", Parts.at(Vector3(rim[i].x, data[0] - 0.45 - long * 0.5, rim[i].y), Vector3(1, long, 1)))


## Climbable rock with a snow cap. `base` is the centre of its foot.
func block(base: Vector3, size: Vector3) -> void:
	_solid.solid_box(base + Vector3.UP * size.y * 0.5, size)
	_cast(Parts.box(size - Vector3.ONE * 0.04), Parts.at(base + Vector3.UP * size.y * 0.5))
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
	_look(Parts.box(Vector3(size.x + 0.16, 0.4, size.z + 0.16)), &"snow", Parts.at(base + Vector3.UP * (size.y - 0.185)))
	for i in 6:
		var angle := TAU * (i + 0.3) / 6.0
		_look(Parts.ball(1.0, 6), &"snow", Parts.at(base + Vector3(sin(angle) * size.x * 0.5, size.y - 0.36, cos(angle) * size.z * 0.5), Vector3(0.55, 0.32, 0.55)))
		_look(Parts.ball(1.0, 6), &"snow_shade", Parts.at(base + Vector3(sin(angle) * size.x * 0.55, 0.02, cos(angle) * size.z * 0.55), Vector3(0.9, 0.35, 0.9)))


func _add_facets(facets: Shapes.Facets) -> void:
	for i in facets.colors.size():
		facets.colors[i].a = 1.0
	_solid._add_facets(facets)


## Round snow-covered step.
func step(top: Vector3, radius: float) -> void:
	_solid.solid_prism(top, radius, radius, 0.6)
	_cast(Parts.cylinder(radius * 0.97, radius * 0.5, 1.2, 10), Parts.at(top + Vector3.DOWN * 0.65))
	_look(Parts.cylinder(radius, radius, 0.3, SIDES), &"snow", Parts.at(top + Vector3.DOWN * 0.15))
	_look(Parts.cylinder(radius * 0.94, radius * 0.4, 1.0, SIDES), &"rock", Parts.at(top + Vector3.DOWN * 0.8))


# --- Ice ----------------------------------------------------------------------------------------

## Long slab of ice. `top` is the centre of its upper face, `size` its width, height and depth.
func ice_slab(top: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_ice_body(shape, top + Vector3.DOWN * size.y * 0.5)
	_look(Parts.box(Vector3(size.x, 0.3, size.z)), &"ice", Parts.at(top + Vector3.DOWN * 0.15))
	_cast(Parts.box(size - Vector3.ONE * 0.1), Parts.at(top + Vector3.DOWN * size.y * 0.5))
	_look(Parts.box(Vector3(size.x - 0.2, size.y - 0.3, size.z - 0.2)), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.3 + (size.y - 0.3) * 0.5)))
	_scratches(top, Vector2(size.x, size.z) * 0.36, int(size.x * size.z / 7.0))
	# Icicles along the two long sides.
	var icicle := Parts.cylinder(0.2, 0.0, 1.0, 5)
	var along_x := size.x > size.z
	var length := maxf(size.x, size.z)
	for i in int(length / 1.3):
		var run := -length * 0.5 + (i + 0.5) * 1.3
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
	_look(Parts.cylinder(radius, radius, minf(height, 0.25), SIDES), &"ice", Parts.at(top + Vector3.DOWN * minf(height, 0.25) * 0.5))
	if standing:
		_look(Parts.cylinder(radius * 0.95, radius * 1.02, height - 0.25, SIDES), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.25 + (height - 0.25) * 0.5)))
	elif height > 0.3:
		_look(Parts.cylinder(radius * 0.93, radius * 0.35, height + 0.5, SIDES), &"ice_edge", Parts.at(top + Vector3.DOWN * (0.45 + height * 0.5)))
	_scratches(top, Vector2(radius, radius) * 0.6, int(radius * radius * 0.45))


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


## Pale skating marks, so that the surface reads as ice even without reflections.
func _scratches(top: Vector3, half: Vector2, count: int) -> void:
	for i in count:
		var spot := Vector3(sin(i * 2.4 + 0.7) * half.x, 0.004, cos(i * 3.7) * half.y)
		var long := 0.7 + 0.5 * absf(sin(i * 1.3))
		_look(Parts.box(Vector3(long, 0.012, 0.07)), &"ice_scratch", Parts.at(top + spot, Vector3.ONE, Vector3(0, 0.6 + 0.5 * sin(i * 5.1), 0)))


# --- The last mountain --------------------------------------------------------------------------

## The mountain that carries the summit: steep, rough, with snow on its ledges. `top` is the
## ground of the summit, `foot` the radius at the bottom, `neck` the one under the top.
func summit(base: Vector3, top: Vector3, foot: float, neck: float, radius: float) -> void:
	var height := top.y - base.y - 1.0
	var hull := PackedVector3Array()
	for i in SIDES:
		var way := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES))
		hull.append(way * foot * 0.97)
		hull.append(way * neck + Vector3.UP * height)
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	_solid._add_shape(shape, base)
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
	for k in RINGS:
		for i in CORNERS:
			var next := (i + 1) % CORNERS
			var out := (rings[k][i] - base).slide(Vector3.UP)
			var snowy := sin(i * 1.7 + k * 2.6) > 0.45
			var color: Color = (COLORS[&"snow"] if snowy else COLORS[&"rock"]) * (0.95 + 0.08 * sin(i * 4.3 + k))
			var dark := color * (0.88 + 0.05 * sin(i * 2.1 + k * 3.0))
			color.a = 1.0
			dark.a = 1.0
			if k % 2 == 0:
				facets.tri(rings[k][i], rings[k][next], rings[k + 1][i], out, color, color, color)
				facets.tri(rings[k][next], rings[k + 1][next], rings[k + 1][i], out, dark, dark, dark)
			else:
				facets.tri(rings[k][i], rings[k + 1][next], rings[k + 1][i], out, color, color, color)
				facets.tri(rings[k][i], rings[k][next], rings[k + 1][next], out, dark, dark, dark)
	_add_facets(facets)
	_look(Parts.cylinder(radius * 0.93, neck * 0.98, 2.6, SIDES), &"rock", Parts.at(top + Vector3.DOWN * 1.9))
	_look(Parts.cylinder(radius, radius * 0.97, 0.8, SIDES), &"snow", Parts.at(top + Vector3.DOWN * 0.4))
	for i in 12:
		var angle := TAU * i / 12.0
		var rim := Vector3(sin(angle), 0, cos(angle)) * radius * 0.94
		_look(Parts.ball(1.0, 8), &"snow", Parts.at(top + rim + Vector3.DOWN * 0.72, Vector3(1.2, 0.65, 1.2)))
		_look(Parts.cylinder(0.2, 0.0, 1.0, 5), &"icicle", Parts.at(top + rim * 0.97 + Vector3.DOWN * 1.6, Vector3(1, 1.2 + 0.4 * sin(i * 2.0), 1)))


## Crown of ice needles around the summit, open for `gap` degrees around `open_to`: the
## landmark of the level, this is where the way ends.
func crown(top: Vector3, radius: float, open_to: float, gap: float) -> void:
	for i in 13:
		var degrees := open_to + gap + (360.0 - gap * 2.0) * i / 12.0
		var way := Vector3(sin(deg_to_rad(degrees)), 0, cos(deg_to_rad(degrees)))
		var long := 5.4 + 3.4 * (0.5 + 0.5 * sin(i * 2.2 + 0.6))
		_shard(top + way * radius, 0.75, long, way * 0.16)
		_solid.solid_prism(top + way * radius + Vector3.UP * 3.0, 0.6, 0.6, 3.0)


func _shard(foot: Vector3, wide: float, long: float, lean: Vector3) -> void:
	var up := (Vector3.UP + lean).normalized()
	var turn := Basis(Quaternion(Vector3.UP, up))
	_look(Parts.cylinder(wide * 0.72, wide, long * 0.68, 6), &"ice", Transform3D(turn, foot + up * (long * 0.34 - 0.2)))
	_look(Parts.cylinder(0.0, wide * 0.72, long * 0.32, 6), &"icicle", Transform3D(turn, foot + up * (long * 0.84 - 0.2)))
	_cast(Parts.cylinder(0.0, wide * 0.8, long * 0.95, 5), Transform3D(turn, foot + up * long * 0.45))


## Group of ice crystals that grow out of the ground.
func crystals(foot: Vector3, size: float) -> void:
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

func pine(foot: Vector3, size := 1.0) -> void:
	_solid.solid_box(foot + Vector3.UP * 1.5 * size, Vector3(0.6, 3.0, 0.6) * size)
	_look(Parts.cylinder(0.2, 0.28, 1.0, 6), &"bark", Parts.at(foot + Vector3.UP * 0.45 * size, Vector3.ONE * size))
	_cast(Parts.cylinder(0.2, 0.26, 1.0, 5), Parts.at(foot + Vector3.UP * 0.45 * size, Vector3.ONE * size))
	for i in 3:
		var radius := 1.45 - i * 0.38
		var middle := 1.35 + i * 0.95
		var key: StringName = &"pine" if i % 2 == 0 else &"pine_light"
		# A little inside the layer, so that the stand-in does not shade the layer itself.
		_cast(Parts.cylinder(0.0, radius * 0.93, 1.4, 8), Parts.at(foot + Vector3.UP * (middle - 0.05) * size, Vector3.ONE * size))
		_look(Parts.cylinder(0.0, radius, 1.5, 8), key, Parts.at(foot + Vector3.UP * middle * size, Vector3.ONE * size))
		# The snow lies on the upper part of each layer.
		_look(Parts.cylinder(0.0, radius * 0.80, 1.2, 8), &"snow_smooth", Parts.at(foot + Vector3.UP * (middle + 0.24) * size, Vector3.ONE * size))


func rock(foot: Vector3, radius: float, height: float) -> void:
	_solid.solid_prism(foot + Vector3.UP * height, radius * 0.8, radius * 0.8, height)
	_look(Parts.ball(1.0, 7), &"rock", Parts.at(foot + Vector3.UP * height * 0.35, Vector3(radius, height * 0.62, radius)))
	_cast(Parts.ball(1.0, 6), Parts.at(foot + Vector3.UP * height * 0.45, Vector3(radius * 0.9, height * 0.55, radius * 0.9)))
	_look(Parts.ball(1.0, 8), &"snow", Parts.at(foot + Vector3.UP * height * 0.72, Vector3(radius * 0.78, height * 0.32, radius * 0.78)))


func snowman(foot: Vector3, yaw := 0.0) -> void:
	_solid.solid_prism(foot + Vector3.UP * 1.9, 0.6, 0.6, 1.9)
	var turn := Basis(Vector3.UP, yaw)
	for part: Vector2 in [Vector2(0.72, 0.6), Vector2(0.5, 1.45), Vector2(0.36, 2.1)]:
		_cast(Parts.ball(part.x, 6), Parts.at(foot + Vector3.UP * part.y))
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
	_solid.solid_turned(foot + Vector3.UP * 1.35, Vector3(4.3, 2.7, 3.7), yaw)
	var roof := ConvexPolygonShape3D.new()
	roof.points = PackedVector3Array([Vector3(-2.3, 2.6, 2.2), Vector3(2.3, 2.6, 2.2), Vector3(0, 4.7, 2.2), Vector3(-2.3, 2.6, -2.2), Vector3(2.3, 2.6, -2.2), Vector3(0, 4.7, -2.2)])
	_solid._add_shape(roof, foot)
	(_solid._body.get_child(_solid._body.get_child_count() - 1) as Node3D).rotation.y = yaw
	if not _solid.prop("snow_cabin", Parts.at(foot, Vector3.ONE, Vector3(0, yaw, 0))):
		_look(Parts.box(Vector3(4.2, 2.7, 3.6)), &"bark", Parts.at(foot + Vector3.UP * 1.35, Vector3.ONE, Vector3(0, yaw, 0)))
		_look(Parts.cylinder(0.1, 3.2, 1.8, 4), &"snow", Parts.at(foot + Vector3.UP * 3.5, Vector3.ONE, Vector3(0, yaw + PI / 4, 0)))


## Small models without collision (lamps, fences).
func prop(model_name: String, foot: Vector3, yaw: float, size := 1.0) -> void:
	_solid.prop(model_name, Parts.at(foot, Vector3.ONE * size, Vector3(0, yaw, 0)))


## Low kerb stones as the edge of a way: [middle on the ground, yaw, size]. Looks only: they have no
## collision, so they are low enough for feet to pass over. Two tones for the sides, one for the top.
static func edge_mesh(blocks: Array[Array], sides: Array[Color], cap: Color) -> ArrayMesh:
	var facets := Shapes.Facets.new()
	for block in blocks:
		var turn := Basis(Vector3.UP, block[1])
		var half: Vector3 = block[2] * 0.5
		var rings: Array[PackedVector3Array] = []
		for level: Array in [[-0.1, 1.0], [half.y * 1.45, 0.94], [half.y * 2.0, 0.74]]:
			var ring := PackedVector3Array()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				ring.append(block[0] + turn * Vector3(corner.x * half.x * lerpf(1.0, level[1], 0.6), level[0], corner.y * half.z * level[1]))
			rings.append(ring)
		for i in 4:
			var next := (i + 1) % 4
			var out: Vector3 = (rings[0][i] + rings[0][next]) * 0.5 - block[0]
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


## Piece of land in the distance, out of reach and without collision: a frozen pond, pines and,
## if wanted, a cabin.
func far_shelf(top: Vector3, radius: float, with_cabin: bool, yaw := 0.0) -> void:
	var turn := Basis(Vector3.UP, yaw)
	_look(Parts.cylinder(radius, radius * 1.02, 0.8, 11), &"snow", Parts.at(top + Vector3.DOWN * 0.4, Vector3(1, 1, 0.8), Vector3(0, yaw, 0)))
	_look(Parts.cylinder(radius * 0.96, radius * 0.5, radius * 0.55, 9), &"rock", Parts.at(top + Vector3.DOWN * (0.6 + radius * 0.27), Vector3(1, 1, 0.8), Vector3(0, yaw, 0)))
	_look(Parts.cylinder(radius * 0.5, 0.0, radius * 0.6, 7), &"rock_dark", Parts.at(top + Vector3.DOWN * (0.6 + radius * 0.85), Vector3(1, 1, 0.8), Vector3(0, yaw, 0)))
	var pond := Parts.model("snow_pond")
	if pond:
		_look(pond, &"", Parts.at(top + turn * Vector3(-radius * 0.28, 0.02, radius * 0.18), Vector3(0.85, 1, 0.85), Vector3(0, yaw, 0)))
	for spot: Array in [[Vector3(-0.72, 0, -0.42), 1.5], [Vector3(-0.35, 0, -0.62), 1.15], [Vector3(0.78, 0, 0.12), 1.3], [Vector3(0.12, 0, -0.58), 0.9]]:
		var foot := top + turn * ((spot[0] as Vector3) * radius)
		var size: float = spot[1]
		for i in 2:
			_look(Parts.cylinder(0.0, 1.5 - i * 0.45, 2.0, 6), &"pine", Parts.at(foot + Vector3.UP * (1.2 + i * 1.3) * size, Vector3.ONE * size))
			_look(Parts.cylinder(0.0, 1.1 - i * 0.35, 1.45, 6), &"snow_smooth", Parts.at(foot + Vector3.UP * (1.56 + i * 1.3) * size, Vector3.ONE * size))
	if with_cabin:
		var cabin_model := Parts.model("snow_cabin")
		if cabin_model:
			_look(cabin_model, &"", Parts.at(top + turn * Vector3(radius * 0.42, 0, -radius * 0.2), Vector3.ONE * 1.1, Vector3(0, yaw, 0)))


## Warm light in the windows of cabins ([foot, yaw, size]), with a soft glow on the wall and in
## the snow before the door. One mesh for all of them.
static func window_light(places: Array[Array]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for place in places:
		var base := Parts.at(place[0], Vector3.ONE * place[2], Vector3(0, place[1], 0))
		_glow(tool, base * Parts.at(Vector3(0.1, 0.06, 2.9), Vector3(2.6, 1.7, 1), Vector3(-PI / 2, 0, 0)), Color(1.0, 0.62, 0.22, 0.60))
		for wall: Array in [[Vector3(0.9, 1.55, 1.87), 0.0], [Vector3(2.15, 1.55, -0.1), PI / 2], [Vector3(-2.15, 1.55, -0.1), -PI / 2]]:
			var face := base * Parts.at(wall[0], Vector3.ONE, Vector3(0, wall[1], 0))
			_glow(tool, face * Parts.at(Vector3.ZERO, Vector3(1.25, 1.15, 1)), Color(1.0, 0.58, 0.12, 0.85))
			for pane: Vector2 in [Vector2(-0.23, -0.18), Vector2(0.23, -0.18), Vector2(-0.23, 0.21), Vector2(0.23, 0.21)]:
				var corners := PackedVector3Array()
				for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
					corners.append(face * Vector3(pane.x + corner.x * 0.185, pane.y + corner.y * 0.165, 0.02))
				for i: int in [0, 1, 2, 0, 2, 3]:
					tool.set_color(Color(1.0, 0.90, 0.40) if pane.y > 0.0 else Color(1.0, 0.70, 0.16))
					tool.add_vertex(corners[i])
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
	_solid.solid_prism(foot + Vector3.UP * radius * 0.8, radius * 0.9, radius * 0.9, radius * 0.8)
	var out := Basis(Vector3.UP, yaw) * Vector3.BACK
	_look(Parts.ball(radius, 14), &"snow", Parts.at(foot))
	_cast(Parts.ball(radius * 0.96, 8), Parts.at(foot))
	for i in 2:
		var ring_height := radius * (0.3 + i * 0.32)
		var ring := sqrt(radius * radius - ring_height * ring_height) + 0.02
		_look(Parts.cylinder(ring, ring, 0.07, 14), &"snow_shade", Parts.at(foot + Vector3.UP * ring_height))
	_look(Parts.cylinder(0.75, 0.75, 1.2, 10), &"snow_shade", Parts.at(foot + out * radius * 0.85 + Vector3.UP * 0.2, Vector3.ONE, Vector3(PI / 2, yaw, 0)))
	_look(Parts.cylinder(0.52, 0.52, 0.1, 10), &"coal", Parts.at(foot + out * (radius * 0.85 + 0.58) + Vector3.UP * 0.2, Vector3.ONE, Vector3(PI / 2, yaw, 0)))


## Mesh of a cracked snow plate (things/crumble_plate.gd), top at y = 0.
static func plate_mesh(size: float) -> ArrayMesh:
	var pieces: Array[Array] = [
		[Parts.box(Vector3(size, 0.22, size)), &"snow_shade", Parts.at(Vector3.DOWN * 0.11)],
		[Parts.box(Vector3(size * 0.86, 0.3, size * 0.86)), &"rock", Parts.at(Vector3.DOWN * 0.34)],
	]
	# Dark zigzag cracks from corner to corner tell this plate from solid ground.
	var bends: Array[Vector2] = [Vector2(-0.48, -0.3), Vector2(-0.2, -0.12), Vector2(-0.1, 0.14), Vector2(0.16, 0.02), Vector2(0.26, 0.26), Vector2(0.48, 0.3)]
	for flip: float in [1.0, -1.0]:
		for i in bends.size() - 1:
			var a := bends[i] * size
			var b := bends[i + 1] * size
			var from := Vector3(a.x, 0.005, a.y * flip)
			var to := Vector3(b.x, 0.005, b.y * flip)
			var along := to - from
			pieces.append([Parts.box(Vector3(along.length() + 0.08, 0.014, 0.1)), &"rock_dark", Parts.at((from + to) * 0.5, Vector3.ONE, Vector3(0, atan2(-along.z, along.x), 0))])
	return merge(pieces)
