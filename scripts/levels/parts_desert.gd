extends "res://scripts/level_parts.gd"
## Builds one section of the sand ruins on top of level_parts.gd: sand islands with banded rock
## below, paved paths, ramps for the stone balls, walls, doorways and the Sculta props desert_*.
## Everything of a section becomes one vertex-coloured mesh plus one simple shadow stand-in.

const SAND := Color(0.92, 0.70, 0.42)
const SAND_LIGHT := Color(0.96, 0.78, 0.50)
const SAND_DEEP := Color(0.83, 0.59, 0.37)
const PAVED := Color(0.93, 0.76, 0.60, MODEL_ALPHA)
const ROCK_TOP := Color(0.87, 0.53, 0.37)
const ROCK_BAND := Color(0.97, 0.76, 0.50)
const ROCK_MID := Color(0.77, 0.42, 0.33)
const ROCK_LOW := Color(0.61, 0.32, 0.31)
const STONE := Color(0.87, 0.57, 0.43)
const STONE_LOW := Color(0.72, 0.40, 0.31)
const STONE_LIGHT := Color(0.94, 0.70, 0.54)
const BLUE := Color(0.10, 0.64, 0.62)
const LANE := Color(0.62, 0.37, 0.30)
const LANE_EDGE := Color(0.46, 0.27, 0.25)
const LANE_WIDTH := 2.4
const WALL_HEIGHT := 4.3
const DUNE := Color(0.92, 0.70, 0.52)
const DUNE_LIGHT := Color(0.96, 0.79, 0.60)
const DUNE_LOW := Color(0.78, 0.53, 0.50)
## Corners of the outline of a table of rock.
const EDGE := 36
## The stone mouth of a ball lane is the model at this size, 2 m deep.
const MOUTH_SIZE := 1.1

static var _lamp: Mesh
## Models in red stone, by kind.
static var _red := {}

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
	_look(_sand_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
	var cliff := _cliff(top, edge, foot)
	_look(cliff, &"", Transform3D.IDENTITY)
	_far_pieces.append([cliff, &"", Transform3D.IDENTITY])
	var hull := PackedVector3Array()
	for spot in edge:
		hull.append(Vector3(spot.x, 0, spot.y))
	_far_pieces.append([_fan(hull, SAND), &"", at(top)])
	_cast(cylinder(0.94, 0.88, 1.9, SIDES), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))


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
		var rib := 0.28 * sin(i * 2.1 + top.x) * minf(band[0] / 3.0, 2.0)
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
		var length := leg[0].distance_to(leg[1])
		var ahead := (leg[1] - leg[0]).normalized()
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
	paint(box(Vector3(size.x, 0.28, size.z)), STONE, at(top + Vector3.DOWN * 0.13))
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
	paint(box(Vector3(LANE_WIDTH, 0.06, length)), LANE, Transform3D(turn, mid + turn.y * 0.012))
	for side: float in [-1.0, 1.0]:
		paint(box(Vector3(0.16, 0.10, length)), LANE_EDGE, Transform3D(turn, mid + turn.x * side * LANE_WIDTH * 0.5 + turn.y * 0.02))
	# Light arrow heads in the groove show which way the balls come.
	for i in int(length / 3.0):
		var spot := from - turn.z * (1.7 + i * 3.0) + turn.y * 0.05
		paint(cylinder(0.0, 0.55, 0.03, 3), SAND_DEEP, Transform3D(turn * Basis(Vector3.UP, PI), spot))
	var flat := Vector3(turn.z.x, 0, turn.z.z).normalized()
	var yaw := atan2(-flat.x, -flat.z)
	var house := from + flat * 0.95 * MOUTH_SIZE
	house.y = from.y
	prop("desert_spout", at(house, Vector3.ONE * MOUTH_SIZE, Vector3(0, yaw, 0)))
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
	paint(box(size), STONE, Transform3D(turn, mid - turn.y * 0.5))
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
		stone(middle + Vector3.DOWN * 0.3, Vector3(long, WALL_HEIGHT + 0.3, 1.0), STONE)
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
	paint(box(Vector3(5.8, 0.7, 1.3)), STONE_LIGHT, at(foot + Vector3.UP * (WALL_HEIGHT + 0.35)))
	_cast(box(Vector3(5.6, 0.5, 1.1)), at(foot + Vector3.UP * (WALL_HEIGHT + 0.35)))
	paint(cylinder(0.62, 0.62, 1.44, 10), Color(1.0, 0.76, 0.20), at(foot + Vector3.UP * (WALL_HEIGHT + 0.55), Vector3.ONE, Vector3(PI / 2, 0, 0)))


