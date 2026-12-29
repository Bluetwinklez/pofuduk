extends RefCounted
## The mill stream of the meadow, its falls, and the small pieces that go with them. Every reach
## lies flat on one island: it rises in a round pool and runs over the edge of the land into a
## fall, so water never hangs between islands or climbs. All of it is only a picture.

const Parts := preload("res://scripts/levels/parts_meadow.gd")

## How high the water lies above its ground, and how far it reaches past the edge (over the turf lip).
const LIFT := 0.035
const OVER := 0.42
## Island key: points (x, z, half width). The first is the middle of the spring pool (its radius).
## A reach ends where it leaves the land; "high" ends at the lip of the great fall.
const REACHES := {
	"tree": [Vector3(41.8, -178.5, 1.15), Vector3(43.0, -175.0, 0.75), Vector3(42.4, -171.5, 0.75), Vector3(42.2, -166.0, 0.75)],
	"gate": [Vector3(48.3, -159.0, 1.0), Vector3(48.9, -154.5, 0.65), Vector3(48.6, -150.5, 0.65), Vector3(48.0, -144.0, 0.65)],
	"thorn": [Vector3(33.8, -123.2, 0.95), Vector3(31.0, -123.3, 0.6), Vector3(28.5, -122.6, 0.6), Vector3(24.0, -121.5, 0.65)],
	"high": [Vector3(14.6, -105.6, 1.2), Vector3(12.6, -102.6, 0.75), Vector3(10.2, -100.2, 1.25), Vector3(9.1, -97.3, 1.5), Vector3(9.0, -94.15, 1.8)],
	"foot": [Vector3(9.0, -91.6, 2.5), Vector3(8.2, -88.2, 0.9), Vector3(7.6, -85.0, 0.75), Vector3(6.4, -82.0, 0.75), Vector3(5.6, -77.0, 0.8)],
	"mill": [Vector3(-7.4, -59.4, 1.25), Vector3(-8.5, -55.0, 0.8), Vector3(-8.6, -50.5, 0.85), Vector3(-8.4, -46.0, 0.8), Vector3(-6.4, -42.4, 0.75), Vector3(-5.8, -39.0, 0.75), Vector3(-6.0, -31.0, 0.75)],
	"terrace": [Vector3(6.4, -19.6, 1.2), Vector3(5.2, -15.5, 0.7), Vector3(5.1, -12.0, 0.7), Vector3(4.8, -6.0, 0.75)],
	"start": [Vector3(5.0, -6.6, 1.35), Vector3(6.2, -3.4, 0.75), Vector3(7.2, 0.5, 0.8), Vector3(6.2, 4.4, 0.75), Vector3(4.8, 8.2, 0.75), Vector3(3.9, 11.4, 0.75), Vector3(4.0, 19.0, 0.8)],
}
## Flat plank crossings where one is likely to walk over the water: island, place (x, z).
const CROSSINGS := [
	["start", Vector2(6.9, -1.0)], ["terrace", Vector2(5.2, -15.0)], ["mill", Vector2(-8.5, -48.0)],
	["foot", Vector2(8.1, -87.9)], ["high", Vector2(12.0, -102.0)],
	["tree", Vector2(42.8, -173.2)],
]


static func raft(mover: Node3D) -> void:
	var mesh := Parts.model("stream_raft")
	if mesh == null:
		return
	for child in mover.get_children():
		if child is MeshInstance3D:
			var look := child as MeshInstance3D
			look.mesh = mesh
			look.scale = Vector3(4.0 / 3.0, 1.0, 4.0 / 3.0)
			look.position.y = -0.4


static func veil(material: StandardMaterial3D) -> void:
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var u := (x - 47.5) / 48.0
			var v := (y - 47.5) / 48.0
			var edge := 1.0 - pow(absf(u), 4.0) - pow(absf(v), 4.0)
			edge += 0.06 * sin(v * 12.0 + u * 5.0)
			image.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.07, 0.52, edge)))
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR


