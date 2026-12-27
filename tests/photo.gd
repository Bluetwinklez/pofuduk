extends Node3D
## The photo mode (scripts/ui/photo_view.gd): the world stands still and is the same afterwards, the
## camera never goes through a wall or the ground, a picture is kept without the controls, only the
## last twelve stay, and deleting asks first.
## With a window it saves pictures of every level, every look and the pages to build/shots/photo/:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/photo.tscn

const Store := preload("res://scripts/photo_store.gd")
const Looks := preload("res://scripts/ui/photo_looks.gd")
const PhotoView := preload("res://scripts/ui/photo_view.gd")
const Album := preload("res://scripts/album.gd")
const Dances := preload("res://scripts/things/dance_list.gd")
const FOLDER := "res://build/shots/photo/"

var _fails := 0
var _main: Node3D
var _hud: CanvasLayer
var _view: PhotoView


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	# The test save is shared: what an earlier test left in it (won dances) must not count here.
	Game.save = Game._fresh.duplicate(true)
	Game.save.merge({"quality": 1, "reduce_motion": false, "hat": "cap", "face": "glasses", "neck": "bowtie", "back": "cape", "hats": ["cap"], "accs": ["glasses", "bowtie", "cape"], "character": "fox", "language": "tr", "levels": {}, "muted": true, "level": "meadow"}, true)
	Game.save.coats = {"fox": true}
	Game.apply_settings()
	_clear()
	if DisplayServer.get_name() == "headless":
		_store()
		for place: String in ["meadow", "sky", "hub"]:
			await _open(place)
			await _stands_still(place)
			await _camera_stays(place)
			await _close()
		await _open("meadow")
		await _taking()
		await _close()
		await _refusals()
		print("     pictures NOT tested (needs a window)")
	else:
		await _pictures()
	_clear()
	DirAccess.remove_absolute(Store.folder)
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT photo: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _clear() -> void:
	for number in Store.list():
		Store.forget(number)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _open(place: String) -> void:
	Game.in_hub = place == "hub"
	Game.skip_title = true
	if place != "hub":
		Game.save.level = place
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	_view = _hud.photo_view
	await _ticks(150)


func _close() -> void:
	get_tree().paused = false
	_main.queue_free()
	await _ticks(3)
	Game.reset_run()


func _tap(button: Control) -> void:
	_check(button.is_visible_in_tree(), "%s is there" % (button.text if button is Button and button.text != "" else String(button.name)))
	var at := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = get_viewport().get_final_transform() * at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
		await _ticks(2)


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = pressed
	touch.position = at
	get_viewport().push_input(touch, true)


