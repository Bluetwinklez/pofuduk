extends "res://scripts/level_parts.gd"
## Builds the village on top of level_parts.gd: the lawn on pastel earth, paved paths, houses,
## bunting and the Sculta props hub_*. A section becomes one vertex-coloured mesh plus one simple
## shadow stand-in.

const Style := preload("res://scripts/levels/world_style.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const VILLAGE_NEW: Dictionary = Style.VILLAGE_NEW
const PALETTE: Dictionary = Style.ROWS["hub"]

const LAWN := Color(0.43, 0.66, 0.31)
const LAWN_LIGHT := Color(0.51, 0.71, 0.34)
const LAWN_DEEP := Color(0.34, 0.58, 0.31)
const EARTH_TOP := Color(0.86, 0.62, 0.46)
const EARTH_BAND := Color(0.96, 0.80, 0.64)
const EARTH_LOW := Color(0.66, 0.46, 0.50)
## Paths: trodden earth with flat stones, between kerb stones that stand out of the lawn a little.
const DIRT := Color(0.80, 0.56, 0.37)
const JOINT := Color(0.58, 0.48, 0.44)
const TILE := Color(0.80, 0.72, 0.64)
const KERB := Color(0.72, 0.65, 0.63)
const KERB_WIDE := 0.26
const KERB_HIGH := 0.12
const KERB_LONG := 0.85
const DIRT_Y := 0.014
const STONE_Y := 0.028
## Clipped hedge (hub_hedge): length, height and half the thickness of its solid.
const HEDGE := Vector3(4.06, 0.86, 0.32)
const PETALS: Array[Color] = [Color(1.0, 0.42, 0.42), Color(1.0, 0.97, 0.92), Color(0.70, 0.50, 0.95), Color(1.0, 0.78, 0.24), Color(1.0, 0.56, 0.74)]
const ROOFS: Array[Color] = [Color(0.95, 0.46, 0.38), Color(0.30, 0.62, 0.72), Color(0.97, 0.70, 0.30), Color(0.62, 0.48, 0.84)]
## Solids up to this height are painted as their top alone.
const FLAT := 0.06
const FLAGS: Array[Color] = [Color("d9603b"), Color("fff1d6"), Color("2e8c8a"), Color("fff1d6")]

var market_route := PackedVector2Array()

## Models without the faces that nobody sees, see without().
static var _trimmed := {}
static var _bouquets := {}
static var _distant_bouquets: Dictionary[int, ArrayMesh] = {}
static var _distant_trees: Dictionary[String, ArrayMesh] = {}


class DistanceLook:
	var node: MeshInstance3D
	var near: Mesh
	var far: Mesh
	var center: Vector3


## Flat-shaded faces, gathered into one mesh.
class Faces:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	## Convex polygon, its points in either order; `normal` says which side is seen.
	func add(points: PackedVector3Array, normal: Vector3, color: Color, tones := PackedColorArray()) -> void:
		var first := verts.size()
		var turned := (points[2] - points[0]).cross(points[1] - points[0]).dot(normal) < 0.0
		for i in points.size():
			verts.append(points[i])
			normals.append(normal)
			colors.append(color if tones.is_empty() else tones[i])
		for i in range(1, points.size() - 1):
			indices.append_array(PackedInt32Array([first, first + i + 1, first + i] if turned else [first, first + i, first + i + 1]))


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


## Small progress marks are read from the front, so their silhouette needs only a flat face.
static func progress_mark(acorn: bool, color: Color) -> ArrayMesh:
	var faces := Faces.new()
	if acorn:
		var body := PackedVector3Array([Vector3(-0.35, 0.1, 0), Vector3(-0.28, -0.26, 0),
			Vector3(0, -0.49, 0), Vector3(0.28, -0.26, 0), Vector3(0.35, 0.1, 0)])
		var cap := PackedVector3Array([Vector3(-0.44, 0.08, 0.01), Vector3(0.44, 0.08, 0.01),
			Vector3(0.38, 0.26, 0.01), Vector3(0.19, 0.38, 0.01), Vector3(-0.19, 0.38, 0.01), Vector3(-0.38, 0.26, 0.01)])
		var stem := PackedVector3Array([Vector3(-0.075, 0.34, 0.01), Vector3(0.05, 0.34, 0.01),
			Vector3(0.12, 0.50, 0.01), Vector3(-0.02, 0.52, 0.01)])
		faces.add(body, Vector3.BACK, color)
		faces.add(cap, Vector3.BACK, color.darkened(0.23))
		faces.add(stem, Vector3.BACK, color.darkened(0.23))
	else:
		for i in 10:
			var from := PI * 0.5 + TAU * i / 10.0
			var to := PI * 0.5 + TAU * (i + 1) / 10.0
			var a := Vector3(cos(from), sin(from), 0) * (0.52 if i % 2 == 0 else 0.25)
			var b := Vector3(cos(to), sin(to), 0) * (0.25 if i % 2 == 0 else 0.52)
			faces.add(PackedVector3Array([Vector3.ZERO, a, b]), Vector3.BACK,
				color.lightened(0.21) if i % 2 == 0 else color)
	return _colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices)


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