## How far a place is outside the water of the reach on its height; negative in the water.
static func clear_of(pos: Vector3, islands: Dictionary) -> float:
	var near := INF
	var spot := Vector2(pos.x, pos.z)
	for key: String in REACHES:
		if absf(float(islands[key][0]) - pos.y) > 0.5:
			continue
		var points: Array = REACHES[key]
		var first: Vector3 = points[0]
		near = minf(near, spot.distance_to(Vector2(first.x, first.y)) - first.z)
		for i in range(1, points.size()):
			var from: Vector3 = points[i - 1]
			var to: Vector3 = points[i]
			var closest := Geometry2D.get_closest_point_to_segment(spot, Vector2(from.x, from.y), Vector2(to.x, to.y))
			near = minf(near, spot.distance_to(closest) - to.z)
	return near


# --- The run of one reach -----------------------------------------------------------------------

## Points of a reach as (x, z, half width): the round pool, a smooth course, cut at the land's edge.
## Returns [points on the land, the point past the edge].
static func _course(key: String, islands: Dictionary) -> Array:
	var raw: Array = REACHES[key]
	var points: Array[Vector3] = []
	var first: Vector3 = raw[0]
	var second: Vector3 = raw[1]
	var ahead := (Vector2(second.x, second.y) - Vector2(first.x, first.y)).normalized()
	for t: float in [-0.97, -0.8, -0.45, 0.0, 0.45]:
		points.append(Vector3(first.x + ahead.x * t * first.z, first.y + ahead.y * t * first.z, first.z * sqrt(1.0 - t * t)))
	for i in range(1, raw.size()):
		var a: Vector3 = raw[maxi(i - 2, 0)]
		var b: Vector3 = raw[i - 1]
		var c: Vector3 = raw[i]
		var d: Vector3 = raw[mini(i + 1, raw.size() - 1)]
		var steps := maxi(ceili(Vector2(b.x, b.y).distance_to(Vector2(c.x, c.y)) / 1.3), 2)
		for k in steps:
			var t := (k + 1) / float(steps)
			var p := b.cubic_interpolate(c, a, d, t)
			# The pool already covers the first stretch of the course.
			if i == 1 and Vector2(p.x, p.y).distance_to(Vector2(first.x, first.y)) < first.z * 0.8:
				continue
			p.z = lerpf(b.z if i > 1 else minf(first.z, c.z * 1.3), c.z, t)
			points.append(p)
	if key == "high":
		return [points, points[points.size() - 1]]
	var rim := Parts.outline(islands[key][1])
	var kept: Array[Vector3] = [points[0]]
	for i in range(1, points.size()):
		if i > 5 and Parts.inside(rim, Vector2(points[i].x, points[i].y)) < 0.0:
			var low := 0.0
			var high := 1.0
			for step in 10:
				var middle := (low + high) * 0.5
				var spot := points[i - 1].lerp(points[i], middle)
				if Parts.inside(rim, Vector2(spot.x, spot.y)) < 0.0:
					high = middle
				else:
					low = middle
			var edge := points[i - 1].lerp(points[i], low)
			kept.append(edge)
			var out := (Vector2(points[i].x, points[i].y) - Vector2(points[i - 1].x, points[i - 1].y)).normalized()
			return [kept, Vector3(edge.x + out.x * OVER, edge.y + out.y * OVER, edge.z)]
		kept.append(points[i])
	return [kept, kept[kept.size() - 1]]


static func _side(points: Array[Vector3], i: int) -> Vector2:
	var a := points[maxi(i - 1, 0)]
	var b := points[mini(i + 1, points.size() - 1)]
	return Vector2(b.x - a.x, b.y - a.y).normalized().orthogonal()


## A ribbon along the reach. Each offset is (half widths from the middle, metres more, height).
static func _ribbon(tool: SurfaceTool, points: Array[Vector3], y: float, offsets: Array[Vector3], colors: Array[Color], base: int) -> int:
	var wide := offsets.size()
	for i in points.size():
		var side := _side(points, i)
		for k in wide:
			var across: float = offsets[k].x * points[i].z + offsets[k].y
			tool.set_normal(Vector3.UP)
			tool.set_color(colors[k])
			tool.add_vertex(Vector3(points[i].x + side.x * across, y + offsets[k].z, points[i].y + side.y * across))
		if i > 0:
			for k in wide - 1:
				var a := base + (i - 1) * wide + k
				for index: int in [a, a + 1, a + wide, a + wide, a + 1, a + wide + 1]:
					tool.add_index(index)
	return base + points.size() * wide


