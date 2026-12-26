extends RefCounted
## Asks before something is thrown away. Deleting the progress asks twice, and the second time the
## two buttons have changed places, so that a double tap deletes nothing. The focus is on "no".

const Atlas := preload("res://scripts/ui/ui_atlas.gd")

const ASK := {
	"reset_all": [
		{"head": "Bütün ayarları sıfırla", "yes": "Sıfırla",
			"text": "Dil, kontroller, kamera, görüntü, ses ve düğmelerin yeri ilk haline döner. İlerlemen ve altınların kalır."},
	],
	"erase_progress": [
		{"head": "İlerlemeyi sil", "yes": "Sil",
			"text": "Silinecekler: açtığın bölümler, süreler, madalyalar ve yıldızlar, gizli hazineler, açtığın hayvanlar, altınların, şapka ve aksesuarların, çıkartmaların, hedefler, meydan okumalar ve hayalet koşuların. Ayarların ve fotoğrafların kalır."},
		{"head": "Emin misin?", "yes": "Evet, hepsini sil",
			"text": "Bu geri alınamaz. Oyun en baştan başlar."},
	],
}

var screen: Control
var panel: PanelContainer
var no_button: Button
var yes_button: Button

var _hud: CanvasLayer
var _head: Label
var _text: Label
var _row: HBoxContainer
var _kind := ""
var _step := 0


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(30.0)
	screen = parts[0]
	panel = parts[1]
	var column: VBoxContainer = parts[2]
	column.add_theme_constant_override("separation", 22)
	_head = hud._heading(column, "", 42)
	_text = hud._label(column, "", 27)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(660, 150)
	_row = hud._row(column, 16)
	no_button = hud._button(_row, "Vazgeç", Vector2(322, 92), hud.close_overlay)
	yes_button = hud._button(_row, "", Vector2(322, 92), _yes)
	yes_button.theme_type_variation = &"Danger"


func ask(kind: String) -> void:
	_kind = kind
	_step = 0
	_fill()


func _fill() -> void:
	var info: Dictionary = ASK[_kind][_step]
	_head.text = info.head
	_text.text = info.text
	yes_button.text = info.yes
	yes_button.icon = Atlas.piece(&"trash" if _kind == "erase_progress" else &"restart")
	_row.move_child(yes_button, 1 if _step == 0 else 0)


func _yes() -> void:
	if _step + 1 < ASK[_kind].size():
		_step += 1
		_fill()
		_hud._appear(panel)
		no_button.grab_focus()
		return
	if _kind == "reset_all":
		var keys: Array = Game.SETTING_DEFAULTS.keys()
		keys.append("muted")
		Game.reset_settings(keys)
		_hud.close_overlay()
	else:
		_hud.erase_progress()
