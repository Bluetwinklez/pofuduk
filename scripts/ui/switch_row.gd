extends Button
## A setting that is on or off: the whole row is one button with the icon, the name, the word for
## the state (the button's own text) and a switch whose knob slides over.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Motion := preload("res://scripts/motion.gd")
const FocusLook := preload("res://scripts/ui/focus_look.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

const TRACK := Vector2(92, 48)
const KNOB := 40.0
const EDGE := 14.0
const ON := Color("5dbb46")
const OFF := Color("4a5678")
const SECONDS := 0.17

const PLATE := ToyBox.Tokens.CREAM

var icon_name := &""
var _on := false
var _known := false
var _way := 0.0  ## 0 off, 1 on
var _slide: Tween


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_theme_font_size_override("font_size", 25)
	for look: Array in [["normal", PLATE], ["hover", Color("fff6df")], ["pressed", Color("e9d09e")], ["disabled", PLATE]]:
		var plate: StyleBox = ToyBox.plate(look[1], 24.0)
		plate.content_margin_right = EDGE + TRACK.x + 12.0
		add_theme_stylebox_override(look[0], plate)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(state, ToyBox.PAPER_INK)
	add_theme_stylebox_override("focus", FocusLook.make(24))


func set_on(on: bool) -> void:
	text = "Açık" if on else "Kapalı"
	if _known and on == _on:
		return
	var first := not _known
	_known = true
	_on = on
	if _slide:
		_slide.kill()
		_slide = null
	if first or Motion.reduced() or not is_visible_in_tree():
		_move(1.0 if on else 0.0)
		return
	_slide = Anim.tween(self)
	_slide.tween_method(_move, _way, 1.0 if on else 0.0, SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slide.tween_callback(func() -> void: _slide = null)


func is_sliding() -> bool:
	return _slide != null


func _move(way: float) -> void:
	_way = way
	queue_redraw()


func _draw() -> void:
	var item := get_canvas_item()
	# The light glyphs need a dark token to stand on.
	Atlas.box(item, Rect2(8.0, size.y * 0.5 - 24.0, 48.0, 48.0), 24.0, ToyBox.BLUE)
	Atlas.icon(self, icon_name, Vector2(32.0, size.y * 0.5), 34.0, Color(1, 1, 1, 0.45) if disabled else Color.WHITE)
	var track := Rect2(Vector2(size.x - EDGE - TRACK.x, (size.y - TRACK.y) * 0.5), TRACK)
	var share := clampf(_way, 0.0, 1.0)
	var color := OFF.lerp(ON, share)
	Atlas.box(item, track.grow(3.0), 30.0, Color(0.05, 0.08, 0.2, 0.7))
	Atlas.box(item, track, 30.0, color.darkened(0.25))
	Atlas.box(item, track.grow_side(SIDE_TOP, -5.0), 30.0, color)
	var knob := Rect2(Vector2(lerpf(track.position.x + 4.0, track.end.x - KNOB - 4.0, _way), track.position.y + 2.0), Vector2(KNOB, KNOB))
	Atlas.box(item, Rect2(knob.position + Vector2(0, 5), knob.size), 30.0, Color("8d7446"))
	Atlas.box(item, knob, 30.0, Color("ffedbd"))
	Atlas.box(item, Rect2(knob.position + Vector2(8, 4), Vector2(KNOB - 16.0, 14.0)), 8.0, Color(1, 1, 1, 0.8))