## The painted reverse fits inside the existing trim of the gate's name board.
func portal_board(plate: Mesh, pose: Transform3D) -> void:
	_look(plate, &"", pose)
	var outer := PackedVector3Array([
		Vector3(-2.74, -0.92, -0.106), Vector3(2.74, -0.92, -0.106),
		Vector3(2.74, 0.92, -0.106), Vector3(-2.74, 0.92, -0.106),
	])
	var inner := PackedVector3Array([
		Vector3(-2.61, -0.80, -0.122), Vector3(2.61, -0.80, -0.122),
		Vector3(2.61, 0.80, -0.122), Vector3(-2.61, 0.80, -0.122),
	])
	var faces := Faces.new()
	for i in outer.size():
		var next := (i + 1) % outer.size()
		var rim := Color("bd9569") if i == 2 else Color("997551")
		faces.add(PackedVector3Array([outer[i], outer[next], inner[next], inner[i]]), Vector3.FORWARD, Color(rim, MODEL_ALPHA))
	faces.add(inner, Vector3.FORWARD, Color("425477", MODEL_ALPHA))
	_look(_colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices), &"", pose)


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
static func _two_sided(points: PackedVector2Array, color: Color, thick: float, tip_alpha := 1.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var first := verts.size()
		for point in points:
			verts.append(Vector3(point.x, point.y, thick * 0.5 * side))
			normals.append(Vector3(0, 0, side))
			colors.append(Color(color, tip_alpha) if point.y < 0.0 and tip_alpha < 1.0 else color)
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


## Take the visible geometry of a neighbouring section. Its solids stay in their original body.
func give_looks(into: Array[Array]) -> void:
	into.append_array(_pieces)
	_pieces.clear()


func distance_look(center: Vector3, distant: Array[Array]) -> DistanceLook:
	var look := DistanceLook.new()
	look.node = _root.get_node("Looks") as MeshInstance3D
	look.near = look.node.mesh
	look.far = merge(distant)
	look.center = center
	return look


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
	if VILLAGE_NEW["land"] and _village_land(top, rx, rz):
		return
	var wide := Vector3(rx, 1, rz)
	var small := minf(rx, rz)
	_look(_grass_cap(top, rx, rz), &"", Transform3D.IDENTITY)
	# The first three layers have nothing to show above: the grass or the layer before covers them.
	for layer: Array in [[cylinder(0.97, 0.95, 1.1, SIDES), EARTH_TOP, 0.7], [cylinder(0.98, 0.97, 0.35, SIDES), EARTH_BAND, 1.35],
			[cylinder(0.94, 0.84, 1.0, SIDES), EARTH_TOP, 2.0], [cylinder(0.84, 0.15, small * 0.5, SIDES), EARTH_LOW, 2.45 + small * 0.25]]:
		(layer[0] as CylinderMesh).cap_top = false
		paint(layer[0], layer[1], at(top + Vector3.DOWN * float(layer[2]), wide))


func _village_land(top: Vector3, rx: float, rz: float) -> bool:
	var rim := PackedVector2Array()
	for i in SIDES:
		var angle := TAU * i / SIDES
		rim.append(Vector2(top.x + sin(angle) * rx, top.z + cos(angle) * rz))
	var style: Dictionary = PALETTE.duplicate()
	# Set here, as the meadow does: the palette row itself keeps the plain kit shapes.
	style.rounded_cliff = true
	style.kerb_group_spacing = 12.0
	if rx < 3.0:
		style.depth = Vector2(0.75, 1.8)
		style.cliff_overhang = 0.45
		style.lip_width = 0.17
		style.lip_tongues = Vector2(0.09, 0.22)
	var cliff: ArrayMesh = Kit.cliff(rim, top.y, style)
	if cliff.get_surface_count() == 0:
		return false
	_look(_grass_cap(top, rx, rz, true), &"", Transform3D.IDENTITY)
	_look(cliff, &"", Transform3D.IDENTITY)
	_look(Kit.lip(rim, top.y, style), &"", Transform3D.IDENTITY)
	if rx > 3.0:
		# The southern launch to the coin islet and the mill's back stay clear.
		var crossings: Array[PackedVector3Array] = [
			PackedVector3Array([Vector3(0, 0, rz - 5.0), Vector3(0, 0, rz + 5.0)]),
			PackedVector3Array([Vector3(0, 0, -rz + 5.0), Vector3(0, 0, -rz - 5.0)]),
		]
		var kerbs: ArrayMesh = Kit.kerbs(rim, top.y, style, crossings)
		if kerbs.get_surface_count() > 0:
			_look(kerbs, &"", Transform3D.IDENTITY)
	return true


func _grass_color(noise: FastNoiseLite, point: Vector3, _top: Vector3, reach: float, village := false) -> Color:
	var patch := noise.get_noise_2d(point.x * 0.8, point.z * 0.8)
	if village:
		var grass: Color = PALETTE.ground
		var shade: Color = PALETTE.ground_shade
		return grass.lerp(shade, smoothstep(-0.36, 0.39, patch) * 0.48 + smoothstep(0.83, 1.0, reach) * 0.27)
	var color := LAWN.lerp(LAWN_DEEP, smoothstep(0.08, 0.30, patch) * 0.8)
	color = color.lerp(LAWN_LIGHT, smoothstep(0.10, 0.32, -patch))
	return color.lerp(LAWN_DEEP, smoothstep(0.88, 1.0, reach))


func _look_faces(faces: Faces) -> void:
	_look(_colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices), &"", Transform3D.IDENTITY)


