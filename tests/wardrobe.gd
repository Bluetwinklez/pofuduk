extends Node

const Code := preload("res://scripts/save_code.gd")
const Ghost := preload("res://scripts/things/ghost.gd")
const Hud := preload("res://scripts/hud.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const Remote := preload("res://scripts/things/remote_player.gd")
const Wardrobe := preload("res://scripts/ui/wardrobe_view.gd")

# These fixtures predate the face, neck and back keys.
const OLD_SAVE := '{"character":"cat","hat":"cap","acc":"cape","hats":["cap"],"accs":["cape"],"bank":97}'
const OLD_CODE := "PF1.85.eJyrVkrOSCxKTC5JLVKyUkpOLFHSUcpILAGzC5R0lBKTkyHsVIhEsZJVNFgqFiwH46aC-EmJedlKVpbmtQBnzxnG.110e53983eae41ec"
const FULL := {"head": "cap", "face": "glasses", "neck": "bowtie", "back": "cape"}
const EMPTY := {"head": "", "face": "", "neck": "", "back": ""}
var _fails: int = 0
var _hud: Hud
var _wardrobe: Wardrobe
var _safe: Rect2
var _screen: Vector2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved: Dictionary = Game.save.duplicate(true)
	var path: String = Game.SAVE_PATH
	var old_open: bool = Game.everything_open
	var area_source: Callable = Native.safe_area_source
	var unsaved: bool = Game._unsaved
	var saved_at: int = Game._saved_at
	Game.SAVE_PATH = "user://pofuduk_wardrobe_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.save.language = "tr"
	Game.apply_language()
	Game.state = Game.State.TITLE
	Game.in_hub = false
	_test_saves()
	_test_models()
	Game.clear_wear()
	_hud = Hud.new()
	add_child(_hud)
	_wardrobe = _hud.wardrobe
	Native.safe_area_source = func() -> Array: return [_safe, _screen]
	await _layout(Vector2i(844, 390), Vector4(47, 12, 47, 21))
	await _layout(Vector2i(1024, 768), Vector4(0, 24, 0, 20))
	await _buy()
	_hud.close_overlay()
	_hud.queue_free()
	await get_tree().process_frame
	Native.safe_area_source = area_source
	for suffix: String in ["", ".bak", ".tmp", ".broken"]:
		if FileAccess.file_exists(Game.SAVE_PATH + suffix):
			DirAccess.remove_absolute(Game.SAVE_PATH + suffix)
	Game.SAVE_PATH = path
	Game.save = saved
	Game._unsaved = unsaved
	Game._saved_at = saved_at
	Game.everything_open = old_open
	Game.apply_language()
	print("RESULT wardrobe: %s" % ("ok" if _fails == 0 else "%d FAIL" % _fails))
	get_tree().quit(mini(_fails, 1))


func _test_saves() -> void:
	Game.everything_open = false
	_check(Game._write_checked(Game.SAVE_PATH, OLD_SAVE), "legacy save fixture written")
	Game._load()
	Game._drop_unowned_wear()
	_check(Game.worn() == {"head": "cap", "face": "", "neck": "", "back": "cape"}
		and Game.character_id() == "cat" and Game.bank() == 97 and not Game.save.has("acc"),
		"legacy disk save keeps its outfit, animal and coins")
	var imported: Dictionary = Code.decode(OLD_CODE)
	_check(imported.get("hat") == "cap" and imported.get("back") == "cape"
		and imported.get("bank") == 97 and not imported.has("acc"), "legacy PF1 maps the accessory")
	Game._save()
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	_check(Game.wear_id("back") == "cape" and not Game.save.has("acc"), "migration survives reload without acc")

	Game.everything_open = true
	for slot: String in Game.WEAR_SLOTS:
		Game.set_wear(slot, FULL[slot])
	_check(Game.worn() == FULL and Game.bank() == 97, "all four ready pieces wear together for free")
	var encoded: String = Code.encode(Game.save)
	var decoded: Dictionary = Code.decode(encoded)
	_check(Game.clean_outfit(decoded) == FULL and not decoded.has("acc"), "all slots survive a code round trip")
	Game._load()
	_check(Game.worn() == FULL, "all slots survive disk reload")

	var bad: Dictionary = {"hat": "unknown", "face": "cape", "neck": "astronaut", "back": "cap", "acc": "cape", "bank": 97}
	bad.hats = ["unknown", "cape", "cap"]
	bad.accs = ["unknown", "cap", "cape"]
	var clean: Dictionary = Code.decode(Code.pack(bad))
	_check(not clean.is_empty() and Game.clean_outfit(clean) == EMPTY and clean.get("bank") == 97
		and clean.hats == ["cap"] and clean.accs == ["cape"],
		"code quietly drops wrong, unknown and unavailable worn ids")
	bad.face = 7
	_check(Code.decode(Code.pack(bad)).is_empty(), "a slot key must have a string value")
	Game._apply_save_data(bad)
	_check(Game.worn() == EMPTY and not Game.save.has("acc") and Game.save.hats == ["cap"] and Game.save.accs == ["cape"], "disk loader drops the same ids and bad types")
	Game._apply_save_data({"hat": "cap", "acc": "glasses"})
	_check(Game.wear_id("face") == "glasses", "legacy glasses migrate to face")
	Game._apply_save_data({"acc": "scarf"})
	_check(Game.wear_id("neck") == "scarf", "legacy scarf migrates to neck")
	Game.set_wear("head", "cap")
	Game.set_wear("head", "no_such_hat")
	Game.set_wear("back", "glasses")
	Game.set_wear("tail", "cape")
	_check(Game.wear_id("head") == "cap" and Game.wear_id("back") == "" and Game.wear_id("tail") == ""
		and Game.wear_list("tail").is_empty() and Game.wear_entry("head", "no_such_hat").is_empty(),
		"unknown id, wrong slot and unknown slot cannot be worn")
	for slot: String in Game.WEAR_SLOTS:
		Game.set_wear(slot, FULL[slot])


func _test_models() -> void:
	var plain: Node3D = PlayerModel.build("cat", {"head": "cap"}, "", false)
	var dressed: Node3D = PlayerModel.build("cat", Game.worn(), "", false)
	_check(dressed.get_meta(&"outfit") == FULL and dressed.has_node("Head/Hat")
		and dressed.has_node("Body/Acc"), "model keeps cap and cape")
	var without_neck: Node3D = PlayerModel.build("cat", {"back": "cape"}, "", false)
	for pair: Array in [[plain, "Head/Hat"], [without_neck, "Body/Acc"]]:
		var single: MeshInstance3D = pair[0].get_node(pair[1])
		var layered_mesh: MeshInstance3D = dressed.get_node(pair[1])
		_check(layered_mesh.mesh.get_faces().size() > single.mesh.get_faces().size()
			and layered_mesh.mesh.get_surface_count() == 1, "%s includes the merged wearable" % pair[1])
	_check(not dressed.has_node("Head/Acc") and not dressed.has_node("Body/NeckWear"), "layers need two meshes")
	without_neck.free()
	plain.free()
	dressed.free()
	# The tail answers to the thing on the back alone, however many pieces are worn with it.
	for animal: Dictionary in Game.CHARACTERS:
		var caped: Node3D = PlayerModel.build(animal.id, {"back": "cape"}, "", false)
		var layered: Node3D = PlayerModel.build(animal.id, {"neck": "scarf", "back": "cape"}, "", false)
		if caped.has_node("Tail") and PlayerModel.TAIL_FITS.has(animal.id + "/cape"):
			var one: MeshInstance3D = caped.get_node("Tail")
			var two: MeshInstance3D = layered.get_node("Tail")
			_check(one.visible == two.visible and one.position.is_equal_approx(two.position),
				"%s: a scarf does not move the tail a second time" % animal.id)
		caped.free()
		layered.free()
	var data := PackedByteArray()
	data.resize(2 * Ghost.SAMPLE_BYTES)
	var run: Dictionary = {"animal": "cat", "origin": Vector3.ZERO, "time": 1.0, "data": data, "wear": Game.worn()}
	_check(Ghost.unpack(Ghost.pack(run)) == run, "ghost file carries four slots")
	var remote := Remote.new()
	_check(remote.set_appearance(1, Game.worn()) and remote.mesh.get_surface_count() == 1
		and remote.mesh.get_faces().size() <= Remote.MAX_TRIANGLES * 3, "remote outfit stays within the one-draw budget")
	remote.free()


func _layout(window: Vector2i, insets: Vector4) -> void:
	_screen = Vector2(window)
	_safe = Rect2(insets.x, insets.y, _screen.x - insets.x - insets.z, _screen.y - insets.y - insets.w)
	get_window().size = window
	await _frames()
	_hud._fit_root()
	_hud._open_overlay("shop")
	await _frames()
	var scale_to_canvas: Vector2 = get_viewport().get_visible_rect().size / _screen
	var safe_canvas := Rect2(_safe.position * scale_to_canvas, _safe.size * scale_to_canvas)
	var controls: Array[Control] = [_wardrobe.scroll, _wardrobe._frame, _wardrobe.clear_button, _wardrobe.back_button]
	for tab: Button in _wardrobe.tabs:
		controls.append(tab)
	for control: Control in controls:
		_check(safe_canvas.grow(0.5).encloses(control.get_global_rect()), "%s safe at %s" % [control.name, window])
	for slot: String in Game.WEAR_SLOTS:
		_wardrobe.turn_to(slot)
		await _frames()
		_check(_wardrobe.cell_for("") == _wardrobe.cells[0] and _wardrobe.cells[0].tooltip_text == "Yok",
			"%s starts with Yok" % slot)
		var sample: Button = _wardrobe.cells[1]
		var caption: Label = sample.get_node("Caption")
		_check(not caption.text.is_empty() and caption.text in sample.tooltip_text, "%s cell shows its name" % slot)
		if _wardrobe._atlas:
			_check(sample.get_child_count() == 2 and sample.get_child(1) is TextureRect, "%s cell has an atlas tile" % slot)
		_wardrobe.cells[0].grab_focus()
		for i: int in _wardrobe.cells.size():
			var current: Button = _wardrobe.cells[i]
			await _frames()
			_check(get_viewport().gui_get_focus_owner() == current
				and _wardrobe.scroll.get_global_rect().grow(0.5).encloses(current.get_global_rect())
				and current.size.is_equal_approx(Vector2(132, 132)),
				"%s %s can be focused and fully shown at %s" % [slot, current.name, window])
			if i + 1 < _wardrobe.cells.size():
				_key(KEY_TAB)
		var columns: int = _wardrobe.grid.columns
		_wardrobe.cells[0].grab_focus()
		for row: int in ceili(float(_wardrobe.cells.size()) / columns):
			var first: int = row * columns
			for i: int in range(first, mini(first + columns, _wardrobe.cells.size())):
				_check(_wardrobe.cells[i].has_focus(), "%s reachable by D-pad" % _wardrobe.cells[i].name)
				if i + 1 < mini(first + columns, _wardrobe.cells.size()):
					_pad(JOY_BUTTON_DPAD_RIGHT)
			_wardrobe.cells[first].grab_focus()
			if first + columns < _wardrobe.cells.size():
				_pad(JOY_BUTTON_DPAD_DOWN)
	_check(_wardrobe.grid.find_children("*", "Node3D", true, false).is_empty(), "the grid contains no 3D nodes")

	_wardrobe.turn_to("head")
	await _frames()
	var from: Vector2 = _wardrobe.cell_for("cap").get_global_rect().get_center()
	_finger(from, true)
	var end: Vector2 = from - Vector2(0, 100)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = end
	drag.relative = end - from
	get_viewport().push_input(drag, true)
	_finger(end, false)
	await _frames()
	_check(_wardrobe.scroll.scroll_vertical > 0 and Game.wear_id("head") == "", "drag scrolls without wearing")
	_wardrobe.scroll.scroll_vertical = 0
	await _frames()
	_tap(_wardrobe.cell_for("cap"))
	_check(Game.wear_id("head") == "cap", "one tap equips")
	for slot: String in ["face", "neck", "back"]:
		Game.set_wear(slot, FULL[slot])
	_check(Game.worn() == FULL, "all slots are filled before clearing")
	_tap(_wardrobe.clear_button)
	_check(Game.worn() == EMPTY, "clear button removes all four pieces")
	_hud.close_overlay()


func _buy() -> void:
	Game.everything_open = false
	Game.save.hats = []
	Game.save.accs = []
	Game.save.bank = 49
	_hud._open_overlay("shop")
	_wardrobe.turn_to("neck")
	await _frames()
	var bowtie: Button = _wardrobe.cell_for("bowtie")
	_check(bowtie.tooltip_text == "Papyon\n50 altın" and _wardrobe.cell_for("medal").tooltip_text.ends_with("Kilitli"),
		"old rules show price and album lock")
	_tap(bowtie)
	_check(Game.bank() == 49 and Game.wear_id("neck") == "", "unaffordable tap leaves the outfit and wallet")
	Game.save.bank = 50
	Game.bank_changed.emit(50)
	_tap(bowtie)
	_check(Game.wear_id("neck") == "bowtie" and Game.bank() == 0 and Game.save.accs == ["bowtie"],
		"tap buys and wears under the old rules")
	await _frames()


func _tap(control: Control) -> void:
	var point: Vector2 = get_viewport().get_final_transform() * control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _finger(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _pad(code: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _frames(count: int = 3) -> void:
	for i: int in count:
		await get_tree().process_frame


func _check(ok: bool, text: String) -> void:
	print("ok " if ok else "FAIL ", text)
	if not ok:
		_fails += 1
