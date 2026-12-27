extends Node
## The propeller hat: its blades turn (slowly standing, fast running, faster in the air, only slowly
## with reduced motion), stay on the hat and go with it, and every built animal has the hat whole.
##   bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/y_propeller.tscn
## With a window it also saves close pictures of the turning propeller to build/shots/kerb_prop/:
##   bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/y_propeller.tscn

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const FOLDER := "res://build/shots/kerb_prop/"

var _fails := 0
var _p: CharacterBody3D


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + what)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "reduce_motion": false, "character": "cat", "hat": "propeller", "hats": ["cap", "propeller"], "face": "", "neck": "", "back": ""}, true)
	Game.reset_run()
	Game.kill_y = -50.0
	var ground := StaticBody3D.new()
	ground.collision_layer = Game.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(400, 1, 400)
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	_p = PlayerScript.new()
	add_child(_p)
	Game.start_level()
	await _ticks(60)
	_built()
	await _turning()
	await _changing()
	if DisplayServer.get_name() != "headless":
		await _pictures()
	Game.reset_run()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT y_propeller: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _built() -> void:
	for animal: Dictionary in Game.CHARACTERS:
		var model: Node3D = PlayerModel.build(animal.id, "propeller")
		var hat := model.get_node_or_null("Head/Hat") as MeshInstance3D
		var blades := model.get_node_or_null("Head/Blades") as MeshInstance3D
		_check(hat != null and blades != null and blades.transform.is_equal_approx(hat.transform), "%s: blades in place on the hat" % animal.id)
		model.free()
	var other: Node3D = PlayerModel.build("cat", "cap")
	_check(other.get_node_or_null("Head/Blades") == null, "other hats have no blades")
	other.free()


## Radians a second over the next second, and whether the blades stayed on the hat.
func _rate() -> float:
	var total := 0.0
	var on_hat := true
	var last: float = _p._blade_angle
	for i in 30:
		await _ticks(1)
		total += fposmod(_p._blade_angle - last, TAU)
		last = _p._blade_angle
		var hat: Node3D = _p._model.get_node("Head/Hat")
		var blades: Node3D = _p._model.get_node("Head/Blades")
		on_hat = on_hat and blades.position.is_equal_approx(hat.position) and blades.basis.y.is_equal_approx(hat.basis.y)
	if not on_hat:
		_check(false, "blades leave the hat")
	return total * 2.0


func _turning() -> void:
	for calm in [false, true]:
		Game.set_setting("reduce_motion", calm)
		print("[reduce motion %s]" % ("on" if calm else "off"))
		await _ticks(60)
		var before: Basis = _p._model.get_node("Head/Blades").basis
		var idle := await _rate()
		_check(absf(idle - PlayerScript.BLADES_IDLE) < 0.1 and not before.is_equal_approx(_p._model.get_node("Head/Blades").basis), "standing: %.1f rad/s" % idle)
		Input.action_press("move_forward")
		await _ticks(40)
		var run := await _rate()
		_check(absf(run - (PlayerScript.BLADES_IDLE if calm else PlayerScript.BLADES_RUN)) < 0.5, "running: %.1f rad/s" % run)
		Input.action_press("jump")
		await _ticks(12)
		var air := 0.0
		var last: float = _p._blade_angle
		for i in 15:
			await _ticks(1)
			air += fposmod(_p._blade_angle - last, TAU) * 4.0
			last = _p._blade_angle
		_check(not _p._grounded, "in the air")
		_check(absf(air - PlayerScript.BLADES_IDLE) < 0.1 if calm else air > PlayerScript.BLADES_RUN + 2.0, "jumping: %.1f rad/s" % air)
		Input.action_release("jump")
		Input.action_release("move_forward")
		await _ticks(120)
		var after := await _rate()
		_check(absf(after - PlayerScript.BLADES_IDLE) < 0.1, "slow again after stopping: %.1f rad/s" % after)
	Game.set_setting("reduce_motion", false)


func _changing() -> void:
	for round in 3:
		for hat: String in ["cap", "propeller", ""]:
			Game.save.hat = hat
			_p._rebuild_model("cat")
			await _ticks(3)
			var found := _p.find_children("Blades*", "MeshInstance3D", true, false).size()
			if found != (1 if hat == "propeller" else 0) or (_p._blades != null) != (hat == "propeller"):
				_check(false, "hat '%s' round %d: %d blade nodes" % [hat, round, found])
	_check(true, "changed hats three times round")
	Game.save.hat = "propeller"
	_p._rebuild_model("cat")
	await _ticks(30)


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var view := SubViewport.new()
	view.size = Vector2i(600, 600)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	view.world_3d = get_viewport().find_world_3d()
	var camera := Camera3D.new()
	camera.fov = 30.0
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
	camera.global_position = _p.global_position + Vector3(1.3, 2.3, -2.6)
	camera.look_at(_p.global_position + Vector3.UP * 0.95)
	var strip := Image.create_empty(1800, 600, false, Image.FORMAT_RGBA8)
	for i in 3:
		await _ticks(31)
		await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(picture, Rect2i(0, 0, 600, 600), Vector2i(600 * i, 0))
	strip.save_png(FOLDER + "propeller_frames.png")
	# Draw calls of this view with and without the blades.
	var info := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	var rid := view.get_viewport_rid()
	var counts: Array[int] = []
	for shown in [true, false]:
		_p._blades.visible = shown
		await _ticks(5)
		await RenderingServer.frame_post_draw
		counts.append(RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, info)
				+ RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, info))
	_p._blades.visible = true
	_check(counts[0] - counts[1] == 1, "blades cost %d draw call (%d with, %d without)" % [counts[0] - counts[1], counts[0], counts[1]])
	view.free()
