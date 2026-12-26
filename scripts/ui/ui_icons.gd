extends RefCounted
## More drawings in the style of icons.gd, for the buttons and the rows of the menus. Only the
## baker of ui_atlas.gd calls draw(): on screen every icon is a piece of one picture.

const Icons := preload("res://scripts/icons.gd")

const RED := Color("ef6851")
const SKY := Color("5fb4ec")
const LEAF := Color("77b638")
const LILAC := Color("b9a5ee")
const STEEL := Color("7f93b8")

static var _forms: Dictionary = _build()


static func draw(on: CanvasItem, icon: StringName, at: Vector2, side: float) -> void:
	match icon:
		&"heart": Icons.heart(on, at, side)
		&"heart_off": Icons.heart(on, at, side, false)
		&"coin": Icons.coin(on, at, side)
		&"acorn": Icons.acorn(on, at, side)
		&"acorn_off": Icons.acorn(on, at, side, false)
		&"star": Icons.star(on, at, side)
		&"star_off": Icons.star(on, at, side, false)
		&"clock": Icons.clock(on, at, side)
		&"paw": Icons.paw(on, at, side)
		&"gear": Icons.gear(on, at, side)
		&"lock": Icons.lock(on, at, side)
		&"arrow_left": Icons.arrow(on, at, side, -1.0)
		&"arrow_right": Icons.arrow(on, at, side, 1.0)
		&"pause": Icons.pause(on, at, side, 1.0, false)
		&"play": Icons.arrow(on, at, side, 1.0)
		&"button": Icons.jump(on, at, side)
		&"map": Icons.map(on, at, side)
		&"help":
			_shape(on, at, side, "help_hook", Icons.CREAM)
			_shape(on, at, side, "help_dot", Icons.CREAM)
		&"back":
			_shape(on, at, side, "back", Icons.CREAM)
		&"home":
			_shape(on, at, side, "house", Icons.CREAM)
			_shape(on, at, side, "roof", RED)
			_dark(on, at, side, "door")
		&"restart", &"motion":
			Icons.roll(on, at, side, 1.0, false)
		&"sound_on":
			_shape(on, at, side, "speaker", Icons.CREAM)
			_shape(on, at, side, "wave_near", Icons.CREAM)
			_shape(on, at, side, "wave_far", Icons.CREAM)
		&"sound_off":
			_shape(on, at, side, "speaker", Icons.CREAM)
			_shape(on, at, side, "cross_a", RED)
			_shape(on, at, side, "cross_b", RED)
		&"hat":
			_shape(on, at, side, "hat_top", Icons.GOLD)
			_shape(on, at, side, "hat_band", RED)
			_shape(on, at, side, "hat_brim", Icons.GOLD)
		&"bow":
			_shape(on, at, side, "bow_left", RED)
			_shape(on, at, side, "bow_right", RED)
			_shape(on, at, side, "bow_knot", Icons.GOLD)
		&"camera":
			_shape(on, at, side, "camera_top", Icons.CREAM)
			_shape(on, at, side, "camera_body", Icons.CREAM)
			_shape(on, at, side, "camera_ring", STEEL)
			_shape(on, at, side, "camera_lens", SKY)
		&"music":
			_shape(on, at, side, "note_beam", Icons.CREAM)
			_shape(on, at, side, "note_left", Icons.CREAM)
			_shape(on, at, side, "note_right", Icons.CREAM)
		&"eye":
			_shape(on, at, side, "eye", Icons.CREAM)
			_shape(on, at, side, "eye_ring", SKY)
			_dark(on, at, side, "eye_dot")
		&"hand":
			_shape(on, at, side, "hand", Icons.CREAM)
		&"buzz":
			_shape(on, at, side, "phone", Icons.CREAM)
			_dark(on, at, side, "phone_glass")
			for part: String in ["buzz_a", "buzz_b"]:
				_shape(on, at, side, part, Icons.GOLD)
		&"speed":
			_shape(on, at, side, "fast_a", Icons.CREAM)
			_shape(on, at, side, "fast_b", Icons.CREAM)
		&"shield":
			_shape(on, at, side, "shield", SKY)
			_shape(on, at, side, "shield_plus", Icons.CREAM)
		&"ghost":
			_shape(on, at, side, "ghost", LILAC)
			_dark(on, at, side, "ghost_eye_a")
			_dark(on, at, side, "ghost_eye_b")
		&"globe":
			_shape(on, at, side, "globe", SKY)
			_shape(on, at, side, "land_a", LEAF)
			_shape(on, at, side, "land_b", LEAF)
		&"size":
			_shape(on, at, side, "size_large", Icons.CREAM)
			_shape(on, at, side, "size_small", LEAF)
		&"stick":
			_shape(on, at, side, "globe", STEEL)
			_shape(on, at, side, "stick_knob", Icons.CREAM)
		&"across":
			_shape(on, at, side, "across", Icons.CREAM)
		&"upright":
			_shape(on, at, side, "upright", Icons.CREAM)
		&"picture":
			_shape(on, at, side, "frame", Icons.CREAM)
			_flat(on, at, side, "frame_sky", SKY)
			_flat(on, at, side, "frame_hill", LEAF)
			_flat(on, at, side, "frame_sun", Icons.GOLD)
		&"shake":
			_shape(on, at, side, "bolt", Icons.GOLD)
		&"pad":
			_shape(on, at, side, "pad", Icons.CREAM)
			_dark(on, at, side, "pad_cross_a")
			_dark(on, at, side, "pad_cross_b")
			_shape(on, at, side, "pad_dot_a", RED)
			_shape(on, at, side, "pad_dot_b", LEAF)
		&"target":
			_shape(on, at, side, "globe", Icons.GOLD)
			_dark(on, at, side, "target_gap")
			_shape(on, at, side, "target_dot", Icons.GOLD)
		&"sun":
			_shape(on, at, side, "sun", Icons.GOLD)
			_flat(on, at, side, "sun_shade", Color(Icons.INK, 0.45))
		&"sparkle":
			_shape(on, at, side, "spark_a", Icons.GOLD)
			_shape(on, at, side, "spark_b", Icons.CREAM)
			_shape(on, at, side, "spark_c", Icons.CREAM)
		&"bars":
			_shape(on, at, side, "bar_a", RED)
			_shape(on, at, side, "bar_b", Icons.GOLD)
			_shape(on, at, side, "bar_c", LEAF)
		&"auto":
			_shape(on, at, side, "chip", LEAF)
			_shape(on, at, side, "chip_arrow", Icons.CREAM)
		&"trash":
			_shape(on, at, side, "bin", RED)
			_shape(on, at, side, "bin_lid", RED)
			_dark(on, at, side, "bin_a")
			_dark(on, at, side, "bin_b")
		&"far":
			_shape(on, at, side, "lens_grip", Icons.GOLD)
			_shape(on, at, side, "lens", Icons.CREAM)
			_flat(on, at, side, "lens_glass", SKY)
		&"move":
			_shape(on, at, side, "across", Icons.CREAM)
			_shape(on, at, side, "upright", Icons.CREAM)
			_flat(on, at, side, "move_mid", Icons.CREAM)
		&"data":
			_shape(on, at, side, "disk", SKY)
			_shape(on, at, side, "disk_label", Icons.CREAM)
			_dark(on, at, side, "disk_slot")
		&"check":
			_shape(on, at, side, "check", LEAF)


