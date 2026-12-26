extends Control
## The hearts of the player. A heart that is lost or gained beats, the last one left pulses gently.
## Each heart is drawn once; the movements only transform it.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Motion := preload("res://scripts/motion.gd")

const STEP := 46.0

var count := 3
var maximum := 3
var _pulse: Tween


func set_values(value: int, max_value: int) -> void:
	var before := count
	count = value
	maximum = max_value
	custom_minimum_size = Vector2(STEP * maximum, 48.0)
	while get_child_count() < maximum:
		_add_heart(get_child_count())
	for i in get_child_count():
		var heart: Control = get_child(i)
		heart.visible = i < maximum
		heart.queue_redraw()
		if i >= mini(before, count) and i < maxi(before, count):
			Anim.beat(heart, 1.45 if count > before else 1.3)
	refresh()


## Starts or stops the pulse of the last heart, also when the settings change.
func refresh() -> void:
	var wanted := count == 1 and not Motion.reduced() and get_child_count() > 0
	if wanted == (_pulse != null):
		return
	if _pulse:
		_pulse.kill()
		_pulse = null
		(get_child(0) as Control).scale = Vector2.ONE
		return
	_pulse = Anim.tween(self).set_loops().set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(get_child(0), "scale", Vector2(1.12, 1.12), 0.18)
	_pulse.tween_property(get_child(0), "scale", Vector2.ONE, 0.4)
	_pulse.tween_interval(0.5)


func _add_heart(i: int) -> void:
	var heart := Control.new()
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart.position = Vector2(STEP * i, 1.0)
	heart.size = Vector2(STEP, STEP)
	heart.pivot_offset = heart.size * 0.5
	heart.draw.connect(func() -> void:
		Atlas.icon(heart, &"heart" if i < count else &"heart_off", heart.size * 0.5, 44.0))
	add_child(heart)
