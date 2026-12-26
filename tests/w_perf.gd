extends Node
## Auto quality drop (fed frame times) and shader warm-up.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/w_perf.tscn
## Windowed (also proves what triggers a compile):
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/w_perf.tscn

const PerfScript := preload("res://scripts/perf.gd")

var _ok := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(text: String, good: bool) -> void:
	_ok = _ok and good
	print("ok   " if good else "FAIL ", text)


func _run() -> void:
	var saved := Game.save.duplicate(true)
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_drop_checks()
	_cap_checks()
	await _warm_checks()
	await _freed_checks()
	if DisplayServer.get_name() != "headless":
		await _trigger_checks()
	Game.save = saved
	Game._save()
	print("RESULT perf: ", "ok" if _ok else "FAILED")
	get_tree().quit(0 if _ok else 1)


func _fresh(quality: int) -> Node:
	Game.save.quality = quality
	PerfScript.manual = false
	var perf: Node = PerfScript.new()
	perf.sample = false
	add_child(perf)
	Game.reset_run()
	Game.start_level()
	return perf


## Feeds `seconds` of frames of one length.
func _feed(perf: Node, frame: float, seconds: float) -> void:
	for i in roundi(seconds / frame):
		perf.feed(frame)


func _quality() -> int:
	return int(Game.setting("quality"))


func _drop_checks() -> void:
	var told: Array[String] = []
	var hear := func(text: String) -> void: told.append(text)
	Game.toast.connect(hear)
	var perf := _fresh(2)
	_feed(perf, 1.0 / 60.0, 30.0)
	_check("60 FPS keeps high quality", _quality() == 2)
	perf.free()

	perf = _fresh(2)
	_feed(perf, 0.04, 6.8)
	_check("25 FPS: nothing before 3 s + 4 s", _quality() == 2)
	_feed(perf, 0.04, 0.4)
	_check("25 FPS: one step after 7 s, with a message", _quality() == 1 and told == [PerfScript.MESSAGE])
	_feed(perf, 0.04, 9.6)
	_check("no second step within 10 s", _quality() == 1)
	_feed(perf, 0.04, 0.8)
	_check("second step about 10 s after the first", _quality() == 0)
	_feed(perf, 0.04, 40.0)
	_check("never below 0, two messages only", _quality() == 0 and told.size() == 2)
	_check("own steps are not taken for the player's", not PerfScript.manual)
	perf.free()

	perf = _fresh(2)
	_feed(perf, 0.04, 2.9)
	_feed(perf, 1.0 / 60.0, 30.0)
	_check("slow frames during the first 3 s are ignored", _quality() == 2)
	for i in 20:
		_feed(perf, 1.0 / 60.0, 1.0)
		perf.feed(0.6)
		perf.feed(3.0)
	_check("single spikes (0.6 s each second) and stalls do not count", _quality() == 2)
	_feed(perf, 0.15, 8.0)
	_check("a long run of very slow frames does count", _quality() == 1)
	perf.free()

	perf = _fresh(2)
	_feed(perf, 1.0 / 60.0, 4.0)
	Game.set_paused(true)
	_feed(perf, 0.05, 20.0)
	Game.set_paused(false)
	Game.state = Game.State.TITLE
	_feed(perf, 0.05, 20.0)
	Game.state = Game.State.PLAYING
	_check("pause and menus are ignored", _quality() == 2)
	Game.set_setting("sensitivity", 1.2)
	_check("other settings are not a manual quality change", not PerfScript.manual)
	Game.set_setting("quality", 1)
	_feed(perf, 0.04, 60.0)
	_check("a change by hand stops auto-lowering", PerfScript.manual and _quality() == 1)
	perf.free()
	var next: Node = PerfScript.new()
	next.sample = false
	add_child(next)
	_feed(next, 0.04, 60.0)
	_check("and it stays stopped after the next load", _quality() == 1)
	next.free()
	PerfScript.manual = false
	Game.toast.disconnect(hear)


## Feeds `seconds` of frames, taking the lengths (milliseconds) in turn.
func _feed_mix(perf: Node, lengths: Array, seconds: float) -> void:
	var fed := 0.0
	var i := 0
	while fed < seconds:
		var frame: float = lengths[i % lengths.size()] * 0.001
		perf.feed(frame)
		fed += frame
		i += 1


func _cap_checks() -> void:
	# [what, frame lengths in ms, quality expected after 9 s of play, starting from 2]
	var cases := [
		["a steady 30 FPS cap keeps the quality", [1000.0 / 30.0], 2],
		["a 30 FPS cap with jitter keeps it", [31.5, 35.0, 33.4, 32.2, 34.6], 2],
		["a cap with a few late frames (1 in 10) keeps it", [33.3, 33.3, 33.3, 33.3, 33.3, 33.3, 33.3, 33.3, 33.3, 50.0], 2],
		["about 30 FPS with a wide spread lowers it", [25.0, 42.0, 28.0, 45.0, 30.0], 1],
		["a median of 33 ms but below 26 FPS lowers it", [33.3, 33.3, 33.3, 33.3, 33.3, 33.3, 90.0, 33.3, 90.0, 33.3, 90.0], 1],
		["a steady 28 FPS, outside the cap's median, lowers it", [36.0], 1],
	]
	for case: Array in cases:
		var perf := _fresh(2)
		_feed_mix(perf, case[1], 9.0)
		_check(case[0], _quality() == case[2])
		perf.free()
	PerfScript.manual = false


