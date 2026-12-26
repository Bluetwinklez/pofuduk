extends Node3D
## A bot plays "Mantar Ormanı" with the real player (no camera: move_forward is -Z).
## Proves that the main path, the cages, the optional routes and the new mechanics work.

const LevelScript := preload("res://scripts/levels/level_forest.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Boss := preload("res://scripts/things/boss.gd")
const RingScript := preload("res://scripts/things/boss_ring.gd")
const PodScript := preload("res://scripts/things/boss_pod.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]
## Waypoint after which the bot frees this cage: cage index -> [waypoint, spot next to the cage].
const CAGE_STOPS := {
	0: [Vector3(0, 2, -17), Vector3(-5, 2, -18.4)],
	1: [Vector3(13, 6.8, -38), Vector3(16.8, 6.8, -41.6)],
	3: [Vector3(48, 8, -75), Vector3(49.6, 8, -82)],
}

var _fails := 0
var _level: Node3D
var _p: CharacterBody3D
var _respawns := 0
var _hurt := 0
var _log_hearts := 3


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "forest"
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	Game.hearts_changed.connect(_on_hearts)
	await _ticks(20)
	Game.start_level()
	await _main_run()
	Game.state = Game.State.PLAYING
	await _optional_routes()
	await _mechanics()
	Game.save = saved
	Game._save()
	print("RESULT forest run: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_hearts(hearts: int, _max: int) -> void:
	if hearts < _log_hearts:
		_hurt += 1
		print("  heart lost at %s, %.1f s" % [_p.global_position, Game.time])
		var boss: Node3D = _level.boss
		if boss.is_fighting():
			print("    boss %s, age %.2f, %.1f m away" % [Boss.State.keys()[boss.state], boss._age, _flat(boss.global_position, _p.global_position).length()])
	_log_hearts = hearts


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _release() -> void:
	for action: String in MOVES:
		Input.action_release(action)


func _steer(dir: Vector3) -> void:
	for pair: Array in [["move_right", dir.x], ["move_left", -dir.x], ["move_back", dir.z], ["move_forward", -dir.z]]:
		if pair[1] > 0.02:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _ray(from: Vector3, to: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Game.WORLD)).is_empty()


func _flat(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0, to.z - from.z)


func _enemy_near(dir: Vector3) -> bool:
	for node in _level.get_children():
		if node.name.begins_with("Enemy") and not node.defeated:
			var to := _flat(_p.global_position, node.global_position)
			if to.length() < 2.0 and to.normalized().dot(dir) > 0.3 and absf(node.global_position.y - _p.global_position.y) < 1.5:
				return true
	return false


## Runs to a point, jumping at edges and steps and slowing down in time like a player would.
func _go(goal: Vector3, reach := 0.7, seconds := 8.0) -> bool:
	var start_respawns := _respawns
	for i in int(seconds * 60):
		if Game.state == Game.State.WON:
			return true
		var here := _p.global_position
		var to := _flat(here, goal)
		if to.length() < reach and absf(here.y - goal.y) < 0.5 and _p.is_on_floor():
			_release()
			return true
		if _respawns > start_respawns:
			break
		var dir := to.normalized()
		_steer(dir * clampf(sqrt(2.0 * 12.0 * to.length()) / 7.0, 0.3, 1.0))
		Input.action_release("attack")
		if _p.is_on_floor():
			var ahead := here + dir * 0.7
			var edge := not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.6) and to.length() > 0.9
			var step := goal.y > here.y + 0.4 and _ray(here + Vector3.UP * 0.4, here + Vector3.UP * 0.4 + dir * 1.4)
			if edge or step:
				Input.action_press("jump")
			elif _enemy_near(dir) and i % 6 == 0:
				Input.action_press("attack")
			else:
				Input.action_release("jump")
		elif _p.velocity.y <= 0.0:
			Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  bot stuck at %s going to %s" % [_p.global_position, goal])
	return false


## Runs or flies towards a place that may move, until the player stands on it.
func _land_on(target: Callable, hold: bool, seconds := 3.0) -> bool:
	var start_respawns := _respawns
	for i in int(seconds * 60):
		var to := _flat(_p.global_position, target.call())
		_steer(to.limit_length(1.0) if to.length() > 0.3 else Vector3.ZERO)
		if hold and _p.velocity.y > 0.0:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		await _ticks(1)
		if _respawns > start_respawns:
			break
		if i > 6 and _p.is_on_floor():
			_release()
			return true
	_release()
	print("  no landing: %s" % _p.global_position)
	return false


## Index of the cap that can be reached from here in `ahead` seconds, -1 when none is near enough.
func _cap_in_reach(spin: Node3D, reach: float, ahead: float) -> int:
	var best := -1
	var nearest := reach
	for k: int in spin.count:
		var far := _flat(_p.global_position, spin.cap_position(k, ahead)).length()
		if far < nearest:
			nearest = far
			best = k
	return best


## Uses the bounce caps and spin caps of one path entry in turn, then lands on its waypoint.
func _travel(stop: Array) -> bool:
	var kinds: PackedStringArray = stop[1].split(" ")
	var riding: Node3D = null  # the spin cap the player stands on
	var cap := -1
	var flying := false  # in the air from a bounce cap
	for i in stop[2].size() + 1:
		var last: bool = i == stop[2].size()
		var kind := "land" if last else kinds[mini(i, kinds.size() - 1)]
		var thing: Node3D = null if last else _level.get_node(("Bounce%d" if kind == "bounce" else "Spin%d") % stop[2][i])
		var place: Vector3 = stop[0] if last else thing.global_position
		# Wait for a good moment to leave a turning cap.
		if riding:
			var spin := riding
			var index := cap
			var ready := false
			for t in 1500:
				var spot: Vector3 = spin.cap_position(index)
				var towards: bool = _flat(spin.global_position, spot).normalized().dot(_flat(spin.global_position, place).normalized()) > 0.93
				ready = towards and (kind != "spin" or _cap_in_reach(thing, 5.6, 0.6) >= 0)
				if ready:
					break
				var off := _flat(_p.global_position, spot)
				_steer(off * 0.4 if off.length() > 0.3 else Vector3.ZERO)
				await _ticks(1)
			if not ready:
				print("  waited too long on %s" % spin.name)
				return false
		match kind:
			"spin":
				if not flying and not riding:
					for t in 900:
						if _cap_in_reach(thing, 5.3, 0.7) >= 0:
							break
						await _ticks(1)
				cap = _cap_in_reach(thing, 7.0, 0.6)
				if cap < 0:
					print("  no cap of %s near" % thing.name)
					return false
				var chosen := cap
				if not flying:
					await _jump_off(thing.cap_position(chosen, 0.6))
				if not await _land_on(func() -> Vector3: return thing.cap_position(chosen, 0.1), true):
					return false
				if _flat(_p.global_position, thing.cap_position(chosen)).length() > 2.2:
					print("  missed the cap of %s" % thing.name)
					return false
				riding = thing
				flying = false
			"bounce":
				if not flying:
					await _jump_off(place)
				var next_place: Vector3 = stop[0]
				var next_spin: Node3D = null
				if i + 1 < stop[2].size():
					if kinds[mini(i + 1, kinds.size() - 1)] == "spin":
						next_spin = _level.get_node("Spin%d" % stop[2][i + 1])
						next_place = next_spin.global_position
					else:
						next_place = LevelScript.BOUNCES[stop[2][i + 1]][0]
				if not await _bounce_off(thing, next_place, next_spin):
					return false
				riding = null
				flying = true
			"land":
				if flying:
					return await _land_on(func() -> Vector3: return place, true) and await _go(place)
				await _jump_off(place)
				return await _land_on(func() -> Vector3: return place, true, 1.5) and await _go(place)
	return false


## Runs a little and jumps off the ground towards a place.
func _jump_off(place: Vector3) -> void:
	for t in 60:
		var dir := _flat(_p.global_position, place).normalized()
		_steer(dir)
		var ahead := _p.global_position + dir * 0.6
		if not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.6) or t > 40:
			break
		await _ticks(1)
	Input.action_press("jump")
	await _ticks(4)