## Shallow pond with a rim of stones; the player can walk through it.
func pond(center: Vector3, rx: float, rz: float) -> void:
	paint(cylinder(1.0, 1.0, 0.04, 18), STONE_LOW, at(center + Vector3.UP * 0.005, Vector3(rx + 0.35, 1, rz + 0.35)))
	paint(cylinder(1.0, 1.0, 0.04, 18), Color(0.16, 0.66, 0.74), at(center + Vector3.UP * 0.025, Vector3(rx, 1, rz)))
	paint(cylinder(1.0, 1.0, 0.04, 14), Color(0.34, 0.82, 0.84), at(center + Vector3(-0.3, 0.035, 0.2), Vector3(rx * 0.72, 1, rz * 0.66)))
	for i in 11:
		var angle := TAU * i / 11.0
		paint(box(Vector3(0.75, 0.22, 0.42)), STONE if i % 2 else STONE_LIGHT, at(center + Vector3(sin(angle) * (rx + 0.2), 0.08, cos(angle) * (rz + 0.2)), Vector3.ONE, Vector3(0, angle, 0)))


## Mesh of a rising slab (rising_slab.gd): plates with golden edges, the top at y = 0.
static func slab_mesh(size: Vector3) -> ArrayMesh:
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
		stone(foot + Vector3.DOWN * 0.1, Vector3(ahead.length() + 0.02, tall + 0.1, 0.7), STONE if i % 2 else STONE.darkened(0.05), yaw)
		var place := at(foot, Vector3.ONE, Vector3(0, yaw, 0))
		paint(box(Vector3(ahead.length() + 0.06, 0.36, 0.86)), STONE_LOW, place * at(Vector3.UP * 0.18))
		if tall > high * 0.8:
			paint(box(Vector3(ahead.length() + 0.1, 0.22, 0.88)), STONE_LIGHT, place * at(Vector3.UP * (tall - 0.05)))
			paint(box(Vector3(ahead.length() + 0.04, 0.2, 0.76)), BLUE, place * at(Vector3.UP * (tall - 0.5)))


## Steps that are walked like a ramp. `from` and `to` are the middles of the lower and upper edge.
func stairs(from: Vector3, to: Vector3, width: float) -> void:
	var turn := way_basis(from, to)
	var length := from.distance_to(to)
	_solid_turned((from + to) * 0.5 - turn.y * 0.3, Vector3(width, 0.6, length), turn)
	var count := maxi(int((to.y - from.y) / 0.3), 2)
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var yaw := atan2(-flat.x, -flat.z)
	for i in count:
		var high := (to.y - from.y) * (i + 1) / count
		var middle := from + flat * (i + 0.5) / count
		paint(box(Vector3(width, high + 0.3, flat.length() / count + 0.02)), STONE_LIGHT if i % 2 else STONE, at(middle + Vector3.UP * (high * 0.5 - 0.15), Vector3.ONE, Vector3(0, yaw, 0)))


## Water that runs from the pond over the edge and down the cliff.
func waterfall(from: Vector3, lip: Vector3, bottom: Vector3, width: float) -> void:
	const WATER := Color(0.16, 0.66, 0.74)
	var mid := (from + lip) * 0.5
	paint(box(Vector3(width + 0.5, 0.05, from.distance_to(lip))), STONE_LOW, at(mid + Vector3.UP * 0.01))
	paint(box(Vector3(width, 0.05, from.distance_to(lip) + 0.3)), WATER, at(mid + Vector3.UP * 0.03 + (lip - from).normalized() * 0.15))
	var high := lip.y - bottom.y
	for i in 5:
		var x := (i - 2) * width / 5.0
		var out := 0.12 * (i % 2)
		paint(box(Vector3(width / 5.0 + 0.02, high, 0.14)), [WATER, Color(0.45, 0.86, 0.90), Color(0.78, 0.96, 0.98)][(i * 2) % 3], at(Vector3(lip.x + x, lip.y - high * 0.5 + 0.03, lip.z + 0.34 + out)))
	paint(cylinder(1.0, 1.2, 0.12, 12), Color(0.86, 0.98, 1.0), at(bottom + Vector3(0, 0.05, 0.5), Vector3(width * 0.62, 1, 0.6)))


