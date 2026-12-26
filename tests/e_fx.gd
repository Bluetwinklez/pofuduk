extends Node3D
## Effects, hit-stop and the look-only animation: nothing leaks, time always runs again.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/e_fx.tscn

const PlayerScript := preload("res://scripts/player.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const Fx := preload("res://scripts/fx.gd")
const CoinField := preload("res://scripts/things/coin_field.gd")
const EnemyScript := preload("res://scripts/things/enemy.gd")
const CrateScript := preload("res://scripts/things/crate.gd")

var _fails := 0
var _p: CharacterBody3D
var _saved := {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_saved = Game.save.duplicate(true)
	Game.reset_run()
	Game.kill_y = -30.0
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_p = PlayerScript.new()
	add_child(_p)
	var rig := RigScript.new()
	rig.target = _p
	add_child(rig)
	await _ticks(90)
	Game.start_level()
	await _ticks(60)
	await _test_all_kinds()
	await _test_counts()
	await _test_hit_stop()
	await _test_visual_only()
	await _test_feet()
	await _test_limbs()
	await _test_quality()
	await _test_scene_change()
	Game.save = _saved
	Game._save()
	print("RESULT fx: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _test_all_kinds() -> void:
	var most := 0
	var pound := func pound(from: Node, pos: Vector3) -> void: Fx.dust(from, pos, 2.0)
	for call: Callable in [pound, Fx.ring, Fx.step, Fx.coin, Fx.crate, Fx.defeat, Fx.stars, Fx.hurt,
			Fx.bounce, Fx.checkpoint, Fx.rescue, Fx.treasure, Fx.goal]:
		await _ticks(150)
		_check(_live().is_empty(), "%s: quiet before" % call.get_method(), false)
		call.call(self, Vector3.UP)
		var amount := 0
		for emitter in _live():
			amount += emitter.amount
		most = maxi(most, amount)
		_check(amount > 0 and amount <= 60, "%s: %d particles in %d emitters" % [call.get_method(), amount, _live().size()])
	await _ticks(150)
	_check(_live().is_empty(), "all effects end and hide")
	print("info  most particles in one effect: ", most)


func _test_counts() -> void:
	await _burst_round()
	await _ticks(200)
	var before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i in 30:
		_p.global_position.x = 0.0
		Input.action_press("jump")
		await _ticks(4)
		Input.action_release("jump")
		await _ticks(40)
	for i in 5:
		await _burst_round()
	await _ticks(200)
	var after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_check(after == before, "node count flat after 30 jumps, 60 coins, 30 beetles, 10 crates: %d -> %d" % [before, after])
	_check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == 0, "no orphans")


func _burst_round() -> void:
	var field: Node3D = CoinField.new()
	add_child(field)
	var spots := PackedVector3Array()
	for i in 12:
		spots.append(Vector3(20 + i, 0.7, 20))
	field.place(spots)
	for i in 12:
		field.get_child(0).free()
		Game.add_coins(1)
		field.on_collected(i, spots[i])
		await _ticks(2)
	for i in 6:
		var enemy: Node3D = EnemyScript.new()
		enemy.setup(Vector3(5, 0, 5), Vector3(8, 0, 5))
		add_child(enemy)
		await _ticks(2)
		enemy.hit(_p, &"attack")
		await _ticks(6)
	for i in 2:
		var crate: Node3D = CrateScript.new()
		crate.position = Vector3(-6, 0, 5)
		add_child(crate)
		await _ticks(2)
		crate.hit(_p, &"attack")
	await _ticks(130)
	field.queue_free()
	await _ticks(2)


func _test_hit_stop() -> void:
	await _ticks(30)
	_check(Engine.time_scale == 1.0, "time runs normally before")
	Fx.hit_stop(self, 0.06)
	_check(is_equal_approx(Engine.time_scale, Fx.FREEZE), "time nearly stops: %.2f" % Engine.time_scale)
	var frames := 0
	while Engine.time_scale < 1.0 and frames < 60:
		await get_tree().process_frame
		frames += 1
	_check(Engine.time_scale == 1.0 and frames >= 3 and frames <= 6, "a 60 ms stop ends after %d frames" % frames)
	Fx.hit_stop(self, 0.06)
	_check(Engine.time_scale == 1.0, "a second stop right after the first is left out")
	# Paused in the middle of the stop.
	await _ticks(30)
	Fx.hit_stop(self, 0.06)
	Game.set_paused(true)
	for i in 10:
		await get_tree().process_frame
	_check(Engine.time_scale == 1.0 and get_tree().paused, "ends while paused")
	Game.set_paused(false)
	# Asked for while the title or the pause menu is open.
	await _ticks(30)
	Game.set_paused(true)
	Fx.hit_stop(self, 0.06)
	_check(Engine.time_scale == 1.0, "no stop outside of play")
	Game.set_paused(false)
	# Another owner of the time scale wins.
	Fx.hit_stop(self, 0.06)
	Engine.time_scale = 2.0
	await _ticks(10)
	_check(Engine.time_scale == 2.0, "does not overwrite a time scale set by others")
	Engine.time_scale = 1.0
	# The real thing: the player is hurt.
	await _ticks(30)
	_p._invulnerable = 0.0
	Game.hearts = 3
	_p.take_hit(_p.global_position + Vector3.FORWARD)
	_check(Engine.time_scale < 1.0 and not _p._flash_kept.is_empty(), "a hit stops time and flashes")
	await _ticks(30)
	_check(Engine.time_scale == 1.0 and _p._flash_kept.is_empty(), "both end")
	var clean := true
	for node: MeshInstance3D in _p._model.find_children("*", "MeshInstance3D", true, false):
		clean = clean and node.material_override != _p._flash_material
	_check(clean, "the animal has its own colours again")
	await _ticks(100)


## The body must follow exactly the same path whatever the animation does.
func _test_visual_only() -> void:
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3.ZERO
	await _ticks(20)
	var worst := 0.0
	var top := 0.0
	var flat := 9.0
	var tall := 0.0
	Input.action_press("jump")
	for i in 80:
		await _ticks(1)
		top = maxf(top, _p.global_position.y)
		worst = maxf(worst, absf(_p.position.x) + absf(_p.position.z))
		flat = minf(flat, _p._visual.basis.y.length())
		tall = maxf(tall, _p._visual.basis.y.length())
		if i == 40:
			Input.action_release("jump")
	_check(absf(top - 2.6) < 0.1 and worst < 0.001, "jump 2.6 m, straight up: %.2f" % top)
	_check(flat > 0.6 and flat < 0.88 and tall > 1.12 and tall < 1.5, "body %.2f flat to %.2f tall" % [flat, tall])
	await _ticks(60)
	_check(absf(_p._visual.basis.y.length() - 1.0) < 0.03 and _p._visual.position.length() < 0.02, "settles")


## While a foot stands on the ground its place in the world must not move.
func _test_feet() -> void:
	for strength: float in [0.5, 1.0]:
		_p.global_position = Vector3(0, 0, 35)
		_p.velocity = Vector3.ZERO
		await _ticks(10)
		Input.action_press("move_forward", strength)
		await _ticks(40)
		var slid := 0.0
		var went := 0.0
		var was := 0.0
		var was_down := false
		var before := _p.global_position.z
		var falls: int = _p._footfalls
		for i in 60:
			await _ticks(1)
			var speed: float = _p._flat(_p.velocity).length()
			var duty: float = _p._duty(clampf(speed / _p.RUN_SPEED, 0.0, 1.0))
			var u := fposmod(_p._cycle, 1.0)
			var foot: float = _p.global_position.z + _p._foot_l.z * _p._spin.scale.x
			var down := u > duty * 0.25 and u < duty * 0.95
			if down and was_down:
				slid += absf(foot - was)
				went += absf(_p.velocity.z) / 60.0
			was = foot
			was_down = down
		var steps: int = _p._footfalls - falls
		_check(slid < went * 0.15 and steps >= 3, "stick %.1f: a standing foot slides %.2f of %.2f m, %d steps in %.1f m" % [
				strength, slid, went, steps, absf(_p.global_position.z - before)])
		Input.action_release("move_forward")
		await _ticks(30)


## Ears and arms are optional parts; a made-up animal shows that they move and stay in bounds.
func _test_limbs() -> void:
	for part: String in ["EarL", "EarR", "ArmL", "ArmR"]:
		if _p._model.get_node_or_null(part) == null and _p._model.get_node_or_null("Head/" + part) == null:
			var node := MeshInstance3D.new()
			node.name = part
			node.position = Vector3(-0.2 if part.ends_with("L") else 0.2, 1.0 if part.begins_with("Ear") else 0.5, 0)
			_p._model.add_child(node)
	_p._find_limbs()
	_check(_p._limbs.size() == 5, "tail, two ears and two arms found")
	var moved := {}
	Input.action_press("move_forward")
	for i in 120:
		if i == 30:
			Input.action_press("jump")
		await _ticks(1)
		for limb in _p._limbs:
			moved[limb.node.name] = maxf(moved.get(limb.node.name, 0.0), limb.node.rotation.length())
			if not limb.node.transform.is_finite():
				_check(false, "limb is finite")
	Input.action_release("jump")
	Input.action_release("move_forward")
	_check(moved.values().min() > 0.15 and moved.values().max() < 2.2, "all swing: %s" % [moved])
	Game.character_changed.emit(Game.character_id())
	await _ticks(60)


func _test_quality() -> void:
	Game.save.quality = 0
	Fx.goal(self, Vector3.UP)
	var low := 0
	for emitter in _live():
		low += emitter.amount
	await _ticks(5)
	_check(get_tree().current_scene.find_children(Fx.POOL_NAME + "*", "Node3D", false, false).size() == 1, "one pool after a quality change")
	Game.save.quality = 2
	Fx.goal(self, Vector3.UP)
	var high := 0
	for emitter in _live():
		high += emitter.amount
	_check(low < high * 0.6, "low quality thins effects: %d of %d" % [low, high])
	await _ticks(150)
	var began := Time.get_ticks_usec()
	for i in 200:
		Fx.coin(self, Vector3.UP)
	print("info  one coin effect: %.0f us" % ((Time.get_ticks_usec() - began) / 200.0))
	began = Time.get_ticks_usec()
	for i in 500:
		_p._animate(1.0 / 60.0)
	print("info  player animation: %.0f us per tick" % ((Time.get_ticks_usec() - began) / 500.0))


func _test_scene_change() -> void:
	var tree := get_tree()
	Game.save = _saved.duplicate(true)
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.change_scene_to_file("res://main.tscn")
	await _ticks(60)
	Game.start_level()
	await _ticks(30)
	Fx.hit_stop(self, 0.06)
	var stopped := Engine.time_scale < 1.0
	Game.restart_level()
	await _ticks(40)
	_check(stopped and Engine.time_scale == 1.0, "a restart in the middle of a stop: time runs again")
	Fx.defeat(Game.player, Game.player.global_position)
	_check(not _live().is_empty(), "effects work in the new scene")


# --- Helpers ---

func _live() -> Array[CPUParticles3D]:
	var out: Array[CPUParticles3D] = []
	for list: Array in Fx._emitters.values():
		for emitter: CPUParticles3D in list:
			if emitter.visible:
				out.append(emitter)
	return out


func _check(ok: bool, text: String, tell := true) -> void:
	if not ok:
		_fails += 1
	if tell or not ok:
		print(("ok   " if ok else "FAIL ") + text)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	body.position = center
	body.add_child(node)
	add_child(body)
