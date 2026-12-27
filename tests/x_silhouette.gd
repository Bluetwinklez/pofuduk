extends Node3D
## The player's silhouette behind scenery (scripts/silhouette.gd). Headless: how it is built and
## when it is on. With a window also what is seen, by comparing pictures with and without it:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/x_silhouette.tscn [-- C:/some/folder]

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const Silhouette := preload("res://scripts/silhouette.gd")
const Parts := preload("res://scripts/level_parts.gd")
const CoinField := preload("res://scripts/things/coin_field.gd")
const EnemyScript := preload("res://scripts/things/enemy.gd")

var _fails := 0
var _folder := ""
var _player: CharacterBody3D
var _camera: Camera3D
var _look: MultiMeshInstance3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 else ""
	if _folder != "":
		DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "face": "", "neck": "", "back": "", "character": "chick"}, true)
	Game.apply_settings()
	_test_models()
	await _test_player()
	if DisplayServer.get_name() != "headless":
		await _test_pictures()
	else:
		print("     pictures NOT tested (needs a window)")
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT silhouette: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


## Every animal with every hat and wear fits into the list of parts.
func _test_models() -> void:
	var most := 0
	var ok := true
	for character in Game.CHARACTERS:
		for hat in Game.HATS:
			for acc in Game.ACCS:
				var model: Node3D = PlayerModel.build(character.id, hat.id, acc.id)
				var own := model.get_node_or_null(Silhouette.NODE_NAME)
				var wanted := 0
				for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
					if node.mesh and not node.name in Silhouette.LEFT_OUT:
						wanted += 1
				if own == null or own._nodes.size() != wanted:
					ok = false
				most = maxi(most, wanted)
				model.free()
	_check(ok and most <= Silhouette.MAX_PARTS, "all animals, hats and wear have it, at most %d parts" % most)


func _test_player() -> void:
	_player = PlayerScript.new()
	add_child(_player)
	_player.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	_find()
	_check(_look != null and _look.visible, "the player has it")
	_check(_look.multimesh.mesh.get_surface_count() == 1 and _look.multimesh.instance_count == 1, "one mesh, one draw call")
	var head := _look.get_parent().get_node("Head") as Node3D
	head.rotation.x = 0.4
	await get_tree().process_frame
	await get_tree().process_frame
	var i: int = _look._nodes.find(head)
	_check(_look.part_matrices()[i].is_equal_approx(head.transform), "it follows the parts")
	Game.save.quality = 0
	Game.apply_settings()
	_check(not _look.visible and not _look.is_processing(), "off on the lowest quality")
	Game.save.quality = 2
	Game.apply_settings()
	_check(_look.visible, "on again")
	Game.save.quality = 1
	Game.apply_settings()
	_player._start_flash()
	_check(_look.material_override == _look._material, "a hit does not paint it")
	_player._end_flash()
	_player.get_node("Visual").hide()
	_check(not _look.is_visible_in_tree(), "gone while the player blinks")
	_player.get_node("Visual").show()


func _find() -> void:
	_look = _player.find_children(Silhouette.NODE_NAME, "MultiMeshInstance3D", true, false)[-1]


## The picture now, with everything standing still.
func _shot(picture := "") -> Image:
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if picture != "" and _folder != "":
		image.save_png("%s/%s.png" % [_folder, picture])
	return image


## Number of pixels the silhouette changes, and the greatest number of different colours among them.
func _painted(picture := "") -> Dictionary:
	_look.hide()
	var without := await _shot()
	_look.show()
	var with := await _shot(picture)
	var count := 0
	var colors := {}
	for y in with.get_height():
		for x in with.get_width():
			var a := without.get_pixel(x, y)
			var b := with.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.03:
				count += 1
				colors[b.to_rgba32()] = colors.get(b.to_rgba32(), 0) + 1
	var most := 0
	for key: int in colors:
		most = maxi(most, colors[key])
	return {"count": count, "same": most / maxf(count, 1.0)}


