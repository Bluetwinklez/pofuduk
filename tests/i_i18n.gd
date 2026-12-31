extends Node
## Turkish and English: the table, texts in the code that are missing from it, the setting (device
## rule, saving, old saves) and the real game switched on every screen, with room for every text.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/i_i18n.tscn

const I18n := preload("res://scripts/i18n.gd")
const Hud := preload("res://scripts/hud.gd")
const Goals := preload("res://scripts/goals.gd")
const Talk := preload("res://scripts/things/hub_talk.gd")
const Portal := preload("res://scripts/things/level_portal.gd")
## Inner width of the village notice board and of a paper on the goal board (their local metres).
const NOTICE_WIDTH := 3.3
const PAPER_WIDTH := 3.16
## Free space that must stay between a text (with its outline) and the edge of its board, per side.
const SIGN_MARGIN := 0.05
const TURKISH := "[çÇğĞıİöÖşŞüÜâ]"
## Turkish in the code on purpose: the name of a language on its own button.
const SAME_IN_BOTH: Array[String] = ["aeıioöuü", "Türkçe"]

var _fails := 0
var _main: Node


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(844, 390)
	var file := FileAccess.get_file_as_string(Game.SAVE_PATH) if FileAccess.file_exists(Game.SAVE_PATH) else ""
	var saved := Game.save.duplicate(true)
	_table()
	_code()
	_setting()
	await _game()
	await _village()
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	if file != "":
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(file)
	else:
		Game.erase_save_files()
	print("RESULT i_i18n: %d keys, %s" % [I18n.EN.size(), "all ok" if _fails == 0 else "%d FAILED" % _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])


func _regex(pattern: String) -> RegEx:
	return RegEx.create_from_string(pattern)


# --- The table ----------------------------------------------------------------------------------

func _placeholders(text: String) -> Array:
	return _regex("%[0-9.]*[a-z]").search_all(text.replace("%%", "")).map(func(m: RegExMatch) -> String: return m.get_string())


func _table() -> void:
	print("[table]")
	var bad: Array[String] = []
	TranslationServer.set_locale("tr")
	for key: String in I18n.EN:
		if key.strip_edges() == "" or TranslationServer.translate(key) != key:
			bad.append("tr: " + key)
	TranslationServer.set_locale("en")
	for key: String in I18n.EN:
		var english: String = I18n.EN[key]
		if english.strip_edges() == "" or TranslationServer.translate(key) != english:
			bad.append("en: " + key)
		if _placeholders(key) != _placeholders(english) or key.count("%%") != english.count("%%"):
			bad.append("placeholders: " + key)
		if key.ends_with("★") != english.ends_with("★"):
			bad.append("star: " + key)
		if _regex(TURKISH).search(english):
			bad.append("Turkish letters: " + english)
	_check(I18n.EN.size() > 150 and bad.is_empty(), "every key has both languages, same placeholders %s" % [bad])
	Game.apply_language()