func _count() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func _warm_checks() -> void:
	var tree := get_tree()
	Game.save.quality = 1
	var places: Array = Game.LEVELS.map(func(entry: Dictionary) -> String: return entry.id)
	places.append("hub")
	for id: String in places:
		Game.in_hub = id == "hub"
		if not Game.in_hub:
			Game.save.level = id
		Game.skip_title = true
		var main: Node = load("res://main.tscn").instantiate()
		tree.root.add_child(main)
		# Effects made at the start are gone after this.
		for i in 150:
			await tree.physics_frame
		var perf: Node = main.get_node("Perf")
		print("     %s, the warm-up at load: %d drawn, setup %.1f ms, its frames %.1f ms" % [id, perf.warm_count, perf.warm_setup_ms, perf.warm_frames_ms])
		var before := _count()
		var resources := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		perf.warm_up()
		var during := _count()
		await perf.warmed
		var after := _count()
		_check("%s: %d drawn, nodes %d -> %d -> %d, nothing left; setup %.1f ms, frames %.1f ms, resources +%d" % [id,
				perf.warm_count, before, during, after, perf.warm_setup_ms, perf.warm_frames_ms,
				int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)) - resources],
				perf.warm_count > 5 and during > before and after == before
				and main.find_child("WarmUp", true, false) == null)
		# Not freed in the middle of the signal the line above waited for.
		await tree.process_frame
		main.free()
		for i in 3:
			await tree.process_frame
	Game.in_hub = false
	Game.skip_title = false


## The node goes away in the middle of a warm-up: nothing may stay behind, and no error may
## be printed (run the test and search its output for "class instance is gone").
func _freed_checks() -> void:
	var tree := get_tree()
	var main: Node = load("res://main.tscn").instantiate()
	tree.root.add_child(main)
	for i in 150:
		await tree.physics_frame
	var perf: Node = main.get_node("Perf")
	var before := _count()
	perf.warm_up()
	var during := _count()
	perf.free()
	for i in 6:
		await tree.process_frame
	_check("freed during a warm-up: nodes %d -> %d -> %d (one less: the node itself)" % [before, during, _count()],
			during > before and _count() == before - 1 and main.find_child("WarmUp", true, false) == null)
	# Leaving the tree without being freed, then the whole scene freed mid warm-up.
	var other: Node = PerfScript.new()
	main.add_child(other)
	await tree.process_frame
	await tree.process_frame
	main.remove_child(other)
	other.warm_up()
	for i in 4:
		await tree.process_frame
	_check("removed from the tree: nothing left", main.find_child("WarmUp", true, false) == null)
	other.free()
	var last: Node = PerfScript.new()
	main.add_child(last)
	await tree.process_frame
	main.free()
	for i in 6:
		await tree.process_frame


## A shader that was never compiled before (a new number in its code every time).
func _new_materials(count: int) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for i in count:
		var shader := Shader.new()
		shader.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(%.9f, fract(UV.x * %d.0), 0.5); }" % [randf(), i + 2]
		var material := ShaderMaterial.new()
		material.shader = shader
		out.append(material)
	return out


func _frame_ms(frames := 3) -> float:
	var start := Time.get_ticks_usec()
	for i in frames:
		await RenderingServer.frame_post_draw
	return (Time.get_ticks_usec() - start) * 0.001


## First draw of new shaders, then the same ones drawn large. A compile shows as a slow first draw.
func _trigger_checks() -> void:
	randomize()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	await _frame_ms(10)
	var quad := QuadMesh.new()
	for way: String in ["hidden", "behind the camera", "tiny in front", "full size"]:
		var nodes: Array[MeshInstance3D] = []
		for material in _new_materials(2):
			var node := MeshInstance3D.new()
			node.mesh = quad
			node.material_override = material
			node.position.z = -1.0
			match way:
				"hidden": node.visible = false
				"behind the camera": node.position.z = 2.0
				"tiny in front": node.scale = Vector3.ONE * PerfScript.TINY
			add_child(node)
			nodes.append(node)
		var first: float = await _frame_ms()
		for node in nodes:
			node.visible = true
			node.position.z = -1.0
			node.scale = Vector3.ONE
		var second: float = await _frame_ms()
		print("     2 new shaders, %s: first 3 frames %.0f ms, then shown full size %.0f ms" % [way, first, second])
		for node in nodes:
			node.free()
		await _frame_ms()
	camera.free()
