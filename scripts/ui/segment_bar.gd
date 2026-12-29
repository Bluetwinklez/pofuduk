extends RefCounted
## A few buttons in one groove, one of them chosen. The coloured plate under the chosen one slides
## there. The buttons are real ones (focus, touch) in the grid `box`; this only draws under them.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Motion := preload("res://scripts/motion.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

const SECONDS := 0.2
const GROOVE := Color("142c49")  # the ink of the tokens
const CLEAR := Color(0, 0, 0, 0)
const ACCENT := ToyBox.YELLOW

var box: GridContainer
var chosen := -1
## Theme variations of the chosen button and of the others: they set the colour and size of the text.
var on_type := &"ChoiceOn"
var off_type := &"Choice"

var _plate := Rect2()  ## where the coloured plate is now
var _slide: Tween


func _init(parent: Node, on := &"ChoiceOn", off := &"Choice") -> void:
	on_type = on
	off_type = off
	box = GridContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.columns = 8
	box.add_theme_constant_override("h_separation", 0)
	box.add_theme_constant_override("v_separation", 4)
	box.sort_children.connect(_snap, CONNECT_DEFERRED)
	box.draw.connect(_draw)
	parent.add_child(box)


## Buttons in a bar have no face of their own.
static func strip(button: Button) -> void:
	var clear := StyleBoxEmpty.new()
	_margins(clear, 0.0)
	button.add_theme_stylebox_override("normal", clear)
	button.add_theme_stylebox_override("disabled", clear)
	for state: String in ["hover", "pressed"]:
		var light: StyleBox = ToyBox.plate(Color(1, 1, 1, 0.1 if state == "hover" else 0.22), 20.0)
		light.inset = 9.0
		_margins(light, 0.0 if state == "hover" else 3.0)
		button.add_theme_stylebox_override(state, light)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func _margins(style: StyleBox, sunk: float) -> void:
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 6.0 + sunk
	style.content_margin_bottom = 12.0 - sunk


func choose(index: int) -> void:
	if index == chosen:
		return
	var first := chosen < 0
	chosen = index
	for i in box.get_child_count():
		(box.get_child(i) as Button).theme_type_variation = on_type if i == index else off_type
	if first or Motion.reduced() or not box.is_visible_in_tree():
		_snap()
		return
	_stop()
	var from := _plate
	var to := _goal()
	_slide = Anim.tween(box)
	_slide.tween_method(func(way: float) -> void:
		# It stretches a little on the way.
		var wide := 9.0 * sin(way * PI)
		_plate = Rect2(from.position.lerp(to.position, way), from.size.lerp(to.size, way)).grow_individual(wide, 0, wide, 0)
		box.queue_redraw(), 0.0, 1.0, SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_callback(func() -> void: _slide = null)


func is_sliding() -> bool:
	return _slide != null


func _stop() -> void:
	if _slide:
		_slide.kill()
	_slide = null


func _goal() -> Rect2:
	if chosen < 0 or chosen >= box.get_child_count():
		return Rect2()
	return _place(box.get_child(chosen))


## Without the scale of a press, which get_rect() has in it.
func _place(button: Control) -> Rect2:
	return Rect2(button.position, button.size)


## The layout has changed or nothing may slide: the plate is where its button is.
func _snap() -> void:
	_stop()
	_plate = _goal()
	box.queue_redraw()


func _draw() -> void:
	var rows := {}
	for child: Control in box.get_children():
		if child.visible:
			var y := roundi(child.position.y)
			rows[y] = _place(child) if not rows.has(y) else (rows[y] as Rect2).merge(_place(child))
	var item := box.get_canvas_item()
	for row: Rect2 in rows.values():
		ToyBox.paint(item, row.grow_individual(0, -3, 0, -3), GROOVE, CLEAR, CLEAR, 0.0, 26.0, 0.0)
	if _plate.has_area():
		ToyBox.paint(item, _plate.grow_individual(-4, -7, -4, -7), ACCENT, ACCENT.darkened(0.42), CLEAR, 0.3, 22.0, 6.0)
