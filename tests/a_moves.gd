extends Node3D
## Player controller test. No camera, so move_forward is -Z and move_right is +X.
## godot --headless --path . res://tests/a_moves.tscn

const PlayerScript := preload("res://scripts/player.gd")
const ACTIONS := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]
const SINGLE_DIVE_RANGE_M := 8.0
const GAP_DIVE_TIMING_FRAMES := 24


class Dummy extends StaticBody3D:
	var hits: Array[StringName] = []
	func hit(_from: Node3D, kind: StringName) -> void:
		hits.append(kind)


class Mover extends AnimatableBody3D:
	var speed := Vector3(2, 0, 0)
	func _physics_process(delta: float) -> void:
		position += speed * delta


var p: CharacterBody3D
var failed := 0


func _ready() -> void:
	var saved := Game.character_id()
	Game.reset_run()
	Game.kill_y = -20.0
	# Main floor, top at y = 0.
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	p = PlayerScript.new()
	add_child(p)
	await _frames(20)
	_check("idle in title", p.is_on_floor() and p.global_position.length() < 0.05, p.global_position)
	Input.action_press("move_forward")
	await _frames(20)
	_check("no input in title", p.global_position.length() < 0.05, p.global_position)
	Game.start_level()

	await _test_run()
	await _test_jumps()
	await _test_gaps()
	await _test_step()
	await _test_roll()
	await _test_attacks()
	await _test_pound()
	await _test_walls()
	await _test_ledge()
	await _test_platform()
	await _test_api()
	await _test_damage()
	await _test_characters()

	Game.set_character(saved)
	print("RESULT a_moves: ", "ok" if failed == 0 else "%d FAILED" % failed)
	get_tree().quit(mini(failed, 1))


func _test_run() -> void:
	await _place(Vector3(0, 0, 20))
	Input.action_press("move_forward")
	var frames := 0
	while -p.velocity.z < 6.9 and frames < 60:
		await _frames(1)
		frames += 1
	_check("run 7 m/s, reached in < 0.2 s", frames < 12 and absf(p.velocity.z + 7.0) < 0.15, [frames, p.velocity.z])
	await _frames(20)
	_check("faces travel", (-p.global_basis.z).dot(Vector3.FORWARD) > 0.99, -p.global_basis.z)
	var from := p.global_position.z
	Input.action_release("move_forward")
	await _frames(20)
	_check("stops short", absf(p.global_position.z - from) < 0.8 and p.velocity.length() < 0.05, p.global_position.z - from)
	Input.action_press("move_forward", 0.5)
	await _frames(30)
	_check("half stick walks", absf(p.velocity.z) > 1.5 and absf(p.velocity.z) < 4.5, p.velocity.z)
	await _release()


func _test_jumps() -> void:
	await _place(Vector3.ZERO)
	var apex := await _jump_apex(60)
	_check("held jump apex 2.6", absf(apex - 2.6) < 0.26, apex)
	apex = await _jump_apex(2)
	_check("tap jump apex 1.1", absf(apex - 1.1) < 0.15, apex)
	apex = await _jump_apex(10)
	_check("medium jump between", apex > 1.2 and apex < 2.4, apex)
	# Buffer: press 5 frames before landing.
	await _place(Vector3(0, 2, 0), false)
	while p.global_position.y > 0.6:
		await _frames(1)
	Input.action_press("jump")
	var top := 0.0
	for i in 40:
		await _frames(1)
		if p.velocity.y > 0.0:
			top = maxf(top, p.global_position.y)
	_check("jump buffer", top > 2.0, top)
	await _release()


