extends "res://tests/t_bot.gd"
## A bot plays "Kum Harabeleri" with the real player (no camera: move_forward is -Z).
## Proves that the main path, the cages, the optional routes and the new mechanics work, and prints
## how much time was left at every sun stone and every ball lane.

const LevelScript := preload("res://scripts/levels/level_desert.gd")
## Waypoint after which the bot frees this cage: cage index -> [waypoint, spot next to the cage].
const CAGE_STOPS := {
	0: [Vector3(0, 1, -17.4), Vector3(-3, 1, -17.2)],
	1: [Vector3(37, 6, -48.6), Vector3(41, 6, -48.8)],
	2: [Vector3(34.4, 8, -113.6), Vector3(33.6, 8, -116.4)],
}
## Least time a required timed element must leave.
const SPARE := 1.5
## The bot starts across a groove when no ball comes for this long.
const CROSS_TIME := 2.4

var _hurt := 0
var _log_hearts := 3
var _crossing := -1
var _cross_point := Vector3.ZERO
var _cross_spare := {}


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "desert"
	Game.save.character = "chick"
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
	print("RESULT desert run: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_hearts(hearts: int, _max: int) -> void:
	if hearts < _log_hearts:
		_hurt += 1
		print("  heart lost at %s, %.1f s" % [_p.global_position, Game.time])
	_log_hearts = hearts


func _enemy_near(dir: Vector3) -> bool:
	for node in _level.get_children():
		if node.name.begins_with("Enemy") and not node.defeated:
			var to := _flat(_p.global_position, node.global_position)
			if to.length() < 2.0 and to.normalized().dot(dir) > 0.3 and absf(node.global_position.y - _p.global_position.y) < 1.5:
				return true
	return false


## False when the next steps lead into a groove while a ball comes. Keeps the log of the time left.
func _lane_free(dir: Vector3) -> bool:
	var here := _p.global_position
	if _crossing >= 0:
		if not _level.lanes[_crossing].in_lane(here):
			# Measured in the middle of the groove, where the ball would really meet the player.
			var axis: Vector3 = (_level.lanes[_crossing].to - _level.lanes[_crossing].from).normalized()
			var middle: Vector3 = _level.lanes[_crossing].from + axis * (_cross_point - _level.lanes[_crossing].from).dot(axis)
			var left: float = _level.lanes[_crossing].time_to_hit(middle)
			_cross_spare[_crossing] = minf(_cross_spare.get(_crossing, INF), left)
			_crossing = -1
		return true
	for i in _level.lanes.size():
		var lane: Node3D = _level.lanes[i]
		if lane.in_lane(here):
			_crossing = i
			_cross_point = here
			return true
		if lane.in_lane(here + dir * 1.1):
			for k in 5:
				if lane.time_to_hit(here + dir * (0.8 + k * 0.7), CROSS_TIME) < CROSS_TIME:
					return false
	return true


## Runs to a point, jumping at edges and steps, fighting enemies and waiting for balls.
func _go(goal: Vector3, reach := 0.7, seconds := 12.0) -> bool:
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
		if _p.is_on_floor() and not _lane_free(dir):
			_release()
			await _ticks(1)
			continue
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


func _main_run() -> void:
	var path := LevelScript.main_path()
	var index := 0
	var ok := true
	while index < path.size() and ok:
		var stop: Array = path[index]
		if stop[1] == "slab":
			# Straight over the slabs, one after the other.
			for slab: int in stop[2]:
				ok = ok and await _go(LevelScript.SLABS[slab][0])
		ok = ok and await _go(stop[0])
		if stop[1] == "press":
			await _ticks(6)
			_check(_level.switches[stop[2][0]].open, "sun stone %d pressed, %.1f s" % [stop[2][0], Game.time])
			await _ticks(30)  # look what happens
		index += 1
		for cage: int in CAGE_STOPS:
			if ok and stop[0].is_equal_approx(CAGE_STOPS[cage][0]):
				_check(await _go(CAGE_STOPS[cage][1]) and await _free_friend(cage), "cage %d freed" % (cage + 1))
	_check(ok, "main path done, stop %d of %d" % [index, path.size()])
	_check(Game.state == Game.State.WON, "goal reached")
	print("bot run: %.1f s, coins %d, friends %d, hearts lost %d, respawns %d" % [Game.time, Game.coins, Game.friends_rescued, _hurt, _respawns])
	for i in _level.switches.size():
		var stone: Node3D = _level.switches[i]
		_check(stone.done and stone.spare >= SPARE, "sun stone %d: %.1f of %.1f s left at the far end" % [i, stone.spare, stone.seconds])
	for i in _level.lanes.size():
		var left: float = _cross_spare.get(i, -1.0)
		_check(left >= SPARE, "ball lane %d: bot left the groove %.1f s before the next ball" % [i, left])


## Runs to the edge, jumps and dives once, as in tests/f_forest_run.gd.
func _dive_to(place: Vector3) -> bool:
	var start_respawns := _respawns
	for i in 240:
		var dir := _flat(_p.global_position, place).normalized()
		_steer(dir)
		var ahead := _p.global_position + dir * 0.6
		if _p.is_on_floor() and not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.6):
			break
		await _ticks(1)
	Input.action_press("jump")
	await _ticks(22)
	Input.action_release("jump")
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 90:
		if _p.is_on_floor():
			break
		_steer(_flat(_p.global_position, place).normalized())
		await _ticks(1)
	_release()
	return _respawns == start_respawns and _p.is_on_floor() and absf(_p.global_position.y - place.y) < 0.3 \
			and _flat(_p.global_position, place).length() < 3.7


