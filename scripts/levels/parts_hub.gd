extends "res://scripts/level_parts.gd"
## Builds the village on top of level_parts.gd: the lawn on pastel earth, paved paths, houses,
## bunting and the Sculta props hub_*. A section becomes one vertex-coloured mesh plus one simple
## shadow stand-in.

const LAWN := Color(0.43, 0.66, 0.31)
const LAWN_LIGHT := Color(0.51, 0.71, 0.34)
const LAWN_DEEP := Color(0.34, 0.58, 0.31)
const EARTH_TOP := Color(0.86, 0.62, 0.46)
const EARTH_BAND := Color(0.96, 0.80, 0.64)
const EARTH_LOW := Color(0.66, 0.46, 0.50)
const PAVED := Color(0.80, 0.69, 0.55)
const PAVED_WARM := Color(0.74, 0.58, 0.46)
const ROOFS: Array[Color] = [Color(0.95, 0.46, 0.38), Color(0.30, 0.62, 0.72), Color(0.97, 0.70, 0.30), Color(0.62, 0.48, 0.84)]
## Solids up to this height are painted as their top alone.
const FLAT := 0.06
const FLAGS: Array[Color] = [Color(0.96, 0.40, 0.42), Color(1.0, 0.82, 0.28), Color(0.30, 0.70, 0.76), Color(1.0, 0.97, 0.92), Color(0.62, 0.48, 0.84)]

## Front halves of models, see front().
static var _fronts := {}


