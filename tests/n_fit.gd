extends Node
## Do hats and wearables fit every animal?
## Headless: every animal x hat x wearable builds, nothing leaks, hats stay above the eyes.
##   bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/n_fit.tscn
## With a window it also saves contact sheets per animal to build/shots/fit/ (look at them by eye):
##   bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/n_fit.tscn
## Add "-- chick,frog" to draw only some animals.

const PlayerModel := preload("res://scripts/player_model.gd")
const FOLDER := "res://build/shots/fit"
const CELL := Vector2(1.3, 1.75)
const COLS := 6
const CELL_PIXELS := 230

var _failed := 0
var _view := SubViewport.new()
var _camera := Camera3D.new()


func _ready() -> void:
	_check_all()
	if DisplayServer.get_name() != "headless":
		await _sheets()
	else:
		_view.free()
		_camera.free()
	print("ALL OK" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(0 if _failed == 0 else 1)


func _ids(list: Array) -> Array:
	return list.map(func(entry: Dictionary) -> String: return entry.id)


func _check_all() -> void:
	# Fill the caches first, then nothing may stay behind.
	for animal: String in _ids(Game.CHARACTERS):
		for hat: String in _ids(Game.HATS):
			PlayerModel.build(animal, hat).free()
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var built := 0
	for animal: String in _ids(Game.CHARACTERS):
		for hat: String in _ids(Game.HATS):
			for acc: String in _ids(Game.ACCS):
				var model: Node3D = PlayerModel.build(animal, hat, acc)
				add_child(model)
				_check_one(model, animal, hat, acc)
				model.free()
				built += 1
	_expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, "no nodes left behind")
	_expect(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans, "no orphan nodes")
	print("built %d combinations" % built)
	# A fit works on a copy: afterwards the bare animal is as it was.
	for animal: String in _ids(Game.CHARACTERS):
		var bare: Node3D = PlayerModel.build(animal)
		for entry: Dictionary in PlayerModel._cache[animal]:
			var node := bare.get_node(String(entry.name)) as MeshInstance3D
			_expect(node.mesh == entry.mesh and node.position == entry.pivot and node.visible,
				"%s: %s unchanged without clothes" % [animal, entry.name])
		bare.free()


func _check_one(model: Node3D, animal: String, hat: String, acc: String) -> void:
	var label := "%s + %s + %s" % [animal, hat, acc]
	for part: String in ["Body", "Head", "Tail", "FootL", "FootR", "Head/Lids"]:
		_expect(model.get_node_or_null(part) is MeshInstance3D, label + ": " + part)
	var hat_node := model.get_node_or_null("Head/Hat") as MeshInstance3D
	_expect((hat_node != null) == (hat != ""), label + ": hat")
	if hat_node:
		var box := hat_node.global_transform * hat_node.get_aabb()
		# Headphones hang down beside the face: there only the bow has to be over the eyes.
		var low := box.end.y - 0.12 if hat == "headphones" else box.position.y
		var eyes: float = PlayerModel.FACES[animal].at.y
		_expect(low >= eyes, "%s: hat down to %.3f, eyes at %.3f" % [label, low, eyes])
	var tail := model.get_node("Tail") as MeshInstance3D
	if tail.visible:
		var low := (tail.global_transform * tail.get_aabb()).position.y
		_expect(low >= -0.01, "%s: tail down to %.3f, below the ground" % [label, low])
	if acc != "":
		_expect(PlayerModel.WEAR_SPOTS.has(animal), label + ": wear spot")
		var on := "Head/Acc" if acc == "glasses" else "Body/Acc"
		_expect(model.get_node_or_null(on) is MeshInstance3D, label + ": " + on)


func _sheets() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	_build_stage()
	var animals := _ids(Game.CHARACTERS)
	if not OS.get_cmdline_user_args().is_empty():
		animals = Array(OS.get_cmdline_user_args()[0].split(","))
	var hats := _ids(Game.HATS).slice(1)
	var wear := _ids(Game.ACCS).slice(1)
	for animal: String in animals:
		for side: Array in [["front", PI], ["side", PI * 0.5]]:
			var cells := hats.map(func(hat: String) -> Array: return [hat, "", side[1]])
			await _sheet("%s_hats_%s" % [animal, side[0]], animal, cells)
		var worn := []
		for turn: float in [PI * 0.93, PI * 0.5, 0.12]:
			for acc: String in wear:
				worn.append(["", acc, turn])
		await _sheet("%s_wear" % animal, animal, worn)


## One animal in a grid; a cell is [hat, wearable, turn].
func _sheet(title: String, animal: String, cells: Array) -> void:
	var rows := ceili(cells.size() / float(COLS))
	var all := Node3D.new()
	_view.add_child(all)
	for i in cells.size():
		var model: Node3D = PlayerModel.build(animal, cells[i][0], cells[i][1])
		model.position = Vector3((i % COLS - (COLS - 1) * 0.5) * CELL.x, (rows - 1 - i / COLS) * CELL.y, 0)
		model.rotation.y = cells[i][2]
		all.add_child(model)
	_view.size = Vector2i(COLS * CELL_PIXELS, int(rows * CELL_PIXELS * CELL.y / CELL.x))
	_camera.size = rows * CELL.y
	var middle := Vector3(0, rows * CELL.y * 0.5 - 0.08, 0)
	_camera.position = middle + Vector3(0, sin(0.2), cos(0.2)) * 20.0
	_camera.look_at(middle)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := _view.get_texture().get_image().save_png(FOLDER.path_join(title + ".png"))
	print("%s: %s" % [title, "saved" if error == OK else "NOT SAVED"])
	all.free()


func _build_stage() -> void:
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	_view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.60, 0.80, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.environment.ambient_light_energy = 0.5
	_view.add_child(env)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		if _failed <= 40:
			print("FAIL ", what)