func _test_gaps() -> void:
	# Platform edges at z = -100; the far side starts after the gap. Tops at y = 10.
	for data: Array in [[3.5, "jump", true], [5.0, "jump", true], [6.5, "dive", true], [SINGLE_DIVE_RANGE_M, "dive", true], [9.5, "dive", false]]:
		var near := _box(Vector3(0, 9.5, -95), Vector3(4, 1, 10))
		var far := _box(Vector3(0, 9.5, -110 - data[0]), Vector3(4, 1, 20))
		await _place(Vector3(0, 10, -92))
		Input.action_press("move_forward")
		while p.global_position.z > -99.8:
			await _frames(1)
		Input.action_press("jump")
		await _frames(GAP_DIVE_TIMING_FRAMES)
		if data[1] == "dive":
			Input.action_press("attack")
		await _until_floor(90)
		var landed: bool = p.is_on_floor() and p.global_position.z < -100.0 - data[0] + 0.45 and p.global_position.y > 9.5
		_check("gap %.1f by %s = %s" % [data[0], data[1], data[2]], landed == data[2], p.global_position)
		await _release()
		near.queue_free()
		far.queue_free()
		await _frames(2)
	# Single-dive reach: jump, dive at the top, and measure back at y = 10.
	var start := _box(Vector3(0, 9.5, -95), Vector3(4, 1, 10))
	await _place(Vector3(0, 10, -92))
	Input.action_press("move_forward")
	while p.global_position.z > -99.8:
		await _frames(1)
	Input.action_press("jump")
	await _frames(GAP_DIVE_TIMING_FRAMES)
	Input.action_press("attack")
	await _frames(4)
	Input.action_release("attack")
	while p.global_position.y > 10.0:
		await _frames(1)
	print("info  reach with one dive: %.1f m" % (-100.0 - p.global_position.z))
	await _release()
	start.queue_free()
	# Coyote: jump 5 frames after leaving the edge.
	var ledge := _box(Vector3(0, 9.5, -95), Vector3(4, 1, 10))
	await _place(Vector3(0, 10, -97))
	Input.action_press("move_forward")
	while p.is_on_floor():
		await _frames(1)
	await _frames(4)
	Input.action_press("jump")
	await _frames(12)
	_check("coyote jump", p.global_position.y > 11.0, p.global_position.y)
	await _release()
	ledge.queue_free()


func _test_step() -> void:
	var step := _box(Vector3(0, 1, -10), Vector3(6, 2, 4))
	await _place(Vector3(0, 0, -5))
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _frames(35)
	await _until_floor(60)
	_check("2 m step by jump", absf(p.global_position.y - 2.0) < 0.05, p.global_position)
	await _release()
	step.queue_free()


func _test_roll() -> void:
	# Tunnel 0.8 m high, 4 m long; and a long one that outlasts the roll.
	for length: float in [4.0, 9.0]:
		var roof := _box(Vector3(0, 1.8, -length * 0.5), Vector3(6, 2, length))
		await _place(Vector3(0, 0, 0.8))
		Input.action_press("move_forward")
		await _frames(1)
		Input.action_press("roll")
		var tall_inside := false
		for i in 130:
			await _frames(1)
			var z := p.global_position.z
			if z < -0.2 and z > -length + 0.2 and p._collider.shape == p._tall:
				tall_inside = true
		_check("roll through %.0f m tunnel" % length, p.global_position.z < -length and not tall_inside, p.global_position)
		_check("stands again", not p.is_rolling(), p.move)
		await _release()
		roof.queue_free()
	# Without a roll the tunnel is closed.
	var wall := _box(Vector3(0, 1.8, -2), Vector3(6, 2, 4))
	await _place(Vector3(0, 0, 0.8))
	Input.action_press("move_forward")
	await _frames(60)
	_check("running does not fit", p.global_position.z > 0.3, p.global_position.z)
	await _release()
	wall.queue_free()
	# Distance and speed on open floor.
	await _place(Vector3(0, 0, 10))
	Input.action_press("roll")
	await _frames(4)
	var speed := p.velocity.length()
	await _frames(26)
	_check("roll 11 m/s, about 5.5 m", absf(speed - 11.0) < 0.1 and absf(10.0 - p.global_position.z - 5.5) < 0.6, [speed, 10.0 - p.global_position.z])
	await _release()