## Stone by stone, without a stop: the plates of the shortcut drop away behind the bot.
func _shortcut() -> void:
	var way := LevelScript.shortcut()
	await _put(way[0])
	var begun := Game.time
	var ok := true
	for i in range(1, way.size()):
		ok = ok and await _go(way[i], 0.9)
	_check(ok, "shortcut from the oasis to the market: %.1f s" % (Game.time - begun))
	_check(not _level.get_node("Plate6").is_solid() or not _level.get_node("Plate5").is_solid(), "the cracked stones of the shortcut fall behind the player")


## Along the aqueduct over the arches, with a dive to the last one.
func _aqueduct() -> void:
	var bays := LevelScript.BAYS
	await _put(LevelScript.FLOORS[3][0])
	_check(await _go(bays[0]) and await _go(bays[1]), "two jumps along the aqueduct")
	_check(await _dive_to(bays[2]), "dive to the last arch: %s" % _p.global_position)
	await _go(bays[2] + Vector3.LEFT * 1.6, 0.5)
	_check(await _dive_to(bays[1]), "dive back: %s" % _p.global_position)
	_check(await _go(bays[0]) and await _go(LevelScript.FLOORS[3][0]), "back on the way")


func _optional_routes() -> void:
	await _shortcut()
	await _aqueduct()
	var islet: Vector3 = LevelScript.ISLANDS.islet[0]
	await _put(Vector3(42, 6, -44))
	_check(await _dive_to(islet), "dive reaches the islet: %s" % _p.global_position)
	_check(await _free_friend(3), "cage 4 freed")
	await _go(islet + Vector3.LEFT * 2.3, 0.5)
	_check(await _dive_to(Vector3(45, 6, -44)), "dive back to the oasis: %s" % _p.global_position)
	# Ground pound beside the high block, jump at once, grab the edge, pull up.
	await _put(Vector3(-4, 1, -45.6))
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
		_steer(Vector3.FORWARD)
		await _ticks(1)
		if _p.move == PlayerScript.Move.LEDGE:
			await _ticks(3)
			Input.action_press("jump")
			await _ticks(3)
			Input.action_release("jump")
		if _p.is_on_floor() and _p.global_position.y > 5.7:
			break
	_release()
	_check(_p.global_position.y > 5.7, "pound jump reaches the high block: %s" % _p.global_position)
	_check(await _free_friend(4), "cage 5 freed")