## Bounces on a cap (again and again if need be) until the throw towards the next place is good.
func _bounce_off(cap: Node3D, next_place: Vector3, next_spin: Node3D) -> bool:
	var start_respawns := _respawns
	var before: int = cap.bounces
	var high: bool = next_place.y - cap.global_position.y > 1.8
	for t in 1500:
		if _respawns > start_respawns:
			break
		_steer((_flat(_p.global_position, cap.global_position) * 0.7).limit_length(1.0))
		# Hold the button on the way down: that is what the hint tells the player.
		if _p.velocity.y < 0.0 and not _p.is_on_floor() and high:
			Input.action_press("jump")
		elif _p.velocity.y > 0.0 and cap.bounces == before:
			Input.action_press("jump")
		elif not high:
			Input.action_release("jump")
		await _ticks(1)
		if cap.bounces > before:
			before = cap.bounces
			if (cap.last_was_high or not high) and (next_spin == null or _cap_in_reach(next_spin, 6.2, 0.8) >= 0):
				return true
	_release()
	print("  bounce failed at %s" % _p.global_position)
	return false


# --- Boss ---------------------------------------------------------------------------------------

## Fights like a careful child: keeps away, steps aside when the charge starts, jumps over rings,
## leaves shadows, and jumps on the boss while it is dizzy.
func _fight(seconds := 120.0) -> bool:
	var boss: Node3D = _level.boss
	var start_respawns := _respawns
	var begun := Game.time
	var mid: Vector3 = boss.center
	var step_side := 0.0
	for t in int(seconds * 60):
		if _respawns > start_respawns:
			break
		if boss.state == Boss.State.BEATEN:
			_release()
			print("  boss beaten after %.1f s" % (Game.time - begun))
			await _ticks(330)
			return true
		var here := _p.global_position
		var from_boss := _flat(boss.global_position, here)
		var from_mid := _flat(mid, here)
		var wish := Vector3.ZERO
		var jump := false
		if boss.state not in [Boss.State.WARN_CHARGE, Boss.State.CHARGE]:
			step_side = 0.0
		match boss.state:
			Boss.State.WAIT, Boss.State.INTRO:
				wish = -from_mid if from_mid.length() > 9.0 else Vector3.ZERO
			Boss.State.DIZZY:
				wish = -from_boss
				jump = from_boss.length() < 3.4 or not _p.is_on_floor()
			Boss.State.WARN_CHARGE, Boss.State.CHARGE:
				var line: Vector3 = -boss.global_basis.z
				var side := line.cross(Vector3.UP)
				# Choose one side when the warning starts and keep to it.
				if step_side == 0.0:
					step_side = 1.0 if side.dot(-from_mid) >= 0.0 else -1.0
				side *= step_side
				var off := from_boss.dot(side)
				if boss.state == Boss.State.CHARGE or boss._age > 0.45:
					wish = side if off < 3.6 else Vector3.ZERO
			_:
				# Around the middle, away from the boss.
				if from_boss.length() < 6.5:
					wish = from_boss.normalized() + (-from_mid / 11.0) * 1.6
				elif from_mid.length() > 7.5:
					wish = -from_mid
		for hazard: Node in _level.get_children():
			if hazard.get_script() == RingScript:
				var gap: float = _flat(hazard.global_position, here).length() - hazard.radius
				if gap > 0.0 and gap < 1.7:
					jump = true
			elif hazard.get_script() == PodScript:
				var out := _flat(hazard.global_position, here)
				if out.length() < 2.0:
					wish += (out.normalized() if out.length() > 0.1 else Vector3.RIGHT) * 2.0
		_steer(wish.limit_length(1.0) if wish.length() > 0.1 else Vector3.ZERO)
		if jump and _p.is_on_floor() and not Input.is_action_pressed("jump"):
			Input.action_press("jump")
		elif _p.velocity.y <= 0.0 and not _p.is_on_floor():
			Input.action_release("jump")
		elif not jump:
			Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  fight lost or too long, boss hits %d" % boss.hits)
	return false


