extends "res://tests/palm_bot.gd"
## Exercise the local deck with a real passenger and the island collision shapes.

const Vent := preload("res://scripts/things/palm_vent.gd")

var _raft: Raft


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = "palm"
	Game.save.character = "chick"
	Game.in_hub = false
	Game.brave = false
	Game.reset_run()
	_level = LevelScript.new()
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_level)
	_raft = _level.rafts[0]
	_p = PlayerScript.new()
	_p.process_mode = Node.PROCESS_MODE_PAUSABLE
	_p.position = _raft.point_a + Vector3.BACK * 5.0
	add_child(_p)
	await _ticks(5)
	Game.start_level()
	await _ticks(90)
	_check(_raft.state == Raft.State.WAIT and _raft.position == _raft.point_a, "waits for a passenger")
	var normal := await _cross(false)
	var reduced := await _cross(true)
	_check(normal == reduced, "same boarding, ride and return times with reduced motion")
	await _fall()
	await _reboard()
	await _spring_launches()
	await _raft_launches()
	_release()
	Game.room_active = false
	Game.save = saved
	print("RESULT z_raft: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _cross(reduced: bool) -> Vector3i:
	Game.save.reduce_motion = reduced
	await _ticks(10)
	_check((_raft._marks.scale.y == 1.0) == reduced, "waiting marks respect reduced motion")
	_p.position = _raft.point_a + Vector3.UP * 0.1
	_p.velocity = Vector3.ZERO
	for i in 15:
		if _p.is_on_floor():
			break
		await _ticks(1)
	var boarding := 0
	while _raft.state == Raft.State.WAIT and boarding < 60:
		await _ticks(1)
		boarding += 1
	_check(boarding == 30 and _raft.state == Raft.State.RIDE, "boards for %d ticks" % boarding)
	var ride := 0
	var aboard := true
	while not _raft.docked() and ride < 500:
		if ride == 120:
			await _pause()
			ride += 20
		await _ticks(1)
		ride += 1
		aboard = aboard and _p.is_on_floor() and _p.position.distance_to(_raft.position) < 0.5
	_check(ride == 480 and aboard and _raft.position.is_equal_approx(_raft.point_b),
		"arrives with passenger after %d ticks" % ride)
	await _ticks(330)
	_check(_raft.docked() and _p.is_on_floor(), "standing at B never starts a return")
	await _put(_raft.point_b + Vector3.FORWARD * 6.0 + Vector3.DOWN * 1.2)
	_check(_raft.docked(), "stays near the far landing")
	await _put(_raft.point_a + Vector3.BACK * 5.0)
	var returning := 30
	while _raft.state != Raft.State.WAIT and returning < 300:
		await _ticks(1)
		returning += 1
	_check(returning <= 300 and _raft.position.is_equal_approx(_raft.point_a), "empty return in %d ticks" % returning)
	return Vector3i(boarding, ride, returning)


func _pause() -> void:
	var before := Game.time
	var deck := _raft.position
	var clock := _raft._clock
	var passenger := _p.position
	Game.set_paused(true)
	await _ticks(20)
	_check(Game.time == before and deck == _raft.position and clock == _raft._clock and passenger == _p.position,
		"solo pause holds the clock, deck and rider")
	Game.set_paused(false)
	_raft.running = false
	await _ticks(10)
	_check(deck == _raft.position and clock == _raft._clock, "running false holds the crossing")
	_raft.running = true
	Game.room_active = true
	Game.set_paused(true)
	before = Game.time
	await _ticks(20)
	_check(Game.time > before and _raft._clock > clock and _raft.position != deck and _p.is_on_floor(),
		"room pause advances the level and carries the passenger")
	Game.set_paused(false)
	Game.room_active = false


func _fall() -> void:
	await _put(_raft.point_a)
	await _ticks(100)
	await _put(_raft.point_a + Vector3.BACK * 5.0)
	_check(_raft.state == Raft.State.RIDE and _raft._toward_b, "fall does not reverse the crossing")
	await _ticks(360)
	_check(_raft.state == Raft.State.RIDE and not _raft._toward_b, "finishes the crossing before returning")
	await _ticks(250)
	_check(_raft.state == Raft.State.WAIT, "back at A after a fall")


func _reboard() -> void:
	await _put(_raft.point_b + Vector3.FORWARD * 6.0 + Vector3.DOWN * 1.2)
	await _ticks(220)
	_check(_raft.docked(), "empty deck answers the far landing")
	_p.position = _raft.point_b + Vector3.UP * 0.1
	await _ticks(18)
	_check(_raft.docked(), "the deck holds while boarding at B")
	await _put(_raft.point_b + Vector3.FORWARD * 6.0 + Vector3.DOWN * 1.2)
	await _ticks(30)
	_check(_raft.docked(), "an interrupted boarding resets the timer")
	_p.position = _raft.point_b + Vector3.UP * 0.1
	await _ticks(25)
	_check(_raft.docked(), "the second boarding gets a full half second")
	await _ticks(15)
	_check(_raft.state == Raft.State.RIDE and not _raft._toward_b and _raft._duration == 8.0,
		"stepping off and back on starts a passenger return")
	await _ticks(480)
	_check(_raft.state == Raft.State.WAIT and _p.is_on_floor() and _p.position.distance_to(_raft.point_a) < 0.5,
		"return passenger reaches A")
	await _ticks(120)
	_check(_raft.state == Raft.State.WAIT, "a passenger back at A is not carried off again")
	await _put(_raft.point_a + Vector3.BACK * (_raft.SIZE.z * 0.5 + 0.15))
	await _ticks(90)
	_check(_raft.state == Raft.State.WAIT, "standing on the bank beside the deck does not send it off")
	# Board the empty deck while it comes back: it may leave again at once.
	await _put(_raft.point_b + Vector3.FORWARD * 6.0 + Vector3.DOWN * 1.2)
	await _ticks(260)
	await _put(_raft.point_a + Vector3.BACK * 5.0)
	_check(_raft.state == Raft.State.RIDE and not _raft._toward_b, "the empty deck is on its way back")
	_p.position = _raft.position + Vector3.UP * 0.1
	await _ticks(300)
	_check(_raft.state == Raft.State.RIDE and _raft._toward_b and _p.is_on_floor(), "boarded on the way back, it sets off at A")
	await _ticks(480)


func _spring_launches() -> void:
	Game.save.reduce_motion = false
	var spring: Vent = _level.vents[0]
	for held: bool in [false, true]:
		var landed := 0
		for i in 16:
			await _put(spring.position + Vector3.BACK * 3.0)
			spring.phase = i * 0.25
			spring._spent = false
			var lifts := spring.lifts
			_steer(Vector3.FORWARD)
			for tick in 300:
				if spring.lifts > lifts:
					break
				if _flat(_p.position, spring.position).length() < 0.45:
					_release()
				await _ticks(1)
			if held:
				_steer(Vector3.FORWARD)
			else:
				_release()
			if await _landed(spring, lifts):
				landed += 1
			else:
				print("FAIL spring ", i, " held ", held, " at ", _p.position)
		_check(landed == 16, "spring: %d/16 land, held %s" % [landed, held])


func _landed(vent: Vent, lifts: int) -> bool:
	for tick in 75:
		await _ticks(1)
		if vent.lifts > lifts and tick > 5 and _p.is_on_floor():
			break
	_release()
	return vent.lifts == lifts + 1 and _p.is_on_floor() and absf(_p.position.y - vent.global_position.y - 4.0) < 0.2


func _raft_launches() -> void:
	var landed := 0
	for held: bool in [false, true]:
		for i in 16:
			var deck: Raft = _level.rafts[1 + i % 5]
			var vent: Vent = deck.vent
			deck.running = false
			deck.state = Raft.State.DOCKED
			deck.position = deck.point_b
			var edge := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * 1.2
			await _put(deck.point_b + edge)
			vent.phase = Vent.OPEN_AT + i / 16.0
			vent._spent = false
			deck.running = true
			var lifts := vent.lifts
			if held:
				_steer(Vector3.FORWARD)
			if await _landed(vent, lifts):
				landed += 1
			else:
				print("FAIL launch ", i, " held ", held, " at ", _p.position)
	_check(landed == 32, "%d/32 edge launches land on the next island" % landed)
