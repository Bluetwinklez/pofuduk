extends Node
## The title screen: no control lies over an animal and all of them are inside the safe area, on
## every screen shape, with a notch, in both languages and with a locked level and animal; the
## shop shows the real player; nothing of the picture stays behind once play has started.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/title_layout.tscn
## With a window it also checks what the view costs.

const SIZES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(1024, 768), Vector2i(1334, 750), Vector2i(932, 430), Vector2i(390, 844)]
var _animals: Array = Game.CHARACTERS.map(func(entry: Dictionary) -> String: return entry.id)
const MOST_TRIANGLES := 80000
const MOST_DRAWS := 80

var fails := 0
var main: Node3D
var hud: CanvasLayer
var _safe := Rect2()
var _screen := Vector2()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL ", what)


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.device_locale = "tr"
	Game.save.merge({"quality": 1, "hat": "", "face": "", "neck": "", "back": "", "character": "chick", "muted": true, "level": "meadow", "language": "tr"}, true)
	Game.save.levels = {"meadow": {"best_time": 83.0, "medal": 3, "done": true, "stars": 7, "treasures": 7}}
	Game.apply_language()
	Game.in_hub = false
	Game.skip_title = false
	await _open()
	await _layouts()
	await _choosing()
	await _coats()
	await _shop()
	await _cost()
	await _leaving()
	await _repeats()
	Native.safe_area_source = Callable()
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game._save()
	Game.apply_language()
	Game.apply_settings()
	print("RESULT title_layout: %s" % ("ok" if fails == 0 else "%d errors" % fails))
	get_tree().quit(mini(fails, 1))


func _open() -> void:
	if main:
		main.free()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("Hud")
	await frames(6)


func _picture() -> Node3D:
	return main.get_node_or_null("TitleScene")


func _layouts() -> void:
	Native.safe_area_source = func() -> Array: return [_safe, _screen]
	for size in SIZES:
		var notch := Vector4(47, 0, 47, 21) if size.x > size.y else Vector4(0, 47, 0, 34)
		if size == Vector2i(1024, 768):
			notch = Vector4(0, 24, 0, 20)
		for inset: Vector4 in [Vector4.ZERO, notch]:
			_screen = size
			_safe = Rect2(inset.x, inset.y, size.x - inset.x - inset.z, size.y - inset.y - inset.w)
			get_window().size = size
			await frames()
			hud._fit_root()
			for language: String in ["tr", "en"]:
				Game.save.language = language
				Game.apply_language()
				for locked: bool in [false, true]:
					for i in Game.LEVELS.size():
						hud._level_shown = i
						hud._refresh_level()
						if locked and Game.shown_character_id() != _animals[-1]:
							Game.cycle_character(-1)
							await frames(35)  # they change places
						await frames(3)
						_layout("%s inset %s %s level %d locked %s" % [size, inset, language, i, locked])
				Game.cancel_preview()
				await frames(35)
	Native.safe_area_source = Callable()
	hud._level_shown = 0
	hud._refresh_level()
	Game.save.language = "tr"
	Game.apply_language()
	get_window().size = SIZES[0]
	await frames()
	hud._fit_root()


