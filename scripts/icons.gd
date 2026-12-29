extends RefCounted
## Call from _draw(). Size is the full square side in local canvas units.
##
## One style for every picture: flat shapes with the same round corners, a darker copy of the shape
## showing below it (the second tone) and one small highlight, never a line round it. An icon is one
## draw call (flat_mesh.gd). Shapes are written in a square from -0.5 to 0.5.

const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

const INK := Tokens.INK
const CREAM := Color("d9bf85")  ## the second tone of the light glyphs
const CREAM_LIGHT := Color("fff6dc")  ## the light glyphs
const CREAM_SHADE := Color("b79c66")
const GREEN := Color("77b638")
const CORAL := Tokens.CORAL
const BLUE := Color("55b0e8")
const GOLD := Tokens.GOLD
const MUTED := Color("97a1b6")  ## what has not been found
const MUTED_LIGHT := Color("b3bccd")
const MUTED_SHADE := Color("69748c")
const ORANGE := Color("f59132")
const BROWN := Color("a45b3d")

const CORNER := 0.05  ## radius of the corners, in the square of an icon
const STEP := 0.055  ## how far the second tone shows below


## What one picture is made of; draws it all at once.
class Art:
	var under: Array = []  # [shape, colour]: seen a little below its shape
	var solid: Array = []
	var marks: Array = []  # flat details on top, the highlight among them
	var still: Array = []  # behind everything

	func fill(shape: PackedVector2Array, color: Color, shade := Color(0, 0, 0, 0)) -> void:
		under.append([shape, shade if shade.a > 0.0 else _shade(color)])
		solid.append([shape, color])

	func mark(shape: PackedVector2Array, color: Color) -> void:
		marks.append([shape, color])

	func back(shape: PackedVector2Array, color: Color) -> void:
		still.append([shape, color])

	## The one highlight: a short round stroke of light.
	func shine(from: Vector2, to: Vector2, width := 0.07) -> void:
		marks.append([FlatMesh.stroke(PackedVector2Array([from, to]), width), Color(1, 1, 1, 0.62)])

	func paint(on: CanvasItem, centre: Vector2, size: float, alpha: float) -> void:
		if size <= 0.0:
			return
		var mesh := FlatMesh.new()
		var opacity := clampf(alpha, 0.0, 1.0)
		for list: Array in [still, under, solid, marks]:
			var down: float = STEP * size if is_same(list, under) else 0.0
			var place := Transform2D(0.0, Vector2.ONE * size, 0.0, centre + Vector2(0, down))
			for part: Array in list:
				var color: Color = part[1]
				mesh.add(place * (part[0] as PackedVector2Array), Color(color, color.a * opacity))
		mesh.draw(on)

	static func _shade(color: Color) -> Color:
		return CREAM if color.is_equal_approx(CREAM_LIGHT) else color.darkened(0.3)


static var _cache: Dictionary = {}


# --- Shapes in the square of an icon -------------------------------------------------------------

static func poly(coords: Array, corner := CORNER) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	return FlatMesh.rounded(points, corner) if corner > 0.0 else points


static func disc(x: float, y: float, radius: float) -> PackedVector2Array:
	return FlatMesh.disc(Vector2(x, y), radius, 28)


static func box(x: float, y: float, wide: float, high: float, corner := CORNER) -> PackedVector2Array:
	return FlatMesh.pill(Rect2(x, y, wide, high), corner)


## A stroke through the points, 2 of 24 units wide at least, with round ends.
static func stroke(coords: Array, width := 0.11) -> PackedVector2Array:
	return FlatMesh.stroke(poly(coords, 0.0), width)


static func bow(x: float, y: float, radius: float, from: float, to: float, width := 0.11) -> PackedVector2Array:
	return FlatMesh.stroke(FlatMesh.arc(Vector2(x, y), radius, from, to, 24), width)


static func art(key: String, build: Callable) -> Art:
	var out: Art = _cache.get(key)
	if out == null:
		out = Art.new()
		build.call(out)
		_cache[key] = out
	return out


