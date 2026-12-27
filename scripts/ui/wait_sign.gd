extends Control
## Lies over a button of the title that waits for the world (hud.gd): a bar of the steps done, and
## above it three dots going round a little, which reduced motion leaves out.

const Motion := preload("res://scripts/motion.gd")

const INK := Color(0.12, 0.16, 0.28)
const BAR_HIGH := 9.0
const BAR_SIDE := 24.0
const DOT := 5.0

## main.gd: wait_progress() tells the share that is done.
var loader: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var done: float = clampf(loader.call(&"wait_progress"), 0.0, 1.0)
	var bar := Rect2(BAR_SIDE, size.y - BAR_HIGH - size.y * 0.11, size.x - 2.0 * BAR_SIDE, BAR_HIGH)
	# Dark on the yellow of Play, light on the blue of the others.
	var primary: bool = (get_parent() as Control).theme_type_variation == &"Primary"
	var ink := INK if primary else Color.WHITE
	draw_rect(bar, Color(ink, 0.25))
	draw_rect(Rect2(bar.position, Vector2(maxf(bar.size.x * done, BAR_HIGH), BAR_HIGH)), ink)
	if Motion.reduced():
		return
	var middle := Vector2(size.x * 0.5, size.y * 0.17)
	var turn := Time.get_ticks_msec() * 0.006
	for i in 3:
		var at := turn - i * 0.9
		draw_circle(middle + Vector2(cos(at) * 18.0, sin(at) * 6.0), DOT - i, ink)
