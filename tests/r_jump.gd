extends Node3D
## Numbers of the jump: latest press after an edge and earliest before a landing at 30, 60 and 120
## steps per second, tap and hold, float at the top, missed edges, air control, the ring on the
## ground (also on a moving platform), and the fall out of the world.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/r_jump.tscn

const PlayerScript := preload("res://scripts/player.gd")


class Mover extends AnimatableBody3D:
	func _physics_process(delta: float) -> void:
		position.x += 2.0 * delta


var _p: CharacterBody3D
var _fails := 0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.reset_run()
	Game.kill_y = -20.0
	_box(Vector3(0, -0.5, 0), Vector3(20, 1, 20))
	_p = PlayerScript.new()
	add_child(_p)
	Game.start_level()
	await _ticks(20)
	for rate: int in [30, 60, 120]:
		await _windows(rate)
	Engine.physics_ticks_per_second = 60
	await _press()
	await _heights()
	await _edges()
	await _air()
	await _ring()
	await _fall()
	Game.save = saved
	Game._save()
	print("RESULT r_jump: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", text])


func _ticks(count := 1) -> void:
	for i in count:
		await get_tree().physics_frame


func _box(center: Vector3, size: Vector3, body: PhysicsBody3D = StaticBody3D.new()) -> PhysicsBody3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.collision_layer = Game.WORLD
	body.position = center
	add_child(body)
	return body


func _place(pos: Vector3, settle := true) -> void:
	for action: String in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
		Input.action_release(action)
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, pos))
	await _ticks(Engine.physics_ticks_per_second / 4 if settle else 1)


## How late after leaving an edge, and how early before landing, a press still jumps.
func _windows(rate: int) -> void:
	Engine.physics_ticks_per_second = rate
	await _ticks(4)
	var late := 0
	for wait in range(1, rate / 3):
		await _place(Vector3(0, 0.05, 8.5))
		Input.action_press("move_back")
		while _p.is_on_floor():
			await _ticks()
		await _ticks(wait - 1)
		Input.action_press("jump")
		await _ticks(2)
		if _p.velocity.y <= 0.0:
			break
		late = wait
	var early := 0
	for before in range(1, rate / 3):
		await _place(Vector3(0, 2.0, 0), false)
		# Falling from the same height always takes the same number of steps.
		var steps := 0
		while not _p.is_on_floor():
			await _ticks()
			steps += 1
		await _place(Vector3(0, 2.0, 0), false)
		await _ticks(steps - before)
		Input.action_press("jump")
		await _ticks(before + 2)
		if _p.velocity.y <= 0.0:
			break
		early = before
	var step := maxf(2.0 / rate, 0.036)
	_check(absf(late / float(rate) - 0.12) < step and absf(early / float(rate) - 0.12) < step,
			"%d steps/s: jump up to %.0f ms after the edge, press up to %.0f ms before the landing" % [rate, late * 1000.0 / rate, early * 1000.0 / rate])


func _press() -> void:
	await _place(Vector3.ZERO)
	# Down and up between two steps of the physics, as a very quick tap does.
	Input.action_press("jump")
	Input.action_release("jump")
	await _ticks(2)
	_check(_p.velocity.y > 1.0, "a tap shorter than one step still jumps, on the press")


func _apex(hold: int) -> Array:
	await _place(Vector3.ZERO)
	Input.action_press("jump")
	var top := 0.0
	var up := 0
	var floating := 0
	var all := 0
	for i in 90:
		await _ticks()
		if i + 1 == hold:
			Input.action_release("jump")
		if _p.global_position.y > top:
			top = _p.global_position.y
			up = i
		if absf(_p.velocity.y) < 2.3 and not _p.is_on_floor():
			floating += 1
		if i > 3 and _p.is_on_floor():
			all = i
			break
	return [top, up, floating, all]


func _heights() -> void:
	var tap: Array = await _apex(2)
	var mid: Array = await _apex(10)
	var held: Array = await _apex(90)
	print("      tap %.2f m, 10 steps %.2f m, held %.2f m; held: up %.2f s, slow at the top %.2f s, down %.2f s" % [tap[0], mid[0], held[0], held[1] / 60.0, held[2] / 60.0, (held[3] - held[1]) / 60.0])
	_check(tap[0] < 1.3 and mid[0] > tap[0] + 0.2 and held[0] > mid[0] + 0.3, "height follows the hold")
	_check(held[2] >= 14 and held[3] - held[1] < held[1] + 4, "floats at the top, falls no slower than it rises")


