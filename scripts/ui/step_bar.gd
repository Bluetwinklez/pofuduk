extends RefCounted
## A value in steps: - and + with a plate between them that holds the number, and a thin bar under the
## number that fills up. Draws both under its label.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Motion := preload("res://scripts/motion.gd")

const HIGH := 58.0
const THIN := 7.0  ## the filling bar, below the number
const GROOVE := Color("142c49")  # the ink of the tokens
const FILL := Color("4f9be8")
const UNDER := 14.0  ## the bar goes this far under the buttons beside it

var box: HBoxContainer
var label: Label
var _share := -1.0
var _fill := 0.0
var _slide: Tween


func _init(parent: Node) -> void:
	box = HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	box.draw.connect(_draw)
	box.sort_children.connect(box.queue_redraw, CONNECT_DEFERRED)
	parent.add_child(box)


func set_share(share: float) -> void:
	if is_equal_approx(share, _share):
		return
	var first := _share < 0.0
	_share = share
	if _slide:
		_slide.kill()
		_slide = null
	if first or Motion.reduced() or not box.is_visible_in_tree():
		_move(share)
		return
	_slide = Anim.tween(box)
	_slide.tween_method(_move, _fill, share, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_callback(func() -> void: _slide = null)


func is_sliding() -> bool:
	return _slide != null


func _move(fill: float) -> void:
	_fill = fill
	box.queue_redraw()


func _draw() -> void:
	var item := box.get_canvas_item()
	var bar := Rect2(label.position.x - UNDER, (box.size.y - 8.0 - HIGH) * 0.5, label.size.x + 2.0 * UNDER, HIGH)
	Atlas.box(item, bar, 8.0, GROOVE)
	var track := Rect2(label.position.x + 4.0, bar.end.y - THIN - 4.0, label.size.x - 8.0, THIN)
	Atlas.box(item, track, THIN * 0.5, FILL.darkened(0.55))
	if _fill > 0.004:
		Atlas.box(item, Rect2(track.position, Vector2(track.size.x * clampf(_fill, 0.0, 1.0), THIN)), THIN * 0.5, FILL)
