extends "res://tests/t_bot.gd"
## A bot wins every challenge of every level with the real controller, from the place in front of
## the post, and gets gold: its time is 75 to 92 % of the gold time, and at most a third of the
## bronze time. No camera: move_forward is -Z. "-- <level>" plays only one level.

const List := preload("res://scripts/things/challenge_list.gd")
const LEAST := 0.75
const MOST := 0.92

var _node: Node3D
var _result := ""
var _stats := {}
var _losses := 0
var _backing := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var saved := Game.save.duplicate(true)
	Game.save.challenges = {}
	Game.save.character = "chick"
	for entry in Game.LEVELS:
		if args.is_empty() or entry.id in args:
			await _play_level(entry)
	Game.save = saved
	Game._save()
	print("RESULT challenge bots: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _play_level(entry: Dictionary) -> void:
	Game.save.level = entry.id
	Game.reset_run()
	_level = load(entry.script).new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	await _ticks(20)
	Game.start_level()
	_node = _level.get_node("Challenges")
	_node.ended.connect(func(_i: int, result: String, stats: Dictionary) -> void:
		_result = result
		_stats = stats)
	_node.progressed.connect(func(_t: int, _a: int, lost: bool) -> void: _losses += int(lost))
	for i in _node.list.size():
		# Three tries like a player, the best one counts: enemies and stones are not always alike.
		var best := INF
		for attempt in 3:
			await _put(_node.stand_place(i).origin)
			await _ticks(20 + attempt * 50)
			_result = ""
			_losses = 0
			await _play(i)
			print("  %s %s: %s %.2f s, %d of %d, lost %d, %s" % [entry.id, _node.list[i].id, _result, _node.clock, _node.count, List.LIST[entry.id][i].get("need", 0), _losses, _p.global_position])
			if _result == "won":
				best = minf(best, _stats.time)
			if best <= _node.list[i].times[0] * MOST:
				break
		var times: Array = _node.list[i].times
		_check(best < INF, "%s %s can be won: %.2f s" % [entry.id, _node.list[i].id, best])
		_check(best >= times[0] * LEAST and best <= times[0] * MOST, "%s: gold %.0f s is fair, the bot needs %.0f %%" % [_node.list[i].id, times[0], 100.0 * best / times[0]])
		_check(best * 3.0 <= times[2] and times[0] < times[1] and times[1] < times[2], "%s: bronze %.0f s is easy" % [_node.list[i].id, times[2]])
		_check(List.medal(entry.id, _node.list[i]) >= 1, "%s is in the save" % _node.list[i].id)
		if _node.list[i].has("chase"):
			_check(List.medal(entry.id, _node.list[i]) == 3, "%s: chase reaches gold" % _node.list[i].id)
	_p.free()
	_level.free()
	await get_tree().physics_frame


## Touches the post, then goes from mark to mark until the challenge ends.
func _play(index: int) -> void:
	var one: Dictionary = _node.list[index]
	for i in 180:
		if _node.running >= 0:
			break
		_steer(_flat(_p.global_position, one.post).normalized())
		await _ticks(1)
	if _node.running < 0:
		_result = "not started"
		return
	for i in 60 * 65:
		if _node.running < 0:
			break
		_step(one, i)
		await _ticks(1)
	_release()


func _step(one: Dictionary, tick: int) -> void:
	var mark: Vector3 = _node.target()
	var here := _p.global_position
	var to := _flat(here, mark)
	match one.id:
		"drums":
			_steer(to.normalized())
			_tap("roll", to.length() < 3.0 and tick % 10 < 5)
		"ice":
			# Counter-steers on the ice, so the slide leads to the star and not off the pond.
			var want := to.normalized() * minf(5.5, to.length() * 2.6 + 1.5)
			_steer(((want - Vector3(_p.velocity.x, 0, _p.velocity.z)) * 0.5).limit_length(1.0))
		"wind":
			_steer(to.normalized() * clampf(to.length() * 1.2, 0.0, 1.0))
			_jump_for(mark, to)
		"caps":
			# High bounces in the middle, out to the stars on the way up.
			var up := _p.velocity.y > -2.0 and here.y > 1.0
			var goal: Vector3 = mark if up else Vector3(0, 0.6, -8.8)
			var way := _flat(here, goal)
			_steer(way.normalized() * clampf(way.length() * 0.8, 0.0, 1.0))
			_tap("jump", true if not _p.is_on_floor() or way.length() < 3.4 else false)
		"balloons":
			_steer(to.normalized() * clampf(to.length() * 1.2, 0.0, 1.0))
			_tap("jump", not _p.is_on_floor() and _p.velocity.y > 0.0 or _p.is_on_floor() and to.length() < 3.4)
		"stones":
			_dodge(to)
		"door":
			_steer(to.normalized() if _door_free(here, mark) else Vector3.ZERO)
			_jump_for(mark, to)
		"tower":
			_cloud_way(mark, [7], true)
		"clouds":
			_cloud_way(mark, [2, 3, 4], false)
		"switch":
			_lantern_way(one, mark, to, tick)
		"flies":
			# Runs to where the star will be.
			var centre: Vector3 = one.circle[0]
			var turn := TAU / float(one.circle[1]) * to.length() / 7.0
			_steer(_flat(here, centre + (mark - centre).rotated(Vector3.UP, turn)).normalized())
			_jump_for(mark, to)
		_:
			_steer(to.normalized())
			_jump_for(mark, to)


func _tap(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Jumps when the mark hangs too high to reach from the ground.
func _jump_for(mark: Vector3, to: Vector3) -> void:
	var high := mark.y - _p.global_position.y > 1.7
	_tap("jump", high and (to.length() < 2.6 if _p.is_on_floor() else _p.velocity.y > 0.0))


func _door_free(_here: Vector3, _mark: Vector3) -> bool:
	return true


## Goes on only when no stone comes over the way ahead.
func _dodge(to: Vector3) -> void:
	var here := _p.global_position
	var dir := to.normalized()
	for lane: Node3D in _level.lanes:
		if lane.in_lane(here):
			break
		if lane.in_lane(here + dir * 1.1) or lane.in_lane(here + dir * 0.5):
			for k in 6:
				if lane.time_to_hit(here + dir * (0.5 + k * 0.6), 1.0) < 1.0:
					_release()
					return
	_steer(dir)


## Over the clouds: stays on each until it throws, then flies to the next.
func _cloud_way(mark: Vector3, clouds: Array, high: bool) -> void:
	var here := _p.global_position
	var goal := mark
	for index: int in clouds:
		var pad: Node3D = _level.pads[index]
		var off := _flat(here, pad.global_position)
		if _p.is_on_floor() and off.length() < pad.radius + 0.4 and absf(here.y - pad.global_position.y) < 0.6:
			# On this cloud: wait for its throw.
			_steer(off * 0.5)
			_tap("jump", high and pad.is_deep())
			return
	if not _p.is_on_floor():
		# A mark in the air between two clouds: the landing is beyond it.
		for index: int in clouds:
			var rest: Vector3 = _level.pads[index].global_position
			if mark.x < rest.x and here.x > mark.x - 2.2 and not high:
				goal = rest
				break
	var to := _flat(here, goal)
	_steer(to.normalized() * clampf(to.length() * 0.8, 0.0, 1.0))
	if _p.is_on_floor():
		var ahead := here + to.normalized() * 0.7
		_tap("jump", not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.9) or goal.y > here.y + 1.4 and to.length() < 3.4)
	elif _p.velocity.y <= 0.0:
		_tap("jump", false)


## Hits the lantern when the next star sleeps, otherwise walks or jumps to it.
func _lantern_way(one: Dictionary, mark: Vector3, to: Vector3, tick: int) -> void:
	var here := _p.global_position
	if _level.field.lit != one.lit[_node.count]:
		var lamp := Vector3(2.6, 0, -1.6)
		var way := _flat(here, lamp)
		_steer(way.normalized() * (0.6 if way.length() < 1.6 else 1.0))
		_tap("attack", way.length() < 2.4 and tick % 24 < 4)
		_tap("jump", false)
		return
	_tap("attack", false)
	if mark.y - here.y > 1.7 and _p.is_on_floor():
		# Not from below the platform: a few steps back first, then a running jump.
		if to.length() < 1.8:
			_backing = true
		elif to.length() > 3.4:
			_backing = false
		if _backing:
			_steer(Vector3(0.3, 0, 1).normalized())
			_tap("jump", false)
			return
	_steer(to.normalized() * clampf(to.length() * 1.2, 0.3, 1.0))
	if _p.is_on_floor():
		_jump_for(mark, to)
	elif _p.velocity.y <= 0.0:
		_tap("jump", false)