## Every quoted text with a Turkish letter in the scripts, every tr("...") and the text tables.
func _code() -> void:
	print("[code]")
	var missing: Array[String] = []
	var count := 0
	var quoted := _regex("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path in _scripts("res://scripts"):
		if path.ends_with("i18n.gd"):
			continue
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			var code := line.split(" ## ")[0]
			for found in quoted.search_all(code):
				var text := found.get_string(1)
				var asked := code.substr(0, found.get_start()).ends_with("tr(")
				if text in SAME_IN_BOTH or not (asked or _regex(TURKISH).search(text)):
					continue
				count += 1
				if not I18n.EN.has(text):
					missing.append("%s: %s" % [path.get_file(), text])
	_check(count > 150 and missing.is_empty(), "%d texts in the code are in the table %s" % [count, missing])
	var words: Array[String] = [Game.HUB.name, Talk.THANKS]
	for list: Array in [Game.CHARACTERS, Game.LEVELS, Game.HATS, Game.ACCS, Game.WEAR]:
		for entry: Dictionary in list:
			words.append(entry.name)
	for entry in Goals.POOL:
		words.append(entry.task)
	for info: Dictionary in Hud.STEPS.values() + Hud.COMFORT_STEPS.values() + Hud.CHOICES.values() + Hud.Rows.ACTIONS.values() + Hud.Rows.PAGES:
		words.append(info.name)
		words.append_array(info.get("values", []))
	for move: Array in Hud.MOVES:
		words.append(move[1])
		for badge: Array in move[0]:
			words.append(badge[0])
	for entry: Dictionary in Game.LEVELS:
		for hint: Array in load(entry.script).HINTS:
			words.append(hint[2])
	words.append_array(Game.STAR_NAMES)
	words.append_array(Hud.TOGGLES.values())
	words.append_array(Hud.Rows.NOTES.values())
	words.append_array(Hud.MEDAL_NAMES.slice(1))
	words.append_array(Talk.MEDALS.slice(1))
	words.append_array(Talk.HOME.values())
	missing = words.filter(func(word: String) -> bool: return not I18n.EN.has(word) and not word.is_valid_int())
	_check(words.size() > 100 and missing.is_empty(), "%d names, tasks, hints and lines are in the table %s" % [words.size(), missing])


func _scripts(folder: String) -> Array[String]:
	var out: Array[String] = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			out.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(name)))
	return out


# --- The setting --------------------------------------------------------------------------------

func _setting() -> void:
	print("[setting]")
	var wrong: Array[String] = []
	var rule := {"tr": "tr", "tr_TR": "tr", "tr-CY": "tr", "TR": "tr", "tr_Latn_TR": "tr", "en_US": "en", "de_DE": "en", "az": "en", "trv_TW": "en", "": "en"}
	for locale: String in rule:
		if I18n.device_language(locale) != rule[locale]:
			wrong.append(locale)
	_check(wrong.is_empty(), "Turkish devices get Turkish, all others English %s" % [wrong])
	for locale: String in ["tr_TR", "fr_FR"]:
		Game.device_locale = locale
		Game.save.language = "en"
		Game._save()
		# A save from before the setting existed.
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
		old.erase("language")
		old.bank = 77
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(old))
		Game.save.language = ""
		Game.save.bank = 0
		Game._load()
		Game.apply_language()
		_check(Game.save.bank == 77 and Game.language() == rule.get(locale, "en") and TranslationServer.get_locale() == Game.language(), "old save on a %s device: %s" % [locale, Game.language()])
	Game.set_setting("language", "tr")
	var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	_check(stored.language == "tr" and Game.language() == "tr" and Game.tr("Oyna") == "Oyna", "choice wins over the device and is saved")
	Game.save.language = ""
	Game._load()
	_check(Game.language() == "tr", "choice comes back")
	Game.set_setting("language", "xx")
	_check(Game.save.language == "" and Game.language() == "en", "unknown language: as the device")


# --- The game -----------------------------------------------------------------------------------

func _open(hub: bool) -> CanvasLayer:
	Game.save.merge({"level": "meadow", "character": "chick", "hat": "", "hats": ["cap"], "face": "", "neck": "", "back": "", "accs": [], "bank": 65,
		"hub_coins": 0, "goals": {}, "level_coins": {"meadow": [57, 94]}, "hub_party": true, "muted": true}, true)
	Game.save.levels = {"meadow": {"best_time": 100.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 3}}
	Game.in_hub = hub
	Game.set_setting("language", "tr")
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	await _frames(20)
	return _main.get_node("Hud")


