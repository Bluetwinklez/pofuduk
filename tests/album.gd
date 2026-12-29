extends Node3D
## The sticker album (scripts/album.gd): old and damaged saves, winning, the messages, what a full
## page gives, that it is never sold, the pages, and what "erase progress" leaves.
## With a window it saves pictures of the pages and of the things to wear to build/shots/photo/:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/album.tscn

const Album := preload("res://scripts/album.gd")
const Challenges := preload("res://scripts/things/challenge_list.gd")
const Dances := preload("res://scripts/things/dance_list.gd")
const I18n := preload("res://scripts/i18n.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const RewardWear := preload("res://scripts/things/reward_wear.gd")
const StickerArt := preload("res://scripts/ui/sticker_art.gd")
const Store := preload("res://scripts/photo_store.gd")
const FOLDER := "res://build/shots/photo/"
const AFTER := &"album_test"  ## set while the scene is loaded again by erase_progress()

var _fails := 0
var _main: Node3D
var _hud: CanvasLayer
var _told: Array[String] = []


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.has_meta(AFTER):
		_after_erasing()
		return
	var saved := Game.save.duplicate(true)
	Game.toast.connect(_note)
	Game.save.merge({"quality": 1, "reduce_motion": false, "language": "tr", "muted": true}, true)
	_fresh()
	Game.apply_settings()
	if DisplayServer.get_name() == "headless":
		_list()
		_old_saves()
		await _winning()
		await _boss()
		_rewards()
		await _pages()
		_erase(saved)
		return
	await _pictures()
	_finish(saved)


func _note(text: String) -> void:
	_told.append(text)


func _finish(saved: Dictionary) -> void:
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT album: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _fresh() -> void:
	Game.save.merge({"levels": {}, "level": "meadow", "album": {}, "hub_coins": 0, "goals": {}, "challenges": {}, "level_coins": {},
		"hub_party": false, "hat": "", "face": "", "neck": "", "back": "", "hats": [], "accs": [], "bank": 0, "character": "fox"}, true)


## A save in which everything has been reached.
func _everything() -> void:
	_fresh()
	for level in Game.LEVELS:
		Game.save.levels[level.id] = {"best_time": 20.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
		Game.save.level_coins[level.id] = [90, 90]
		Game.save.challenges[level.id] = {}
		for one: Dictionary in Challenges.of(level.id):
			Game.save.challenges[level.id][one.id] = 1.0
	Game.save.hub_coins = (1 << 20) - 1
	Game.save.hub_party = true
	Game.save.goals = {"done": 12}


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _open(place: String, at_title := false) -> void:
	Game.in_hub = place == "hub"
	Game.skip_title = not at_title
	if place != "hub":
		Game.save.level = place
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	await _ticks(60)


func _close() -> void:
	get_tree().paused = false
	_main.queue_free()
	await _ticks(3)
	Game.reset_run()


func _list() -> void:
	print("[what is in it]")
	var ids := {}
	var words: Array[String] = []
	for i in Album.PAGES.size():
		var page: Dictionary = Album.PAGES[i]
		_check(page.stickers.size() == (6 if i in [0, 1] else 5), "%s: expected sticker count" % page.name)
		words.append(page.name)
	for sticker in Album.all():
		ids[sticker.id] = true
		words.append_array([sticker.name, sticker.task])
		_check(StickerArt.LOOKS.has(sticker.id), "%s has a picture" % sticker.id)
	for one: Dictionary in Album.wear("hat") + Album.wear("acc"):
		words.append(one.name)
		_check(Game.HATS.all(func(hat: Dictionary) -> bool: return hat.id != one.id) and Game.ACCS.all(func(acc: Dictionary) -> bool: return acc.id != one.id), "%s is not sold" % one.id)
	_check(ids.size() == 32, "%d stickers, each once" % ids.size())
	var missing := words.filter(func(word: String) -> bool: return not I18n.EN.has(word))
	_check(missing.is_empty(), "every text has its English one %s" % [missing])
	_check(Album.earns(["snow", "forest", "desert", "sky", "lantern"], "dance", "sit"), "the old album still grants the same dance")
	var given: Array = Album.PAGES.map(func(page: Dictionary) -> Array: return page.reward)
	for dance in Dances.LIST:
		_check(dance.free != (["dance", dance.id] in given), "%s: free or in the album" % dance.id)
	_check(Dances.LIST.filter(func(dance: Dictionary) -> bool: return dance.free).size() == 2, "two dances are free")
	for i in Album.PAGES.size():
		_check(Album.reward_name(i) != "", "page %d gives %s" % [i + 1, Album.reward_name(i)])
	var total := 0
	for level in Game.LEVELS:
		total += Challenges.of(level.id).size()
	_check(total == 17 and Album.entry("challenge_13").need == total and Album.entry("treasure_18").need == Game.max_treasures()
			and Album.entry("animals").need == Game.CHARACTERS.size() and Album.entry("friends_6").need == Game.LEVELS.size()
			and Album.entry("village_20").need == Game.goals.VILLAGE_COINS, "the highest numbers can be reached")


func _old_saves() -> void:
	print("[old and damaged saves]")
	var album: Node = Game.album
	_told.clear()
	album.check(true)
	_check(album.won().is_empty(), "a new player has none")
	Game.save.levels = {"meadow": {"best_time": 60.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 5}, "snow": {"done": true}}
	Game.save.hub_coins = 0x3ff
	album.check(true)
	_check(album.won() == (["meadow", "friend", "treasure", "snow", "friends_1", "village_10", "silver"] as Array[String]), "an old save: %s" % [album.won()])
	_check(_told.is_empty() and album._late.is_empty(), "put in without a word")
	Game.save.levels = {}
	album.check(true)
	_check(album.has("snow"), "a sticker stays")
	Game.save.hub_coins = 0
	for broken: Variant in [{"won": 5}, {"won": {"a": 1}}, {"won": [3, null, ["x"], "nothing"]}, {"wrong": true}, {}]:
		Game.save.album = broken
		album.check(true)
		_check(album.won().is_empty() and not album.has_reward("dance", "twirl"), "damaged: %s" % [broken])
	Game.save.album = {"won": ["meadow", "meadow", 7, "gone"]}
	_check(album.won() == (["meadow"] as Array[String]), "only known ones, each once")
	for text: String in ['{"album": [1, 2], "bank": 12}', '{"album": "x", "bank": 12}', '{"bank": 12}', '{"album": null, "bank": 12}']:
		_fresh()
		var file := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		Game._load()
		_check(Game.save.album is Dictionary and album.won().is_empty() and Game.bank() == 12, "file with %s" % text)
	_everything()
	album.check(true)
	_check(album.won().size() == Album.all().size() - 2, "all but photo and dance from the save: %d" % album.won().size())
	_fresh()


func _winning() -> void:
	print("[winning one]")
	await _open("meadow")
	_told.clear()
	Game.photo_taken.emit()
	Game.photo_taken.emit()
	await _ticks(2)
	_check(Game.album.has("photo") and _told.size() == 1 and "İlk fotoğraf" in _told[0], "the first photo: %s" % [_told])
	_check(Game._read_save(Game.SAVE_PATH).album.won == ["photo"], "saved at once")
	_told.clear()
	Game.set_paused(true)
	Game.album.win("dance")
	await _ticks(5)
	_check(_told.is_empty(), "no message under the pause menu")
	Game.set_paused(false)
	await _ticks(3)
	_check(_told.size() == 1, "it comes with the game")
	_told.clear()
	Game.collect_treasure(0)
	await _ticks(120)
	_check(Game.album.has("treasure") and _told.filter(func(text: String) -> bool: return "★" in text).size() == 1, "a treasure is seen in the save: %s" % [_told])
	_told.clear()
	Game.friends_total = 5
	Game.friends_rescued = 5
	Game.time = 1.0
	Game.complete_level()
	await _ticks(10)
	_check(Game.album.has("gold") and Game.album.has("friends_1") and _told.is_empty(), "the result screen is not covered")
	_check(Game.album.page_full(0) and Dances.owned("twirl") and not Dances.owned("sit"), "the first page is full: twirl")
	await _close()
	await _open("meadow")
	await _ticks(5)
	_told = _told.filter(func(text: String) -> bool: return "★" in text)  # not the hint of the level
	_check(_told.size() == 2 and "yeni" in _told[0] and "Fırıl fırıl" in _told[1], "told in the next run: %s" % [_told])
	await _close()


func _boss() -> void:
	print("[the big beetle]")
	_fresh()
	await _open("forest")
	for node in _main.find_children("*", "CharacterBody3D", true, false):
		if node.has_signal("beaten"):
			node.beaten.emit()
	_check(Game.album.has("boss") and not Game.album.has("forest"), "counts when it is beaten")
	await _close()


func _rewards() -> void:
	print("[what the pages give]")
	_fresh()
	Game.save.bank = 9999
	_check(not Game.owns_hat("nest") and not Game.owns_acc("medal"), "not there at first")
	_check(not Game.buy_hat("nest") and not Game.buy_acc("medal") and Game.bank() == 9999 and Game.save.hats.is_empty(), "never sold")
	Game.set_hat("nest")
	Game.set_acc("medal")
	_check(Game.hat_id() == "" and Game.acc_id() == "", "not worn either")
	_everything()
	Game.album.check(true)
	Game.album.win("photo")
	Game.album.win("dance")
	_check(Game.album.won().size() == 32, "a full album")
	Game.set_hat("nest")
	Game.set_acc("medal")
	_check(Game.hat_id() == "nest" and Game.acc_id() == "medal", "worn")
	for dance in Dances.LIST:
		_check(Dances.owned(dance.id), "%s is there" % dance.id)
	for model_name in RewardWear.NAMES:
		var mesh := PlayerModel.model(model_name)
		var triangles: int = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if mesh else 0
		_check(mesh != null and mesh.get_surface_count() == 1 and triangles <= {"hat_nest": 648, "acc_medal": 553}[model_name], "%s: %d triangles, one draw call" % [model_name, triangles])
	for one in Game.CHARACTERS:
		var model := PlayerModel.build(one.id, "nest", "medal")
		_check(model.find_child("Hat", true, false) != null and model.find_child("Acc", true, false) != null, "%s wears both" % one.id)
		model.free()


func _pages() -> void:
	print("[the pages]")
	_fresh()
	await _open("meadow", true)
	_check(_hud.album_button.is_visible_in_tree(), "a button on the title")
	_hud.album_button.pressed.emit()
	await _ticks(3)
	var view: RefCounted = _hud.album_view
	_check(view.screen.visible and not _hud.title_screen.visible, "the album opens")
	for i in 5:
		view.next_button.pressed.emit()
	_check(view.page == 5, "to the last page")
	view.next_button.pressed.emit()
	_check(view.page == 0, "and round again")
	view.next_button.pressed.emit()
	_check(view.stickers[5].visible and view._arts[5].id == "cave", "sixth travel sticker is reachable")
	view.choose(5)
	_check("Kristal Mağara" in view._task.text, "cave sticker has its own task")
	view.prev_button.pressed.emit()
	_check(view.stickers[5].visible and view._arts[5].id == "palm", "island sticker is reachable")
	view.prev_button.pressed.emit()
	_check(not view.stickers[5].visible, "shorter pages keep five buttons")
	view.next_button.pressed.emit()
	view.choose(4)
	_check("İpucu" in view._task.text and view._names[4].text == "Sürpriz", "a hidden one shows a hint: %s" % view._task.text)
	var long: Array[String] = []
	# A page of six has narrower buttons and a smaller font: measure each name on its own page.
	for number in Album.PAGES.size():
		for i: int in view._names.size():
			if not view.stickers[i].visible:
				continue
			var label: Label = view._names[i]
			var font: Font = label.get_theme_font("font")
			var sticker: Dictionary = Album.PAGES[view.page].stickers[i]
			# At 13 points a name may take two lines; no word is broken and nothing is cut off.
			var size: int = label.get_theme_font_size("font_size")
			var spacing: int = label.get_theme_constant("line_spacing")
			for text: String in [sticker.name, I18n.EN[sticker.name]]:
				var lines := 1
				var line := ""
				var wide := false
				for word: String in text.split(" "):
					var next: String = word if line.is_empty() else line + " " + word
					wide = wide or font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > label.size.x
					if font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > label.size.x and not line.is_empty():
						lines += 1
						line = word
					else:
						line = next
				if wide or size < 25 or lines * font.get_height(size) + (lines - 1) * spacing > label.size.y + 0.5:
					long.append(text)
		view.turn(1)
	_check(long.is_empty(), "every name fits on its button %s" % [long])
	view.photos_button.pressed.emit()
	await _ticks(3)
	_check(_hud.photo_page.screen.visible and not view.screen.visible, "the photos from here")
	_hud.close_overlay()
	await _ticks(3)
	_check(view.screen.visible, "and back to the album")
	_hud.close_overlay()
	await _ticks(3)
	_check(_hud.title_screen.visible and not view.screen.visible, "and back to the title")
	await _close()
	await _open("meadow")
	Game.set_paused(true)
	await _ticks(3)
	var time: float = Game.time
	_hud.pause_album_button.pressed.emit()
	await _ticks(30)
	_check(view != _hud.album_view and _hud.album_view.screen.visible and Game.time == time, "from the pause; the clock stands")
	_hud.close_overlay()
	await _ticks(3)
	_check(_hud.pause_screen.visible, "and back to the pause")
	Game.set_paused(false)
	_hud._open_overlay("shop")
	var nest: Button = _hud.wardrobe.cell_for("nest")
	_check(nest != null and nest.tooltip_text == "Kuş Yuvası\nKilitli", "the nest is listed as an album reward")
	await _close()


func _erase(saved: Dictionary) -> void:
	print("[erase progress]")
	_everything()
	Game.album.check(true)
	Game.save.hat = "nest"
	Game.save.sensitivity = 1.4
	Store.keep(Image.create(320, 180, false, Image.FORMAT_RGB8))
	Game.set_meta(AFTER, {"saved": saved, "fails": _fails})
	Game.erase_progress()  # loads this scene again


func _after_erasing() -> void:
	var before: Dictionary = Game.get_meta(AFTER)
	Game.remove_meta(AFTER)
	_fails = before.fails
	_check(Game.album.won().is_empty() and not Game.album.has_reward("hat", "nest") and Game.hat_id() == "", "the album is empty again")
	_check(is_equal_approx(Game.save.sensitivity, 1.4), "the settings stay")
	_check(Store.list().size() == 1, "the photos stay")
	for number in Store.list():
		Store.forget(number)
	DirAccess.remove_absolute(Store.folder)
	_finish(before.saved)


# --- Pictures ---

func _shoot(file: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + file + ".png")


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_everything()
	Game.album.check(true)
	Game.album.win("photo")
	Game.album.win("dance")
	Game.save.hat = "nest"
	Game.save.neck = "medal"
	await _open("meadow", true)
	await get_tree().create_timer(2.0).timeout
	await _shoot("album_title_full")
	for owned: bool in [true, false]:
		var album: Dictionary = Game.save.album
		if not owned:
			Game.save.album = {}
			Game.save.hat = ""
			Game.save.neck = ""
		_hud._open_overlay("shop")
		for slot: String in ["head", "neck"]:
			_hud.wardrobe.turn_to(slot)
			await _ticks(3)
			_hud.wardrobe.cell_for("medal" if slot == "neck" else "nest").grab_focus()
			await get_tree().create_timer(0.6).timeout
			await _shoot("shop_%s_%s" % [slot, "owned" if owned else "locked"])
		_hud.close_overlay()
		Game.save.album = album
	Game.save.hat = "nest"
	Game.save.neck = "medal"
	_hud._open_overlay("album")
	for i in 6:
		await get_tree().create_timer(0.5).timeout
		await _shoot("album_full_%d" % (i + 1))
		_hud.album_view.turn(1)
	_hud.close_overlay()
	await _close()
	await _open("meadow")
	for one in Game.CHARACTERS:
		Game.set_character(one.id)
		Game.hat_changed.emit("nest")
		await get_tree().create_timer(0.4).timeout
		Game.set_paused(true)
		_hud.open_photo()
		await get_tree().create_timer(0.6).timeout
		_hud.photo_view._controls.visible = false
		_hud._toast_queue.clear()
		_hud._toast_holder.visible = false
		await _shoot("worn_" + one.id)
		_hud.photo_view._controls.visible = true
		_hud.close_overlay()
		Game.set_paused(false)
	await _close()

	_fresh()
	Game.save.levels = {"meadow": {"best_time": 60.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 5}, "snow": {"done": true}, "desert": {"done": true}}
	Game.save.hub_coins = 0x3ff
	Game.album.check(true)
	for language: String in ["tr", "en"]:
		Game.save.language = language
		Game.apply_language()
		for screen: Vector2i in [Vector2i(844, 390), Vector2i(1024, 768), Vector2i(390, 844)]:
			get_window().size = screen
			var ending := "_%dx%d_%s" % [screen.x, screen.y, language]
			await _open("meadow", true)
			await get_tree().create_timer(1.0).timeout
			await _shoot("album_title" + ending)
			_hud._open_overlay("album")
			for i in 6:
				_hud.album_view.choose(2 if i != 4 else 4)
				await get_tree().create_timer(0.4).timeout
				if i in [0, 2, 4]:
					await _shoot("album_%d%s" % [i + 1, ending])
				_hud.album_view.turn(1)
			_hud.close_overlay()
			await _close()
			await _open("meadow")
			Game.album.win("photo")
			while not _hud.toast_star.is_visible_in_tree():
				await get_tree().process_frame
			await get_tree().create_timer(0.5).timeout
			await _shoot("album_toast" + ending)
			Game.save.album = {}
			Game.album.check(true)
			Game.set_paused(true)
			await get_tree().create_timer(0.4).timeout
			await _shoot("album_pause" + ending)
			await _close()
	get_window().size = Vector2i(844, 390)
	Game.save.language = "tr"
	Game.apply_language()
