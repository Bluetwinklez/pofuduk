extends RefCounted
## Counters, stars earned on this run, then the chest. A tap beside the buttons shows the end.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Motion := preload("res://scripts/motion.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

const COUNT_SECONDS := 0.55
const RAYS := 8

var _hud: CanvasLayer
var _stars: Tween
var _count: Tween
var _pending: Array[Control] = []


func _init(hud: CanvasLayer, touch_places: Array) -> void:
	_hud = hud
	for place: Control in touch_places:
		place.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				finish())


func is_running() -> bool:
	return _stars != null or _count != null or _hud.reward_chest.is_opening()


## Stars earned in this run reveal in order. The new ones also get a burst.
func start(held: int, fresh: int, run: int) -> void:
	stop()
	var calm := Motion.reduced()
	var order := 0
	if not calm:
		_stars = Anim.tween(_hud)
		_stars.tween_interval(0.42)
	for i in _hud.result_stars.size():
		var star: Control = _hud.result_stars[i]
		var bit: int = 1 << i
		var is_new: bool = fresh & bit != 0
		star.set_star(held & bit != 0, is_new)
		star.waiting = (run | fresh) & bit != 0
		star.queue_redraw()
		star.modulate.a = 1.0
		var color := Color("744617") if is_new else ToyBox.PAPER_INK
		_hud.result_goal_labels[i].add_theme_color_override("font_color", color)
		if not star.waiting:
			continue
		if not _stars:
			_stars = Anim.tween(star)
			_stars.tween_interval(0.30)
		_pending.append(star)
		_stars.tween_callback(_pop_star.bind(star, 1.0 + 0.2 * order))
		order += 1
		if calm:
			_stars.tween_property(star, "modulate:a", 1.0, 0.22)
		else:
			_stars.tween_property(star, "scale", Vector2.ONE, 0.35) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if calm:
		_hud.reward_chest.reveal(false)
	else:
		_stars.tween_callback(_hud.reward_chest.reveal.bind(true))
	if _stars:
		_stars.tween_callback(func() -> void: _stars = null)
	if _hud.medal_disc.visible:
		Anim.drop_in(_hud.medal_disc, 0.3)
	if not calm:
		_count = Anim.tween(_hud)
		_count.tween_method(_hud._fill_result_texts, 0.0, 1.0, COUNT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_count.tween_callback(func() -> void: _count = null)


func _pop_star(star: Control, pitch: float) -> void:
	_pending.erase(star)
	star.reveal()
	if Motion.reduced():
		star.modulate.a = 0.0
	else:
		star.scale = Vector2(1.9, 1.9)
		if star.fresh:
			_burst(star)
	Sfx.play(&"star", pitch)


## Small stars that fly out of a new one.
func _burst(star: Control) -> void:
	for i in RAYS:
		var spark := Control.new()
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.draw.connect(func() -> void: Atlas.icon(spark, &"star", Vector2.ZERO, 20.0))
		_hud.result_screen.add_child(spark)
		var from: Vector2 = _hud.root.get_global_transform().affine_inverse() * star.get_global_rect().get_center()
		var way := Vector2.from_angle(TAU * (i + 0.5) / RAYS)
		spark.position = from + way * 24.0
		var run := Anim.tween(spark).set_parallel(true)
		run.tween_property(spark, "position", from + way * 82.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		run.tween_property(spark, "modulate:a", 0.0, 0.4).set_ease(Tween.EASE_IN)
		run.tween_property(spark, "scale", Vector2(0.4, 0.4), 0.4)
		run.chain().tween_callback(spark.queue_free)


## Everything shows its last picture now.
func finish() -> void:
	if not is_running():
		return
	stop()
	_hud.reward_chest.reveal(false)
	Sfx.play(&"star")


func stop() -> void:
	_hud.reward_chest.cancel_animation()
	for each: Tween in [_stars, _count]:
		if each:
			each.kill()
	_stars = null
	_count = null
	for star in _pending:
		star.reveal()
	_pending.clear()
	for star: Control in _hud.result_stars:
		star.scale = Vector2.ONE
		star.modulate.a = 1.0
	Anim.settle(_hud.medal_disc)
	_hud._fill_result_texts()