static func _shape(on: CanvasItem, at: Vector2, side: float, form: String, color: Color) -> void:
	var light := Icons.CREAM_LIGHT if color == Icons.CREAM else color.lightened(0.32)
	var shade := Icons.CREAM_SHADE if color == Icons.CREAM else color.darkened(0.3)
	var edge := Icons.INK if color == Icons.CREAM else Icons.CREAM
	var parts: Dictionary = _forms[form]
	on.draw_set_transform(at, 0.0, Vector2.ONE * side)
	for pair: Array in [[parts.shade, shade], [parts.inner, color], [parts.light, light]]:
		if Geometry2D.triangulate_polygon(pair[0]).size() > 0:
			on.draw_colored_polygon(pair[0], pair[1])
	on.draw_polyline(parts.line, edge, 0.028, true)
	on.draw_set_transform(Vector2.ZERO)


static func _flat(on: CanvasItem, at: Vector2, side: float, form: String, color: Color) -> void:
	on.draw_set_transform(at, 0.0, Vector2.ONE * side)
	on.draw_colored_polygon(_forms[form].outer, color)
	on.draw_set_transform(Vector2.ZERO)


static func _dark(on: CanvasItem, at: Vector2, side: float, form: String) -> void:
	_flat(on, at, side, form, Icons.INK)


