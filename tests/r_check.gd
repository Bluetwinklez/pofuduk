extends Node3D
const PlayerScript := preload("res://scripts/player.gd")
const Plate := preload("res://scripts/things/crumble_plate.gd")

func _floor(y: float, ice: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Game.WORLD
	if ice:
		body.add_to_group("ice")
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(200, 1, 200)
	node.shape = shape
	body.add_child(node)
	body.position.y = y - 0.5
	add_child(body)
	return body

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Game.state = Game.State.PLAYING
	Game.kill_y = -100.0
	for ice: bool in [false, true]:
		var ground := _floor(0.0, ice)
		for what: String in ["attack", "slide", "roll"]:
			var p := PlayerScript.new()
			p.position = Vector3(0, 0.05, 0)
			add_child(p)
			await _wait(20)
			if what == "attack":
				p._start_attack(Vector3.ZERO)
			elif what == "slide":
				p.velocity = Vector3(0, 0, -12)
				p._set_move(p.Move.SLIDE)
			else:
				p._start_roll(Vector3.ZERO)
			var from := p.global_position
			await _wait(240)
			print(what, " no stick, ice=", ice, " travelled ", snappedf(from.distance_to(p.global_position), 0.1))
			p.free()
		ground.free()
	print("hat_changed connections after freed players: ", Game.hat_changed.get_connections().size())

	var plate := Plate.new()
	plate.position = Vector3(0, 1.8, 0)
	add_child(plate)
	var p := PlayerScript.new()
	p.position = Vector3(1.92, 0.7, 0)
	add_child(p)
	p.set_physics_process(false)
	await _wait(3)
	print("grabbed=", p._try_ledge(Vector3(-1, 0, 0)))
	plate._on_step(p)  # as after stepping on it and slipping off the edge
	p.set_physics_process(true)
	await _wait(240)
	print("4 s later: move=", p.move, " (LEDGE=", p.Move.LEDGE, ") y=", snappedf(p.global_position.y, 0.01),
			" plate phase=", plate.phase, " shape disabled=", plate._shape.disabled)

	var ball := SphereMesh.new()
	var tool := SurfaceTool.new()
	tool.append_from(ball, 0, Transform3D(Basis.from_scale(Vector3(1, 0.2, 1)), Vector3.ZERO))
	var a := tool.commit_to_arrays()
	var src := ball.get_mesh_arrays()
	for i in (src[Mesh.ARRAY_NORMAL] as PackedVector3Array).size():
		var n: Vector3 = src[Mesh.ARRAY_NORMAL][i]
		if n.y > 0.6 and n.y < 0.8:
			print("source normal ", n, " appended ", a[Mesh.ARRAY_NORMAL][i], " correct ", (n * Vector3(1, 5, 1)).normalized())
			break
	get_tree().quit()
