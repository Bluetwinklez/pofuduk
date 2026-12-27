extends RefCounted
## Runs both fights from the route tests with the real player and normal controls.
## `host` is a test with _p, _steer, _ticks,
## _release and _respawns.

const SnowBoss := preload("res://scripts/things/boss_snow.gd")
const SkyBoss := preload("res://scripts/things/boss_sky.gd")


static func _flat(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0, to.z - from.z)


static func _press_jump(host: Node, wanted: bool) -> void:
	var p: CharacterBody3D = host._p
	if wanted and p.is_on_floor() and not Input.is_action_pressed("jump"):
		Input.action_press("jump")
	elif not wanted or p.velocity.y <= 0.0 and not p.is_on_floor():
		Input.action_release("jump")


## Hides behind a pillar until Tostop has rolled into it, then jumps on it.
static func snow(host: Node, target: Node3D, seconds := 120.0) -> bool:
	var boss := target as SnowBoss
	var p: CharacterBody3D = host._p
	var begun: float = Game.time
	var respawns: int = host._respawns
	for t in int(seconds * 60):
		if boss.is_friend():
			host._release()
			print("  Tostop is a friend after %.1f s" % (Game.time - begun))
			return true
		if host._respawns > respawns:
			break
		var here := p.global_position
		var to_boss := _flat(here, boss.global_position)
		var wish := Vector3.ZERO
		var jump := false
		if boss.state == SnowBoss.State.DIZZY:
			wish = to_boss.normalized()
			jump = to_boss.length() < 3.6 or not p.is_on_floor()
		elif boss.state == SnowBoss.State.WAIT:
			wish = _flat(here, boss.center)
		elif boss.state == SnowBoss.State.ROLL:
			jump = to_boss.length() < 3.8 and boss._marks.covers(here)
		elif boss.state != SnowBoss.State.HURT:
			var best := Vector3.INF
			for i in boss.pillars.count():
				if boss.pillars.stands(i):
					var spot: Vector3 = boss.pillars.place(i)
					spot += _flat(boss.global_position, spot).normalized() * 2.2
					if _flat(here, spot).length() < _flat(here, best).length():
						best = spot
			if best.is_finite() and _flat(here, best).length() > 0.3:
				wish = _flat(here, best)
				# Round a pillar that is in the way, and round the boss.
				for i in boss.pillars.count():
					if not boss.pillars.stands(i):
						continue
					var off := _flat(boss.pillars.place(i), here)
					if off.length() < 2.4 and off.dot(wish) < 0.0:
						var side := off.cross(Vector3.UP).normalized()
						wish = side * (2.0 if side.dot(wish) >= 0.0 else -2.0) + off.normalized() * 0.5
		host._steer(wish.limit_length(1.0) if wish.length() > 0.1 else Vector3.ZERO)
		_press_jump(host, jump)
		await host._ticks(1)
	host._release()
	print("  Tostop won: state %d, hits %d, player %s" % [boss.state, boss.hits, p.global_position - boss.center])
	return false


## Leaves the marked spots, runs against the wind, and rides the pad beside which Somurt hangs.
static func sky(host: Node, target: Node3D, seconds := 150.0) -> bool:
	var boss := target as SkyBoss
	var p: CharacterBody3D = host._p
	var begun: float = Game.time
	var respawns: int = host._respawns
	var thrown := false
	for t in int(seconds * 60):
		if boss.is_friend():
			host._release()
			print("  Somurt is a friend after %.1f s" % (Game.time - begun))
			for i in 90:
				await host._ticks(1)
			return true
		if host._respawns > respawns:
			break
		var here := p.global_position
		var high := here.y - boss.center.y
		var wish := Vector3.ZERO
		var jump := false
		if p.is_on_floor():
			thrown = false
		match boss.state:
			SkyBoss.State.TIRED:
				var pad: Vector3 = boss.pads[boss.low_pad]
				var to_pad := _flat(here, pad)
				thrown = thrown or p.velocity.y > 5.0 and high > 1.4 and to_pad.length() < 1.9
				if thrown:
					wish = _flat(here, boss.global_position) * 1.5
				else:
					wish = to_pad * 1.2
					jump = high < 0.05 and to_pad.length() < 3.0 or not p.is_on_floor()
			SkyBoss.State.WAIT:
				wish = _flat(here, boss.center)
			_:
				if _flat(boss.center, here).length() > 6.0:
					wish = _flat(here, boss.center) * 0.15
				for spot: Vector3 in boss.spots:
					var off := _flat(spot, here)
					if off.length() < SkyBoss.SPOT_RADIUS + 0.6:
						wish = off.normalized() if off.length() > 0.1 else _flat(here, boss.center).normalized() + Vector3(0.1, 0, 0)
				if boss.state in [SkyBoss.State.WARN_WIND, SkyBoss.State.WIND]:
					wish = -boss.wind_way if _flat(boss.center, here).dot(-boss.wind_way) < 5.0 else Vector3.ZERO
				if boss.state == SkyBoss.State.WARN_BOLTS and boss._marks.covers(here):
					jump = SkyBoss.BOLTS_WARN[boss.hits] * boss.patience() - boss._age < 0.28
		host._steer(wish.limit_length(1.0) if wish.length() > 0.1 else Vector3.ZERO)
		_press_jump(host, jump)
		await host._ticks(1)
	host._release()
	print("  Somurt won: state %d, hits %d, player %s" % [boss.state, boss.hits, p.global_position - boss.center])
	return false