static func _bar(from: Vector2, to: Vector2, half: float) -> Dictionary:
	var along := (to - from).normalized()
	var side := along.orthogonal() * half
	var tip := along * half * 0.7
	return Icons._bevel(PackedVector2Array([from + side, from - tip + side * 0.5, from - tip - side * 0.5, from - side,
			to - side, to + tip - side * 0.5, to + tip + side * 0.5, to + side]), 3)


static func _build() -> Dictionary:
	var forms := {
		"help_dot": Icons._radial(12, 0.12, Vector2(0.0, 0.38)),
		"back": Icons._form([-0.46, -0.10, -0.14, -0.38, -0.08, -0.34, -0.08, -0.20, 0.18, -0.20,
			0.38, -0.08, 0.45, 0.12, 0.42, 0.34, 0.34, 0.36, 0.26, 0.20, 0.12, 0.10, -0.08, 0.10,
			-0.08, 0.24, -0.14, 0.28], 5),
		"house": Icons._form([-0.33, -0.08, 0.33, -0.08, 0.33, 0.44, -0.33, 0.44], 1),
		"roof": Icons._form([-0.47, 0.0, -0.05, -0.45, 0.05, -0.45, 0.47, 0.0, 0.40, 0.06, -0.40, 0.06], 2),
		"door": Icons._form([-0.10, 0.14, 0.10, 0.14, 0.10, 0.43, -0.10, 0.43], 0),
		"speaker": Icons._form([-0.46, -0.15, -0.28, -0.15, -0.05, -0.38, 0.02, -0.36, 0.02, 0.36,
			-0.05, 0.38, -0.28, 0.15, -0.46, 0.15], 3),
		"cross_a": _bar(Vector2(0.15, -0.15), Vector2(0.42, 0.15), 0.06),
		"cross_b": _bar(Vector2(0.42, -0.15), Vector2(0.15, 0.15), 0.06),
		"hat_top": Icons._form([-0.27, 0.16, -0.24, -0.20, -0.14, -0.36, 0.14, -0.36, 0.24, -0.20, 0.27, 0.16], 4),
		"hat_band": Icons._form([-0.29, 0.02, 0.29, 0.02, 0.30, 0.18, -0.30, 0.18], 1),
		"hat_brim": Icons._form([-0.47, 0.18, -0.36, 0.13, 0.36, 0.13, 0.47, 0.18, 0.40, 0.31, 0.20, 0.36,
			-0.20, 0.36, -0.40, 0.31], 3),
		"bow_left": Icons._form([-0.46, -0.28, -0.36, -0.30, -0.05, -0.08, -0.05, 0.08, -0.36, 0.30, -0.46, 0.28], 2),
		"bow_right": Icons._form([0.05, -0.08, 0.36, -0.30, 0.46, -0.28, 0.46, 0.28, 0.36, 0.30, 0.05, 0.08], 2),
		"bow_knot": Icons._radial(10, 0.13),
		"camera_top": Icons._form([-0.16, -0.36, 0.16, -0.36, 0.22, -0.22, -0.22, -0.22], 1),
		"camera_body": Icons._form([-0.47, -0.19, -0.42, -0.25, 0.42, -0.25, 0.47, -0.19, 0.47, 0.30, 0.42, 0.36,
			-0.42, 0.36, -0.47, 0.30], 3),
		"camera_ring": Icons._radial(18, 0.24, Vector2(0.0, 0.06)),
		"camera_lens": Icons._radial(14, 0.15, Vector2(0.0, 0.06)),
		"note_beam": Icons._form([-0.24, -0.34, 0.38, -0.45, 0.38, 0.24, 0.28, 0.24, 0.28, -0.20, -0.14, -0.13,
			-0.14, 0.32, -0.24, 0.32], 1),
		"note_left": Icons._radial(12, 0.15, Vector2(-0.27, 0.31)),
		"note_right": Icons._radial(12, 0.15, Vector2(0.25, 0.23)),
		"eye": Icons._form([-0.47, 0.0, -0.30, -0.20, -0.10, -0.29, 0.10, -0.29, 0.30, -0.20, 0.47, 0.0,
			0.30, 0.20, 0.10, 0.29, -0.10, 0.29, -0.30, 0.20], 5),
		"eye_ring": Icons._radial(16, 0.19),
		"eye_dot": Icons._radial(12, 0.09),
		"hand": Icons._form([-0.22, 0.10, -0.20, -0.32, -0.13, -0.36, -0.08, -0.30, -0.07, -0.42, 0.0, -0.46,
			0.06, -0.40, 0.08, -0.34, 0.14, -0.38, 0.20, -0.32, 0.21, -0.20, 0.28, -0.22, 0.33, -0.16,
			0.32, 0.20, 0.22, 0.40, 0.10, 0.46, -0.08, 0.45, -0.22, 0.36, -0.42, 0.10, -0.40, 0.02, -0.32, 0.0], 12),
		"phone": Icons._form([-0.21, -0.38, -0.16, -0.43, 0.16, -0.43, 0.21, -0.38, 0.21, 0.38, 0.16, 0.43,
			-0.16, 0.43, -0.21, 0.38], 3),
		"phone_glass": Icons._form([-0.13, -0.30, 0.13, -0.30, 0.13, 0.26, -0.13, 0.26], 0),
		"buzz_a": _bar(Vector2(-0.37, -0.16), Vector2(-0.37, 0.16), 0.045),
		"buzz_b": _bar(Vector2(0.37, -0.16), Vector2(0.37, 0.16), 0.045),
		"fast_a": Icons._form([-0.44, -0.32, -0.36, -0.36, 0.0, -0.05, 0.0, 0.05, -0.36, 0.36, -0.44, 0.32], 2),
		"fast_b": Icons._form([0.02, -0.32, 0.10, -0.36, 0.46, -0.05, 0.46, 0.05, 0.10, 0.36, 0.02, 0.32], 2),
		"shield": Icons._form([-0.38, -0.32, -0.16, -0.36, 0.0, -0.46, 0.16, -0.36, 0.38, -0.32, 0.38, 0.04,
			0.24, 0.32, 0.0, 0.47, -0.24, 0.32, -0.38, 0.04], 4),
		"shield_plus": Icons._form([-0.07, -0.22, 0.07, -0.22, 0.07, -0.07, 0.21, -0.07, 0.21, 0.07, 0.07, 0.07,
			0.07, 0.22, -0.07, 0.22, -0.07, 0.07, -0.21, 0.07, -0.21, -0.07, -0.07, -0.07], 1),
		"ghost": Icons._form([-0.34, 0.42, -0.34, -0.14, -0.22, -0.36, 0.0, -0.45, 0.22, -0.36, 0.34, -0.14,
			0.34, 0.42, 0.20, 0.32, 0.10, 0.42, 0.0, 0.32, -0.10, 0.42, -0.20, 0.32], 4),
		"ghost_eye_a": Icons._radial(10, 0.07, Vector2(-0.12, -0.10)),
		"ghost_eye_b": Icons._radial(10, 0.07, Vector2(0.12, -0.10)),
		"globe": Icons._radial(24, 0.46),
		"land_a": Icons._form([-0.30, -0.22, -0.12, -0.32, 0.02, -0.22, -0.06, -0.06, -0.18, 0.04, -0.32, -0.04], 2),
		"land_b": Icons._form([0.02, 0.06, 0.20, -0.04, 0.33, 0.06, 0.24, 0.24, 0.08, 0.32, 0.02, 0.20], 2),
		"size_large": Icons._radial(20, 0.33, Vector2(-0.12, 0.10)),
		"size_small": Icons._radial(14, 0.18, Vector2(0.27, -0.25)),
		"stick_knob": Icons._radial(16, 0.23, Vector2(0.10, -0.09)),
		"across": Icons._form([-0.48, 0.0, -0.24, -0.23, -0.19, -0.20, -0.19, -0.09, 0.19, -0.09, 0.19, -0.20,
			0.24, -0.23, 0.48, 0.0, 0.24, 0.23, 0.19, 0.20, 0.19, 0.09, -0.19, 0.09, -0.19, 0.20, -0.24, 0.23], 7),
		"upright": Icons._form([0.0, -0.48, 0.23, -0.24, 0.20, -0.19, 0.09, -0.19, 0.09, 0.19, 0.20, 0.19,
			0.23, 0.24, 0.0, 0.48, -0.23, 0.24, -0.20, 0.19, -0.09, 0.19, -0.09, -0.19, -0.20, -0.19, -0.23, -0.24], 2),
		"move_mid": Icons._form([-0.075, -0.075, 0.075, -0.075, 0.075, 0.075, -0.075, 0.075], 0),
		"frame": Icons._form([-0.47, -0.32, -0.42, -0.37, 0.42, -0.37, 0.47, -0.32, 0.47, 0.32, 0.42, 0.37,
			-0.42, 0.37, -0.47, 0.32], 3),
		"frame_sky": Icons._form([-0.38, -0.27, 0.38, -0.27, 0.38, 0.27, -0.38, 0.27], 0),
		"frame_hill": Icons._form([-0.38, 0.12, -0.16, -0.10, 0.04, 0.10, 0.18, 0.0, 0.38, 0.16, 0.38, 0.27, -0.38, 0.27], 0),
		"frame_sun": Icons._radial(12, 0.07, Vector2(0.22, -0.14)),
		"bolt": Icons._form([0.04, -0.47, 0.22, -0.42, 0.10, -0.12, 0.33, -0.10, 0.30, 0.0, -0.10, 0.47,
			-0.18, 0.42, -0.04, 0.08, -0.30, 0.06, -0.28, -0.05], 3),
		"pad": Icons._form([-0.46, 0.24, -0.38, -0.14, -0.24, -0.25, 0.24, -0.25, 0.38, -0.14, 0.46, 0.24,
			0.36, 0.33, 0.20, 0.17, -0.20, 0.17, -0.36, 0.33], 4),
		"pad_cross_a": Icons._form([-0.30, -0.07, -0.10, -0.07, -0.10, 0.0, -0.30, 0.0], 0),
		"pad_cross_b": Icons._form([-0.235, -0.135, -0.165, -0.135, -0.165, 0.065, -0.235, 0.065], 0),
		"pad_dot_a": Icons._radial(8, 0.055, Vector2(0.26, -0.09)),
		"pad_dot_b": Icons._radial(8, 0.055, Vector2(0.14, 0.02)),
		"target_gap": Icons._radial(20, 0.31),
		"target_dot": Icons._radial(14, 0.18),
		"sun_shade": Icons._form([-0.13, 0.31, -0.02, 0.24, 0.12, 0.10, 0.22, -0.08, 0.30, -0.02, 0.26, 0.16,
			0.12, 0.28, -0.02, 0.32], 0),
		"bar_a": Icons._form([-0.42, 0.10, -0.18, 0.10, -0.18, 0.42, -0.42, 0.42], 1),
		"bar_b": Icons._form([-0.12, -0.14, 0.12, -0.14, 0.12, 0.42, -0.12, 0.42], 1),
		"bar_c": Icons._form([0.18, -0.42, 0.42, -0.42, 0.42, 0.42, 0.18, 0.42], 1),
		"chip": Icons._radial(24, 0.46),
		"chip_arrow": Icons._form([-0.10, -0.28, 0.10, -0.28, 0.10, 0.0, 0.25, 0.0, 0.0, 0.29, -0.25, 0.0, -0.10, 0.0], 1),
		"bin": Icons._form([-0.31, -0.20, 0.31, -0.20, 0.25, 0.46, -0.25, 0.46], 1),
		"bin_lid": Icons._form([-0.40, -0.33, -0.13, -0.33, -0.10, -0.44, 0.10, -0.44, 0.13, -0.33, 0.40, -0.33,
			0.40, -0.22, -0.40, -0.22], 5),
		"bin_a": Icons._form([-0.13, -0.09, -0.06, -0.09, -0.05, 0.35, -0.11, 0.35], 0),
		"bin_b": Icons._form([0.06, -0.09, 0.13, -0.09, 0.11, 0.35, 0.05, 0.35], 0),
		"lens_grip": _bar(Vector2(0.18, 0.18), Vector2(0.38, 0.38), 0.075),
		"lens": Icons._radial(22, 0.32, Vector2(-0.10, -0.10)),
		"lens_glass": Icons._radial(20, 0.21, Vector2(-0.10, -0.10)),
		"disk": Icons._form([-0.42, -0.42, 0.30, -0.42, 0.42, -0.30, 0.42, 0.42, -0.42, 0.42], 2),
		"disk_label": Icons._form([-0.28, 0.02, 0.28, 0.02, 0.28, 0.40, -0.28, 0.40], 1),
		"disk_slot": Icons._form([-0.20, -0.38, 0.18, -0.38, 0.18, -0.14, -0.20, -0.14], 0),
		"check": Icons._form([-0.44, 0.04, -0.30, -0.12, -0.12, 0.08, 0.30, -0.36, 0.44, -0.22, -0.11, 0.36], 1),
	}
	# Bands follow both of their edges, so that they stay open.
	forms["wave_near"] = Icons._open_band(0.22, 0.12, -PI * 0.3, PI * 0.3, 8, Vector2(0.02, 0.0), 4)
	forms["wave_far"] = Icons._open_band(0.42, 0.32, -PI * 0.3, PI * 0.3, 10, Vector2(0.02, 0.0), 5)
	forms["help_hook"] = _hook()
	var sun := PackedVector2Array()
	for i in 24:
		sun.append(Vector2.from_angle(-PI * 0.75 + TAU * i / 24.0) * (0.47 if i % 3 == 0 else 0.34))
	forms["sun"] = Icons._bevel(sun, 8)
	for spark: Array in [["spark_a", Vector2(-0.10, 0.08), 0.37], ["spark_b", Vector2(0.30, -0.28), 0.17], ["spark_c", Vector2(0.32, 0.30), 0.13]]:
		var points := PackedVector2Array()
		for i in 8:
			points.append(spark[1] + Vector2.from_angle(-PI * 0.5 + TAU * i / 8.0) * spark[2] * (1.0 if i % 2 == 0 else 0.38))
		forms[spark[0]] = Icons._bevel(points, 2)
	return forms


## The bow of the question mark with its stem.
static func _hook() -> Dictionary:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 13:
		var angle := lerpf(-PI, PI * 0.42, i / 12.0)
		outer.append(Vector2(0.0, -0.20) + Vector2.from_angle(angle) * 0.29)
		inner.append(Vector2(0.0, -0.20) + Vector2.from_angle(angle) * 0.10)
	outer.append(Vector2(0.10, 0.22))
	inner.append(Vector2(-0.10, 0.22))
	inner[12] = Vector2(-0.10, 0.0)
	inner.reverse()
	var points := outer + inner
	var inset := PackedVector2Array()
	for i in points.size():
		var other := points[points.size() - 1 - i]
		inset.append(points[i].lerp(other, 0.18))
	return Icons._finish_bevel(points, inset, 8)