static func channel(islands: Dictionary) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	var offsets: Array[Vector3] = []
	var colors: Array[Color] = []
	for across: float in [-1.0, -0.82, -0.62, 0.0, 0.62, 0.82, 1.0]:
		offsets.append(Vector3(across, 0, LIFT))
		colors.append(Color(absf(across), 1.0 - absf(across), 0))
	for key: String in REACHES:
		var course := _course(key, islands)
		var points: Array[Vector3] = course[0]
		points = points.duplicate()
		var past: Vector3 = course[1]
		if past != points[points.size() - 1]:
			points.append(past)
		base = _ribbon(tool, points, islands[key][0], offsets, colors, base)
	return tool.commit()


# --- Falls --------------------------------------------------------------------------------------

## One sheet that leaves the lip in a small curve and drops straight. UV.y counts metres / 5,
## colour alpha fades the sheet out and green asks for foam (where it lands in a pool).
static func _sheet(tool: SurfaceTool, lip: Vector3, out: Vector3, half: float, drop: float, lands: bool, base: int) -> int:
	var across := out.cross(Vector3.UP).normalized()
	var shape: Array[Vector2] = [Vector2(-0.04, 0.0), Vector2(0.14, -0.03), Vector2(0.3, -0.16), Vector2(0.4, -0.45),
			Vector2(0.45, -0.9), Vector2(0.5, -drop * 0.55), Vector2(0.53, -drop * 0.78), Vector2(0.55, -drop)]
	var run := 0.0
	for i in shape.size():
		if i > 0:
			run += shape[i].distance_to(shape[i - 1])
		var down := -shape[i].y / drop
		var alpha := 1.0 if lands else 1.0 - smoothstep(0.3, 1.0, down)
		var width := half * (1.0 + 0.12 * down)
		for k in 7:
			var a := k / 3.0 - 1.0
			var bulge := 0.16 * (1.0 - a * a) * minf(i / 3.0, 1.0)
			tool.set_uv(Vector2(k / 6.0, run / 5.0))
			tool.set_color(Color(1, 1.0 if lands and i == shape.size() - 1 else 0.0, 1, alpha))
			tool.set_normal(out)
			tool.add_vertex(lip + out * (shape[i].x + bulge) + Vector3.UP * shape[i].y + across * width * a)
		if i > 0:
			for k in 6:
				var from := base + (i - 1) * 7 + k
				for index: int in [from, from + 7, from + 1, from + 1, from + 7, from + 8]:
					tool.add_index(index)
	return base + shape.size() * 7


## The great fall and the falls over the edges, one mesh.
static func falls(islands: Dictionary, great: Dictionary) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = great.top
	var base := _sheet(tool, top + Vector3.UP * 0.02, Vector3.BACK, float(great.width) * 0.5, top.y - float(great.bottom) - 0.02, true, 0)
	for key: String in REACHES:
		if key == "high":
			continue
		var course := _course(key, islands)
		var points: Array[Vector3] = course[0]
		var edge := points[points.size() - 1]
		var past: Vector3 = course[1]
		if past == edge:
			continue
		var out := Vector3(past.x - edge.x, 0, past.y - edge.y).normalized()
		var y: float = islands[key][0]
		# The terrace water drops the short step into the pool of the start meadow.
		var short := key == "terrace"
		base = _sheet(tool, Vector3(past.x, y + LIFT, past.y), out, past.z, y if short else 4.6, short, base)
	return tool.commit()


# --- Banks --------------------------------------------------------------------------------------