func _test_attacks() -> void:
	var enemy := _dummy(Vector3(0, 0.5, -1.6), Game.ENEMY)
	var crate := _dummy(Vector3(0.6, 0.5, -1.7), Game.WORLD | Game.HITTABLE)
	var behind := _dummy(Vector3(0, 0.5, 2.0), Game.ENEMY)
	await _place(Vector3.ZERO)
	Input.action_press("attack")
	await _frames(40)
	_check("attack hits front once", enemy.hits == [&"attack"] and crate.hits == [&"attack"] and behind.hits.is_empty(), [enemy.hits, crate.hits, behind.hits])
	await _release()
	enemy.hits.clear()
	crate.hits.clear()
	await _place(Vector3(0, 1.5, 2.5), false)
	Input.action_press("attack")
	await _frames(50)
	_check("dive hits", enemy.hits.has(&"dive"), enemy.hits)
	await _release()
	enemy.hits.clear()
	await _place(Vector3(0, 0, 1.0))
	Input.action_press("roll")
	await _frames(40)
	_check("roll hits", enemy.hits == [&"roll"], enemy.hits)
	await _release()
	enemy.queue_free()
	crate.queue_free()
	behind.queue_free()
	# Keep all five attack presses in the same airtime.
	await _place(Vector3(0, 25, 25), false)
	var dives := 0
	var stayed_airborne := true
	for i in 5:
		Input.action_press("attack")
		await _frames(2)
		stayed_airborne = stayed_airborne and not p.is_on_floor()
		if p.velocity.y > 2.5:
			dives += 1
		Input.action_release("attack")
		await _frames(15)
	_check("exactly one dive in the air", stayed_airborne and dives == 1, dives)
	await _until_floor(120)
	_check("dive lands in a slide", p.move == p.Move.SLIDE, p.move)
	Input.action_press("jump")
	await _frames(4)
	_check("jump cancels slide", p.velocity.y > 5.0, p.velocity.y)
	await _release()


func _test_pound() -> void:
	var near := _dummy(Vector3(1.9, 0.5, 0), Game.ENEMY)  # its edge is at 1.4 m
	var far := _dummy(Vector3(2.9, 0.5, 0), Game.ENEMY)  # its edge is at 2.4 m
	await _place(Vector3.ZERO)
	Input.action_press("jump")
	await _frames(20)
	Input.action_release("jump")
	Input.action_press("roll")
	await _frames(3)
	_check("is_pounding", p.is_pounding(), p.move)
	await _until_floor(60)
	_check("pound hits near only", near.hits == [&"pound"] and far.hits.is_empty(), [near.hits, far.hits])
	await _frames(5)
	Input.action_press("jump")
	var apex := 0.0
	for i in 60:
		await _frames(1)
		apex = maxf(apex, p.global_position.y)
	_check("super jump 4 m", absf(apex - 4.0) < 0.3, apex)
	await _release()
	near.queue_free()
	far.queue_free()


func _test_walls() -> void:
	# Parallel walls, inner faces 3 m (then 3.5 m) apart, 14 m high, along Z.
	for gap: float in [2.5, 3.0, 3.5]:
		var left := _box(Vector3(-gap * 0.5 - 0.5, 7, 0), Vector3(1, 14, 6))
		var right := _box(Vector3(gap * 0.5 + 0.5, 7, 0), Vector3(1, 14, 6))
		await _place(Vector3.ZERO)
		Input.action_press("move_right")
		Input.action_press("jump")
		var side := "move_right"
		var heights: Array[float] = []
		var frames := 0
		while heights.size() < 4 and frames < 400:
			await _frames(1)
			frames += 1
			if p._wall_time >= 0.11 and frames > 12 and p.velocity.y < 3.0:
				heights.append(snappedf(p.global_position.y, 0.01))
				Input.action_release("jump")
				Input.action_release(side)
				await _frames(1)
				side = "move_left" if side == "move_right" else "move_right"
				Input.action_press(side)
				Input.action_press("jump")
				await _frames(4)
		_check("wall jumps climb, %.1f m apart" % gap, heights.size() == 4 and heights[3] > heights[0] + 3.0, heights)
		await _release()
		if gap == 3.0:
			await _place(Vector3(1.05, 9, 0), false)
			Input.action_press("move_right")
			await _frames(30)
			_check("wall slide is slow", absf(p.velocity.y + 2.5) < 0.1, p.velocity.y)
			await _release()
			# One wall alone must not be climbable by jumping back to it.
			left.position.x -= 20
			await _place(Vector3(1.05, 5, 0), false)
			Input.action_press("move_right")
			var highest := 0.0
			for i in 6:
				var waited := 0
				while p._wall_time < 0.11 and waited < 90 and not p.is_on_floor():
					await _frames(1)
					waited += 1
				highest = maxf(highest, p.global_position.y) if i > 0 else 0.0
				Input.action_press("jump")
				await _frames(14)
				Input.action_release("jump")
			_check("single wall gives no height", highest < 5.3, highest)
			await _release()
		left.queue_free()
		right.queue_free()


