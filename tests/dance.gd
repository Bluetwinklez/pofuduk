extends Node3D
## The dances (scripts/things/dance_pose.gd, scripts/dance_hud.gd): every animal does all of them
## and stands as before afterwards, anything the player does ends them at once and is not slower
## for it, the button only shows while standing still, and villagers dance along.
## With a window it saves one sheet for every animal to build/shots/photo/:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/dance.tscn

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const HudScript := preload("res://scripts/hud.gd")
const DanceHud := preload("res://scripts/dance_hud.gd")
const DancePose := preload("res://scripts/things/dance_pose.gd")
const Dances := preload("res://scripts/things/dance_list.gd")
const FOLDER := "res://build/shots/photo/"

var _fails := 0
var _p: CharacterBody3D
var _twin: CharacterBody3D
var _hud: CanvasLayer
var _dances: CanvasLayer
var _camera: Camera3D
var _drop: Array[Node] = []


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "reduce_motion": false, "hat": "", "face": "", "neck": "", "back": "", "character": "cat", "language": "tr", "levels": {}}, true)
	Game.in_hub = false
	Game.reset_run()
	_block(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.position = Vector3(0, 3, 8)
	_camera.look_at(Vector3(0, 0.5, 0))
	_camera.make_current()
	Game.kill_y = -50.0
	if DisplayServer.get_name() == "headless":
		_twin = _spawn(Vector3(6, 0, 0))
		_p = _spawn(Vector3.ZERO)
		_hud = HudScript.new()
		add_child(_hud)
		_dances = DanceHud.new()
		_dances.setup(_hud)
		add_child(_dances)
		Game.start_level()
		await _ticks(30)
		_poses()
		await _whole()
		await _stops()
		await _button()
		for node: Node in [_dances, _hud, _p, _twin]:
			node.queue_free()
		await _ticks(3)
		await _village()
		print("     pictures NOT tested (needs a window)")
	else:
		await _pictures()
		_p.queue_free()
		await _on_screen("meadow")
		await _on_screen("hub")
	Game.in_hub = false
	Game.reset_run()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT dance: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _spawn(at: Vector3) -> CharacterBody3D:
	var player: CharacterBody3D = PlayerScript.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = at
	add_child(player)
	return player


func _block(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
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


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _moves() -> DancePose:
	return _p._model.moves


## Every part with its place in the model, to see that nothing is left over.
static func _stand(model: Node3D) -> Dictionary:
	var places := {"": model.transform}
	for part in model.get_children():
		if part is Node3D:
			places[part.name] = part.transform
	return places


static func _same(one: Dictionary, other: Dictionary) -> bool:
	return one.keys().all(func(part: Variant) -> bool: return other.has(part) and one[part].is_equal_approx(other[part]))


static func _lowest(model: Node3D) -> float:
	var low := INF
	for part: String in ["FootL", "FootR", "Tail", "Body"]:
		var node := model.get_node_or_null(part) as MeshInstance3D
		if node:
			var place := model.transform * node.transform
			for point in node.mesh.get_faces():
				low = minf(low, (place * point).y)
	return low


## All animals, all dances, by numbers.
func _poses() -> void:
	print("[poses]")
	for one in Game.CHARACTERS:
		var model := PlayerModel.build(one.id)
		add_child(model)
		var moves := DancePose.new(model, _p)
		var before := _stand(model)
		var lowest := INF
		var dull: Array[String] = []
		var jumps := 0.0
		for entry in Dances.LIST:
			var moved := 0.0
			var last := Transform3D.IDENTITY
			for i in 40:
				var t: float = entry.seconds * i / 39.0
				moves._put(DancePose.pose(entry.id, t, entry.seconds, false), 1.0)
				for part: String in ["ArmL", "ArmR", "Head", "FootL", "Body"]:
					if model.has_node(part):
						moved = maxf(moved, (model.transform * model.get_node(part).transform).origin.distance_to((before[""] * before[part]).origin))
				lowest = minf(lowest, _lowest(model))
				if i > 0:
					jumps = maxf(jumps, last.origin.distance_to(model.transform.origin) / (entry.seconds / 39.0))
				last = model.transform
			if moved < 0.05:
				dull.append(entry.id)
			moves._restore()
			_check(_same(before, _stand(model)), "%s stands as before after %s" % [one.id, entry.id]) if entry.id == "cheer" else null
		_check(dull.is_empty() and lowest > -0.035, "%s: every dance moves it, lowest point %.3f m" % [one.id, lowest])
		for entry in Dances.LIST:
			for moment in 2:
				moves.show_still(entry.id, moment)
			moves.hide_still()
		_check(_same(before, _stand(model)) and model.mood == &"", "%s: stills leave nothing behind" % one.id)
		model.queue_free()


## In the running game: from start to end, and the free ones only.
func _whole() -> void:
	print("[one whole dance]")
	Game.save.album = {}
	var free := Dances.LIST.filter(func(entry: Dictionary) -> bool: return Dances.owned(entry.id)).map(func(entry: Dictionary) -> String: return entry.id)
	_check(free == ["wave", "hop"], "free without the album: %s" % ", ".join(free))
	_check(not _p._model.perform("cheer") and Game.dance == "", "an earned one is refused")
	var told: Array[String] = []
	var note := func(id: String) -> void: told.append(id)
	Game.dance_changed.connect(note)
	var place := _p.global_transform
	for calm: bool in [false, true]:
		Game.set_setting("reduce_motion", calm)
		await _ticks(5)
		_check(_p._model.perform("hop") and Game.dance == "hop" and _p._model.mood == &"happy", "starts, with a happy face")
		var high := 0.0
		var length := 0
		while Game.dance != "" and length < 600:
			await _ticks(1)
			length += 1
			high = maxf(high, _p._model.position.y + 0.55)
		_check(absf(length / 60.0 - 3.4) < 0.1 and _p._model.mood == &"", "ends after %.2f s" % (length / 60.0))
		_check(high < 0.1 if calm else high > 0.25, "hops %.2f m high%s" % [high, ", calm" if calm else ""])
		_check(_p.global_transform.is_equal_approx(place), "the player itself did not move")
	Game.set_setting("reduce_motion", false)
	_check(told == ["hop", "", "hop", ""], "told once at the start and once at the end")
	Game.dance_changed.disconnect(note)


## Everything that ends a dance, compared with a twin that never danced.
func _stops() -> void:
	print("[what stops it]")
	_twin._model.set_physics_process(false)
	for action: String in ["jump", "attack", "roll", "move_right", "move_forward"]:
		_twin.global_position = _p.global_position + Vector3(6, 0, 0)
		_twin.global_basis = _p.global_basis
		_twin._heading = _p._heading
		_twin.velocity = _p.velocity
		await _ticks(10)
		_p._model.perform("wave")
		await _ticks(50)
		var danced: bool = Game.dance == "wave"
		var offset := _twin.global_position - _p.global_position
		var worst := 0.0
		var ended := -1
		Input.action_press(action)
		for i in 40:
			await _ticks(1)
			if i == 25:
				Input.action_release(action)
			if ended < 0 and Game.dance == "":
				ended = i
				_check(_p._model.position == Vector3(0, -0.55, 0) and _p._model.basis.is_equal_approx(Basis.IDENTITY) and _p._model.mood == &"", "%s: the pose is gone" % action)
			worst = maxf(worst, (_twin.global_position - _p.global_position).distance_to(offset))
		_check(danced and ended >= 0 and ended <= 1 and worst < 0.001, "%s: ends in tick %d, moves like the twin (off by %.5f)" % [action, ended, worst])
		await _ticks(90)
	var others := {
		"a hit": func() -> void: _p.take_hit(_p.global_position + Vector3.BACK),
		"a spring": func() -> void: _p.launch(Vector3.UP * 8.0),
		"the pause": func() -> void: Game.set_paused(true),
		"a respawn": func() -> void: Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0))),
		"the end": func() -> void: Game._set_state(Game.State.WON),
		"another hat": func() -> void: Game.hat_changed.emit(""),
	}
	for what: String in others:
		await _ticks(30)
		_check(_p._model.perform("wave"), "dances before %s" % what)
		await _ticks(40)
		others[what].call()
		await _ticks(2)
		_check(Game.dance == "" and _p._model.position == Vector3(0, -0.55, 0), "%s ends it" % what)
		# A spring and a respawn surprise the animal (PLAN.md P9).
		var face: StringName = {"a hit": &"hurt", "the end": &"happy", "a spring": &"surprise", "a respawn": &"surprise"}.get(what, &"")
		_check(_p._model.mood == face, "face after %s: '%s'" % [what, _p._model.mood])
		if Game.state == Game.State.PAUSED:
			Game.set_paused(false)
		elif Game.state != Game.State.PLAYING:
			Game._set_state(Game.State.PLAYING)
		await _ticks(110)
	Game.hearts = 3