## The lawn with fewer rings than level_parts.gd draws: most of it lies under the paving.
func _grass_cap(top: Vector3, rx: float, rz: float, village := false) -> ArrayMesh:
	var steps := 2 if village else 4
	var outline := PackedVector3Array()
	for i in SIDES * steps:
		var a := TAU * floori(float(i) / steps) / SIDES
		var b := a + TAU / SIDES
		outline.append(Vector3(sin(a) * rx, 0, cos(a) * rz).lerp(Vector3(sin(b) * rx, 0, cos(b) * rz), (i % steps) / float(steps)))
	var count := outline.size()
	var rings := clampi(ceili(maxf(rx, rz) / 2.65), 2, 8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.16
	var faces := Faces.new()
	faces.verts.append(top)
	faces.normals.append(Vector3.UP)
	faces.colors.append(_grass_color(noise, top, top, 0.0, village))
	for k in range(1, rings + 1):
		for i in count:
			faces.verts.append(top + outline[i] * (k / float(rings)))
			faces.normals.append(Vector3.UP)
			faces.colors.append(_grass_color(noise, faces.verts[-1], top, k / float(rings), village))
	for i in count:
		var next := (i + 1) % count
		faces.indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for k in range(1, rings):
			var inner := 1 + (k - 1) * count
			var outer := inner + count
			faces.indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	if village:
		var ground := Kit.Facets.new()
		ground.points = faces.verts
		ground.normals = faces.normals
		ground.colors = faces.colors
		ground.indices = faces.indices
		var rim := PackedVector2Array()
		for point in outline:
			rim.append(Vector2(top.x + point.x, top.z + point.z))
		var route := market_route if rx > 3.0 else PackedVector2Array()
		Kit.paint_ground(ground, rim, route, PALETTE)
		return ground.mesh()
	var skirt := faces.verts.size()
	for i in count:
		var out := (outline[i].normalized() + Vector3.UP * 0.25).normalized()
		var hang := 0.36 + 0.26 * sin(PI * (i % steps) / steps)
		faces.verts.append_array(PackedVector3Array([top + outline[i], top + outline[i] * 0.965 + Vector3.DOWN * hang]))
		faces.normals.append_array(PackedVector3Array([out, out]))
		faces.colors.append_array(PackedColorArray([Color(0.30, 0.54, 0.25), Color(0.25, 0.46, 0.23)]))
	for i in count:
		var here := skirt + i * 2
		var there := skirt + ((i + 1) % count) * 2
		faces.indices.append_array(PackedInt32Array([here, there, there + 1, here, there + 1, here + 1]))
	return _colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices)