func _drag(index: int, at: Vector2, by: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = at
	drag.relative = by
	get_viewport().push_input(drag, true)


# --- The files ---

func _store() -> void:
	print("[files]")
	_check(Store.folder == "user://photos_test/", "the test has its own folder")
	for i in 14:
		var image := Image.create(640, 400, false, Image.FORMAT_RGBA8)
		image.fill(Color.from_hsv(i / 14.0, 0.7, 0.9))
		var number := Store.keep(image)
		if i in [0, 13]:
			_check(number == i + 1, "picture %d kept" % number)
	var all := Store.list()
	_check(all.size() == 12 and all[0] == 14 and all[-1] == 3, "the last twelve stay: %s" % [all])
	_check(DirAccess.get_files_at(Store.folder).size() == 24, "and a small copy of each: %d files" % DirAccess.get_files_at(Store.folder).size())
	var small := Store.thumb(14)
	_check(small != null and small.get_size() == Store.THUMB, "small copy %s" % (small.get_size() if small else Vector2i.ZERO))
	var big := Image.create(2532, 1170, false, Image.FORMAT_RGB8)
	var number := Store.keep(big)
	var back := Store.picture(number)
	_check(back.get_width() == Store.LONG_SIDE and absf(back.get_height() - 739) <= 1, "a large one is made smaller: %s" % back.get_size())
	var tall := Image.create(390, 844, false, Image.FORMAT_RGB8)
	_check(Store.thumb(Store.keep(tall)).get_size() == Store.THUMB, "an upright one too")
	DirAccess.remove_absolute(Store.thumb_path_of(number))
	_check(Store.thumb(number) != null and FileAccess.file_exists(Store.thumb_path_of(number)), "a lost small copy is made again")
	for bad: PackedByteArray in [PackedByteArray(), "no picture".to_utf8_buffer()]:
		var file := FileAccess.open(Store.path_of(number), FileAccess.WRITE)
		file.store_buffer(bad)
		file.close()
		_check(Store.picture(number) == null, "a damaged file of %d bytes is no picture" % bad.size())
	var strange := FileAccess.open(Store.folder + "photo_x.jpg", FileAccess.WRITE)
	strange.store_string("x")
	strange.close()
	_check(Store.list().size() == 12, "a strange file is left out")
	DirAccess.remove_absolute(Store.folder + "photo_x.jpg")
	_check(Store.keep(null) == 0 and Store.keep(Image.new()) == 0, "no picture, no file")
	var code := Store.share_code("abc".to_utf8_buffer(), "pofuduk_1.png")
	_check(code.contains("'YWJj','pofuduk_1.png'") and code.count("(") == code.count(")") and code.count("{") == code.count("}"), "code for the share sheet")
	_check(not Store.can_share() and not Store.where_text().contains("Paylaş"), "no share button where nothing can be shared")
	_clear()
	_check(DirAccess.get_files_at(Store.folder).is_empty(), "all deleted %s" % [DirAccess.get_files_at(Store.folder)])


# --- The world ---

## Everything that has a place, its visibility, and what the run counts.
func _world() -> Dictionary:
	var all := {}
	for node: Node in _main.find_children("*", "Node3D", true, false):
		if node.name != &"PhotoCamera" and not node is AudioStreamPlayer3D and node.name != &"PreviewLight":
			all[node.get_path()] = [node.transform, node.visible]
	for node: Node in _main.find_children("*", "CanvasLayer", true, false):
		all[node.get_path()] = [Transform3D.IDENTITY, node.visible]
	all["run"] = [Transform3D.IDENTITY, [Game.time, Game.coins, Game.hearts, Game.state, Game.player.velocity, Game.player.move, Game.save.duplicate(true)]]
	return all


static func _changed(one: Dictionary, other: Dictionary) -> Array:
	return one.keys().filter(func(key: Variant) -> bool:
		return not other.has(key) or one[key][1] != other[key][1] or not (one[key][0] as Transform3D).is_equal_approx(other[key][0]))


func _stands_still(place: String) -> void:
	print("[%s stands still]" % place)
	Input.action_press("move_right")
	await _ticks(12)
	Input.action_release("move_right")
	await _ticks(60)
	# Open eyes: a blink frozen by the pause ends early in the photo mode, which is not a leftover.
	Game.player._model.set_mood(&"")
	Game.set_paused(true)
	await _ticks(20)
	var before := _world()
	var rig_camera := get_viewport().get_camera_3d()
	await _tap(_hud.photo_button)
	_check(Game.player._model.get_meta(&"alternate"), "photo mode keeps the player's coat")
	_check(_view.visible and not _hud.pause_screen.visible and not _hud.top_bar.visible and not _hud.wallet.visible, "the photo mode, HUD and menu away")
	_check(get_viewport().get_camera_3d() == _view.camera and get_tree().paused and Game.state == Game.State.PAUSED, "own camera, still paused")
	_check(_main.find_children("*", "CanvasLayer", true, false).all(func(layer: CanvasLayer) -> bool: return layer == _hud or not layer.visible), "no other layer on screen")
	for id: String in ["", "wave", "hop", "hop"]:
		_view.choose_pose(id)
		_view.camera.turn(Vector2(0.9, 0.05))
		_view._pose_now()
		await _ticks(6)
		_view._toggle_look()
	_view.choose_pose("cheer")
	_check(_view.pose == "hop" and _view.moment == 1, "a dance that is not earned gives no pose")
	for entry in Looks.LIST:
		_view.choose_mood(entry.id)
		await _ticks(2)
	_check(_view.looks.look == "party", "looks can be chosen")
	await _ticks(90)
	_view.choose_mood("")
	await _tap(_view.back_button)
	_check(not _view.visible and _hud.pause_screen.visible and get_viewport().get_camera_3d() == rig_camera, "back in the pause menu, old camera")
	await _ticks(20)
	var changed := _changed(before, _world())
	_check(changed.is_empty(), "%d things as before %s" % [before.size(), changed.slice(0, 6)])
	_check(_changed(_world(), before).is_empty() and Game.player._model.mood == &"", "and nothing new")
	var clock := Game.time
	Game.set_paused(false)
	await _ticks(30)
	_check(Game.is_playing() and _hud.top_bar.visible and (Game.in_hub or absf(Game.time - clock - 0.5) < 0.06), "play goes on, clock %.2f after %.2f" % [Game.time, clock])


func _camera_stays(place: String) -> void:
	print("[%s: camera]" % place)
	seed(7)
	Game.set_paused(true)
	await _ticks(3)
	_hud.open_photo()
	await _ticks(3)
	var camera: Camera3D = _view.camera
	var middle := get_viewport().get_visible_rect().size * 0.5
	var yaw: float = camera.yaw
	_finger(0, middle, true)
	_drag(0, middle + Vector2(60, 0), Vector2(60, 0))
	_check(absf(camera.yaw - yaw) > 0.1, "a finger turns it by %.2f" % (camera.yaw - yaw))
	yaw = camera.yaw
	var far: float = camera.distance
	_finger(1, middle + Vector2(200, 0), true)
	_drag(1, middle + Vector2(340, 0), Vector2(140, 0))
	_check(camera.distance < far - 0.2 and camera.yaw == yaw, "two fingers zoom from %.2f to %.2f" % [far, camera.distance])
	_finger(1, middle, false)
	_finger(0, middle, false)
	_drag(0, middle, Vector2(90, 0))
	_check(camera.yaw == yaw, "a lifted finger does nothing")
	far = camera.distance
	await _tap(_view.near_button)
	_check(camera.distance < far, "the button brings it nearer")
	await _tap(_view.up_button)
	_check(camera.lift > 0.1, "and up")
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Game.WORLD
	query.exclude = [Game.player.get_rid()]
	var inside := 0
	var behind := 0
	var low := INF
	var most := 0.0
	var feet: Vector3 = Game.player.global_position
	for spot in 8:
		# Also from other places of the level, against walls and edges.
		var places: Array = [feet] + _main.find_children("*", "Area3D", true, false).map(func(area: Area3D) -> Vector3: return area.global_position)
		Game.player.global_position = places[(spot * 7) % places.size()]
		query.transform = Transform3D(Basis.IDENTITY, Game.player.global_position + Vector3.UP * 0.5)
		if not space.intersect_shape(query, 1).is_empty():
			continue  # not a place where the player could stand
		for i in 150:
			camera.turn(Vector2(randf_range(-0.9, 0.9), randf_range(-0.6, 0.6)))
			camera.zoom(randf_range(0.7, 1.45))
			camera.raise(randf_range(-0.4, 0.4))
			query.transform = Transform3D(Basis.IDENTITY, camera.global_position)
			inside += int(not space.intersect_shape(query, 1).is_empty())
			var ray := PhysicsRayQueryParameters3D.create(Game.player.global_position + Vector3.UP * 0.5, camera.global_position, Game.WORLD, [Game.player.get_rid()])
			behind += int(not space.intersect_ray(ray).is_empty() and camera.lift < 0.2)
			low = minf(low, camera.global_position.y - Game.player.global_position.y)
			most = maxf(most, camera.global_position.distance_to(Game.player.global_position))
	Game.player.global_position = feet
	_check(inside == 0, "never in a wall (%d)" % inside)
	_check(behind < 12, "never behind one (%d of 1200 glances past a corner)" % behind)
	_check(low > 0.05 and most < 9.0, "lowest %.2f m above the feet, at most %.2f m away" % [low, most])
	for i in 2:
		_hud.close_overlay()
		await _ticks(2)
		if not _view.visible:
			break
	Game.set_paused(false)
	await _ticks(5)


# --- Taking, looking, deleting ---

func _taking() -> void:
	print("[a picture]")
	var told := [0]
	var note := func() -> void: told[0] += 1
	Game.photo_taken.connect(note)
	Game.set_paused(true)
	await _ticks(3)
	await _tap(_hud.photo_button)
	_view.choose_pose("wave")
	_view.choose_mood("old")
	var model: Node3D = Game.player.get("_model")
	var outfit: Dictionary = model.get_meta(&"outfit")
	_check(outfit == {"head": "cap", "face": "glasses", "neck": "bowtie", "back": "cape"},
		"the photo pose uses the player's four-slot outfit")
	await _tap(_view.shoot_button)
	await _ticks(5)
	var page: RefCounted = _hud.photo_page
	_check(told[0] == 1 and Store.list() == [1], "one picture: %s" % [Store.list()])
	_check(page.screen.visible and page.shown == 1 and page.picture.texture != null, "it is shown large")
	_check(_view.visible and not _view._controls.visible, "the photo mode waits below")
	_check(not page.share_button.visible and page._text.text == Store.where_text(), "the text says where it is")
	await _tap(page.back_button)
	_check(page.shown == 0 and page.picture.texture == null and page.thumbs.size() == 1, "all pictures; the large one has left the memory")
	await _tap(page.thumbs[0])
	await _tap(page.delete_button)
	_check(page._ask_row.visible and not page._row.visible and Store.list().size() == 1, "deleting asks first")
	await _tap(page.no_button)
	_check(Store.list().size() == 1 and page._row.visible, "no keeps it")
	await _tap(page.delete_button)
	await _tap(page.yes_button)
	_check(Store.list().is_empty() and page.shown == 0 and page._empty.visible, "yes deletes it")
	await _tap(page.back_button)
	_check(_view.visible and _view.pose == "wave" and _view.mood == "old" and _view._controls.visible, "back in the photo mode, pose and look still there (%s, %s, %s)" % [_hud._overlay, _view.pose, _view.mood])
	# Pressed twice at once, and left while the picture is being taken.
	_view.take()
	_view.take()
	await _ticks(6)
	_check(Store.list().size() == 1, "two presses, one picture")
	_hud.close_overlay()
	_hud.close_overlay()
	await _ticks(2)
	_check(_view.visible and _hud._overlay == "photo", "back again")
	_view.take()
	Game.set_paused(false)
	await _ticks(6)
	_check(Game.is_playing() and not _view.visible and not page.screen.visible and _hud.touch.visible and _hud.top_bar.visible, "leaving in the middle is clean")
	Game.set_paused(true)
	await _ticks(3)
	_check(_hud.pause_screen.visible, "and the menu opens again")
	Game.set_paused(false)
	Game.photo_taken.disconnect(note)


func _refusals() -> void:
	print("[when there is no photo]")
	await _open("meadow")
	Game.player.take_hit(Game.player.global_position + Vector3.BACK)
	await _ticks(2)
	Game.set_paused(true)
	await _ticks(2)
	_hud.open_photo()
	_check(not _view.visible and _hud.pause_screen.visible, "not in the middle of a hit: %s" % PhotoView.refusal())
	Game.set_paused(false)
	await _ticks(150)
	Game.set_paused(true)
	_check(PhotoView.refusal() == "", "again afterwards")
	Game.set_paused(false)
	Game.player.global_position += Vector3(0, 40, 0)
	Game.player.reset_physics_interpolation()
	await _ticks(5)
	Game.set_paused(true)
	_check(PhotoView.refusal() == "Önce yere in", "not in a deep fall")
	Game.set_paused(false)
	Game.respawn_requested.emit(Game.checkpoint)
	await _ticks(150)
	Input.action_press("jump")
	await _ticks(10)
	Input.action_release("jump")
	Game.set_paused(true)
	await _ticks(2)
	_check(not Game.player.is_on_floor() and PhotoView.refusal() == "", "a jump can be taken")
	_hud.open_photo()
	_view.choose_pose("wave")
	_check(_view.visible and _view.pose == "", "but only as it is")
	_hud.close_overlay()
	Game.set_paused(false)
	await _close()


# --- Pictures ---

func _shoot(file: String) -> void:
	await _ticks(3)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + file + ".png")


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var poses: Array[String] = ["wave", "hop", "twirl", "sit", "wiggle", "cheer", "wave"]
	var places: Array = Game.LEVELS.map(func(level: Dictionary) -> String: return level.id) + ["hub"]
	for i in places.size():
		await _open(places[i])
		Game.save.album = {"won": Album.all().map(func(one: Dictionary) -> String: return one.id)}  # every pose
		await get_tree().create_timer(2.0).timeout
		Game.set_paused(true)
		await get_tree().create_timer(0.5).timeout
		if i == 0 or places[i] == "hub":
			await _shoot("pause_" + places[i])
		_hud.open_photo()
		_view.choose_pose(poses[i])
		_view.choose_mood(Looks.LIST[i].id)
		_view._show_row(i % 2)
		await get_tree().create_timer(0.6).timeout
		await _shoot("mode_" + places[i])
		_view.take()
		while _view.busy:
			await get_tree().process_frame
		_check(Store.list().size() == i + 1 and Store.picture(i + 1) != null, "%s: a picture of %s" % [places[i], Store.picture(i + 1).get_size()])
		Store.picture(i + 1).save_png(FOLDER + "taken_%s.png" % places[i])
		if i == 0:
			await get_tree().create_timer(0.6).timeout
			await _shoot("page_one")
		if places[i] == "hub":
			await _sizes()
		await _close()


func _sizes() -> void:
	for screen: Vector2i in [Vector2i(844, 390), Vector2i(1024, 768), Vector2i(390, 844)]:
		get_window().size = screen
		for language: String in ["tr", "en"]:
			Game.save.language = language
			Game.apply_language()
			await get_tree().create_timer(0.3).timeout
			var ending := "_%dx%d_%s" % [screen.x, screen.y, language]
			_hud.photo_page.show_all()
			await _shoot("page_all" + ending)
			_hud.close_overlay()
			await get_tree().create_timer(0.4).timeout
			await _shoot("mode" + ending)
			_hud.close_overlay()
			await get_tree().create_timer(0.4).timeout
			await _shoot("pause" + ending)
			_hud.open_photo()
			_hud.open_photos("photo")
	get_window().size = Vector2i(844, 390)
	Game.save.language = "tr"
	Game.apply_language()