func _test_ledge() -> void:
	# Top at 3.6: out of reach of a 2.6 m jump, 1.0 above the feet at the apex.
	var block := _box(Vector3(0, 1.8, -4), Vector3(6, 3.6, 4))
	for letgo: String in ["", "move_back", "roll"]:
		await _place(Vector3(0, 0, -0.5))
		Input.action_press("move_forward")
		Input.action_press("jump")
		await _frames(50)
		_check("ledge grab holds", p.move == p.Move.LEDGE and absf(p.global_position.y - 2.45) < 0.05, [p.move, p.global_position])
		await _release()
		await _frames(30)
		_check("still hanging without input", p.move == p.Move.LEDGE, p.move)
		if letgo == "":
			Input.action_press("jump")
			await _frames(40)
			_check("climbs up", p.is_on_floor() and absf(p.global_position.y - 3.6) < 0.05 and p.move == p.Move.NORMAL, p.global_position)
		else:
			Input.action_press(letgo)
			await _frames(40)
			_check("%s lets go" % letgo, p.is_on_floor() and p.global_position.y < 0.1, p.global_position)
		await _release()
	# A roof right above the edge: nothing to climb onto, so no grab.
	var roof := _box(Vector3(0, 4.6, -4), Vector3(6, 1.0, 4))
	await _place(Vector3(0, 0, -0.5))
	Input.action_press("move_forward")
	Input.action_press("jump")
	var grabbed := false
	for i in 60:
		await _frames(1)
		grabbed = grabbed or p.move == p.Move.LEDGE
	_check("no grab under a roof", not grabbed, p.global_position)
	await _release()
	roof.queue_free()
	# A 2 m wall reached with a low jump, from many distances: never stuck, always ends on top or floor.
	block.position.y = 0.2  # top at 2.0
	var stuck := 0
	for i in 12:
		await _place(Vector3(0, 0, -1.55 + i * 0.13))
		Input.action_press("move_forward")
		Input.action_press("jump")
		await _frames(2 + i)
		Input.action_release("jump")
		await _frames(45)
		if p.move == p.Move.LEDGE:
			Input.action_press("jump")
			await _frames(30)
		await _until_floor(60)
		var y := p.global_position.y
		if not p.is_on_floor() or (absf(y) > 0.05 and absf(y - 2.0) > 0.05):
			stuck += 1
		await _release()
	_check("2 m wall, 12 jumps, none stuck", stuck == 0, stuck)
	block.queue_free()


func _test_platform() -> void:
	var mover := Mover.new()
	_shape(mover, Vector3(4, 1, 4))
	mover.position = Vector3(-20, 9.5, 0)
	add_child(mover)
	await _place(Vector3(-20, 10, 0))
	await _frames(20)
	var offset := p.global_position.x - mover.global_position.x
	await _frames(60)
	var drift := p.global_position.x - mover.global_position.x - offset
	_check("rides platform sideways", absf(drift) < 0.1 and p.is_on_floor(), drift)
	Input.action_press("jump")
	await _frames(10)
	await _until_floor(90)
	drift = p.global_position.x - mover.global_position.x - offset
	_check("standing jump lands on platform", absf(drift) < 0.4 and p.global_position.y > 9.9, drift)
	await _release()
	for speed: float in [2.5, -2.5]:
		mover.speed = Vector3(0, speed, 0)
		var off_floor := 0
		for i in 60:
			await _frames(1)
			if not p.is_on_floor():
				off_floor += 1
		_check("rides vertical %.1f" % speed, off_floor <= 1, off_floor)
	mover.queue_free()
	# Hanging on a moving ledge.
	var block := Mover.new()
	_shape(block, Vector3(6, 3.6, 4))
	block.position = Vector3(0, 1.8, -4)
	block.speed = Vector3.ZERO
	add_child(block)
	await _place(Vector3(0, 0, -0.5))
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _frames(50)
	await _release()
	block.speed = Vector3(1.5, 0, 0)
	await _frames(60)
	_check("hangs on moving ledge", p.move == p.Move.LEDGE and absf(p.global_position.x - block.position.x) < 0.1, [p.global_position.x, block.position.x])
	block.queue_free()
	await _frames(3)
	_check("falls when the ledge is removed", p.move == p.Move.NORMAL, p.move)


