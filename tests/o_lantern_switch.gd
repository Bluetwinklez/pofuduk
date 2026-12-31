extends "res://tests/o_lantern_bot.gd"
## Rules of the lanterns: every kind of hit counts once, a platform never becomes solid around the
## player, and no state of the lanterns leaves him without a way on (search over all states).

const FieldScript := preload("res://scripts/things/lantern_field.gd")


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "lantern"
	Game.save.character = "chick"
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	await _ticks(20)
	Game.start_level()
	await _hits()
	await _never_inside()
	await _respawn_state()
	_never_stuck()
	Game.save = saved
	Game._save()
	print("RESULT lantern switch: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _hits() -> void:
	var field: Node3D = _level.field
	_check(field.lit and field.is_solid(0) and not field.is_solid(1), "lit at the start: amber solid, moon not")
	await _put(Vector3(1.6, 0, -1.4))
	_check(await _strike_lantern(0) and not field.lit and field.is_solid(1) and not field.is_solid(0), "attack: moon solid, amber not")
	for i in field.platforms.size():
		if field.is_solid(i) != field.wanted(i):
			_check(false, "platform %d follows its lanterns" % i)
	# Pound beside the lantern.
	await _put(Vector3(1.4, 0, -1.6))
	var before: int = field.switches
	Input.action_press("jump")
	await _ticks(12)
	Input.action_press("roll")
	await _ticks(4)
	_release()
	await _ticks(50)
	_check(field.switches == before + 1, "pound switches once")
	# Roll into it.
	await _put(Vector3(-1.4, 0, -1.6))
	before = field.switches
	Input.action_press("move_right")
	await _ticks(2)
	Input.action_press("roll")
	await _ticks(3)
	Input.action_release("roll")
	await _ticks(40)
	_release()
	_check(field.switches == before + 1, "roll switches once")
	# Two different lanterns in one moment are one swing.
	before = field.switches
	field.switch(0)
	field.switch(1)
	_check(field.switches == before + 1, "a second hit at once does not switch back")
	await _ticks(30)


## The body (0.3 m of it) reaches into the drawn stone.
func _near_stone(rim: PackedVector2Array, point: Vector2) -> bool:
	if Geometry2D.is_point_in_polygon(point, rim):
		return true
	for i in rim.size():
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, rim[i - 1], rim[i])) < 0.3:
			return true
	return false


## Players at many heights and offsets while the platforms come: he is never caught in one.
func _never_inside() -> void:
	var field: Node3D = _level.field
	var caught := 0
	var waited := 0
	var tries := 0
	for index: int in [3, 6]:  # one of each kind, over nothing
		var top: Vector3 = LevelScript.PLATFORMS[index][0]
		var kind: StringName = LevelScript.PLATFORMS[index][1]
		for side: Vector3 in [Vector3.ZERO, Vector3(1.0, 0, 0), Vector3(1.7, 0, 0), Vector3(1.3, 0, 1.3), Vector3(0, 0, -1.9)]:
			for high: float in [0.4, 0.0, -0.2, -0.5, -0.9, -1.4, -1.9]:
				tries += 1
				if field.wanted(index):
					field._rest = 0.0
					field.switch(0)
				await _ticks(2)
				_release()
				Game.hearts = 3
				Game.kill_y = -50.0
				_p.velocity = Vector3.UP * (4.0 if high < 0.0 else 0.0)
				_p.global_position = top + side + Vector3.UP * high
				field._rest = 0.0
				field.switch(0)
				if not field.is_solid(index):
					waited += 1
				for tick in 50:
					await _ticks(1)
					if not field.is_solid(index):
						continue
					var offset: Vector3 = _p.global_position - top
					var near := _near_stone(field._amber_outline, Vector2(offset.x, offset.z)) if kind == &"amber" else Vector2(offset.x, offset.z).length() < 1.7 + 0.3
					# On the very rim the round foot rests up to 0.15 m lower: he stands on the stone, not in it.
					var on_rim := kind == &"amber" and not Geometry2D.is_point_in_polygon(Vector2(offset.x, offset.z), field._amber_outline)
					if near and offset.y < (-0.2 if on_rim else -0.08) and offset.y > -0.4 - 1.0:
						caught += 1
						print("  caught: platform %d side %s high %.1f at %s" % [index, side, high, offset])
						break
	_check(caught == 0, "never solid around the player: %d tries, %d of them had to wait" % [tries, waited])
	_check(waited >= 10, "the waiting was tested")
	# Standing where it comes, he falls out of it and then it is there.
	await _ticks(60)
	for index: int in [3, 6]:
		_check(field.is_solid(index) == field.wanted(index), "platform %d is what the lanterns say afterwards" % index)
	Input.action_release("jump")


func _respawn_state() -> void:
	for i in LevelScript.CHECKPOINTS.size():
		var place: Vector3 = LevelScript.CHECKPOINTS[i][0]
		var near := INF
		for lantern in LevelScript.LANTERNS:
			if not lantern[1] and absf(lantern[0].y - place.y) < 0.1:
				near = minf(near, place.distance_to(lantern[0]))
		_check(near < 8.0, "checkpoint %d has a lantern on its ground, %.1f m away" % [i + 1, near])


# --- Never stuck ----------------------------------------------------------------------------------

var _places: Array[Dictionary] = []


## Half width of a place in this direction.
func _extent(place: Dictionary, dir: Vector2) -> float:
	match place.kind:
		"island":
			return pow(pow(absf(dir.x / place.rx), 4.0) + pow(absf(dir.y / place.rz), 4.0), -0.25)
		"square":
			return minf(place.rx / maxf(absf(dir.x), 0.001), place.rz / maxf(absf(dir.y), 0.001))
	return place.rx