## The machines in a fresh level: closing again, mercy, falls through a sunken bridge, ball hits.
func _mechanics() -> void:
	_level.queue_free()
	await _ticks(3)
	Game.reset_run()
	Game.player = _p
	_level = LevelScript.new()
	add_child(_level)
	await _ticks(3)
	Game.start_level()
	var stone: Node3D = _level.switches[1]
	var slab: Node3D = _level.slabs[0]
	_check(not slab.is_solid(), "the bridge is down at first")
	await _put(stone.global_position)
	_check(stone.open and slab.is_solid(), "standing on the stone raises the bridge")
	await _ticks(300)
	_check(stone.time_left == stone.seconds, "no countdown while the player stands on the stone")
	# A slow player on the bridge is never dropped.
	await _put(Vector3(0, 1.03, -32))
	await _ticks(int(stone.seconds * 60) + 120)
	_check(_p.is_on_floor() and absf(_p.global_position.y - 1.03) < 0.1 and stone.open, "the bridge waits for a player who stands on it")
	await _put(Vector3(0, 1, -26))
	await _ticks(90)
	_check(not stone.open and not slab.is_solid(), "the bridge sinks when nobody needs it")
	# A fall over the sunken bridge leads back to the checkpoint.
	Game.hearts = 3
	var before := _respawns
	_p.global_position = Vector3(0, 1.2, -32)
	var frames := 0
	while _respawns == before and frames < 300:
		await _ticks(1)
		frames += 1
	_check(_respawns == before + 1 and frames < 130, "fall ends after %.1f s" % (frames / 60.0))
	await _ticks(40)
	_check(_p.is_on_floor(), "respawn stands on ground at %s" % _p.global_position)
	# The door comes up again, but not into the player.
	var door: Node3D = _level.doors[0]
	stone = _level.switches[0]
	await _put(stone.global_position)
	await _put(Vector3(0, 0, -6))
	_check(not door.is_solid(), "the door is open")
	await _ticks(int(stone.seconds * 60) + 120)
	_check(not door.is_solid() and absf(_p.global_position.y) < 0.2, "the door waits for a player in the doorway")
	await _put(Vector3(0, 0, 0))
	await _ticks(90)
	_check(door.is_solid(), "the door closes again")
	# Standing in a groove: one heart, pushed out to the side, still on the ground.
	for i: int in [0, 1, 5]:
		var lane: Node3D = _level.lanes[i]
		var spot: Vector3 = (lane.from as Vector3).lerp(lane.to, 0.6)
		await _put(spot + Vector3.UP * 0.1)
		Game.hearts = 3
		_log_hearts = 3
		for t in 700:
			if Game.hearts < 3:
				break
			await _ticks(1)
		await _ticks(50)
		_check(Game.hearts == 2 and lane.hits == 1 and not lane.in_lane(_p.global_position) and _p.is_on_floor(), "ball of lane %d costs one heart and pushes out of the groove: %s" % [i, _p.global_position])
	# A spot right beside the groove is safe.
	await _put(LevelScript.ramp_point(0, 0.53, 1.0) + Vector3.UP * 0.1)
	Game.hearts = 3
	await _ticks(600)
	_check(Game.hearts == 3, "the strip beside the groove is safe")
	# A cracked stone holds long enough to jump on, drops a player who waits, and comes back.
	var plate: Node3D = _level.get_node("Plate0")
	Game.hearts = 3
	before = _respawns
	await _put(plate.global_position)
	_check(plate.is_solid() and _p.is_on_floor(), "a cracked stone holds for a moment")
	frames = 0
	while _respawns == before and frames < 300:
		await _ticks(1)
		frames += 1
	_check(_respawns == before + 1, "it drops a player who waits, fall over after %.1f s" % (frames / 60.0))
	await _ticks(200)
	_check(plate.is_solid(), "it comes back")
