extends RefCounted
## Flat shapes with soft edges, gathered into one list of triangles: one draw call for an icon or
## for the whole drawing of the map.

var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()


## A simple polygon in canvas units. `soft` is the width of the fading edge.
func add(shape: PackedVector2Array, color: Color, soft := 0.9) -> void:
	var count := shape.size()
	if count < 3 or color.a <= 0.0:
		return
	var triangles := Geometry2D.triangulate_polygon(shape)
	if triangles.is_empty():
		return
	var first := points.size()
	points.append_array(shape)
	for i in count:
		colors.append(color)
	for i in triangles:
		indices.append(first + i)
	if soft <= 0.0:
		return
	var turn := 0.0
	for i in count:
		turn += shape[i].cross(shape[(i + 1) % count])
	var side := 1.0 if turn > 0.0 else -1.0
	var rim := points.size()
	var clear := Color(color, 0.0)
	for i in count:
		var here := shape[i]
		var before := (here - shape[(i + count - 1) % count]).normalized()
		var after := (shape[(i + 1) % count] - here).normalized()
		var a := Vector2(before.y, -before.x) * side
		var b := Vector2(after.y, -after.x) * side
		# The mitre of a sharp corner is kept short.
		points.append(here + (a + b) / maxf(1.0 + a.dot(b), 0.5) * soft)
		colors.append(clear)
	for i in count:
		var next := (i + 1) % count
		indices.append_array([first + i, rim + i, rim + next, first + i, rim + next, first + next])


func draw(on: CanvasItem) -> void:
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), indices, points, colors)


# --- Shapes ------------------------------------------------------------------------------------

static func disc(centre: Vector2, radius: float, steps := 24) -> PackedVector2Array:
	return oval(centre, Vector2(radius, radius), steps)


static func oval(centre: Vector2, radii: Vector2, steps := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps:
		var angle := TAU * i / steps
		out.append(centre + Vector2(cos(angle), sin(angle)) * radii)
	return out


## Points along an arc, to be joined with others into one shape.
static func arc(centre: Vector2, radius: float, from: float, to: float, steps := 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		out.append(centre + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * radius)
	return out


## A polygon with every corner rounded by the same radius (less where its edges are short).
static func rounded(corners: PackedVector2Array, radius: float, steps := 3) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := corners.size()
	for i in count:
		var here := corners[i]
		var back := corners[(i + count - 1) % count] - here
		var on := corners[(i + 1) % count] - here
		var a := here + back.limit_length(minf(radius, back.length() * 0.45))
		var b := here + on.limit_length(minf(radius, on.length() * 0.45))
		for k in steps + 1:
			var way := float(k) / steps
			var point := a.lerp(here, way).lerp(here.lerp(b, way), way)
			if out.is_empty() or out[-1].distance_squared_to(point) > radius * radius * 0.001:
				out.append(point)
	return out


static func pill(rect: Rect2, radius: float) -> PackedVector2Array:
	return rounded(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]), radius, 6)


## A line of this width with round ends and joints, as one shape.
static func stroke(path: PackedVector2Array, width: float) -> PackedVector2Array:
	# The clipper wants large numbers to round well.
	var large := Transform2D.IDENTITY.scaled(Vector2.ONE * 1000.0) * path
	var shapes := Geometry2D.offset_polyline(large, width * 500.0, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	if shapes.is_empty():
		return PackedVector2Array()
	return Transform2D.IDENTITY.scaled(Vector2.ONE * 0.001) * (shapes[0] as PackedVector2Array)
