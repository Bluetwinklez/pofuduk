extends "res://tests/palm_bot.gd"

const Land := LevelScript.Land
const WIDTH := 2.2


func _ready() -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = "palm"
	Game.in_hub = false
	Game.brave = false
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.position = LevelScript.SPAWN
	add_child(_p)
	Game.start_level()
	await _ticks(5)
	for raft: Raft in _level.rafts:
		raft.running = false
	for i in 6:
		await _dock(i, false)
		await _dock(i, true)
	_release()
	print("RESULT z_dock: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(1, _fails))


func _clip(poly: Array[Vector3], axis: int, limit: float, sign_dir: float) -> Array[Vector3]:
	var cut: Array[Vector3] = []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := (a[axis] - limit) * sign_dir
		var db := (b[axis] - limit) * sign_dir
		if da >= 0:
			cut.append(a)
		if (da >= 0) != (db >= 0):
			cut.append(a.lerp(b, da / (da - db)))
	return cut


func _dock(index: int, arrival: bool) -> void:
	var raft: Raft = _level.rafts[index]
	var end := raft.point_b if arrival else raft.point_a
	var side := 1.0 if arrival else -1.0
	var bank := index + int(arrival and index > 0)
	var top: Vector3 = LevelScript.BANKS[bank]
	var depth := 20.0 if bank == 0 else (34.0 if bank == 1 else (52.0 if bank == 6 else 36.0))
	var rim := Land.merge_convex(Land.bank_shore_pieces(top, depth, bank))
	var mesh := Land._cliff(rim, top.y, 4.4 if bank == 0 else 7.4,
		&"lava" if bank == 5 else &"grass", Land._bounds(rim).get_center().y, 10 + bank * 7)
	if index == 0 and not arrival:
		var beach := LevelScript.Parts.new(self, "TestBeach")
		beach.beach()
		rim = beach._grounds.back()[0]
		mesh = Land._cliff(rim, 1.2, 4.4, &"grass", Land._bounds(rim).get_center().y, 3)
		beach._root.queue_free()
	var section := "Beach" if index == 0 and not arrival else "Bank%d" % bank
	var looks: MeshInstance3D = _level.get_node(section + "/Looks")
	var cliff_points := {}
	for point in mesh.get_faces():
		cliff_points[point] = true
	var faces := looks.mesh.get_faces()
	var nearby: Array[Vector3] = []
	var water := -1.1 if index == 0 else end.y - 0.72
	var reach := -INF
	var bands: Array[float] = [-INF, -INF, -INF, -INF]
	var heights: Array[float] = [water, end.y, end.y + 1.0, end.y + 2.0, end.y + 2.5]
	var edge := -INF
	var mouth := -INF
	var label := "%d%s" % [index, "B" if arrival else "A"]
	for j in range(0, faces.size(), 3):
		var tri: Array[Vector3] = [faces[j], faces[j + 1], faces[j + 2]]
		if not cliff_points.has(tri[0]) or not cliff_points.has(tri[1]) or not cliff_points.has(tri[2]):
			continue
		if absf(tri[0].x - end.x) > 10 or absf(tri[0].z - end.z) > 10:
			continue
		nearby.append_array(tri)
		var strip := _clip(_clip(tri, 0, end.x - WIDTH, 1), 0, end.x + WIDTH, -1)
		for band in bands.size():
			for p in _clip(_clip(strip, 1, heights[band], 1), 1, heights[band + 1], -1):
				bands[band] = maxf(bands[band], side * (p.z - end.z))
				reach = maxf(reach, bands[band])
		var deck := _clip(_clip(strip, 0, end.x - 2, 1), 0, end.x + 2, -1)
		for p in _clip(_clip(deck, 1, end.y - 0.5, 1), 1, end.y, -1):
			edge = maxf(edge, side * (p.z - end.z))
		for p in _clip(_clip(strip, 1, end.y, 1), 1, end.y + 0.22, -1):
			mouth = maxf(mouth, side * (p.z - end.z))
	if index == 0 and arrival:
		# The shore is below the deck. Check its walkable lip.
		for j in rim.size():
			var a := rim[j]
			var b := rim[(j + 1) % rim.size()]
			if a.x * b.x <= 0 and a.x != b.x:
				edge = maxf(edge, lerpf(a.y, b.y, -a.x / (b.x - a.x)) - end.z)
	var gap := -2.0 - edge
	_check(not nearby.is_empty(), label + " rendered cliff")
	if arrival:
		print("BANDS ", label, " ", bands.map(func(value: float) -> float: return end.z + value))
	print("DOCK %s z %.3f water %.3f extent %.4f gap %.4f mouth %.4f" % [
		label, end.z, water, end.z + side * reach, gap, -mouth - 1.4])
	_check(gap >= 0.1 and gap <= 0.4, label + " deck clearance")
	if arrival and raft.vent:
		_check(mouth < -1.4, label + " vent clearance")
	raft.position = end
	await _ticks(3)
	if not arrival or index == 0:
		var start := end if arrival else end + Vector3.BACK * 3.0
		await _put(start)
		_steer(Vector3.FORWARD)
		for tick in 60:
			await _ticks(1)
			if _p.is_on_floor() and _p.position.z < end.z - (3.0 if arrival else -1.0):
				break
		_check(_p.is_on_floor() and _p.position.z < end.z - (3.0 if arrival else -1.0),
			"%s walk at %s floor %s" % [label, _p.position, _p.is_on_floor()])
	var worst := 0.0
	for jump in [false, true]:
		for angle: float in [-0.65, -0.32, 0.0, 0.32, 0.65]:
			await _put(end)
			_steer(Vector3.FORWARD.rotated(Vector3.UP, angle) * side)
			if jump:
				Input.action_press("jump")
			for tick in 48:
				await _ticks(1)
				if tick == 10:
					Input.action_release("jump")
				for h: float in [0.4, 0.55, 0.7]:
					var center := _p.position + Vector3.UP * h
					for j in range(0, nearby.size(), 3):
						var a := nearby[j]
						var b := nearby[j + 1]
						var c := nearby[j + 2]
						var plane := Plane(a, b, c)
						var projected := plane.project(center)
						if (b - a).cross(projected - a).dot((b - a).cross(c - a)) >= 0 and \
								(c - b).cross(projected - b).dot((c - b).cross(a - b)) >= 0 and \
								(a - c).cross(projected - c).dot((a - c).cross(b - c)) >= 0:
							worst = maxf(worst, 0.4 - center.distance_to(projected))
						else:
							for edge_index in 3:
								var point := Geometry3D.get_closest_point_to_segment(center, nearby[j + edge_index], nearby[j + (edge_index + 1) % 3])
								worst = maxf(worst, 0.4 - center.distance_to(point))
	_check(worst <= 0.15, "%s penetration %.4f" % [label, worst])