## Walks up to a cage and hits it.
func _free_friend(index: int) -> bool:
	var cage: Node3D = _level.get_node("Cage%d" % (index + 1))
	for attempt in 40:
		if not is_instance_valid(cage) or cage.broken:
			_release()
			return true
		_steer(_flat(_p.global_position, cage.global_position).normalized())
		if attempt % 4 == 0:
			Input.action_press("attack")
		await _ticks(4)
		Input.action_release("attack")
	_release()
	return false


func _main_run() -> void:
	var path := LevelScript.main_path()
	var index := 0
	var ok := true
	while index < path.size() and ok:
		var stop: Array = path[index]
		if stop[1] == "boss":
			var hurt := _hurt
			ok = await _fight() and await _go(stop[0])
			print("  hearts lost in the fight: %d" % (_hurt - hurt))
		elif stop.size() > 2:
			ok = await _travel(stop)
		else:
			ok = await _go(stop[0])
		index += 1
		for cage: int in CAGE_STOPS:
			if ok and stop[0].is_equal_approx(CAGE_STOPS[cage][0]):
				_check(await _go(CAGE_STOPS[cage][1]) and await _free_friend(cage), "cage %d freed" % (cage + 1))
	_check(ok, "main path done, stop %d of %d" % [index, path.size()])
	_check(Game.state == Game.State.WON, "goal reached")
	print("bot run: %.1f s, coins %d, friends %d, hearts lost %d, respawns %d" % [Game.time, Game.coins, Game.friends_rescued, _hurt, _respawns])


