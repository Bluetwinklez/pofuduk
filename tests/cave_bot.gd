extends "res://tests/t_bot.gd"
## Shared input driver for the cave route and the treasure branches.

const LevelScript := preload("res://scripts/levels/level_cave.gd")


func _hit_at(spot: Vector3, done: Callable) -> bool:
	for i in 100:
		if done.call():
			_release()
			await _ticks(18)
			return true
		_steer(_flat(_p.global_position, spot).normalized() * 0.65)
		if i % 10 == 0:
			Input.action_press("attack")
		elif i % 10 == 3:
			Input.action_release("attack")
		await _ticks(1)
	_release()
	return false


func _launch_from(index: int) -> bool:
	var cap: Node3D = _level.caps[index]
	var before: int = cap.bounces
	var fails_before := _respawns
	for i in 140:
		if cap.bounces > before:
			_release()
			return _respawns == fails_before
		_steer(_flat(_p.global_position, cap.position).normalized() * 0.70)
		await _ticks(1)
	_release()
	return false


func _land_at(spot: Vector3) -> bool:
	var falls := _respawns
	for i in 100:
		await _ticks(1)
		if i >= 6 and _p.is_on_floor():
			return _respawns == falls and absf(_p.position.y - spot.y) < 0.35 and _flat(_p.position, spot).length() < 2.6
	return false
