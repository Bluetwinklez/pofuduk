extends CanvasLayer
## HUD, title screen, pause menu, settings, hat shop, animal picker, how-to page, gate card, result
## screen, toasts and damage flash. One look for all of them: see _make_theme.
## Everything lives under one root Control that is scaled up in portrait.

const TouchControlsScript := preload("res://scripts/touch_controls.gd")
const Icons := preload("res://scripts/icons.gd")
const Look := preload("res://scripts/look.gd")
const AssistScript := preload("res://scripts/assist.gd")
const I18n := preload("res://scripts/i18n.gd")
const Motion := preload("res://scripts/motion.gd")
const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const HeartRow := preload("res://scripts/ui/heart_row.gd")
const MainGlow := preload("res://scripts/ui/main_glow.gd")
const ConfirmCard := preload("res://scripts/ui/confirm_card.gd")
const WardrobeView := preload("res://scripts/ui/wardrobe_view.gd")
const AlbumView := preload("res://scripts/ui/album_view.gd")
const PhotoPage := preload("res://scripts/ui/photo_page.gd")
const PhotoView := preload("res://scripts/ui/photo_view.gd")
const PlaceView := preload("res://scripts/ui/place_view.gd")
const ResultShow := preload("res://scripts/ui/result_show.gd")
const Rows := preload("res://scripts/ui/setting_rows.gd")
const SegmentBar := preload("res://scripts/ui/segment_bar.gd")
const SettingsView := preload("res://scripts/ui/settings_view.gd")
const Brave := preload("res://scripts/brave.gd")
const BraveView := preload("res://scripts/ui/brave_view.gd")
const Art := preload("res://scripts/ui/menu_art.gd")
const Island := preload("res://scripts/ui/map_island.gd")
const SaveCodeView := preload("res://scripts/ui/save_code_view.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")
const WaitSign := preload("res://scripts/ui/wait_sign.gd")
const FocusLook := preload("res://scripts/ui/focus_look.gd")
const WorldMapView := preload("res://scripts/ui/world_map_view.gd")
const RewardChest := preload("res://scripts/ui/reward_chest.gd")
## On a button of the title while the world it needs is still being built.
const WAIT_TEXT := "Hazırlanıyor…"

const MARGIN := 24.0
## Room left and right for phone notches and rounded corners.
const SIDE := 60.0
## Part of the notch and home indicator room that the margins above already cover.
const SAFE_SIDE := SIDE - 7.0
const SAFE_TOP := 4.0
const SAFE_END := 12.0
const PORTRAIT_SCALE := 1.6
const TOAST_SECONDS := 2.5
const TOAST_FADE := 0.4
## What the settings are made of, see setting_rows.gd.
const CHOICES := Rows.CHOICES
const TOGGLES := Rows.TOGGLES
const STEPS := Rows.STEPS
const COMFORT_STEPS := Rows.COMFORT_STEPS
const BACK_WIDTH := 332.0
const INK := Tokens.INK
const BLUE := ToyBox.BLUE
## The one accent colour: main buttons, chosen values, highlights.
const ACCENT := ToyBox.YELLOW
const CREAM := Color("fff3b0")
const PRESSED_SCALE := 0.92
const HOVER_SCALE := 1.05
const WIDE_HOVER_SCALE := 1.015
## Smallest text: 11 points on a 844x390 phone (the canvas there is 720 units high).
const MIN_FONT := 21
## The moves on the how-to page: badges (text, colour) and what happens.
const JUMP_COLOR := Tokens.GOLD
const ATTACK_COLOR := Tokens.INK_BLUE
const ROLL_COLOR := Tokens.INK_BLUE
const HAND_COLOR := Tokens.CREAM
const MOVES: Array[Array] = [
	[[["Yürü", HAND_COLOR]], "Sol yarıda parmağını sürükle."],
	[[["Bak", HAND_COLOR]], "Sağ yarıda sürükle, kamera döner."],
	[[["Zıpla", JUMP_COLOR]], "Basılı tutarsan daha yükseğe zıplarsın."],
	[[["Vur", ATTACK_COLOR]], "Kafesleri aç, sandıkları kır, düşmanları kov."],
	[[["Yuvarlan", ROLL_COLOR]], "Hızlan ve alçak yerlerin altından geç."],
	[[["Zıpla", JUMP_COLOR], ["Vur", ATTACK_COLOR]], "Zıpla, sonra havadayken Vur: ileri atıl, geniş boşlukları geç."],
	[[["Zıpla", JUMP_COLOR], ["Yuvarlan", ROLL_COLOR]], "Yere çakıl. Hemen zıplarsan çok yükselirsin."],
	[[["Zıpla", JUMP_COLOR]], "Duvara yaslanınca bas, duvardan sekersin."],
]
const MEDAL_NAMES: Array[String] = ["", "Bronz", "Gümüş", "Altın"]
const MEDAL_COLORS: Array[Color] = [Color(0, 0, 0, 0), Color("eda26b"), Color("c8d1da"), Color("ffc928")]

var root: Control
var touch: Control

var top_bar: Control
## The one strip of paper of the level's counters and acorns.
var run_strip: PanelContainer
var _strip_lines: VBoxContainer
## Hearts, coins, friends and time of a level.
var run_row: Control
var hearts_view: HeartRow
var coin_label: Label
var friends_label: Label
var time_label: Label
var fps_label: Label
var _fps_timer: Timer
var pause_button: Button
## Hidden treasures of this level, three slots under the hearts.
var treasure_view: HBoxContainer
var treasure_slots: Array[TreasureIcon] = []

var toast_panel: PanelContainer
var toast_label: Label

var title_screen: Control
var character_label: Label
var coat_button: Button
var prev_button: Button
var next_button: Button
var play_button: Button
var best_label: Label
var level_label: Label
var level_prev_button: Button
var level_next_button: Button
var lock_icon: LockIcon
var shop_button: Button
var title_hub_button: Button
var settings_button: Button
var title_map_button: Button
## The level's three goal stars on the title screen, and the total over all levels.
var title_stars: Array[StarIcon] = []
var title_treasures: Array[TreasureIcon] = []
var total_treasure_label: Label
## Shown with the name of an animal that still needs treasures.
var character_lock: LockIcon
var character_need: Label
var character_need_row: HBoxContainer
var total_panel: Control
var total_label: Label
## Title parts that are hidden while the title's animal picker is used in the village.
var title_top: Control
var title_controls: Control
var title_picker: Control
var _title_name: Label
var _level_card: Control
var _level_face: Panel
var _island: Island
var _plank: Panel
var _need_face: Panel
var _level_lines: Control  ## what stands on the card of the level, and on that of the animal
var _animal_lines: Control
var animals_heading: Label
var animals_done_button: Button

## Wallet shown in the corner of the title screen and the shop.
var wallet: PanelContainer
var wallet_label: Label

var shop_screen: Control
var wardrobe: WardrobeView
var shop_back_button: Button

var settings_screen: Control
var settings_panel: PanelContainer
var settings_back_button: Button
var pause_settings_button: Button
var unstuck_button: Button
## Tabs, pages and rows of the settings; the page and tab names below are parts of it.
var settings_view: SettingsView
var settings_grid: GridContainer
## Asks before settings or progress are thrown away; the screen for moving the touch buttons.
var brave_view: BraveView
var save_code_view: SaveCodeView
var confirm_card: ConfirmCard
var place_view: PlaceView
## The photo mode (from the pause menu) and the page with the pictures.
var photo_view: PhotoView
var photo_page: PhotoPage
var photo_button: Button
## The sticker album, from the title and the pause menu.
var album_view: AlbumView
var album_button: Button
var pause_album_button: Button
var pause_map_button: Button
var language_buttons: Dictionary = {}  # language code -> Button
var settings_general_tab: Button
var settings_controls_tab: Button
var control_grid: GridContainer
var choice_buttons: Dictionary = {}  # setting key -> Array[Button], for those without a name of their own
var opacity_buttons: Array[Button] = []
var speed_buttons: Array[Button] = []
var comfort_minus: Dictionary = {}  # setting key -> Button
var comfort_plus: Dictionary = {}
var quality_buttons: Array[Button] = []
var size_buttons: Array[Button] = []
var toggle_buttons: Dictionary = {}  # setting key -> Button
var minus_buttons: Dictionary = {}  # setting key -> Button
var plus_buttons: Dictionary = {}
var value_labels: Dictionary = {}

var help_screen: Control
var help_panel: PanelContainer
var help_grid: GridContainer
var help_back_button: Button
var help_button: Button
var pause_help_button: Button

## Shown in the village while the player stands before a gate.
var gate_card: PanelContainer
var gate_name: Label
var gate_stars: Array[StarIcon] = []
var gate_treasures: Array[TreasureIcon] = []
var gate_treasure_label: Label
var gate_best: Label
var gate_hint: Label

var pause_screen: Control
var pause_panel: PanelContainer
var pause_heading: Label
var pause_room_note: Label
var pause_brave_label: Label
var _pause_rows: Array[Control] = []  ## the column, the first row, the last one, and one for a narrow screen
## Goals and treasures of the level; not shown in the village.
var pause_level_info: Control
var _pause_leave: Control
var room_view: Control
var title_room_button: Button
var pause_room_button: Button
var pause_room_leave: Button
var pause_hub_button: Button
var pause_menu_button: Button
var resume_button: Button
var restart_button: Button
var sound_button: Button
var pause_stars: Array[StarIcon] = []
var pause_goal_labels: Array[Label] = []
var pause_treasures: Array[TreasureIcon] = []
var pause_treasure_label: Label

var result_screen: Control
var result_panel: PanelContainer
var medal_disc: MedalDisc
var medal_label: Label
var result_medal_note: Label
var result_time: Label
var result_coins: Label
var result_friends: Label
var result_best: Label
var record_label: Label
var again_button: Button
var next_level_button: Button
var menu_button: Button
var result_hub_button: Button
var result_map_button: Button
var _result_focus: Tween
var world_map: WorldMapView
var reward_chest: RewardChest
var _result_body: BoxContainer
var _result_stack: VBoxContainer
var result_stars: Array[StarIcon] = []
var result_goal_labels: Array[Label] = []
var result_treasures: Array[TreasureIcon] = []
var result_treasure_label: Label
var _result_stats := {}
var _result_show: ResultShow

var flash: EdgeFlash
## Dimmers and the red flash: they reach the screen edges, past the safe area.
var _edge_to_edge: Array[Control] = []

var _toast_queue: Array[String] = []
var _toast_left := 0.0
var toast_star: StarIcon
var _covered_title: Label
var _toast_holder: CenterContainer
var _all_friends_told := false
var _hearts_shown := 0
## Extra render layer of the animal that the menus show: only PreviewLight lights it.
const PREVIEW_LAYER := 1 << 10
## The dialogs that pop up over a dimmer, as [screen, panel, column].
var _dialogs: Array[Array] = []
## An empty panel that shrinks away after a dialog has closed.
var _leaving_panel: Control
## The title slides in only once per run of the game.
static var _title_seen := false
var _animal_step := 0
var _preview_light: DirectionalLight3D  ## exists only while the menus show the animal
## The one running size animation of a control.
var _pops: Dictionary = {}
## Menu opened on top of the title or pause screen: "", "shop", "settings", "help" or "animals" (village),
## and over the settings "confirm" or "place"; "photo" is the photo mode, "photos" the page with the pictures,
## "album" the stickers.
var _overlay := ""
var _photos_from := ""  ## the menu under the page with the pictures
var _sub_from: Button  ## the row of the settings that opened "confirm" or "place"
var _last_state := -1
## main.gd while the title is up before its world, otherwise null.
var loader: Node
## The button that waits for the world, what it looked like, and the sign on it.
var _wait_button: Button
var _wait_text := ""
var _wait_sign: Control
## The picture behind the title (title_scene.gd), set by main.gd; gone once play has started.
var diorama: Node3D
## Level named on the gate card, "" = no card.
var _gate_shown := ""
var _display_font: FontVariation
## Index in Game.LEVELS of the level named on the title screen (may be a locked one).
var _level_shown := 0
## A level change is on its way; further presses are ignored.
var _leaving := false


class CoinIcon extends Control:
	func _draw() -> void:
		Atlas.icon(self, &"coin", size * 0.5, 46.0)


## Paw print: the freed friends.
class PawIcon extends Control:
	func _draw() -> void:
		Atlas.icon(self, &"paw", size * 0.5, 46.0)


class ClockIcon extends Control:
	func _draw() -> void:
		Atlas.icon(self, &"clock", size * 0.5, 40.0)


class MedalDisc extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		Icons.medal(self, size * 0.5, maxf(0.0, minf(size.x, size.y) - 8.0), color)


## A goal star, drawn as a shape (the default font has no star glyph).
class StarIcon extends Control:
	## The star is held.
	var filled := false
	## Earned for the first time in the run just finished.
	var fresh := false
	## Still drawn empty while its pop-in waits for its turn.
	var waiting := false

	func set_star(is_filled: bool, is_fresh := false) -> void:
		filled = is_filled
		fresh = is_fresh
		waiting = is_fresh
		scale = Vector2.ONE
		queue_redraw()

	func reveal() -> void:
		waiting = false
		queue_redraw()

	func _draw() -> void:
		var centre := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		centre.y += r * 0.07
		var lit := filled and not waiting
		if lit and fresh:
			draw_circle(size * 0.5, r * 1.08, Color(1.0, 0.95, 0.5, 0.3), true, -1.0, true)
		Atlas.icon(self, &"star" if lit else &"star_off", centre, r * 2.0)


