extends RefCounted
## Small choices on the existing cards. Nothing is added to the world.

const Brave := preload("res://scripts/brave.gd")

var title_button: Button
var gate_button: Button
var _hud: CanvasLayer


func _init(hud: CanvasLayer) -> void:
	_hud = hud


func add_title(row: Control) -> void:
	title_button = _hud._button(row, "Cesur mod", Vector2(174, 64), func() -> void:
		_start(Game.LEVELS[_hud._level_shown].id))
	title_button.add_theme_font_size_override("font_size", 24)


func add_gate(column: Control) -> void:
	gate_button = _hud._button(column, "Cesur mod", Vector2(0, 72), func() -> void:
		_start(_hud._gate_shown))
	gate_button.add_theme_font_size_override("font_size", 26)


func refresh_title(id: String) -> void:
	_refresh(title_button, id)
	title_button.disabled = not Game.character_free(Game.shown_character_id())


func refresh_gate(id: String) -> void:
	_refresh(gate_button, id)


func _refresh(button: Button, id: String) -> void:
	button.visible = Brave.available(id)
	button.text = "Cesur tamam" if Brave.record(id).done else "Cesur mod"


func _start(id: String) -> void:
	if not _hud._leaving and Brave.available(id) and Game.character_free(Game.shown_character_id()):
		_hud._leaving = Game.set_level(id, true, true)
