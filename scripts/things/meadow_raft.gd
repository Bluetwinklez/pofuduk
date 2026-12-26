extends "res://scripts/things/moving_platform.gd"
## The moving platform of the meadow: a raft of planks that hangs on four leaf blades. Looks only.

const MeadowParts := preload("res://scripts/levels/parts_meadow.gd")


func _build_visual() -> Node3D:
	var pieces: Array[Array] = []
	for i in 6:
		pieces.append([Parts.box(Vector3(SIZE.x / 6.0 - 0.05, 0.16, SIZE.z)), &"wood" if i % 3 != 1 else &"wood_dark", Parts.at(Vector3((i - 2.5) * SIZE.x / 6.0, -0.08, 0))])
	for side: float in [-1.0, 1.0]:
		pieces.append([Parts.box(Vector3(SIZE.x + 0.1, 0.22, 0.3)), &"wood_dark", Parts.at(Vector3(0, -0.27, side * 1.5))])
		for end: float in [-1.0, 1.0]:
			pieces.append([Parts.cylinder(0.11, 0.13, 0.5, 6), &"wood_dark", Parts.at(Vector3(side * 1.93, -0.02, end * 1.93))])
			pieces.append([Parts.ball(0.17, 6), &"red", Parts.at(Vector3(side * 1.93, 0.28, end * 1.93))])
	pieces.append([Parts.cylinder(0.1, 0.16, 0.7, 6), &"wood_dark", Parts.at(Vector3(0, -0.7, 0))])
	for i in 4:
		pieces.append([Parts.box(Vector3(0.55, 0.05, 1.5)), &"leaf", Transform3D(Basis(Vector3.UP, i * PI / 2) * Basis(Vector3.BACK, 0.35), Basis(Vector3.UP, i * PI / 2) * Vector3(0, -1.0, 0.95))])
	var look := MeshInstance3D.new()
	look.mesh = MeadowParts.smooth(Parts.merge(pieces))
	return look