## The round paved square: rings of tiles around the fountain, every ring shifted against the next.
func plaza(center: Vector3, radius: float) -> void:
	if VILLAGE_NEW["paving"]:
		_village_plaza(center, radius)
		return
	paint(cylinder(radius, radius, 0.02, 40), JOINT, at(center + Vector3.UP * 0.002))
	var faces := Faces.new()
	var edges: Array[float] = [0.33, 0.47, 0.62, 0.80, 0.985]
	var counts: Array[int] = [13, 18, 24, 30]
	var tones: Array[Color] = [TILE, TILE.lightened(0.25), TILE.darkened(0.10), TILE.lightened(0.12), TILE.lerp(Color(0.80, 0.62, 0.58), 0.4)]
	for ring in counts.size():
		var near := edges[ring] * radius + 0.035
		var far := edges[ring + 1] * radius - 0.035
		var step := TAU / counts[ring]
		for i in counts[ring]:
			# Not all of one size: the joints lean to and fro.
			var from := step * (i + 0.5 * (ring % 2) + 0.10 * sin(i * 2.3 + ring))
			var to := step * (i + 1 + 0.5 * (ring % 2) + 0.10 * sin((i + 1) % counts[ring] * 2.3 + ring))
			var gap := 0.035 / near
			var points := PackedVector3Array()
			for corner: Vector2 in [Vector2(from + gap, near), Vector2(from + gap, far), Vector2(to - gap, far), Vector2(to - gap, near)]:
				points.append(center + Vector3(sin(corner.x) * corner.y, STONE_Y, cos(corner.x) * corner.y))
			faces.add(points, Vector3.UP, tones[(i * 3 + ring * 2 + i / 4) % tones.size()])
	_look_faces(faces)


func _village_plaza(center: Vector3, radius: float) -> void:
	var tones: Array[Color] = [Color("dec8a5"), Color("e6d2ae"), Color("eddab9"),
		Color("dac29e"), Color("f0ddbb"), Color("e3cda8"), Color("ead6b2")]
	paint(cylinder(radius, radius, 0.02, 40), PALETTE.rock_base, at(center + Vector3.UP * 0.005))
	var faces := Faces.new()
	# Expose the dark bed around the plinth before the first row of bevelled flags.
	var edges: Array[float] = [2.72 / radius, 0.56, 0.78, 0.996]
	var counts: Array[int] = [12, 17, 23]
	for row in counts.size():
		for i in counts[row]:
			var step := TAU / counts[row]
			var angle := step * (i + row * 0.46)
			var a := angle + step * 0.11 * sin(i * 2.4 + row)
			var next := (i + 1) % counts[row]
			var b := angle + step + step * 0.11 * sin(next * 2.4 + row)
			var inner := radius * edges[row]
			var outer := radius * edges[row + 1]
			var wobble := 0.13 * sin(i * 1.9 + row * 2.1)
			var tint := Color(tones[(i * 3 + row * 2 + floori(i / 5.0)) % tones.size()], MODEL_ALPHA)
			var bottom := PackedVector3Array()
			var lip := PackedVector3Array()
			var outline := PackedVector3Array()
			for corner: Vector2 in [
				Vector2(a + 0.016, inner + 0.045), Vector2(b - 0.013, inner + 0.049 + absf(wobble) * 0.49),
				Vector2(b - 0.012, outer - 0.026), Vector2(a + 0.013, outer - 0.036 - absf(wobble)),
			]:
				outline.append(center + Vector3(sin(corner.x) * corner.y, 0.017, cos(corner.x) * corner.y))
			for j in outline.size():
				var point: Vector3 = outline[j]
				var cut := 0.16 + 0.05 * sin(i * 3.4 + j * 2.6)
				bottom.append(point.lerp(outline[j - 1], cut))
				bottom.append(point.lerp(outline[(j + 1) % outline.size()], cut))
			var middle := (bottom[0] + bottom[4]) * 0.5
			for point in bottom:
				lip.append(point.lerp(middle, 0.075) + Vector3.UP * 0.026)
			faces.add(lip, Vector3.UP, tint)
			for j in lip.size():
				var k := (j + 1) % lip.size()
				faces.add(PackedVector3Array([lip[j], bottom[j], bottom[k], lip[k]]),
					Vector3.UP.cross(bottom[k] - bottom[j]).normalized(), tint.darkened(0.14))
	_look_faces(faces)


