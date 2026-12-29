extends Control
## The screen on which the player moves the touch buttons: the real ones over a dimmed picture.
## Nothing is kept before "Kaydet"; leaving in another way forgets it. The rules (safe area, no
## overlap, clear of the counters and the pause button) are in touch_places.gd.

const ToyBox := preload("res://scripts/ui/toy_box.gd")
const TOP := 14.0
const DIM := Color(0.03, 0.05, 0.12, 0.72)

var save_button: Button
var undo_button: Button
var default_button: Button
var back_button: Button

var _hud: CanvasLayer
var _held := ""
var _grab := Vector2.ZERO
var _undo: Array[Dictionary] = []
var _touch_index := 0  ## where the controls stand in the tree outside this screen


func build(hud: CanvasLayer) -> void:
	_hud = hud
	name = "PlaceView"
	hud._full(self, hud.root)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = DIM
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._edge_to_edge.append(dim)
	var column: VBoxContainer = hud._column(self, 8)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.offset_top = TOP
	var row: HBoxContainer = hud._row(column, 10)
	back_button = hud._button(row, "Geri", Vector2(150, 88), hud.close_overlay)
	default_button = hud._button(row, "Varsayılan", Vector2(196, 88), _use_default)
	undo_button = hud._button(row, "Geri al", Vector2(164, 88), _take_back)
	save_button = hud._button(row, "Kaydet", Vector2(176, 88), _keep)
	hud._make_primary(save_button)
	for button: Button in [back_button, default_button, undo_button, save_button]:
		button.add_theme_font_size_override("font_size", 27)
	var help: Label = hud._label(column, "Düğmeleri ve kumanda kolunu sürükle.", 27, ToyBox.PAPER_INK)
	var chip := ToyBox.plate(ToyBox.PAPER, 22)
	chip.shadow = true
	help.add_theme_stylebox_override("normal", chip)
	help.add_theme_constant_override("outline_size", 0)
	help.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func set_open(open: bool) -> void:
	if open == visible:
		return
	visible = open
	_held = ""
	_undo.clear()
	var touch: Control = _hud.touch
	if open:
		_touch_index = touch.get_index()
		_hud.root.move_child(touch, -1)
		touch.arrange(true, Game.setting("button_places"))
	else:
		_hud.root.move_child(touch, _touch_index)
		touch.arrange(false)
	_show_undo()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = _hud.touch.spot_at(event.position)
			if _held != "":
				_grab = _hud.touch.spot(_held) - event.position
				_undo.append(_hud.touch.places.duplicate(true))
				_show_held(true)
		elif _held != "":
			_show_held(false)
			_held = ""
			if _undo.back() == _hud.touch.places:
				_undo.pop_back()
			_show_undo()
	elif event is InputEventMouseMotion and _held != "":
		_hud.touch.move_spot(_held, event.position + _grab)


func _show_held(held: bool) -> void:
	if _held != "stick":
		_hud.touch.buttons[StringName(_held)].set_down(held)


func _show_undo() -> void:
	undo_button.disabled = _undo.is_empty()


func _take_back() -> void:
	if not _undo.is_empty():
		_hud.touch.arrange(true, _undo.pop_back())
	_show_undo()
	if undo_button.disabled and undo_button.has_focus():
		save_button.grab_focus()


func _use_default() -> void:
	if not _hud.touch.places.is_empty():
		_undo.append(_hud.touch.places.duplicate(true))
		_hud.touch.arrange(true)
	_show_undo()


func _keep() -> void:
	Game.set_setting("button_places", _hud.touch.places)
	_hud.close_overlay()