## A plain jump: gap up to 3.5 m, 2 m up; a low bounce from a mushroom is as far and a little higher.
func _reaches(from: Dictionary, to: Dictionary) -> bool:
	if to.at.y - from.at.y > 2.0 or (from.kind == "cap" and to.at.y - from.at.y > 1.95):
		return false
	# Both from the middle and straight across, so that long shores count too.
	var best := INF
	for aim: Vector2 in [Vector2(from.at.x, from.at.z), Vector2(to.at.x, clampf(from.at.z, to.at.z - to.rz * 0.6, to.at.z + to.rz * 0.6)), Vector2(clampf(from.at.x, to.at.x - to.rx * 0.6, to.at.x + to.rx * 0.6), to.at.z)]:
		var start := Vector2(from.at.x, from.at.z)
		var goal := aim if aim != start else Vector2(to.at.x, to.at.z)
		var way := goal - start
		if way.length() < 0.01:
			return true
		var dir := way.normalized()
		var far := Vector2(to.at.x, to.at.z) - start
		best = minf(best, far.length() - _extent(from, far.normalized()) - _extent(to, far.normalized()))
		best = minf(best, way.length() - _extent(from, dir)) if goal != Vector2(to.at.x, to.at.z) else best
	return best <= 3.5


func _never_stuck() -> void:
	for key: String in LevelScript.ISLANDS:
		var island: Array = LevelScript.ISLANDS[key]
		_places.append({"name": key, "kind": "island", "at": island[0], "rx": island[1], "rz": island[2], "set": &"", "lantern": false})
	_places.append({"name": "bridge", "kind": "square", "at": LevelScript.BRIDGE[0], "rx": LevelScript.BRIDGE[1] * 0.5, "rz": LevelScript.BRIDGE[2] * 0.5, "set": &"", "lantern": false})
	for i in 3:
		_places.append({"name": "mushroom %d" % i, "kind": "cap", "at": LevelScript.CAPS[i][0], "rx": LevelScript.CAPS[i][1], "rz": LevelScript.CAPS[i][1], "set": &"", "lantern": false})
	for i in LevelScript.PLATES.size():
		_places.append({"name": "plate %d" % i, "kind": "square", "at": LevelScript.PLATES[i], "rx": 1.5, "rz": 1.5, "set": &"", "lantern": false})
	var first := _places.size()
	for i in LevelScript.PLATFORMS.size():
		var entry: Array = LevelScript.PLATFORMS[i]
		var amber: bool = entry[1] == &"amber"
		_places.append({"name": "platform %d" % i, "kind": "square" if amber else "disc", "at": entry[0], "rx": 1.5 if amber else 1.7, "rz": 1.5 if amber else 1.7, "set": entry[1], "lantern": false})
	for lantern in LevelScript.LANTERNS:
		for place in _places:
			if not lantern[1] and place.set == &"" and absf(place.at.y - lantern[0].y) < 0.05 and absf(place.at.x - lantern[0].x) < place.rx and absf(place.at.z - lantern[0].z) < place.rz:
				place.lantern = true
	# Every state is a place and whether the lanterns are lit.
	var ways := {}
	for a in _places.size():
		for lit: bool in [true, false]:
			var from := _places[a]
			var next: Array[Vector2i] = []
			if from.set == &"" or (from.set == &"amber") == lit:
				if from.lantern:
					next.append(Vector2i(a, int(not lit)))
				for b in _places.size():
					if b != a and (_places[b].set == &"" or (_places[b].set == &"amber") == lit) and _reaches(from, _places[b]):
						next.append(Vector2i(b, int(lit)))
				# The floating lantern between these two.
				if a == first + 19:
					next.append(Vector2i(first + 20, 0))
				if a == first + 20:
					next.append(Vector2i(first + 19, 1))
			ways[Vector2i(a, int(lit))] = next
	var names := _places.map(func(place: Dictionary) -> String: return place.name)
	var seen := _spread(ways, [Vector2i(names.find("start"), 1)])
	var reached := {}
	for state: Vector2i in seen:
		reached[state.x] = true
	_check(reached.size() == _places.size(), "every place can be reached: %d of %d" % [reached.size(), _places.size()])
	for i in _places.size():
		if not reached.has(i):
			print("  not reached: ", _places[i].name)
	# Backwards from the goal.
	var back := {}
	for state: Vector2i in ways:
		back.get_or_add(state, [])
		for to: Vector2i in ways[state]:
			back.get_or_add(to, []).append(state)
	var top := names.find("top")
	var safe := _spread(back, [Vector2i(top, 0), Vector2i(top, 1)])
	var stuck := 0
	for state: Vector2i in seen:
		if not safe.has(state):
			stuck += 1
			print("  stuck: %s, %s" % [_places[state.x].name, "lit" if state.y else "out"])
	_check(stuck == 0, "%d states can come up, every one has a way to the goal" % seen.size())
	# After a fall: from every checkpoint in both states.
	for entry in LevelScript.CHECKPOINTS:
		for i in _places.size():
			var place := _places[i]
			if place.set == &"" and absf(place.at.y - entry[0].y) < 0.05 and absf(place.at.x - entry[0].x) < place.rx and absf(place.at.z - entry[0].z) < place.rz:
				_check(safe.has(Vector2i(i, 0)) and safe.has(Vector2i(i, 1)), "from the checkpoint on %s in both states" % place.name)


func _spread(ways: Dictionary, from: Array) -> Dictionary:
	var seen := {}
	var todo := from.duplicate()
	while not todo.is_empty():
		var state: Vector2i = todo.pop_back()
		if seen.has(state):
			continue
		seen[state] = true
		todo.append_array(ways.get(state, []))
	return seen
