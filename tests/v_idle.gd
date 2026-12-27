extends Node3D
## The animal gets bored and dozes off when nobody plays (scripts/things/idle_pose.gd): when it
## starts, what stops it, that an input is never slower because of it, and that it is calm with
## reduced motion. With a window it only saves pictures of all the animals to build/shots/boss/:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/v_idle.tscn

const PlayerScript := preload("res://scripts/player.gd")
const IdlePose := preload("res://scripts/things/idle_pose.gd")
const FOLDER := "res://build/shots/boss/"
const PARTS: Array[String] = ["Body", "Head", "Tail", "FootL", "FootR", "ArmL", "ArmR", "EarL", "EarR"]


## Stands in for the camera rig while it flies.
class Flight extends Node3D:
	var flying := false

	func is_intro_running() -> bool:
		return flying


var _fails := 0
var _p: CharacterBody3D
var _twin: CharacterBody3D  ## the same player without the idle poses
var _rig: Flight


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "reduce_motion": false, "hat": "", "face": "", "neck": "", "back": "", "character": "cat"}, true)
	Game.reset_run()
	_block(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_rig = Flight.new()
	add_child(_rig)
	var camera := Camera3D.new()
	_rig.add_child(camera)
	camera.global_position = Vector3(0, 3, 8)
	camera.look_at(Vector3(0, 0.5, 0))
	camera.make_current()
	_twin = _spawn(Vector3(6, 0, 0))
	_p = _spawn(Vector3.ZERO)
	Game.kill_y = -50.0
	Game.start_level()
	await _ticks(30)
	if DisplayServer.get_name() == "headless":
		await _course(false)
		await _inputs()
		await _stoppers()
		await _platform()
		await _course(true)
		Game.set_setting("reduce_motion", false)
		await _all_looks()
		print("     pictures NOT tested (needs a window)")
	else:
		await _pictures()
	Game.reset_run()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT v_idle: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _spawn(at: Vector3) -> CharacterBody3D:
	var player: CharacterBody3D = PlayerScript.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = at
	add_child(player)
	return player


func _block(at: Vector3, size: Vector3, moving := false) -> PhysicsBody3D:
	var body: PhysicsBody3D = AnimatableBody3D.new() if moving else StaticBody3D.new()
	body.collision_layer = Game.WORLD
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	body.add_child(node)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.75, 0.45)
	mesh.material = mat
	look.mesh = mesh
	body.add_child(look)
	body.position = at
	add_child(body)
	return body


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _idle(player := _p) -> IdlePose:
	return player._model.idle


func _lids(player := _p) -> MeshInstance3D:
	return player._model.lids


func _part(part: String, player := _p) -> Node3D:
	return player._model.get_node_or_null(part)


## Straight to this second of standing still.
func _skip_to(second: float) -> void:
	_idle().wake()
	await _ticks(20)
	_idle().still = second


## The whole course in real time.
func _course(calm: bool) -> void:
	print("[reduce motion %s]" % ("on" if calm else "off"))
	Game.set_setting("reduce_motion", calm)
	_idle().wake()
	await _ticks(20)
	_idle().still = 0.0
	var body: Transform3D = _idle()._rest.Body
	var first := -1.0
	var most := {"yaw": 0.0, "spread": 0.0}
	var sat := -1.0
	var closed := -1.0
	var fastest := 0.0
	var last: Transform3D = _part("Head").transform
	for i in 60 * 24:
		await _ticks(1)
		var time := (i + 1) / 60.0
		if first < 0.0 and _idle()._active:
			first = time
		most.yaw = maxf(most.yaw, absf(_idle()._now[IdlePose.YAW]))
		most.spread = maxf(most.spread, _idle()._now[IdlePose.SPREAD])
		var head: Transform3D = _part("Head").transform
		if time > 3.0:
			fastest = maxf(fastest, last.basis.get_rotation_quaternion().angle_to(head.basis.get_rotation_quaternion()) * 60.0)
		last = head
		if sat < 0.0 and body.origin.y - _part("Body").position.y > 0.05:
			sat = time
		if closed < 0.0 and _idle().dozing and _lids().visible and _lids().mesh == _p._model.looks[&"sleepy"]:
			closed = time
	_check(absf(first - IdlePose.START) < 0.1, "small things start after %.2f s" % first)
	_check(most.yaw > (0.15 if calm else 0.35) and most.yaw < 0.6, "looks around, %.2f rad to a side" % most.yaw)
	_check(is_zero_approx(most.spread) if calm else most.spread > 0.8, "stretches: arms %.2f rad" % most.spread)
	_check(sat > IdlePose.DOZE and sat < IdlePose.DOZE + 1.5 and closed > sat and closed < 22.5, "sits after %.2f s, eyes closed after %.2f s" % [sat, closed])
	_check(fastest < (1.3 if calm else 3.5), "head turns at most %.2f rad/s" % fastest)
	if calm:
		var steady := true
		var before: float = _part("Body").scale.y
		for i in 200:
			await _ticks(1)
			steady = steady and is_equal_approx(_part("Body").scale.y, before)
		_check(steady, "no breathing movement of the idle pose")


