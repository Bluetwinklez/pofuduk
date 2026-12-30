extends Node
## Pictures for the App Store, drawn off screen at the exact size (a window cannot be larger than the desktop):
## bash tools_g.sh --rendering-driver opengl3_angle --quit-after 900000 res://tests/x_store.tscn -- store/ios/screens/iphone_6_9 2868x1320
## bash tools_g.sh --rendering-driver opengl3_angle --quit-after 900000 res://tests/x_store.tscn -- store/ios/screens/ipad_13 2752x2064
## Add 1 to 8 for one picture only.
## With "scout" and a level id at the end: many spots of that level, to pick from.

const LAND := ["meadow", "palm", "lantern", "snow", "forest", "desert"]
## Per level: index in main_path, step ahead to look at, camera lift, animal, hat, accessory.
const SPOTS := {
	"meadow": [2, 2, 60.0, "chick", "straw", "bandana"],
	"snow": [0, 2, 60.0, "penguin", "pompom", "scarf"],
	"forest": [0, 2, 60.0, "frog", "mushroom", "backpack"],
	"desert": [21, 2, 60.0, "fox", "explorer", "glasses"],
	"palm": [0, 2, 0.0, "crocodile", "straw", "glasses"],
	"cave": [8, 2, 0.0, "raccoon", "explorer", "scarf"],
	"sky": [14, 2, 30.0, "cat", "propeller", "wings"],
	"lantern": [76, 2, 30.0, "cat", "flowers", "scarf"],
}

var _folder := ""
var _hud: CanvasLayer
var _main: Node
var _view: SubViewport


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	var done := {"best_time": 95.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	Game.save.merge({"quality": 2, "hat": "", "hats": ["cap", "straw", "flowers"], "face": "", "neck": "", "back": "", "accs": ["bandana"],
			"character": "chick", "level": "meadow", "bank": 248, "hub_coins": 0, "muted": true, "language": "en"}, true)
	Game.apply_language()
	Game.save.levels = {"meadow": done.duplicate(), "snow": done.duplicate(), "forest": done.duplicate(), "desert": done.duplicate(),
			"palm": done.duplicate(), "cave": done.duplicate(), "lantern": done.duplicate()}
	# The room an iPhone keeps free at the sides, so the pictures show the buttons where they will be.
	var wanted := args[1].split("x")
	var size := Vector2(wanted[0].to_int(), wanted[1].to_int())
	_view = SubViewport.new()
	_view.size = size
	# Same room for menus as in a real window of this size (stretch mode of the project).
	_view.size_2d_override = Vector2i(size / minf(size.x / 1280.0, size.y / 720.0))
	_view.size_2d_override_stretch = true
	# Only drawn for the pictures: at this size every frame is slow here.
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.msaa_3d = Viewport.MSAA_4X
	_view.canvas_item_default_texture_filter = get_viewport().canvas_item_default_texture_filter
	_view.audio_listener_enable_3d = true
	add_child(_view)
	get_tree().root.disable_3d = true
	if size.x > size.y * 1.9:
		Native.safe_area_source = func() -> Array:
			return [Rect2(size.x * 0.065, 0.0, size.x * 0.87, size.y * 0.952), size]
	if args.size() > 2 and args[2] == "scout":
		await _scout(args[3])
	else:
		await _pictures()
	_main.free()
	Native.safe_area_source = Callable()
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	Game.apply_language()
	print("RESULT x_store: ok, pictures %s" % _view.size)
	get_tree().quit()


## One picture per run when its number is given: several levels after each other at this size are too much here.
func _pictures() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[2].to_int() if args.size() > 2 else 0
	if only in [0, 1]:
		await _start("meadow", false)
		await _shot("1_title")
	for i in LAND.size():
		if only not in [0, i + 2]:
			continue
		var level: String = LAND[i]
		var spot: Array = SPOTS[level]
		Game.save.merge({"character": spot[3], "hat": spot[4]}, true)
		for slot: String in Game.BODY_WEAR_ORDER:
			Game.save[slot] = spot[5] if Game.wear_slot(spot[5]) == slot else ""
		await _start(level, true)
		await _play(spot[0], spot[1], spot[2], 24 + 31 * i, mini(i + 1, 4))
		await _shot("%d_%s" % [i + 2, level])
	if only not in [0, 8]:
		return
	Game.save.merge({"character": "rabbit", "hat": "flowers", "face": "", "neck": "", "back": ""}, true)
	await _start("meadow", false)
	_hud._open_overlay("shop")
	_hud.wardrobe.cell_for("straw").grab_focus()
	await _wait(1.0)
	await _shot("8_shop")


func _scout(level: String) -> void:
	var spot: Array = SPOTS[level]
	Game.save.merge({"character": spot[3], "hat": spot[4]}, true)
	for slot: String in Game.BODY_WEAR_ORDER:
		Game.save[slot] = spot[5] if Game.wear_slot(spot[5]) == slot else ""
	await _start(level, true)
	var count: int = _path().size()
	for at in range(0, count - 1, maxi(count / 16, 1)):
		await _play(at, 2, spot[2], 0, 0)
		await _shot("%s_%02d" % [level, at])


func _path() -> Array:
	return load(Game.level_entry().script).main_path()


func _play(at: int, ahead: int, lift: float, coins: int, friends: int) -> void:
	var path := _path()
	var here: Vector3 = path[at][0]
	var look: Vector3 = path[mini(at + ahead, path.size() - 1)][0] - here
	look.y = 0.0
	Game.respawn_requested.emit(Transform3D(Basis.looking_at(look.normalized()), here + Vector3.UP * 0.1))
	Game.look_input.emit(Vector2(0, lift))
	Game.hearts = Game.max_hearts
	Game.hearts_changed.emit(Game.hearts, Game.max_hearts)
	Game.add_coins(coins)
	Game.friends_rescued = friends
	Game.friends_changed.emit(friends, Game.friends_total)
	_hud._toast_queue.clear()
	_hud.toast_panel.visible = false
	Game.time = 40.0
	await _wait(1.4)


func _start(level: String, playing: bool) -> void:
	if _main:
		_main.free()
	Game.save.level = level
	Game.in_hub = false
	Game.skip_title = playing
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	_view.add_child(_main)
	_hud = _main.get_node("Hud")
	Game.toast.disconnect(_hud._on_toast)  # no passing notes over the scene
	for part in _main.get_children():
		if part.name == "Perf":
			part.sample = false  # this machine is slow, the pictures keep full quality
	await _wait(1.5)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(picture: String) -> void:
	_tidy()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for k in 3:
		await RenderingServer.frame_post_draw
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png("%s/%s.png" % [_folder, picture])
	print("  picture %s %s" % [picture, image.get_size()])


## No goal card over the scene.
func _tidy() -> void:
	var card := _main.find_child("ChallengeHud", true, false)
	if card:
		card.panel.visible = false
