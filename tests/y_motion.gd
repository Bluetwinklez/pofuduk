extends Node
## Follow-through of ears, tail, cape and hat: rest within a second, limits under wild input, the
## same movement at 30, 60 and 120 steps a second, and on the real player: nothing moves while hidden.

const Motion := preload("res://scripts/limb_motion.gd")
const PlayerScript := preload("res://scripts/player.gd")
const KINDS: Array[StringName] = [&"Tail", &"Ear", &"Arm", &"Cape", &"Hat"]

var _fails := 0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	_test_rest()
	_test_limits()
	_test_rates()
	_test_direction()
	await _test_player()
	await _test_piercing()
	Game.save = saved
	Game._save()
	print("RESULT y_motion: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1


func _limb(kind: StringName, side := 0.0) -> Motion.Limb:
	var limb := Motion.Limb.new()
	limb.side = side
	limb.setup(kind)
	return limb


## A run, a jump with its landing, a sharp turn and a stop. Returns [velocity, turning, on ground].
func _story(t: float) -> Array:
	var speed := 7.0 * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(2.6, 2.8, t))
	var up := 12.0 - 30.0 * (t - 0.6) if t > 0.6 and t < 1.4 else 0.0
	var turn := 10.0 * sin(PI * clampf((t - 1.9) / 0.3, 0.0, 1.0))
	return [Vector3(0, up, -speed), turn, up == 0.0]


func _play(kind: StringName, side: float, rate: int) -> PackedVector2Array:
	var limb := _limb(kind, side)
	var drive := Motion.Drive.new()
	var path := PackedVector2Array()
	for i in range(1, rate * 4 + 1):
		var now := _story(float(i) / rate)
		drive.read(Basis.IDENTITY, now[0], now[1], now[2])
		limb.advance(drive, 0.0, 0.0, 1.0 / rate)
		if i % (rate / 30) == 0:
			path.append(Vector2(limb.bend_angle(), limb.swing_angle()))
	return path


func _test_rest() -> void:
	for kind in KINDS:
		var limb := _limb(kind, 1.0 if kind == &"Ear" or kind == &"Arm" else 0.0)
		var drive := Motion.Drive.new()
		drive.read(Basis.IDENTITY, Vector3(3, -20, -9), 12.0, false)
		for i in 30:
			limb.advance(drive, 0.0, 0.0, 1.0 / 60.0)
		drive.read(Basis.IDENTITY, Vector3.ZERO, 0.0, true)
		var most := 0.0
		var signs := 0
		for i in 60:
			limb.advance(drive, 0.0, 0.0, 1.0 / 60.0)
			drive.read(Basis.IDENTITY, Vector3.ZERO, 0.0, true)
			most = maxf(most, absf(limb.bend_angle()) + absf(limb.swing_angle()))
			signs |= 1 if limb.bend.x > 0.01 else 2 if limb.bend.x < -0.01 else 0
		var left := absf(limb.bend.x) + absf(limb.swing.x)
		_check(left < 0.01 and (most > 0.02 or kind == &"Arm"), "%s: swings %.3f, 1 s later %.4f" % [kind, most, left])
		if kind == &"Tail" or kind == &"Ear":
			_check(signs == 3, "%s overshoots before it rests" % kind)


func _test_limits() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for kind in KINDS:
		for side: float in ([-1.0, 1.0] if kind == &"Ear" or kind == &"Arm" else [0.0]):
			var spec: Dictionary = Motion.KINDS[kind]
			var limb := _limb(kind, side)
			var drive := Motion.Drive.new()
			var bends := Vector2(INF, -INF)
			var swings := Vector2(INF, -INF)
			var finite := true
			for i in 20000:
				var velocity := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)) * pow(10.0, random.randf_range(0, 4))
				drive.read(Basis(Vector3.UP, random.randf() * TAU), velocity, random.randf_range(-200, 200), i % 3 == 0)
				limb.advance(drive, 0.0, 0.0, random.randf_range(0.0, 0.2))
				finite = finite and limb.pose().is_finite()
				bends = Vector2(minf(bends.x, limb.bend_angle()), maxf(bends.y, limb.bend_angle()))
				swings = Vector2(minf(swings.x, limb.swing_angle()), maxf(swings.y, limb.swing_angle()))
			var inward: float = swings.y if side > 0.0 else -swings.x
			_check(finite and bends.x >= spec.low and bends.y <= spec.high and maxf(-swings.x, swings.y) <= spec.swing and inward <= spec["in"] + 0.0001,
					"%s %+d: bend %.2f to %.2f, swing %.2f to %.2f" % [kind, side, bends.x, bends.y, swings.x, swings.y])
			drive.read(Basis.IDENTITY, Vector3.ZERO, 0.0, true)
			for i in 61:
				limb.advance(drive, 0.0, 0.0, 1.0 / 60.0)
				drive.read(Basis.IDENTITY, Vector3.ZERO, 0.0, true)
			_check(absf(limb.bend_angle()) < 0.02 and absf(limb.swing_angle()) < 0.02, "%s %+d: at rest 1 s after it: %.4f, %.4f" % [kind, side, limb.bend_angle(), limb.swing_angle()])