func _game() -> void:
	print("[title and level]")
	var hud: CanvasLayer = await _open(false)
	await _switch(hud, "title", {"Oyna": "Play", "Çayır Adaları": "Meadow Islands", "Civciv": "Chick", "En iyi: 01:40.0  •  Gümüş": "Best: 01:40.0  •  Silver",
			"Gardırop": "Outfits", "Albüm": "Album", "Nasıl oynanır?": "How to play", "Ayarlar": "Settings", "Harita": "Map"})
	_check(hud._title_name.text == "Pawhop" and hud._title_name.is_visible_in_tree(), "the name is live text")
	for name: String in ["Pawho", "Pofuduklarım"]:
		hud._title_name.text = name
		hud._lay_title()
		await _frames(2)
		_check(hud._title_name.get_minimum_size().x <= hud.title_top.size.x * 0.81, "the emblem fits " + name)
	hud._title_name.text = "Pawhop"
	hud._lay_title()
	Game.set_character("penguin")
	await _switch(hud, "title, locked animal", {"Kilitli": "Locked", "Penguen": "Penguin", "4 hazine daha": "4 more to find"})
	Game.set_character("chick")
	hud._open_overlay("shop")
	for slot: String in Game.WEAR_SLOTS:
		hud.wardrobe.turn_to(slot)
		await _switch(hud, "wardrobe " + slot, {"Yok": "None", "Hepsini çıkar": "Take all off"})
	hud.close_overlay()
	# With the buttons of the setting itself.
	hud._open_overlay("settings")
	await _frames(3)
	var before := _texts(hud)
	hud.language_buttons.en.pressed.emit()
	await _frames(3)
	_check(Game.save.language == "en" and _shown(hud.settings_general_tab) == "Game" and hud.language_buttons.en.theme_type_variation == &"ChoiceOn", "English button")
	hud.language_buttons.tr.pressed.emit()
	await _frames(3)
	_check(Game.save.language == "tr" and _texts(hud) == before and hud.language_buttons.tr.theme_type_variation == &"ChoiceOn", "Türkçe button")
	await _switch(hud, "settings, game", {"Oyun hızı": "Game speed", "%85": "85%", "Açık": "On"})
	hud.settings_view.show_row("button_size")
	await _switch(hud, "settings, controls", {"Düğme görünürlüğü": "Button opacity", "Soluk": "Faint"})
	hud.settings_view.show_row("sensitivity")
	await _switch(hud, "settings, camera", {"Kamera hızı": "Camera speed", "Uzak": "Far"})
	hud.settings_view.show_row("quality")
	await _switch(hud, "settings, picture", {"Kare sınırı": "Frame limit", "En çok": "Max"})
	hud.settings_view.show_row("music")
	await _switch(hud, "settings, sound", {"Müzik": "Music", "%100": "100%"})
	hud.settings_view.show_row("reset_all")
	await _switch(hud, "settings, data", {"İlerlemeyi sil": "Delete progress"})
	hud.settings_action("erase_progress")
	await _switch(hud, "delete progress", {"Vazgeç": "Cancel"})
	hud.close_overlay()
	hud.settings_view.show_row("place_buttons")
	hud.settings_action("place_buttons")
	await _switch(hud, "moving the buttons", {"Geri al": "Undo", "Zıpla": "Jump"})
	hud.close_overlay()
	hud.close_overlay()
	hud._open_overlay("help")
	await _switch(hud, "how to play", {"Zıpla": "Jump", "Basılı tutarsan daha yükseğe zıplarsın.": "Hold it to jump higher."})
	hud.close_overlay()
	Game.start_level()
	await _frames(5)
	await _switch(hud, "playing", {"Vur": "Hit"})
	var gate: Label3D
	for label: Label3D in _main.get_node("Level").find_children("*", "Label3D", true, false):
		if label.text.begins_with("Arkadaş"):
			gate = label
	_check(gate != null and gate.text == "Arkadaş 0/3", "gate sign in Turkish")
	Game.set_setting("language", "en")
	_check(gate.text == "Friends 0/3", "gate sign in English")
	for i in 40:  # let the hints of the start pass
		hud._toast_queue.clear()
		hud._toast_left = 0.0
	hud.toast_panel.visible = false
	Game.toast.emit("Bütün arkadaşlar kurtuldu! ★")
	_check(hud.toast_label.text == "All your friends are free!" and hud.toast_star.visible, "toast in English: " + hud.toast_label.text)
	Game.falls = Game.SKIP_FALLS
	Game.assist_changed.emit()
	await _frames(3)
	var offer: Button = hud.root.get_node("Assist").button
	_check(offer.is_visible_in_tree() and offer.text.begins_with("Skip ahead"), "offer: " + offer.text)
	Game.set_setting("language", "tr")
	await _switch(hud, "offer", {"Sonraki noktaya geç": "Skip ahead", "Bu turda altın madalya yok": "No gold medal this run"})
	Game.set_paused(true)
	await _switch(hud, "pause", {"Duraklatıldı": "Paused", "Ses: Kapalı": "Sound: Off", "Gizli hazine: 2/3": "Hidden treasures: 2/3", "Gümüş süreyi geç": "Beat the silver time"})
	Game.set_paused(false)
	Game.time = 90.0
	Game.complete_level()
	await _frames(60)
	await _switch(hud, "result", {"Bölüm tamam!": "Level complete!", "Süre: 01:30.0": "Time: 01:30.0", "Yeni rekor!": "New record!", "Kurtarılan dostlar: 0/5": "Friends freed: 0/5"})
	_main.free()