## Trodden earth between two points, `half` metres to each side.
func dirt(from: Vector3, to: Vector3, half: float) -> void:
	var side := (to - from).normalized().cross(Vector3.UP)
	var lift := Vector3.UP * DIRT_Y
	var faces := Faces.new()
	if VILLAGE_NEW["paving"]:
		var noise := _path_noise()
		var sand: Color = PALETTE.path
		var last := PackedVector3Array()
		var last_tones := PackedColorArray()
		var segments := maxi(ceili(from.distance_to(to) / 1.5), 1)
		for i in segments + 1:
			var center := from.lerp(to, float(i) / segments) + lift
			var row := PackedVector3Array()
			var tones := PackedColorArray()
			for j in 4:
				var edge := j == 0 or j == 3
				var width := half + (0.18 + noise.get_noise_2d(center.x, center.z) * 0.18 if edge else -0.22)
				var point := center + side * width * (-1.0 if j < 2 else 1.0)
				row.append(point)
				tones.append(_path_grass(noise, point) if edge else sand.lightened(0.027 * (1.0 + sin(center.x + center.z * 0.53))))
			if i > 0:
				for j in 3:
					faces.add(PackedVector3Array([last[j], row[j], row[j + 1], last[j + 1]]), Vector3.UP, sand,
						PackedColorArray([last_tones[j], tones[j], tones[j + 1], last_tones[j + 1]]))
			last = row
			last_tones = tones
	else:
		side *= half
		faces.add(PackedVector3Array([from - side + lift, to - side + lift, to + side + lift, from + side + lift]), Vector3.UP, DIRT)
	_look_faces(faces)


## Round place of trodden earth.
func dirt_round(center: Vector3, radius: float, sides := 18, approach := Vector3.ZERO, path_half := 0.0) -> void:
	if not VILLAGE_NEW["paving"]:
		paint(cylinder(radius, radius, 0.02, sides), DIRT.lightened(0.05), at(center + Vector3.UP * (DIRT_Y - 0.007)))
		return
	var faces := Faces.new()
	var noise := _path_noise()
	var sand: Color = PALETTE.path
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var edge := PackedColorArray()
	var along := approach.normalized()
	var across := along.cross(Vector3.UP)
	for i in sides:
		var angle := TAU * i / sides
		var ray := Vector3(sin(angle), 0, cos(angle))
		var top := center + Vector3.UP * (DIRT_Y + 0.004)
		inner.append(top + ray * (radius - 0.33))
		var point := top + ray * (radius + 0.10 + 0.055 * sin(i * 2.4))
		outer.append(point)
		var join := 0.0
		if ray.dot(along) > 0.0:
			join = 1.0 - smoothstep(path_half - 0.25, path_half + 0.20, absf((point - center).dot(across)))
		edge.append(_path_grass(noise, point).lerp(sand, join))
	for i in sides:
		var j := (i + 1) % sides
		faces.add(PackedVector3Array([inner[i], outer[i], outer[j], inner[j]]), Vector3.UP, sand,
			PackedColorArray([sand, edge[i], edge[j], sand]))
	faces.add(inner, Vector3.UP, sand)
	_look_faces(faces)


static func _path_noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.16
	return noise


func _path_grass(noise: FastNoiseLite, point: Vector3) -> Color:
	return _grass_color(noise, point, Vector3.ZERO, 0.0, VILLAGE_NEW["land"])


## A row of kerb stones along these points; long legs are cut into stones.
func kerb(line: PackedVector3Array) -> void:
	var faces := Faces.new()
	var number := 0
	for leg in range(1, line.size()):
		var ahead := line[leg] - line[leg - 1]
		var count := maxi(roundi(ahead.length() / KERB_LONG), 1)
		for i in count:
			var from := line[leg - 1] + ahead * (i / float(count))
			_kerb_stone(faces, from, from + ahead / count, KERB.lightened(0.16 * float((number * 5 + leg) % 3) * 0.5))
			number += 1
	_look_faces(faces)


## Kerb stones on a circle, from one angle to another (radians, 0 = +Z, toward +X).
func kerb_arc(center: Vector3, radius: float, from: float, to: float) -> void:
	var count := maxi(roundi((to - from) * radius / KERB_LONG), 1)
	var line := PackedVector3Array()
	for i in count + 1:
		var angle := lerpf(from, to, i / float(count))
		line.append(center + Vector3(sin(angle) * radius, 0, cos(angle) * radius))
	kerb(line)


## One stone: a top that is narrower than the foot, and four sides.
static func _kerb_stone(faces: Faces, from: Vector3, to: Vector3, color: Color) -> void:
	var ahead := (to - from).normalized()
	var side := ahead.cross(Vector3.UP)
	var foot := PackedVector3Array()
	var top := PackedVector3Array()
	for corner: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]:
		var way := 1.0 - 2.0 * corner.x
		var end := (from if corner.x == 0.0 else to) + ahead * way * 0.03
		foot.append(end + side * corner.y * KERB_WIDE * 0.5)
		top.append(end + ahead * way * 0.04 + side * corner.y * (KERB_WIDE * 0.5 - 0.04) + Vector3.UP * KERB_HIGH)
	faces.add(top, Vector3.UP, color)
	for i in 4:
		var next := (i + 1) % 4
		var out := ((foot[i] + foot[next]) * 0.5 - (from + to) * 0.5).normalized()
		faces.add(PackedVector3Array([foot[i], foot[next], top[next], top[i]]), (out + Vector3.UP * 0.35).normalized(), color.darkened(0.12))