## Wakes with every input and compares the player with its twin, tick by tick.
func _inputs() -> void:
	print("[inputs]")
	_twin._model.set_physics_process(false)
	for action: String in ["jump", "attack", "roll", "move_right", "move_forward"]:
		_twin.global_position = _p.global_position + Vector3(6, 0, 0)
		_twin.global_basis = _p.global_basis
		_twin._heading = _p._heading
		_twin.velocity = _p.velocity
		await _skip_to(21.0)
		await _ticks(150)
		_twin._clock = _p._clock
		var dozed: bool = _idle().dozing and _lids().visible
		var offset := _twin.global_position - _p.global_position
		var worst := 0.0
		var gone := -1
		var eyes := -1
		var moving := -1
		Input.action_press(action)
		for i in 40:
			await _ticks(1)
			if i == 25:
				Input.action_release(action)
			# The signal comes before the tick: what is seen here is the result of the last one.
			worst = maxf(worst, (_twin.global_position - _p.global_position).distance_to(offset))
			worst = maxf(worst, _twin.velocity.distance_to(_p.velocity))
			if moving < 0 and _p.velocity.length() > 0.5:
				moving = i
			if eyes < 0 and not _idle().dozing:
				eyes = i
			if gone < 0 and not _idle()._active:
				gone = i
		_check(dozed and worst < 0.001, "%s: moves exactly like without the idle pose (off by %.5f)" % [action, worst])
		_check(moving >= 0 and moving <= 1 and eyes >= 0 and eyes <= 1 and gone >= 0 and gone <= 7, "%s: body moves in tick %d, awake in tick %d, pose gone in tick %d" % [action, moving, eyes, gone])
		await _ticks(80)
	# Nothing is left behind: both models stand alike.
	for part in PARTS:
		if part == "Body":
			_check(_part(part).transform.is_equal_approx(_idle()._rest.Body), "Body back in place")
	_twin._clock = _p._clock
	await _skip_to(21.0)
	await _ticks(100)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(300, 100)
	Input.parse_input_event(touch)
	await _ticks(10)
	_check(not _idle().dozing and _idle().still < 1.0, "a finger anywhere wakes it")
	touch = touch.duplicate()
	touch.pressed = false
	Input.parse_input_event(touch)
	await _skip_to(21.0)
	await _ticks(100)
	Game.look_input.emit(Vector2(5, 0))
	_check(not _idle().dozing, "turning the camera wakes it")
	await _skip_to(21.0)
	await _ticks(100)
	_p.take_hit(_p.global_position + Vector3.BACK)
	await _ticks(2)
	_check(not _idle().dozing and _p._model.mood == &"hurt", "a hit wakes it, with the face of a hit")
	Game.hearts = 3
	var dizzy := false
	for i in 120:
		await _ticks(1)
		dizzy = dizzy or _p._model.mood == &"dizzy"
	_check(dizzy, "hurt is followed by a dizzy face")


func _stoppers() -> void:
	print("[pause, menus, camera flight]")
	await _skip_to(21.0)
	await _ticks(100)
	Game.set_paused(true)
	_check(not _idle()._active and not _lids().visible and _part("Body").transform.is_equal_approx(_idle()._rest.Body), "a pause ends it at once")
	await _ticks(400)
	_check(_idle().still == 0.0, "no time passes in the pause")
	Game.set_paused(false)
	await _ticks(60)
	_check(_idle().still > 0.5 and _idle().still < 1.2, "starts from zero after the pause")
	for state: int in [Game.State.TITLE, Game.State.WON]:
		_idle().still = 21.0
		Game._set_state(state)
		await _ticks(100)
		_check(not _idle()._active and _idle().still == 0.0, "not in state %s" % Game.State.keys()[state])
		Game._set_state(Game.State.PLAYING)
	await _skip_to(4.5)
	_rig.flying = true
	await _ticks(400)
	_check(not _idle()._active and _idle().still < 5.0, "not while the camera flies")
	_rig.flying = false


