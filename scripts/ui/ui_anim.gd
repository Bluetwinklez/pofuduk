extends RefCounted
## The movements of the menus. Every one is seen only: it uses the offset transform of a control, so
## layout, touch areas and rectangles stay where they are from the first frame on. They run in real
## time (not with the game speed) and while the game is paused. Starting one ends the one before it
## on the same control. With reduced motion only short fades are left.

const Motion := preload("res://scripts/motion.gd")

const OPEN_SECONDS := 0.24
const CLOSE_SECONDS := 0.12
const ROW_DELAY := 0.03
const ROW_DELAY_MOST := 0.15
const ROW_SECONDS := 0.17
const RUNNING := &"ui_anim"


static func tween(on: Node) -> Tween:
	return on.create_tween().set_ignore_time_scale(true)


## Ends what moves this control now and puts it in its place.
static func settle(control: Control) -> void:
	if control.has_meta(RUNNING):
		var old: Tween = control.get_meta(RUNNING)
		if old:
			old.kill()
		control.remove_meta(RUNNING)
	control.offset_transform_position = Vector2.ZERO
	control.offset_transform_scale = Vector2.ONE
	control.modulate.a = 1.0


static func _begin(control: Control) -> Tween:
	settle(control)
	control.offset_transform_enabled = true
	control.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var out := tween(control)
	control.set_meta(RUNNING, out)
	return out


## Comes from `from` units away and fades in.
static func slide_in(control: Control, from: Vector2, seconds := 0.22, delay := 0.0, spring := false) -> void:
	var run := _begin(control).set_parallel(true)
	control.modulate.a = 0.0
	if Motion.reduced():
		run.tween_property(control, "modulate:a", 1.0, 0.12)
		return
	control.offset_transform_position = from
	run.tween_property(control, "offset_transform_position", Vector2.ZERO, seconds).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK if spring else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	run.tween_property(control, "modulate:a", 1.0, seconds * 0.7).set_delay(delay)


## A panel pops up, its rows follow one after another.
static func open(panel: Control, column: Control) -> void:
	var run := _begin(panel).set_parallel(true)
	panel.modulate.a = 0.0
	run.tween_property(panel, "modulate:a", 1.0, 0.1)
	if Motion.reduced():
		for row: Control in column.get_children():
			settle(row)
		return
	panel.offset_transform_scale = Vector2(0.9, 0.9)
	run.tween_property(panel, "offset_transform_scale", Vector2.ONE, OPEN_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var place := 0
	for row: Control in column.get_children():
		if row.visible:
			slide_in(row, Vector2(0, 16), ROW_SECONDS, minf(ROW_DELAY * place, ROW_DELAY_MOST))
			place += 1


static func fade_in(control: CanvasItem, seconds: float) -> void:
	control.modulate.a = 0.0
	tween(control).tween_property(control, "modulate:a", 1.0, seconds)


## The head shake of something locked.
static func shake(control: Control) -> void:
	if Motion.reduced():
		Motion.fade(control)
		return
	var run := _begin(control)
	for x: float in [-14.0, 12.0, -9.0, 6.0, 0.0]:
		run.tween_property(control, "offset_transform_position:x", x, 0.055).set_trans(Tween.TRANS_SINE)


## The face jumps back up after a press.
static func spring_up(control: Control) -> void:
	if Motion.reduced():
		return
	var run := _begin(control)
	control.offset_transform_position = Vector2(0, 6)
	run.tween_property(control, "offset_transform_position", Vector2.ZERO, 0.26) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One beat, or with a scale below 1 a sigh.
static func beat(control: Control, most := 1.35) -> void:
	if Motion.reduced():
		Motion.fade(control)
		return
	var run := _begin(control)
	run.tween_property(control, "offset_transform_scale", Vector2.ONE * most, 0.09).set_trans(Tween.TRANS_SINE)
	run.tween_property(control, "offset_transform_scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Falls into place from above, large at first.
static func drop_in(control: Control, delay: float) -> void:
	var run := _begin(control)
	control.modulate.a = 0.0
	run.tween_interval(delay)
	if Motion.reduced():
		run.tween_property(control, "modulate:a", 1.0, 0.2)
		return
	run.set_parallel(true)
	run.tween_callback(func() -> void:
		control.offset_transform_position = Vector2(0, -46)
		control.offset_transform_scale = Vector2(1.7, 1.7))
	run.set_parallel(false)
	run.tween_property(control, "modulate:a", 1.0, 0.08)
	run.set_parallel(true)
	run.tween_property(control, "offset_transform_position", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	run.tween_property(control, "offset_transform_scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## An empty panel and dimmer in the place of a dialog that has just closed: they shrink and fade.
static func leave(root: Control, dim: ColorRect, panel: Control) -> Control:
	var out := Control.new()
	out.name = "Leaving"
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(out)
	root.move_child(out, dim.get_parent().get_index())
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = dim.color
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.add_child(shade)
	shade.position = dim.position
	shade.size = dim.size
	var run := tween(out).set_parallel(true)
	run.tween_property(shade, "modulate:a", 0.0, CLOSE_SECONDS)
	if not Motion.reduced():
		var shell := Panel.new()
		shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shell.add_theme_stylebox_override("panel", panel.get_theme_stylebox("panel"))
		out.add_child(shell)
		shell.size = panel.size
		shell.position = (out.size - panel.size) * 0.5
		shell.pivot_offset = panel.size * 0.5
		run.tween_property(shell, "scale", Vector2(0.82, 0.82), CLOSE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		run.tween_property(shell, "modulate:a", 0.0, CLOSE_SECONDS)
	run.chain().tween_callback(out.queue_free)
	return out
