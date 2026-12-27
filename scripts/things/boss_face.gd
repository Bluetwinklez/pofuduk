extends RefCounted
## Faces of the round bosses (boss_snow.gd, boss_sky.gd): eyes, brows, mouth and cheeks laid onto an
## egg-shaped body that looks along -Z. One mesh with one surface for each mood.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const INK := Color(0.12, 0.13, 0.27)
const WHITE := Color(1.0, 1.0, 1.0)
const CHEEK := Color(1.0, 0.56, 0.66)
const TONGUE := Color(0.95, 0.42, 0.50)


## mood: "grumpy", "cross" (just before an attack), "dizzy", "tired" or "happy".
## `radii`: half the size of the body, `middle` its centre, `size` scales the features.
static func build(mood: StringName, radii: Vector3, middle: Vector3, size: float, brow := INK) -> ArrayMesh:
	var pieces: Array[Array] = []
	var put := func(mesh: Mesh, color: Color, x: float, y: float, scale: Vector3, turn := 0.0, out := 0.0) -> void:
		var place := _on(radii, x, y, turn)
		place.origin += middle - place.basis.z * out * size
		pieces.append([ForestParts.painted(mesh, Color(color, Parts.MODEL_ALPHA)), &"", place * Transform3D(Basis.from_scale(scale * size), Vector3.ZERO)])
	var ball := Parts.ball(1.0, 7)
	var dot := Parts.ball(1.0, 5)
	var bar := Parts.box(Vector3.ONE)
	for side: float in [-1.0, 1.0]:
		put.call(dot, CHEEK, side * 0.62, -0.12, Vector3(0.20, 0.13, 0.06))
		match mood:
			&"grumpy", &"cross", &"tired":
				put.call(ball, WHITE, side * 0.31, 0.12, Vector3(0.25, 0.30, 0.10))
				put.call(dot, INK, side * 0.27, 0.09 if mood != &"tired" else 0.03, Vector3(0.12, 0.15, 0.06), 0.0, 0.08)
				# The inner ends of the brows hang low; a tired one lifts them.
				var slope: float = {&"grumpy": 0.34, &"cross": 0.62, &"tired": -0.42}[mood]
				put.call(bar, brow, side * 0.33, 0.33 if mood != &"cross" else 0.29, Vector3(0.56, 0.15, 0.16), side * slope, 0.06)
			&"dizzy":
				for turn: float in [-PI / 4, PI / 4]:
					put.call(bar, INK, side * 0.32, 0.12, Vector3(0.50, 0.12, 0.10), turn, 0.03)
			&"happy":
				for half: float in [-1.0, 1.0]:
					put.call(bar, INK, side * 0.32 + half * 0.075, 0.13, Vector3(0.30, 0.10, 0.10), -half * 0.75, 0.03)
	match mood:
		&"dizzy", &"tired":
			put.call(ball, INK, 0.0, -0.24, Vector3(0.17, 0.20, 0.07))
			put.call(dot, TONGUE, 0.0, -0.29, Vector3(0.10, 0.09, 0.05), 0.0, 0.05)
		_:
			# A row of dots: up at the ends for a smile, down for a pout.
			var bend: float = {&"happy": 0.15, &"grumpy": -0.10, &"cross": -0.13}[mood]
			for i in 5:
				var share := i / 2.0 - 1.0
				put.call(dot, INK, share * (0.26 if mood == &"happy" else 0.17), -0.26 + bend * share * share, Vector3(0.09, 0.075, 0.06))
	return Parts.merge(pieces)


## Place on the body: `x` and `y` are the angles to the side and up; -Z of the result points outwards.
static func _on(radii: Vector3, x: float, y: float, turn: float) -> Transform3D:
	var way := Vector3(sin(x) * cos(y), sin(y), -cos(x) * cos(y))
	return Transform3D(Basis.looking_at((way / radii).normalized()) * Basis(Vector3.BACK, turn), way * radii)