## The same mesh with one colour in all vertices.
static func painted(source: Mesh, color: Color) -> ArrayMesh:
	var from := source.surface_get_arrays(0)
	var colors := PackedColorArray()
	colors.resize((from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	return _colored_mesh(from[Mesh.ARRAY_VERTEX], from[Mesh.ARRAY_NORMAL], colors, from[Mesh.ARRAY_INDEX])


static func unshaded(color: Color, from_vertices := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = from_vertices
	mat.vertex_color_is_srgb = from_vertices
	return mat


## Flat face looking to +Z with its own colours, for pictures. Points go around counterclockwise.
static func face(points: PackedVector2Array, colors: PackedColorArray, z: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for point in points:
		verts.append(Vector3(point.x, point.y, z))
		normals.append(Vector3.BACK)
	for i in range(1, points.size() - 1):
		indices.append_array(PackedInt32Array([0, i + 1, i]))
	return _colored_mesh(verts, normals, colors, indices)


static func flat_disc(center: Vector2, radius: float, color: Color, z: float, sides := 16) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in sides:
		points.append(center + Vector2.RIGHT.rotated(TAU * i / sides) * radius)
		colors.append(color)
	return face(points, colors, z)


## Yaw that turns the front (+Z) of something at `pos` to the point `goal`.
static func yaw_to(pos: Vector3, goal: Vector3) -> float:
	return atan2(goal.x - pos.x, goal.z - pos.z)


## Label with the look of all village signs, made smaller when the text is wider than `width`.
static func label(text: String, height: float, width := 0.0, color := Color.WHITE) -> Label3D:
	var node := Label3D.new()
	node.text = text
	node.font_size = 96
	node.outline_size = 22
	node.modulate = color
	node.outline_modulate = Color(0.12, 0.16, 0.28)
	node.pixel_size = height / 96.0
	node.double_sided = false
	var long := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	if width > 0.0 and long * node.pixel_size > width:
		node.pixel_size = width / long
	return node


## Upright solids lose the faces nobody sees: flat ones keep only the top, the others no bottom.
func paint(mesh: Mesh, color: Color, xform: Transform3D) -> void:
	if xform.basis.y.normalized().y > 0.999:
		if mesh is CylinderMesh:
			if mesh.height <= FLAT:
				var rim := PackedVector3Array()
				for i in mesh.radial_segments:
					var angle: float = TAU * i / mesh.radial_segments
					rim.append(Vector3(sin(angle) * mesh.top_radius, mesh.height * 0.5, cos(angle) * mesh.top_radius))
				_look(_top(rim, color), &"", xform)
				return
			mesh.cap_bottom = false
		elif mesh is BoxMesh and mesh.size.y <= FLAT:
			var half: Vector3 = mesh.size * 0.5
			_look(_top(PackedVector3Array([Vector3(-half.x, half.y, half.z), Vector3(half.x, half.y, half.z),
				Vector3(half.x, half.y, -half.z), Vector3(-half.x, half.y, -half.z)]), color), &"", xform)
			return
	_look(painted(mesh, color), &"", xform)


## Flat polygon that looks up; the points go around counterclockwise seen from above.
static func _top(points: PackedVector3Array, color: Color) -> ArrayMesh:
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in points.size():
		normals.append(Vector3.UP)
		colors.append(color)
	for i in range(1, points.size() - 1):
		indices.append_array(PackedInt32Array([0, i + 1, i]))
	return _colored_mesh(points, normals, colors, indices)


## Flat upright shape seen from both sides; the points go around clockwise seen from +Z.
static func _two_sided(points: PackedVector2Array, color: Color, thick: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var first := verts.size()
		for point in points:
			verts.append(Vector3(point.x, point.y, thick * 0.5 * side))
			normals.append(Vector3(0, 0, side))
			colors.append(color)
		for i in range(1, points.size() - 1):
			indices.append_array(PackedInt32Array([first, first + i, first + i + 1] if side > 0.0 else [first, first + i + 1, first + i]))
	return _colored_mesh(verts, normals, colors, indices)


## The sun never looks at a solid from below.
func _cast(mesh: Mesh, xform: Transform3D) -> void:
	if mesh is CylinderMesh and xform.basis.y.normalized().y > 0.999:
		mesh.cap_bottom = false
	super(mesh, xform)


## Hands the shadow stand-ins of this section to the village, which draws all of them at once.
func give_shadows(into: Array[Array]) -> void:
	into.append_array(_shadows)
	_shadows.clear()


## A turned solid block; `center` is its middle.
func solid_turned(center: Vector3, size: Vector3, turn: Vector3) -> void:
	solid_box(center, size)
	(_body.get_child(-1) as Node3D).rotation = turn


## Upright cone stump: roofs that can be walked on.
func solid_stump(foot: Vector3, low: float, high: float, height: float) -> void:
	var points := PackedVector3Array()
	for i in SIDES:
		var rim := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES))
		points.append(rim * low)
		points.append(rim * high + Vector3.UP * height)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, foot)


func island_visual(top: Vector3, rx: float, rz: float) -> void:
	var wide := Vector3(rx, 1, rz)
	var small := minf(rx, rz)
	_look(_grass_cap(top, rx, rz), &"", Transform3D.IDENTITY)
	# The first three layers have nothing to show above: the grass or the layer before covers them.
	for layer: Array in [[cylinder(0.97, 0.95, 1.1, SIDES), EARTH_TOP, 0.7], [cylinder(0.98, 0.97, 0.35, SIDES), EARTH_BAND, 1.35],
			[cylinder(0.94, 0.84, 1.0, SIDES), EARTH_TOP, 2.0], [cylinder(0.84, 0.15, small * 0.5, SIDES), EARTH_LOW, 2.45 + small * 0.25]]:
		(layer[0] as CylinderMesh).cap_top = false
		paint(layer[0], layer[1], at(top + Vector3.DOWN * float(layer[2]), wide))


func _grass_color(noise: FastNoiseLite, point: Vector3, _top: Vector3, reach: float) -> Color:
	var patch := noise.get_noise_2d(point.x * 0.8, point.z * 0.8)
	var color := LAWN.lerp(LAWN_DEEP, smoothstep(0.08, 0.30, patch) * 0.8)
	color = color.lerp(LAWN_LIGHT, smoothstep(0.10, 0.32, -patch))
	return color.lerp(LAWN_DEEP, smoothstep(0.88, 1.0, reach))


## The round paved square: two rings of tiles around the fountain.
func plaza(center: Vector3, radius: float) -> void:
	paint(cylinder(radius, radius, 0.02, 28), PAVED_WARM, at(center + Vector3.UP * 0.012))
	for ring in 2:
		var middle := radius * (0.60 + 0.27 * ring)
		var count := 16 + ring * 8
		for i in count:
			var angle := TAU * (i + 0.5 * ring) / count
			var size := Vector3(TAU * middle / count * 0.86, 0.03, radius * 0.22)
			paint(box(size), PAVED if (i + ring) % 2 else PAVED.lightened(0.16),
				at(center + Vector3(sin(angle) * middle, 0.024, cos(angle) * middle), Vector3.ONE, Vector3(0, angle, 0)))


## Model that is only ever seen from +Z (a mark on a sign, a picture): without the faces of its back.
static func front(source: ArrayMesh) -> ArrayMesh:
	if source == null:
		return null
	if not _fronts.has(source):
		var arrays := source.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var a := verts[indices[i]]
			var out := (verts[indices[i + 2]] - a).cross(verts[indices[i + 1]] - a).normalized()
			if out.z > -0.05:
				kept.append_array(indices.slice(i, i + 3))
		_fronts[source] = _colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], kept)
	return _fronts[source]


