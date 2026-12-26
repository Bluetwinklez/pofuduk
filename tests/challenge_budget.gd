extends "res://tests/q_budget.gd"
## The budgets of q_budget.gd with a challenge running: the whole level with the marks in it, and the
## view from the post and along the marks, with and without the challenge; and the village with all won. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 12000 res://tests/challenge_budget.tscn

const List := preload("res://scripts/things/challenge_list.gd")


func _level(entry: Dictionary, windowed: bool) -> void:
	if Game.in_hub:
		# The gates show the medals of all challenges.
		Game.save.challenges = {}
		for one in Game.LEVELS:
			for challenge: Dictionary in List.of(one.id):
				List.note(one.id, challenge.id, challenge.times[0])
		await super(entry, windowed)
		return
	var id: String = entry.id
	Game.save.level = id
	Game.reset_run()
	var level: Node3D = load(entry.script).new()
	add_child(level)
	Game.apply_settings()
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Game.checkpoint
	add_child(player)
	player.set_physics_process(false)
	Game.start_level()
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	var node: Node3D = level.get_node("Challenges")
	node.set_physics_process(false)
	var budget: Array = BUDGETS[id]
	for i in node.list.size():
		var one: Dictionary = node.list[i]
		var places: Array = one.get("marks", one.get("drops", []))
		var stand: Transform3D = node.stand_place(i)
		var views: Array[Array] = [[stand.origin, -stand.basis.z]]
		for k in range(1, places.size(), 3):
			var way: Vector3 = places[k] - places[k - 1]
			way.y = 0.0
			views.append([places[k - 1], way.normalized() if way.length() > 0.3 else -stand.basis.z])
		node.start(i)
		var total := _count(level)
		_check(total <= budget[0], "%s whole level with %s" % [id, one.id])
		var worst := Vector2i.ZERO
		var more := Vector2i.ZERO
		if windowed:
			for k in views.size():
				var with := await _view(player, views[k], "%s_%s_%d" % [id, one.id, k])
				node._marks.visible = false
				var plain := await _view(player, views[k], "%s_%s_%d_plain" % [id, one.id, k])
				node._marks.visible = true
				worst = Vector2i(maxi(worst.x, with.x), maxi(worst.y, with.y))
				more = Vector2i(maxi(more.x, with.x - plain.x), maxi(more.y, with.y - plain.y))
		node.give_up()
		print("SUM %s %s: whole level %d (budget %d), worst view %d (%d) and %d draw calls (%d), the marks add %d and %d" % [id, one.id, total, budget[0], worst.x, budget[1], worst.y, budget[2], more.x, more.y])
		_check(worst.x <= budget[1], "%s view triangles with %s" % [id, one.id])
		_check(worst.y <= budget[2], "%s view draw calls with %s" % [id, one.id])
	_camera.free()
	player.free()
	level.free()
	await get_tree().process_frame