func _touch(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = pressed
		touch.position = at
		get_viewport().push_input(touch, true)
		await _ticks(2)


func _areas() -> int:
	return _dances.buttons.filter(func(one: Button) -> bool: return one.is_visible_in_tree()).size()


func _button() -> void:
	print("[button and row]")
	for screen: Vector2i in [Vector2i(844, 390), Vector2i(667, 375), Vector2i(1024, 768)]:
		get_window().size = screen
		await _ticks(6)
		Input.action_press("move_right")
		await _ticks(20)
		_check(_areas() == 0, "%s: no touch area while running" % screen)
		Input.action_release("move_right")
		await _ticks(40)
		_check(_areas() == 0, "%s: none right after stopping" % screen)
		await _ticks(100)
		_check(_areas() == 1 and _dances.button.visible, "%s: the button after a moment" % screen)
		await _touch(_dances.button.get_global_rect().get_center())
		_check(_dances.row.visible and _areas() == 7 and _dances.button.visible, "%s: it opens the row" % screen)
		var fits := true
		var room := Rect2(Vector2.ZERO, _hud.root.size)
		for one: Button in _dances.buttons:
			var rect := Rect2(one.position + (_dances.row.position if one != _dances.button else Vector2.ZERO), one.size)
			fits = fits and room.encloses(rect)
			for other: Control in _hud.touch.buttons.values():
				fits = fits and not rect.intersects(Rect2(other.position, other.size))
		_check(fits, "%s: inside the screen, on no other button" % screen)
		await _touch(_dances.cards[4].get_global_rect().get_center())
		_check(Game.dance == "" and _dances.row.visible, "%s: a locked one only says where it comes from" % screen)
		await _touch(_dances.cards[0].get_global_rect().get_center())
		_check(Game.dance == "wave" and not _dances.row.visible, "%s: a free one starts" % screen)
		await _ticks(10)
		_check(Game.dance == "wave", "%s: the finger that chose it does not end it" % screen)
		await _ticks(200)
	get_window().size = Vector2i(844, 390)
	await _ticks(6)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_2
	key.pressed = true
	Input.parse_input_event(key)
	await _ticks(3)
	_check(Game.dance == "hop", "key 2 dances")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	pad.pressed = true
	Input.parse_input_event(pad)
	await _ticks(3)
	_check(_dances.row.visible, "the pad opens the row")
	Input.action_press("move_right")
	await _ticks(3)
	Input.action_release("move_right")
	_check(not _dances.row.visible and Game.dance == "", "a step closes it")
	await _ticks(40)
	key = key.duplicate()
	key.pressed = true
	_p._model.moves.rest = 0.0
	Input.parse_input_event(key)
	await _ticks(2)
	_check(Game.dance == "", "no key before the player stands still")


func _village() -> void:
	print("[village]")
	Game.save.levels = {"meadow": {"best_time": 200.0, "best_friends": 6, "medal": 1, "done": true, "stars": 1, "treasures": 0}}
	Game.in_hub = true
	Game.skip_title = true
	var main: Node3D = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _ticks(20)
	var folk: Node3D = main.get_node("Level").villagers
	var danced := [0]
	Game.villagers_danced.connect(func() -> void: danced[0] += 1)
	Game.player.set_physics_process(false)
	Game.player.global_position = Vector3(0, 0, 90)
	Game.set_dance("wave")
	await _ticks(90)
	_check(danced[0] == 0, "nobody joins from far away")
	Game.set_dance("")
	Game.player.global_position = folk._folk[1].pos + Vector3(0, 0.1, 1.6)
	await _ticks(60)
	var quiet: int = folk._paws.visible_instance_count
	var before: float = folk._folk[1].yaw
	Game.set_dance("wave")
	await _ticks(100)
	_check(folk._paws.visible_instance_count >= maxi(2, quiet), "villagers near raise both paws: %d paws, %d before (yaw %.2f)" % [folk._paws.visible_instance_count, quiet, before])
	_check(danced[0] == 1, "told once")
	Game.set_dance("")
	await _ticks(60)
	_check(folk._paws.visible_instance_count <= folk._folk.size(), "then they only wave")
	main.queue_free()
	await _ticks(3)


# --- Pictures ---

## The button and the row in the running game, and villagers who dance along.
func _on_screen(place: String) -> void:
	Game.save.levels = {"meadow": {"best_time": 200.0, "best_friends": 6, "medal": 1, "done": true, "stars": 1, "treasures": 0}}
	Game.save.level = "meadow"
	Game.in_hub = place == "hub"
	Game.skip_title = true
	for language: String in ["tr", "en"]:
		Game.save.language = language
		Game.apply_language()
		for screen: Vector2i in [Vector2i(844, 390), Vector2i(1024, 768)]:
			get_window().size = screen
			var main: Node3D = load("res://main.tscn").instantiate()
			main.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(main)
			await get_tree().create_timer(4.0).timeout
			if Game.in_hub:
				Game.player.global_position = main.get_node("Level").villagers._folk[1].pos + Vector3(1.3, 0.1, 1.6)
				Game.player.reset_physics_interpolation()
				await get_tree().create_timer(3.0).timeout
			var dances: CanvasLayer = main.get_node("DanceHud")
			_check(dances.button.visible, "%s: the button is there" % place)
			var ending := "%s_%dx%d_%s.png" % [place, screen.x, screen.y, language]
			dances.toggle()
			await get_tree().create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(FOLDER + "row_" + ending)
			dances.pick(0)
			await get_tree().create_timer(1.3).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(FOLDER + "dancing_" + ending)
			main.queue_free()
			await _ticks(3)
			Game.reset_run()


## Rows: the dances. Columns: moments from start to end.
func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("9fc6ea")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.7
	add_child(world)
	get_child(0).position.z = 60.0
	_p = _spawn(Vector3(0, 0, 60))
	get_window().size = Vector2i(1200, 1000)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	for one in Game.CHARACTERS:
		for k in Dances.LIST.size():
			var entry := Dances.LIST[k]
			_block(Vector3(0, -0.05 - 1.95 * k, -30), Vector3(14, 0.1, 3))
			_drop.append(get_child(-1))
			for i in 7:
				var model := PlayerModel.build(one.id, "", "")
				add_child(model)
				_drop.append(model)
				model.position = Vector3(-5.4 + 1.8 * i, -1.95 * k, -30)
				model.rotation.y = PI * 0.92
				var moves := DancePose.new(model, _p)
				moves._wear_mood(entry.mood)
				var t: float = minf(entry.seconds, 4.2) * (i + 0.6) / 7.6
				moves._put(DancePose.pose(entry.id, t, entry.seconds, false), 1.0)
		_camera.position = Vector3(0, -2.0, -10)
		_camera.rotation_degrees = Vector3(-9, 0, 0)
		_camera.size = 12.2
		_camera.position.y = -4.0 + 20.0 * tan(deg_to_rad(9))
		await _ticks(4)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(FOLDER + "dance_%s.png" % one.id)
		for node in _drop:
			node.queue_free()
		_drop.clear()
		await _ticks(2)
	get_window().size = Vector2i(844, 390)
