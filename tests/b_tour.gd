extends Node3D
## Picture tour of a level with the cost of every view. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/b_tour.tscn -- <folder>
## "p*" are the ten spots tests/q_budget.gd measures, "a*" more spots of the path, "s*" the side
## areas and overviews of this level. Also writes contact sheets sheet0.png, sheet1.png...

const Budget := preload("res://tests/q_budget.gd")
const PlayerScript := preload("res://scripts/player.gd")
const SHEET_ROWS := 4

## Eye position, point it looks at.
const SIDE_VIEWS: Array[Array] = [
	[Vector3(70, 50, 30), Vector3(15, 5, -75)],
	[Vector3(-55, 32, -70), Vector3(5, 4, -80)],
	[Vector3(-14, 4, -24), Vector3(-4, -2.5, -35)],
	[Vector3(9, 6, -80), Vector3(9.5, 4, -99)],
	[Vector3(-6, 5, -80), Vector3(-20, 2, -88)],
	[Vector3(20, 11, -56), Vector3(7, 4, -78)],
	[Vector3(16, 20, -168), Vector3(17, 16, -183)],
	[Vector3(55, 38, -205), Vector3(37, 27, -182)],
	[Vector3(9.5, 4.6, -92), Vector3(9.5, 3.2, -99)],
	[Vector3(-22, 9, 14), Vector3(0, 1, -4)],
]

var _camera: Camera3D
var _player: CharacterBody3D
var _folder := ""
var _shots: Array[Image] = []


func level_id() -> String:
	return "meadow"


func side_views() -> Array[Array]:
	return SIDE_VIEWS


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	Game.save.level = level_id()
	Game.save.quality = 1
	Game.save.hat = ""
	Game.save.character = "chick"
	Game.save.levels = {}
	Game.in_hub = false
	Game.reset_run()
	var script: Script = load(Game.level_entry().script)
	var level: Node3D = script.new()
	add_child(level)
	Game.apply_settings()
	# The hook of the Look module, when it is there.
	if ResourceLoader.exists("res://scripts/look.gd"):
		var look: Script = load("res://scripts/look.gd")
		for method in look.get_script_method_list():
			if method.name == "apply":
				look.call("apply", level)
	var budget: Node = Budget.new()
	print("whole level: ", budget._count(level))
	_player = PlayerScript.new()
	_player.transform = Game.checkpoint
	add_child(_player)
	_player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	var path: Array = script.main_path()
	var worst := Vector2i.ZERO
	var spots: Array[Array] = budget._along(path)
	for i in spots.size():
		var found := await _follow("p%d" % i, spots[i][0], spots[i][1])
		worst = Vector2i(maxi(worst.x, found.x), maxi(worst.y, found.y))
	print("worst path view: %d triangles, %d draw calls" % [worst.x, worst.y])
	var step := path.size() / 11.0
	for i in 11:
		var at := int((i + 0.5) * step)
		var here: Vector3 = path[at][0]
		var to: Vector3 = path[mini(at + 2, path.size() - 1)][0] - here
		to.y = 0
		await _follow("a%d" % i, here, to.normalized() if to.length() > 0.1 else Vector3.FORWARD)
	_player.visible = false
	var views := side_views()
	for i in views.size():
		await _shoot("s%d" % i, views[i][0], views[i][1])
	_write_sheets()
	budget.free()
	Game.save = saved
	Game._save()
	print("RESULT tour: %d pictures in %s" % [_shots.size(), _folder])
	get_tree().quit()


func _follow(picture: String, pos: Vector3, look: Vector3) -> Vector2i:
	_player.global_position = pos
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.reset_physics_interpolation()
	var eye := pos + Vector3.UP * 3.2 - look * 6.0
	return await _shoot(picture, eye, eye + look + Vector3.DOWN * 0.3)


func _shoot(picture: String, eye: Vector3, target: Vector3) -> Vector2i:
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.reset_physics_interpolation()
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var found := Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_folder, picture])
	image.convert(Image.FORMAT_RGB8)
	_shots.append(image)
	print("  %s from %s: %d triangles, %d draw calls" % [picture, eye.snapped(Vector3.ONE * 0.1), found.x, found.y])
	return found


## Two pictures side by side, four rows per sheet.
func _write_sheets() -> void:
	var size := _shots[0].get_size()
	var per_sheet := SHEET_ROWS * 2
	for first in range(0, _shots.size(), per_sheet):
		var sheet := Image.create(size.x * 2, size.y * SHEET_ROWS, false, Image.FORMAT_RGB8)
		for i in mini(per_sheet, _shots.size() - first):
			sheet.blit_rect(_shots[first + i], Rect2i(Vector2i.ZERO, size), Vector2i((i % 2) * size.x, (i / 2) * size.y))
		sheet.save_png("%s/sheet%d.png" % [_folder, first / per_sheet])
