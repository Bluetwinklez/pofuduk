extends Node
## Memory / object growth measurement on the whole game. User args pick the phases:
## reload switch menus play boss   (default: all)

const LEVEL_IDS: Array[String] = ["meadow", "snow", "forest"]

var _saved := {}
var _done := false
var _series := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _process(_delta: float) -> void:
	# The wrapper kills a run after 300 s: put the save back before that.
	if not _done and Time.get_ticks_msec() > 280000:
		print("FAIL WATCHDOG: out of time")
		_finish(1)


func _run() -> void:
	var tree := get_tree()
	_saved = Game.save.duplicate(true)
	get_parent().remove_child(self)
	tree.root.add_child(self)
	var args := OS.get_cmdline_user_args()
	Game.save.level = "meadow"
	Sfx.finish_music()
	tree.change_scene_to_file("res://main.tscn")
	await _ticks(60)
	var passed := true
	if args.is_empty() or "reload" in args:
		passed = await _reloads()
	if "switch" in args:
		await _switching()
	if "menus" in args:
		await _menus()
	if "play" in args:
		await _play("meadow")
	if "boss" in args:
		await _play("forest")
	if not _done:
		print("RESULT s_leak: ", "ok" if passed else "FAIL")
		_finish(0 if passed else 1)


func _finish(code: int) -> void:
	_done = true
	Input.action_release("move_forward")
	Input.action_release("jump")
	Game.save = _saved
	Game._save()
	print("ORPHANS AT END:")
	Node.print_orphan_nodes()
	print("save restored; msec ", Time.get_ticks_msec())
	get_tree().quit(code)


# --- numbers ---

func _snap() -> Dictionary:
	var con := 0
	for s in Game.get_signal_list():
		con += Game.get_signal_connection_list(s.name).size()
	return {
		"obj": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"node": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orph": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"kb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1024.0,
		"tex": int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"buf": int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		"con": con,
		"tween": get_tree().get_processed_tweens().size(),
	}


func _mark(series: String, label: String) -> void:
	var s := _snap()
	if not _series.has(series):
		_series[series] = []
	_series[series].append(s)
	print("%s | %s | obj %d node %d orph %d res %d memKB %.1f tex %d buf %d conn %d tween %d" % [
		series, label, s.obj, s.node, s.orph, s.res, s.kb, s.tex, s.buf, s.con, s.tween])


## Least-squares slope per step, leaving out the first `skip` samples.
func _slopes(series: String, skip: int) -> Dictionary:
	var slopes := {}
	var rows: Array = _series[series].slice(skip)
	var out := "SLOPE %s (from sample %d, n=%d):" % [series, skip, rows.size()]
	for key: String in ["obj", "node", "orph", "res", "kb", "con"]:
		var n := rows.size()
		var mx := (n - 1) / 2.0
		var my := 0.0
		for r: Dictionary in rows:
			my += float(r[key]) / n
		var top := 0.0
		var bottom := 0.0
		for i in n:
			top += (i - mx) * (float(rows[i][key]) - my)
			bottom += (i - mx) * (i - mx)
		var slope := top / bottom if bottom > 0.0 else 0.0
		slopes[key] = slope
		out += " %s %.3f" % [key, slope]
	print(out)
	return slopes