## Model without the faces that look this way, where nobody ever sees them.
static func without(source: ArrayMesh, way: Vector3, limit := 0.05) -> ArrayMesh:
	if source == null:
		return null
	var key := [source, way]
	if not _trimmed.has(key):
		var arrays := source.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var a := verts[indices[i]]
			var out := (verts[indices[i + 2]] - a).cross(verts[indices[i + 1]] - a).normalized()
			if out.dot(way) < limit:
				kept.append_array(indices.slice(i, i + 3))
		_trimmed[key] = _colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], kept)
	return _trimmed[key]


## Model that is only ever seen from +Z (a mark on a sign, a picture): without the faces of its back.
static func front(source: ArrayMesh) -> ArrayMesh:
	return without(source, Vector3.FORWARD)


## Flat stones to step on between two points, `spread` metres to each side of the middle.
func stones(from: Vector3, to: Vector3, spread := 0.28, gap := 1.0, path_spacing := Kit.PATH_SPACING) -> void:
	if VILLAGE_NEW["paving"] and from.distance_to(to) >= path_spacing:
		var style: Dictionary = PALETTE.duplicate()
		style.seed = int(PALETTE.seed) + roundi(from.x * 77.0 + from.z * 29.0)
		style.path_spacing = path_spacing
		style.raised_path = true
		if path_spacing < Kit.PATH_SPACING:
			style.path_slab = Vector2(0.62, 1.12)
		var slabs: ArrayMesh = Kit.path_stones(PackedVector3Array([from, to]), style)
		if slabs.get_surface_count() > 0:
			_look(slabs, &"", Transform3D.IDENTITY)
			return
	var ahead := (to - from).normalized()
	var side := ahead.cross(Vector3.UP)
	var count := maxi(int(from.distance_to(to) / gap), 1)
	var faces := Faces.new()
	for i in count + 1:
		var seed := i * 2.4 + from.x * 1.7 + from.z
		var spot := from.lerp(to, i / float(count)) + side * spread * sin(seed)
		var size := 0.36 + 0.12 * sin(i * 2.1 + to.x)
		var points := PackedVector3Array()
		for k in 6:
			var angle := TAU * (k + 0.22 * sin(seed * 3.1 + k * 2.7)) / 6
			points.append(spot + ahead * cos(angle) * size + side * sin(angle) * size * 1.25 + Vector3.UP * STONE_Y)
		faces.add(points, Vector3.UP, TILE.lightened(0.10) if i % 3 else TILE.darkened(0.08))
	_look_faces(faces)


## Hedge that frames the village; it can be jumped onto.
func hedge(foot: Vector3, yaw: float) -> void:
	var mesh: ArrayMesh = without(model("village_hedge" if VILLAGE_NEW["planting"] else "hub_hedge"), Vector3.DOWN, 0.9)
	if mesh:
		_look(mesh, &"", at(foot, Vector3.ONE, Vector3(0, yaw, 0)))
	solid_turned(foot + Vector3.UP * HEDGE.y * 0.5, Vector3(HEDGE.x, HEDGE.y, HEDGE.z * 2.0), Vector3(0, yaw, 0))


## The rims of the white petals are two pixels high in the game: only their tops stay.
static func _tops(source: ArrayMesh) -> ArrayMesh:
	if source == null:
		return null
	var arrays := source.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var color := colors[indices[i]]
		if absf(normals[indices[i]].y) > 0.2 or minf(color.r, minf(color.g, color.b)) < 0.7:
			kept.append_array(indices.slice(i, i + 3))
	return _colored_mesh(arrays[Mesh.ARRAY_VERTEX], normals, colors, kept)


