extends "res://tests/t_bot.gd"
## Moves of the bots in "Fener Vadisi": lanterns, switched platforms and mushrooms. No camera:
## move_forward is -Z.

const LevelScript := preload("res://scripts/levels/level_lantern.gd")


func _enemy_near(dir: Vector3) -> bool:
	for node in _level.get_children():
		if node.name.begins_with("Enemy") and not node.defeated:
			var to := _flat(_p.global_position, node.global_position)
			if to.length() < 2.0 and to.normalized().dot(dir) > 0.3 and absf(node.global_position.y - _p.global_position.y) < 1.5:
				return true
	return false


## Runs to a point, jumping at edges and steps and fighting enemies.
func _go(goal: Vector3, reach := 0.7, seconds := 10.0) -> bool:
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
		Input.action_release("attack")
		_steer(dir * clampf(sqrt(2.0 * 12.0 * to.length()) / 7.0, 0.3, 1.0))
		if _p.is_on_floor():
			var ahead := here + dir * 0.7
			var edge := not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.9) and to.length() > 0.9
			var step := goal.y > here.y + 0.4 and _ray(here + Vector3.UP * (goal.y - here.y - 0.2), here + Vector3.UP * (goal.y - here.y - 0.2) + dir * 1.6)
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


## Walks up to a lantern on a post and hits it once.
func _strike_lantern(index: int) -> bool:
	var place: Vector3 = LevelScript.LANTERNS[index][0]
	var before: int = _level.field.switches
	for attempt in 40:
		_steer(_flat(_p.global_position, place).normalized() * 0.5)
		if attempt % 6 == 0:
			Input.action_press("attack")
		await _ticks(3)
		Input.action_release("attack")
		if _level.field.switches > before:
			_release()
			# Let the end of the lunge pass.
			await _ticks(18)
			return _level.field.switches == before + 1
	_release()
	print("  lantern %d not hit from %s" % [index, _p.global_position])
	return false


## Hits this lantern only when the wanted set is not there yet.
func _set_lit(index: int, lit: bool) -> bool:
	return _level.field.lit == lit or await _strike_lantern(index)


## Jumps onto a mushroom; done when it has thrown.
func _bounce(index: int, high := false) -> bool:
	var cap: Node3D = _level.caps[index]
	var rest: Vector3 = LevelScript.CAPS[index][0]
	var before: int = cap.bounces
	for i in 300:
		if cap.bounces > before:
			if cap.last_was_high != high:
				print("  wrong bounce on mushroom %d" % index)
			return cap.last_was_high == high
		var here := _p.global_position
		var to := _flat(here, rest)
		_steer(to.normalized() * clampf(to.length() * 0.7, 0.0, 1.0))
		if _p.is_on_floor():
			var ahead := here + to.normalized() * 0.6
			# On the rim already: a low bounce needs no second jump, it would make it a high one.
			if to.length() < cap.radius and not high:
				Input.action_release("jump")
			elif not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.7) or to.length() < cap.radius + 0.8:
				Input.action_press("jump")
		elif _p.velocity.y <= 0.0 and not high:
			Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  no bounce on mushroom %d: %s" % [index, _p.global_position])
	return false


## In the air towards a place; the end is a landing at its height.
func _fly(place: Vector3, seconds := 3.0) -> bool:
	for i in int(seconds * 60):
		var to := _flat(_p.global_position, place)
		_steer(to.normalized() * clampf(to.length() * 0.6, 0.0, 1.0))
		await _ticks(1)
		if i > 3 and _p.is_on_floor():
			break
	_release()
	if _p.is_on_floor() and absf(_p.global_position.y - place.y) < 0.5:
		return true
	print("  no landing: %s instead of %s" % [_p.global_position, place])
	return false


## Follows the way of the level from one stop to another.
func _follow(stops: Array, after := Callable()) -> bool:
	for stop: Array in stops:
		var ok := true
		match stop[1]:
			"walk", "field":
				ok = await _go(stop[0])
			"hit":
				ok = await _strike_lantern(stop[2])
			"cap":
				ok = await _bounce(stop[2])
			"fly":
				ok = await _fly(stop[0])
		print("  %.1f s: %s %s" % [Game.time, stop[1], stop[0]])
		if not ok:
			return false
		if after.is_valid():
			await after.call(stop)
	return true


## Walks slowly over an edge and steers onto a place below.
func _drop_to(place: Vector3) -> bool:
	for i in 300:
		var to := _flat(_p.global_position, place)
		if _p.is_on_floor() and absf(_p.global_position.y - place.y) < 0.3:
			_release()
			return true
		_steer(to.normalized() * (0.5 if _p.is_on_floor() else clampf(to.length() * 0.5, 0.0, 1.0)))
		await _ticks(1)
	_release()
	print("  no landing: %s" % _p.global_position)
	return false