func _census() -> Dictionary:
	var count := {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var key := node.get_class()
		var script: Script = node.get_script()
		if script:
			key += ":" + script.resource_path.get_file()
		count[key] = int(count.get(key, 0)) + 1
		stack.append_array(node.get_children(true))
	return count


func _diff(title: String, a: Dictionary, b: Dictionary) -> void:
	var keys := {}
	keys.merge(a)
	keys.merge(b)
	var out := ""
	for key: String in keys:
		var d := int(b.get(key, 0)) - int(a.get(key, 0))
		if d != 0:
			out += " %s %+d;" % [key, d]
	print("CENSUS DIFF ", title, ":", out if out != "" else " none")


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _go(id: String, start: bool) -> void:
	Game.set_level(id, start)
	await _ticks(90)


# --- 1: restart ---

func _reloads() -> bool:
	var passed := true
	for id in LEVEL_IDS:
		await _go(id, true)
		await _ticks(30)
		var series := "reload-" + id
		_mark(series, "start")
		var first := {}
		for i in 15:
			Game.restart_level()
			await _ticks(90)
			_mark(series, "restart %d" % (i + 1))
			if i == 1:
				first = _census()
		_diff(series + " restart2->15", first, _census())
		var slopes := _slopes(series, 2)
		for key: String in ["node", "orph", "con"]:
			if absf(float(slopes[key])) > 0.01:
				passed = false
		if float(slopes.obj) > 1.0 or float(slopes.res) > 1.0 or float(slopes.kb) > 64.0:
			passed = false
	return passed


# --- 2: level switching ---

func _switching() -> void:
	var first := {}
	for cycle in 5:
		for id in LEVEL_IDS:
			await _go(id, true)
			_mark("switch-" + id, "cycle %d" % (cycle + 1))
			_mark("switch-all", "cycle %d %s" % [cycle + 1, id])
		if cycle == 0:
			first = _census()
	_diff("switch cycle1->5 (in forest)", first, _census())
	for id in LEVEL_IDS:
		_slopes("switch-" + id, 1)


# --- 4: menus ---

func _menus() -> void:
	Game.save.level = "meadow"
	await _go("meadow", false)
	var hud: Node = get_tree().current_scene.get_node("Hud")
	_mark("menu-title", "before")
	var first := _census()
	for i in 30:
		for overlay: String in ["shop", "settings"]:
			hud._open_overlay(overlay)
			await _ticks(3)
			hud.close_overlay()
			await _ticks(3)
		if i % 5 == 4 or i == 0:
			await _ticks(40)
			_mark("menu-title", "after %d" % (i + 1))
	_diff("shop/settings x30", first, _census())
	Game.start_level()
	await _ticks(60)
	_mark("menu-pause", "before")
	first = _census()
	for i in 30:
		Game.set_paused(true)
		await _ticks(3)
		hud._open_overlay("settings")
		await _ticks(3)
		hud.close_overlay()
		Game.set_paused(false)
		await _ticks(3)
		if i % 5 == 4 or i == 0:
			await _ticks(40)
			_mark("menu-pause", "after %d" % (i + 1))
	_diff("pause x30", first, _census())
	await _go("meadow", false)
	hud = get_tree().current_scene.get_node("Hud")
	Game.save.hats = ["cap", "straw", "party", "beanie", "tophat", "crown"]
	_mark("dress", "before")
	first = _census()
	for i in 60:
		Game.cycle_character(1)
		Game.set_hat(Game.HATS[i % Game.HATS.size()].id)
		await _ticks(5)
		if i % 6 == 5:
			await _ticks(40)
			_mark("dress", "after %d" % (i + 1))
	_diff("animal+hat x60", first, _census())
	_slopes("menu-title", 1)
	_slopes("menu-pause", 1)
	_slopes("dress", 1)


# --- 3: play ---

func _find(file: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var stack: Array[Node] = [get_tree().current_scene]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var script: Script = node.get_script()
		if script and script.resource_path.get_file() == file and not node.is_queued_for_deletion():
			out.append(node)
		stack.append_array(node.get_children())
	return out


func _put(pos: Vector3) -> void:
	Game.player.global_position = pos
	Game.player.velocity = Vector3.ZERO
	Game.player.reset_physics_interpolation()


## 180 s of game time: runs, jumps, attacks, visits coins / crates / enemies / cages, falls.
## In the forest the second half stays with the boss.
func _play(id: String) -> void:
	await _go(id, true)
	var series := "play-" + id
	_mark(series, "t=0")
	var first := _census()
	var falls := 0
	var hurts := 0
	var max_nodes := 0
	# The bot must not finish the level: a won game ignores input.
	for goal in _find("goal.gd"):
		(goal as Area3D).set_deferred("monitoring", false)
	for frame in range(1, 10801):
		var step := frame % 240
		if frame % 30 == 1:
			Input.action_press("jump")
		elif frame % 30 == 15:
			Input.action_release("jump")
		if step == 1:
			Input.action_press("move_forward", 0.9)
		if frame % 47 == 0:
			Input.action_press("attack")
		elif frame % 47 == 3:
			Input.action_release("attack")
		if frame % 131 == 0:
			Input.action_press("roll")
		elif frame % 131 == 3:
			Input.action_release("roll")
		var in_boss := id == "forest" and frame > 3600
		if in_boss:
			var boss: Node3D = get_tree().current_scene.get_node("Level").boss
			if frame % 600 == 1:
				print("  boss t=%d state %d hits %d hazard list %d puffs %d pods %d rings %d nodes %d" % [frame / 60, boss.state, boss.hits, boss._hazards.size(),
						_census().get("CPUParticles3D", 0), _find("boss_pod.gd").size(), _find("boss_ring.gd").size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
			if frame % 90 == 0 and Vector2(Game.player.global_position.x - boss.center.x, Game.player.global_position.z - boss.center.z).length() > boss.arena_radius:
				Game.kill_y = -50.0
				_put(boss.center + Vector3(0, 0.3, 6))
			# Hit him every 25 s, so the fight also ends once (coins, pops).
			if frame % 1500 == 0 and boss.is_fighting() and frame > 6000:
				boss._take_hit()
		else:
			if step == 60:
				var coins := _find("coin.gd")
				if not coins.is_empty():
					_put(coins[0].global_position + Vector3.DOWN * 0.4)
			elif step == 120:
				var things := _find("crate.gd") + _find("cage.gd") + _find("enemy.gd")
				if not things.is_empty():
					var thing := things[(frame / 240) % things.size()]
					_put(thing.global_position + Vector3.UP * 0.2)
					if thing.has_method(&"hit"):
						thing.hit(Game.player, &"attack")
			elif step == 180:
				Game.player.take_hit(Game.player.global_position + Vector3.FORWARD)
				hurts += 1
			elif step == 210:
				falls += 1
				_put(Vector3(Game.player.global_position.x, Game.kill_y - 1.0, Game.player.global_position.z))
		max_nodes = maxi(max_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		await get_tree().physics_frame
		if frame % 900 == 0:
			_mark(series, "t=%ds coins=%d friends=%d hearts=%d state=%d" % [frame / 60, Game.coins, Game.friends_rescued, Game.hearts, Game.state])
	Input.action_release("move_forward")
	Input.action_release("jump")
	Input.action_release("attack")
	Input.action_release("roll")
	await _ticks(240)
	_mark(series, "settled")
	_diff(series + " start->end", first, _census())
	print(series, " falls ", falls, " hurts ", hurts, " max nodes ", max_nodes)
	_slopes(series, 4)