func _village() -> void:
	print("[village]")
	var hud: CanvasLayer = await _open(true)
	var hub: Node3D = _main.get_node("Level")
	Game.set_process(false)
	hub.set_process(false)
	hud.show_gate("meadow")
	await _switch(hud, "gate card", {"En iyi süre: 01:40.0  •  Gümüş": "Best time: 01:40.0  •  Silver", "2/3   Para 57/94": "2/3   Coins 57/94", "Girmek için halkada bekle": "Wait in the ring to go in"})
	Game.set_paused(true)
	await _switch(hud, "village pause", {"Pawhop Köyü": "Pawhop Village", "Ana menü": "Main menu"})
	Game.set_paused(false)
	var board: Label3D = hub.goal_board.texts
	var turkish := board.text
	var signs: Array = hub.signs.filter(func(sign_label: Label3D) -> bool: return I18n.EN.has(sign_label.text))
	var wide := signs.map(_width)
	var hints := Talk.hints()
	_boards(hub, "Turkish")
	Game.set_setting("language", "en")
	print(board.text.indent("      "))
	_check(board.text.begins_with("Goals\n") and board.text.contains("coins") and not _regex(TURKISH).search(board.text), "goal board in English")
	_check(Talk.hints() != hints and not _regex(TURKISH).search(" ".join(Talk.hints())), "villagers: " + " | ".join(Talk.hints()))
	for level: String in Talk.HOME:
		_check(not _regex(TURKISH).search(" ".join(Talk.lines_of(level, 0))), "friend from %s: %s" % [level, Talk.lines_of(level, 0)[0]])
	var problems: Array[String] = []
	for i in signs.size():
		if _width(signs[i]) > wide[i] + 0.01 or _regex(TURKISH).search(_shown(signs[i])):
			problems.append("%s %.2f > %.2f" % [_shown(signs[i]), _width(signs[i]), wide[i]])
	_check(signs.size() >= 8 and problems.is_empty(), "%d signs in English, none wider than its board %s" % [signs.size(), problems])
	_boards(hub, "English")
	Game.set_setting("language", "tr")
	_check(board.text == turkish and signs.map(_width) == wide, "board and signs back in Turkish")
	Game.set_process(true)
	_main.free()


