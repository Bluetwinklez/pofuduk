extends Node3D
## Round 8 feel: jump forgiveness, coin magnet and combo, camera look-ahead and level intro, moods.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/e2_feel.tscn

const PlayerScript := preload("res://scripts/player.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const Cutout := preload("res://scripts/cutout.gd")
const CoinField := preload("res://scripts/things/coin_field.gd")
const BossScript := preload("res://scripts/things/boss.gd")
const ACTIONS := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]

var _fails := 0
var _p: CharacterBody3D
var _rig: Node3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.shake = true
	Game.save.cam_assist = true
	Game.reset_run()
	Game.kill_y = -30.0
	_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	_p = PlayerScript.new()
	add_child(_p)
	await _ticks(20)
	Game.start_level()
	await _test_jump()
	await _test_corner()
	await _test_step()
	await _test_magnet()
	await _test_combo()
	await _test_node_count()
	await _test_moods()
	await _test_boss_stop()
	await _test_camera()
	_p.queue_free()
	_rig.queue_free()
	await _ticks(3)
	await _test_intro()
	Game.save = saved
	Game._save()
	print("RESULT feel2: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


# --- Jumping ---

func _test_jump() -> void:
	var held := await _jump(200)
	_check(absf(held.top - 2.6) <= 0.13, "held jump %.3f m (2.60 within 5%%)" % held.top)
	var let_go := await _jump(20)
	# The jump cut trims this one: 2.493 m with the player before round 8.
	_check(absf(let_go.top - 2.493) <= 0.125, "jump released after 20 ticks %.3f m (was 2.493)" % let_go.top)
	_check(held.near >= let_go.near + 4, "ticks in the top 0.15 m: %d held, %d released" % [held.near, let_go.near])
	print("info  air time: %d ticks held, %d released" % [held.air, let_go.air])
	var tap := await _jump(2)
	_check(absf(tap.top - 1.1) < 0.1, "tapped jump %.3f m" % tap.top)
	await _place(Vector3(0, 0, 30))
	Input.action_press("move_forward")
	await _ticks(30)
	Input.action_press("jump")
	var from := _p.global_position.z
	await _ticks(2)
	while not _p.is_on_floor():
		await _ticks(1)
	print("info  running jump, button held: %.2f m far" % (from - _p.global_position.z))


func _jump(hold: int) -> Dictionary:
	await _place(Vector3.ZERO)
	var heights: Array[float] = []
	Input.action_press("jump")
	for i in 90:
		if i == hold:
			Input.action_release("jump")
		await _ticks(1)
		heights.append(_p.global_position.y)
	await _release()
	var top: float = heights.max()
	return {"top": top, "near": heights.filter(func(y: float) -> bool: return y > top - 0.15).size(),
		"air": heights.filter(func(y: float) -> bool: return y > 0.02).size()}


## A slab 0.7 m above the head whose edge covers `clip` metres of the body.
func _test_corner() -> void:
	for clip: float in [0.05, 0.12, 0.2, 0.24, 0.4, 0.8]:
		var slab := _box(Vector3(-0.4 + clip - 3.0, 2.0, 0), Vector3(6, 0.4, 6))
		await _place(Vector3.ZERO)
		Input.action_press("jump")
		var top := 0.0
		var aside := 0.0
		for i in 60:
			await _ticks(1)
			top = maxf(top, _p.global_position.y)
			aside = maxf(aside, _p.global_position.x)
		await _release()
		var text := "head clips %.2f m: %.2f m high, moved %.2f m aside" % [clip, top, aside]
		if clip < 0.25:
			_check(top > 2.47 and aside < 0.3, text)
		else:
			_check(top < 1.0, text + " (blocked)")
		slab.queue_free()
		await _ticks(2)


## Arrives in the air with the feet `miss` metres below the top of a block.
func _test_step() -> void:
	var block := _box(Vector3(0, 2.5, -8), Vector3(6, 5, 8))  # top 5.0, front at z = -4
	for miss: float in [0.05, 0.12, 0.17, 0.35]:
		await _place(Vector3(0, 0, 5))
		Input.action_press("move_forward")
		_p.global_position = Vector3(0, 5.0 - miss, -3.52)
		_p.velocity = Vector3(0, -0.2, -7)
		_p._leave_ground()
		await _ticks(25)
		var on_top: bool = _p.is_on_floor() and absf(_p.global_position.y - 5.0) < 0.05
		await _release()
		_check(on_top == (miss < 0.2), "feet %.2f m too low: %s" % [miss, "on the ledge" if on_top else "falls"])
	block.queue_free()
	await _ticks(2)


# --- Coins ---

func _test_magnet() -> void:
	var field: Node3D = await _field([Vector3(1.2, 0.55, 0), Vector3(-2.5, 0.55, 0)])
	var before := Game.coins
	await _ticks(40)
	_check(Game.coins == before + 1 and field._taken[0] == 1, "coin at 1.2 m flies over and is collected")
	_check(field._taken[1] == 0 and field._places[1] == Vector3(-2.5, 0.55, 0), "coin at 2.5 m stays")
	_check(field.multimesh.visible_instance_count == 1 and field.find_children("*", "VisualInstance3D", true, false).is_empty(),
			"still one MultiMesh, nothing else is drawn")
	field.queue_free()
	var wall := _box(Vector3(0.7, 1, 0), Vector3(0.1, 2, 4))
	field = await _field([Vector3(1.4, 0.55, 0)])
	await _ticks(40)
	_check(field._taken[0] == 0, "coin behind a wall stays")
	wall.queue_free()
	field.queue_free()
	await _ticks(2)


func _test_combo() -> void:
	var field: Node3D = await _field([Vector3(30, 0.55, 30)])
	var pitches: Array[float] = []
	for i in 10:
		field.pickup_effect(Vector3(20, 1, 20))
		pitches.append(field.pitch)
		await _ticks(30)
	var rises := pitches[0] == 1.0
	for i in range(1, 8):
		rises = rises and pitches[i] > pitches[i - 1]
	_check(rises and pitches[9] == 2.0, "pitch rises to an octave: %s" % [pitches.map(func(v: float) -> float: return snappedf(v, 0.01))])
	await _ticks(65)
	field.pickup_effect(Vector3(20, 1, 20))
	_check(field.pitch == 1.0, "pitch starts again after a gap")
	field.queue_free()
	await _ticks(30)


func _test_node_count() -> void:
	var counts: Array[int] = []
	for turn in 2:
		var spots: Array = []
		for i in 60:
			spots.append(Vector3(0, 0.55, -i * 0.8 - 2.0))
		var field: Node3D = await _field(spots)
		var before := Game.coins
		await _release()
		Input.action_press("move_forward")
		await _ticks(500)
		await _release()
		_check(Game.coins - before == 60, "60 coins on the way collected: %d" % (Game.coins - before))
		field.queue_free()
		await _ticks(180)
		counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	_check(counts[0] == counts[1], "node count flat after 60 coins: %s" % [counts])


func _field(spots: Array) -> Node3D:
	await _place(Vector3.ZERO)
	var field: Node3D = CoinField.new()
	add_child(field)
	field.place(PackedVector3Array(spots))
	return field


# --- Looks ---

func _test_moods() -> void:
	await _place(Vector3.ZERO)
	_p._invulnerable = 0.0
	_p.take_hit(Vector3.FORWARD)
	_check(_p._model.mood == &"hurt", "hurt face on damage")
	await _ticks(120)
	_check(_p._model.mood == &"", "normal face again")
	Game.register_friend()
	_check(_p._model.mood == &"", "a new cage alone changes nothing")
	Game.rescue_friend()
	_check(_p._model.mood == &"happy", "happy after a rescue")
	await _ticks(90)
	Game.treasure_collected.emit(0, 1)
	_check(_p._model.mood == &"happy", "happy after a treasure")
	await _ticks(90)
	Game._set_state(Game.State.WON)
	_check(_p._model.mood == &"happy", "happy at the goal")
	Game._set_state(Game.State.PLAYING)
	Game.save.accs = ["scarf"]
	Game.set_acc("scarf")
	await _ticks(2)
	_check(_p._model.find_child("Acc", true, false) != null, "an accessory put on is on the model")
	Game.set_acc("")
	await _ticks(2)
	_check(_p._model.find_child("Acc", true, false) == null, "and off again")


func _test_boss_stop() -> void:
	var boss: Node3D = BossScript.new()
	boss.setup(Vector3(30, 0, 30), 11.5)
	add_child(boss)
	await _place(Vector3(30, 0, 38))
	boss._enter(BossScript.State.DIZZY)
	await _ticks(40)
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3(30, 3.5, 30.3)
	var slowest := 1.0
	for i in 90:
		await get_tree().process_frame
		slowest = minf(slowest, Engine.time_scale)
	_check(boss.hits == 1 and slowest < 0.1 and Engine.time_scale == 1.0, "stomp on the dizzy boss: %d hit, time slowed to %.2f and back" % [boss.hits, slowest])
	boss.queue_free()
	await _ticks(2)


# --- Camera ---

func _test_camera() -> void:
	_rig = RigScript.new()
	_rig.target = _p
	add_child(_rig)
	await _place(Vector3(0, 0, 40))
	_rig._since_look = 0.5
	Input.action_press("move_right")
	await _ticks(75)
	_check(_rig._ahead.x > 0.8 and _rig._ahead.length() <= 1.0, "looks %.2f m ahead when running" % _rig._ahead.length())
	for i in 90:
		Game.look_input.emit(Vector2(0.001, 0))
		await _ticks(1)
	_check(_rig._ahead.length() < 0.06, "not while the player drags: %.2f m" % _rig._ahead.length())
	Game.save.cam_assist = false
	_p.global_position = Vector3(-40, 0, 40)
	var before: float = _rig.yaw
	await _ticks(200)
	_check(_rig.yaw == before and _rig._ahead.length() < 0.05, "camera help off: no turning, no look-ahead")
	Game.save.cam_assist = true
	await _release()
	await _ticks(60)
	Game.save.shake = false
	Game.shake.emit(1.0)
	_rig._on_impact(1.0)
	_check(_rig._trauma == 0.0 and _rig._dip == Vector2.ZERO, "shake off: the picture stays still")
	Game.save.shake = true
	Game.shake.emit(1.0)
	_check(_rig._trauma > 0.0, "shake on")
	await _place(Vector3.ZERO)
	var wall := _box(Vector3(0, 3, 0.95), Vector3(10, 6, 1))
	await _ticks(60)
	var up: float = _rig.global_position.y
	# The camera stays behind the wall and looks through the opening in it.
	_check(_rig._arm > 2.0 and up > 2.0 and Cutout._amount >= 0.9, "back to a wall: arm %.2f m, camera %.2f m up, opening %.2f" % [_rig._arm, up, Cutout._amount])
	wall.queue_free()
	await _ticks(180)
	_check(_rig._close < 0.01, "normal view again")


func _test_intro() -> void:
	Game.save.level = "snow"
	RigScript._intro_shown = ""
	var main := await _main()
	_check(not main.get_node("CameraRig").is_intro_running(), "no intro in a test run")
	await _drop(main)
	RigScript.intro_mode = RigScript.Intro.ON
	for way: String in ["whole", "key", "touch", "walk"]:
		RigScript._intro_shown = ""
		main = await _main()
		var rig: Node3D = main.get_node("CameraRig")
		# The snow start has its own view of the summit, including after a skip.
		var start_pitch := -3.0
		var pitch: float = rad_to_deg(rig.global_rotation.x)
		_check(rig.is_intro_running() and pitch > 3.0, "%s: starts looking up %.0f degrees" % [way, pitch])
		match way:
			"key":
				var key := InputEventKey.new()
				key.physical_keycode = KEY_M
				key.pressed = true
				Input.parse_input_event(key)
			"touch":
				var touch := InputEventScreenTouch.new()
				touch.position = get_viewport().get_final_transform() * Vector2(900, 300)
				touch.pressed = true
				Input.parse_input_event(touch)
			"walk":
				Input.action_press("move_forward")
		var ticks := 0
		while rig.is_intro_running() and ticks < 400:
			await _ticks(1)
			ticks += 1
		await _ticks(2)
		var right: bool = ticks >= 130 and ticks <= 160 if way == "whole" else ticks <= 30
		_check(right and absf(rad_to_deg(rig.global_rotation.x) - start_pitch) < 2.0, "%s: normal view after %.1f s, %.1f degrees" % [way, ticks / 60.0, rad_to_deg(rig.global_rotation.x)])
		await _release()
		await _drop(main)
	main = await _main()
	_check(not main.get_node("CameraRig").is_intro_running(), "not again when the same level starts over")
	await _drop(main)
	RigScript.intro_mode = RigScript.Intro.OFF
	RigScript._intro_shown = ""
	main = await _main()
	_check(not main.get_node("CameraRig").is_intro_running(), "OFF switches it off")
	await _drop(main)
	RigScript.intro_mode = RigScript.Intro.AUTO


func _main() -> Node:
	Game.skip_title = true
	Game.in_hub = false
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await _ticks(3)
	return main


func _drop(main: Node) -> void:
	main.queue_free()
	Game.skip_title = false
	await _ticks(3)


# --- Helpers ---

func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _release() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	await _ticks(2)


func _place(pos: Vector3) -> void:
	await _release()
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, pos))
	await _ticks(10)


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	body.position = center
	body.add_child(node)
	add_child(body)
	return body