func _put(pos: Vector3) -> void:
	_release()
	_p.velocity = Vector3.ZERO
	Game.kill_y = -50.0  # the level sets it again within a few frames
	_p.global_position = pos + Vector3.UP * 0.1
	await _ticks(30)


func _dive_twice(dir: Vector3) -> void:
	_steer(dir)
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 90:
		if _p.is_on_floor():
			break
		if i == 14:  # the second dive of the jump
			Input.action_press("attack")
		elif i == 17:
			Input.action_release("attack")
		await _ticks(1)
	_release()


func _optional_routes() -> void:
	# A dive over the void to the islet and back.
	await _put(Vector3(54, 6.8, -38))
	_check(await _dive_to(Vector3(66, 6.8, -38)), "dive reaches the islet: %s" % _p.global_position)
	_check(await _free_friend(2), "cage 3 freed")
	await _go(Vector3(64.6, 6.8, -38), 0.5)
	_check(await _dive_to(Vector3(53, 6.8, -38)), "dive back to the clearing: %s" % _p.global_position)
	await _pound_rock()
	await _shortcut()
	await _crown()


## Off the edge of the grove, one dive into the wind, up, over the long root to the orange cap.
func _shortcut() -> void:
	await _put(Vector3(18, 6.8, -42.5))
	var begun := Game.time
	var wind: Node3D = _level.get_node("Wind0")
	await _jump_off(wind.global_position)
	await _ticks(12)
	Input.action_release("jump")
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	_check(await _ride(wind, LevelScript.CAPS[3][0]), "shortcut: dive into the wind, up to the red cap: %s" % _p.global_position)
	var ok := true
	for t: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
		ok = ok and await _go(LevelScript.ForestParts.bend(LevelScript.ROOT_BRIDGE, 14)[roundi(t * 14)], 0.8)
	_check(ok and await _go(LevelScript.CAPS[2][0] + Vector3(0, 0, 1.5)), "shortcut: over the root to the orange cap in %.1f s" % (Game.time - begun))


## From the knoll into the wind and up to the crown.
func _crown() -> void:
	await _put(Vector3(52, 8, -79.6))
	var wind: Node3D = _level.get_node("Wind1")
	await _jump_off(wind.global_position)
	_check(await _ride(wind, LevelScript.CAPS[4][0]), "the wind carries up to the crown: %s" % _p.global_position)


## Stays in the wind until it is higher than the place, then steers over and lands on it.
func _ride(wind: Node3D, place: Vector3) -> bool:
	var start_respawns := _respawns
	for t in 600:
		if _respawns > start_respawns:
			return false
		var high := _p.global_position.y > place.y + 0.9
		if high and _flat(_p.global_position, place).length() < 1.0 and _p.is_on_floor():
			break
		_steer((_flat(_p.global_position, place if high else wind.global_position) * 0.8).limit_length(1.0))
		await _ticks(1)
		if high:
			return await _land_on(func() -> Vector3: return place, true, 4.0) and absf(_p.global_position.y - place.y) < 0.2
	return false


