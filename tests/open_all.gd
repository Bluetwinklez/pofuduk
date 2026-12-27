extends Node
## Game.everything_open: all animals, hats, accessories, dances, levels and brave runs can be chosen
## on a new and an old save, for nothing and without any of it being written down as owned; switched
## off, the old rules are back. With a folder as user argument (needs a window) it saves pictures.

const Code := preload("res://scripts/save_code.gd")
const Brave := preload("res://scripts/brave.gd")
const Dances := preload("res://scripts/things/dance_list.gd")
const Album := preload("res://scripts/album.gd")

## A save from the time of the locks: one level done, one treasure, one bought hat.
const OLD := {"bank": 77, "character": "cat", "level": "meadow", "hats": ["cap"], "hat": "cap", "accs": [],
	"acc": "", "levels": {"meadow": {"best_time": 98.5, "best_friends": 5, "medal": 2, "done": true,
	"stars": 3, "treasures": 1}}}

var _fails := 0
var _folder := ""
var _hud: CanvasLayer


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + what)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_folder = args[0]
		DirAccess.make_dir_recursive_absolute(_folder)
	Game.device_locale = "tr"
	var saved := Game.save.duplicate(true)
	var path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_open_test.json"
	_check(Game.everything_open, "the switch is on in this build")
	for old: bool in [false, true]:
		_rules("old save" if old else "new save", old)
	await _screens()
	get_tree().paused = false
	Game.erase_save_files()
	Game.everything_open = true
	Game.SAVE_PATH = path
	Game.save = saved
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	print("RESULT open_all: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


## Puts this progress into the save file and loads it as a start of the game does.
func _start_with(data: Dictionary) -> void:
	Game.erase_save_files()
	Game.save = Game._fresh.duplicate(true)
	Game.save.merge(data.duplicate(true), true)
	Game.save.language = "tr"
	Game._save()
	_reload()


func _reload() -> void:
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	Game._drop_locked_character()
	Game._drop_unowned_wear()
	Game.apply_language()


func _rules(name: String, old: bool) -> void:
	print("[%s]" % name)
	Game.everything_open = true
	_start_with(OLD if old else {})
	Game.album.check(true)
	var bank := Game.bank()
	var hats: Array = Game.save.hats.duplicate()
	var accs: Array = Game.save.accs.duplicate()
	var levels: Dictionary = Game.save.levels.duplicate(true)
	var told: Array[String] = []
	var listen := func(id: String) -> void: told.append(id)
	Game.character_unlocked.connect(listen)

	for one in Game.CHARACTERS:
		Game.set_character(one.id)
		_check(Game.character_id() == one.id and Game.character_missing(one.id) == 0, "animal " + one.id)
	var bad: Array[String] = []
	for entry: Dictionary in Game.HATS + Album.wear("hat"):
		Game.set_hat(entry.id)
		if Game.hat_id() != entry.id or not Game.owns_hat(entry.id) or Game.buy_hat(entry.id):
			bad.append(entry.id)
	_check(bad.is_empty(), "every hat is worn for nothing %s" % [bad])
	for entry: Dictionary in Game.ACCS + Album.wear("acc"):
		Game.set_acc(entry.id)
		if Game.acc_id() != entry.id or not Game.owns_acc(entry.id) or Game.buy_acc(entry.id):
			bad.append(entry.id)
	_check(bad.is_empty(), "every accessory is worn for nothing %s" % [bad])
	_check(not Game.owns_hat("nothing") and not Game.owns_acc("nothing"), "unknown things stay unknown")
	_check(Dances.LIST.all(func(one: Dictionary) -> bool: return Dances.owned(one.id)), "every dance")
	for level in Game.LEVELS:
		_check(Game.level_unlocked(level.id) and Game.set_level(level.id, false, false, true)
				and Brave.available(level.id), "level and brave mode: " + level.id)
	Game.save.level = "meadow"
	Game.goals.fill()
	_check(Game.goals.active().all(func(goal: Dictionary) -> bool:
		return goal.animal == "" or Game.character_earned(goal.animal)), "goals ask only for earned animals")
	Game.album.check(true)
	_check(not Game.album.has("animals"), "no sticker for animals that were only opened")
	_check(Game.bank() == bank and Game.save.hats == hats and Game.save.accs == accs and Game.save.levels == levels,
			"coins, bought things and progress are as before")
	_check(told.is_empty(), "no unlock message")
	Game.character_unlocked.disconnect(listen)

	Game.set_character("penguin")
	Game.set_hat("nest")
	Game.set_acc("medal")
	_reload()
	_check(Game.character_id() == "penguin" and Game.hat_id() == "nest" and Game.acc_id() == "medal",
			"the choice survives a restart")
	Game.set_hat("crown")
	Game.set_acc("cape")
	Game.save.brave = {"snow": {"done": true, "best_time": 90.5}}
	var code := Code.encode(Game.save)
	var decoded := Code.decode(code)
	_check(not decoded.is_empty() and decoded.character == "penguin" and decoded.hat == "crown"
			and decoded.acc == "cape" and decoded.hats == hats and decoded.brave.has("snow"), "save code round trip")
	Game.save.character = "chick"
	Game.save.hat = ""
	_check(Code.replace(decoded) and Game.character_id() == "penguin" and Game.hat_id() == "crown", "save code taken over")

	Game.everything_open = false
	_check(Code.decode(code).is_empty(), "off: a code with things not owned is refused")
	_reload()
	_check(Game.character_id() == "chick" and Game.hat_id() == "" and Game.acc_id() == "", "off: what is not owned comes off")
	_check(Game.bank() == bank and Game.save.hats == hats and Game.save.accs == accs and Game.save.levels == levels,
			"off: coins, bought things and progress are as before")
	_check(not Game.character_free("penguin") and Game.character_missing("penguin") == (5 if old else 6), "off: animals need treasures")
	_check(Game.owns_hat("cap") == old and not Game.owns_hat("crown") and not Game.owns_hat("nest")
			and not Game.owns_acc("cape"), "off: only what was bought")
	_check(not Dances.owned("twirl") and Dances.owned("wave"), "off: two dances")
	_check(not Brave.available("snow") and Brave.available("meadow") == old, "off: brave after the level")
	var out := Code.decode(Code.encode(Game.save))
	_check(not out.is_empty() and out.brave.is_empty(), "off: the save exports again")
	Game.save.bank = 40
	_check(not Game.buy_hat("crown") and Game.buy_hat("bucket") == false, "off: prices count")
	Game.everything_open = true


# --- Menus --------------------------------------------------------------------------------------

func _screens() -> void:
	print("[menus]")
	Game.everything_open = true
	_start_with({"bank": 12})
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _wait(1.0)
	_hud = main.get_node("Hud")
	for i in Game.LEVELS.size() - 1:
		_hud._step_level(1)
		await _wait(0.5)
		_hud = get_tree().current_scene.get_node("Hud")
		_check(not _hud.lock_icon.visible and not _hud.play_button.disabled and _hud.brave_view.title_button.visible,
				"title: level %s can be played, brave too" % Game.level_id())
	await _shot("title_last_level")

	_hud._open_overlay("animals")
	for i in Game.CHARACTERS.size():
		_hud._step_animal(1)
		_check(not _hud.character_lock.visible and not _hud.character_need_row.visible
				and _hud.animals_done_button.text == "Tamam", "animal menu: " + Game.shown_character_id())
	_hud.close_overlay()

	_hud._open_overlay("shop")
	for accs: bool in [false, true]:
		_hud._show_shop_page(accs)
		var wrong: Array[String] = []
		for i in _hud._shop_goods().size():
			_hud._step_hat(1)
			var text: String = _hud.hat_action_button.text
			if not text in ["Tak", "Çıkar", "Takılı"] or not _hud.hat_price_label.text in ["Senin", "Şu an böylesin"]:
				wrong.append("%s: %s / %s" % [_hud.hat_name_label.text, text, _hud.hat_price_label.text])
		_check(wrong.is_empty(), "wardrobe %s: only choose and wear %s" % ["accessories" if accs else "hats", wrong])
		_hud._step_hat(1)
		_hud._hat_action()
		await _wait(0.8)
		await _shot("wardrobe_accessories" if accs else "wardrobe_hats")
		# The last page of the list: the album rewards.
		while _hud._shop_goods()[_hud._hat_shown].id != ("medal" if accs else "nest"):
			_hud._step_hat(1)
		await _wait(0.6)
		await _shot("wardrobe_accessory_medal" if accs else "wardrobe_hat_nest")
	_hud.close_overlay()

	_hud._open_overlay("album")
	await _wait(0.6)
	_check(not _hud.album_view._reward.get_parent().visible, "album: no reward to wait for")
	await _shot("album")
	_hud.close_overlay()

	Game.enter_hub()
	await _wait(1.5)
	main = get_tree().current_scene
	_hud = main.get_node("Hud")
	var hub: Node3D = main.get_node("Level")
	var dances: CanvasLayer = main.find_child("DanceHud", true, false)
	dances.toggle()
	await _wait(0.6)
	_check(dances.cards.all(func(card: Node) -> bool: return not card.get_node("Lock").visible), "dance choice: no lock")
	await _shot("dances")
	dances.toggle()
	for i in hub.portals.size():
		var gate: Node3D = hub.portals[i]
		_check(gate._open, "gate open: " + gate.entry.id)
		Game.player.global_position = gate.to_global(Vector3(0, 0.05, 4.4))
		Game.player.global_rotation.y = gate.global_rotation.y
		Game.player.reset_physics_interpolation()
		Game.recentre_requested.emit()
		await _wait(1.5)
		_check(_hud.gate_hint.text == "Girmek için halkada bekle" and _hud.brave_view.gate_button.visible,
				"gate card: %s" % gate.entry.id)
		await _shot("gate_" + gate.entry.id)
	main.queue_free()
	await _wait(0.2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _shot(name: String) -> void:
	if _folder == "":
		return
	await _wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, name])
	print("  picture %s/%s.png" % [_folder, name])