func _test_rates() -> void:
	for kind in KINDS:
		var side := 1.0 if kind == &"Ear" or kind == &"Arm" else 0.0
		var fine := _play(kind, side, 120)
		var span := 0.0
		for point in fine:
			span = maxf(span, maxf(absf(point.x), absf(point.y)))
		var worst := {}
		for rate: int in [30, 60]:
			var path := _play(kind, side, rate)
			worst[rate] = 0.0
			for i in path.size():
				# The story is only known at the steps: a jolt may come up to one step late.
				var near := INF
				for k in [-1, 0, 1]:
					if i + k >= 0 and i + k < fine.size():
						near = minf(near, path[i].distance_to(fine[i + k]))
				worst[rate] = maxf(worst[rate], near)
		_check(worst[60] <= 0.05 * span + 0.004 and worst[30] <= 0.15 * span + 0.008, "%s: largest swing %.3f, off by %.3f at 60 and %.3f at 30 steps" % [kind, span, worst[60], worst[30]])
	# The spring itself, with a goal that moves evenly: exact at every step length.
	var ends: Array[Vector2] = []
	for rate: int in [30, 60, 120]:
		var state := Vector2(0.4, -3.0)
		for i in rate:
			state = Motion.Limb.follow(state, float(i) / rate, float(i + 1) / rate, 0.0, 3.2, 0.45, 1.0 / rate)
		ends.append(state)
	_check(ends[0].distance_to(ends[2]) < 0.0001 and ends[1].distance_to(ends[2]) < 0.0001, "moving goal: the same after 30, 60 and 120 steps: %s" % [ends])


func _test_direction() -> void:
	var gains := {"jump": Vector3(0, 12, 0), "start": Vector3(0, 0, -7), "right": Vector3(7, 0, 0)}
	for name: String in gains:
		var ear := _limb(&"Ear", 1.0)
		var tail := _limb(&"Tail")
		var drive := Motion.Drive.new()
		for i in 4:
			drive.read(Basis.IDENTITY, gains[name], 0.0, name != "jump")
			for limb: Motion.Limb in [ear, tail]:
				limb.advance(drive, 0.0, 0.0, 1.0 / 60.0)
		var ear_tip := ear.pose() * Vector3.UP
		var tail_tip := tail.pose() * Vector3.BACK
		match name:
			"jump": _check(ear_tip.z > 0.05 and tail_tip.y < -0.05, "jump: ears fold back, tail stays below")
			"start": _check(ear_tip.z > 0.03, "start: ears stay behind")
			"right": _check(ear_tip.x < -0.01 and tail_tip.x < -0.03, "to the right: both stay on the left")
	var cape := _limb(&"Cape")
	var drive := Motion.Drive.new()
	for i in 60:
		drive.read(Basis.IDENTITY, Vector3(0, 0, -7), 0.0, true)
		cape.advance(drive, 0.0, 0.0, 1.0 / 60.0)
	var hem := cape.pose() * Vector3(0, -0.4, 0)
	_check(hem.z > 0.08 and hem.y > -0.4 and (cape.pose() * Vector3(0, 0, -0.2)).is_equal_approx(Vector3(0, 0, -0.2)), "cape at full speed: hem %.2f m back, collar in place" % hem.z)