static func _star(radius: float, inner: float, points := 5, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		out.append(at + Vector2.from_angle(-PI * 0.5 + PI * i / points) * (radius if i % 2 == 0 else inner))
	return FlatMesh.rounded(out, minf(CORNER, radius * 0.1))


static func _heart() -> PackedVector2Array:
	var out := FlatMesh.arc(Vector2(-0.21, -0.13), 0.23, PI * 0.78, PI * 1.86, 14)
	out.append_array(FlatMesh.arc(Vector2(0.21, -0.13), 0.23, PI * 1.14, PI * 2.22, 14))
	out.append_array(poly([0.05, 0.39, 0.0, 0.42, -0.05, 0.39], 0.0))
	return out


# --- The icons -----------------------------------------------------------------------------------

## A round token under a glyph, for the pictures that are buttons of their own.
static func _badge(canvas: CanvasItem, centre: Vector2, size: float,
		color: Color, alpha: float) -> void:
	art("badge" + color.to_html(), func(a: Art) -> void:
		a.fill(disc(0, -0.02, 0.46), color)
		a.shine(Vector2(-0.28, -0.22), Vector2(-0.16, -0.34), 0.06)).paint(canvas, centre, size, alpha)


static func jump(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true, color: Color = CREAM_LIGHT) -> void:
	if badge:
		_badge(canvas, centre, size, Tokens.INK_BLUE, alpha)
	art("jump" + color.to_html(), func(a: Art) -> void:
		a.fill(poly([0.0, -0.44, 0.38, -0.02, 0.15, -0.02, 0.15, 0.27, -0.15, 0.27, -0.15, -0.02, -0.38, -0.02], 0.07), color)
		a.fill(box(-0.2, 0.34, 0.4, 0.1), color)
		a.shine(Vector2(-0.18, -0.12), Vector2(-0.04, -0.28))).paint(canvas, centre, size * (0.7 if badge else 1.0), alpha)


static func hit(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, CORAL, alpha)
	art("hit", func(a: Art) -> void:
		a.fill(box(-0.34, -0.3, 0.55, 0.42, 0.11), CREAM_LIGHT)
		a.fill(box(-0.27, 0.0, 0.43, 0.38, 0.09), CREAM_LIGHT)
		for x: float in [-0.2, -0.065, 0.07]:
			a.mark(stroke([x, -0.25, x, -0.13], 0.045), CREAM)
		a.mark(stroke([-0.3, 0.02, 0.02, 0.02, 0.07, 0.13], 0.06), CREAM)
		a.fill(stroke([0.31, -0.27, 0.43, -0.37], 0.09), CREAM_LIGHT)
		a.fill(stroke([0.34, -0.06, 0.45, -0.06], 0.09), CREAM_LIGHT)
		a.fill(stroke([0.31, 0.15, 0.41, 0.22], 0.09), CREAM_LIGHT)
		a.shine(Vector2(-0.26, -0.14), Vector2(-0.26, -0.2))).paint(canvas, centre, size * (0.74 if badge else 1.0), alpha)


static func roll(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, Tokens.INK_BLUE, alpha)
	art("roll", func(a: Art) -> void:
		var path := PackedVector2Array()
		for i in 49:
			var way := i / 48.0
			path.append(Vector2.from_angle(PI * 3.4 * way + PI * 0.6) * lerpf(0.05, 0.38, way))
		a.fill(FlatMesh.stroke(path, 0.12), CREAM_LIGHT)
		a.shine(Vector2(-0.3, -0.14), Vector2(-0.22, -0.26), 0.045)).paint(canvas, centre, size * (0.76 if badge else 1.0), alpha)


static func pause(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, Tokens.INK_BLUE, alpha)
	art("pause", func(a: Art) -> void:
		a.fill(box(-0.32, -0.38, 0.23, 0.72, 0.08), CREAM_LIGHT)
		a.fill(box(0.09, -0.38, 0.23, 0.72, 0.08), CREAM_LIGHT)
		a.shine(Vector2(-0.24, -0.28), Vector2(-0.24, -0.14))).paint(canvas, centre, size * (0.66 if badge else 1.0), alpha)


static func heart(canvas: CanvasItem, centre: Vector2, size: float,
		full: bool = true) -> void:
	art("heart" if full else "heart_off", func(a: Art) -> void:
		a.fill(_heart(), CORAL if full else MUTED)
		a.shine(Vector2(-0.31, -0.12), Vector2(-0.22, -0.23), 0.085)).paint(canvas, centre, size, 1.0)


static func coin(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("coin", func(a: Art) -> void:
		a.fill(disc(0, -0.02, 0.44), GOLD, Color("c4861a"))
		a.mark(disc(0, -0.02, 0.27), Color("e9a51f"))
		a.mark(box(-0.065, -0.19, 0.13, 0.34, 0.06), Color("ffd75a"))
		a.shine(Vector2(-0.33, -0.13), Vector2(-0.2, -0.33), 0.065)).paint(canvas, centre, size, 1.0)


static func acorn(canvas: CanvasItem, centre: Vector2, size: float,
		found: bool = true) -> void:
	art("acorn" if found else "acorn_off", func(a: Art) -> void:
		a.fill(poly([-0.31, -0.12, 0.31, -0.12, 0.3, 0.16, 0.17, 0.33, 0.0, 0.43, -0.17, 0.33, -0.3, 0.16], 0.13),
				ORANGE if found else MUTED)
		a.fill(poly([-0.41, -0.06, -0.34, -0.27, -0.14, -0.35, 0.14, -0.35, 0.34, -0.27, 0.41, -0.06], 0.09),
				BROWN if found else MUTED_SHADE)
		a.fill(stroke([0.0, -0.36, 0.07, -0.45], 0.09), BROWN if found else MUTED_SHADE)
		a.shine(Vector2(-0.2, 0.02), Vector2(-0.18, 0.14))).paint(canvas, centre, size, 1.0)


static func star(canvas: CanvasItem, centre: Vector2, size: float,
		lit: bool = true) -> void:
	art("star" if lit else "star_off", func(a: Art) -> void:
		a.fill(_star(0.49, 0.25), GOLD if lit else MUTED, Color("d08a14") if lit else MUTED_SHADE)
		a.shine(Vector2(-0.19, -0.07), Vector2(-0.07, -0.1), 0.06)).paint(canvas, centre, size, 1.0)


static func clock(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("clock", func(a: Art) -> void:
		a.fill(disc(0, -0.02, 0.45), Tokens.INK_BLUE)
		a.mark(disc(0, -0.02, 0.32), CREAM_LIGHT)
		a.mark(stroke([0.0, -0.23, 0.0, -0.02, 0.15, 0.06], 0.085), INK)
		a.shine(Vector2(-0.34, -0.15), Vector2(-0.22, -0.33), 0.055)).paint(canvas, centre, size, 1.0)


static func paw(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("paw", func(a: Art) -> void:
		a.fill(poly([-0.3, 0.3, -0.22, 0.08, -0.08, -0.04, 0.08, -0.04, 0.22, 0.08, 0.3, 0.3, 0.2, 0.42,
				0.0, 0.36, -0.2, 0.42], 0.1), ORANGE)
		for toe: Vector3 in [Vector3(-0.35, -0.07, 0.11), Vector3(-0.13, -0.3, 0.12), Vector3(0.13, -0.3, 0.12), Vector3(0.35, -0.07, 0.11)]:
			a.fill(disc(toe.x, toe.y, toe.z), ORANGE)
		a.shine(Vector2(-0.17, 0.17), Vector2(-0.08, 0.07), 0.065)).paint(canvas, centre, size, 1.0)


static func gear(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("gear", func(a: Art) -> void:
		var teeth := PackedVector2Array()
		for i in 32:
			var radius := 0.46 if i % 4 == 1 or i % 4 == 2 else 0.34
			teeth.append(Vector2.from_angle(-PI * 0.5 + TAU * (i - 0.0) / 32.0) * radius)
		a.fill(FlatMesh.rounded(teeth, 0.04), CREAM_LIGHT)
		a.mark(disc(0, 0, 0.15), MUTED_SHADE)
		a.shine(Vector2(-0.23, -0.06), Vector2(-0.14, -0.21))).paint(canvas, centre, size, 1.0)


static func shop(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("shop", func(a: Art) -> void:
		a.fill(box(-0.36, -0.14, 0.72, 0.54), CREAM_LIGHT)
		a.mark(box(-0.13, 0.08, 0.26, 0.32), Tokens.INK_BLUE)
		a.fill(poly([-0.33, -0.42, 0.33, -0.42, 0.46, -0.16, 0.46, -0.06, -0.46, -0.06, -0.46, -0.16]), CORAL)
		a.shine(Vector2(-0.27, -0.33), Vector2(-0.34, -0.2))).paint(canvas, centre, size, 1.0)


## A folded paper with a way drawn on it.
static func map(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("map", func(a: Art) -> void:
		a.fill(poly([-0.45, -0.28, -0.16, -0.4, 0.16, -0.28, 0.45, -0.4, 0.45, 0.28, 0.16, 0.4, -0.16, 0.28, -0.45, 0.4]), CREAM_LIGHT)
		a.mark(poly([-0.16, -0.38, 0.16, -0.27, 0.16, 0.38, -0.16, 0.27], 0.02), CREAM)
		for dash: Array in [[-0.33, 0.2, -0.24, 0.12], [-0.12, 0.05, -0.01, 0.07], [0.11, 0.08, 0.19, 0.01]]:
			a.mark(stroke(dash, 0.065), BROWN)
		a.mark(poly([0.25, 0.04, 0.13, -0.15, 0.37, -0.15], 0.02), CORAL)
		a.mark(disc(0.25, -0.16, 0.12), CORAL)
		a.mark(disc(0.25, -0.16, 0.045), CREAM_LIGHT)
		a.shine(Vector2(-0.36, -0.2), Vector2(-0.24, -0.25), 0.055)).paint(canvas, centre, size, 1.0)


static func lock(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	art("lock", func(a: Art) -> void:
		var loop := FlatMesh.arc(Vector2(0, -0.17), 0.21, PI, TAU, 16)
		loop.insert(0, Vector2(-0.21, 0.0))
		loop.append(Vector2(0.21, 0.0))
		a.fill(FlatMesh.stroke(loop, 0.11), MUTED_LIGHT)
		a.fill(box(-0.36, -0.06, 0.72, 0.48, 0.09), GOLD)
		a.mark(disc(0, 0.13, 0.075), INK)
		a.mark(box(-0.035, 0.13, 0.07, 0.17, 0.03), INK)
		a.shine(Vector2(-0.27, 0.04), Vector2(-0.27, 0.16))).paint(canvas, centre, size, 1.0)


static func arrow(canvas: CanvasItem, centre: Vector2, size: float,
		direction: float = 1.0) -> void:
	var left := direction < 0.0
	art("arrow_left" if left else "arrow_right", func(a: Art) -> void:
		var shape := poly([-0.25, -0.42, 0.39, 0.0, -0.25, 0.4], 0.11)
		if left:
			shape = Transform2D.FLIP_X * shape
			shape.reverse()
		a.fill(shape, CREAM_LIGHT)
		a.shine(Vector2(0.14 if left else -0.14, -0.21), Vector2(0.01 if left else -0.01, -0.13))).paint(canvas, centre, size, 1.0)


static func medal(canvas: CanvasItem, centre: Vector2, size: float, tint: Color) -> void:
	art("medal" + tint.to_html(), func(a: Art) -> void:
		a.fill(disc(0, -0.02, 0.44), tint)
		a.mark(disc(0, -0.02, 0.29), tint.lightened(0.28))
		a.mark(_star(0.21, 0.11), tint.darkened(0.12))
		a.shine(Vector2(-0.33, -0.13), Vector2(-0.2, -0.33), 0.06)).paint(canvas, centre, size, 1.0)