## Clump of flowers in one of PETALS.
func flowers(foot: Vector3, number: int, size: float, distant: Array[Array]) -> void:
	var tint := number % PETALS.size()
	if not _bouquets.has(tint):
		var source := _tops(without(model("hub_flowers"), Vector3.DOWN, 0.3))
		if source == null:
			return
		var arrays := source.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var petals := PackedInt32Array()
		for i: int in range(0, indices.size(), 3):
			var shade: Color = colors[indices[i]]
			# Keep the flower heads and centres at a distance. The green stems and leaves
			# blend into the grass by the time the other mesh is used.
			if shade.g > shade.r and shade.g > shade.b:
				continue
			petals.append(indices[i])
			petals.append(indices[i + 1])
			petals.append(indices[i + 2])
		for i in colors.size():
			if minf(colors[i].r, minf(colors[i].g, colors[i].b)) > 0.7:
				colors[i] = colors[i] * PETALS[tint]
			# Bends in the wind like the flowers of the other places (LevelParts.SWAY).
			var high := clampf(verts[i].y / 0.5, 0.0, 1.0)
			colors[i].a = 0.97 - 0.21 * high * high
		_bouquets[tint] = _colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
		_distant_bouquets[tint] = _colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, petals)
	var place: Transform3D = at(foot, Vector3.ONE * size, Vector3(0, number * 1.9, 0))
	_look(_bouquets[tint], &"", place)
	distant.append([_distant_bouquets[tint], &"", place])


func tuft(foot: Vector3, yaw: float, size := 1.0) -> void:
	var faces := Faces.new()
	for i in 3:
		var turn := yaw + i * TAU / 3.0
		var across := Vector3(cos(turn), 0, sin(turn)) * size
		var lean := Vector3.UP.cross(across)
		var base := foot + lean * 0.07
		var tip := base + Vector3.UP * size * (0.22 + i * 0.067) + lean * (0.11 + i * 0.055)
		var outline := PackedVector3Array([base - across * 0.065, base + across * 0.065,
			base.lerp(tip, 0.54) + across * 0.042, tip])
		var normal := (outline[1] - outline[0]).cross(outline[2] - outline[0]).normalized()
		var root := Color("578941", 0.97)
		var blade := Color("83b846", 0.87)
		faces.add(outline, normal, root, PackedColorArray([root, root, blade, blade]))
		faces.add(outline, -normal, root, PackedColorArray([root, root, blade, blade]))
	_look_faces(faces)


func village_tree(model_name: String, place: Transform3D, distant: Array[Array]) -> void:
	var mesh: ArrayMesh = model(model_name)
	if mesh == null:
		return
	_look(mesh, &"", place)
	distant.append([mesh if model_name == "village3_tree" else _distance_tree(model_name), &"", place])
	_cast(cylinder(0.2, 0.3, 2.2, 5), place.translated_local(Vector3.UP * 1.1))
	var canopy: SphereMesh = ball(0.9, 7)
	canopy.rings = 1
	_cast(canopy, place.translated_local(Vector3.UP * 2.8))


## The silhouette and separate clusters of the full trees, with coarser round meshes.
static func _distance_tree(model_name: String) -> ArrayMesh:
	if not _distant_trees.has(model_name):
		var fruit: bool = model_name == "tree_fruit"
		var pieces: Array[Array] = []
		var trunk: CylinderMesh = cylinder(0.2, 0.34, 2.2, 6)
		trunk.cap_bottom = false
		pieces.append([painted(trunk, Color("8c5c38")), &"", at(Vector3.UP * 1.1)])
		var clusters: Array[Vector4] = [Vector4(0, 2.85, 0, 1.31), Vector4(0.85, 2.45, -0.25, 0.8),
			Vector4(-0.85, 2.55, 0.35, 0.75), Vector4(0.35, 3.75, -0.2, 0.82)]
		var tones: Array[Color] = [Color("54ad4f"), Color("45964d"), Color("45964d"), Color("78c454")]
		if fruit:
			clusters = [Vector4(0, 2.9, 0, 1.31), Vector4(-0.8, 3.4, -0.3, 0.78), Vector4(0.8, 2.5, 0.3, 0.72)]
			tones = [Color("85c247"), Color("a6d452"), Color("6ba845")]
		for i: int in clusters.size():
			var puff: Vector4 = clusters[i]
			var shape: SphereMesh = ball(puff.w, 9 if i == 0 else 7)
			shape.rings = 3 if i == 0 else 2
			pieces.append([painted(shape, tones[i]), &"",
				at(Vector3(puff.x, puff.y, puff.z), Vector3(1, 0.92 if i == 0 else 1.0, 1))])
		if fruit:
			var apple: SphereMesh = ball(0.17, 4)
			apple.rings = 1
			var red: ArrayMesh = painted(apple, Color("f24d45"))
			for spot: Vector3 in [Vector3(0.55, 3.35, 1.05), Vector3(-0.95, 2.75, 0.75), Vector3(1.3, 2.6, 0.5),
					Vector3(-0.5, 3.0, -1.2), Vector3(1.05, 3.2, -0.7)]:
				pieces.append([red, &"", at(spot)])
		var distant: ArrayMesh = merge(pieces)
		var arrays: Array = distant.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		paint_model(model_name, verts, colors)
		_distant_trees[model_name] = _colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
	return _distant_trees[model_name]


