extends Node3D

const Extras := preload("res://scripts/extras.gd")
const Code := preload("res://scripts/save_code.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Trail := preload("res://scripts/things/wear_trail.gd")
const Treats := preload("res://scripts/things/village_treats.gd")
const Hud := preload("res://scripts/hud.gd")
const OLD_CODE := "PF1.85.eJyrVkrOSCxKTC5JLVKyUkpOLFHSUcpILAGzC5R0lBKTkyHsVIhEsZJVNFgqFiwH46aC-EmJedlKVpbmtQBnzxnG.110e53983eae41ec"

var _fails := 0
var _date := "2026-12-27"


func _ready() -> void:
	var saved: Dictionary = Game.save.duplicate(true)
	var path: String = Game.SAVE_PATH
	var date_source: Callable = Game.goals.wish_date_source
	var development: bool = Game.everything_open
	var unsaved: bool = Game._unsaved
	var saved_at: int = Game._saved_at
	Game.SAVE_PATH = "user://pofuduk_extras_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.goals.wish_date_source = func() -> String: return _date
	Game.everything_open = true
	_outfits()
	_village()
	_wishes()
	_trails()
	await _menu()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	Game.goals.wish_date_source = date_source
	Game.everything_open = development
	Game.state = Game.State.TITLE
	Game._unsaved = unsaved
	Game._saved_at = saved_at
	print("RESULT extras: %s" % ("ok" if _fails == 0 else "%d errors" % _fails))
	get_tree().quit(mini(_fails, 1))


func _outfits() -> void:
	var before := {"head": "cap", "face": "glasses", "neck": "bowtie", "back": "cape"}
	_check(Game.apply_outfit("cat", before), "put on an animal and all four slots")
	for i: int in Extras.PRESET_COUNT:
		Extras.save_preset(i)
	Extras.save_preset(1, true)
	_check(Game.save.outfit_presets[1].is_empty() and Game.save.outfit_presets[2].animal == "cat", "clearing affects only its slot")
	for i: int in 12:
		var outfit: Dictionary = Game.worn()
		_check(Extras.surprise() and Game.worn() != outfit and Game.bank() == 0, "surprise changes the look for free")
	Game.set_character("chick")
	_check(Extras.wear_preset(0) and Game.worn() == before and Game.character_id() == "cat", "preset restores the complete look")


func _village() -> void:
	var plaza := MeshInstance3D.new()
	var base := Parts.merge([[Parts.box(Vector3.ONE), &"grass", Transform3D.IDENTITY]])
	plaza.mesh = base
	add_child(plaza)
	var treats := Treats.new()
	treats.plaza = plaza
	add_child(treats)
	for id: String in Extras.TREATS:
		var previous: int = plaza.mesh.get_faces().size()
		_check(Extras.toggle_treat(id) and Extras.treat_on(id) and not Extras.owns_treat(id), "free toggle for " + id)
		_check(plaza.mesh.get_surface_count() == 1 and plaza.mesh.get_faces().size() > previous, "added to the plaza batch")
	for id: String in Extras.TREATS:
		Extras.toggle_treat(id)
	_check(plaza.mesh == base and Game.bank() == 0, "each treat can be removed and development is free")
	Game.everything_open = false
	Game.save.bank = 59
	_check(not Extras.toggle_treat("balloons") and Game.bank() == 59, "insufficient coins leave the treat untouched")
	Game.save.bank = 60
	_check(Extras.toggle_treat("balloons") and Game.bank() == 0 and Extras.owns_treat("balloons"), "first purchase pays once")
	_check(Extras.toggle_treat("balloons") and Extras.toggle_treat("balloons") and Game.bank() == 0, "owner toggles free")
	Game.everything_open = true
	treats.free()
	plaza.free()


func _wishes() -> void:
	var wish: Dictionary = Game.goals.daily_wish(true)
	_check(wish.get("date") == _date and Game.goals.daily_wish() == wish, "one stable wish per local date")
	Game.save.daily_wish = {"date": _date, "paid": false, "goal": {
		"kind": "finish", "level": "meadow", "animal": "", "start": 0, "progress": 0}}
	var unpaid: Dictionary = Code.progress(Game.save)
	Game.state = Game.State.WON
	Game.level_completed.emit({"new_best": false})
	Game.level_completed.emit({"new_best": false})
	_check(Game.bank() == 40 and Game.save.daily_wish.paid, "matching goal pays 40 once")
	_check(Code.replace(unpaid) and Game.save.daily_wish.paid, "an earlier import cannot reopen the paid wish")
	_date = "2026-12-26"
	Game.level_completed.emit({"new_best": false})
	_check(Game.goals.daily_wish().is_empty() and Game.bank() == 0 and Game.save.daily_wish.paid, "rollback keeps the paid marker")
	_date = "2026-12-31"
	var next: Dictionary = Game.goals.daily_wish()
	_check(next.get("date") == _date and not next.get("paid", true) and Game.bank() == 0, "missed days have no cost")
	_date = "2026-12-27"
	_check(Game.goals.daily_wish().is_empty(), "an earlier day cannot be issued again")
	_date = "2026-12-31"
	Game.state = Game.State.TITLE


func _trails() -> void:
	var trail := Trail.new()
	add_child(trail)
	for id: String in Extras.TRAILS:
		if id.is_empty():
			continue
		Extras.set_trail(id)
		for step: int in 20:
			trail.sample(0.1, Vector3.RIGHT * step, true)
		_check(trail.visible and trail.multimesh.mesh.get_surface_count() == 1
			and trail.multimesh.visible_instance_count <= Trail.CAPACITY, "one capped batch for " + id)
	Game.set_setting("reduce_motion", true)
	trail.sample(0.1, Vector3.ZERO, true)
	_check(not trail.visible and trail.multimesh.visible_instance_count == 0, "Reduce Motion clears the trail")
	Game.set_setting("reduce_motion", false)
	trail.free()

	var decoded: Dictionary = Code.decode(Code.encode(Game.save))
	for key: String in ["outfit_presets", "daily_wish", "trail", "village_treats"]:
		_check(decoded.get(key) == Game.save[key], "PF1 round trip for " + key)
	_check(Code.decode(OLD_CODE).get("outfit_presets") == [{}, {}, {}], "old code has empty preset defaults")
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	_check(Game.save.outfit_presets == decoded.get("outfit_presets") and Extras.trail_id() == "sparks"
		and Extras.treat_on("balloons"), "disk reload keeps extras")


func _menu() -> void:
	var hud := Hud.new()
	add_child(hud)
	hud._open_overlay("shop")
	await get_tree().process_frame
	var wardrobe = hud.wardrobe
	wardrobe.extras_button.pressed.emit()
	await get_tree().process_frame
	var buttons: Array[Button] = wardrobe.extras.buttons
	_check(wardrobe.extras.visible and wardrobe.extras_button.has_focus(), "extras opens with focus")
	var button: Button = wardrobe.extras_button
	for i: int in buttons.size() + 2:
		var neighbor := button.get_node_or_null(button.focus_neighbor_bottom) as Button
		if neighbor == null:
			break
		button = neighbor
		if button == wardrobe.back_button:
			break
	_check(button == wardrobe.back_button, "directional focus can traverse the extras list")
	var bubble_button: Button = wardrobe.extras._trails["bubbles"]
	wardrobe.extras.ensure_control_visible(bubble_button)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = bubble_button.get_global_rect().get_center()
		touch.pressed = pressed
		get_viewport().push_input(touch, true)
	_check(Extras.trail_id() == "bubbles", "a touch selects a trail after scrolling")
	await get_tree().process_frame
	_check(wardrobe._trail.visible, "selected trail appears in preview")
	Game.set_setting("reduce_motion", true)
	_check(not wardrobe._trail.visible, "Reduce Motion clears the preview")
	hud.close_overlay()
	hud.free()


func _check(ok: bool, description: String) -> void:
	print("ok " if ok else "FAIL ", description)
	if not ok:
		_fails += 1
