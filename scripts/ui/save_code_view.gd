extends RefCounted
## The field always works without clipboard permission. Preview, then a second question with the
## buttons swapped; only that last press replaces progress. The rules live in save_code.gd.

const Code := preload("res://scripts/save_code.gd")

var screen: Control
var panel: PanelContainer
var field: LineEdit
var no_button: Button
var yes_button: Button
var copy_button: Button
var paste_button: Button
var note: Label

var _hud: CanvasLayer
var _row: HBoxContainer
var _kind := ""
var _step := 0
var _pending := {}


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(26.0)
	screen = parts[0]
	panel = parts[1]
	var column: VBoxContainer = parts[2]
	hud._heading(column, "Kayıt kodu", 40)
	note = hud._label(column, "", 25)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(680, 140)
	field = LineEdit.new()
	field.custom_minimum_size = Vector2(680, 82)
	field.max_length = Code.MAX_CODE
	field.add_theme_font_size_override("font_size", 24)
	field.add_theme_color_override("font_uneditable_color", Color.WHITE)
	field.placeholder_text = "Kodu buraya yapıştır"
	column.add_child(field)
	var clip: HBoxContainer = hud._row(column, 12)
	copy_button = hud._button(clip, "Kopyala", Vector2(330, 76), _copy)
	paste_button = hud._button(clip, "Yapıştır", Vector2(330, 76), _paste)
	_row = hud._row(column, 12)
	no_button = hud._button(_row, "Geri", Vector2(330, 86), hud.close_overlay)
	yes_button = hud._button(_row, "Devam", Vector2(330, 86), _yes)


func open(kind: String) -> void:
	_kind = kind
	_step = 0
	_pending = {}
	field.text = Code.encode(Game.save) if kind == "show_code" else ""
	field.editable = kind == "enter_code"
	field.visible = kind != "undo_code"
	copy_button.visible = kind == "show_code"
	paste_button.visible = kind == "enter_code"
	yes_button.visible = kind != "show_code"
	yes_button.disabled = false
	yes_button.text = "Devam"
	_row.move_child(yes_button, 1)
	no_button.text = "Geri"
	note.text = "Bu kodu sakla. Ayarların koda girmez."
	if kind == "show_code" and field.text == "":
		note.text = "Kod hazırlanamadı. İlerlemen güvende."
	elif kind == "enter_code":
		note.text = "Kodu yapıştır ya da yaz. Önce birlikte bakalım."
	elif kind == "undo_code":
		_pending = Code.validate(Game.save.get("progress_backup"))
		if _pending.is_empty():
			note.text = "Geri alınacak kayıt yok."
			yes_button.disabled = true
		else:
			_preview()


func _copy() -> void:
	DisplayServer.clipboard_set(field.text)
	field.grab_focus()
	field.select_all()
	note.text = "Kopyalanmazsa metni seçip kopyala."


func _paste() -> void:
	var text := DisplayServer.clipboard_get()
	if text.length() <= Code.MAX_CODE:
		field.text = text
	field.grab_focus()
	note.text = "Olmazsa alana dokunup yapıştır ya da yaz."


func _preview() -> void:
	_step = 1
	field.visible = false
	copy_button.visible = false
	paste_button.visible = false
	no_button.text = "Vazgeç"
	yes_button.text = "Devam"
	var held := Code.summary(_pending)
	note.text = _hud.tr("Gelecek kayıt: %d bölüm, %d yıldız, %d altın.") % [held.x, held.y, held.z]
	note.text += "\n" + _hud.tr("Şimdiki ilerlemenin yerini alacak. Ayarların kalır.")
	_hud._appear(panel)
	no_button.grab_focus()


func _yes() -> void:
	if yes_button.disabled or _hud._leaving:
		return
	if _step == 0:
		_pending = Code.decode(field.text)
		if _pending.is_empty():
			note.text = "Bu kod okunamadı. Bir daha bakar mısın? İlerlemen güvende."
			return
		_preview()
	elif _step == 1:
		_step = 2
		var lost := Code.summary(Code.progress(Game.save))
		note.text = _hud.tr("Değişecek kayıt: %d bölüm, %d yıldız, %d altın.") % [lost.x, lost.y, lost.z]
		note.text += "\n" + _hud.tr("Süreler, eşyalar, hedefler ve Cesur kayıtları da değişir. Hayalet koşuları kodda yok.")
		if _kind == "undo_code":
			note.text += "\n" + _hud.tr("Bu geri alma yedeğini kullanacak. Bir daha geri alınamaz.")
		else:
			note.text += "\n" + _hud.tr("Şimdiki kayıt Geri al için saklanır. Önceki yedeğin yerini alır.")
		yes_button.text = "Evet, değiştir"
		_row.move_child(yes_button, 0)
		_hud._appear(panel)
		no_button.grab_focus()
	else:
		yes_button.disabled = true
		var ok := Code.restore() if _kind == "undo_code" else Code.replace(_pending)
		if ok:
			_hud._change_level(Game.save.level, false)
		else:
			note.text = "Kayıt değişmedi. Yeniden deneyebilirsin."
			yes_button.disabled = true