## Runs to the edge, jumps and dives near the top of the jump.
func _dive_to(place: Vector3) -> bool:
	await _jump_off(place)
	await _ticks(14)
	Input.action_release("jump")
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 90:
		if _p.is_on_floor():
			break
		_steer(_flat(_p.global_position, place).normalized())
		if i == 14:
			Input.action_press("attack")
		elif i == 17:
			Input.action_release("attack")
		await _ticks(1)
	_release()
	return _p.is_on_floor() and absf(_p.global_position.y - place.y) < 0.3


## Ground pound beside the tall cap, jump at once, grab the edge, pull up.
func _pound_rock() -> void:
	await _put(Vector3(16.6, 6.8, -32.6))
	Input.action_press("jump")
	await _ticks(12)
	Input.action_release("jump")
	Input.action_press("roll")
	await _ticks(3)
	Input.action_release("roll")
	for i in 90:
		if _p.move == PlayerScript.Move.POUND_LAND:
			break
		await _ticks(1)
	Input.action_press("jump")
	await _ticks(4)
	Input.action_release("jump")
	for i in 120:
		_steer(Vector3.RIGHT)
		await _ticks(1)
		if _p.move == PlayerScript.Move.LEDGE:
			await _ticks(3)
			Input.action_press("jump")
			await _ticks(3)
			Input.action_release("jump")
		if _p.is_on_floor() and _p.global_position.y > 11.5:
			break
	_release()
	_check(_p.global_position.y > 11.5, "pound jump reaches the tall cap: %s" % _p.global_position)
	_check(await _free_friend(4), "cage 5 freed")


func _mechanics() -> void:
	# Bounce cap: low by itself, high with the button held, high with a late press.
	var cap: Node3D = _level.get_node("Bounce1")
	var heights: Array[float] = []
	for how in 3:
		await _put(cap.global_position + Vector3.UP * 1.5)
		var highest := -INF
		var before: int = cap.bounces
		_release()
		await _put(cap.global_position + Vector3.UP * 0.6)
		if how == 1:
			Input.action_press("jump")
		for t in 200:
			if cap.bounces > before:
				break
			await _ticks(1)
		before = cap.bounces
		# Steer to the middle and measure one whole flight.
		for t in 200:
			if cap.bounces > before:
				before = cap.bounces
				break
			_steer((_flat(_p.global_position, cap.global_position) * 0.7).limit_length(1.0))
			await _ticks(1)
		if how == 2:
			await _ticks(4)
			Input.action_press("jump")
		for t in 200:
			if cap.bounces > before:
				break
			_steer((_flat(_p.global_position, cap.global_position) * 0.7).limit_length(1.0))
			highest = maxf(highest, _p.global_position.y - cap.global_position.y)
			await _ticks(1)
		_release()
		heights.append(highest)
	_check(absf(heights[0] - 2.5) < 0.35 and absf(heights[1] - 5.0) < 0.45 and heights[2] > 4.2, "bounce heights: low %.2f, held %.2f, late press %.2f" % heights)
	# Spin cap carries a player who does nothing.
	var spin: Node3D = _level.get_node("Spin0")
	await _put(spin.cap_position(0))
	var from := _p.global_position
	await _ticks(240)
	_check(_p.is_on_floor() and _p.global_position.y > 6.6 and _flat(from, _p.global_position).length() > 4.0, "spin cap carried the player %.1f m in 4.5 s" % _flat(from, _p.global_position).length())
	# A fall costs one heart and leads back to the checkpoint without a long wait.
	await _put(Vector3(-7, 15.6, -84))
	Game.hearts = 3
	var before := _respawns
	_p.global_position = Vector3(8, 15.6, -92)
	var frames := 0
	while _respawns == before and frames < 300:
		await _ticks(1)
		frames += 1
	_check(_respawns == before + 1 and frames < 130, "fall ends after %.1f s" % (frames / 60.0))
	await _ticks(30)
	_check(_p.is_on_floor(), "respawn stands on ground at %s" % _p.global_position)
