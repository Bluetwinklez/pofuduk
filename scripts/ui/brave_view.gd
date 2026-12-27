extends RefCounted
## Small choices on the title and on the gate card. Nothing is added to the world.

const Brave := preload("res://scripts/brave.gd")
const TITLE_WIDE := 192.0
## "Oyna" alone, and with the brave button beside it.
const PLAY_WIDE := 440.0
const PLAY_SHARED := 268.0

var title_button: Button
var gate_button: Button
var _hud: CanvasLayer


func _init(hud: CanvasLayer) -> void:
	_hud = hud


func add_title(row: Control) -> void:
	title_button = _hud._button(row, "Cesur mod", Vector2(TITLE_WIDE, 124), func() -> void:
		_start(Game.LEVELS[_hud._level_shown].id, title_button))
	title_button.add_theme_font_size_override("font_size", 24)
	# The icon over the words, a star once it is done.
	title_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


func add_gate(column: Control) -> void:
	gate_button = _hud._button(column, "Cesur mod", Vector2(280, 72), func() -> void:
		_start(_hud._gate_shown, gate_button))
	gate_button.add_theme_font_size_override("font_size", 26)


func refresh_title(id: String) -> void:
	_refresh(title_button, id)
	_hud.play_button.custom_minimum_size.x = PLAY_SHARED if title_button.visible else PLAY_WIDE
	title_button.disabled = not Game.character_free(Game.shown_character_id())


func refresh_gate(id: String) -> void:
	_refresh(gate_button, id)


func _refresh(button: Button, id: String) -> void:
	button.visible = Brave.available(id)
	var done: bool = Brave.record(id).done
	button.text = "Cesur tamam" if done else "Cesur mod"
	# A star marks what is done already, so it shows without reading.
	if done or button == title_button:
		_hud._set_icon(button, &"star" if done else &"heart", 40 if button == title_button else 26)
	else:
		button.icon = null


func _start(id: String, button: Button) -> void:
	# A press on the title can come before the level's scripts are loaded: the same wait as for Play.
	if not _hud._leaving and Brave.available(id) and Game.character_free(Game.shown_character_id()) \
			and not _hud._wait(button, &"wait_for_levels", _start.bind(id, button)):
		_hud._leaving = Game.set_level(id, true, true)