## Wet earth and grass lips, stones, reeds and planks of the reach on one island.
static func dress(parts: Parts, key: String, islands: Dictionary) -> void:
	if not REACHES.has(key):
		return
	var y: float = islands[key][0]
	var course := _course(key, islands)
	var points: Array[Vector3] = course[0]
	var earth := Color(Color("6e5a3a"), Parts.MODEL_ALPHA)
	var damp := Color(Color("55702f"), Parts.MODEL_ALPHA)
	var grass := Color(Color("5f9039"), Parts.MODEL_ALPHA)
	for flip: float in [-1.0, 1.0]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var offsets: Array[Vector3] = [Vector3(flip, -flip * 0.14, 0.012), Vector3(flip, flip * 0.02, 0.06),
				Vector3(flip, flip * 0.2, 0.075), Vector3(flip, flip * 0.5, 0.004)]
		var colors: Array[Color] = [earth, earth, damp, grass]
		if flip < 0.0:
			offsets.reverse()
			colors.reverse()
		_ribbon(tool, points, y, offsets, colors, 0)
		parts._look(tool.commit(), &"", Transform3D.IDENTITY)
	# Stones and reeds in uneven groups along both banks.
	var pale := Color("c9bb98")
	var travelled := 0.0
	var count := 0
	for i in range(1, points.size()):
		travelled += Vector2(points[i].x, points[i].y).distance_to(Vector2(points[i - 1].x, points[i - 1].y))
		if travelled < 2.1 + 0.9 * sin(count * 2.7):
			continue
		travelled = 0.0
		count += 1
		var side := _side(points, i) * (-1.0 if count % 2 == 0 else 1.0)
		var spot := Vector3(points[i].x + side.x * (points[i].z + 0.18), y, points[i].y + side.y * (points[i].z + 0.18))
		var yaw := atan2(-side.y, side.x) + PI * 0.5 + 0.3 * sin(count * 1.9)
		var size := 0.24 + 0.09 * sin(count * 4.3)
		# A pebble and its smaller neighbour: far lighter than the stone model at this size.
		parts._blob(pale, Parts.at(spot, Vector3(size * 0.9, size * 0.55, size * 0.7), Vector3(0, yaw, 0)))
		var next := spot + Vector3(cos(yaw), 0, -sin(yaw)) * size * 1.2
		parts._blob(pale.darkened(0.12), Parts.at(next, Vector3(size * 0.55, size * 0.35, size * 0.45), Vector3(0, yaw + 0.9, 0)))
		if count % 3 == 1:
			var back := Vector3(side.x, 0, side.y) * 0.28
			parts.stream_prop("reeds", Parts.at(spot + back, Vector3.ONE * (0.42 + 0.08 * sin(count)), Vector3(0, count * 2.0, 0)))
	# Two larger stones hold the corners of a fall.
	var edge := points[points.size() - 1]
	var past: Vector3 = course[1]
	if past != edge or key == "high":
		var side := _side(points, points.size() - 1)
		for flip: float in [-1.0, 1.0]:
			var spot := Vector3(edge.x + side.x * flip * (edge.z + 0.25), y - 0.1, edge.y + side.y * flip * (edge.z + 0.25))
			parts.stream_prop("stones", Parts.at(spot, Vector3(0.34, 0.5, 0.55), Vector3(0, flip * 0.7, 0)))
	for entry: Array in CROSSINGS:
		if entry[0] == key:
			_planks(parts, points, y, entry[1])


## Boards flat on both banks; their top is within 9 cm of the ground.
static func _planks(parts: Parts, points: Array[Vector3], y: float, near: Vector2) -> void:
	var best := 0
	for i in points.size():
		if Vector2(points[i].x, points[i].y).distance_to(near) < Vector2(points[best].x, points[best].y).distance_to(near):
			best = i
	var side := _side(points, best)
	var yaw := atan2(-side.y, side.x)
	var span := points[best].z * 2.0 + 0.95
	var middle := Vector3(points[best].x, y + 0.058, points[best].y)
	var along := Vector3(-side.y, 0, side.x)
	for i in 4:
		var wood: StringName = &"wood" if i % 2 == 0 else &"wood_dark"
		var shift := Vector3(side.x, 0, side.y) * 0.07 * sin(i * 2.9)
		parts._look(Parts.box(Vector3(span, 0.06, 0.36)), wood, Parts.at(middle + along * (i - 1.5) * 0.4 + shift, Vector3.ONE, Vector3(0, yaw, 0)))