func _test_api() -> void:
	await _place(Vector3.ZERO)
	p.bounce()
	var apex := 0.0
	for i in 50:
		await _frames(1)
		apex = maxf(apex, p.global_position.y)
	_check("bounce 11 from the floor", apex > 1.7 and apex < 2.4, apex)
	await _place(Vector3.ZERO)
	p.launch(Vector3(0, 18, -8))
	apex = 0.0
	for i in 40:
		await _frames(1)
		apex = maxf(apex, p.global_position.y)
	_check("launch keeps its arc without input", apex > 4.5 and p.velocity.z < -4.0, [apex, p.velocity.z])


func _test_damage() -> void:
	await _place(Vector3.ZERO)
	Game.hearts = 3
	p._invulnerable = 0.0
	p.take_hit(Vector3(0, 0, -1))
	_check("hit takes a heart", Game.hearts == 2 and p.is_invulnerable(), Game.hearts)
	await _frames(5)
	_check("knocked away", p.velocity.z > 3.0, p.velocity)
	p.take_hit(Vector3(0, 0, -1))
	_check("invulnerable blocks", Game.hearts == 2, Game.hearts)
	await _frames(75)
	_check("invulnerability ends after 1.2 s", not p.is_invulnerable() and p._visual.visible, p._invulnerable)
	Game.set_checkpoint(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(5, 0, 5)), false)
	p.global_position = Vector3(0, -21, 0)
	await _frames(3)
	_check("fall returns to checkpoint", Game.hearts == 1 and p.global_position.distance_to(Vector3(5, 0, 5)) < 0.1, [Game.hearts, p.global_position])
	_check("faces checkpoint direction", (-p.global_basis.z).dot(Vector3.LEFT) > 0.99, -p.global_basis.z)
	p._invulnerable = 0.0
	p.global_position = Vector3(12, 0, 12)
	p.take_hit(Vector3(12, 0, 11))
	_check("last heart: checkpoint, full hearts, no knockback", Game.hearts == 3 and p.velocity == Vector3.ZERO and p.global_position.distance_to(Vector3(5, 0, 5)) < 0.1, [Game.hearts, p.velocity])
	# Hit while hanging and while rolling must not leave a wrong state.
	await _place(Vector3.ZERO)
	Input.action_press("roll")
	await _frames(5)
	p._invulnerable = 0.0
	p.take_hit(Vector3(0, 0, -5))
	await _frames(60)
	_check("hit in roll recovers", p.move == p.Move.NORMAL and p._collider.shape == p._tall and p.is_on_floor(), p.move)
	await _release()


func _test_characters() -> void:
	for entry in Game.CHARACTERS:
		Game.set_character(entry.id)
		await _place(Vector3.ZERO)
		var box := AABB()
		for child in p._model.get_children():
			if not child is MeshInstance3D:
				continue  # the silhouette behind scenery is not a body part
			var part := (child as MeshInstance3D).get_aabb()
			part.position += child.position
			box = part if box.size == Vector3.ZERO else box.merge(part)
		_check("%s: feet at 0, about 1.1 tall" % entry.id, absf(box.position.y) < 0.03 and box.end.y > 0.95 and box.end.y < 1.45, [box.position.y, box.end.y, box.size])
		Input.action_press("move_forward")
		await _frames(10)
		Input.action_press("jump")
		await _frames(8)
		Input.action_press("attack")
		await _frames(30)
		Input.action_press("roll")
		await _frames(30)
		p._invulnerable = 0.0
		p.take_hit(Vector3.ZERO)
		await _frames(10)
		await _release()


# --- Helpers ---

func _check(label: String, ok: bool, got: Variant) -> void:
	if not ok:
		failed += 1
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", label, got])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _release() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	await _frames(2)


func _place(pos: Vector3, settle := true) -> void:
	await _release()
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, pos))
	await _frames(8 if settle else 1)


func _until_floor(limit: int) -> void:
	while not p.is_on_floor() and limit > 0:
		await _frames(1)
		limit -= 1


func _jump_apex(hold: int) -> float:
	await _place(Vector3.ZERO)
	Input.action_press("jump")
	var apex := 0.0
	for i in 60:
		if i == hold:
			Input.action_release("jump")
		await _frames(1)
		apex = maxf(apex, p.global_position.y)
	await _release()
	return apex


func _shape(body: CollisionObject3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	_shape(body, size)
	body.position = center
	add_child(body)
	return body


func _dummy(pos: Vector3, layer: int) -> Dummy:
	var body := Dummy.new()
	_shape(body, Vector3.ONE)
	body.position = pos
	body.collision_layer = layer
	add_child(body)
	return body