func _wall(at: Vector3, size: Vector3) -> MeshInstance3D:
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.8, 0.45)
	box.material = mat
	wall.mesh = box
	wall.position = at
	add_child(wall)
	return wall


func _test_pictures() -> void:
	_camera = Camera3D.new()
	_camera.fov = 55
	add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	add_child(sun)
	_camera.global_position = Vector3(0, 2.4, 6)
	_camera.look_at(Vector3(0, 0.1, 0))
	_wall(Vector3(0, -0.6, 0), Vector3(20, 0.1, 20))
	_player.global_position = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	# Shader time stands still too: no wind, no spinning coin between two pictures.
	Engine.time_scale = 0.0
	# Nothing in front: not one pixel, whatever the animal wears.
	var worst := 0
	var who := ""
	var looks: Array = []
	for character in Game.CHARACTERS:
		looks.append([character.id, "", ""])
	for hat in Game.HATS:
		looks.append(["cat", hat.id, ""])
	for acc in Game.ACCS:
		looks.append(["rabbit", "", acc.id])
		looks.append(["penguin", "tophat", acc.id])
	for look: Array in looks:
		await _wear(look)
		for turn: float in [0.0, PI * 0.5, PI, 4.0]:
			_player.rotation.y = turn
			var got := await _painted()
			if got.count > worst:
				worst = got.count
				who = "%s %.1f" % [look, turn]
	_check(worst == 0, "nothing is painted in the open (%d pixels, %s)" % [worst, who])
	await _wear(["fox", "", ""])
	_player.rotation.y = 0.0
	var wall := _wall(Vector3(0, 0.8, 2.5), Vector3(4, 5, 0.3))
	var whole := await _painted("behind_a_wall")
	_check(whole.count > 800, "seen behind a wall (%d pixels)" % whole.count)
	_check(whole.same > 0.6, "in one colour (%.0f %% of them exactly the same)" % (whole.same * 100.0))
	# Half of it.
	wall.position.x = 2.0
	var half := await _painted("half")
	_check(half.count > whole.count * 0.2 and half.count < whole.count * 0.8, "only the hidden half behind an edge (%d)" % half.count)
	wall.free()
	# Only the feet.
	wall = _wall(Vector3(0, -0.25, 1.6), Vector3(4, 0.62, 0.05))
	var feet := await _painted("feet")
	_check(feet.count < whole.count * 0.06, "nothing for covered feet (%d)" % feet.count)
	wall.free()
	# Tufts of grass all around.
	var tuft := Parts.model("grass_tuft")
	var grass: Array[Node] = []
	for i in 60:
		var blade := MeshInstance3D.new()
		blade.mesh = tuft
		blade.position = Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (0.45 + i * 0.035) + Vector3.DOWN * 0.55
		blade.scale = Vector3.ONE * 1.2
		add_child(blade)
		grass.append(blade)
	var tufts := await _painted("grass")
	_check(tufts.count < whole.count * 0.06, "nothing in grass (%d)" % tufts.count)
	for blade in grass:
		blade.free()
	# A coin and a beetle in front.
	var coin := MeshInstance3D.new()
	coin.mesh = CoinField.coin_mesh()
	coin.position = Vector3(0, 0.5, 1.6)
	add_child(coin)
	var coins := await _painted("coin")
	_check(coins.count == 0, "nothing on a coin (%d)" % coins.count)
	coin.free()
	var beetle := MeshInstance3D.new()
	beetle.mesh = EnemyScript.beetle_mesh(false)
	beetle.position = Vector3(0.2, 0.2, 1.8)
	add_child(beetle)
	var beetles := await _painted("beetle")
	_check(beetles.count == 0, "nothing on a beetle (%d)" % beetles.count)
	beetle.free()
	Engine.time_scale = 1.0


func _wear(look: Array) -> void:
	Game.save.hat = look[1]
	for slot: String in Game.BODY_WEAR_ORDER:
		Game.save[slot] = look[2] if Game.wear_slot(look[2]) == slot else ""
	_player._rebuild_model(look[0])
	await get_tree().process_frame
	_find()
	_look._follow_parts()