func _layout(what: String) -> void:
	var view := get_viewport().get_visible_rect().size
	var unit := view / _screen
	var safe := Rect2(_safe.position * unit, _safe.size * unit).grow(0.5)
	var controls := {"name": hud.title_top, "level left": hud.level_prev_button, "level card": hud._level_card,
		"level right": hud.level_next_button, "play": hud.play_button, "shop": hud.shop_button, "settings": hud.settings_button, "help": hud.help_button,
		"animal left": hud.prev_button, "animal card": hud._animal_lines, "animal right": hud.next_button,
		"wallet": hud.wallet, "totals": hud.total_panel, "album": hud.album_button, "map": hud.title_map_button}
	if hud.title_hub_button.visible:
		controls["hub"] = hud.title_hub_button
	if hud.title_room_button:
		controls["rooms"] = hud.title_room_button
	if hud.brave_view.title_button.visible:
		controls["brave"] = hud.brave_view.title_button
	check(hud._island.level_id == Game.LEVELS[hud._level_shown].id, what + ": portrait follows the selection")
	check(hud._level_face.position.y > hud._island.position.y and hud._island.size.y > hud._level_face.position.y,
			what + ": the island rises above the card")
	check(hud._animal_lines.get_global_rect().encloses(hud.coat_button.get_global_rect()) or not hud.coat_button.visible,
			what + ": coat stays inside the picker")
	var boxes := {}
	for key: String in controls:
		boxes[key] = (controls[key] as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, controls[key].size)
		check(controls[key].is_visible_in_tree(), "%s: %s is shown" % [what, key])
		check(safe.encloses(boxes[key]), "%s: %s %s inside the safe area %s" % [what, key, boxes[key], safe])
		if controls[key] is Button:
			var button: Button = controls[key]
			check(absf(button.rotation_degrees) <= 2.0, what + ": " + key + " tilt")
			check(button.get_minimum_size().x <= button.size.x + 0.5, what + ": " + key + " fits")
		if key != "play" and key != "level card" and key != "name":
			check(boxes[key].get_area() < boxes.get("play", Rect2(0, 0, 9999, 9999)).get_area(), "%s: Oyna is bigger than %s" % [what, key])
	var keys := boxes.keys()
	for i in keys.size():
		for k in range(i + 1, keys.size()):
			check(not boxes[keys[i]].grow(-1.0).intersects(boxes[keys[k]].grow(-1.0)), "%s: %s over %s" % [what, keys[i], keys[k]])
	var picture := _picture()
	for id in _animals:
		var box := _seen(picture.animals[id])
		check(safe.encloses(box), "%s: %s %s inside the safe area" % [what, id, box])
		check(box.size.y > view.y * (0.13 if view.x > view.y else 0.07), "%s: %s is big enough, %s" % [what, id, box.size])
		for key: String in boxes:
			check(not box.intersects(boxes[key]), "%s: %s %s over %s %s" % [what, key, boxes[key], id, box])
	var front := _seen(picture.front()).get_area()
	for id in _animals:
		check(front >= _seen(picture.animals[id]).get_area(), "%s: the chosen animal is the biggest" % what)


## Canvas rectangle around the real meshes of an animal, wherever it is now.
func _seen(animal: Node3D) -> Rect2:
	var eye := get_viewport().get_camera_3d()
	var out := Rect2()
	var first := true
	for part: MeshInstance3D in animal.find_children("*", "MeshInstance3D", true, false):
		if part.name == &"Lids":
			continue
		for point in part.mesh.get_faces():
			var on := eye.unproject_position(part.global_transform * point)
			out = Rect2(on, Vector2.ZERO) if first else out.expand(on)
			first = false
	return out


func _choosing() -> void:
	Game.save.levels = {}
	for id: String in _animals:
		Game.save.character = id
		Game.character_changed.emit(id)
		await frames(50)
		var picture := _picture()
		check(picture.front() == picture.animals[id], id + " stands in front")
		check(picture.animals.size() == _animals.size(), "every animal appears")
		check(picture.front().position.distance_to(picture.SPOTS[0]) < 0.2, id + " has arrived")
		var used := []
		for other in _animals:
			for old: Vector3 in used:
				check(old.distance_to(picture.animals[other].position) > 0.6, "every animal has a place of its own")
			used.append(picture.animals[other].position)
	Game.save.character = "chick"
	Game.character_changed.emit("chick")
	Game.save.hat = "crown"
	Game.save.face = "glasses"
	Game.save.neck = "bowtie"
	Game.save.back = "cape"
	Game.hat_changed.emit("crown")
	await frames(50)
	check(_picture().front().get_meta(&"wear") == Game.worn()
		and _picture().front().get_meta(&"outfit") == Game.worn(), "the chosen animal wears all four pieces")
	Game.save.hat = ""
	Game.save.face = ""
	Game.save.neck = ""
	Game.save.back = ""
	Game.hat_changed.emit("")
	await frames()


