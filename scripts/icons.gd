extends RefCounted
## Call from _draw(). Size is the full square side in local canvas units.
## Drawing transforms must be identity on entry; identity is restored on exit.

const INK := Color("142c49")
const CREAM := Color("ffe7b0")
const CREAM_LIGHT := Color("fff3cf")
const CREAM_SHADE := Color("c6a365")
const GREEN := Color("77b638")
const CORAL := Color("ef6851")
const BLUE := Color("379ed8")
const GOLD := Color("ffc330")
const MUTED := Color("3e5675")
const MUTED_LIGHT := Color("71839b")
const MUTED_SHADE := Color("253d59")

static var _forms: Dictionary = _build_forms()


static func jump(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, GREEN, alpha)
	var side := size * (0.72 if badge else 1.0)
	_cream(canvas, centre, side, "jump", alpha)
	_cream(canvas, centre, side, "sole_left", alpha)
	_cream(canvas, centre, side, "sole_right", alpha)


static func hit(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, CORAL, alpha)
	var side := size * (0.74 if badge else 1.0)
	_cream(canvas, centre, side, "fist", alpha)
	_cream(canvas, centre, side, "finger_top", alpha)
	_cream(canvas, centre, side, "finger_bottom", alpha)
	_cream(canvas, centre, side, "impact_top", alpha)
	_cream(canvas, centre, side, "impact_bottom", alpha)


static func roll(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, BLUE, alpha)
	var side := size * (0.76 if badge else 1.0)
	_cream(canvas, centre, side, "roll_arc", alpha)
	_cream(canvas, centre, side, "roll_tip", alpha)
	_cream(canvas, centre, side, "roll_ball", alpha)


static func pause(canvas: CanvasItem, centre: Vector2, size: float,
		alpha: float = 1.0, badge: bool = true) -> void:
	if badge:
		_badge(canvas, centre, size, Color("3468d4"), alpha)
	var side := size * (0.66 if badge else 1.0)
	_cream(canvas, centre, side, "pause_left", alpha)
	_cream(canvas, centre, side, "pause_right", alpha)


static func heart(canvas: CanvasItem, centre: Vector2, size: float,
		full: bool = true) -> void:
	if full:
		_paint(canvas, centre, size, "heart", CORAL, Color("ff9380"), Color("bc4534"))
	else:
		_missing(canvas, centre, size, "heart")
		_flat(canvas, centre, size, "missing_dash", CREAM)