func _platform() -> void:
	print("[moving platforms]")
	for way: Vector3 in [Vector3(0.01, 0, 0), Vector3(0, 0.008, 0), Vector3(0, 0, 0.002)]:
		var plate := _block(Vector3(-15, 1.0, -10), Vector3(4, 0.5, 4), true) as AnimatableBody3D
		await _ticks(2)
		_p.velocity = Vector3.ZERO
		_p.global_position = plate.position + Vector3(0, 0.3, 0)
		await _ticks(40)
		_idle().still = 0.0
		var most := 0.0
		for i in 420:
			plate.position += way
			await _ticks(1)
			most = maxf(most, _idle().still)
		_check(_p.is_on_floor() and most < 1.0, "carried at %.2f m/s: never still for more than %.2f s" % [way.length() * 60.0, most])
		plate.free()
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3.ZERO
	await _ticks(60)


func _dress(player: CharacterBody3D, animal: String, hat: String, acc: String) -> void:
	Game.save.merge({"character": animal, "hat": hat}, true)
	for slot: String in Game.BODY_WEAR_ORDER:
		Game.save[slot] = acc if Game.wear_slot(acc) == slot else ""
	player._rebuild_model(animal)


## No part and nothing worn goes into the ground, for every animal with everything.
func _all_looks() -> void:
	print("[all animals]")
	for animal: Dictionary in Game.CHARACTERS:
		var lowest := 10.0
		var who := ""
		for acc: Dictionary in Game.ACCS:
			_dress(_p, animal.id, "tophat", acc.id)
			await _ticks(2)
			_idle().still = 10.4
			await _ticks(40)
			var stretched := _lowest()
			_idle().still = 21.5
			for i in 5:
				await _ticks(30)
				var now := minf(_lowest(), stretched)
				if now < lowest:
					lowest = now
					who = acc.id
		_check(lowest > -0.012, "%s: nothing in the ground, lowest %.3f m (%s)" % [animal.id, lowest, who if who != "" else "bare"])
	_dress(_p, "cat", "", "")
	await _ticks(5)


func _lowest() -> float:
	var out := 10.0
	for node: MeshInstance3D in _p._model.find_children("*", "MeshInstance3D", true, false):
		if not node.is_visible_in_tree():
			continue
		for i in node.mesh.get_surface_count():
			for vertex: Vector3 in node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var y := (node.global_transform * vertex).y
				if y < out:
					out = y
	return out


# --- Pictures -------------------------------------------------------------------------------------

func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_twin.free()
	_p.free()
	var view := SubViewport.new()
	view.size = Vector2i(1500, 1250)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	view.world_3d = get_viewport().find_world_3d()
	var camera := Camera3D.new()
	camera.fov = 26.0
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 0.8
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.83, 0.96)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sets := {
		"bare": ["", ""], "tophat_scarf": ["tophat", "scarf"], "cap_cape": ["cap", "cape"],
		"wizard_backpack": ["wizard", "backpack"], "headphones_bowtie": ["headphones", "bowtie"],
		"crown_glasses": ["crown", "glasses"], "flowers_bandana": ["flowers", "bandana"],
	}
	var hats: Array = Game.HATS.map(func(entry: Dictionary) -> String: return entry.id)
	# Three rows: from the front, from the side, from behind.
	var players: Array[CharacterBody3D] = []
	var animals: int = Game.CHARACTERS.size()
	var middle: float = (animals - 1) * 0.5
	for row in 3:
		for i in animals:
			players.append(_spawn(Vector3((i - middle) * 1.5, 0.05, -row * 40.0 + 0.0)))
			players[-1].position = Vector3((i - middle) * 1.5, 0.05, -3.0 * row + 3.0)
	for name: String in sets:
		var worn: Array = sets[name]
		if worn[0] != "" and not worn[0] in hats:
			print("     no hat ", worn[0])
			continue
		for i in players.size():
			var player := players[i]
			var turn: float = [PI, PI * 0.5, 0.15][i / animals]
			player._heading = -Vector3(sin(turn), 0, cos(turn))
			player.rotation.y = turn
			_dress(player, Game.CHARACTERS[i % animals].id, worn[0], worn[1])
		await _ticks(30)
		camera.global_position = Vector3(0, 9.5, 17.5)
		camera.look_at(Vector3(0, 0.25, 0.1))
		for moment: Array in [["stretch", 10.6], ["doze", 21.0]]:
			for player in players:
				_idle(player).still = moment[1]
			await _ticks(150 if moment[0] == "doze" else 45)
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(FOLDER + "idle_%s_%s.png" % [moment[0], name])
	for player in players:
		player.free()
	view.free()
	Game.player = null
