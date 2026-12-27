extends RefCounted
## A storm court off the west side of the castle, built in the same lilac stone.

const Parts := preload("res://scripts/level_parts.gd")
const SkyParts := preload("res://scripts/levels/parts_sky.gd")
const BossScript := preload("res://scripts/things/boss_sky.gd")
const PadScript := preload("res://scripts/things/cloud_pad.gd")
const LockScript := preload("res://scripts/things/goal_lock.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")

const CENTER := Vector3(-34.5, 15, -160)
const RADIUS := 10.5
const PORCH := Vector3(-19.6, 15.02, -160)
const BEND := Vector3(-2.8, 15, -160.8)
const SIDE := Vector3(-8.5, 15, -162.6)
const BEFORE := Vector3(-12, 15, -160)
const ENTRY := CENTER + Vector3.RIGHT * 8.0
const PADS: Array[Vector3] = [CENTER + Vector3(0, 1.15, -5.4), CENTER + Vector3(0, 1.15, 5.4)]


static func build(level: Node3D, goal: Area3D, order: int) -> Node3D:
	_ground(level)
	var flag := CheckpointScript.new()
	flag.order = order
	level._put(flag, "Checkpoint%d" % (order + 1), PORCH, 90.0)
	var boss := BossScript.new()
	boss.name = "Boss"
	boss.setup("sky", CENTER, RADIUS, flag)
	boss.home_yaw = -PI / 2.0
	for i in PADS.size():
		var pad := PadScript.new()
		pad.name = "BossPad%d" % i
		pad.setup(PADS[i], 1.55)
		level.add_child(pad)
		for look: GeometryInstance3D in pad.find_children("*", "GeometryInstance3D", true, false):
			look.visibility_range_end = 44.0
			look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boss.pads.append(PADS[i])
	level.add_child(boss)

	var lock := LockScript.new()
	lock.setup(goal, _wrap(), "Somurt yuvayı bulutla sardı! Köprüden yanına git.")
	level.add_child(lock)
	boss.beaten.connect(lock.open)
	return boss


static func _ground(level: Node3D) -> void:
	var parts := SkyParts.new(level, "SkyStorm")
	var rim := RADIUS + 1.5
	# One flat court keeps the shared warning marks above the entire fighting surface.
	var floor_shape := CylinderShape3D.new()
	floor_shape.radius = rim - 0.08
	floor_shape.height = 2.4
	parts._add_shape(floor_shape, CENTER + Vector3.DOWN * 1.2)
	var body := SkyParts.far_shaft(rim, rim * 0.56, 3.6, 28, Color(SkyParts.LILAC, Parts.MODEL_ALPHA), false)
	parts._look(body, &"", Parts.at(CENTER + Vector3.DOWN * 1.8))
	parts.paint(Parts.cylinder(rim, rim, 0.10, 28), Color(SkyParts.CREAM, Parts.MODEL_ALPHA),
		Parts.at(CENTER + Vector3.DOWN * 0.045))
	var size := Vector3(10.5, 0.9, 4.8)
	var middle := Vector3(-19.1, PORCH.y - size.y * 0.5, PORCH.z)
	parts.solid_box(middle, size)
	parts.paint(Parts.box(size), Color(SkyParts.TILE, Parts.MODEL_ALPHA), Parts.at(middle))
	for side: float in [-1.0, 1.0]:
		var rail := middle + Vector3(0, 0.66, side * 2.25)
		var rail_size := Vector3(size.x, 0.42, 0.30)
		parts.solid_box(rail, rail_size)
		parts.paint(Parts.box(rail_size), Color(SkyParts.CREAM, Parts.MODEL_ALPHA), Parts.at(rail))
	for i in range(1, 20):
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 20.0)
		var size_wall := Vector3(3.55, 0.12, 0.68 if i % 2 else 0.95)
		var spot := CENTER + out * (RADIUS + 0.75)
		var yaw := atan2(out.x, out.z)
		parts.paint(Parts.box(size_wall), Color(SkyParts.LILAC, Parts.MODEL_ALPHA),
			Parts.at(spot, Vector3.ONE, Vector3(0, yaw, 0)))
	parts.finish()
	for look: GeometryInstance3D in level.get_node(^"SkyStorm").find_children("*", "GeometryInstance3D", true, false):
		look.visibility_range_end = 64.0


static func _wrap() -> ArrayMesh:
	var puff := SkyParts.shaded(Parts.ball(1.0, 7), Color("696184"), Color("b8aacb"))
	var pieces: Array[Array] = [[puff, &"", Parts.at(Vector3.UP * 2.05, Vector3(2.0, 1.55, 2.0))]]
	for i in 5:
		var angle := TAU * i / 5.0
		pieces.append([puff, &"", Parts.at(Vector3(sin(angle) * 1.46, 1.0, cos(angle) * 1.46),
			Vector3(1.2, 0.95, 1.2))])
	return Parts.merge(pieces)