## Every text that has a board behind it fits on it, in the language shown now.
func _boards(hub: Node3D, language: String) -> void:
	var boards: Array[Array] = []
	for gate: Node in hub.find_children("*", "Node3D", true, false):
		if gate.get_script() == Portal:
			boards.append([gate.get_node("NameLabel"), Portal.BOARD_WIDTH * Portal.SIZE * gate.get("sign_scale")])
	for label: Label3D in hub.get_node("Board").get_children():
		boards.append([label, NOTICE_WIDTH])
	boards.append([hub.goal_board.texts, PAPER_WIDTH])
	var problems: Array[String] = []
	var tightest := INF
	for pair: Array in boards:
		var label: Label3D = pair[0]
		var widest := 0.0
		for line in _shown(label).split("\n"):
			widest = maxf(widest, ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x)
		var margin: float = (pair[1] - (widest + 2.0 * label.outline_size) * label.pixel_size) * 0.5
		tightest = minf(tightest, margin)
		if margin < SIGN_MARGIN:
			problems.append("%s margin %.2f" % [_shown(label).get_slice("\n", 0), margin])
	_check(boards.size() >= Game.LEVELS.size() + 4 and problems.is_empty(), "%d texts on boards fit in %s, tightest margin %.3f m %s" % [boards.size(), language, tightest, problems])


func _width(label: Label3D) -> float:
	return ThemeDB.fallback_font.get_string_size(_shown(label), HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size


## Turkish -> English -> Turkish on what is on screen. `pairs`: texts that must be there.
func _switch(hud: CanvasLayer, what: String, pairs: Dictionary) -> void:
	await _frames(3)
	var problems := _room(hud)
	var turkish := _texts(hud)
	Game.set_setting("language", "en")
	await _frames(3)
	problems.append_array(_room(hud))
	var english := _texts(hud)
	Game.set_setting("language", "tr")
	await _frames(3)
	if _texts(hud) != turkish:
		problems.append("not restored")
	if turkish == english:
		problems.append("nothing changed")
	for text in english:
		if _regex(TURKISH).search(text) and not text in SAME_IN_BOTH:
			problems.append("still Turkish: " + text)
	for text in turkish:
		if I18n.EN.has(text) and I18n.EN[text] != text and text in english and not text in I18n.EN.values():
			problems.append("not translated: " + text)
	for text: String in pairs:
		if not text in turkish:
			problems.append("missing: " + text)
		if not pairs[text] in english:
			problems.append("missing: " + pairs[text])
	_check(turkish.size() > 1 and problems.is_empty(), "%s: %d texts %s" % [what, turkish.size(), problems])


func _shown(node: Node) -> String:
	return node.atr(node.text)


func _visible_texts(hud: CanvasLayer) -> Array[Control]:
	var out: Array[Control] = []
	for node: Control in hud.root.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and node.is_visible_in_tree() and node.text != "" and not hud.toast_panel.is_ancestor_of(node):
			out.append(node)
	return out


func _texts(hud: CanvasLayer) -> Array[String]:
	var out: Array[String] = []
	for node in _visible_texts(hud):
		out.append(_shown(node))
	return out


## Buttons that a text makes wider than planned, texts outside the screen or cut off.
func _room(hud: CanvasLayer) -> Array[String]:
	var out: Array[String] = []
	var view: Rect2 = hud.get_viewport().get_visible_rect().grow(0.5)
	for node in _visible_texts(hud):
		if node is Button and node.get_combined_minimum_size().x > node.custom_minimum_size.x + 0.5:
			out.append("too wide: %s (%.0f in %.0f)" % [_shown(node), node.get_combined_minimum_size().x, node.custom_minimum_size.x])
		if node is Button and hud.title_screen.is_ancestor_of(node) and (node.clip_text or node.get_minimum_size().y > node.size.y + 0.5):
			out.append("title button clipped: " + _shown(node))
		if node is Label and (node.get_minimum_size().x > node.size.x + 0.5 or node.get_visible_line_count() < node.get_line_count()):
			out.append("cut: " + _shown(node))
		if node is Label and node.autowrap_mode != TextServer.AUTOWRAP_OFF and node.get_line_count() * node.get_line_height() > node.size.y + 0.5:
			out.append("too many lines: " + _shown(node))
		if not hud.wardrobe.scroll.is_ancestor_of(node) and not view.encloses(node.get_global_rect()):
			out.append("outside: " + _shown(node))
	return out


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
