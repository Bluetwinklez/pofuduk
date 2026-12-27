extends Node3D
## Windowed contact sheets. The attack cameras keep the gameplay field of view and distance.

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const AttackPose := preload("res://scripts/things/attack_pose.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const FOLDER := "res://build/shots"
const VIEW_SIZE := Vector2i(844, 390)
const ATTACK_TILE := Vector2i(200, 180)
const FACE_TILE := Vector2i(140, 115)
const ATTACK_EYES := [Vector3(0, 2.85, 5.85), Vector3(4.14, 2.85, -4.14)]

var _view: SubViewport
var _camera: Camera3D
var _player: CharacterBody3D
var _failures := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Attack sheets require a window.")
		get_tree().quit(1)
		return
	var folder := ProjectSettings.globalize_path(FOLDER)
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		push_error("Cannot create attack sheet folder: %s" % error_string(error))
		get_tree().quit(1)
		return
	var saved := Game.save.duplicate(true)
	Game.save.merge({"hat": "", "face": "", "neck": "", "back": "", "reduce_motion": false}, true)
	_make_stage()
	for animal in Game.CHARACTERS:
		await _attacks(animal.id, folder)
	await _faces(folder)
	Game.save = saved
	print("RESULT attack_shots: ", "ok" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(mini(_failures, 1))


func _make_stage() -> void:
	_view = SubViewport.new()
	_view.size = VIEW_SIZE
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var preview := TextureRect.new()
	preview.texture = _view.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_camera)
	_camera.make_current()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.67, 0.82, 0.92)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.83, 0.89, 0.99)
	env.environment.ambient_light_energy = 0.7
	_view.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, -27, 0)
	key.light_energy = 0.85
	_view.add_child(key)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(26, 26)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.47, 0.64, 0.51)
	plane.material = mat
	ground.mesh = plane
	_view.add_child(ground)

	_player = PlayerScript.new()
	_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_player)
	_player.set_physics_process(false)
	_player._shadow.hide()


func _dress(id: String) -> void:
	Game.save["character"] = id
	_player._rebuild_model(id)
	_player._model.set_process(false)
	_player._model.set_physics_process(false)
	_player._model.set_mood(&"")


func _attacks(id: String, folder: String) -> void:
	_dress(id)
	var sheet := Image.create(4 * ATTACK_TILE.x, Game.CHARACTERS.size() * ATTACK_TILE.y, false, Image.FORMAT_RGB8)
	_camera.fov = CameraRig.FOV
	for angle in ATTACK_EYES.size():
		_camera.position = ATTACK_EYES[angle]
		_camera.look_at(Vector3(0, 0.78, 0))
		for hit in range(1, 4):
			var keys: Vector3 = AttackPose.KEYS[hit - 1]
			var moments := [keys.x, keys.y, keys.z, 0.96]
			_player.attack_hit = hit
			_player._model.set_mood(&"effort" if hit == 3 else &"")
			for moment in moments.size():
				var time: float = moments[moment] * PlayerScript.ATTACK_LENGTHS[hit - 1]
				_player._move_time = time
				var progress := (time - PlayerScript.SLAM_LIFT_AT) / PlayerScript.SLAM_HOP_TIME
				_player.position.y = AttackPose.hop_height(progress) if hit == 3 else 0.0
				_player._visual.transform = Transform3D.IDENTITY
				_player._animate_attack_pose()
				await _tile(sheet, ATTACK_TILE, Vector2i(moment, angle * 3 + hit - 1))
	_save(sheet, folder.path_join("attack_%s.png" % id))


func _faces(folder: String) -> void:
	var names: Array[StringName] = [&""]
	names.append_array(PlayerModel.LOOKS)
	var sheet := Image.create(names.size() * FACE_TILE.x, Game.CHARACTERS.size() * FACE_TILE.y, false, Image.FORMAT_RGB8)
	_camera.fov = 43.0
	_player._visual.transform = Transform3D.IDENTITY
	_player.position = Vector3.ZERO
	_player._spin.rotation = Vector3.ZERO
	for row in Game.CHARACTERS.size():
		var id: String = Game.CHARACTERS[row].id
		_dress(id)
		var face: Dictionary = PlayerModel.FACES[id]
		var target := Vector3(0, face.at.y, face.at.z)
		_camera.position = target + Vector3(0.08, 0.08, -2.7)
		_camera.look_at(target)
		for col in names.size():
			_player._model.set_mood(names[col])
			await _tile(sheet, FACE_TILE, Vector2i(col, row))
	_save(sheet, folder.path_join("attack_faces.png"))


func _tile(sheet: Image, size: Vector2i, grid: Vector2i) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := _view.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	var start := (VIEW_SIZE - size) / 2
	sheet.blit_rect(frame, Rect2i(start, size), grid * size)


func _save(sheet: Image, path: String) -> void:
	var error := sheet.save_png(path)
	if error == OK:
		print("ok   ", path.get_file())
	else:
		_failures += 1
		push_error("Cannot save %s: %s" % [path.get_file(), error_string(error)])
