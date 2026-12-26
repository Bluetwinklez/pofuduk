extends Control
## Life for the main button of a screen: it breathes very gently and now and then a light runs over
## it. Only transforms change, so at most this one button is drawn again. Asleep while the button is hidden, locked or
## motion is reduced.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Motion := preload("res://scripts/motion.gd")

const BREATH := 1.014
const BREATH_SECONDS := 1.4
const SWEEP_EVERY := 4.5
const SWEEP_SECONDS := 0.55
const WIDE := 46.0
const LEAN := 30.0

var _button: Button
var _light: Control
var _breath: Tween
var _sweep: Tween


static func add(button: Button) -> void:
	var glow: Control = new()
	glow.name = "Glow"
	button.add_child(glow)


func _ready() -> void:
	_button = get_parent()
	_button.offset_transform_enabled = true
	_button.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Inside the rim and above the underside.
	offset_left = 10.0
	offset_right = -10.0
	offset_top = 6.0
	offset_bottom = -13.0
	_light = Control.new()
	_light.mouse_filter = MOUSE_FILTER_IGNORE
	_light.visible = false
	_light.draw.connect(func() -> void:
		var high := size.y
		_light.draw_colored_polygon(PackedVector2Array([Vector2(LEAN, 0), Vector2(LEAN + WIDE, 0), Vector2(WIDE, high), Vector2(0, high)]),
				Color(1, 1, 1, 0.3)))
	add_child(_light)
	visibility_changed.connect(refresh)
	Game.settings_changed.connect(refresh)
	refresh()


func awake() -> bool:
	return is_visible_in_tree() and not _button.disabled and not Motion.reduced()


## Starts or stops it. Called again when the button is locked or freed.
func refresh() -> void:
	if awake() == (_breath != null):
		return
	for each: Tween in [_breath, _sweep]:
		if each:
			each.kill()
	_breath = null
	_sweep = null
	_light.visible = false
	scale_button(1.0)
	if not awake():
		return
	_breath = Anim.tween(self).set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breath.tween_method(scale_button, 1.0, BREATH, BREATH_SECONDS)
	_breath.tween_method(scale_button, BREATH, 1.0, BREATH_SECONDS)
	_sweep = Anim.tween(self).set_loops()
	_sweep.tween_interval(SWEEP_EVERY * 0.4)
	_sweep.tween_callback(func() -> void: _light.visible = true)
	_sweep.tween_method(func(way: float) -> void: _light.position.x = lerpf(-WIDE - LEAN, size.x, way), 0.0, 1.0, SWEEP_SECONDS)
	_sweep.tween_callback(func() -> void: _light.visible = false)
	_sweep.tween_interval(SWEEP_EVERY * 0.6)


## The button's own `scale` belongs to the press, the offset transform to the breath and the spring.
func scale_button(to: float) -> void:
	_button.offset_transform_scale = Vector2(to, to)
