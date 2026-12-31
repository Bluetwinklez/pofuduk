extends Control
## The islands of the title's level card, and the landmarks of the world map (landmark()).

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Art := preload("res://scripts/ui/menu_art.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

var level_id := ""
var portrait_only := false


func _draw() -> void:
	if level_id == "hub":
		var mesh := FlatMesh.new()
		landmark(mesh, level_id, size * 0.5, minf(size.x, size.y), false)
		mesh.draw(self)
		return
	var sprite: Texture2D = Art.ISLANDS.get(level_id)
	if sprite:
		var area := size if portrait_only else Vector2(size.x - 20, 111)
		var ratio := minf(area.x / sprite.get_width(), area.y / sprite.get_height())
		var extent := sprite.get_size() * ratio
		var centre := size * 0.5 if portrait_only else Vector2(size.x * 0.5, 65)
		draw_texture_rect(sprite, Rect2(centre - extent * 0.5, extent), false)
	else:
		_draw_land()


func _draw_land() -> void:
	var ground := Color("9bbb56")
	var cliff := Color("735667")
	match level_id:
		"snow":
			ground = Color("e9f8ff")
			cliff = Color("58698a")
		"desert":
			ground = Color("ebbd73")
			cliff = Color("a76749")
		"sky":
			ground = Color("d9ecff")
			cliff = Color("857cab")
		"lantern":
			ground = Color("75b78c")
			cliff = Color("4b6879")
	if level_id.contains("cave") or level_id.contains("crystal"):
		ground = Color("9184bb")
	if level_id.contains("volcano") or level_id.contains("palm"):
		ground = Color("f3ca83")

	var scale_by := minf(size.x / 204.0, size.y / 100.0) if portrait_only else 1.0
	var centre := size * 0.5 + Vector2(0, 11 * scale_by) if portrait_only else Vector2(size.x * 0.5, 84)
	draw_set_transform(centre, 0, Vector2.ONE * scale_by)
	var item := get_canvas_item()
	Atlas.box(item, Rect2(-102, -61, 204, 99), 18.0, Color("a6d7e4"))
	Atlas.box(item, Rect2(-90, -48, 42, 10), 5.0, Color("d7eef1"))
	Atlas.box(item, Rect2(56, -40, 32, 10), 5.0, Color("d7eef1"))
	_poly([-79, 1, -38, -20, 45, -18, 80, 3, 57, 25, 9, 35, -37, 30], cliff)
	_poly([-79, 1, -25, 9, 9, 35, -37, 30], cliff.darkened(0.18))
	_poly([9, 35, 29, 10, 80, 3, 57, 25], cliff.lightened(0.14))
	_poly([-79, 1, -38, -20, 45, -18, 80, 3, 29, 14, -25, 13], ground)
	_poly([-25, 13, -4, 3, 53, -7, 80, 3, 29, 14], ground.lightened(0.16))
	match level_id:
		"meadow":
			_tree(Vector2(-48, -7), 0.76, false)
			_poly([-25, -7, -25, -37, 9, -37, 9, -6], Color("f9d294"))
			_poly([-33, -34, -9, -55, 17, -35, -7, -29], Color("ae5144"))
			_poly([-13, -7, -13, -22, -4, -25, 2, -20, 2, -7], Color("815b52"))
			_poly([21, 10, 2, 4, -8, -5, 2, -6, 14, 1, 41, 6], Color("fae3a8"))
			_tree(Vector2(48, -6), 0.53, false)
		"snow":
			_tree(Vector2(-44, -3), 0.82, true)
			_tree(Vector2(6, -10), 1.15, true)
			_tree(Vector2(51, -3), 0.67, true)
		"forest":
			_mushroom(Vector2(-33, -2), 0.75)
			_mushroom(Vector2(11, -7), 1.18)
			_mushroom(Vector2(54, 1), 0.55)
		"desert":
			_poly([-38, 0, -36, -33, -28, -48, 16, -49, 35, -31, 35, 0, 20, 2, 18, -24,
					8, -35, -20, -34, -23, -23, -23, 2], Color("b67a4e"))
			_poly([-36, -33, -28, -48, 16, -49, 35, -31, 18, -24, 8, -35, -20, -34, -23, -23], Color("ffda91"))
			_poly([35, 2, 51, -10, 66, -5, 65, 0, 48, 6], Color("b8855c"))
		"sky":
			_poly([-32, -7, -32, -39, -7, -39, -7, -24, 6, -24, 6, -42, 35, -42, 35, -8, 18, 2], Color("fde2a7"))
			_poly([-36, -39, -19, -56, -3, -38], Color("8965ad"))
			_poly([2, -41, 17, -59, 39, -42], Color("9973bf"))
			Atlas.box(item, Rect2(10, -17, 12, 17), 6.0, Color("9f735c"))
			Atlas.box(item, Rect2(-66, -11, 39, 14), 7.0, Color("f3f7ff"))
			Atlas.box(item, Rect2(37, -6, 36, 15), 7.0, Color("f3f7ff"))
		"lantern":
			_tree(Vector2(-43, -7), 0.94, false)
			_lantern(Vector2(-13, 0), 0.85)
			_lantern(Vector2(35, 0), 1.05)
		_:
			_frontier()
	draw_set_transform(Vector2.ZERO)


func _frontier() -> void:
	if level_id.contains("volcano") or level_id.contains("palm"):
		_poly([-58, 5, -26, -47, -5, -53, 13, -43, 41, 3, 8, 9], Color("a26c6a"))
		_poly([-26, -47, -5, -53, 13, -43, 5, -35, -15, -36], Color("ee7e43"))
		_poly([5, -35, 13, -43, 41, 3, 8, 9], Color("8d575d"))
		_poly([34, 5, 43, -26, 49, -27, 43, 5], Color("885b50"))
		_poly([43, -28, 22, -37, 32, -43, 47, -37, 60, -43, 70, -38, 53, -26, 66, -20, 57, -16, 47, -25], Color("4e926e"))
	else:
		_poly([-58, 2, -47, -32, -19, -53, 20, -51, 43, -32, 56, 1], Color("59627f"))
		_poly([-36, 2, -29, -26, -9, -39, 13, -35, 29, -24, 34, 4], Color("284658"))
		_poly([-22, 4, -23, -11, -11, -23, -5, -9, -9, 5], Color("6cdade"))
		_poly([-11, -23, -5, -9, -9, 5, -16, 5, -16, -9], Color("3baecc"))
		_poly([14, 4, 16, -14, 26, -24, 32, -10, 28, 5], Color("b89adf"))


func _tree(at: Vector2, scale_by: float, snowy: bool) -> void:
	_poly([-4, -15, 3, -15, 4, 2, -4, 3], Color("8b675a"), at, scale_by)
	var leaf := Color("4d9064") if not snowy else Color("699c9a")
	_poly([-21, -11, -15, -34, 0, -47, 17, -35, 22, -13, 5, -8], leaf, at, scale_by)
	_poly([-15, -34, 0, -47, 17, -35, 11, -28, -6, -26], Color("e6f8ff") if snowy else leaf.lightened(0.22), at, scale_by)


func _mushroom(at: Vector2, scale_by: float) -> void:
	_poly([-9, -26, 10, -25, 8, 0, -8, 2], Color("f7d5a0"), at, scale_by)
	_poly([-25, -23, -17, -40, -2, -47, 15, -42, 27, -24, 5, -17], Color("c95558"), at, scale_by)
	draw_circle(at + Vector2(0, -37) * scale_by, 4.8 * scale_by, Color("ffdeb2"), true, -1.0, true)
	draw_circle(at + Vector2(13, -30) * scale_by, 3.2 * scale_by, Color("ffdeb2"), true, -1.0, true)


func _lantern(at: Vector2, scale_by: float) -> void:
	_poly([-17, 1, -13, -32, 13, -32, 17, 1], Color("97594d"), at, scale_by)
	_poly([-9, -4, -8, -27, 8, -27, 9, -4], Color("ffe68e"), at, scale_by)
	_poly([-20, -30, 0, -45, 20, -30, 12, -27, -12, -27], Color("684658"), at, scale_by)


func _poly(coords: Array, color: Color, at := Vector2.ZERO, scale_by := 1.0) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(at + Vector2(float(coords[i]), float(coords[i + 1])) * scale_by)
	draw_colored_polygon(points, color)


# --- Landmarks of the world map ------------------------------------------------------------------

## One landmark as a flat silhouette in a square of `side` round `at`, added to `mesh`. A place not
## visited yet is printed in the greys of the paper.
static func landmark(mesh: FlatMesh, id: String, at: Vector2, side: float, grey: bool) -> void:
	var pen := Pen.new()
	pen.mesh = mesh
	pen.place = Transform2D(0.0, Vector2.ONE * side, 0.0, at)
	pen.grey = grey
	match id:
		"meadow":  # the mill tree
			pen.mound(Color("7fc24a"))
			pen.poly([-0.08, 0.28, -0.05, -0.04, 0.05, -0.04, 0.09, 0.28], Color("9a6238"))
			for crown: Vector3 in [Vector3(-0.18, -0.08, 0.17), Vector3(0.18, -0.08, 0.17), Vector3(0.0, -0.2, 0.22)]:
				pen.disc(crown.x, crown.y, crown.z, Color("2f8a45"))
			pen.disc(-0.06, -0.26, 0.09, Color("52ab55"))
			pen.disc(0.2, 0.17, 0.13, Color("b9773f"))
			pen.disc(0.2, 0.17, 0.085, Color("f3d9a0"))
			for k in 4:
				var out := Vector2.from_angle(PI * k / 4.0) * 0.12
				pen.line([0.2 - out.x, 0.17 - out.y, 0.2 + out.x, 0.17 + out.y], 0.022, Color("8a5530"))
		"snow":  # the bell tower
			pen.mound(Color("e4f3fb"))
			pen.line([-0.13, 0.25, -0.13, -0.14], 0.07, Color("c9483c"))
			pen.line([0.13, 0.25, 0.13, -0.14], 0.07, Color("c9483c"))
			pen.box(-0.19, 0.04, 0.38, 0.07, Color("c9483c"))
			pen.disc(0.0, -0.05, 0.065, Color("f2b133"))
			pen.poly([-0.09, -0.02, 0.09, -0.02, 0.07, -0.08, -0.07, -0.08], Color("f2b133"))
			pen.box(-0.21, -0.17, 0.42, 0.06, Color("a93a34"))
			pen.poly([-0.24, -0.16, 0.0, -0.41, 0.24, -0.16], Color("d9574a"))
			pen.poly([-0.09, -0.31, 0.0, -0.41, 0.09, -0.31, 0.03, -0.29, -0.02, -0.32], Color("ffffff"))
			for tree: float in [-0.3, 0.3]:
				pen.poly([tree - 0.09, 0.26, tree, 0.02, tree + 0.09, 0.26], Color("4f8f86"))
		"forest":  # the mother mushroom
			pen.mound(Color("6fae4c"))
			pen.poly([-0.11, 0.27, -0.07, -0.06, 0.07, -0.06, 0.12, 0.27], Color("efdcae"))
			pen.dome(0.0, -0.06, 0.34, 0.31, Color("d8473f"))
			for dot: Vector3 in [Vector3(-0.17, -0.17, 0.055), Vector3(0.03, -0.27, 0.065), Vector3(0.18, -0.14, 0.05)]:
				pen.disc(dot.x, dot.y, dot.z, Color("fff1d2"))
			pen.box(0.24, 0.14, 0.07, 0.14, Color("efdcae"))
			pen.dome(0.275, 0.17, 0.12, 0.11, Color("9a62b8"))
		"desert":  # the sun temple
			pen.mound(Color("eac27a"))
			for k in 8:
				var out := Vector2.from_angle(PI + PI * (k + 0.5) / 8.0)
				pen.line([out.x * 0.22, -0.1 + out.y * 0.22, out.x * 0.3, -0.1 + out.y * 0.3], 0.04, Color("f5a623"))
			pen.dome(0.0, -0.08, 0.18, 0.18, Color("ffc330"))
			pen.poly([-0.26, 0.05, -0.2, -0.09, 0.2, -0.09, 0.26, 0.05], Color("e0923a"))
			pen.poly([-0.36, 0.27, -0.28, 0.07, 0.28, 0.07, 0.36, 0.27], Color("c9762e"))
			pen.dome(0.0, 0.14, 0.085, 0.09, Color("6d3f22"))
			pen.box(-0.085, 0.13, 0.17, 0.14, Color("6d3f22"))
		"sky":  # the keep on its cloud
			for x: float in [-0.21, 0.21]:
				pen.box(x - 0.08, -0.12, 0.16, 0.34, Color("a79bd3"))
				pen.poly([x - 0.11, -0.11, x, -0.31, x + 0.11, -0.11], Color("6f5ea8"))
			pen.box(-0.14, -0.2, 0.28, 0.44, Color("bfb4e4"))
			pen.poly([-0.17, -0.19, 0.0, -0.39, 0.17, -0.19], Color("8569bd"))
			pen.line([0.0, -0.39, 0.0, -0.47], 0.022, Color("6f5ea8"))
			pen.poly([0.01, -0.48, 0.13, -0.44, 0.01, -0.4], Color("ef6851"))
			pen.dome(0.0, 0.1, 0.07, 0.09, Color("5b4a86"))
			pen.box(-0.07, 0.09, 0.14, 0.14, Color("5b4a86"))
			for puff: Vector3 in [Vector3(-0.27, 0.23, 0.11), Vector3(-0.1, 0.27, 0.12), Vector3(0.1, 0.26, 0.13), Vector3(0.27, 0.23, 0.1)]:
				pen.disc(puff.x, puff.y, puff.z, Color("a9d8f2"))
		"lantern":  # the great lantern
			pen.mound(Color("4f9a80"))
			pen.line([0.0, -0.46, 0.0, -0.34], 0.03, Color("7a4b3a"))
			pen.oval(0.0, -0.08, 0.25, 0.23, Color("e0503f"))
			pen.oval(0.0, -0.08, 0.13, 0.23, Color("f2793f"))
			pen.oval(0.0, -0.08, 0.055, 0.15, Color("ffd45c"))
			pen.box(-0.14, -0.36, 0.28, 0.08, Color("e8a62a"))
			pen.box(-0.14, 0.12, 0.28, 0.08, Color("e8a62a"))
			pen.line([0.0, 0.2, 0.0, 0.28], 0.04, Color("e8a62a"))
			for x: float in [-0.33, 0.33]:
				pen.line([x, -0.05, x, 0.26], 0.03, Color("7a4b3a"))
				pen.oval(x, 0.02, 0.085, 0.095, Color("f2793f"))
		"cave":  # the geode
			pen.poly([-0.4, 0.27, -0.37, -0.08, -0.2, -0.33, 0.06, -0.4, 0.29, -0.26, 0.4, 0.02, 0.4, 0.27], Color("70608f"))
			pen.dome(0.0, 0.08, 0.27, 0.34, Color("3b2f5e"))
			pen.box(-0.27, 0.07, 0.54, 0.2, Color("3b2f5e"))
			pen.poly([-0.09, 0.26, -0.12, -0.08, -0.03, -0.21, 0.07, -0.08, 0.06, 0.26], Color("6fdbe6"))
			pen.poly([-0.03, -0.21, 0.07, -0.08, 0.06, 0.26, 0.0, 0.26], Color("39b3cc"))
			pen.poly([0.07, 0.26, 0.11, 0.04, 0.2, -0.03, 0.23, 0.1, 0.19, 0.26], Color("b99cf0"))
			pen.poly([-0.23, 0.26, -0.22, 0.09, -0.15, 0.03, -0.1, 0.26], Color("b99cf0"))
		"palm":  # the volcano and its palm
			pen.mound(Color("f0cd85"))
			pen.disc(-0.02, -0.38, 0.085, Color("b6b1b4"))
			pen.disc(0.1, -0.43, 0.065, Color("c9c4c6"))
			pen.poly([-0.37, 0.25, -0.13, -0.26, 0.08, -0.26, 0.3, 0.25], Color("8f5a55"))
			pen.poly([-0.13, -0.26, 0.08, -0.26, 0.11, -0.16, 0.05, -0.18, 0.02, -0.05, -0.04, -0.17, -0.1, -0.12, -0.16, -0.19], Color("f2793f"))
			pen.line([0.31, 0.27, 0.29, 0.05, 0.33, -0.09], 0.055, Color("9a6238"))
			for leaf: Array in [[0.33, -0.09, 0.17, -0.11, 0.12, 0.0], [0.33, -0.09, 0.45, -0.13, 0.48, -0.01],
					[0.33, -0.09, 0.22, -0.21, 0.14, -0.2], [0.33, -0.09, 0.41, -0.23, 0.48, -0.19]]:
				pen.line(leaf, 0.06, Color("2f9a57"))
		"hub":  # the village and its windmill
			pen.mound(Color("7fc24a"))
			for x: float in [-0.29, 0.29]:
				pen.box(x - 0.12, 0.07, 0.24, 0.19, Color("e9c88c"))
				pen.poly([x - 0.16, 0.09, x, -0.08, x + 0.16, 0.09], Color("d9664a"))
				pen.box(x - 0.035, 0.15, 0.07, 0.11, Color("2f5fa8"))
			pen.poly([-0.15, 0.27, -0.09, -0.17, 0.09, -0.17, 0.15, 0.27], Color("e9c88c"))
			pen.dome(0.0, -0.15, 0.12, 0.14, Color("2f5fa8"))
			pen.dome(0.0, 0.17, 0.05, 0.06, Color("2f5fa8"))
			pen.box(-0.05, 0.16, 0.1, 0.11, Color("2f5fa8"))
			for k in 4:
				var out := Vector2.from_angle(PI * 0.25 + PI * 0.5 * k)
				var side_on := out.orthogonal() * 0.075
				var hub := Vector2(0.0, -0.13)
				var near := hub + out * 0.08
				var far := hub + out * 0.29
				pen.line([hub.x, hub.y, far.x, far.y], 0.024, Color("8a5530"))
				pen.poly([near.x, near.y, far.x, far.y, far.x + side_on.x, far.y + side_on.y,
						near.x + side_on.x, near.y + side_on.y], Color("b9773f"))
			pen.disc(0.0, -0.13, 0.04, Color("6d3f22"))


## Draws in the square of a landmark.
class Pen:
	var mesh: FlatMesh
	var place: Transform2D
	var grey := false

	func shape(points: PackedVector2Array, color: Color) -> void:
		if grey:
			color = Color("8b8779").lerp(Color("d6ceb8"), color.get_luminance())
		mesh.add(place * points, color)

	func poly(coords: Array, color: Color, corner := 0.022) -> void:
		var points := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			points.append(Vector2(coords[i], coords[i + 1]))
		shape(FlatMesh.rounded(points, corner), color)

	func box(x: float, y: float, wide: float, high: float, color: Color) -> void:
		shape(FlatMesh.pill(Rect2(x, y, wide, high), 0.022), color)

	func disc(x: float, y: float, radius: float, color: Color) -> void:
		shape(FlatMesh.disc(Vector2(x, y), radius, 20), color)

	func oval(x: float, y: float, wide: float, high: float, color: Color) -> void:
		shape(FlatMesh.oval(Vector2(x, y), Vector2(wide, high), 24), color)

	## The upper half of an oval, standing on the line at `y`.
	func dome(x: float, y: float, wide: float, high: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 17:
			var angle := PI + PI * i / 16.0
			points.append(Vector2(x, y) + Vector2(cos(angle) * wide, sin(angle) * high))
		shape(FlatMesh.rounded(points, 0.022), color)

	func line(coords: Array, width: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			points.append(Vector2(coords[i], coords[i + 1]))
		shape(FlatMesh.stroke(points, width), color)

	## The ground the landmark stands on.
	func mound(color: Color) -> void:
		shape(FlatMesh.pill(Rect2(-0.4, 0.21, 0.8, 0.12), 0.06), color)
