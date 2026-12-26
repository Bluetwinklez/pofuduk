extends RefCounted
## The things to wear that a full page of the sticker album gives (scripts/album.gd). They are put
## together here from simple shapes; the places and sizes follow the rules in player_model.gd.

const NAMES: Array[String] = ["hat_nest", "acc_medal"]


## `part` is an empty Part of player_model.gd.
static func build(model_name: String, part: RefCounted) -> void:
	if model_name == "hat_nest":
		_nest(part)
	else:
		_medal(part)


## A nest of twigs with two eggs and a small bird that looks ahead.
static func _nest(part: RefCounted) -> void:
	var twig := Color(0.63, 0.42, 0.24)
	var dark := Color(0.47, 0.3, 0.17)
	_ring(part, Vector3(0, 0.05, 0), 0.245, 0.08, dark, Vector3(0.05, 0, 0.04), 12)
	_ring(part, Vector3(0, 0.12, 0), 0.262, 0.07, twig, Vector3(-0.05, 0, -0.06), 12)
	_disc(part, Vector3(0, 0.08, 0), 0.24, 0.04, dark, 8, Vector3.ZERO)
	for i in 6:
		var angle := TAU * i / 6.0 + 0.2
		var out := Vector3(cos(angle), 0, sin(angle))
		part.box(out * 0.285 + Vector3.UP * (0.07 + 0.045 * (i % 3)), Vector3(0.022, 0.2, 0.022),
				[twig.lightened(0.25), dark, twig][i % 3], Vector3(0.35 * (i % 2), -angle, 1.1 + 0.25 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		part.ball(Vector3(side * 0.13, 0.17, 0.08), Vector3(0.13, 0.16, 0.13), Color(0.62, 0.88, 0.93), Vector3(0.3, 0, side * -0.3), 6)
	var blue := Color(0.3, 0.6, 0.95)
	part.ball(Vector3(0, 0.22, -0.05), Vector3(0.21, 0.19, 0.23), blue, Vector3.ZERO, 8)
	part.ball(Vector3(0, 0.345, -0.09), Vector3(0.17, 0.16, 0.17), blue, Vector3.ZERO, 8)
	part.ball(Vector3(0, 0.33, -0.18), Vector3(0.05, 0.04, 0.09), Color(1.0, 0.66, 0.15), Vector3.ZERO, 4)
	for side: float in [-1.0, 1.0]:
		part.box(Vector3(side * 0.047, 0.365, -0.163), Vector3(0.026, 0.032, 0.014), Color(0.13, 0.09, 0.14), Vector3(0, side * -0.4, 0))
		part.ball(Vector3(side * 0.105, 0.23, -0.03), Vector3(0.05, 0.12, 0.16), blue.darkened(0.2), Vector3(0.3, 0, side * 0.2), 4)


## A gold medal with a star on a red and white ribbon round the neck.
static func _medal(part: RefCounted) -> void:
	var red := Color(0.93, 0.27, 0.32)
	var gold := Color(1.0, 0.78, 0.2)
	_ring(part, Vector3(0, 0.0, 0), 0.235, 0.055, red, Vector3(0.16, 0, 0), 16)
	_ring(part, Vector3(0, 0.032, 0), 0.232, 0.032, Color(1.0, 0.97, 0.9), Vector3(0.16, 0, 0), 16)
	for side: float in [-1.0, 1.0]:
		part.box(Vector3(side * 0.035, -0.075, -0.262), Vector3(0.05, 0.1, 0.018), red, Vector3(0.12, 0, side * -0.4))
	var facing := Vector3(PI / 2.0, 0, 0)
	_disc(part, Vector3(0, -0.165, -0.287), 0.092, 0.035, gold.darkened(0.22), 14, facing)
	_disc(part, Vector3(0, -0.165, -0.297), 0.074, 0.035, gold, 14, facing)
	for i in 5:
		var angle := TAU * i / 5.0
		part.ball(Vector3(sin(angle) * 0.026, -0.165 + cos(angle) * 0.026, -0.316), Vector3(0.024, 0.052, 0.014),
				Color(1.0, 0.97, 0.82), Vector3(0, 0, -angle), 4)


static func _ring(part: RefCounted, at: Vector3, radius: float, thick: float, color: Color, turn: Vector3, corners: int) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick * 0.5
	mesh.outer_radius = radius + thick * 0.5
	mesh.rings = corners
	mesh.ring_segments = 4
	part._add(mesh, at, Vector3.ONE, color, turn)


static func _disc(part: RefCounted, at: Vector3, radius: float, thick: float, color: Color, corners: int, turn: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thick
	mesh.radial_segments = corners
	mesh.rings = 0
	part._add(mesh, at, Vector3.ONE, color, turn)
