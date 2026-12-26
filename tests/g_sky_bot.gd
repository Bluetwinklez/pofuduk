extends "res://tests/t_bot.gd"
## Moves of the bots in "Bulut Şatosu": cloud pads and windmill baskets. No camera: move_forward is -Z.

const LevelScript := preload("res://scripts/levels/level_sky.gd")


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
			var step := goal.y > here.y + 0.4 and _ray(here + Vector3.UP * 0.6, here + Vector3.UP * 0.6 + dir * 1.4)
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


## Jumps onto a cloud from the ground beside it.
func _board(index: int) -> bool:
	var pad: Node3D = _level.pads[index]
	var rest: Vector3 = LevelScript.PADS[index][0]
	for i in 300:
		if pad.phase == pad.Phase.SINK:
			Input.action_release("jump")
			return true
		var here := _p.global_position
		var to := _flat(here, rest)
		var dir := to.normalized()
		_steer(dir * clampf(to.length() * 0.7, 0.0, 1.0))
		if _p.is_on_floor():
			var ahead := here + dir * 0.6
			if not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.7) or (rest.y > here.y + 0.3 and to.length() < pad.radius + 1.4):
				Input.action_press("jump")
		elif _p.velocity.y <= 0.0:
			Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  not on cloud %d: %s" % [index, _p.global_position])
	return false


## Stands on the cloud until it throws; `high` jumps while the ring is lit.
func _wait_throw(index: int, high := false) -> bool:
	var pad: Node3D = _level.pads[index]
	var before: int = pad.throws
	var highs: int = pad.high_throws
	for i in 120:
		_steer(_flat(_p.global_position, LevelScript.PADS[index][0]) * 0.5)
		if high and pad.is_deep():
			Input.action_press("jump")
		await _ticks(1)
		if pad.throws > before:
			break
	Input.action_release("jump")
	return pad.throws > before and (pad.high_throws > highs) == high


## In the air towards a place; the end is a landing at its height, on ground or on another cloud.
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


## The basket whose angle is nearest to this one.
func _basket(wheel: int, angle: float) -> int:
	var best := 0
	for i in 4:
		if absf(angle_difference(_level.wheels[wheel].basket_angle(i), angle)) < absf(angle_difference(_level.wheels[wheel].basket_angle(best), angle)):
			best = i
	return best


## Waits for a basket on the near side and jumps onto it. Returns its number, -1 when it fails.
func _board_basket(wheel: int) -> int:
	var node: Node3D = _level.wheels[wheel]
	for i in 360:
		_release()
		var index := _basket(wheel, 0.0)
		var off := rad_to_deg(angle_difference(0.0, node.basket_angle(index)))
		if off > -26.0 and off < -8.0 and _p.is_on_floor():
			return index if await _to_basket(wheel, index) else -1
		await _ticks(1)
	return -1


func _to_basket(wheel: int, index: int) -> bool:
	var basket: Node3D = _level.wheels[wheel].baskets[index]
	Input.action_press("jump")
	for i in 120:
		_steer((_flat(_p.global_position, basket.global_position) * 0.8).limit_length(1.0))
		await _ticks(1)
		if i > 6:
			Input.action_release("jump")
		if i > 6 and _p.is_on_floor():
			break
	return _on_basket(wheel, index)


func _on_basket(wheel: int, index: int) -> bool:
	var basket: Node3D = _level.wheels[wheel].baskets[index]
	return absf(_p.global_position.y - basket.global_position.y) < 0.35 and _flat(_p.global_position, basket.global_position).length() < 2.0


## Stays in the middle of the basket until it is at this angle (degrees).
func _ride(wheel: int, index: int, degrees: float) -> bool:
	var node: Node3D = _level.wheels[wheel]
	for i in 900:
		if absf(rad_to_deg(angle_difference(node.basket_angle(index), deg_to_rad(degrees)))) < 1.5:
			_release()
			return _on_basket(wheel, index)
		_steer((_flat(_p.global_position, node.baskets[index].global_position) * 0.6).limit_length(1.0))
		await _ticks(1)
	return false


func _mills(which: Array, goal: Vector3) -> bool:
	var index := await _board_basket(which[0])
	if index < 0:
		print("  no basket of windmill %d: %s" % [which[0], _p.global_position])
		return false
	for i in which.size():
		var last := i == which.size() - 1
		if not await _ride(which[i], index, 150.0 if last else 172.0):
			print("  lost the basket of windmill %d: %s" % [which[i], _p.global_position])
			return false
		if not last:
			index = _basket(which[i + 1], 0.0)
			if not await _to_basket(which[i + 1], index):
				print("  no step from windmill to windmill: %s" % _p.global_position)
				return false
	Input.action_press("jump")
	await _ticks(2)
	var ok := await _fly(goal)
	Input.action_release("jump")
	return ok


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
