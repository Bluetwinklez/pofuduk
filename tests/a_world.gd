extends Node3D
## The real player against the real beetle, spring, crate and moving platform, then the whole game.
## godot --headless --path . res://tests/a_world.tscn   (add `-- <folder>` without --headless for pictures)

const PlayerScript := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Spring := preload("res://scripts/things/spring.gd")
const Platform := preload("res://scripts/things/moving_platform.gd")
const ACTIONS := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]

var p: CharacterBody3D
var failed := 0


func _ready() -> void:
	Game.reset_run()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child(ground)
	p = PlayerScript.new()
	add_child(p)
	Game.start_level()

	# [name, start, action, frames before the action, spiky, hurt expected, defeated expected]
	for row: Array in [
			["attack", Vector3(0, 0, 1.6), "attack", 1, false, false, true],
			["attack on spiky", Vector3(0, 0, 1.6), "attack", 1, true, false, true],
			["roll", Vector3(0, 0, 3.0), "roll", 1, false, false, true],
			["dive", Vector3(0, 0.8, 3.0), "attack", 1, false, false, true],
			["stomp", Vector3(0, 3.0, 0), "", 0, false, false, true],
			["stomp on spiky", Vector3(0, 3.0, 0), "", 0, true, true, false],
			["pound", Vector3(0, 3.0, 0), "roll", 1, false, false, true],
			["pound on spiky", Vector3(0, 3.0, 0.8), "roll", 1, true, false, true],
			["running into it", Vector3(0, 0, 2.5), "move_forward", 1, false, true, false]]:
		await _place(row[1])
		p._invulnerable = 0.0
		Game.hearts = 3
		var enemy := Enemy.new()
		enemy.setup(Vector3.ZERO, Vector3(0.01, 0, 0), row[4])
		add_child(enemy)
		await _frames(row[3])
		if row[2] != "":
			Input.action_press(row[2])
		var beaten := false
		for i in 50:
			await _frames(1)
			beaten = beaten or not is_instance_valid(enemy) or enemy.defeated
		_check(row[0], beaten == row[6] and (Game.hearts < 3) == row[5], [beaten, Game.hearts])
		if is_instance_valid(enemy):
			enemy.queue_free()

	var spring := Spring.new()
	spring.position = Vector3(10, 0, 0)
	add_child(spring)
	await _place(Vector3(10, 0, 3))
	Input.action_press("move_forward")
	var top := 0.0
	for i in 70:
		await _frames(1)
		top = maxf(top, p.global_position.y)
	_check("spring throws the player", top > 4.3, top)

	var platform := Platform.new()
	platform.setup(Vector3(-20, 3, 0), Vector3(-10, 5, 0), 3.0)
	add_child(platform)
	await _place(Vector3(-20, 3, 0))
	var worst := 0.0
	var airborne := 0
	for i in 500:
		await _frames(1)
		if i > 5:
			worst = maxf(worst, absf(p.global_position.x - platform.global_position.x))
			airborne += 0 if p.is_on_floor() else 1
	_check("rides the real platform there and back", worst < 0.15 and airborne <= 2, [worst, airborne])
	await _release()

	for child in get_children():
		child.queue_free()
	await _frames(3)
	await _whole_game()
	print("a_world: ", "ALL OK" if failed == 0 else "%d FAILED" % failed)
	get_tree().quit(mini(failed, 1))


func _whole_game() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await _frames(60)
	var player: CharacterBody3D = Game.player
	_check("title: player stands at the start", player.is_on_floor() and player.global_position.distance_to(Game.checkpoint.origin) < 0.6, player.global_position)
	await _picture("title")
	Game.start_level()
	await _frames(80)
	await _picture("start")
	var from := player.global_position
	Input.action_press("move_forward")
	await _frames(30)
	await _picture("run")
	Input.action_press("jump")
	await _frames(12)
	await _picture("jump")
	await _release()
	_check("forward goes where the player faced at the start", (player.global_position - from).dot(-Game.checkpoint.basis.z) > 3.0, player.global_position - from)
	main.queue_free()
	await _frames(3)


func _picture(label: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/world_%s.png" % [args[0], label])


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


func _place(pos: Vector3) -> void:
	await _release()
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, pos))
	await _frames(2)  # let the physics server see the new place before an enemy appears