func _shop() -> void:
	hud._open_overlay("shop")
	await frames()
	var rig: Node3D = main.get_node("CameraRig")
	check(get_viewport().get_camera_3d() == rig.camera, "shop: camera at the player")
	check(main.get_node("Level").visible and not _picture().visible, "shop: the level is back, the picture hidden")
	check(hud.wardrobe._world.get_camera_3d() == hud.wardrobe._camera, "shop: preview has its own camera")
	check(hud.wardrobe._camera.is_position_in_frustum(Vector3.UP * 0.6), "shop: the animal is in view")
	hud.close_overlay()
	await frames()
	check(get_viewport().get_camera_3d() == _picture().camera and not main.get_node("Level").visible, "back on the title")


func _coats() -> void:
	Game.save.coats = {}
	Game.save.reduce_motion = true
	Game.character_changed.emit("chick")
	hud._open_overlay("animals")
	await frames()
	hud.animals_done_button.grab_focus()
	check(hud.animals_done_button.find_valid_focus_neighbor(SIDE_TOP) == hud.coat_button, "coat can be reached from Done")
	hud.coat_button.grab_focus()
	for pressed: bool in [true, false]:
		var accept := InputEventAction.new()
		accept.action = &"ui_accept"
		accept.pressed = pressed
		get_viewport().push_input(accept)
		await frames()
	check(Game.has_coat("chick") and _picture().front().get_meta(&"alternate"), "focused coat applies to the title model")
	hud.close_overlay()
	hud._open_overlay("shop")
	await frames()
	check(hud.wardrobe._animal.get_meta(&"alternate"), "the wardrobe preview wears the chosen coat")
	hud.close_overlay()
	Game.toggle_coat("chick")
	Game.save.reduce_motion = false


func _cost() -> void:
	if DisplayServer.get_name() == "headless":
		return
	hud.visible = false
	var worst := Vector2i.ZERO
	for size in SIZES:
		get_window().size = size
		await get_tree().create_timer(0.5).timeout
		worst.x = maxi(worst.x, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		worst.y = maxi(worst.y, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	hud.visible = true
	print("title view: %d triangles, %d draw calls" % [worst.x, worst.y])
	check(worst.x < MOST_TRIANGLES and worst.y < MOST_DRAWS, "title view within its budget")


func _leaving() -> void:
	var picture: Variant = _picture()
	Game.start_level()
	await frames()
	check(not is_instance_valid(picture) and _picture() == null, "play: the picture is freed")
	check(main.get_node("Level").visible, "play: the level is shown")
	check(get_viewport().get_camera_3d() == main.get_node("CameraRig").camera, "play: camera at the player")
	check(hud.diorama == null and not hud.title_screen.visible, "play: no title")
	check(get_tree().root.find_children("TitleScene", "", true, false).is_empty(), "play: nothing left in the tree")
	Game.in_hub = true
	await _open()
	check(_picture() == null, "village: no picture is made")
	Game.in_hub = false


## The title again and again: what it makes goes with it.
func _repeats() -> void:
	var counts: Array[Vector2i] = []
	for i in 6:
		await _open()
		var from := Time.get_ticks_usec()
		var alone: Node3D = load("res://scripts/title_scene.gd").new()
		alone.setup(null, null)
		main.add_child(alone)
		var spent := (Time.get_ticks_usec() - from) / 1000.0
		alone.free()
		await frames(10)
		counts.append(Vector2i(int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))))
		if i == 5:
			print("the picture takes %.0f ms to build" % spent)
	print("objects and orphan nodes per title: ", counts)
	check(counts[5].x - counts[2].x < 30 and counts[5].y <= counts[2].y, "no growth from title to title")
