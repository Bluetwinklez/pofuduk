extends RefCounted
## A snow floe east of the summit. The bridge clears the final wind column below.

const Parts := preload("res://scripts/level_parts.gd")
const SnowParts := preload("res://scripts/levels/parts_snow.gd")
const BossScript := preload("res://scripts/things/boss_snow.gd")
const PillarsScript := preload("res://scripts/things/ice_pillars.gd")
const LockScript := preload("res://scripts/things/goal_lock.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")

const CENTER := Vector3(44.5, 37, -146.5)
const RADIUS := 10.5
const PORCH := Vector3(30.0, 37.02, -146.5)
const LANDING := Vector3(23, 37, -146.5)
const ENTRY := CENTER + Vector3.LEFT * 11.0


static func build(level: Node3D, goal: Area3D, order: int) -> Node3D:
	_ground(level)
	var places: Array[Vector3] = []
	for x: float in [-4.4, 4.4]:
		for z: float in [-4.4, 4.4]:
			places.append(CENTER + Vector3(x, 0, z))
	var pillars := PillarsScript.new()
	pillars.name = "Pillars"
	pillars.setup(CENTER, places)
	level.add_child(pillars)

	var flag := CheckpointScript.new()
	flag.order = order
	level._put(flag, "Checkpoint%d" % (order + 1), PORCH, -90.0)
	var boss := BossScript.new()
	boss.name = "Boss"
	boss.pillars = pillars
	boss.setup("snow", CENTER, RADIUS, flag)
	boss.home_yaw = PI / 2.0
	level.add_child(boss)

	var lock := LockScript.new()
	lock.setup(goal, _bud(), "Tostop yuvayı buzla kapattı! Buz köprüsünden yanına git.")
	level.add_child(lock)
	boss.beaten.connect(lock.open)
	return boss


static func _ground(level: Node3D) -> void:
	var parts := SnowParts.new(level, "SnowArena")
	var rim := RADIUS + 1.5
	var floor_shape := CylinderShape3D.new()
	floor_shape.radius = rim - 0.08
	floor_shape.height = 3.4
	parts._solid._add_shape(floor_shape, CENTER + Vector3.DOWN * 1.7)
	parts._look(Parts.cylinder(rim, rim * 0.96, 0.48, 28), &"snow_smooth",
		Parts.at(CENTER + Vector3.DOWN * 0.24))
	parts._look(Parts.cylinder(rim * 0.96, rim * 0.61, 3.2, 28), &"rock_dark",
		Parts.at(CENTER + Vector3.DOWN * 2.08))
	# The slightly raised deck overlaps both floors without coplanar faces.
	var size := Vector3(12.0, 0.65, 3.6)
	var deck := Vector3(28.3, PORCH.y - size.y * 0.5, PORCH.z)
	parts._solid.solid_box(deck, size)
	parts._look(Parts.box(Vector3(size.x, 0.22, size.z)), &"snow_smooth", Parts.at(deck + Vector3.UP * 0.215))
	parts._look(Parts.box(Vector3(size.x - 0.08, 0.43, size.z - 0.08)), &"rock", Parts.at(deck + Vector3.DOWN * 0.11))
	for side: float in [-1.0, 1.0]:
		var rail := deck + Vector3(0, 0.52, side * 1.68)
		var rail_size := Vector3(size.x, 0.39, 0.24)
		parts._solid.solid_box(rail, rail_size)
		parts._look(Parts.box(rail_size), &"snow_shade", Parts.at(rail))
	var wall_radius := RADIUS + 0.75
	for i in range(1, 20):
		var out := Vector3.LEFT.rotated(Vector3.UP, TAU * i / 20.0)
		var size_wall := Vector3(TAU * wall_radius / 20.0 + 0.25, 0.12, 0.68)
		var spot := CENTER + out * wall_radius
		var yaw := atan2(out.x, out.z)
		parts._look(Parts.box(size_wall), &"snow_shade", Parts.at(spot, Vector3.ONE, Vector3(0, yaw, 0)))
	parts.finish()


static func _bud() -> ArrayMesh:
	var pieces: Array[Array] = []
	for i in 8:
		var angle := TAU * i / 8.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var height := 3.6 + 0.5 * (i % 2)
		var turn := Basis(Quaternion(Vector3.UP, (Vector3.UP - out * 0.42).normalized()))
		pieces.append([Parts.cylinder(0.0, 1.05, height, 5), &"ice" if i % 2 else &"icicle",
			Transform3D(turn, out * 1.75 + turn * Vector3.UP * height * 0.5)])
	return SnowParts.merge(pieces)