## Feet that miss a ledge by a little get on it.
func _edges() -> void:
	var ledge := _box(Vector3(0, 0.75, -5), Vector3(4, 1.5, 4))  # top 1.5, front at z = -3
	await _place(Vector3(0, 0, -1))
	var saved_by := 0.0
	for miss: float in [0.05, 0.1, 0.15, 0.2, 0.3]:
		await _place(Vector3(0, 1.5 - miss, -2.55), false)
		_p.velocity = Vector3(0, -1, -5)
		Input.action_press("move_forward")
		await _ticks(6)
		if _p.global_position.y < 1.45:
			break
		saved_by = miss
	_check(saved_by >= 0.05, "feet up to %.2f m too low still step onto a ledge" % saved_by)
	ledge.free()
	var roof := _box(Vector3(0, 2.6, 0), Vector3(2, 0.4, 2))  # underside 2.4, edge at x = 1
	var slipped := 0.0
	for inside: float in [0.05, 0.1, 0.15, 0.2, 0.25, 0.3]:
		await _place(Vector3(1.4 - inside, 0, 0))
		Input.action_press("jump")
		await _ticks(26)
		if _p.global_position.y < 1.9:
			break
		slipped = inside
	_check(slipped >= 0.15, "a head up to %.2f m under a ceiling edge slips past it" % slipped)
	roof.free()


func _air() -> void:
	await _place(Vector3.ZERO)
	Input.action_press("jump")
	Input.action_press("move_right")
	await _ticks(14)
	var speed := _p.velocity.x
	Input.action_release("move_right")
	Input.action_press("move_left")
	var turn := 0
	while _p.velocity.x > 0.0 and turn < 60:
		await _ticks()
		turn += 1
	await _place(Vector3.ZERO)
	Input.action_press("jump")
	Input.action_press("move_right")
	await _ticks(12)
	Input.action_release("move_right")
	var from := _p.global_position.x
	while _p.velocity.x > 0.05:
		await _ticks()
	_check(speed > 6.8 and turn <= 12, "air control: %.1f m/s, turned round in %.2f s, let go stops in %.2f m" % [speed, turn / 60.0, _p.global_position.x - from])


func _ring() -> void:
	var ring: MeshInstance3D = _p.get_node("LandingRing")
	await _place(Vector3.ZERO)
	_check(not ring.visible, "no ring on the ground")
	Input.action_press("jump")
	await _ticks(20)
	_check(ring.visible and absf(ring.global_position.y - 0.05) < 0.01 and Vector2(ring.global_position.x - _p.global_position.x, ring.global_position.z - _p.global_position.z).length() < 0.01, "ring under the jump at %s" % ring.global_position)
	var mover: Mover = _box(Vector3(0, 1.0, 5), Vector3(3, 0.5, 3), Mover.new())
	await _place(Vector3(0, 4, 5), false)
	await _ticks(12)
	_check(ring.visible and absf(ring.global_position.y - 1.3) < 0.02, "ring on a moving platform at %.2f" % ring.global_position.y)
	mover.free()
	await _place(Vector3(0, 3, 40), false)
	await _ticks(5)
	_check(not ring.visible and _p.ground_below().is_empty(), "no ring over a hole")


func _fall() -> void:
	Game.hearts = 3
	Game.checkpoint = Transform3D(Basis.IDENTITY, Vector3(2, 0.1, 2))
	await _place(Vector3(0, -15, 40), false)
	var steps := 0
	while _p.global_position.y < -1.0 and steps < 200:
		await _ticks()
		steps += 1
	_check(_p.global_position.distance_to(Vector3(2, 0.1, 2)) < 0.3 and Game.hearts == 2, "below the world: back at the checkpoint after %.1f s, one heart" % (steps / 60.0))
	_p.global_position = Vector3(0, -15, 40)
	Game.unstuck()
	await _ticks(2)
	_check(_p.global_position.distance_to(Vector3(2, 0.1, 2)) < 0.3 and Game.hearts == 2, "Takıldım: checkpoint, no heart")
