extends "res://tests/t_bot.gd"
## Shared input driver for the palm route and the treasure branches.

const Raft := preload("res://scripts/things/palm_raft.gd")
const LevelScript := preload("res://scripts/levels/level_palm.gd")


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


func _board(index: int) -> bool:
	var raft: Raft = _level.rafts[index]
	_release()
	for i in 300:
		if raft.state == Raft.State.WAIT:
			return await _go(raft.point_a, 0.36)
		await _ticks(1)
	return false


func _ride(index: int) -> bool:
	var raft: Raft = _level.rafts[index]
	var falls := _respawns
	_release()
	for i in 540:
		if _respawns != falls or _flat(_p.position, raft.position).length() > 1.5:
			return false
		if raft.docked():
			return _p.is_on_floor()
		await _ticks(1)
	return false


func _lift(index: int) -> bool:
	var vent: Area3D = _level.vents[index]
	var before: int = vent.lifts
	if index == 0:
		_steer(Vector3.FORWARD * 0.65)
	for i in 300:
		if vent.lifts > before:
			_release()
			return true
		if index == 0 and _flat(_p.position, vent.position).length() < 0.45:
			_release()
		await _ticks(1)
	_release()
	return false


func _land(spot: Vector3) -> bool:
	var falls := _respawns
	for i in 90:
		if i > 5 and _p.is_on_floor():
			return falls == _respawns and absf(_p.position.y - spot.y) < 0.3 and await _go(spot)
		await _ticks(1)
	return false