## Way of round flat stones between two points on the lawn.
func way(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var ahead := (to - from).normalized()
	var side := ahead.cross(Vector3.UP)
	var count := maxi(int(length / 1.15), 1)
	for i in count + 1:
		var spot := from.lerp(to, i / float(count)) + side * 0.28 * sin(i * 2.4 + from.x)
		var size := 0.78 + 0.14 * sin(i * 1.7 + to.x)
		paint(cylinder(1.0, 1.0, 0.03, 9), PAVED if i % 3 else PAVED_WARM, at(spot + Vector3.UP * 0.02, Vector3(size * 1.15, 1, size), Vector3(0, i * 1.3, 0)))


func house(foot: Vector3, yaw: float, roof: Color) -> void:
	var place := at(foot, Vector3.ONE, Vector3(0, yaw, 0))
	solid_prism(foot + Vector3.UP * 2.3, 1.95, 1.95, 2.3)
	solid_stump(foot + Vector3.UP * 2.25, 2.55, 0.72, 1.5)
	var walls := model("hub_house")
	var top := model("hub_roof")
	if walls:
		_look(walls, &"", place)
	if top:
		_look(painted(top, roof), &"", place)
	_cast(cylinder(1.75, 1.75, 2.3, 10), at(foot + Vector3.UP * 1.15))
	_cast(cylinder(0.6, 2.45, 1.35, 12), at(foot + Vector3.UP * 2.95))
	# The crate is the step up to the roof: outside the eaves, so nothing is above the head.
	var step := place * Vector3(3.35, 0, 0.5)
	crate_step(step, yaw + 0.3)


func crate_step(foot: Vector3, yaw: float) -> void:
	solid_turned(foot + Vector3.UP * 0.55, Vector3(1.15, 1.1, 1.15), Vector3(0, yaw, 0))
	var place := at(foot, Vector3.ONE, Vector3(0, yaw, 0))
	paint(box(Vector3(1.1, 1.04, 1.1)), Color(0.84, 0.62, 0.38), place.translated_local(Vector3.UP * 0.52))
	for y: float in [0.1, 1.02]:
		paint(box(Vector3(1.2, 0.18, 1.2)), Color(0.60, 0.40, 0.24), place.translated_local(Vector3.UP * y))
	_cast(box(Vector3(1.05, 1.0, 1.05)), place.translated_local(Vector3.UP * 0.5))


## Tall painted pole with a golden ball, holds the bunting.
func pole(foot: Vector3, height: float, color: Color) -> void:
	solid_prism(foot + Vector3.UP * height, 0.16, 0.16, height)
	paint(cylinder(0.09, 0.13, height, 7), color, at(foot + Vector3.UP * height * 0.5))
	paint(ball(0.24, 6), Color(1.0, 0.80, 0.22), at(foot + Vector3.UP * (height + 0.12)))
	_cast(cylinder(0.08, 0.11, height, 5), at(foot + Vector3.UP * height * 0.5))


## A sagging string of coloured pennants between two points.
func bunting(from: Vector3, to: Vector3, sag := 0.9, gap := 0.8) -> void:
	var count := maxi(int(from.distance_to(to) / gap), 3)
	var turn := atan2(-(to.z - from.z), to.x - from.x)
	var last := from
	for i in range(1, count + 1):
		var t := i / float(count)
		var spot := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var leg := spot - last
		var half := leg.length() * 0.5
		_look(_two_sided(PackedVector2Array([Vector2(-half, 0.02), Vector2(half, 0.02), Vector2(half, -0.02), Vector2(-half, -0.02)]),
			Color(0.98, 0.95, 0.88), 0.04), &"",
			Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, asin(leg.y / leg.length())), (spot + last) * 0.5))
		_look(_two_sided(PackedVector2Array([Vector2(-0.234, 0.26), Vector2(0.234, 0.26), Vector2(0, -0.26)]), FLAGS[i % FLAGS.size()], 0.03), &"",
			at((spot + last) * 0.5 + Vector3.DOWN * 0.28, Vector3.ONE, Vector3(0, turn, 0)))
		last = spot


## Model with a simple solid and shadow in the shape of a round post.
func post(model_name: String, foot: Vector3, yaw: float, radius: float, height: float) -> void:
	var mesh := model(model_name)
	if mesh:
		_look(mesh, &"", at(foot, Vector3.ONE, Vector3(0, yaw, 0)))
	solid_prism(foot + Vector3.UP * height, radius, radius, height)
	_cast(cylinder(radius * 0.8, radius * 0.9, height * 0.95, 8), at(foot + Vector3.UP * height * 0.475))
