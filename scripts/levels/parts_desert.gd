extends "res://scripts/level_parts.gd"
## Builds one section of the sand ruins on top of level_parts.gd: sand islands with banded rock
## below, paved paths, ramps for the stone balls, walls, doorways and the Sculta props desert_*.
## Everything of a section becomes one vertex-coloured mesh plus one simple shadow stand-in.

const LandKit := preload("res://scripts/levels/land_kit.gd")
const DesertStyle := preload("res://scripts/levels/world_style.gd")
const DESERT_NEW := {
	"land": true, "trail": true, "market": true, "plants": true,
	"ruins": true, "temple": true, "far": true, "machines": true, "banners": true,
}

const SAND := Color(0.92, 0.70, 0.42)
const SAND_LIGHT := Color(0.96, 0.78, 0.50)
const SAND_DEEP := Color(0.83, 0.59, 0.37)
const PAVED := Color(0.93, 0.76, 0.60, MODEL_ALPHA)
const ROCK_TOP := Color(0.87, 0.53, 0.37)
const ROCK_BAND := Color(0.97, 0.76, 0.50)
const ROCK_MID := Color(0.77, 0.42, 0.33)
const ROCK_LOW := Color(0.61, 0.32, 0.31)
const STONE := Color("e7c59f")
const STONE_LOW := Color("b5633f")
## Lime plaster. The sun lifts it to about #E9D8B4 on screen; paler and coins fade into it.
const STONE_LIGHT := Color("d8c5a0")
const BLUE := Color(0.10, 0.64, 0.62)
const LANE := Color(0.62, 0.37, 0.30)
const LANE_EDGE := Color(0.46, 0.27, 0.25)
const LANE_WIDTH := 2.4
const WALL_HEIGHT := 4.3
const DUNE := Color(0.92, 0.70, 0.52)
const DUNE_LIGHT := Color(0.96, 0.79, 0.60)
const DUNE_LOW := Color(0.78, 0.53, 0.50)
## Marks water in the merged section mesh (see shaders/world_grass.gdshader).
const WATER_ALPHA := 251.0 / 255.0
## Corners of the outline of a table of rock.
const EDGE := 36
## The stone mouth of a ball lane is the model at this size, 2 m deep.
const MOUTH_SIZE := 1.1

static var _lamp: Mesh
## Models in red stone, by kind.
static var _red := {}
static var _desert_banner: ArrayMesh
## Model that the next thing() draws instead of its usual one ("" = the usual one).
var desert_dress := ""

## Plain version of the section for far away: cliffs, tops and the shadow stand-ins in one colour.
var _far_pieces: Array[Array] = []


## With a range the section is drawn in full only up to there, and as a plain shape beyond it.
func finish_far(near_range: float) -> void:
	for piece in _shadows:
		_far_pieces.append([painted(piece[0], STONE), &"", piece[2]])
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = merge(_far_pieces)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = near_range
	finish()
	(_root.get_node("Looks") as GeometryInstance3D).visibility_range_end = near_range
	_root.add_child(far)


static func _fan(points: PackedVector3Array, color: Color) -> ArrayMesh:
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	colors.resize(points.size())
	colors.fill(color)
	for i in range(1, points.size() - 1):
		indices.append_array(PackedInt32Array([0, i + 1, i]))
	return _colored_mesh(points, normals, colors, indices)


## Column or cone without a bottom, for things nobody comes close to.
static func far_shaft(top: float, bottom: float, height: float, sides: int, color: Color, lid := true) -> ArrayMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.cap_bottom = false
	mesh.cap_top = lid and top > 0.0
	return painted(mesh, color)