## Cracked sandstone plate for crumble_plate.gd, the top at y = 0.
static func cracked_mesh(size: float) -> ArrayMesh:
	var pieces: Array[Array] = []
	# Five stones with dark gaps between them: anybody can see that this will not hold.
	for part: Array in [[-0.27, -0.24, 0.42, 0.48, 0.0], [0.22, -0.29, 0.50, 0.38, 0.03], [0.28, 0.17, 0.38, 0.48, -0.03], [-0.14, 0.27, 0.42, 0.42, 0.02], [-0.40, 0.18, 0.14, 0.34, 0.0]]:
		var wide := Vector3(part[2] * size, 0.34, part[3] * size)
		pieces.append([painted(box(wide), STONE_LIGHT if part[4] > 0.0 else Color(0.97, 0.80, 0.52)), &"", at(Vector3(part[0] * size, -0.17 - absf(part[4]) * 0.6, part[1] * size), Vector3.ONE, Vector3(0, part[4] * 2.0, 0))])
	pieces.append([painted(cylinder(size * 0.62, size * 0.36, 0.35, 4), Color(0.48, 0.25, 0.24)), &"", at(Vector3.DOWN * 0.36, Vector3.ONE, Vector3(0, PI / 4, 0))])
	return merge(pieces)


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


## Broken column on the edge of the way: only to look at, so it stands where nobody walks.
func broken_column(foot: Vector3, size: float, yaw: float) -> void:
	_look(_ruddy("column_broken"), &"", at(foot, Vector3.ONE * size, Vector3(0, yaw, 0)))


## Star of stiff leaves, close to the ground.
func agave(foot: Vector3, size: float, color: Color) -> void:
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
	_look(_ruddy(kind) if kind in ["column", "stub", "arch"] else model("desert_" + kind), &"", place)
	match kind:
		"palm":
			solid_box(foot + Vector3.UP * 1.5 * size, Vector3(0.45, 3.0 * size, 0.45))
			_cast(cylinder(0.14, 0.2, 3.4, 5), place * at(Vector3(0.3, 1.7, 0), Vector3.ONE, Vector3(0, 0, -0.18)))
			for i in 7:
				var angle := TAU * i / 7.0
				_cast(box(Vector3(1.5, 0.06, 0.45)), place * at(Vector3(0.7 + cos(angle) * 0.85, 3.42, -sin(angle) * 0.85), Vector3.ONE, Vector3(0, angle, 0)))
		"cactus":
			solid_prism(foot + Vector3.UP * 1.7 * size, 0.36 * size, 0.36 * size, 1.7 * size)
			_cast(cylinder(0.24, 0.28, 1.6, 6), place * at(Vector3.UP * 0.8))
			_cast(box(Vector3(1.4, 0.2, 0.2)), place * at(Vector3.UP * 0.66))
		"column":
			solid_box(foot + Vector3.UP * 2.0 * size, Vector3(1.0, 4.0, 1.0) * size)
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
			for side: float in [-1.0, 1.0]:
				solid_box(place * Vector3(side * 3.15, 2.0, 0), Vector3(1.1, 4.0, 1.1) * size)
				(_body.get_child(-1) as Node3D).rotation.y = yaw
				_cast(box(Vector3(1.0, 4.0, 1.0)), place * at(Vector3(side * 3.15, 2.0, 0)))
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
			solid_box(place * Vector3(0, 0.47, 0.55), Vector3(4.0, 0.94, 1.0) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(Vector3(4.2, 0.15, 2.9)), place * at(Vector3.UP * 2.4))
			_cast(box(Vector3(3.7, 0.9, 0.8)), place * at(Vector3(0, 0.45, 0.55)))
		"house":
			solid_box(place * Vector3(0, 1.8, 0), Vector3(5.2, 3.6, 4.2) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(Vector3(5.0, 3.5, 4.0)), place * at(Vector3.UP * 1.75))
		"fennec":
			solid_box(place * Vector3(0, 2.6, -0.4), Vector3(5.0, 5.2, 6.0) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(cylinder(1.2, 2.0, 6.0, 8), place * at(Vector3(0, 3.0, -0.4)))
			_cast(ball(1.5, 8), place * at(Vector3(0, 6.4, 0.3)))
		"sun":
			solid_box(foot + Vector3.UP * 0.85 * size, Vector3(5.2, 1.7, 1.6) * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(cylinder(1.65, 1.65, 0.5, 10), place * at(Vector3.UP * 4.6, Vector3.ONE, Vector3(PI / 2, 0, 0)))
			_cast(box(Vector3(5.2, 0.55, 1.6)), place * at(Vector3.UP * 0.3))