## A hidden treasure (golden acorn), drawn as a shape; dark while it is not found.
class TreasureIcon extends Control:
	var filled := false

	func set_filled(value: bool) -> void:
		filled = value
		queue_redraw()

	func _draw() -> void:
		Atlas.icon(self, &"acorn" if filled else &"acorn_off", size * 0.5, minf(size.x, size.y))


class LockIcon extends Control:
	func _draw() -> void:
		Atlas.icon(self, &"lock", size * 0.5, 40.0)


class EdgeFlash extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var d := 110.0
		var outer := Color(0.95, 0.05, 0.1, 0.75)
		var inner := Color(0.95, 0.05, 0.1, 0.0)
		var corners := [Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]
		var insets := [Vector2(d, d), Vector2(w - d, d), Vector2(w - d, h - d), Vector2(d, h - d)]
		for i in 4:
			var j := (i + 1) % 4
			draw_polygon(PackedVector2Array([corners[i], corners[j], insets[j], insets[i]]),
					PackedColorArray([outer, outer, inner, inner]))


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = _full(Control.new(), self)
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.theme = _make_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	touch = TouchControlsScript.new()
	root.add_child(touch)
	brave_view = BraveView.new(self)
	_build_top_bar()
	_build_gate_card()
	_build_toast()
	_build_title()
	_build_pause()
	_build_result()
	world_map = WorldMapView.new()
	world_map.build(self)
	_build_shop()
	_build_settings()
	_build_help()
	save_code_view = SaveCodeView.new()
	save_code_view.build(self)
	confirm_card = ConfirmCard.new()
	confirm_card.build(self)
	place_view = PlaceView.new()
	place_view.build(self)
	photo_view = PhotoView.new()
	photo_view.build(self)
	photo_page = PhotoPage.new()
	photo_page.build(self)
	album_view = AlbumView.new()
	album_view.build(self)
	if Game.room_flow != null:
		_build_rooms()
	_build_wallet()
	flash = _full(EdgeFlash.new(), root)
	flash.modulate.a = 0.0
	_edge_to_edge.append(flash)
	root.move_child(_toast_holder, -1)  # a menu may answer with a toast too
	touch.pause_button = pause_button
	# Above the touch controls, so that it sees a touch first; below every menu.
	var assist := AssistScript.new()
	root.add_child(assist)
	root.move_child(assist, top_bar.get_index() + 1)
	assist.setup(SIDE, MARGIN)

	get_viewport().size_changed.connect(_fit_root)
	Native.safe_area_changed.connect(_fit_root)
	_fit_root()

	Game.coins_changed.connect(_on_coins_changed)
	Game.friends_changed.connect(_on_friends_changed)
	Game.hearts_changed.connect(_on_hearts_changed)
	Game.state_changed.connect(_on_state_changed)
	Game.level_completed.connect(show_result)
	Game.toast.connect(_on_toast)
	Game.toast_cancelled.connect(_on_toast_cancelled)
	Game.character_changed.connect(_on_character_changed)
	Game.bank_changed.connect(_on_bank_changed)
	Game.hat_changed.connect(_on_hat_changed)
	Game.settings_changed.connect(_refresh_settings)
	Game.treasure_collected.connect(_on_treasure_collected)
	Game.character_unlocked.connect(_on_character_unlocked)
	Game.menu_requested.connect(_open_overlay)
	Game.gate_near.connect(show_gate)
	Game.seconds_changed.connect(_on_seconds_changed)

	_hearts_shown = Game.hearts
	hearts_view.set_values(Game.hearts, Game.max_hearts)
	coin_label.text = str(Game.coins)
	friends_label.text = "%d/%d" % [Game.friends_rescued, Game.friends_total]
	for i in Game.LEVELS.size():
		if Game.LEVELS[i].id == Game.level_id():
			_level_shown = i
	_on_bank_changed(Game.bank())
	_refresh_settings()
	_on_character_changed(Game.character_id())
	_fill_treasures(treasure_slots)
	_on_state_changed(Game.state)
	# The player, connected earlier, has built the new animal by now.
	Game.character_changed.connect(_on_looks_changed)
	Game.hat_changed.connect(_on_looks_changed)


func _on_looks_changed(_id: String) -> void:
	_update_preview_light()


## The player came after the HUD: light it, and have it rebuild itself before this looks again.
func world_ready() -> void:
	for changed: Signal in [Game.character_changed, Game.hat_changed]:
		changed.disconnect(_on_looks_changed)
		changed.connect(_on_looks_changed)
	_update_preview_light()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_retranslate()


func _process(delta: float) -> void:
	_update_toast(delta)


## Seen before the menus take it, so the first press of a key already shows where it goes.
func _input(event: InputEvent) -> void:
	var steered: Variant = FocusLook.told_by(event)
	if steered == null or steered == FocusLook.shown:
		return
	FocusLook.shown = steered
	var held := get_viewport().gui_get_focus_owner()
	if held:
		held.queue_redraw()
		if held is Button:
			_scale_to(held, HOVER_SCALE if steered else 1.0, 0.1, false)


func _unhandled_input(event: InputEvent) -> void:
	if title_screen.visible and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		var target := get_viewport().gui_get_focus_owner() as Button
		if target and title_screen.is_ancestor_of(target) and not target.disabled:
			get_viewport().set_input_as_handled()
			target.pressed.emit()
			return
	if _overlay != "" and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		if _overlay == "map" and world_map.shown >= 0:
			Sfx.play(&"ui_close")
			world_map.hide_card()
		else:
			close_overlay()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if Game.state == Game.State.PLAYING:
			Game.set_paused(true)
		elif Game.state == Game.State.PAUSED:
			Game.set_paused(false)
		else:
			return
		get_viewport().set_input_as_handled()


static func format_time(seconds: float) -> String:
	var total := int(seconds)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [total / 60, total % 60]


static func format_time_exact(seconds: float) -> String:
	var tenths := ceili(maxf(seconds, 0.0) * 10.0)
	@warning_ignore("integer_division")
	var whole := tenths / 10
	@warning_ignore("integer_division")
	return "%02d:%02d.%d" % [whole / 60, whole % 60, tenths % 10]


func _fit_root() -> void:
	var view := get_viewport().get_visible_rect().size
	var factor := PORTRAIT_SCALE if view.y > view.x else 1.0
	root.scale = Vector2(factor, factor)
	# The whole tree of menus and touch controls sits inside the safe area of the phone.
	var free: Vector4 = Native.safe_insets(view)
	var from := Vector2(maxf(free.x - SAFE_SIDE * factor, 0.0), maxf(free.y - SAFE_TOP * factor, 0.0))
	var to := view - Vector2(maxf(free.z - SAFE_SIDE * factor, 0.0), maxf(free.w - SAFE_END * factor, 0.0))
	root.position = from
	root.size = (to - from) / factor
	for part in _edge_to_edge:
		part.offset_left = -from.x / factor
		part.offset_top = -from.y / factor
		part.offset_right = (view.x - to.x) / factor
		part.offset_bottom = (view.y - to.y) / factor
	var columns := 1 if factor > 1.0 else 2
	settings_view.lay_out(root.size, columns == 1)
	wardrobe.lay_out(root.size)
	help_grid.columns = columns
	_lay_pause(columns == 1)
	save_code_view.lay_out.call_deferred()
	photo_page.lay_out(columns == 1)
	album_view.lay_out(columns == 1)
	_lay_result(columns == 1)
	world_map.lay_out(columns == 1)
	_place_gate_card.call_deferred()
	_lay_title()
	_place_toast()
	_fit_strip.call_deferred()
	if is_instance_valid(room_view):
		room_view.lay_out(columns == 1)


# --- building --------------------------------------------------------------

func _full(control: Control, parent: Node) -> Control:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return control


## The HUD reserves gutters of its own. These dialogs use the full device safe area.
func _fit_safe_dialog(screen: Control) -> void:
	var view := get_viewport().get_visible_rect().size
	var safe: Vector4 = Native.safe_insets(view)
	var factor := root.scale.x
	var center: Control = screen.get_child(1)
	center.offset_left = maxf(safe.x - root.position.x, 0.0) / factor
	center.offset_top = maxf(safe.y - root.position.y, 0.0) / factor
	center.offset_right = -maxf(safe.z - (view.x - root.position.x - root.size.x * factor), 0.0) / factor
	center.offset_bottom = -maxf(safe.w - (view.y - root.position.y - root.size.y * factor), 0.0) / factor


## Paper behind texts that stand over the 3D picture: a soft shadow, no line.
func _plate(radius := 24, color := ToyBox.PAPER) -> StyleBox:
	var out := ToyBox.plate(color, radius)
	out.shadow = color == ToyBox.PAPER
	out.set_meta(&"cream_card", true)
	return out


## The shared menu buttons and text.
func _make_theme() -> Theme:
	# The built-in font, a little bolder, for buttons, headings and numbers.
	_display_font = FontVariation.new()
	_display_font.base_font = ThemeDB.fallback_font
	_display_font.variation_embolden = 0.55
	var theme := Theme.new()
	_button_look(theme, "Button", BLUE, Color.WHITE)
	var disabled := ToyBox.key(ToyBox.DISABLED, Tokens.THICKNESS)
	disabled.shine = ToyBox.SHINE
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_disabled_color", "Button", Tokens.DISABLED_INK)
	theme.set_color("icon_disabled_color", "Button", Color(Tokens.INK, 0.5))
	theme.set_constant("icon_max_width", "Button", 44)
	theme.set_constant("h_separation", "Button", 8)
	theme.set_stylebox("focus", "Button", FocusLook.make(30))
	theme.set_font("font", "Button", _display_font)
	theme.set_font_size("font_size", "Button", Tokens.TEXT_BUTTON)
	theme.set_type_variation("Primary", "Button")
	_button_look(theme, "Primary", ACCENT, INK)
	# The quiet cream button.
	theme.set_type_variation("Continue", "Button")
	_button_look(theme, "Continue", Tokens.CREAM, INK)
	theme.set_type_variation("Danger", "Button")
	_button_look(theme, "Danger", ToyBox.RED, Color.WHITE)
	for pair: Array in [["Choice", BLUE, Color.WHITE], ["ChoiceOn", ACCENT, INK]]:
		theme.set_type_variation(pair[0], "Button")
		_button_look(theme, pair[0], pair[1], pair[2], 4.0)
		theme.set_font_size("font_size", pair[0], Tokens.TEXT_CAPTION)
	# The small round buttons of play: pause, compass.
	theme.set_type_variation("Token", "Button")
	_button_look(theme, "Token", BLUE, Color.WHITE, 4.0)
	for state: String in ["normal", "hover", "pressed"]:
		theme.get_stylebox(state, "Token").radius = 99.0
	theme.set_stylebox("focus", "Token", FocusLook.make(50))
	theme.set_color("font_color", "Label", Color.WHITE)
	# Only texts that stand over the 3D picture keep a line round them.
	theme.set_color("font_outline_color", "Label", INK)
	theme.set_constant("outline_size", "Label", 8)
	theme.set_font_size("font_size", "Label", Tokens.TEXT_LABEL)
	theme.set_type_variation("Display", "Label")
	theme.set_font("font", "Display", _display_font)
	return theme


func _button_look(theme: Theme, type: String, color: Color, text: Color, side_margin := 18.0, rim := Color(0, 0, 0, 0)) -> void:
	for look: Array in [["normal", color], ["hover", color.lightened(0.035)], ["pressed", color.darkened(0.08)]]:
		var face: StyleBox = ToyBox.key(look[1], Tokens.THICKNESS, 0.0, side_margin, rim)
		face.shine = ToyBox.SHINE
		theme.set_stylebox(look[0], type, face)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, type, text)
	# The light glyphs turn to ink on gold and cream.
	var tint := Color.WHITE if text == Color.WHITE else text
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		theme.set_color(state, type, tint)