## Model in the light of the village sun mixed with haze, for an unshaded mesh far away.
static func hazy(source: ArrayMesh, haze: Color, amount: float) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var light := Vector3(0.33, 0.72, 0.61)
	for i in colors.size():
		colors[i] = (colors[i] * (0.74 + 0.30 * clampf(normals[i].dot(light), -0.4, 1.0))).lerp(haze, amount)
		colors[i].a = 1.0
	return _colored_mesh(arrays[Mesh.ARRAY_VERTEX], normals, colors, arrays[Mesh.ARRAY_INDEX])


func house(foot: Vector3, yaw: float, roof: Color, distant: Array[Array]) -> void:
	var place := at(foot, Vector3.ONE, Vector3(0, yaw, 0))
	solid_prism(foot + Vector3.UP * 2.3, 1.95, 1.95, 2.3)
	solid_stump(foot + Vector3.UP * 2.25, 2.55, 0.72, 1.5)
	var cottage: ArrayMesh = model("village_cottage") if VILLAGE_NEW["houses"] else null
	var cottage_far: ArrayMesh = model("village_cottage_far") if cottage else null
	if cottage and cottage_far:
		_look(cottage, &"", place)
		distant.append([cottage_far, &"", place])
	else:
		var walls := model("hub_house")
		var roof_mesh := model("hub_roof")
		if walls:
			_look(walls, &"", place)
			distant.append([_distance_house(walls), &"", place])
		if roof_mesh:
			_look(painted(roof_mesh, roof), &"", place)
			distant.append([painted(without(roof_mesh, Vector3.DOWN, 0.98), roof), &"", place])
	_cast(cylinder(1.75, 1.75, 2.3, 10), at(foot + Vector3.UP * 1.15))
	_cast(cylinder(0.6, 2.45, 1.35, 12), at(foot + Vector3.UP * 2.95))
	# The crate is the step up to the roof: outside the eaves, so nothing is above the head.
	var step := place * Vector3(3.35, 0, 0.5)
	var crate_first: int = _pieces.size()
	crate_step(step, yaw + 0.3)
	distant.append_array(_pieces.slice(crate_first))


static func _distance_house(source: ArrayMesh) -> ArrayMesh:
	var key: Array = [source, &"distance_house"]
	if not _trimmed.has(key):
		var arrays: Array = source.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i: int in range(0, indices.size(), 3):
			var a: Vector3 = verts[indices[i]]
			var b: Vector3 = verts[indices[i + 1]]
			var c: Vector3 = verts[indices[i + 2]]
			var min_y: float = minf(a.y, minf(b.y, c.y))
			var max_y: float = maxf(a.y, maxf(b.y, c.y))
			var shade: Color = colors[indices[i]]
			# Flower boxes lose their individual blossoms. The shelves and round windows stay.
			if min_y > 0.98 and max_y < 1.26 and shade.r > 0.65 and shade.b > shade.g * 0.8:
				continue
			kept.append(indices[i])
			kept.append(indices[i + 1])
			kept.append(indices[i + 2])
		_trimmed[key] = _colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, kept)
	return _trimmed[key]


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
	paint(ball(0.24, 5), Color(1.0, 0.80, 0.22), at(foot + Vector3.UP * (height + 0.12)))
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
		# Just above 0.97 so the pin stays still after the mesh packs alpha into a byte.
		var flag := Color(FLAGS[i % FLAGS.size()], 0.973)
		_look(_two_sided(PackedVector2Array([Vector2(-0.234, 0.26), Vector2(0.234, 0.26), Vector2(0, -0.26)]), flag, 0.03, 0.62), &"",
			at((spot + last) * 0.5 + Vector3.DOWN * 0.28, Vector3.ONE, Vector3(0, turn, 0)))
		last = spot


## Model with a simple solid and shadow in the shape of a round post.
func post(model_name: String, foot: Vector3, yaw: float, radius: float, height: float, show_model := true) -> void:
	var asset := "village_lamp" if model_name == "hub_lamp" and VILLAGE_NEW["lamps"] else model_name
	var mesh := model(asset) if show_model else null
	if mesh:
		_look(mesh, &"", at(foot, Vector3.ONE, Vector3(0, yaw, 0)))
	solid_prism(foot + Vector3.UP * height, radius, radius, height)
	if show_model:
		_cast(cylinder(radius * 0.8, radius * 0.9, height * 0.95, 8), at(foot + Vector3.UP * height * 0.475))