func _test_player() -> void:
	Game.save.merge({"character": "fox", "hat": "cap", "hats": ["cap"], "back": "cape", "accs": ["cape"]}, true)
	Game.save.levels = {"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7},
			"snow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}}
	Game.reset_run()
	Game.kill_y = -50.0
	var ground := StaticBody3D.new()
	var node := CollisionShape3D.new()
	node.shape = BoxShape3D.new()
	node.shape.size = Vector3(200, 1, 200)
	node.position.y = -0.5
	ground.add_child(node)
	ground.collision_layer = Game.WORLD
	add_child(ground)
	var player: CharacterBody3D = PlayerScript.new()
	add_child(player)
	Game.start_level()
	await _ticks(60)
	_check(player._cape != null and player._hat != null and player._limbs.size() == 5, "fox: cape, hat and %d limbs" % player._limbs.size())
	var hat: Node3D = player._hat.node
	var hat_rest: Vector3 = player._hat.at
	_check(hat.position.distance_to(hat_rest) < 0.001, "the hat rests on the head")
	Input.action_press("move_forward")
	await _ticks(50)
	var cape: Node3D = player._cape.node
	var lift: float = player._cape.bend_angle()
	# The fox has a short way: its tail stands right behind the hem (room 0.2 of 0.7).
	_check(lift > 0.1 and lift < 0.141 and cape.position.is_equal_approx(player._cape_rest.origin), "running: cape lifted %.2f" % lift)
	Input.action_press("jump")
	await _ticks(30)
	Input.action_release("jump")
	var hop := 0.0
	for i in 60:
		await _ticks(1)
		hop = maxf(hop, hat.position.y - hat_rest.y)
		if hat.position.y < hat_rest.y - 0.0001:
			_check(false, "the hat sinks into the head")
	_check(hop > 0.01 and hop < 0.06, "landing: the hat hops %.3f m" % hop)
	Input.action_release("move_forward")
	await _ticks(60)
	# Hidden: not one transform is written.
	player._visual.get_parent().visible = false
	var tail: Node3D = player._limbs[0].node
	tail.rotation.x = 1.234
	await _ticks(10)
	_check(is_equal_approx(tail.rotation.x, 1.234), "a hidden model is left alone")
	player._visual.get_parent().visible = true
	await _ticks(2)
	_check(not is_equal_approx(tail.rotation.x, 1.234), "it moves again when shown")
	var began := Time.get_ticks_usec()
	for i in 1000:
		player._animate_limbs(1.0 / 60.0, 1.0)
	print("info  %.1f microseconds a tick for all limbs, cape and hat" % ((Time.get_ticks_usec() - began) / 1000.0))


## Every animal runs, jumps, lands and turns; meanwhile the corners of tail and ears that are inside
## the head or the hat are counted, against the number at rest.
func _test_piercing() -> void:
	for entry in Game.CHARACTERS:
		for worn: Array in [["", ""], ["cap", ""], ["cap", "cape"], ["wizard", "backpack"]]:
			Game.save.merge({"character": entry.id, "hat": worn[0], "hats": ["cap", "wizard"], "back": worn[1], "accs": ["cape", "backpack"]}, true)
			Game.reset_run()
			var player: CharacterBody3D = PlayerScript.new()
			add_child(player)
			Game.start_level()
			var pairs: Array[Array] = []
			var model: Node3D = player._model
			for pair: Array in [["Tail", "Head"], ["EarL", "Head/Hat"], ["EarR", "Head/Hat"]]:
				var part := model.get_node_or_null(pair[0]) as MeshInstance3D
				if part == null:
					part = model.get_node_or_null("Head/" + pair[0]) as MeshInstance3D
				var other := model.get_node_or_null(pair[1]) as MeshInstance3D
				if part and other and part.visible:
					pairs.append([pair[0], part, part.mesh.get_faces(), other, other.mesh.generate_triangle_mesh(), other.mesh.get_faces()])
			await _ticks(40)
			for pair in pairs:  # the check itself: the middle of the other thing is inside, a far point is not
				var middle: Vector3 = pair[3].mesh.get_aabb().get_center()
				if pair[3].name == "Head" and not (_is_inside(pair, middle) and not _is_inside(pair, middle + Vector3(3, 0, 0))):
					_check(false, "the check sees the middle of the head")
			var rest: Array = pairs.map(_inside)
			var most: Array = rest.duplicate()
			for step: Array in [["move_forward", 30], ["jump", 45], ["move_right", 20], ["move_back", 20], ["jump", 45], ["move_left", 20]]:
				Input.action_press(step[0])
				if step[0] != "jump":
					for other: String in ["move_forward", "move_right", "move_back", "move_left"]:
						if other != step[0]:
							Input.action_release(other)
				for i: int in step[1]:
					await _ticks(1)
					if i % 3 == 0:
						for k in pairs.size():
							var now := _inside(pairs[k])
							most[k] = maxi(most[k], now)
				Input.action_release("jump")
			for other: String in ["move_forward", "move_right", "move_back", "move_left"]:
				Input.action_release(other)
			for k in pairs.size():
				# Ears stand in the hat already at rest; a few corners more stay hidden under its brim.
				_check(most[k] <= rest[k] + (3 if pairs[k][0] == "Tail" else 15), "%s %s: %s in %s, of 300 corners %d at rest, %d in motion" % [entry.id, worn, pairs[k][0], pairs[k][3].name, rest[k], most[k]])
			player.free()


## Of 300 corners spread over the part, those inside the other mesh: a ray from there meets its back.
func _inside(pair: Array) -> int:
	var corners: PackedVector3Array = pair[2]
	var to_other: Transform3D = pair[3].global_transform.affine_inverse() * pair[1].global_transform
	var box: AABB = pair[3].mesh.get_aabb()
	var count := 0
	for i in 300:
		var from := to_other * corners[i * corners.size() / 300]
		if box.has_point(from) and _is_inside(pair, from):
			count += 1
	return count


func _is_inside(pair: Array, from: Vector3) -> bool:
	var mesh: TriangleMesh = pair[4]
	var faces: PackedVector3Array = pair[5]
	for ray: Vector3 in [Vector3(0.1, 0.97, 0.2), Vector3(-0.3, 0.2, 0.9), Vector3(0.9, 0.1, -0.3)]:
		var hit := mesh.intersect_ray(from, ray.normalized())
		if hit.is_empty():
			return false
		var at: int = hit.face_index * 3
		# Front faces run clockwise.
		var outward := (faces[at + 2] - faces[at]).cross(faces[at + 1] - faces[at])
		if outward.dot(ray) <= 0.0:
			return false
	return true


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