static func coin(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_paint(canvas, centre, size, "coin", GOLD, Color("ffe777"), Color("b77a10"))
	_paint(canvas, centre, size, "coin_face", Color("efad1d"), GOLD, Color("cb8a0c"), INK)


static func acorn(canvas: CanvasItem, centre: Vector2, size: float,
		found: bool = true) -> void:
	if found:
		_paint(canvas, centre, size, "nut", Color("f7a329"), Color("ffc755"), Color("ba6819"))
		_paint(canvas, centre, size, "stem", Color("9e5234"), Color("c07950"), Color("713d2d"))
		_paint(canvas, centre, size, "cap", Color("a45b3d"), Color("c78259"), Color("733e2a"))
	else:
		_missing(canvas, centre, size, "nut")
		_missing(canvas, centre, size, "stem")
		_missing(canvas, centre, size, "cap")
		_flat(canvas, centre, size, "nut_dash", CREAM)


static func star(canvas: CanvasItem, centre: Vector2, size: float,
		lit: bool = true) -> void:
	if lit:
		_paint(canvas, centre, size, "star", GOLD, Color("ffe56c"), Color("cb8b10"))
	else:
		_missing(canvas, centre, size, "star")


static func clock(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_paint(canvas, centre, size, "disc", Color("43578e"), Color("6c7bb1"), Color("293654"))
	_cream(canvas, centre, size * 0.79, "disc")
	_paint(canvas, centre, size, "hour_hand", Color("354879"), Color("53699b"), INK, INK)
	_paint(canvas, centre, size, "minute_hand", Color("354879"), Color("53699b"), INK, INK)
	_paint(canvas, centre, size, "hub", Color("354879"), Color("53699b"), INK, INK)


static func paw(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_cream(canvas, centre, size, "pad")
	_cream(canvas, centre, size, "toe_left")
	_cream(canvas, centre, size, "toe_mid_left")
	_cream(canvas, centre, size, "toe_mid_right")
	_cream(canvas, centre, size, "toe_right")


static func gear(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_cream(canvas, centre, size, "gear")
	_flat(canvas, centre, size * 0.42, "disc", INK)
	_flat(canvas, centre, size * 0.30, "disc", MUTED_SHADE)


static func shop(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_paint(canvas, centre, size, "shop_body", GOLD, Color("ffe06c"), Color("bf8112"))
	_flat(canvas, centre, size, "shop_window", Color("523729"))
	_cream(canvas, centre, size, "awning")
	_paint(canvas, centre, size, "stripe_left", CORAL, Color("ff9175"), Color("bf4b37"))
	_paint(canvas, centre, size, "stripe_mid", CORAL, Color("ff9175"), Color("bf4b37"))
	_paint(canvas, centre, size, "stripe_right", CORAL, Color("ff9175"), Color("bf4b37"))
	_paint(canvas, centre, size, "shop_counter", GOLD, Color("ffe06c"), Color("bf8112"))


static func map(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_paint(canvas, centre, size, "map_left", CREAM, CREAM_LIGHT, CREAM_SHADE)
	_paint(canvas, centre, size, "map_mid", Color("efd398"), CREAM, CREAM_SHADE)
	_paint(canvas, centre, size, "map_right", CREAM, CREAM_LIGHT, CREAM_SHADE)
	_flat(canvas, centre, size, "map_path", GREEN)
	_paint(canvas, centre, size, "pin", CORAL, Color("ff977b"), Color("c04b36"))
	_flat(canvas, centre, size, "pin_hole", CREAM_LIGHT)


static func lock(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	_cream(canvas, centre, size, "shackle")
	_paint(canvas, centre, size, "lock_body", GOLD, Color("ffe070"), Color("ba801a"))
	_flat(canvas, centre, size, "key_stem", INK)
	_flat(canvas, centre, size, "key_hole", INK)


static func arrow(canvas: CanvasItem, centre: Vector2, size: float,
		direction: float = 1.0) -> void:
	var form := "arrow_left" if direction < 0.0 else "arrow_right"
	_cream(canvas, centre, size, form)


static func medal(canvas: CanvasItem, centre: Vector2, size: float, tint: Color) -> void:
	_paint(canvas, centre, size, "disc", tint, tint.lightened(0.35), tint.darkened(0.35))
	_paint(canvas, centre, size * 0.62, "coin_face", tint.lightened(0.12),
		tint.lightened(0.45), tint.darkened(0.18), INK)


static func _cream(canvas: CanvasItem, centre: Vector2, size: float,
		key: String, alpha: float = 1.0) -> void:
	_paint(canvas, centre, size, key, CREAM, CREAM_LIGHT, CREAM_SHADE, INK, alpha)


static func _missing(canvas: CanvasItem, centre: Vector2, size: float, key: String) -> void:
	_paint(canvas, centre, size, key, MUTED, MUTED_LIGHT, MUTED_SHADE, CREAM_SHADE)


static func _badge(canvas: CanvasItem, centre: Vector2, size: float,
		color: Color, alpha: float) -> void:
	_cream(canvas, centre, size, "disc", alpha)
	_paint(canvas, centre, size * 0.88, "disc", color,
		color.lightened(0.16), color.darkened(0.24), CREAM_SHADE, alpha)


static func _paint(canvas: CanvasItem, centre: Vector2, size: float, key: String,
		base: Color, light: Color, shade: Color, edge: Color = CREAM,
		alpha: float = 1.0) -> void:
	if size <= 0.0:
		return
	var form: Dictionary = _forms[key]
	var opacity := clampf(alpha, 0.0, 1.0)
	canvas.draw_set_transform(centre, 0.0, Vector2.ONE * size)
	# Facets share edges instead of stacking translucent fills.
	canvas.draw_colored_polygon(form.shade, Color(shade, shade.a * opacity))
	canvas.draw_colored_polygon(form.inner, Color(base, base.a * opacity))
	canvas.draw_colored_polygon(form.light, Color(light, light.a * opacity))
	canvas.draw_polyline(form.line, Color(edge, edge.a * opacity), 0.028, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func _flat(canvas: CanvasItem, centre: Vector2, size: float,
		key: String, color: Color) -> void:
	if size <= 0.0:
		return
	canvas.draw_set_transform(centre, 0.0, Vector2.ONE * size)
	canvas.draw_colored_polygon(_forms[key].outer, color)
	canvas.draw_set_transform(Vector2.ZERO)


static func _form(coords: Array, lit_edges: int = 2) -> Dictionary:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	if lit_edges == 0:
		return {"outer": points}
	return _bevel(points, lit_edges)


static func _bevel(points: PackedVector2Array, lit_edges: int) -> Dictionary:
	var middle := Vector2.ZERO
	for point in points:
		middle += point
	middle /= float(points.size())
	var inset := PackedVector2Array()
	for point in points:
		inset.append(middle + (point - middle) * 0.80)
	return _finish_bevel(points, inset, lit_edges)


static func _finish_bevel(points: PackedVector2Array, inset: PackedVector2Array,
		lit_edges: int) -> Dictionary:
	var shine := PackedVector2Array()
	var last := mini(lit_edges, points.size() - 1)
	for i in range(last + 1):
		shine.append(points[i])
	for i in range(last, -1, -1):
		shine.append(inset[i])
	var shade := PackedVector2Array()
	for i in range(last, points.size()):
		shade.append(points[i])
	shade.append(points[0])
	shade.append(inset[0])
	for i in range(points.size() - 1, last - 1, -1):
		shade.append(inset[i])
	var line := points.duplicate()
	line.append(points[0])
	return {"outer": points, "inner": inset, "light": shine, "shade": shade, "line": line}


static func _open_band(outer_radius: float, inner_radius: float, from: float,
		to: float, steps: int, offset: Vector2, lit_edges: int) -> Dictionary:
	var points := PackedVector2Array()
	var inset := PackedVector2Array()
	var bevel_width := (outer_radius - inner_radius) * 0.16
	for i in range(steps + 1):
		var amount := float(i) / steps
		points.append(offset + Vector2.from_angle(lerpf(from, to, amount)) * outer_radius)
		inset.append(offset + Vector2.from_angle(lerpf(from + 0.05, to - 0.05, amount))
			* (outer_radius - bevel_width))
	for i in range(steps, -1, -1):
		var amount := float(i) / steps
		points.append(offset + Vector2.from_angle(lerpf(from, to, amount)) * inner_radius)
		inset.append(offset + Vector2.from_angle(lerpf(from + 0.05, to - 0.05, amount))
			* (inner_radius + bevel_width))
	return _finish_bevel(points, inset, lit_edges)


static func _radial(count: int, radius: float, offset: Vector2 = Vector2.ZERO,
		phase: float = -PI * 0.75) -> Dictionary:
	var points := PackedVector2Array()
	for i in count:
		points.append(offset + Vector2.from_angle(phase + TAU * i / count) * radius)
	return _bevel(points, maxi(2, int(count * 0.333333)))


static func _build_forms() -> Dictionary:
	var forms := {
		"disc": _radial(24, 0.47),
		"coin": _radial(8, 0.46, Vector2.ZERO, -PI * 0.625),
		"coin_face": _radial(16, 0.32),
		"hub": _radial(10, 0.08),
		"roll_ball": _radial(9, 0.17, Vector2(0.0, 0.04)),
		"pin_hole": _radial(10, 0.055, Vector2(0.23, -0.14)),
		"key_hole": _radial(10, 0.065, Vector2(0.0, 0.12)),
		"jump": _form([-0.13, -0.08, -0.35, -0.08, -0.37, -0.15, -0.06, -0.46,
			0.0, -0.48, 0.06, -0.46, 0.37, -0.15, 0.35, -0.08, 0.13, -0.08,
			0.13, 0.16, 0.08, 0.21, -0.08, 0.21, -0.13, 0.16], 7),
		"sole_left": _form([-0.27, 0.29, -0.19, 0.25, -0.10, 0.28, -0.07, 0.38,
			-0.09, 0.47, -0.18, 0.48, -0.25, 0.43, -0.29, 0.35], 2),
		"sole_right": _form([0.10, 0.28, 0.19, 0.25, 0.27, 0.29, 0.29, 0.35,
			0.25, 0.43, 0.18, 0.48, 0.09, 0.47, 0.07, 0.38], 2),
		"fist": _form([-0.46, -0.04, -0.32, -0.10, -0.27, -0.28, -0.15, -0.37,
			0.07, -0.40, 0.20, -0.36, 0.23, -0.25, 0.15, -0.16, 0.23, -0.08,
			0.24, 0.20, 0.17, 0.33, 0.03, 0.38, -0.13, 0.37, -0.25, 0.33,
			-0.41, 0.34, -0.46, 0.25], 6),
		"finger_top": _form([0.0, -0.19, 0.20, -0.20, 0.27, -0.14, 0.27, -0.03,
			0.21, 0.02, 0.0, 0.02, -0.04, -0.04, -0.04, -0.13], 2),
		"finger_bottom": _form([0.01, 0.07, 0.20, 0.07, 0.26, 0.12, 0.25, 0.23,
			0.19, 0.27, 0.0, 0.26, -0.04, 0.20, -0.03, 0.12], 2),
		"impact_top": _form([0.34, -0.12, 0.46, -0.25, 0.48, -0.04, 0.35, -0.02], 2),
		"impact_bottom": _form([0.35, 0.09, 0.48, 0.14, 0.44, 0.30, 0.32, 0.17], 2),
		"roll_tip": _form([0.13, -0.20, 0.37, -0.42, 0.43, -0.12], 1),
		"pause_left": _form([-0.29, -0.40, -0.13, -0.40, -0.09, -0.35, -0.09, 0.35,
			-0.13, 0.40, -0.29, 0.40, -0.33, 0.35, -0.33, -0.35], 2),
		"pause_right": _form([0.13, -0.40, 0.29, -0.40, 0.33, -0.35, 0.33, 0.35,
			0.29, 0.40, 0.13, 0.40, 0.09, 0.35, 0.09, -0.35], 2),
		"heart": _form([-0.44, -0.15, -0.33, -0.32, -0.17, -0.36, 0.0, -0.20,
			0.17, -0.36, 0.33, -0.32, 0.44, -0.15, 0.45, 0.02,
			0.34, 0.20, 0.0, 0.46, -0.34, 0.20, -0.45, 0.02], 6),
		"missing_dash": _form([-0.13, 0.02, 0.13, 0.02, 0.13, 0.08, -0.13, 0.08]),
		"nut": _form([-0.32, -0.08, 0.32, -0.08, 0.30, 0.22, 0.18, 0.39,
			0.0, 0.48, -0.18, 0.39, -0.30, 0.22], 1),
		"stem": _form([-0.05, -0.29, -0.02, -0.43, 0.06, -0.48, 0.16, -0.45,
			0.07, -0.28], 3),
		"cap": _form([-0.40, -0.06, -0.36, -0.24, -0.19, -0.33, 0.0, -0.35,
			0.19, -0.33, 0.36, -0.24, 0.40, -0.06, 0.33, 0.01,
			0.0, -0.05, -0.33, 0.01], 5),
		"nut_dash": _form([-0.12, 0.15, 0.12, 0.15, 0.12, 0.21, -0.12, 0.21]),
		"hour_hand": _form([-0.045, -0.29, 0.045, -0.29, 0.045, 0.02, -0.045, 0.02]),
		"minute_hand": _form([0.0, -0.025, 0.23, -0.17, 0.275, -0.09, 0.04, 0.055]),
		"pad": _form([-0.30, 0.22, -0.21, 0.04, -0.08, -0.04, 0.08, -0.04,
			0.21, 0.04, 0.30, 0.22, 0.30, 0.37, 0.22, 0.44,
			0.0, 0.40, -0.22, 0.44, -0.30, 0.37], 4),
		"toe_left": _form([-0.46, -0.06, -0.42, -0.18, -0.32, -0.22, -0.24, -0.14,
			-0.22, -0.02, -0.28, 0.07, -0.39, 0.07, -0.45, 0.02], 3),
		"toe_mid_left": _form([-0.25, -0.30, -0.22, -0.42, -0.12, -0.47, -0.03, -0.41,
			-0.02, -0.27, -0.08, -0.17, -0.18, -0.17, -0.24, -0.22], 3),
		"toe_mid_right": _form([0.02, -0.27, 0.03, -0.41, 0.12, -0.47, 0.22, -0.42,
			0.25, -0.30, 0.24, -0.22, 0.18, -0.17, 0.08, -0.17], 3),
		"toe_right": _form([0.22, -0.02, 0.24, -0.14, 0.32, -0.22, 0.42, -0.18,
			0.46, -0.06, 0.45, 0.02, 0.39, 0.07, 0.28, 0.07], 3),
		"shop_body": _form([-0.36, -0.15, 0.36, -0.15, 0.36, 0.37, -0.36, 0.37]),
		"shop_window": _form([-0.23, -0.12, 0.23, -0.12, 0.23, 0.21, -0.23, 0.21]),
		"awning": _form([-0.32, -0.44, 0.32, -0.44, 0.47, -0.20, 0.47, -0.11,
			0.40, -0.05, -0.40, -0.05, -0.47, -0.11, -0.47, -0.20], 2),
		"stripe_left": _form([-0.32, -0.44, -0.19, -0.44, -0.28, -0.20,
			-0.28, -0.11, -0.33, -0.06, -0.41, -0.06, -0.47, -0.11, -0.47, -0.20]),
		"stripe_mid": _form([-0.065, -0.44, 0.065, -0.44, 0.095, -0.20,
			0.095, -0.11, 0.04, -0.06, -0.04, -0.06, -0.095, -0.11, -0.095, -0.20]),
		"stripe_right": _form([0.19, -0.44, 0.32, -0.44, 0.47, -0.20,
			0.47, -0.11, 0.41, -0.06, 0.33, -0.06, 0.28, -0.11, 0.28, -0.20]),
		"shop_counter": _form([-0.39, 0.21, 0.39, 0.21, 0.42, 0.26, 0.37, 0.46,
			-0.37, 0.46, -0.42, 0.26]),
		"map_left": _form([-0.47, -0.30, -0.18, -0.43, -0.18, 0.29, -0.47, 0.43]),
		"map_mid": _form([-0.18, -0.43, 0.13, -0.31, 0.13, 0.43, -0.18, 0.29]),
		"map_right": _form([0.13, -0.31, 0.46, -0.43, 0.46, 0.29, 0.13, 0.43]),
		"map_path": _form([-0.43, 0.01, -0.28, -0.08, -0.17, -0.07, -0.04, 0.00,
			0.06, 0.13, 0.15, 0.17, 0.42, 0.07, 0.42, 0.19,
			0.15, 0.29, 0.03, 0.25, -0.12, 0.10, -0.21, 0.04,
			-0.28, 0.04, -0.43, 0.14], 0),
		"pin": _form([0.10, -0.17, 0.13, -0.27, 0.22, -0.31, 0.32, -0.28,
			0.37, -0.19, 0.35, -0.09, 0.23, 0.10, 0.12, -0.08], 4),
		"lock_body": _form([-0.33, -0.06, 0.33, -0.06, 0.37, 0.0, 0.37, 0.36,
			0.31, 0.43, -0.31, 0.43, -0.37, 0.36, -0.37, 0.0]),
		"key_stem": _form([-0.03, 0.12, 0.03, 0.12, 0.055, 0.26, -0.055, 0.26]),
		"arrow_right": _form([-0.27, -0.40, -0.18, -0.43, 0.35, -0.05,
			0.35, 0.05, -0.18, 0.43, -0.27, 0.40]),
		"arrow_left": _form([0.27, -0.40, 0.18, -0.43, -0.35, -0.05,
			-0.35, 0.05, 0.18, 0.43, 0.27, 0.40]),
	}
	var star_points := PackedVector2Array()
	for i in 10:
		var radius := 0.47 if i % 2 == 0 else 0.24
		star_points.append(Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * radius)
	forms["star"] = _bevel(star_points, 3)
	var gear_points := PackedVector2Array()
	for i in 32:
		var radius := 0.47 if i % 4 == 1 or i % 4 == 2 else 0.36
		gear_points.append(Vector2.from_angle(-PI * 0.5 + TAU * i / 32.0) * radius)
	forms["gear"] = _bevel(gear_points, 10)
	# Band insets follow both radii, keeping their holes open.
	forms["roll_arc"] = _open_band(0.44, 0.29, PI * 0.25, PI * 1.75, 18, Vector2.ZERO, 12)
	forms["shackle"] = _open_band(0.27, 0.15, PI, TAU, 12, Vector2(0.0, -0.11), 8)
	return forms