## The same mesh with one colour in all vertices.
static func painted(source: Mesh, color: Color) -> ArrayMesh:
	var from := source.surface_get_arrays(0)
	var colors := PackedColorArray()
	colors.resize((from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	return _colored_mesh(from[Mesh.ARRAY_VERTEX], from[Mesh.ARRAY_NORMAL], colors, from[Mesh.ARRAY_INDEX])


## Small flame-coloured lamp, unshaded so it can be seen in the shade too.
static func lamp_mesh() -> Mesh:
	if _lamp == null:
		_lamp = ball(0.17, 6)
		_lamp.material = unshaded(Color(1.0, 0.95, 0.42))
	return _lamp


static func unshaded(color: Color, from_vertices := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = from_vertices
	mat.vertex_color_is_srgb = from_vertices
	return mat


func paint(mesh: Mesh, color: Color, xform: Transform3D) -> void:
	_look(painted(mesh, color), &"", xform)


## Block of stone, solid and drawn. `foot` is the middle of its bottom.
func stone(foot: Vector3, size: Vector3, color := STONE, yaw := 0.0) -> void:
	solid_box(foot + Vector3.UP * size.y * 0.5, size)
	(_body.get_child(-1) as Node3D).rotation.y = yaw
	var place := Transform3D(Basis(Vector3.UP, yaw), foot + Vector3.UP * size.y * 0.5)
	paint(box(size), color, place)
	_cast(box(size - Vector3.ONE * 0.05), place)


# --- Ground -------------------------------------------------------------------------------------

## Outline of a table of rock, as offsets from its middle: a rounded rectangle that reaches at least
## rx and rz along the axes, with a soft uneven edge that only goes outward.
static func outline(top: Vector3, rx: float, rz: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rough := minf(0.5, minf(rx, rz) * 0.07)
	for i in EDGE:
		var angle := TAU * i / EDGE
		var dir := Vector2(sin(angle), cos(angle))
		var reach := pow(pow(absf(dir.x / rx), 4.0) + pow(absf(dir.y / rz), 4.0), -0.25)
		out.append(dir * (reach + rough * (0.5 + 0.25 * sin(i * 1.3 + top.z) + 0.25 * sin(i * 2.9 + top.x))))
	return out


## 1 on the edge of a table of rock, less inside.
static func table_reach(pos: Vector3, top: Vector3, rx: float, rz: float) -> float:
	return pow(pow(absf(pos.x - top.x) / rx, 4.0) + pow(absf(pos.z - top.z) / rz, 4.0), 0.25)


## Table of rock that stands in the dune sea; `foot` is the height of the dunes there. The solid
## part is deep enough that a falling player never gets inside the cliff.
func island(top: Vector3, rx: float, rz: float, foot := -20.0) -> void:
	var edge := outline(top, rx, rz)
	var points := PackedVector3Array()
	for spot in edge:
		points.append(Vector3(spot.x, 0, spot.y))
		points.append(Vector3(spot.x, -11.5, spot.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, top)
	var hull := PackedVector3Array()
	for spot in edge:
		hull.append(Vector3(spot.x, 0, spot.y))
	if DESERT_NEW.land:
		var style: Dictionary = DesertStyle.ROWS.desert
		var ground: Color = style.ground
		var sand := LandKit.Facets.new()
		var path := PackedVector2Array()
		for leg in route:
			if absf(leg[0].y - top.y) < 0.08 and absf(leg[1].y - top.y) < 0.08:
				if path.is_empty():
					path.append(Vector2(leg[0].x, leg[0].z))
				path.append(Vector2(leg[1].x, leg[1].z))
		var cap := PackedVector3Array([Vector3.ZERO])
		var triangles := PackedInt32Array()
		var count := hull.size()
		for ring in range(1, 5):
			for point in hull:
				cap.append(point * (ring * 0.25))
			for i in count:
				var here := 1 + (ring - 1) * count + i
				var next := 1 + (ring - 1) * count + (i + 1) % count
				if ring == 1:
					triangles.append_array([0, next, here])
				else:
					triangles.append_array([here - count, next, here, here - count, next - count, next])
		var sand_colors := PackedColorArray()
		sand_colors.resize(cap.size())
		sand_colors.fill(ground)
		sand.patch(cap, sand_colors, triangles)
		var rim := PackedVector2Array()
		for spot in edge:
			rim.append(spot + Vector2(top.x, top.z))
		LandKit.paint_ground(sand, rim, path, style, at(top))
		for i in sand.points.size():
			var point: Vector3 = top + sand.points[i]
			var wave := sin(point.z * 0.92 + point.x * 0.36 + sin(point.x * 0.47))
			var tone: Color = sand.colors[i].lerp(style.ground_shade, 0.36 * smoothstep(-0.4, 0.9, wave))
			sand.colors[i] = tone
		_look(sand.mesh(), &"", at(top))
		_look(_desert_cliff(top, edge, foot, style), &"", Transform3D.IDENTITY)
		# The distant proxy keeps the same edge and uses half as many samples.
		var outline_far := PackedVector2Array()
		for i in range(0, edge.size(), 2):
			outline_far.append(edge[i])
		_far_pieces.append([_desert_cliff(top, outline_far, foot, style, true), &"", Transform3D.IDENTITY])
		_far_pieces.append([_fan(hull, ground), &"", at(top)])
	else:
		_look(_sand_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
		var cliff := _cliff(top, edge, foot)
		_look(cliff, &"", Transform3D.IDENTITY)
		_far_pieces.append([cliff, &"", Transform3D.IDENTITY])
		_far_pieces.append([_fan(hull, SAND), &"", at(top)])
	_cast(cylinder(0.94, 0.88, 1.9, SIDES), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))


## Natural rock with soft level bands; the far copy keeps only one of them.
static func _desert_cliff(top: Vector3, edge: PackedVector2Array, foot: float, style: Dictionary, far := false) -> ArrayMesh:
	var deep := maxf(top.y - foot + 2.0, 12.8)
	var high: Color = style.rock
	var low: Color = style.rock_base
	var seam: Color = style.stratum
	var rings: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(0.24, 0, 0), Vector3(0.66, -0.12, 0.07), Vector3(2.0, 0.0, 0.11),
		Vector3(2.2, 0.20, 0.13), Vector3(3.15, 0.18, 0.13), Vector3(3.4, -0.12, 0.14),
		Vector3(5.3, -0.02, 0.15), Vector3(5.55, 0.22, 0.15), Vector3(6.6, 0.18, 0.15),
		Vector3(6.9, -0.10, 0.14), Vector3(deep, -0.58, 0.35),
	]
	var tones: Array[Color] = [style.lip, style.lip, high.darkened(0.06), high.darkened(0.04), seam, seam,
		low.lightened(0.06), high.darkened(0.08), seam.darkened(0.04), seam.darkened(0.08), low, DUNE_LOW]
	if far:
		rings = [rings[0], rings[1], rings[2], rings[3], rings[4], rings[5], rings[6], rings[11]]
		tones = [tones[0], tones[1], tones[2], tones[3], tones[4], tones[5], tones[6], tones[11]]
	return desert_layers(top, edge, rings, tones)


## Indexed rings with shared normals. Depth is downward, spread is radial in metres.
static func desert_layers(top: Vector3, edge: PackedVector2Array, rings: Array[Vector3], tones: Array[Color], roof := false) -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var count := edge.size()
	for row in rings.size():
		var profile: Vector3 = rings[row]
		for i in count:
			var shore := edge[i]
			var slope := shore.normalized()
			var wave := sin(TAU * float(i) / count * 5.0 + top.x * 0.3)
			var offset := shore + slope * (profile.y + profile.z * wave)
			points.append(top + Vector3(offset.x, -profile.x + profile.z * wave * 0.8, offset.y))
			colors.append(Color(tones[row].lerp(tones[row].darkened(0.10), wave * 0.5 + 0.5), MODEL_ALPHA))
			if row == 0:
				continue
			var a := (row - 1) * count + i
			var b := (row - 1) * count + (i + 1) % count
			order.append_array(PackedInt32Array([a, b, b + count, a, b + count, a + count]))
	var facets := LandKit.Facets.new()
	facets.patch(points, colors, order)
	if roof:
		# A flat top with corners of its own, so that the rim stays a crisp edge.
		var flat := PackedInt32Array()
		for i in range(1, count - 1):
			flat.append_array(PackedInt32Array([0, i + 1, i]))
		facets.patch(points.slice(0, count), colors.slice(0, count), flat)
	return facets.mesh()


## Eight flat side faces and two caps, with the original box extents.
static func _desert_chamfer(size: Vector3, tint: Color, cut: float) -> ArrayMesh:
	var u := size.x * 0.5
	var v := size.z * 0.5
	var bevel := minf(cut, minf(u, v) * 0.49)
	var edge := PackedVector2Array([
		Vector2(-u + bevel, v), Vector2(u - bevel, v), Vector2(u, v - bevel),
		Vector2(u, -v + bevel), Vector2(u - bevel, -v), Vector2(-u + bevel, -v),
		Vector2(-u, -v + bevel), Vector2(-u, v - bevel),
	])
	var facets := LandKit.Facets.new()
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for point in edge:
		top.append(Vector3(point.x, size.y * 0.5, point.y))
		bottom.append(Vector3(point.x, -size.y * 0.5, point.y))
	for i in edge.size():
		var n := (i + 1) % edge.size()
		var colors := PackedColorArray([tint, tint, tint.darkened(0.08), tint.darkened(0.08)])
		facets.patch(PackedVector3Array([top[i], top[n], bottom[n], bottom[i]]),
			colors, PackedInt32Array([0, 1, 2, 0, 2, 3]))
	for i in range(1, edge.size() - 1):
		facets.triangle(top[0], top[i + 1], top[i], tint, tint, tint)
		facets.triangle(bottom[0], bottom[i], bottom[i + 1], tint, tint, tint)
	return facets.mesh()


func desert_block(foot: Vector3, size: Vector3, tower := false, yaw := 0.0) -> void:
	var center := foot + Vector3.UP * size.y * 0.5
	var turn := Basis(Vector3.UP, yaw)
	solid_box(center, size)
	(_body.get_child(-1) as Node3D).rotation.y = yaw
	var cap := minf(0.26, size.y * 0.18)
	var rim := minf(0.12, size.x * 0.07)
	# The shadow stand-in stays inside the drawn faces, or they shade themselves in fine stripes.
	_cast(box(size - Vector3(rim + 0.12, 0.12, rim + 0.12)), Transform3D(turn, center))
	if tower:
		var obelisk: ArrayMesh = model("desert3_obelisk") if DesertStyle.V2.desert else null
		if obelisk != null:
			_look(obelisk, &"", at(foot, Vector3(1.4, size.y / 8.6, 1.4), Vector3(0, yaw, 0)))
			return
		var watch: ArrayMesh = model("wc2_desert_tower")
		if watch != null:
			_look(watch, &"", Transform3D(turn, foot))
			return
	var body_size := Vector3(size.x - rim, size.y - cap, size.z - rim)
	_look(_desert_chamfer(body_size, STONE, 0.12), &"", Transform3D(turn, center - Vector3.UP * cap * 0.5))
	_look(_desert_chamfer(Vector3(size.x, cap, size.z), STONE_LIGHT, 0.16),
		&"", Transform3D(turn, foot + Vector3.UP * (size.y - cap * 0.5)))
	paint(box(Vector3(size.x - rim * 0.65, cap * 0.60, size.z - rim * 0.65)),
		Color(BLUE, MODEL_ALPHA), Transform3D(turn, foot + Vector3.UP * (size.y - cap * 2.0)))


## Hand-clipped flat runs at jumps, ball lanes and pressure stones.
func desert_trail(top: Vector3, stones: Array, forward: Vector3) -> void:
	var style: Dictionary = DesertStyle.ROWS.desert.duplicate()
	# Raised stones for this level only; the shared row stays flush, as in the meadow.
	style.raised_path = true
	style.path_stone = STONE_LIGHT if top.z < -100.0 else Color("d99a61")
	style.path_relief = 0.018
	var previous := Vector3.ZERO
	for i in stones.size():
		var mark: Vector2 = stones[i]
		var center := Vector3(mark.x, top.y, mark.y)
		var direction := forward if i == 0 else (center - previous).normalized()
		previous = center
		style.seed = int(DesertStyle.ROWS.desert.seed) + 19 * i + roundi(top.z)
		var step := direction * (1.26 if i % 2 == 0 else -1.26)
		var line := PackedVector3Array([center - step, center + step])
		_look(LandKit.path_stones(line, style), &"", Transform3D.IDENTITY)


## Banded cliff below a table: [depth, how far out, colour]; the last bands widen into the sand.
static func _cliff(top: Vector3, edge: PackedVector2Array, foot: float) -> ArrayMesh:
	var deep := top.y - foot + 2.0
	var bands: Array[Array] = [
		[0.25, -0.12, ROCK_TOP], [1.15, 0.10, ROCK_TOP], [1.2, 0.34, ROCK_BAND], [1.75, 0.30, ROCK_BAND], [1.8, -0.10, ROCK_MID],
		[minf(4.6, deep * 0.3), 0.35, ROCK_MID], [minf(4.8, deep * 0.32), 0.62, ROCK_BAND], [minf(5.6, deep * 0.38), 0.45, ROCK_LOW],
		[deep * 0.72, 1.3, ROCK_LOW], [deep, 4.2, DUNE_LOW],
	]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var place := func(i: int, band: Array) -> Vector3:
		var spot := edge[i % EDGE]
		var rib: float = 0.28 * sin(i * 2.1 + top.x) * minf(band[0] / 3.0, 2.0)
		var out: Vector2 = spot + spot.normalized() * (band[1] + rib)
		return top + Vector3(out.x, -band[0], out.y)
	for k in range(1, bands.size()):
		for i in EDGE:
			var a: Vector3 = place.call(i, bands[k - 1])
			var b: Vector3 = place.call(i + 1, bands[k - 1])
			var c: Vector3 = place.call(i + 1, bands[k])
			var d: Vector3 = place.call(i, bands[k])
			var start := verts.size()
			verts.append_array(PackedVector3Array([a, b, c, d]))
			var normal := (c - a).cross(b - d).normalized()
			if normal.dot(Vector3(a.x - top.x, 0, a.z - top.z)) < 0.0:
				normal = -normal
			var tone := 0.05 * sin(i * 1.7 + k)
			for n in 4:
				normals.append(normal)
				var color: Color = bands[k - 1][2] if n < 2 and k > 7 else bands[k][2]
				colors.append(color.lightened(tone) if tone > 0.0 else color.darkened(-tone))
			indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	return _colored_mesh(verts, normals, colors, indices)


## Sand with the outline of the table: soft dunes of colour and a lip that hangs over the cliff.
func _sand_cap(top: Vector3, rx: float, rz: float, edge: PackedVector2Array) -> ArrayMesh:
	var count := edge.size()
	var rings := clampi(ceili(maxf(rx, rz) / 1.5), 2, 9)
	var noise := FastNoiseLite.new()
	noise.seed = 23
	noise.frequency = 0.11
	var verts := PackedVector3Array([top])
	var normals := PackedVector3Array([Vector3.UP])
	var colors := PackedColorArray([_sand_color(noise, top, top, 0.0)])
	var indices := PackedInt32Array()
	for k in range(1, rings + 1):
		var reach := k / float(rings)
		for spot in edge:
			var point := top + Vector3(spot.x, 0, spot.y) * reach
			verts.append(point)
			normals.append(Vector3.UP)
			colors.append(_sand_color(noise, point, top, reach))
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
		var hang := 0.26 + 0.24 * (0.5 + 0.5 * sin(i * 1.9))
		verts.append(top + flat)
		verts.append(top + flat - out * 0.05 + Vector3.DOWN * hang)
		for k in 2:
			normals.append((out + Vector3.UP * 0.25).normalized())
			colors.append(SAND_LIGHT if k == 0 else SAND_DEEP)
	for i in count:
		var here := skirt + i * 2
		var there := skirt + ((i + 1) % count) * 2
		indices.append_array(PackedInt32Array([here, there, there + 1, here, there + 1, here + 1]))
	return _colored_mesh(verts, normals, colors, indices)


func _sand_color(noise: FastNoiseLite, point: Vector3, top: Vector3, reach: float) -> Color:
	var patch := noise.get_noise_2d(point.x * 0.6, point.z * 1.5)
	var color := SAND.lerp(SAND_DEEP, smoothstep(0.08, 0.32, patch) * 0.7)
	color = color.lerp(SAND_LIGHT, smoothstep(0.08, 0.32, -patch))
	return color.lerp(SAND_DEEP, smoothstep(0.86, 1.0, reach) * 0.8)


## Way of flat stones along the route, set into the sand of this island.
func pave(top: Vector3, rx: float, rz: float, keep_clear: Array[Vector3]) -> void:
	var slab := far_shaft(0.60, 0.68, 0.1, 6, PAVED)
	var pale := far_shaft(0.60, 0.68, 0.1, 6, PAVED.lightened(0.25))
	var index := 0
	for leg in route:
		if absf(leg[0].y - top.y) > 0.1 or absf(leg[1].y - top.y) > 0.1:
			continue
		var length: float = leg[0].distance_to(leg[1])
		var ahead: Vector3 = (leg[1] - leg[0]).normalized()
		var side := ahead.cross(Vector3.UP)
		for i in int(length / 1.5):
			index += 1
			var spot: Vector3 = leg[0] + ahead * (0.75 + i * 1.5) + side * (0.3 * sin(index * 2.4))
			if table_reach(spot, top, rx, rz) > 0.93:
				continue
			if keep_clear.any(func(pos: Vector3) -> bool: return pos.distance_to(spot) < 2.3):
				continue
			var turn := atan2(ahead.x, ahead.z) + 0.12 * sin(index * 5.1)
			_look(slab if index % 3 else pale, &"", at(spot + Vector3.DOWN * 0.012, Vector3(1.35 + 0.3 * sin(index * 1.7), 1, 1.0 + 0.12 * sin(index * 2.9)), Vector3(0, turn, 0)))


## Flat stone floor or step. `top` is the middle of its upper face.
func floor_slab(top: Vector3, size: Vector3) -> void:
	solid_box(top + Vector3.DOWN * size.y * 0.5, size)
	paint(box(size - Vector3(0.1, 0, 0.1)), STONE_LOW, at(top + Vector3.DOWN * size.y * 0.5))
	paint(box(Vector3(size.x, 0.28, size.z)), STONE_LIGHT, at(top + Vector3.DOWN * 0.13))
	_cast(box(size - Vector3.ONE * 0.1), at(top + Vector3.DOWN * size.y * 0.5))


## Round step of stone on a pillar that fades into the depth.
func drum_step(top: Vector3, radius: float) -> void:
	solid_prism(top, radius, radius, 0.9)
	paint(cylinder(radius, radius, 0.3, SIDES), STONE_LIGHT, at(top + Vector3.DOWN * 0.15))
	paint(cylinder(radius * 0.94, radius * 0.8, 0.6, SIDES), BLUE, at(top + Vector3.DOWN * 0.55))
	_cast(cylinder(radius * 0.95, radius * 0.85, 0.7, 10), at(top + Vector3.DOWN * 0.4))
	pillar(top + Vector3.DOWN * 0.8, radius * 0.6, 9.0)


func pillar(top: Vector3, radius: float, length: float) -> void:
	paint(cylinder(radius, radius, length * 0.35, 8), STONE_LOW, at(top + Vector3.DOWN * length * 0.175))
	paint(cylinder(radius, radius * 0.5, length * 0.65, 8), ROCK_MID, at(top + Vector3.DOWN * length * 0.675))


# --- Balls --------------------------------------------------------------------------------------

## Basis of a way: -Z along it, X to its right, Y out of the ground.
static func way_basis(from: Vector3, to: Vector3) -> Basis:
	var ahead := (to - from).normalized()
	var right := ahead.cross(Vector3.UP).normalized()
	return Basis(right, right.cross(ahead), -ahead)


## Dark groove the balls roll in, and the stone mouth they come out of (at `from`).
func lane(from: Vector3, to: Vector3, block_at_end: bool) -> void:
	var turn := way_basis(from, to)
	var length := from.distance_to(to)
	var mid := (from + to) * 0.5
	if DESERT_NEW.machines:
		var ink := LandKit.Facets.new()
		var stop := length - (0.0 if block_at_end else 0.32)
		for side: float in [-1.0, 1.0]:
			var edge := Vector3(side * (LANE_WIDTH * 0.5 - 0.09), 0.012, 0)
			_desert_line(ink, edge, edge - Vector3.BACK * stop, 0.10, Color("ad6850"))
		for i in int(length / 3.0):
			var spot := Vector3(0, 0.012, -1.7 - i * 3.0)
			for side: float in [-1.0, 1.0]:
				_desert_line(ink, spot + Vector3(side * 0.48, 0, 0.31), spot, 0.15, Color("e8b078"))
		paint(box(Vector3(LANE_WIDTH, 0.04, stop)), Color(Color("523335"), MODEL_ALPHA),
			Transform3D(turn, from - turn.z * stop * 0.5 - turn.y * 0.015))
		_look(ink.mesh(), &"", Transform3D(turn, from))
	else:
		paint(box(Vector3(LANE_WIDTH, 0.06, length)), LANE, Transform3D(turn, mid + turn.y * 0.012))
		for side: float in [-1.0, 1.0]:
			paint(box(Vector3(0.16, 0.10, length)), LANE_EDGE, Transform3D(turn, mid + turn.x * side * LANE_WIDTH * 0.5 + turn.y * 0.02))
		for i in int(length / 3.0):
			var spot := from - turn.z * (1.7 + i * 3.0) + turn.y * 0.05
			paint(cylinder(0.0, 0.55, 0.03, 3), SAND_DEEP, Transform3D(turn * Basis(Vector3.UP, PI), spot))
	var flat := Vector3(turn.z.x, 0, turn.z.z).normalized()
	var yaw := atan2(-flat.x, -flat.z)
	var house := from + flat * 0.95 * MOUTH_SIZE
	house.y = from.y
	var mouth: ArrayMesh = model("wc2_desert_spout") if DESERT_NEW.machines else null
	var place := at(house, Vector3.ONE * MOUTH_SIZE, Vector3(0, yaw, 0))
	if mouth != null:
		_look(mouth, &"", place)
	else:
		prop("desert_spout", place)
	# Two side walls and a roof: the inside stays free for the ball, the roof can be stood on.
	for part: Array in [[Vector3(-1.29, 1.3, 0), Vector3(0.4, 2.6, 2.1)], [Vector3(1.29, 1.3, 0), Vector3(0.4, 2.6, 2.1)], [Vector3(0, 1.3, -0.9), Vector3(2.6, 2.6, 0.3)], [Vector3(0, 2.75, 0), Vector3(3.2, 0.5, 2.3)]]:
		solid_box(house + Basis(Vector3.UP, yaw) * (part[0] as Vector3), part[1])
		(_body.get_child(-1) as Node3D).rotation.y = yaw
	if block_at_end:
		stone(Vector3(to.x, to.y - 0.2, to.z) - flat * 1.45, Vector3(2.0, 1.1, 0.9), STONE_LOW, yaw)


## Ramp of stone with low walls on both sides. `from` is the middle of its lower edge.
func ramp(from: Vector3, to: Vector3, width: float) -> void:
	var turn := way_basis(from, to)
	var length := from.distance_to(to)
	var mid := (from + to) * 0.5
	var size := Vector3(width, 1.0, length)
	_solid_turned(mid - turn.y * 0.5, size, turn)
	paint(box(size), STONE_LIGHT, Transform3D(turn, mid - turn.y * 0.5))
	_cast(box(size - Vector3.ONE * 0.08), Transform3D(turn, mid - turn.y * 0.5))
	# Joints between the big plates.
	for i in range(1, int(length / 2.5)):
		paint(box(Vector3(width, 0.03, 0.09)), STONE_LOW, Transform3D(turn, from - turn.z * i * 2.5 + turn.y * 0.004))
	for side: float in [-1.0, 1.0]:
		var rail := Vector3(0.5, 0.9, length)
		var place := mid + turn.x * side * (width * 0.5 - 0.25) + turn.y * 0.45
		_solid_turned(place, rail, turn)
		paint(box(rail), STONE_LOW, Transform3D(turn, place))
		paint(box(Vector3(0.62, 0.16, length)), STONE_LIGHT, Transform3D(turn, place + turn.y * 0.45))
		_cast(box(rail), Transform3D(turn, place))
	for share: float in [0.2, 0.5, 0.8]:
		var under := from.lerp(to, share) + Vector3.DOWN * 0.9
		for side: float in [-1.0, 1.0]:
			pillar(under + turn.x * side * (width * 0.5 - 1.2), 0.8, 9.0)


func _solid_turned(center: Vector3, size: Vector3, turn: Basis) -> void:
	solid_box(center, size)
	(_body.get_child(-1) as Node3D).basis = turn


# --- Ruins --------------------------------------------------------------------------------------

## Wall along X with a doorway in the middle (4 m wide, 4 m high), wide enough that nobody can run
## around it. `left` and `right` are the lengths of the two halves from the middle.
func door_wall(foot: Vector3, left: float, right: float) -> void:
	for half: Array in [[-1.0, left], [1.0, right]]:
		var side: float = half[0]
		var long: float = half[1] - 2.0
		var middle := foot + Vector3.RIGHT * side * (2.0 + long * 0.5)
		var wall: ArrayMesh = model("desert3_wall") if DESERT_NEW.ruins and DesertStyle.V2.desert else null
		if wall != null:
			var size := Vector3(long, WALL_HEIGHT + 0.3, 1.0)
			var center := middle + Vector3.DOWN * 0.3 + Vector3.UP * size.y * 0.5
			solid_box(center, size)
			_cast(box(size), at(center))
			_look(wall, &"", at(middle, Vector3(long / 8.6, 1.0, 1.0)))
			continue
		stone(middle + Vector3.DOWN * 0.3, Vector3(long, WALL_HEIGHT + 0.3, 1.0), STONE)
		if DESERT_NEW.ruins:
			_look(_desert_chamfer(Vector3(long, 0.24, 1.08), Color("ffd6a0"), 0.11), &"",
				at(middle + Vector3.UP * (WALL_HEIGHT - 0.12)))
			paint(box(Vector3(long, 0.27, 1.04)), Color(BLUE, MODEL_ALPHA), at(middle + Vector3.UP * 3.32))
			# Its inner face and band must not lie in the plane where the wall ends, or they flicker.
			_desert_column(at(foot + Vector3.RIGHT * side * 2.47), WALL_HEIGHT)
			continue
		paint(box(Vector3(long, 0.5, 1.12)), STONE_LOW, at(middle + Vector3.UP * 0.25))
		paint(box(Vector3(long, 0.3, 1.1)), BLUE, at(middle + Vector3.UP * 3.3))
		# Set-in stones and broken battlements of different heights.
		for i in int(long / 1.5):
			var x := middle.x - long * 0.5 + 0.75 + i * 1.5
			for face: float in [-1.0, 1.0]:
				paint(box(Vector3(0.9, 0.42, 0.06)), STONE_LOW if i % 2 else STONE_LIGHT, at(Vector3(x, foot.y + 1.0 + 0.75 * ((i * 2) % 3), foot.z + face * 0.5)))
			var high := 0.35 + 0.3 * ((i * 5) % 3)
			paint(box(Vector3(0.95, high, 1.0)), STONE_LIGHT, at(Vector3(x, foot.y + WALL_HEIGHT + high * 0.5, foot.z)))
		paint(box(Vector3(0.7, WALL_HEIGHT + 0.5, 1.2)), STONE_LIGHT, at(foot + Vector3(side * 2.4, WALL_HEIGHT * 0.5 + 0.25, 0)))
	solid_box(foot + Vector3.UP * (WALL_HEIGHT + 0.25), Vector3(5.6, 0.5, 1.1))
	if DESERT_NEW.ruins:
		var beam := at(foot + Vector3.UP * (WALL_HEIGHT + 0.25))
		_look(_desert_chamfer(Vector3(5.60, 0.50, 1.10), Color("f6c28b"), 0.14), &"", beam)
		_cast(box(Vector3(5.6, 0.5, 1.1)), beam)
		for side: float in [-1.0, 1.0]:
			var mark := beam.origin + Vector3(0, 0, side * 0.551)
			paint(cylinder(0.24, 0.22, 0.055, 10), Color(1.0, 0.76, 0.20, MODEL_ALPHA), at(mark, Vector3.ONE, Vector3(PI / 2, 0, 0)))
	else:
		paint(box(Vector3(5.8, 0.7, 1.3)), STONE_LIGHT, at(foot + Vector3.UP * (WALL_HEIGHT + 0.35)))
		_cast(box(Vector3(5.6, 0.5, 1.1)), at(foot + Vector3.UP * (WALL_HEIGHT + 0.35)))
		paint(cylinder(0.62, 0.62, 1.44, 10), Color(1.0, 0.76, 0.20), at(foot + Vector3.UP * (WALL_HEIGHT + 0.55), Vector3.ONE, Vector3(PI / 2, 0, 0)))


## Shallow pond with a rim of stones; the player can walk through it.
func pond(center: Vector3, rx: float, rz: float) -> void:
	paint(cylinder(1.0, 1.0, 0.04, 18), STONE_LOW, at(center + Vector3.UP * 0.005, Vector3(rx + 0.35, 1, rz + 0.35)))
	paint(cylinder(1.0, 1.0, 0.04, 18), Color(BLUE, WATER_ALPHA), at(center + Vector3.UP * 0.025, Vector3(rx, 1, rz)))
	paint(cylinder(1.0, 1.0, 0.04, 14), Color(0.18, 0.74, 0.69, WATER_ALPHA), at(center + Vector3(-0.3, 0.035, 0.2), Vector3(rx * 0.72, 1, rz * 0.66)))
	for i in 11:
		var angle := TAU * i / 11.0
		paint(box(Vector3(0.75, 0.22, 0.42)), STONE if i % 2 else STONE_LIGHT, at(center + Vector3(sin(angle) * (rx + 0.2), 0.08, cos(angle) * (rz + 0.2)), Vector3.ONE, Vector3(0, angle, 0)))


## Mesh of a rising slab (rising_slab.gd): plates with golden edges, the top at y = 0.
static func slab_mesh(size: Vector3) -> ArrayMesh:
	if DESERT_NEW.machines:
		var deck := _desert_chamfer(size, Color(Color("e5a876"), MODEL_ALPHA), 0.09)
		var ink := LandKit.Facets.new()
		for side: float in [-1.0, 1.0]:
			var corner := Vector3(side * (size.x * 0.5 - 0.18), 0.008, size.z * 0.5 - 0.08)
			_desert_line(ink, corner, Vector3(corner.x, corner.y, -corner.z), 0.22, Color("ffcb40"))
		var rows := maxi(1, floori(size.z / 1.8))
		for i in rows:
			var at_z := size.z * (0.5 - float(i + 1) / (rows + 1))
			for side: float in [-1.0, 1.0]:
				_desert_line(ink, Vector3(side * 0.50, 0.008, at_z + 0.32),
					Vector3(0, 0.008, at_z), 0.15, Color("fff0b2"))
		return merge([[deck, &"", at(Vector3.DOWN * size.y * 0.5)], [ink.mesh(), &"", Transform3D.IDENTITY]])
	var pieces: Array[Array] = [
		[painted(box(Vector3(size.x - 0.2, size.y - 0.2, size.z - 0.2)), STONE_LOW), &"", at(Vector3.DOWN * (size.y * 0.5 + 0.08))],
	]
	var plates := maxi(int(size.z / 1.8), 1)
	var long := size.z / plates
	for i in plates:
		pieces.append([painted(box(Vector3(size.x, 0.24, long - 0.08)), STONE_LIGHT if i % 2 else STONE), &"", at(Vector3(0, -0.12, -size.z * 0.5 + (i + 0.5) * long))])
	for side: float in [-1.0, 1.0]:
		pieces.append([painted(box(Vector3(0.3, 0.12, size.z)), Color(0.90, 0.62, 0.18)), &"", at(Vector3(side * (size.x * 0.5 - 0.16), 0.0, 0))])
	return merge(pieces)


## Broken wall between two points: stones of different heights, solid, highest at the ends.
func ruin_wall(from: Vector3, to: Vector3, high: float) -> void:
	var length := from.distance_to(to)
	var count := maxi(int(length / 1.5), 1)
	var ahead := (to - from) / count
	var yaw := atan2(-ahead.z, ahead.x)
	for i in count:
		var share := absf(i + 0.5 - count * 0.5) / (count * 0.5)
		var tall := high * clampf(0.35 + 0.65 * share + 0.16 * sin(i * 2.7 + from.x), 0.25, 1.0)
		var foot := from + ahead * (i + 0.5)
		stone(foot + Vector3.DOWN * 0.1, Vector3(ahead.length() + 0.02, tall + 0.1, 0.7), STONE_LIGHT, yaw)
		var place := at(foot, Vector3.ONE, Vector3(0, yaw, 0))
		if DESERT_NEW.ruins:
			if tall > high * 0.66:
				_look(_desert_chamfer(Vector3(ahead.length(), 0.19, 0.74), STONE, 0.08),
					&"", place * at(Vector3.UP * (tall - 0.095)))
			continue
		paint(box(Vector3(ahead.length() + 0.06, 0.36, 0.86)), STONE_LOW, place * at(Vector3.UP * 0.18))
		if tall > high * 0.8:
			paint(box(Vector3(ahead.length() + 0.1, 0.22, 0.88)), STONE_LIGHT, place * at(Vector3.UP * (tall - 0.05)))
			paint(box(Vector3(ahead.length() + 0.04, 0.2, 0.76)), BLUE, place * at(Vector3.UP * (tall - 0.5)))


## Steps that are walked like a ramp. `from` and `to` are the middles of the lower and upper edge.
func stairs(from: Vector3, to: Vector3, width: float) -> void:
	var turn := way_basis(from, to)
	var length := from.distance_to(to)
	_solid_turned((from + to) * 0.5 - turn.y * 0.3, Vector3(width, 0.6, length), turn)
	var count := maxi(ceili((to.y - from.y) / 0.10), 2)
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var yaw := atan2(-flat.x, -flat.z)
	for i in count:
		var high := (to.y - from.y) * (i + 0.5) / count
		var middle := from + flat * (i + 0.5) / count
		paint(box(Vector3(width, high + 0.3, flat.length() / count)), STONE_LIGHT if i % 2 else STONE, at(middle + Vector3.UP * (high * 0.5 - 0.15), Vector3.ONE, Vector3(0, yaw, 0)))


## Water that runs from the pond over the edge and down the cliff.
func waterfall(from: Vector3, lip: Vector3, bottom: Vector3, width: float) -> void:
	const WATER := Color(BLUE, WATER_ALPHA)
	var mid := (from + lip) * 0.5
	paint(box(Vector3(width + 0.5, 0.05, from.distance_to(lip))), STONE_LOW, at(mid + Vector3.UP * 0.01))
	paint(box(Vector3(width, 0.05, from.distance_to(lip) + 0.3)), WATER, at(mid + Vector3.UP * 0.03 + (lip - from).normalized() * 0.15))
	var high := lip.y - bottom.y
	for i in 5:
		var x := (i - 2) * width / 5.0
		var out := 0.12 * (i % 2)
		paint(box(Vector3(width / 5.0 + 0.02, high, 0.14)), [WATER, Color(0.45, 0.86, 0.90, WATER_ALPHA), Color(0.78, 0.96, 0.98, WATER_ALPHA)][(i * 2) % 3], at(Vector3(lip.x + x, lip.y - high * 0.5 + 0.03, lip.z + 0.34 + out)))
	paint(cylinder(1.0, 1.2, 0.12, 12), Color(0.86, 0.98, 1.0, WATER_ALPHA), at(bottom + Vector3(0, 0.05, 0.5), Vector3(width * 0.62, 1, 0.6)))


## Cracked sandstone plate for crumble_plate.gd, the top at y = 0.
static func cracked_mesh(size: float) -> ArrayMesh:
	if DESERT_NEW.machines:
		var slab := _desert_chamfer(Vector3(size, 0.45, size), Color(Color("d98257"), MODEL_ALPHA), 0.10)
		var ink := LandKit.Facets.new()
		var split := PackedVector2Array([Vector2(-0.49, 0.25), Vector2(-0.19, 0.14),
			Vector2(-0.23, -0.01), Vector2(0.05, 0.05), Vector2(0.17, -0.16), Vector2(0.49, -0.22)])
		for i in range(1, split.size()):
			var a := Vector3(split[i - 1].x * size, 0.008, split[i - 1].y * size)
			var b := Vector3(split[i].x * size, 0.008, split[i].y * size)
			_desert_line(ink, a, b, 0.095, Color("773f3d"))
		_desert_line(ink, Vector3(-0.19 * size, 0.008, 0.14 * size), Vector3(-0.02 * size, 0.008, 0.48 * size), 0.065, Color("773f3d"))
		_desert_line(ink, Vector3(0.17 * size, 0.008, -0.16 * size), Vector3(0.06 * size, 0.008, -0.48 * size), 0.065, Color("773f3d"))
		return merge([[slab, &"", at(Vector3.DOWN * 0.225)], [ink.mesh(), &"", Transform3D.IDENTITY]])
	var pieces: Array[Array] = []
	# Five stones with dark gaps between them: anybody can see that this will not hold.
	for part: Array in [[-0.27, -0.24, 0.42, 0.48, 0.0], [0.22, -0.29, 0.50, 0.38, 0.03], [0.28, 0.17, 0.38, 0.48, -0.03], [-0.14, 0.27, 0.42, 0.42, 0.02], [-0.40, 0.18, 0.14, 0.34, 0.0]]:
		var wide := Vector3(part[2] * size, 0.34, part[3] * size)
		pieces.append([painted(box(wide), STONE_LIGHT if part[4] > 0.0 else Color(0.97, 0.80, 0.52)), &"", at(Vector3(part[0] * size, -0.17 - absf(part[4]) * 0.6, part[1] * size), Vector3.ONE, Vector3(0, part[4] * 2.0, 0))])
	pieces.append([painted(cylinder(size * 0.62, size * 0.36, 0.35, 4), Color(0.48, 0.25, 0.24)), &"", at(Vector3.DOWN * 0.36, Vector3.ONE, Vector3(0, PI / 4, 0))])
	return merge(pieces)


## Under each pillar of the gate a stone step and a ledge over the red foot, and up the shaft
## courses of the darker stone of its ring. The sizes are those of the arch at 1.3 and lie round
## the pillars' own solids.
func _arch_feet(frame: Transform3D, grow: float) -> void:
	for side: float in [-4.1, 4.1]:
		var pieces: Array[Array] = [
			[Vector3(2.3, 0.22, 2.62), 0.11, STONE_LIGHT.darkened(0.12)],
			[Vector3(2.08, 0.16, 2.38), 0.9, STONE],
			[Vector3(1.76, 0.72, 2.13), 2.1, STONE.darkened(0.11)],
			[Vector3(1.76, 0.72, 2.13), 3.75, STONE.darkened(0.11)],
			[Vector3(1.96, 0.2, 2.3), 5.0, STONE_LIGHT],
		]
		for piece: Array in pieces:
			paint(box(piece[0] * grow), piece[2], frame * at(Vector3(side, piece[1], 0) * grow))


func hut_course(foot: Vector3, size: Vector3) -> void:
	var course := LandKit.Facets.new()
	var center := foot + Vector3.UP * size.y
	var half := Vector3.RIGHT * size.x * 0.5
	LandKit.edge_course(course, center - half, center + half, DesertStyle.ROWS.desert)
	if not course.points.is_empty():
		_look(course.mesh(), &"", Transform3D.IDENTITY)


## Flat plaster paving with a turquoise ring, only to look at; `size.y` = 0 makes a round court.
func court(top: Vector3, size: Vector2) -> void:
	if size.y == 0.0:
		paint(cylinder(size.x, size.x, 0.02, 20), Color(BLUE, MODEL_ALPHA), at(top + Vector3.UP * 0.0))
		paint(cylinder(size.x - 0.3, size.x - 0.3, 0.02, 20), Color(STONE_LIGHT, MODEL_ALPHA), at(top + Vector3.UP * 0.006))
		return
	paint(box(Vector3(size.x, 0.02, size.y)), Color(BLUE, MODEL_ALPHA), at(top + Vector3.UP * 0.0))
	paint(box(Vector3(size.x - 0.6, 0.02, size.y - 0.6)), Color(STONE_LIGHT, MODEL_ALPHA), at(top + Vector3.UP * 0.006))


func sun_tiles(runs: Array[Array]) -> void:
	var ink := LandKit.Facets.new()
	for run in runs:
		var start: Vector3 = run[0]
		var end: Vector3 = run[1]
		var count := ceili(start.distance_to(end) / 0.72)
		var gap := (end - start).normalized() * 0.012
		for i in count:
			var a := start.lerp(end, float(i) / count) + Vector3.UP * 0.035
			var b := start.lerp(end, float(i + 1) / count) + Vector3.UP * 0.035
			_desert_line(ink, a + gap, b - gap, 0.32, BLUE if i % 3 else BLUE.darkened(0.15))
	_look(ink.mesh(), &"", Transform3D.IDENTITY)


static func _desert_line(out: LandKit.Facets, from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var side := (to - from).cross(Vector3.UP).normalized() * width * 0.5
	var tint := Color(color, MODEL_ALPHA)
	out.triangle(from - side, to + side, from + side, tint, tint, tint)
	out.triangle(from - side, to - side, to + side, tint, tint, tint)


# --- Props --------------------------------------------------------------------------------------

## A model of pale stone in the red stone of the ruins; bands and shadows keep their colour.
static func _ruddy(kind: String) -> Mesh:
	if not _red.has(kind):
		var arrays := model("desert_" + kind).surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			if colors[i].r > colors[i].b:
				colors[i] = Color(colors[i].r * 0.96, colors[i].g * 0.77, colors[i].b * 0.80, colors[i].a)
		_red[kind] = _colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
	return _red[kind]


## Star of stiff leaves, close to the ground.
func agave(foot: Vector3, size: float, color: Color) -> void:
	var leaves: ArrayMesh = model("desert3_agave") if DesertStyle.V2.desert else null
	if leaves != null:
		_look(leaves, &"", at(foot, Vector3.ONE * size, Vector3(0, foot.x, 0)))
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var turn := Basis(Vector3.UP, TAU * i / 7.0 + foot.x)
		var tip := turn * Vector3(0, 0.75 + 0.2 * (i % 2), 0.62)
		var ridge := turn * Vector3(0, 0.34, 0.36)
		for side: float in [-1.0, 1.0]:
			var edge := turn * Vector3(side * 0.17, 0.40, 0.28)
			for leaf: PackedVector3Array in [PackedVector3Array([Vector3.ZERO, ridge, edge]), PackedVector3Array([edge, ridge, tip])]:
				var normal := (leaf[2] - leaf[0]).cross(leaf[1] - leaf[0]).normalized()
				var turned_in := normal.y < 0.0
				tool.set_color(color if side > 0.0 else color.darkened(0.14))
				tool.set_normal(-normal if turned_in else normal)
				for k: int in ([0, 2, 1] if turned_in else [0, 1, 2]):
					tool.add_vertex(leaf[k])
	tool.index()
	_look(tool.commit(), &"", at(foot, Vector3.ONE * size))


## A desert_* model with collision and a plain shadow stand-in, by kind.
func thing(kind: String, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var place := at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))
	var visual: Mesh = null
	var replacement := desert_dress
	if not DesertStyle.V2.desert:
		replacement = ""
	elif replacement.is_empty():
		match kind:
			"cactus":
				replacement = "agave"
			"stall":
				replacement = "awning"
			"arch":
				replacement = "arch"
			"palm":
				replacement = "palm_low"
	# A palm beside the spawn is drawn smaller, so that its crown stays in the picture.
	var small := replacement == "palm_small"
	if small:
		replacement = "palm_low"
	var custom: ArrayMesh = model("desert3_" + replacement) if not replacement.is_empty() else null
	if custom != null:
		var frame := place
		match replacement:
			"arch":
				frame.basis = frame.basis.scaled(Vector3(0.76, 0.56, 0.72))
			"awning", "canopy":
				frame.basis = frame.basis.scaled(Vector3(1.07, 0.94, 1.18))
				frame.origin += frame.basis.z * 0.44
			"pots":
				frame.basis = frame.basis.scaled(Vector3.ONE * 0.68)
			"palm_low":
				# Lower than the model, so that the crown is in view from behind the player.
				frame.basis = frame.basis.scaled(Vector3.ONE * (0.72 if small else 0.85))
			"columns":
				frame = frame * at(Vector3(0.9, 0, 0), Vector3(0.8, 0.43, 0.8))
		_look(custom, &"", frame)
	if custom != null:
		visual = custom
	elif (DESERT_NEW.market and kind in ["stall", "house", "pot"]) or (DESERT_NEW.plants and kind in ["palm", "cactus"]):
		visual = model("wc2_desert_" + kind)
	elif DESERT_NEW.ruins and kind == "arch":
		visual = model("wc2_desert_arch")
	elif DESERT_NEW.ruins and kind in ["column", "stub"]:
		var height := 4.0 if kind == "column" else 1.6
		_desert_column(place, height)
	elif DESERT_NEW.banners and kind == "banner":
		visual = _desert_cloth()
	if custom == null and visual != null:
		_look(visual, &"", place)
	elif custom == null and not (DESERT_NEW.ruins and kind in ["column", "stub"]):
		_look(_ruddy(kind) if kind in ["column", "stub", "arch"] else model("desert_" + kind), &"", place)
	match kind:
		"palm":
			solid_box(foot + Vector3.UP * 1.5 * size, Vector3(0.45, 3.0 * size, 0.45))
			if custom != null:
				var trunk := 8.6 if replacement == "palm" else (3.3 if small else 3.9)
				_cast(cylinder(0.26, 0.33, trunk, 6), place * at(Vector3(0.2, trunk * 0.5, 0)))
				_cast(box(Vector3(3.2, 0.48, 3.0)), place * at(Vector3(trunk * 0.085, trunk, 0)))
			elif DESERT_NEW.plants and visual != null:
				_cast(cylinder(0.17, 0.21, 3.3, 5), place * at(Vector3(0.19, 1.65, 0), Vector3.ONE, Vector3(0, 0, -0.13)))
				for i in 6:
					var angle := TAU * i / 6.0 + 0.2
					_cast(box(Vector3(0.48, 0.09, 1.07)),
						place * at(Vector3(0.41 + sin(angle) * 0.73, 3.43, cos(angle) * 0.73), Vector3.ONE, Vector3(0, angle, 0)))
			else:
				_cast(cylinder(0.14, 0.2, 3.4, 5), place * at(Vector3(0.3, 1.7, 0), Vector3.ONE, Vector3(0, 0, -0.18)))
				for i in 7:
					var angle := TAU * i / 7.0
					_cast(box(Vector3(1.5, 0.06, 0.45)), place * at(Vector3(0.7 + cos(angle) * 0.85, 3.42, -sin(angle) * 0.85), Vector3.ONE, Vector3(0, angle, 0)))
		"cactus":
			# Drawn as an agave it stops the body in the shape of its stiff leaves.
			if replacement == "agave" and custom != null:
				var shape := ConvexPolygonShape3D.new()
				shape.points = place * custom.get_faces()
				_add_shape(shape, Vector3.ZERO)
			else:
				solid_prism(foot + Vector3.UP * 1.7 * size, 0.36 * size, 0.36 * size, 1.7 * size)
			_cast(cylinder(0.24, 0.28, 1.6, 6), place * at(Vector3.UP * 0.8))
			_cast(box(Vector3(1.4, 0.2, 0.2)), place * at(Vector3.UP * 0.66))
		"column":
			solid_box(foot + Vector3.UP * 2.0 * size, Vector3(1.0, 4.0, 1.0) * size)
			if size > 1.1:
				_column_tip(foot + Vector3.UP * 4.0 * size, 0.56 * size)
			_cast(cylinder(0.4, 0.46, 3.9, 6), place * at(Vector3.UP * 1.95))
			_cast(box(Vector3(1.3, 0.25, 1.3)), place * at(Vector3.UP * 3.82))
		"stub":
			solid_box(foot + Vector3.UP * 0.8 * size, Vector3(1.0, 1.6, 1.0) * size)
			_cast(cylinder(0.4, 0.46, 1.6, 6), place * at(Vector3.UP * 0.8))
		"drum":
			solid_box(foot + Vector3.UP * 0.44 * size, Vector3(1.4, 0.88, 0.9) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(Vector3(1.4, 0.78, 0.78)), place * at(Vector3.UP * 0.42))
		"arch":
			if custom != null:
				_arch_feet(place.orthonormalized(), size / 1.3)
			# The drawn posts of the new arch go on to its lintel. The arch of the stair landing is
			# seen from the way to the top: nothing to stand on below its lintel there. Lower down
			# the taller posts would only be in the camera's way.
			var post := 5.15 if custom != null and foot.y > 10.0 else 4.0
			for side: float in [-1.0, 1.0]:
				solid_box(place * Vector3(side * 3.15, post * 0.5, 0), Vector3(1.1, post, 1.1) * size)
				(_body.get_child(-1) as Node3D).rotation.y = yaw
				_cast(box(Vector3(1.0, 4.0, 1.0)), place * at(Vector3(side * 3.15, 2.0, 0)))
			if not DESERT_NEW.ruins or visual == null:
				_cast(box(Vector3(7.6, 0.7, 1.1)), place * at(Vector3.UP * 4.45))
		"pot":
			solid_box(foot + Vector3.UP * 0.4 * size, Vector3(0.7, 0.8, 0.7) * size)
			_cast(cylinder(0.3, 0.26, 0.7, 6), place * at(Vector3.UP * 0.4))
		"rock":
			solid_prism(foot + Vector3.UP * size, 0.84 * size, 0.84 * size, size)
			_cast(cylinder(0.5, 0.85, 0.9, 7), place * at(Vector3.UP * 0.45))
		"banner":
			_cast(cylinder(0.06, 0.06, 3.5, 4), place * at(Vector3.UP * 1.75))
			_cast(box(Vector3(1.0, 1.6, 0.05)), place * at(Vector3(0.62, 2.5, 0)))
		"stall":
			solid_box(place * Vector3(0, 2.4, 0), Vector3(4.2, 0.2, 2.9) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			# The counter of the awning stall is deeper than the old one.
			var deep := 1.55 if custom != null else 1.0
			solid_box(place * Vector3(0, 0.47, 0.05 + deep * 0.5), Vector3(3.8 if custom != null else 4.0, 0.94, deep) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(Vector3(4.2, 0.15, 2.9)), place * at(Vector3.UP * 2.4))
			_cast(box(Vector3(3.7, 0.9, 0.8)), place * at(Vector3(0, 0.45, 0.55)))
		"house":
			solid_box(place * Vector3(0, 1.8, 0), Vector3(5.2, 3.6, 4.2) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(Vector3(5.0, 3.5, 4.0)), place * at(Vector3.UP * 1.75))
		"fennec":
			_statue_solids(visual if visual != null else model("desert_fennec"), place)
			_cast(cylinder(1.2, 2.0, 6.0, 8), place * at(Vector3(0, 3.0, -0.4)))
			_cast(ball(1.5, 8), place * at(Vector3(0, 6.4, 0.3)))
		"sun":
			solid_box(foot + Vector3.UP * 0.85 * size, Vector3(5.2, 1.7, 1.6) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(cylinder(1.65, 1.65, 0.5, 10), place * at(Vector3.UP * 4.6, Vector3.ONE, Vector3(PI / 2, 0, 0)))
			_cast(box(Vector3(5.2, 0.55, 1.6)), place * at(Vector3.UP * 0.3))


## A sitting statue: one hull round its body and legs, one round its head and ears, both as drawn.
## The wide plinth under it is a low step and stays passable.
func _statue_solids(mesh: Mesh, place: Transform3D) -> void:
	var body := PackedVector3Array()
	var head := PackedVector3Array()
	for piece: PackedVector3Array in mesh_parts(mesh):
		var bounds := AABB(piece[0], Vector3.ZERO)
		for point in piece:
			bounds = bounds.expand(point)
		if bounds.end.y < 1.0:
			continue
		if bounds.position.y < 4.0:
			body.append_array(piece)
		else:
			head.append_array(piece)
	for points: PackedVector3Array in [body, head]:
		var shape := ConvexPolygonShape3D.new()
		shape.points = place * points
		_add_shape(shape, Vector3.ZERO)


## A pointed stone on the two tall columns before the temple: nobody stands up there, so they are
## no way up to the treasure behind the statue. Drawn and solid in one shape.
func _column_tip(base: Vector3, half: float) -> void:
	var corners := PackedVector3Array([Vector3(-half, 0, -half), Vector3(half, 0, -half),
		Vector3(half, 0, half), Vector3(-half, 0, half)])
	var apex := Vector3.UP * half * 2.0
	var points := corners.duplicate()
	points.append(apex)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, base)
	var cone := cylinder(0.0, half * sqrt(2.0), half * 2.0, 4)
	paint(cone, STONE_LOW, at(base + apex * 0.5, Vector3.ONE, Vector3(0, PI / 4.0, 0)))


func _desert_column(place: Transform3D, height: float) -> void:
	_look(_desert_chamfer(Vector3(1, height, 1), STONE, 0.14), &"", place * at(Vector3.UP * height * 0.5))
	_look(_desert_chamfer(Vector3(1.06, 0.30, 1.06), Color("f6c58d"), 0.13),
		&"", place * at(Vector3.UP * (height - 0.15)))
	_look(_desert_chamfer(Vector3(1.04, 0.22, 1.04), Color(BLUE, MODEL_ALPHA), 0.12),
		&"", place * at(Vector3.UP * (height * 0.62)))
	_look(_desert_chamfer(Vector3(1.08, 0.24, 1.08), STONE_LOW, 0.13),
		&"", place * at(Vector3.UP * 0.12))


static func _desert_cloth() -> ArrayMesh:
	if _desert_banner == null:
		var source := model("desert_banner")
		var data := source.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = data[Mesh.ARRAY_COLOR].duplicate()
		for i in points.size():
			var point := points[i]
			if point.x > 0.1 and point.y >= 1.30 and point.y <= 3.301:
				colors[i].a = lerpf(0.50, 0.97, clampf((point.y - 1.35) / 1.95, 0.0, 1.0))
		_desert_banner = _colored_mesh(points, data[Mesh.ARRAY_NORMAL], colors, data[Mesh.ARRAY_INDEX])
	return _desert_banner
