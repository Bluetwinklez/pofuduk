extends RefCounted
## The field always works without clipboard permission. Preview, then a second question with the
## buttons swapped; only that last press replaces progress. The rules live in save_code.gd.
## While a code is typed the field and all buttons stand at the top of the screen, above the
## keyboard of a phone. A browser on a phone gives the canvas neither keyboard nor paste menu, so
## there the browser's own box takes the code in and shows it for copying.

const Code := preload("res://scripts/save_code.gd")
const TOP := 8.0  ## room over the panel while a code is typed
const WIDE := 330.0  ## width of a button, two in a row
const NARROW := 220.0  ## three in a row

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
var _clip: HBoxContainer
var _column: VBoxContainer
var _kind := ""
var _step := 0
var _pending := {}


func build(hud: CanvasLayer) -> void:
	_hud = hud
	var parts: Array = hud._build_dialog(26.0)
	screen = parts[0]
	panel = parts[1]
	var column: VBoxContainer = parts[2]
	_column = column
	hud._heading(column, "Kayıt kodu", 40)
	note = hud._label(column, "", 25)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(760, 140)
	field = LineEdit.new()
	field.custom_minimum_size = Vector2(680, 82)
	field.max_length = Code.MAX_CODE
	field.add_theme_font_size_override("font_size", 25)
	field.add_theme_color_override("font_uneditable_color", Color.WHITE)
	field.placeholder_text = "Kodu buraya yapıştır"
	column.add_child(field)
	# The keyboard's "done" does what "Devam" does.
	field.text_submitted.connect(func(_text: String) -> void:
		if _kind == "enter_code" and _step == 0:
			_yes())
	# No keyboard comes up in a browser on a phone: a tap on the field opens the box there too.
	field.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and not event.pressed and field.editable and _web_touch():
			_paste())
	_clip = hud._row(column, 12)
	copy_button = hud._button(_clip, "Kopyala", Vector2(WIDE, 76), _copy)
	paste_button = hud._button(_clip, "Yapıştır", Vector2(WIDE, 76), _paste)
	_row = hud._row(column, 12)
	no_button = hud._button(_row, "Geri", Vector2(WIDE, 86), hud.close_overlay)
	yes_button = hud._button(_row, "Devam", Vector2(WIDE, 86), _yes)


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
	_arrange(kind == "enter_code")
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
	lay_out()


## `typing`: heading, field, one row with all buttons, then the note. Otherwise the note explains
## first and the buttons come last.
func _arrange(typing: bool) -> void:
	var home := _row if typing else _clip
	if paste_button.get_parent() != home:
		paste_button.reparent(home, false)
	_clip.visible = not typing and copy_button.visible
	for button: Button in [paste_button, no_button, yes_button]:
		button.custom_minimum_size.x = NARROW if typing else WIDE
	paste_button.custom_minimum_size.y = 86.0 if typing else 76.0
	if typing:
		_row.move_child(paste_button, 0)
	_row.move_child(no_button, 1 if typing else 0)
	_row.move_child(yes_button, 2 if typing else 1)
	var order: Array = [field, _row, note] if typing else [note, field, _clip, _row]
	for i in order.size():
		_column.move_child(order[i], i + 1)


## Centred, but at the top while a code is typed. Also called when the screen changes.
func lay_out() -> void:
	var center: Control = panel.get_parent()
	var typing := _kind == "enter_code" and _step == 0
	center.offset_bottom = -maxf(_hud.root.size.y - panel.get_combined_minimum_size().y - 2.0 * TOP, 0.0) \
			if typing else 0.0


func _web_touch() -> bool:
	return OS.has_feature("web") and DisplayServer.is_touchscreen_available()


## The browser's own box with a line of text in it; null when it was cancelled or is not allowed.
func _web_box(text: String) -> Variant:
	return JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(_hud.tr("Kayıt kodu")),
			JSON.stringify(text)], true)


func _copy() -> void:
	DisplayServer.clipboard_set(field.text)
	if _web_touch():
		_web_box(field.text)
	field.grab_focus()
	field.select_all()
	note.text = "Kopyalanmazsa metni seçip kopyala."


func _paste() -> void:
	var typed: Variant = _web_box(field.text) if _web_touch() else null
	var text: String = typed if typed is String else DisplayServer.clipboard_get()
	if text.length() <= Code.MAX_CODE:
		field.text = text
	field.grab_focus()
	note.text = "Olmazsa alana dokunup yapıştır ya da yaz."


func _preview() -> void:
	_step = 1
	field.release_focus()
	_arrange(false)
	_clip.visible = false
	field.visible = false
	copy_button.visible = false
	paste_button.visible = false
	no_button.text = "Vazgeç"
	yes_button.text = "Devam"
	var held := Code.summary(_pending)
	note.text = _hud.tr("Gelecek kayıt: %d bölüm, %d yıldız, %d altın.") % [held.x, held.y, held.z]
	note.text += "\n" + _hud.tr("Şimdiki ilerlemenin yerini alacak. Ayarların kalır.")
	lay_out()
	_hud._appear(panel)
	no_button.grab_focus()


func _yes() -> void:
	if yes_button.disabled or _hud._leaving:
		return
	if _step == 0:
		_pending = Code.decode(field.text)
		if _pending.is_empty():
			note.text = "Bu kod okunamadı. Bir daha bakar mısın? İlerlemen güvende."
			field.release_focus()  # the keyboard would hide the answer
			return
		_preview()
	elif _step == 1:
		_step = 2
		var lost := Code.summary(Code.progress(Game.save))
		note.text = _hud.tr("Değişecek kayıt: %d bölüm, %d yıldız, %d altın.") % [lost.x, lost.y, lost.z]
		note.text += "\n" + _hud.tr("Süreler, eşyalar, çıkartmalar, hedefler ve Cesur kayıtları da değişir. Hayalet koşuları kodda yok.")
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
