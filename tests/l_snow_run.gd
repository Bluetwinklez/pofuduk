extends Node3D
## A bot plays "Kar Tepeleri" with the real player (no camera: move_forward is -Z).
## Proves that the main path, the cages, the optional routes and the new mechanics work.

const LevelScript := preload("res://scripts/levels/level_snow.gd")
const PlayerScript := preload("res://scripts/player.gd")
const BossBot := preload("res://tests/boss_bot.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]
const ISLET_WIND_DIVE_Y := 15.4
## The dive is pressed this far from the middle of the column, on the way to the islet.
const ISLET_WIND_DIVE_AT_M := 3.0
## Waypoint after which the bot frees this cage: cage index -> [waypoint, spot next to the cage].
const CAGE_STOPS := {
	0: [Vector3(0, 1, -16), Vector3(-4.5, 1, -20)],
	1: [Vector3(-47, 4.2, -70), Vector3(-43.5, 4.2, -74.5)],
	3: [Vector3(-17.5, 17, -91), Vector3(-10.5, 17, -93)],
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
	Game.save.level = "snow"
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
	print("RESULT snow run: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_hearts(hearts: int, _max: int) -> void:
	if hearts < _log_hearts:
		_hurt += 1
		print("  heart lost at %s, %.1f s" % [_p.global_position, Game.time])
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


## Jumps into a column, waits until it has carried the player up, then steers to the landing.
func _fly(index: int, landing: Vector3) -> bool:
	var wind: Node3D = _level.get_node("Wind%d" % index)
	var start_respawns := _respawns
	for i in 480:
		if _respawns > start_respawns:
			break
		if _p.global_position.y > landing.y + 0.7:
			Input.action_release("jump")
			return await _go(landing, 0.9)
		var to := _flat(_p.global_position, wind.global_position)
		_steer(to.limit_length(1.0))
		if _p.is_on_floor():
			var ahead := _p.global_position + to.normalized() * 0.7
			if not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.6):
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  wind %d failed at %s" % [index, _p.global_position])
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
		if stop[1] == "wind":
			ok = await _fly(stop[2], stop[0])
		elif stop[1] == "boss":
			ok = await BossBot.snow(self, _level.boss)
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


func _dive_once(dir: Vector3) -> void:
	_steer(dir)
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 90:
		if _p.is_on_floor():
			break
		await _ticks(1)
	_release()


func _optional_routes() -> void:
	# Out of the first wind over the void with a dive to the side islet, and back.
	await _put(Vector3(-40, 10.4, -91))
	var islet: Vector3 = LevelScript.ISLAND_TOP.islet
	var wind: Node3D = _level.get_node("Wind1")
	var toward := _flat(wind.global_position, islet).normalized()
	var back := wind.global_position - toward * 0.8
	var ready_to_dive := false
	for i in 320:
		_steer(_flat(_p.global_position, back).limit_length(1.0))
		if _p.is_on_floor() and _p.global_position.x > -39.3:
			Input.action_press("jump")
		if _p.global_position.y >= ISLET_WIND_DIVE_Y and _flat(_p.global_position, back).length() < 0.5:
			ready_to_dive = true
			break
		await _ticks(1)
	_check(ready_to_dive, "wind lifts to the islet takeoff: %s" % _p.global_position)
	_release()
	for i in 90:
		if _flat(wind.global_position, _p.global_position).dot(toward) >= ISLET_WIND_DIVE_AT_M:
			break
		_steer(_flat(_p.global_position, islet).normalized())
		await _ticks(1)
	await _dive_once(_flat(_p.global_position, islet).normalized())
	_check(_p.is_on_floor() and absf(_p.global_position.y - islet.y) < 0.1 \
			and _flat(_p.global_position, islet).length() < 3.4, "dive out of the wind reaches the islet: %s" % _p.global_position)
	_check(await _free_friend(2), "cage 3 freed")
	await _go(islet + _flat(islet, wind.global_position).normalized() * 2.15, 0.4)
	_steer(_flat(_p.global_position, wind.global_position).normalized())
	Input.action_press("jump")
	await _ticks(20)
	Input.action_release("jump")
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 200:
		_steer(_flat(_p.global_position, wind.global_position).limit_length(1.0))
		await _ticks(1)
		if _p.global_position.y > 14.6 and _flat(_p.global_position, wind.global_position).length() < 1.5:
			break
	_check(_p.global_position.y > 14.6 and _flat(_p.global_position, wind.global_position).length() < 2.5, "dive back into the wind: %s" % _p.global_position)
	_check(await _go(LevelScript.ISLAND_TOP.needle), "on to the needle")
	await _pound_rock()
	await _floe()
	await _shaft()


## Last ground before the edge, half a metre back.
func _edge(from: Vector3, dir: Vector3) -> Vector3:
	for i in 200:
		var spot := from + dir * i * 0.1
		if not _ray(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 0.6):
			return from + dir * (i * 0.1 - 0.5)
	return from


## Runs up over the last metres and leaves at full speed at the edge.
func _run_up(from: Vector3, dir: Vector3) -> void:
	var edge := _edge(from, dir)
	await _go(edge - dir * 2.0, 0.3)
	_steer(dir)
	for i in 60:
		if (_p.global_position - edge).dot(dir) > 0.0:
			break
		await _ticks(1)


func _jump_and_dive(from: Vector3, to: Vector3) -> void:
	var dir := _flat(from, to).normalized()
	await _run_up(from, dir)
	Input.action_press("jump")
	await _ticks(22)
	Input.action_release("jump")
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 90:
		if _p.is_on_floor():
			break
		await _ticks(1)
	_release()


## Two hops over the floe with one dive each, instead of the ice bridge with the corner.
func _floe() -> void:
	var floe: Vector3 = LevelScript.ISLAND_TOP.floe
	await _put(Vector3(-6.4, 1, -22.9))
	await _jump_and_dive(Vector3(-6.4, 1, -22.9), floe)
	_check(_p.is_on_floor() and absf(_p.global_position.y - floe.y) < 0.2, "dive to the floe: %s" % _p.global_position)
	await _jump_and_dive(floe, Vector3(-22.4, 1.8, -38.5))
	_check(_p.is_on_floor() and _p.global_position.y > 1.6, "dive on to the village: %s" % _p.global_position)


## Wall jumps between the two rocks, then straight into the last wind.
func _shaft() -> void:
	await _put(Vector3(31.8, 23.4, -150.6))
	var begun := Engine.get_physics_frames()
	var side := Vector3.RIGHT
	Input.action_press("jump")
	for i in 420:
		_steer(side)
		await _ticks(1)
		if i > 10:
			Input.action_release("jump")
		if _p.is_on_floor() and _p.global_position.y > 30.6:
			break
		if _p.move == PlayerScript.Move.LEDGE:
			await _ticks(2)
			Input.action_press("jump")
			await _ticks(2)
		elif _p.is_on_wall() and not _p.is_on_floor() and _p.get_wall_normal().dot(side) < -0.5 and _p.velocity.y < 3.0:
			await _ticks(2)
			Input.action_press("jump")
			await _ticks(2)
			side = -side
	_release()
	_check(_p.is_on_floor() and _p.global_position.y > 30.6, "wall jumps reach the top of the shaft: %s" % _p.global_position)
	_check(await _fly(4, Vector3(23, 37, -146.5)), "from the shaft into the last wind and onto the summit")
	print("shaft short cut takes %.1f s" % ((Engine.get_physics_frames() - begun) / 60.0))


## Ground pound in front of the rock, jump at once, grab the edge, pull up.
func _pound_rock() -> void:
	await _put(Vector3(-49.9, 1.8, -40))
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
		_steer(Vector3.LEFT)
		await _ticks(1)
		if _p.move == PlayerScript.Move.LEDGE:
			await _ticks(3)
			Input.action_press("jump")
			await _ticks(3)
			Input.action_release("jump")
		if _p.is_on_floor() and _p.global_position.y > 6.6:
			break
	_release()
	_check(_p.global_position.y > 6.6, "pound jump reaches the rock: %s" % _p.global_position)
	_check(await _free_friend(4), "cage 5 freed")


func _mechanics() -> void:
	# Ice: the same stop takes much longer than on snow.
	var slides: Array[float] = []
	for spot: Vector3 in [Vector3(-50, 1.8, -45), Vector3(0, 0.06, 0.8)]:
		await _put(spot)
		_p.velocity = Vector3(0, 0, -7)
		_steer(Vector3.FORWARD)
		await _ticks(8)
		_release()
		var from := _p.global_position
		await _ticks(90)
		slides.append(_flat(from, _p.global_position).length())
	_check(slides[0] < 1.0 and slides[1] > 2.0 and slides[1] < 5.0, "sliding on after letting go: snow %.2f m, ice %.2f m" % slides)
	# Plate: holds, falls, comes back. The snow bed below catches the player.
	var plate: Node3D = _level.get_node("Plate1")
	await _put(plate.global_position)
	var held := _p.global_position.y > 1.7
	await _ticks(60)
	_check(held and _p.global_position.y < 0.0, "plate holds 0.5 s, then drops the player into the snow bed")
	_check(await _go(Vector3(-39.6, -0.2, -45)) and await _go(Vector3(-44, 1.8, -45)), "way back up from the snow bed")
	await _ticks(240)
	_check(plate.phase == 0 and _ray(plate.global_position + Vector3.UP, plate.global_position + Vector3.DOWN * 0.3), "plate is back")
	# Wind: the player hovers without input, and a ground pound still goes down.
	await _put(Vector3(-47, 4.2, -80))
	await _ticks(180)
	var hover := _p.global_position.y
	_check(absf(hover - 11.9) < 0.6, "hover height %.2f, wanted 11.9" % hover)
	Input.action_press("roll")
	await _ticks(3)
	Input.action_release("roll")
	var lowest := INF
	for i in 60:
		await _ticks(1)
		lowest = minf(lowest, _p.global_position.y)
	_check(lowest < 4.4, "ground pound breaks out of the wind")
	# A fall costs one heart and leads back to the checkpoint without a long wait.
	await _put(Vector3(-47, 4.2, -72))
	Game.hearts = 3
	var before := _respawns
	_p.global_position = Vector3(8, 17, -80)
	var frames := 0
	while _respawns == before and frames < 300:
		await _ticks(1)
		frames += 1
	_check(_respawns == before + 1 and frames < 110, "fall ends after %.1f s" % (frames / 60.0))
	await _ticks(30)
	_check(_p.is_on_floor(), "respawn stands on ground at %s" % _p.global_position)