## Texts on a panel need no outline; texts over the 3D picture keep it.
func _label(parent: Node, text: String, font_size: int, color := Color.WHITE, display := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 13 points on the smallest phone; the title screen has its own sizes.
	var on_title := title_screen != null and (parent == title_screen or title_screen.is_ancestor_of(parent))
	label.add_theme_font_size_override("font_size", maxi(font_size, MIN_FONT if on_title else Tokens.TEXT_CAPTION))
	label.add_theme_color_override("font_color", color)
	if display:
		label.theme_type_variation = &"Display"
	var above := parent
	while above and above != root:
		if above is PanelContainer:
			label.add_theme_constant_override("outline_size", 0)
			if above.get_theme_stylebox("panel").get_meta(&"cream_card", false):
				label.add_theme_color_override("font_color", ToyBox.PAPER_INK)
			break
		above = above.get_parent()
	parent.add_child(label)
	return label


func _heading(parent: Node, text: String, font_size: int) -> Label:
	var above := parent
	while above and above != root:
		if above is PanelContainer:
			if above.get_theme_stylebox("panel").get_meta(&"cream_card", false):
				return _ribbon(parent, text, font_size)
			break
		above = above.get_parent()
	return _label(parent, text, font_size, CREAM, true)


func _ribbon(parent: Node, text: String, font_size: int) -> Label:
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var space := StyleBoxEmpty.new()
	space.content_margin_left = 56.0
	space.content_margin_right = 56.0
	space.content_margin_top = 2.0
	space.content_margin_bottom = 6.0
	ribbon.add_theme_stylebox_override("panel", space)
	parent.add_child(ribbon)
	return _label(ribbon, text, font_size, ToyBox.PAPER_INK, true)


func _button(parent: Node, text: String, min_size: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.pressed.connect(func() -> void:
		Sfx.play(&"click")
		action.call())
	_animate(button)
	parent.add_child(button)
	return button


## Button with a drawn arrow instead of a text; `step` is -1 (left) or 1 (right).
func _arrow_button(parent: Node, step: int, min_size: Vector2, action: Callable) -> Button:
	var button := _button(parent, "", min_size, action)
	_set_icon(button, &"arrow_left" if step < 0 else &"arrow_right")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return button


func _set_icon(button: Button, icon: StringName, side := 0) -> void:
	button.icon = Atlas.piece(icon)
	if side > 0:
		button.add_theme_constant_override("icon_max_width", side)


## Every button sinks to 0.92 when pressed, springs back on release and grows a little under the
## mouse, or under a focus that is shown (focus_look.gd).
func _animate(button: BaseButton) -> void:
	# It may get its size only after it has grown for the focus.
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.button_down.connect(func() -> void: _scale_to(button, PRESSED_SCALE, 0.05, false))
	button.button_up.connect(func() -> void:
		_scale_to(button, 1.0, 0.24, true)
		Anim.spring_up(button))
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			_scale_to(button, HOVER_SCALE, 0.1, false))
	button.focus_entered.connect(func() -> void:
		if not button.disabled and FocusLook.shown:
			_scale_to(button, HOVER_SCALE, 0.1, false))
	for event: Signal in [button.mouse_exited, button.focus_exited]:
		event.connect(func() -> void: _scale_to(button, 1.0, 0.1, false))


func _scale_to(control: Control, goal: float, seconds: float, spring: bool) -> void:
	if not control.is_inside_tree():
		return
	var old: Tween = _pops.get(control)
	if old:
		old.kill()
	if Motion.reduced():
		# No sink or spring: a button only darkens a little while it is held.
		control.scale = Vector2.ONE
		if control is BaseButton:
			var dim := Anim.tween(control)
			dim.tween_property(control, "modulate", Color(0.75, 0.75, 0.75) if goal < 1.0 else Color.WHITE, 0.1)
			_pops[control] = dim
		return
	if control is BaseButton:
		control.modulate = Color.WHITE
		# A wide button would grow past the safe area: there is only SIDE - SAFE_SIDE room beside it.
		if control.size.x * (HOVER_SCALE - 1.0) * 0.5 > SIDE - SAFE_SIDE:
			goal = minf(goal, WIDE_HOVER_SCALE)
	control.pivot_offset = control.size * 0.5
	var tween := Anim.tween(control)
	tween.tween_property(control, "scale", Vector2.ONE * goal, seconds) \
			.set_trans(Tween.TRANS_BACK if spring else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pops[control] = tween


## A panel that has just been shown grows into place.
func _appear(panel: Control) -> void:
	panel.scale = Vector2.ONE * (1.0 if Motion.reduced() else 0.94)
	_scale_to(panel, 1.0, 0.2, true)
	Anim.fade_in(panel, 0.12)


func _icon(parent: Node, icon: Control, min_size: Vector2) -> Control:
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = min_size
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon


func _card(parent: Node, min_size: Vector2, radius := 24) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = min_size
	# A card on the paper of a dialog is a step darker, without a shadow.
	var above := parent
	while above and above != root and not above is PanelContainer:
		above = above.get_parent()
	card.add_theme_stylebox_override("panel", _plate(radius, Tokens.CREAM if above is PanelContainer else ToyBox.PAPER))
	parent.add_child(card)
	return card


func _row(parent: Node, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


func _column(parent: Node, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", separation)
	parent.add_child(column)
	return column


func _star(parent: Node, side: float) -> StarIcon:
	var star := StarIcon.new()
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.custom_minimum_size = Vector2(side, side)
	star.pivot_offset = Vector2(side, side) * 0.5
	star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(star)
	return star


func _treasure(parent: Node, side: float) -> TreasureIcon:
	var icon := TreasureIcon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(side, side)
	icon.pivot_offset = Vector2(side, side) * 0.5
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon


## A row with the three treasure marks of a level. Fills `icons`.
func _treasure_row(parent: Node, side: float, separation: int, icons: Array[TreasureIcon]) -> HBoxContainer:
	var row := _row(parent, separation)
	for i in Game.TREASURES_PER_LEVEL:
		icons.append(_treasure(row, side))
	return row


## The three goals side by side, each a star above its text. Fills `stars` and `labels`.
func _goals(parent: Node, side: float, font_size: int, width: float,
		stars: Array[StarIcon], labels: Array[Label]) -> void:
	var row := _row(parent, 6)
	font_size = maxi(font_size, Tokens.TEXT_CAPTION)
	for text: String in Game.STAR_NAMES:
		var cell := _column(row, 0)
		cell.alignment = BoxContainer.ALIGNMENT_BEGIN
		stars.append(_star(cell, side))
		var label := _label(cell, text, font_size)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(width, font_size * 2.85)
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.add_theme_constant_override("line_spacing", -4)
		labels.append(label)


## A counter: icon and number on paper of its own.
func _counter(parent: Node, icon: Control, text: String) -> Label:
	var plate := _card(parent, Vector2(0, 60), 30)
	var style := _plate(30)
	style.content_margin_left = 10.0
	style.content_margin_right = 16.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	plate.add_theme_stylebox_override("panel", style)
	var row := _row(plate, 6)
	_icon(row, icon, Vector2(42, 46))
	return _label(row, text, 32, Tokens.INK, true)


## A counter inside the strip, without paper of its own.
func _strip_counter(parent: Node, icon: Control, text: String) -> Label:
	var holder := PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(holder)
	var row := _row(holder, 6)
	_icon(row, icon, Vector2(42, 46))
	return _label(row, text, 32, Tokens.INK, true)


func _build_top_bar() -> void:
	top_bar = _full(Control.new(), root)
	run_strip = PanelContainer.new()
	run_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := _plate(32)
	paper.content_margin_left = 18.0
	paper.content_margin_right = 20.0
	paper.content_margin_top = 6.0
	paper.content_margin_bottom = 6.0
	run_strip.add_theme_stylebox_override("panel", paper)
	top_bar.add_child(run_strip)
	run_strip.position = Vector2(SIDE, MARGIN)
	_strip_lines = _column(run_strip, 0)
	var row := _row(_strip_lines, 18)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	run_row = row
	hearts_view = HeartRow.new()
	_icon(row, hearts_view, Vector2(138, 48))
	coin_label = _strip_counter(row, CoinIcon.new(), "0")
	friends_label = _strip_counter(row, PawIcon.new(), "")
	time_label = _strip_counter(row, ClockIcon.new(), "00:00")
	# In the same line; below it where the screen is narrow (_fit_strip).
	treasure_view = _treasure_row(row, 34.0, 8, treasure_slots)
	treasure_view.alignment = BoxContainer.ALIGNMENT_BEGIN
	run_row.visible = not Game.in_hub
	treasure_view.visible = not Game.in_hub
	run_strip.visible = not Game.in_hub
	row.minimum_size_changed.connect(_fit_strip, CONNECT_DEFERRED)

	fps_label = _label(top_bar, "", 24, CREAM, true)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fps_label.offset_left = -SIDE - 320.0
	fps_label.offset_right = -SIDE
	fps_label.offset_top = MARGIN + 94.0
	fps_label.offset_bottom = MARGIN + 124.0
	_fps_timer = Timer.new()
	_fps_timer.wait_time = 0.5
	_fps_timer.timeout.connect(_count_frames)
	fps_label.add_child(_fps_timer)

	pause_button = Button.new()
	pause_button.name = "PauseButton"
	pause_button.theme_type_variation = &"Token"
	pause_button.focus_mode = Control.FOCUS_NONE
	_set_icon(pause_button, &"pause", 46)
	pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The touch controls press it, so it also works with a second finger.
	pause_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_button.pressed.connect(func() -> void:
		Sfx.play(&"click")
		Game.set_paused(true))
	top_bar.add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left = -SIDE - 92.0
	pause_button.offset_right = -SIDE
	pause_button.offset_top = MARGIN
	pause_button.offset_bottom = MARGIN + 92.0


## The strip ends before the pause button: the acorns go to a second line, and if even that is too
## wide (brave mode on a narrow screen) the whole strip shrinks a little.
func _fit_strip() -> void:
	if run_strip == null or not run_strip.is_inside_tree():
		return
	var room := root.size.x - SIDE * 2.0 - 92.0 - 14.0
	var sides := run_strip.get_theme_stylebox("panel").get_minimum_size().x
	var need := run_row.get_combined_minimum_size().x + sides
	var acorns := treasure_view.get_combined_minimum_size().x + 18.0
	var below := treasure_view.get_parent() == _strip_lines
	var two := need + (acorns if below else 0.0) > room
	if two != below:
		treasure_view.reparent(_strip_lines if two else run_row, false)
	run_strip.reset_size()
	run_strip.scale = Vector2.ONE * minf(1.0, room / maxf(run_strip.get_combined_minimum_size().x, 1.0))
	_place_toast()
	var assist := root.get_node_or_null("Assist")
	if assist:
		assist.shield_view.position = Vector2(SIDE + 100.0, MARGIN + run_strip.size.y * run_strip.scale.y + 6.0)


func _count_frames() -> void:
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	var elapsed := Game.boot_elapsed()
	if elapsed.x >= 0:
		var play := "%d ms" % elapsed.y if elapsed.y >= 0 else "—"
		fps_label.text += "\nPawhop %d ms · %s %s" % [elapsed.x, tr("Oyna"), play]


## The card of a level in the village: name, stars, treasures, best time.
func _build_gate_card() -> void:
	gate_card = _card(top_bar, Vector2(430, 0), 28)
	gate_card.name = "GateCard"
	gate_card.visible = false
	var column := _column(gate_card, 2)
	gate_name = _heading(column, "", 34)
	var marks := _row(column, 4)
	for i in 3:
		gate_stars.append(_star(marks, 38.0))
	_icon(marks, Control.new(), Vector2(14, 0))
	_treasure_row(marks, 34.0, 4, gate_treasures)
	gate_treasure_label = _label(marks, "", 28, Color.WHITE, true)
	gate_best = _label(column, "", 25)
	gate_hint = _label(column, "", 22, ACCENT)
	brave_view.add_gate(column)


func _build_toast() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)  # _place_toast gives it its place
	_toast_holder = holder
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chip := _plate(30)
	chip.content_margin_left = 24.0
	chip.content_margin_right = 24.0
	toast_panel.add_theme_stylebox_override("panel", chip)
	toast_panel.visible = false
	holder.add_child(toast_panel)
	var line := _row(toast_panel, 10)
	toast_label = _label(line, "", 28, Color.WHITE, true)
	toast_star = _star(line, 40.0)
	toast_star.set_star(true)
	toast_star.visible = false


func _build_title() -> void:
	title_screen = _full(Control.new(), root)
	if Ads.mode() == "test":
		var mark := _label(title_screen, "TEST REKLAM", 24)
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		mark.position.y -= 32
	title_top = _title_group(title_screen)
	Art.picture(title_top, Art.EMBLEM).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_name = _label(title_top, "Pawhop", 64, Color("ffda59"), true)
	_title_name.add_theme_color_override("font_outline_color", Color("693518"))
	_title_name.add_theme_constant_override("outline_size", 12)
	_title_name.add_theme_color_override("font_shadow_color", Color("86431c"))
	_title_name.add_theme_constant_override("shadow_offset_y", 6)
	_title_name.add_theme_constant_override("shadow_outline_size", 10)

	title_controls = _title_group(title_screen)
	_level_card = _title_group(title_controls)
	_level_face = _title_plate(_level_card, Art.plate(Tokens.PAPER))
	_island = Island.new()
	_island.portrait_only = true
	_island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_card.add_child(_island)
	_level_lines = _title_group(_level_card)
	var name_row := _row(_level_lines, 6)
	lock_icon = _icon(name_row, LockIcon.new(), Vector2(30, 34))
	level_label = _label(name_row, "", Tokens.TEXT_BUTTON, Art.INK, true)
	level_label.add_theme_constant_override("outline_size", 0)
	var record_row := _row(_level_lines, 16)
	var star_row := _row(record_row, 3)
	for i in 3:
		title_stars.append(_star(star_row, 34))
	_treasure_row(record_row, 31, 3, title_treasures)
	var chip := ToyBox.plate(Tokens.CREAM, 18.0)
	var paper := _title_plate(_level_lines, chip)
	best_label = _label(paper, "", Tokens.TEXT_CAPTION, Art.INK, true)
	best_label.add_theme_constant_override("outline_size", 0)
	level_prev_button = _arrow_button(title_controls, -1, Vector2(92, 92), func() -> void: _step_level(-1))
	level_next_button = _arrow_button(title_controls, 1, Vector2(92, 92), func() -> void: _step_level(1))
	for arrow: Button in [level_prev_button, level_next_button]:
		Art.token(arrow, Tokens.INK_BLUE, 12.0, 99.0)

	play_button = _button(title_controls, "Oyna", Vector2(440, 124), _on_play)
	Art.token(play_button, Tokens.GOLD)
	MainGlow.add(play_button)
	_shake_when_locked(play_button)
	brave_view.add_title(title_controls)
	shop_button = _button(title_controls, "Gardırop", Vector2(214, 84), _open_shop)
	title_hub_button = _button(title_controls, "Köy", Vector2(214, 84), _go_to_village)
	settings_button = _button(title_controls, "Ayarlar", Vector2(214, 84), func() -> void: _open_overlay("settings"))
	help_button = _button(title_controls, "Nasıl oynanır?", Vector2(208, 92), func() -> void: _open_overlay("help"))
	album_button = _button(title_controls, "Albüm", Vector2(125, 92), func() -> void: _open_overlay("album"))
	title_map_button = _button(title_controls, "Harita", Vector2(125, 92), func() -> void: _open_overlay("map"))
	Art.card(shop_button, &"card_hat")
	Art.card(title_hub_button, &"home")
	Art.card(album_button, &"card_book")
	Art.card(help_button, &"card_help")
	Art.card(settings_button, &"card_gear")
	Art.card(title_map_button, &"card_map")
	if Game.room_flow != null:
		title_room_button = _button(title_controls, "Birlikte", Vector2(176, 84), _open_room)
		Art.card(title_room_button, &"card_friends")

	title_picker = _title_group(title_screen)
	_plank = _title_plate(title_picker, Art.plate(Tokens.PAPER))
	prev_button = _arrow_button(title_picker, -1, Vector2(96, 92), func() -> void: _step_animal(-1))
	next_button = _arrow_button(title_picker, 1, Vector2(96, 92), func() -> void: _step_animal(1))
	for arrow: Button in [prev_button, next_button]:
		Art.token(arrow, Tokens.INK_BLUE, 12.0, 99.0)
	_animal_lines = _title_group(title_picker)
	var animal_row := _row(_animal_lines, 6)
	character_lock = _icon(animal_row, LockIcon.new(), Vector2(30, 34))
	character_label = _label(animal_row, "", Tokens.TEXT_BUTTON, Art.INK, true)
	character_label.add_theme_constant_override("outline_size", 0)
	coat_button = _button(_animal_lines, "", Vector2(224, 54), func() -> void: Game.toggle_coat(Game.shown_character_id()))
	Art.token(coat_button, Tokens.INK_BLUE, 12.0)
	character_need_row = _row(_animal_lines, 6)
	_treasure(character_need_row, 28.0).set_filled(true)
	character_need = _label(character_need_row, "", Tokens.TEXT_CAPTION, Art.INK, true)
	character_need.add_theme_constant_override("outline_size", 0)
	_need_face = _title_plate(_animal_lines, Art.plate(Tokens.PAPER))
	_animal_lines.move_child(_need_face, 0)
	animals_done_button = _button(title_picker, "Tamam", Vector2(290, 96), close_overlay)
	Art.token(animals_done_button, Tokens.GOLD, 8.0)
	animals_heading = _heading(title_screen, "Hayvanını seç", 56)
	# A paper chip instead of a line round the letters.
	var heading_paper := Art.plate(Tokens.PAPER)
	heading_paper.content_margin_left = 28.0
	heading_paper.content_margin_right = 28.0
	animals_heading.add_theme_stylebox_override("normal", heading_paper)
	animals_heading.add_theme_color_override("font_color", Art.INK)
	animals_heading.add_theme_constant_override("outline_size", 0)
	animals_heading.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	animals_heading.grow_horizontal = Control.GROW_DIRECTION_BOTH
	animals_heading.offset_top = 12.0

	total_panel = _title_group(title_screen)
	var totals := _row(total_panel, 10)
	total_label = _title_total(totals, &"star")
	total_treasure_label = _title_total(totals, &"acorn")


func _title_group(parent: Control) -> Control:
	var group := Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	return group


func _title_plate(parent: Control, style: StyleBox) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


## The same paper strip as the counters of the level.
func _title_total(parent: Control, icon: StringName) -> Label:
	var mark := Control.new()
	mark.draw.connect(func() -> void: Atlas.icon(mark, icon, mark.size * 0.5, 46.0))
	var label := _counter(parent, mark, "")
	label.custom_minimum_size.x = 72
	_narrow_counter(label)
	return label


## The counters of the title stand beside the logo, so they take no more room than they need.
func _narrow_counter(label: Label) -> void:
	label.add_theme_font_size_override("font_size", Tokens.TEXT_LABEL)
	var plate := label.get_parent().get_parent() as PanelContainer
	var style := plate.get_theme_stylebox("panel")
	style.content_margin_left = 8.0
	style.content_margin_right = 10.0


## Work inside the device safe rectangle in the HUD's local units.
func _lay_title() -> void:
	var view := get_viewport().get_visible_rect().size
	var inset: Vector4 = Native.safe_insets(view)
	var start := (Vector2(inset.x, inset.y) - root.position) / root.scale
	var end := (view - Vector2(inset.z, inset.w) - root.position) / root.scale
	var safe := Rect2(start, end - start)
	var upright := view.y > view.x
	var picking := _overlay == "animals"
	var on_title := title_screen.visible and not picking
	if wallet:
		wallet.reset_size()
	if not on_title:
		wallet.position = Vector2(SIDE, MARGIN)
	if not title_screen.visible:
		return

	var left := maxf(safe.position.x + 12, SIDE)
	var right := minf(safe.end.x - 12, root.size.x - 24)
	var top := safe.position.y + 6
	var bottom := minf(safe.end.y - 12, root.size.y - 18)
	var above := top + 80
	var stage := Rect2(left, above, right - left, bottom - above)
	if picking:
		animals_heading.position.y = top
		above = top + 90
	else:
		var width := minf(right - left, 690.0) if upright else clampf(root.size.x * 0.39, 540, 590)
		if title_room_button:
			width = maxf(width, 548)
		if not upright:
			width = minf(width, right - left - 530)
		var high := clampf((bottom - top) * 0.97, 630, 760)
		var x := (left + right - width) * 0.5 if upright else left
		var y := bottom - high if upright else top + (bottom - top - high) * 0.5
		Art.place(title_controls, Rect2(x, y, width, high))
		_lay_plates()
		_lay_counters(right, top, upright)
		# Upright under the counters; wide beside them if there is room, or else under them, over
		# the village and above the animals.
		var logo_width := 490.0
		var logo_x := (root.size.x - logo_width) * 0.5
		var logo_y := top + 72
		if not upright:
			var space := wallet.position.x - x - width - 32
			var field := right - x - width - 12
			if space >= 330:
				logo_width = minf(space, 450)
				logo_x = x + width + 16 + (space - logo_width) * 0.5
				logo_y = top
			else:
				logo_width = clampf(field * 0.6, 300, 430)
				logo_x = x + width + 12 + (field - logo_width) * 0.5
				logo_y = top + 68
		var logo_size := Vector2(logo_width, logo_width * 234.0 / 528.0)
		title_top.custom_minimum_size = logo_size
		Art.place(title_top, Rect2(logo_x, logo_y, logo_size.x, logo_size.y))
		Art.fit(_title_name, _title_name.text, logo_width * 0.79, int(logo_width * 0.19))
		Art.place(_title_name, Rect2(0, logo_size.y * 0.38, logo_width, logo_size.y * 0.52))
		above = logo_y + logo_size.y + 8
		if upright:
			bottom = y - 12
		else:
			stage.position.x = x + width + 12
			stage.size.x = right - stage.position.x

	var picker_height := (170.0 if coat_button.visible else 132.0) + (106.0 if picking else 0.0)
	stage.position.y = above
	stage.size.y = bottom - picker_height - above - 8
	_lay_picker(stage.get_center().x, bottom - picker_height, picking)
	if is_instance_valid(diorama):
		diorama.frame(Rect2(root.position + stage.position * root.scale, stage.size * root.scale))
		var lowest := 0.0
		for id: String in diorama.animals:
			lowest = maxf(lowest, diorama.screen_rect(id).end.y)
		var feet: float = (lowest - root.position.y) / root.scale.y
		title_picker.position.y = minf(title_picker.position.y, feet + 8)


func _lay_counters(right: float, top: float, upright: bool) -> void:
	var totals := total_panel.get_child(0) as HBoxContainer
	totals.size = totals.get_combined_minimum_size()
	total_panel.size = totals.size
	var coins := wallet.get_combined_minimum_size()
	wallet.size = coins
	var gap := 10.0
	var x := minf(right, root.size.x - SIDE) - totals.size.x - coins.x - gap
	if upright:
		x = (root.size.x - totals.size.x - coins.x - gap) * 0.5
	wallet.position = Vector2(x, top)
	total_panel.position = Vector2(x + coins.x + gap, top)


func _lay_plates() -> void:
	var width := title_controls.size.x
	var high := title_controls.size.y
	var play_high := clampf(high * 0.21, 134, 158)
	var gap := 12.0
	var cards := [brave_view.title_button, shop_button, title_hub_button, album_button, help_button, settings_button, title_map_button]
	if title_room_button:
		cards.append(title_room_button)
	cards = cards.filter(func(button: Button) -> bool: return button.visible)
	# Six equal cards in two rows of three; with the room button two rows of four places.
	var columns := 4 if cards.size() > 6 else 3
	var cell := Vector2((width - gap * (columns - 1)) / columns, 124.0)
	for button: Button in cards:
		cell.y = maxf(cell.y, ceilf(float(button.get_meta("touch_area")) / cell.x))
	var card_high := high - play_high - cell.y * 2 - gap * 3
	var card_width := width - 196
	Art.place(_level_card, Rect2(98, 0, card_width, card_high))
	Art.place(_level_face, Rect2(-98, card_high * 0.28, width, card_high * 0.72))
	Art.place(_island, Rect2(0, 0, card_width, card_high - 120))
	Art.place(_level_lines, Rect2(0, card_high - 120, card_width, 120))
	Art.fit(level_label, level_label.text, card_width - (48 if lock_icon.visible else 10), Tokens.TEXT_BUTTON)
	Art.place(level_label.get_parent(), Rect2(0, 0, card_width, 42))
	Art.place(_level_lines.get_child(1), Rect2(0, 42, card_width, 36))
	var paper := best_label.get_parent() as Control
	Art.fit(best_label, best_label.text, card_width - 42, Tokens.TEXT_CAPTION)
	var paper_width := minf(card_width, best_label.get_minimum_size().x + 50.0)
	Art.place(paper, Rect2((card_width - paper_width) * 0.5, 76, paper_width, 38))
	Art.place(best_label, Rect2(0, 0, paper_width, 36))
	var arrow_y := card_high - 112
	Art.place(level_prev_button, Rect2(6, arrow_y, 92, 92))
	Art.place(level_next_button, Rect2(width - 98, arrow_y, 92, 92))

	var play_y := card_high + gap
	play_button.custom_minimum_size = Vector2(width, play_high)
	Art.fit(play_button, play_button.text, width - 80, 66)
	Art.place(play_button, Rect2(0, play_y, width, play_high))
	var rows := _lay_cards(cards, play_y + play_high + gap, columns, cell, gap)
	var picker_buttons := [prev_button, coat_button, next_button]
	ToyBox.link_focus([[level_prev_button, level_next_button], [play_button], rows[0], rows[1], picker_buttons])


## The same card for every entry: the picture above, the name below in one size for all. A name
## that would get too small in one line takes two.
func _lay_cards(cards: Array, y: float, columns: int, cell: Vector2, gap: float) -> Array:
	var size := Tokens.TEXT_LABEL
	var lines := false
	for button: Button in cards:
		Art.fit(button, button.text, cell.x - 14, size)
		size = mini(size, button.get_theme_font_size("font_size"))
	if size < MIN_FONT:
		lines = true
		size = 25
		for button: Button in cards:
			for word: String in button.atr(button.text).split(" "):
				Art.fit(button, word, cell.x - 14, size)
				size = button.get_theme_font_size("font_size")
	var rows: Array = [[], []]
	for i in cards.size():
		var button: Button = cards[i]
		@warning_ignore("integer_division")
		var row := mini(i / columns, 1)
		var in_row: int = columns if row == 0 else cards.size() - columns
		var left := (title_controls.size.x - cell.x * in_row - gap * (in_row - 1)) * 0.5
		rows[row].append(button)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD if lines else TextServer.AUTOWRAP_OFF
		button.add_theme_font_size_override("font_size", size)
		button.add_theme_constant_override("line_spacing", -4)
		button.add_theme_constant_override("icon_max_width", 56)
		button.custom_minimum_size = cell
		Art.place(button, Rect2(left + (i - row * columns) * (cell.x + gap), y + row * (cell.y + gap), cell.x, cell.y))
		# A wrapped name knows its height only once the card has its width.
		if lines:
			button.set_deferred(&"size", cell)
	return rows


func _lay_picker(centre: float, y: float, picking: bool) -> void:
	var width := 514.0
	var high := 170.0 if coat_button.visible else 132.0
	Art.place(title_picker, Rect2(centre - width * 0.5, y, width, high + (106.0 if picking else 0.0)))
	Art.place(_plank, Rect2(94, 12, width - 188, 64))
	Art.place(prev_button, Rect2(0, 0, 92, 92))
	Art.place(next_button, Rect2(width - 92, 0, 92, 92))
	Art.place(_animal_lines, Rect2(100, 0, width - 200, high))
	Art.fit(character_label, character_label.text, 212 if character_lock.visible else 236, Tokens.TEXT_BUTTON)
	Art.place(character_label.get_parent(), Rect2(0, 14, width - 200, 60))
	Art.place(_need_face, Rect2(12, 78, width - 224, 52))
	_need_face.visible = character_need_row.visible
	Art.fit(character_need, character_need.text, width - 286, Tokens.TEXT_CAPTION)
	Art.place(character_need_row, Rect2(12, 78, width - 224, 52))
	Art.fit(coat_button, coat_button.text, 232, Tokens.TEXT_CAPTION)
	coat_button.custom_minimum_size = Vector2(284, 92)
	Art.place(coat_button, Rect2(15, 78, 284, 92))
	Art.place(animals_done_button, Rect2((width - 290) * 0.5, high + 10, 290, 96))
	if picking:
		ToyBox.link_focus([[prev_button, coat_button, next_button], [animals_done_button]])
		if coat_button.visible:
			animals_done_button.focus_neighbor_top = animals_done_button.get_path_to(coat_button)


## Coin and wallet total, top left (title screen and shop).
func _build_wallet() -> void:
	wallet_label = _counter(root, CoinIcon.new(), "0")
	wallet = wallet_label.get_parent().get_parent()
	_narrow_counter(wallet_label)
	wallet.position = Vector2(SIDE, MARGIN)


func _build_shop() -> void:
	wardrobe = WardrobeView.new()
	shop_screen = _full(wardrobe, root)
	wardrobe.build(self)
	shop_back_button = wardrobe.back_button
	shop_screen.hide()


func _build_settings() -> void:
	var parts := _build_dialog(18.0)
	settings_screen = parts[0]
	settings_panel = parts[1]
	settings_view = SettingsView.new()
	settings_view.build(self, parts[2])
	settings_general_tab = settings_view.tabs[0]
	settings_controls_tab = settings_view.tabs[1]
	settings_grid = settings_view.pages[0]
	control_grid = settings_view.pages[1]


func _choice_buttons(key: String) -> Array[Button]:
	match key:
		"quality": return quality_buttons
		"game_speed": return speed_buttons
		"button_opacity": return opacity_buttons
		"button_size": return size_buttons
	if not choice_buttons.has(key):
		var buttons: Array[Button] = []
		choice_buttons[key] = buttons
	return choice_buttons[key]


func _grid(parent: Node, across: int, down: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", across)
	grid.add_theme_constant_override("v_separation", down)
	parent.add_child(grid)
	return grid


func _back_button(column: Node) -> Button:
	var button := _button(column, "Geri", Vector2(BACK_WIDTH, 86), close_overlay)
	_set_icon(button, &"back", 38)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return button


## The moves with their touch buttons.
func _build_help() -> void:
	var parts := _build_dialog(20.0)
	help_screen = parts[0]
	help_panel = parts[1]
	var column: VBoxContainer = parts[2]
	column.add_theme_constant_override("separation", 14)
	_heading(column, "Nasıl oynanır?", 42)
	help_grid = _grid(column, 26, 12)
	for move: Array in MOVES:
		var row := _row(help_grid, 14)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		var badges := _row(row, 6)
		badges.custom_minimum_size = Vector2(230, 92)
		for i in move[0].size():
			if i > 0:
				var arrow := Control.new()
				arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
				arrow.custom_minimum_size = Vector2(22, 24)
				arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				arrow.draw.connect(func() -> void:
					Atlas.icon(arrow, &"arrow_right", arrow.size * 0.5, 22.0))
				badges.add_child(arrow)
			var badge := PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var color: Color = move[0][i][1]
			var face := ToyBox.key(color, 6.0, 0.0, 12.0)
			face.radius = 24.0
			badge.add_theme_stylebox_override("panel", face)
			badges.add_child(badge)
			_label(badge, move[0][i][0], 25, Color.WHITE if color == Tokens.INK_BLUE else Tokens.INK, true)
		var text := _label(row, move[1], 25)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(290, 0)
	help_back_button = _back_button(column)


## Full-screen dimmer with a centred panel. Returns [screen, panel, column].
func _build_dialog(margin := 26.0) -> Array:
	var screen: Control = _full(Control.new(), root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.12, 0.55)
	screen.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_to_edge.append(dim)
	var center := CenterContainer.new()
	screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ToyBox.card(38, margin))
	center.add_child(panel)
	var column := _column(panel, 10)
	column.custom_minimum_size = Vector2(440, 0)
	screen.visible = false
	var parts := [screen, panel, column]
	_dialogs.append(parts)
	return parts


func _build_pause() -> void:
	var parts := _build_dialog(16.0)
	pause_screen = parts[0]
	pause_panel = parts[1]
	var column: VBoxContainer = parts[2]
	column.custom_minimum_size = Vector2(718, 0)
	pause_heading = _heading(column, Game.HUB.name if Game.in_hub else "Duraklatıldı", 42)
	pause_room_note = _label(column, "Odada süre devam eder", 25)
	pause_room_note.visible = false
	pause_level_info = _column(column, 10)
	_goals(pause_level_info, 42.0, 22, 232.0, pause_stars, pause_goal_labels)
	var found := _row(pause_level_info, 14)
	_treasure_row(found, 34.0, 6, pause_treasures)
	pause_treasure_label = _label(found, "", 25)
	pause_brave_label = _label(column, "", 25)
	pause_brave_label.visible = false
	var first := _row(column, 12)
	resume_button = _button(first, "Devam", Vector2(464, 90), func() -> void: Game.set_paused(false))
	_make_primary(resume_button)
	resume_button.add_theme_font_size_override("font_size", 38)
	_set_icon(resume_button, &"play", 40)
	MainGlow.add(resume_button)
	unstuck_button = _button(first, "Takıldım", Vector2(242, 90), func() -> void: Game.unstuck())
	photo_button = _button(first, "Fotoğraf", Vector2(200, 90), open_photo)
	var leave := _row(column, 12)
	restart_button = _button(leave, "Yeniden başla", Vector2(353, 86), func() -> void: Game.restart_level())
	pause_hub_button = _button(leave, "Köye dön", Vector2(353, 86), _go_to_village)
	var extra := _row(column, 12)
	pause_settings_button = _button(extra, "Ayarlar", Vector2(200, 86), func() -> void: _open_overlay("settings"))
	pause_help_button = _button(extra, "Nasıl oynanır?", Vector2(264, 86), func() -> void: _open_overlay("help"))
	sound_button = _button(extra, "", Vector2(230, 86), _toggle_sound)
	pause_album_button = _button(extra, "Albüm", Vector2(200, 86), func() -> void: _open_overlay("album"))
	_set_icon(restart_button, &"restart", 40)
	_set_icon(pause_hub_button, &"home", 42)
	for pair: Array in [[pause_settings_button, &"gear"], [pause_help_button, &"help"], [photo_button, &"camera"],
			[pause_album_button, &"star"]]:
		_set_icon(pair[0], pair[1], 34)
	for button: Button in [pause_settings_button, pause_help_button, sound_button, photo_button, pause_album_button]:
		button.add_theme_font_size_override("font_size", 25)
	var navigation := _row(column, 12)
	if Game.room_flow != null:
		pause_room_button = _button(navigation, "Birlikte", Vector2(200, 88), _open_room)
		pause_room_leave = _button(navigation, "Odadan çık", Vector2(226, 88), _leave_room)
	pause_menu_button = _button(navigation, "Ana menü", Vector2(226, 88),
			func() -> void: _change_level(Game.level_id(), false))
	pause_map_button = _button(navigation, "Harita", Vector2(264, 88), func() -> void: _open_overlay("map"))
	pause_map_button.theme_type_variation = &"Continue"
	_set_icon(pause_map_button, &"map", 36)
	# The village has no goals and nothing to restart; its way out is the title screen.
	_pause_leave = leave
	_pause_rows = [column, first, extra, _row(column, 12)]
	for row: Control in [first, leave, extra, _pause_rows[3]]:
		for button: Control in row.get_children():
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## The photo and the album button end their rows, or stand below on a high and narrow screen.
func _lay_pause(upright: bool) -> void:
	_pause_rows[0].custom_minimum_size.x = 718.0 if upright else 930.0
	photo_button.reparent(_pause_rows[3 if upright else 1], false)
	pause_album_button.reparent(_pause_rows[3 if upright else 2], false)
	_pause_rows[3].visible = upright


func _build_result() -> void:
	var parts := _build_dialog(16.0)
	result_screen = parts[0]
	result_panel = parts[1]
	_result_stack = parts[2]
	_heading(_result_stack, "Bölüm tamam!", 46)
	_result_body = _row(_result_stack, 18)
	var column := _column(_result_body, 6)
	column.custom_minimum_size = Vector2(640, 0)
	_goals(column, 98.0, 23, 232.0, result_stars, result_goal_labels)
	var medal_row := _row(column, 14)
	medal_disc = _icon(medal_row, MedalDisc.new(), Vector2(56, 56))
	# The gap to the next medal stands beside the disc, under the time: the card has no row to spare.
	var medal_lines := _column(medal_row, 0)
	var time_line := _row(medal_lines, 14)
	medal_label = _label(time_line, "", 29, Color.WHITE, true)
	result_time = _label(time_line, "", 29, Color.WHITE, true)
	record_label = _label(time_line, "Yeni rekor!", 24, ACCENT, true)
	result_medal_note = _label(medal_lines, "", 22)
	result_medal_note.visible = false
	var counts := _row(column, 14)
	result_coins = _result_counter(counts, CoinIcon.new())
	result_friends = _result_counter(counts, PawIcon.new())
	var found := _row(column, 14)
	_treasure_row(found, 36.0, 4, result_treasures)
	result_treasure_label = _label(found, "", 25)
	result_best = _label(found, "", 25)
	reward_chest = RewardChest.new()
	reward_chest.build(self, _result_body)
	var onward := _row(_result_stack, 12)
	next_level_button = _button(onward, "Sonraki bölüm", Vector2(330, 92), _next_level)
	result_hub_button = _button(onward, "Köye dön", Vector2(298, 92), _go_to_village)
	var buttons := _row(_result_stack, 12)
	again_button = _button(buttons, "Tekrar oyna", Vector2(218, 92), func() -> void: Game.restart_level())
	result_map_button = _button(buttons, "Harita", Vector2(179, 92), func() -> void: _open_overlay("map"))
	menu_button = _button(buttons, "Ana menü", Vector2(219, 92), func() -> void: _change_level(Game.level_id(), false))
	for button: Button in [again_button, result_map_button, menu_button]:
		button.add_theme_font_size_override("font_size", 26)
	_set_icon(result_hub_button, &"home", 36)
	_set_icon(result_map_button, &"map", 31)
	_result_show = ResultShow.new(self, [result_screen.get_child(0), result_panel])


func _result_counter(parent: Node, icon: Control) -> Label:
	var card := _card(parent, Vector2(0, 58), 24)
	card.add_theme_stylebox_override("panel", _plate(24, Tokens.CREAM))
	var row := _row(card, 8)
	_icon(row, icon, Vector2(46, 46))
	return _label(row, "", 25, Tokens.INK, true)


func _lay_result(upright: bool) -> void:
	_fit_safe_dialog(result_screen)
	var chest: Control = reward_chest.card
	var parent: Control = _result_stack if upright else _result_body
	if chest.get_parent() != parent:
		chest.reparent(parent, false)
		if upright:
			parent.move_child(chest, 2)


func _make_primary(button: Button) -> void:
	button.theme_type_variation = &"Primary"


## A button that cannot be pressed now shakes its head.
func _shake_when_locked(button: Button) -> void:
	button.gui_input.connect(func(event: InputEvent) -> void:
		var pressed: bool = event is InputEventMouseButton and event.pressed or event.is_action_pressed("ui_accept")
		if button.disabled and pressed:
			Sfx.play(&"click", 0.7)
			Anim.shake(button))


# --- menus -----------------------------------------------------------------

func _build_rooms() -> void:
	room_view = load("res://scripts/ui/room_view.gd").new()
	add_child(room_view)
	room_view.build(self)
	Game.net.state_changed.connect(_room_menu_changed)
	Game.net.roster_changed.connect(_room_menu_changed)
	Game.room_flow.room_arrived.connect(_open_arrived_room)
	Game.room_flow.follow_changed.connect(_room_follow_card)


func _room_menu_changed(_next: int = -1) -> void:
	pause_room_leave.visible = Game.room_active
	pause_menu_button.visible = Game.in_hub or Game.room_active
	pause_heading.text = "Birlikte" if Game.room_active else (Game.HUB.name if Game.in_hub else "Duraklatıldı")
	pause_room_note.visible = Game.room_active and not Game.in_hub
	var can_travel: bool = not Game.room_active or Game.net.is_host()
	restart_button.visible = can_travel
	pause_hub_button.visible = can_travel
	photo_button.visible = true
	pause_map_button.visible = not Game.room_active
	result_map_button.visible = not Game.room_active
	if Game.state == Game.State.WON:
		result_hub_button.visible = can_travel
		again_button.visible = can_travel
		next_level_button.visible = can_travel and Game.next_level_id() != "" and Game.level_unlocked(Game.next_level_id())
	_room_follow_card()


func _room_follow_card() -> void:
	var following: bool = Game.room_flow.follow_until > 0 and Game.net.state == Game.net.State.IN_ROOM
	if following and Game.state == Game.State.PAUSED:
		Game.set_paused(false)
	elif following and Game.state == Game.State.TITLE and Game.in_hub:
		Game.close_hub_menu()
	elif Game.state == Game.State.WON:
		result_screen.visible = not following
		room_view.allow_signs(following)


func _open_arrived_room() -> void:
	Game.set_paused(true)
	_open_room()


func _open_room() -> void:
	_cancel_wait()
	_overlay = "room"
	room_view.open()
	Sfx.play(&"ui_open")
	_show_screens()


func _leave_room() -> void:
	Game.room_flow.leave()
	_focus_later.call_deferred(pause_room_button)


func _open_shop() -> void:
	if not _wait(shop_button, &"wait_for_world", _open_shop):
		_open_overlay("shop")


func _open_overlay(overlay: String) -> void:
	_cancel_wait()
	# Preserve the staged world handoff for both title and village entry.
	if overlay == "shop":
		Game.world_wanted.emit()
	_overlay = overlay
	Sfx.play(&"ui_open")
	if overlay == "shop":
		Game.cancel_preview()
	elif overlay == "settings":
		settings_view.turn_to(0, false)
		if Game.room_flow != null:
			settings_view.refresh()
	elif overlay == "album":
		album_view.open()
	elif overlay == "map":
		if result_screen.visible:
			_result_show.finish()
			result_screen.hide()
		world_map.open()
	_show_screens()
	if overlay == "shop":
		wardrobe.open()
	var buttons := {"shop": wardrobe.worn_cell() if overlay == "shop" else null, "animals": animals_done_button, "help": help_back_button,
			"photo": photo_view.shoot_button, "photos": photo_page.first_button(),
			"album": album_view.stickers[0], "map": world_map.first_button() if overlay == "map" else null}
	_focus_later.call_deferred(buttons.get(overlay, settings_back_button))


## A row of the settings that opens something else: "place_buttons", "reset_all", "erase_progress".
func settings_action(key: String) -> void:
	_sub_from = settings_view.actions[key]
	if key == "ads_info":
		_overlay = key
		var back := settings_view.open_privacy()
		_show_screens()
		_focus_later.call_deferred(back)
		return
	if key in ["show_code", "enter_code", "undo_code"]:
		_overlay = "save_code"
		save_code_view.open(key)
		_show_screens()
		_focus_later.call_deferred(save_code_view.no_button)
		return
	_overlay = "place" if key == "place_buttons" else "confirm"
	if _overlay == "confirm":
		confirm_card.ask(key)
	Sfx.play(&"ui_open")
	_show_screens()
	_focus_later.call_deferred(place_view.save_button if _overlay == "place" else confirm_card.no_button)


## Everything won is gone; the world is built again on the title screen.
func erase_progress() -> void:
	if not _leaving:
		_leaving = true
		Game.erase_progress()


## The photo mode, unless something is going on that must end first.
func open_photo() -> void:
	var why := PhotoView.refusal()
	if why != "":
		Sfx.play(&"click", 0.7)
		Anim.shake(photo_button)
		Game.toast.emit(why)
		return
	_open_overlay("photo")


## The page with the pictures, or one of them, over the menu `from`.
func open_photos(from: String, number := 0) -> void:
	_photos_from = from
	photo_page.open(number)
	_open_overlay("photos")


func close_overlay() -> void:
	if _overlay == "room" and room_view.page == room_view.Page.WAIT:
		room_view._cancel()
	if photo_view.busy or (_overlay == "photos" and photo_page.step_back()):
		return
	var from := _overlay
	_overlay = ""
	if from == "map":
		_cancel_wait()
	if from != "":
		Sfx.play(&"ui_close")
	if from in ["confirm", "place", "save_code", "ads_info"]:
		_overlay = "settings"
		_show_screens()
		_focus_later.call_deferred(_sub_from)
		return
	if from == "photos":
		_overlay = _photos_from
		_show_screens()
		_focus_later.call_deferred(photo_view.pages_button if _overlay == "photo" else album_view.photos_button)
		return
	if Game.in_hub and Game.state == Game.State.TITLE:
		Game.close_hub_menu()
		return
	_show_screens()
	if from == "map":
		result_screen.visible = Game.state == Game.State.WON
		var button := title_map_button
		if Game.state == Game.State.WON:
			button = result_map_button
		elif Game.state == Game.State.PAUSED:
			button = pause_map_button
		_focus_later.call_deferred(button)
	elif from == "shop":
		_focus_later.call_deferred(shop_button)
	elif from == "settings":
		_focus_later.call_deferred(pause_settings_button if Game.state == Game.State.PAUSED
				else settings_button)
	elif from == "photo":
		_focus_later.call_deferred(photo_button)
	elif from == "album":
		_focus_later.call_deferred(pause_album_button if Game.state == Game.State.PAUSED else album_button)
	elif from == "help":
		_focus_later.call_deferred(pause_help_button if Game.state == Game.State.PAUSED else help_button)
	elif from == "room":
		_focus_later.call_deferred(pause_room_button if Game.state == Game.State.PAUSED else title_room_button)


func _show_screens() -> void:
	var state: int = Game.state
	var picking := _overlay == "animals"
	title_screen.visible = picking or (state == Game.State.TITLE and _overlay == "" and not Game.in_hub)
	for part: Control in [title_top, title_controls, total_panel]:
		part.visible = not picking
	animals_heading.visible = picking
	animals_done_button.visible = picking
	shop_screen.visible = _overlay == "shop"
	var dialogs := {pause_screen: state == Game.State.PAUSED and _overlay == "",
			settings_screen: _overlay == "settings", help_screen: _overlay == "help",
			confirm_card.screen: _overlay == "confirm", save_code_view.screen: _overlay == "save_code",
			photo_page.screen: _overlay == "photos", album_view.screen: _overlay == "album",
			world_map.screen: _overlay == "map"}
	if is_instance_valid(room_view):
		dialogs[room_view.screen] = _overlay == "room"
		room_view.allow_signs(state == Game.State.PLAYING and _overlay == "")
	if settings_view.privacy_screen:
		dialogs[settings_view.privacy_screen] = _overlay == "ads_info"
	_show_dialogs(dialogs)
	place_view.set_open(_overlay == "place")
	photo_view.set_open(_overlay == "photo" or (_overlay == "photos" and _photos_from == "photo"))
	photo_view.set_covered(_overlay == "photos")
	if _overlay != "photos":
		photo_page.close()
	wallet.visible = not photo_view.visible and (title_screen.visible or shop_screen.visible or Game.in_hub)
	if is_instance_valid(diorama):
		diorama.set_shown(state == Game.State.TITLE and _overlay != "shop" and not picking)
		if state != Game.State.TITLE:
			diorama.queue_free()
			diorama = null
	_lay_title()
	_update_preview_light()
	_place_toast()


## Opens and closes the dialogs. One that opens takes over the dimmer of the one before it; after
## the last one a stand-in shrinks away that sees no touch, so that the game goes on at once.
func _show_dialogs(shown: Dictionary) -> void:
	var before: Array = _dialogs.filter(func(parts: Array) -> bool: return shown.has(parts[0]) and parts[0].visible)
	if is_instance_valid(_leaving_panel):
		_leaving_panel.queue_free()
	for parts in _dialogs:
		var screen: Control = parts[0]
		if not shown.has(screen) or screen.visible == shown[screen]:
			continue
		screen.visible = shown[screen]
		var dim: Control = screen.get_child(0)
		if screen.visible:
			Anim.settle(dim)
			if before.is_empty():
				Anim.slide_in(dim, Vector2.ZERO, 0.2)
			Anim.open(parts[1], parts[2])
		else:
			Anim.settle(parts[1])
			for row: Control in parts[2].get_children():
				Anim.settle(row)
			if not shown.values().has(true):
				_leaving_panel = Anim.leave(root, dim, parts[1])


## The title comes in softly the first time.
func _slide_title() -> void:
	if not _title_seen:
		_title_seen = true
		Anim.slide_in(title_top, Vector2(0, -40), 0.4)
		Anim.slide_in(title_controls, Vector2(-40, 0), 0.32, 0.06)
		Anim.slide_in(title_picker, Vector2(0, 50), 0.35, 0.15)
		for corner: Control in [total_panel, wallet]:
			Anim.slide_in(corner, Vector2(0, -40), 0.3, 0.2)


## The texts of a card change in the direction of the arrow.
func _slide_card(lines: Control, step: int) -> void:
	Anim.slide_in(lines, Vector2(46.0 * step, 0), 0.22)


func _step_animal(step: int) -> void:
	_animal_step = step
	Game.cycle_character(step)
	_animal_step = 0


## The menus look at the animal's front, which the level's sun mostly leaves in shade. While they
## do (title, animal picker, shop, result) a soft light without a shadow shines from the camera
## onto the animal alone. It adds no draw call and is gone during play.
func _update_preview_light() -> void:
	var camera := get_viewport().get_camera_3d()
	var shown: bool = (Game.state == Game.State.TITLE and not shop_screen.visible) or Game.state == Game.State.WON or photo_view.visible
	# The title can be on screen before there is a player: its picture is lit all the same.
	if not shown or camera == null or not (is_instance_valid(Game.player) or is_instance_valid(diorama)):
		if is_instance_valid(_preview_light):
			_preview_light.queue_free()
		_preview_light = null
		return
	if not is_instance_valid(_preview_light):
		_preview_light = DirectionalLight3D.new()
		_preview_light.name = "PreviewLight"
		_preview_light.rotation_degrees = Vector3(-12.0, 18.0, 0.0)
		_preview_light.light_color = Color(1.0, 0.97, 0.92)
		_preview_light.light_specular = 0.0
		_preview_light.light_cull_mask = PREVIEW_LAYER
		_preview_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		camera.add_child(_preview_light)
	elif _preview_light.get_parent() != camera:
		_preview_light.reparent(camera, false)
	var on_title := is_instance_valid(diorama) and diorama.visible
	var place := "hub" if on_title else Look.current_place()
	_preview_light.light_energy = Look.PLACES.get(place, Look.PLACES.meadow).fill
	if on_title:
		diorama.light_front(PREVIEW_LAYER)
	if not is_instance_valid(Game.player):
		return
	for part: VisualInstance3D in Game.player.find_children("*", "VisualInstance3D", true, false):
		part.layers |= PREVIEW_LAYER


## Shows the neighbouring level on the title screen. An open one is loaded right away (the
## scene reloads to the title); a locked one is only named, with its lock.
func _step_level(step: int) -> void:
	if _leaving:
		return
	# Köy waits for the village whatever level is named; Oyna and brave mode wait for that level.
	if _wait_button != title_hub_button:
		_cancel_wait()
	_level_shown = posmod(_level_shown + step, Game.LEVELS.size())
	var id: String = Game.LEVELS[_level_shown].id
	if id != Game.level_id() and Game.level_unlocked(id):
		Game.set_level(id, false, false, true)
	_refresh_level()
	_slide_card(_level_lines, step)


func _on_play() -> void:
	if _leaving:
		return
	if not Game.is_hub_seen():
		_go_to_village()
		return
	var id: String = Game.LEVELS[_level_shown].id
	if not Game.level_unlocked(id) or not Game.character_free(Game.shown_character_id()):
		return
	if Game.room_active:
		_change_level(id, true)
		return
	Game.boot_pressed()
	if not _wait(play_button, &"wait_for_levels", _on_play):
		_change_level(id, true)


func _change_level(id: String, start: bool) -> void:
	if _leaving:
		return
	if Game.state == Game.State.WON:
		_leave_result(_load_level.bind(id, start))
	else:
		_load_level(id, start)


func _leave_result(next: Callable) -> void:
	_leaving = true
	var buttons := [next_level_button, result_hub_button, again_button, result_map_button, menu_button]
	Ads.level_break(func() -> void:
		for button: Button in buttons:
			button.disabled = false
		next.call())
	if Ads.showing:
		for button: Button in buttons:
			button.disabled = true


func _load_level(id: String, start: bool) -> void:
	if not start and (Game.room_active or not Game.room_place.is_empty()):
		_leaving = true
		Game.return_to_title()
		return
	_leaving = Game.set_level(id, start)


## A button of the title that needs what is still being built (`loader`, main.gd): it says so, shows
## the steps done and presses itself when they are. True while there is something to wait for.
func _wait(button: Button, method: StringName, then: Callable) -> bool:
	if loader == null:
		return false
	if button == _wait_button:
		return true
	_cancel_wait()
	if not loader.call(method, func() -> void:
			_end_wait()
			then.call()):
		return false
	_wait_button = button
	_wait_text = button.text
	button.text = WAIT_TEXT
	_lay_plates()
	var sign_over := WaitSign.new()
	sign_over.loader = loader
	button.add_child(sign_over)
	sign_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wait_sign = sign_over
	return true


func _end_wait() -> void:
	if _wait_button == null:
		return
	_wait_button.text = _wait_text
	_lay_plates()
	_wait_sign.queue_free()
	_wait_sign = null
	_wait_button = null


## The texts above were written anew. A button that can still be pressed goes on waiting.
func _keep_waiting() -> void:
	if _wait_button == null:
		return
	if _wait_button.disabled or not _wait_button.visible:
		_cancel_wait()
		return
	_wait_text = _wait_button.text
	_wait_button.text = WAIT_TEXT


## Something else was chosen instead.
func _cancel_wait() -> void:
	if _wait_button == null:
		return
	loader.call(&"cancel_wait")
	_end_wait()


func _go_to_village() -> void:
	if _leaving:
		return
	if Game.state == Game.State.WON:
		_leave_result(_enter_village)
	else:
		_enter_village()


func _enter_village() -> void:
	_leaving = false
	if Game.room_active:
		Game.room_flow.choose(Game.HUB.id)
		return
	# A play that went another way (a test, a save code) leaves no wait behind.
	if Game.state != Game.State.TITLE:
		_end_wait()
	if not _leaving:
		Game.boot_pressed()
		var wait_target: Button = title_hub_button if Game.is_hub_seen() and title_hub_button.visible else play_button
		if _wait(wait_target, &"wait_for_world", _go_to_village):
			return
		_leaving = true
		if Game.enter_hub():
			_leaving = false


func _next_level() -> void:
	var id := Game.next_level_id()
	if id != "":
		_change_level(id, true)


func _refresh_level() -> void:
	var seen: bool = Game.is_hub_seen()
	var id: String = Game.LEVELS[_level_shown].id
	var open: bool = not seen or Game.level_unlocked(id)
	var record := Game.level_record(id)
	level_label.text = Game.level_name(id) if seen else Game.HUB.name
	_island.level_id = id if seen else Game.HUB.id
	_island.queue_redraw()
	level_prev_button.visible = seen
	level_next_button.visible = seen
	_level_lines.get_child(1).visible = seen
	best_label.get_parent().visible = seen
	title_hub_button.visible = seen
	if seen:
		_fill_stars(title_stars, int(record.stars))
		_fill_treasures(title_treasures, id)
	total_label.text = "%d/%d" % [Game.total_stars(), Game.max_stars()]
	total_treasure_label.text = "%d/%d" % [Game.total_treasures(), Game.max_treasures()]
	lock_icon.visible = not open
	if seen:
		var medal: int = clampi(record.medal, 0, 3)
		if not open:
			best_label.text = tr("Önce: %s") % Game.level_name(Game.level_entry(id).needs)
		elif record.best_time > 0.0 or record.done:
			# Done with no time: only finished with help so far.
			best_label.text = tr("En iyi: %s") % format_time_exact(record.best_time) if record.best_time > 0.0 \
					else tr("Bitirildi, rekor yok")
			if medal > 0:
				best_label.text += "  •  %s" % tr(MEDAL_NAMES[medal])
		else:
			best_label.text = "Yeni bölüm" if id in ["cave", "palm"] and not record.done else "Henüz bitmedi"
	_refresh_play()
	_lay_title()


## A locked level or a locked animal cannot be started.
func _refresh_play() -> void:
	var seen: bool = Game.is_hub_seen()
	var id: String = Game.LEVELS[_level_shown].id
	var open: bool = (not seen or Game.level_unlocked(id)) \
			and Game.character_free(Game.shown_character_id())
	brave_view.refresh_title(id)
	if not seen:
		brave_view.title_button.visible = false
	play_button.disabled = not open
	play_button.text = "Oyna" if open else "Kilitli"
	play_button.get_node(^"Glow").refresh()
	_keep_waiting()


## Marks the treasures of a level (default: the current one) that have been found.
func _fill_treasures(icons: Array[TreasureIcon], id := "") -> void:
	for i in icons.size():
		icons[i].set_filled(Game.has_treasure(id, i))


func _treasure_text() -> String:
	return tr("Gizli hazine: %d/%d") % [Game.level_treasures(), Game.TREASURES_PER_LEVEL]


## Fills the stars whose bit (Game.STAR_*, in order) is set.
func _fill_stars(stars: Array[StarIcon], bits: int) -> void:
	for i in stars.size():
		stars[i].set_star(bits & (1 << i) != 0)


func _step_setting(key: String, direction: int) -> void:
	var info := Rows.step_info(key)
	var value := snappedf(float(Game.setting(key)) + direction * info.step, info.step)
	Game.set_setting(key, clampf(value, info.min, info.max))


func _refresh_settings() -> void:
	settings_view.refresh()
	hearts_view.refresh()
	_refresh_sound_button()
	time_label.get_parent().get_parent().visible = Game.brave or bool(Game.setting("show_clock"))
	_on_seconds_changed(int(Game.time))
	fps_label.visible = bool(Game.setting("show_fps"))
	if result_screen.visible and Motion.reduced() and _result_show.is_running():
		_result_show.finish()
	if fps_label.visible == _fps_timer.is_stopped():
		if fps_label.visible:
			_count_frames()
			_fps_timer.start()
		else:
			_fps_timer.stop()
	_place_gate_card.call_deferred()


## Another language: plain texts change by themselves, those with numbers and names are made again.
func _retranslate() -> void:
	_refresh_level()
	_on_character_changed(Game.character_id())
	wardrobe.refresh()
	_refresh_sound_button()
	settings_view.refresh()
	pause_treasure_label.text = _treasure_text()
	_refresh_pause_brave()
	_fill_result_texts()
	if is_instance_valid(room_view):
		room_view.refresh()
	world_map.retranslate()
	reward_chest.retranslate()
	if _gate_shown != "":
		show_gate(_gate_shown)


## Fills the card of a level in the village and shows it; "" hides it.
func show_gate(id: String) -> void:
	_gate_shown = id
	gate_card.visible = id != ""
	if id == "":
		return
	var record := Game.level_record(id)
	brave_view.refresh_gate(id)
	gate_name.text = Game.level_name(id)
	_fill_stars(gate_stars, int(record.stars))
	_fill_treasures(gate_treasures, id)
	gate_treasure_label.text = "%d/%d" % [Game.level_treasures(id), Game.TREASURES_PER_LEVEL]
	if Game.level_coins_text(id) != "":
		gate_treasure_label.text += "   " + Game.level_coins_text(id)
	var medal: int = clampi(record.medal, 0, 3)
	var unfinished := "Yeni bölüm" if id in ["cave", "palm"] and not record.done else "Henüz bitmedi"
	if record.done:
		unfinished = tr("Bitirildi, rekor yok")
	gate_best.text = tr("En iyi süre: %s") % format_time_exact(record.best_time) if record.best_time > 0.0 else unfinished
	if (record.best_time > 0.0 or record.done) and medal > 0:
		gate_best.text += "  •  %s" % tr(MEDAL_NAMES[medal])
	gate_best.add_theme_color_override("font_color", MEDAL_COLORS[medal].darkened(0.55) if medal > 0 else Tokens.INK)
	gate_hint.text = "Girmek için halkada bekle" if Game.level_unlocked(id) \
			else tr("Önce: %s") % Game.level_name(Game.level_entry(id).needs)
	_place_gate_card()
	_appear(gate_card)


## Between the stick and the buttons; above them where that is too narrow.
func _place_gate_card() -> void:
	gate_card.reset_size()
	var box := gate_card.get_combined_minimum_size()
	var span: Vector2 = touch.free_span()
	var spot := Vector2((span.x + span.y - box.x) * 0.5, root.size.y - 14.0 - box.y)
	if span.y - span.x < box.x + 16.0:
		spot = Vector2((root.size.x - box.x) * 0.5, maxf(touch.buttons_top() - box.y - 20.0, 124.0))
	gate_card.position = spot
	gate_card.pivot_offset = box * 0.5


## Toasts stand below the counters; in the village, where the villagers' speech bubbles are, they
## stand in the top row between the coins and the pause button if there is room. In the photo mode
## and over the pause and result cards they go where there is no text and no button.
func _place_toast() -> void:
	var up := Game.in_hub and root.size.x > root.size.y
	var under := 124.0
	if run_strip != null and run_strip.visible:
		under = maxf(under, MARGIN + run_strip.size.y * run_strip.scale.y + 12.0)
	var area := Rect2(0, MARGIN - 5.0 if up else under, root.size.x, 70.0)
	if _overlay == "photo" and photo_view.visible:
		area = _photo_toast_area()
	elif pause_screen.visible:
		area = _dialog_toast_area(pause_screen, pause_panel)
	elif result_screen.visible:
		area = _dialog_toast_area(result_screen, result_panel)
	elif is_instance_valid(_covered_title):
		area = _title_toast_area(_covered_title)
	_fit_toast(area.size)
	_toast_holder.position = area.position
	_toast_holder.size = area.size


## Between the two buttons of the top row; upright that is too narrow: below it, left of the arrows.
func _photo_toast_area() -> Rect2:
	var back: Button = photo_view.back_button
	if root.size.x > root.size.y:
		var from := back.position.x + back.size.x + 16.0
		return Rect2(from, back.position.y, photo_view.pages_button.position.x - 16.0 - from, back.size.y)
	return Rect2(SIDE, back.position.y + back.size.y + 12.0, photo_view.near_button.position.x - 12.0 - SIDE, 120.0)


## Below the card, or above it and under the counters; else in the place of its heading.
func _dialog_toast_area(screen: Control, panel: PanelContainer) -> Rect2:
	var center: Control = screen.get_child(1)
	# The places of the layout: the card may still be on its way in.
	var card := Rect2(screen.position + center.position + panel.position, panel.size)
	var view := get_viewport().get_visible_rect().size
	var bottom := minf((view.y - Native.safe_insets(view).w - root.position.y) / root.scale.y, root.size.y)
	var middle := card.get_center().x
	var half := minf(middle, root.size.x - middle)
	if bottom - card.end.y >= 76.0:
		return Rect2(middle - half, card.end.y + 6.0, half * 2.0, 70.0)
	if card.position.y >= 200.0:
		return Rect2(middle - half, card.position.y - 76.0, half * 2.0, 70.0)
	return _title_toast_area(_menu_title(panel))


## The row of a menu's heading.
func _title_toast_area(title: Label) -> Rect2:
	var place := root.get_global_transform().affine_inverse() * title.get_global_rect()
	var half := minf(place.get_center().x, root.size.x - place.get_center().x)
	return Rect2(place.get_center().x - half, place.get_center().y - 35.0, half * 2.0, 70.0)


## A toast wider than its place breaks into lines, with smaller letters if those get too high.
func _fit_toast(room: Vector2) -> void:
	var padding := toast_panel.get_theme_stylebox("panel").get_minimum_size()
	var star := 50.0 if toast_star.visible else 0.0
	var wide := room.x - padding.x - star
	var font := toast_label.get_theme_font(&"font")
	var text := toast_label.text
	var letters := 28
	var one_line := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	while one_line > wide and letters > MIN_FONT and font.get_multiline_string_size(text,
			HORIZONTAL_ALIGNMENT_CENTER, wide, letters).y > room.y - padding.y:
		letters -= 1
		one_line = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	toast_label.add_theme_font_size_override("font_size", letters)
	var wraps := one_line > wide
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wraps else TextServer.AUTOWRAP_OFF
	toast_label.custom_minimum_size.x = floorf(wide) if wraps else 0.0
	toast_panel.reset_size()


## The open menu over the game, or null.
func _open_menu() -> Control:
	for parts in _dialogs:
		if parts[0].visible:
			return parts[1]
	return null


func _menu_title(panel: Control) -> Label:
	for label: Label in panel.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.theme_type_variation == &"Display" \
				and label.get_theme_font_size("font_size") >= 36:
			return label
	return null


## A message never lies over the texts of a menu: it stands where the title is, which steps back
## for that long, and where there is no title it waits. Returns whether it has to wait.
func _seat_toast() -> bool:
	if is_instance_valid(_covered_title):
		_covered_title.self_modulate.a = 1.0
	_covered_title = null
	var menu := _open_menu()
	if menu == null:
		return _overlay in ["shop", "place"]
	var title := _menu_title(menu)
	if title == null:
		return true
	# Over the pause and result cards there may be room outside of the card.
	for parts: Array in [[pause_screen, pause_panel], [result_screen, result_panel]]:
		if menu == parts[1] and _dialog_toast_area(parts[0], parts[1]) != _title_toast_area(title):
			return false
	_covered_title = title
	return false


# --- reactions -------------------------------------------------------------

func show_result(stats: Dictionary) -> void:
	_result_stats = stats
	result_stars[0].get_parent().get_parent().visible = not stats.get("brave", false)
	_fill_result_texts()
	var medal: int = clampi(stats.get("medal", 0), 0, 3)
	medal_disc.visible = medal > 0
	medal_disc.color = MEDAL_COLORS[medal]
	medal_disc.queue_redraw()
	medal_label.visible = medal > 0
	medal_label.text = MEDAL_NAMES[medal]
	var best: float = stats.get("best_time", 0.0)
	result_best.visible = best > 0.0
	record_label.visible = stats.get("new_best", false)
	_fill_treasures(result_treasures)
	var fresh: int = stats.get("new_stars", 0)
	var run: int = stats.get("stars", 0)
	reward_chest.prepare(int(stats.get("coins", 0)), fresh)
	_overlay = ""
	_show_screens()
	var next := Game.next_level_id()
	next_level_button.visible = next != "" and Game.level_unlocked(next)
	result_hub_button.custom_minimum_size.x = 298.0 if next_level_button.visible else 640.0
	# One gold button: on to the next level, or else to the map.
	_make_primary(next_level_button)
	result_map_button.theme_type_variation = &"" if next_level_button.visible else &"Primary"
	ToyBox.link_focus([[next_level_button, result_hub_button], [again_button, result_map_button, menu_button]])
	top_bar.visible = false
	result_screen.visible = true
	if is_instance_valid(room_view):
		_room_menu_changed()
	_result_show.start(int(stats.get("stars_best", 0)) | run | fresh, fresh, run)
	result_screen.modulate.a = 0.0
	result_panel.pivot_offset = result_panel.get_combined_minimum_size() * 0.5
	result_panel.scale = Vector2.ONE if Motion.reduced() else Vector2(0.6, 0.6)
	var tween := Anim.tween(self).set_parallel(true)
	tween.tween_property(result_screen, "modulate:a", 1.0, 0.25)
	tween.tween_property(result_panel, "scale", Vector2.ONE, 0.45) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Focus late, so a jump key still held at the goal does not restart at once.
	if _result_focus:
		_result_focus.kill()
	_result_focus = Anim.tween(self)
	_result_focus.tween_interval(0.95)
	_result_focus.tween_callback(func() -> void:
		# Whoever has been to the map in the meantime keeps the button they came back to.
		var held := get_viewport().gui_get_focus_owner()
		if _overlay == "" and result_screen.visible and (held == null or not result_screen.is_ancestor_of(held)):
			_focus_later(next_level_button if next_level_button.visible else again_button))


## `share` below 1: time and coins are still counting up.
func _fill_result_texts(share := 1.0) -> void:
	result_time.text = (tr("Cesur mod") + " • " if _result_stats.get("brave", false) else "") \
			+ tr("Süre: %s") % format_time_exact(_result_stats.get("time", 0.0) * share)
	result_coins.text = tr("Altın para: %d") % roundi(_result_stats.get("coins", 0) * share)
	result_friends.text = tr("Kurtarılan dostlar: %d/%d") % [roundi(int(_result_stats.get("friends", 0)) * share),
			_result_stats.get("friends_total", 0)]
	result_best.text = tr("En iyi: %s") % format_time_exact(_result_stats.get("best_time", 0.0))
	result_treasure_label.text = _treasure_text()
	_fill_medal_note()


func _fill_medal_note() -> void:
	if _result_stats.is_empty() or _result_stats.get("brave", false):
		result_medal_note.visible = false
		return
	if _result_stats.get("assisted", false):
		result_medal_note.text = "Yardımla bitirdin: rekor sayılmadı"
		result_medal_note.visible = true
		return
	var medal: int = clampi(_result_stats.get("medal", 0), 0, 3)
	if medal >= 3:
		result_medal_note.visible = false
		return
	var limit: float = Game.medal_times[2 - medal]
	var tenths: int = maxi(ceili((float(_result_stats.get("time", 0.0)) - limit) * 10.0), 1)
	var prompts: Array[String] = ["Bronz için %s sn daha hızlı", "Gümüş için %s sn daha hızlı", "Altın için %s sn daha hızlı"]
	result_medal_note.text = tr(prompts[medal]) % ("%.1f" % (tenths / 10.0))
	result_medal_note.visible = true


func _refresh_pause_brave() -> void:
	var show_brave: bool = Game.brave and not Game.in_hub
	pause_brave_label.visible = show_brave
	if not show_brave:
		return
	var record: Dictionary = Brave.record(Game.level_id())
	if record.done:
		pause_brave_label.text = tr("Cesur mod • En iyi: %s") % format_time_exact(record.best_time)
	else:
		pause_brave_label.text = tr("Cesur mod: 2 kalp. Ödül: %d altın") % Brave.REWARD


func _on_state_changed(state: int) -> void:
	var before := _last_state
	_last_state = state
	_overlay = ""
	run_row.visible = not Game.in_hub
	treasure_view.visible = not Game.in_hub and not Game.brave
	run_strip.visible = not Game.in_hub
	_fit_strip.call_deferred()
	pause_level_info.visible = not Game.in_hub and not Game.brave
	pause_room_note.visible = Game.room_active and not Game.in_hub
	_refresh_pause_brave()
	_pause_leave.visible = not Game.in_hub
	pause_menu_button.visible = Game.in_hub
	pause_heading.text = Game.HUB.name if Game.in_hub else "Duraklatıldı"
	if is_instance_valid(room_view):
		_room_menu_changed()
	_place_toast()
	_show_screens()
	top_bar.visible = state == Game.State.PLAYING or state == Game.State.PAUSED
	if state != Game.State.WON:
		result_screen.visible = false
		_result_show.stop()
	match state:
		Game.State.TITLE:
			_refresh_level()
			_focus_later.call_deferred(play_button if not play_button.disabled
					else level_prev_button if level_prev_button.visible else prev_button)
			_slide_title()
		Game.State.PAUSED:
			_clear_toasts()
			_refresh_sound_button()
			_refresh_pause_brave()
			_fill_stars(pause_stars, int(Game.level_record().stars))
			_fill_treasures(pause_treasures)
			pause_treasure_label.text = _treasure_text()
			_focus_later.call_deferred(resume_button)
			if before == Game.State.PLAYING:
				Sfx.play(&"ui_open")
		Game.State.PLAYING:
			if before == Game.State.PAUSED:
				Sfx.play(&"ui_close")
			_on_seconds_changed(int(Game.time))
			_fill_treasures(treasure_slots)
			var focused := get_viewport().gui_get_focus_owner()
			if focused:
				focused.release_focus()


func _toggle_sound() -> void:
	Game.set_muted(not Game.save.muted)
	_refresh_sound_button()


func _refresh_sound_button() -> void:
	sound_button.text = "Ses: Kapalı" if Game.save.muted else "Ses: Açık"
	_set_icon(sound_button, &"sound_off" if Game.save.muted else &"sound_on", 34)


func _on_character_changed(_id: String) -> void:
	if shop_screen.visible:
		wardrobe.refresh()
		wardrobe.refresh_preview()
	var id := Game.shown_character_id()
	var missing := Game.character_missing(id)
	character_label.text = Game.character_name(id)
	coat_button.text = Game.coat_label(id)
	coat_button.visible = missing == 0 and not Game.coat_name(id).is_empty()
	if _animal_step != 0:
		_slide_card(_animal_lines, _animal_step)
	character_lock.visible = missing > 0
	character_need_row.visible = missing > 0
	character_need.text = tr("%d hazine daha") % missing
	# A locked animal is only looked at: the button then goes back without a change.
	animals_done_button.text = "Tamam" if missing == 0 else "Geri"
	_refresh_play()
	_lay_title()


func _on_treasure_collected(index: int, count: int) -> void:
	_fill_treasures(treasure_slots)
	_pop(treasure_slots[index], 2.2)
	Game.toast.emit(tr("Gizli hazine! %d/%d") % [count, Game.TREASURES_PER_LEVEL])


func _on_character_unlocked(id: String) -> void:
	Game.toast.emit(tr("Yeni hayvan: %s!") % Game.character_name(id))


func _on_bank_changed(bank: int) -> void:
	var text := str(bank)
	if wallet_label.text != text:
		wallet_label.text = text
		_pop(wallet_label)
	wallet.reset_size()
	if title_screen.visible:
		_lay_title()
	if shop_screen.visible:
		wardrobe.refresh()


func _on_hat_changed(_id: String) -> void:
	if shop_screen.visible:
		wardrobe.refresh()
		wardrobe.refresh_preview()


func _on_seconds_changed(seconds: int) -> void:
	time_label.text = (tr("Cesur mod") + " • " if Game.brave else "") + format_time(seconds)
	if Game.brave and not Game.setting("show_clock"):
		time_label.text = "Cesur mod"


func _on_coins_changed(count: int) -> void:
	if coin_label.text != str(count):
		coin_label.text = str(count)
		_pop(coin_label)


func _on_friends_changed(rescued: int, total: int) -> void:
	var text := "%d/%d" % [rescued, total]
	if friends_label.text != text:
		friends_label.text = text
		_pop(friends_label)
	if total > 0 and rescued >= total:
		if not _all_friends_told:
			_all_friends_told = true
			Game.toast.emit("Bütün arkadaşlar kurtuldu! ★")
	else:
		_all_friends_told = false


func _on_hearts_changed(value: int, maximum: int) -> void:
	hearts_view.set_values(value, maximum)
	if value != _hearts_shown:
		if value < _hearts_shown:
			_damage_flash()
	_hearts_shown = value


## The red edge of the screen after a hit. With reduced motion it swells and leaves softly.
func _damage_flash() -> void:
	var calm := Motion.reduced()
	if calm and not Motion.may_flash(flash):
		return
	var old: Tween = _pops.get(flash)
	if old:
		old.kill()
	var tween := Anim.tween(self)
	if calm:
		tween.tween_property(flash, "modulate:a", 0.4, 0.25)
		tween.tween_property(flash, "modulate:a", 0.0, 0.7)
	else:
		flash.modulate.a = 1.0
		tween.tween_property(flash, "modulate:a", 0.0, 0.5)
	_pops[flash] = tween


func _pop(control: Control, from := 1.25) -> void:
	var old: Tween = _pops.get(control)
	if Motion.reduced():
		control.scale = Vector2.ONE
		var soft := Motion.fade(control)
		if soft:
			if old:
				old.kill()
			_pops[control] = soft
		return
	if old:
		old.kill()
	control.modulate.a = 1.0
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2(from, from)
	var tween := Anim.tween(self)
	tween.tween_property(control, "scale", Vector2.ONE, 0.25 if from < 1.5 else 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pops[control] = tween


## `text` is a key or already translated.
func _on_toast(text: String) -> void:
	text = tr(text)
	if text.is_empty():
		return
	var last: String = _toast_queue.back() if not _toast_queue.is_empty() \
			else (toast_label.text if _toast_left > 0.0 else "")
	if text != last:
		_toast_queue.append(text)
	_update_toast(0.0)


func _on_toast_cancelled(text: String) -> void:
	var shown_text := tr(text)
	if shown_text.is_empty():
		return
	_toast_queue = _toast_queue.filter(func(queued: String) -> bool: return queued != shown_text)
	var current := toast_label.text + (" ★" if toast_star.visible else "")
	if _toast_left > 0.0 and (toast_label.text == shown_text or current == shown_text):
		_hide_toast()
		_update_toast(0.0)


func _clear_toasts() -> void:
	_toast_queue.clear()
	_hide_toast()


func _hide_toast() -> void:
	_toast_left = 0.0
	toast_panel.visible = false
	toast_label.text = ""
	toast_star.visible = false
	if is_instance_valid(_covered_title):
		_covered_title.self_modulate.a = 1.0
		_covered_title = null


func _update_toast(delta: float) -> void:
	var busy := _toast_left > 0.0 or not _toast_queue.is_empty()
	if not busy and _covered_title == null:
		return
	var wait := _seat_toast()
	if wait or not busy:
		toast_panel.visible = false
		if is_instance_valid(_covered_title):
			_covered_title.self_modulate.a = 1.0
		return
	if _toast_left > 0.0:
		toast_panel.visible = true
		if is_instance_valid(_covered_title):
			_covered_title.self_modulate.a = 0.0
		_toast_left -= delta
		toast_panel.modulate.a = clampf(minf(_toast_left / TOAST_FADE,
				(TOAST_SECONDS - _toast_left) / 0.15), 0.0, 1.0)
		if _toast_left > 0.0:
			_place_toast()  # a card or the photo mode may open under it
			return
		toast_panel.visible = false
		if is_instance_valid(_covered_title):
			_covered_title.self_modulate.a = 1.0
	if not _toast_queue.is_empty():
		var text: String = _toast_queue.pop_front()
		# A closing star is drawn as a shape, the font has no glyph for it.
		toast_star.visible = text.ends_with("★")
		toast_label.text = text.trim_suffix("★").strip_edges()
		toast_panel.modulate.a = 0.0
		toast_panel.visible = true
		_place_toast()
		_toast_left = TOAST_SECONDS
		if is_instance_valid(_covered_title):
			_covered_title.self_modulate.a = 0.0


## Focus for keyboard and gamepad; skipped if the HUD left the tree in the meantime (a restart).
func _focus_later(button: Variant) -> void:
	if is_instance_valid(button) and button is Control and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()
