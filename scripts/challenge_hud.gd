extends "res://scripts/play_layer.gd"
## What a challenge shows on the screen (the rules are in things/challenges.gd): a card at the post,
## name, goal, count and time while it runs, the button to give up, and how it ended. All of it sits
## at the lower edge between the stick and the round buttons.

const List := preload("res://scripts/things/challenge_list.gd")
const Pointer := preload("res://scripts/pointer.gd")
const Icons := preload("res://scripts/icons.gd")
const Motion := preload("res://scripts/motion.gd")
const TouchScale := preload("res://scripts/touch_scale.gd")

const CREAM := Color("fff3b0")
const SOFT := Color("c9d6f5")
const MEDALS: Array[Color] = [Color("5d79c4"), Color("eda26b"), Color("c8d1da"), Color("ffc928")]
const BOTTOM := 18.0
const SIDE_GAP := 14.0
const LEAST_GOAL := 150.0  ## the goal breaks into lines, but not narrower than this
const HIGH := 210.0  ## no place below: under the counters and the toasts instead
const RESULT_SECONDS := 4.0
const LOST_SECONDS := 2.0
const TEXTS := {"time": "Süre bitti", "hit": "Olmadı, tekrar dene!", "fall": "Olmadı, tekrar dene!",
	"far": "Çok uzaklaştın", "quit": "Bıraktın", "left": "Yarım kaldı"}

var panel: PanelContainer
var name_label: Label
var goal_label: Label
var count_label: Label
var time_label: Label
var medal_view: MedalView
var medal_row: HBoxContainer
var quit_button: Button
var pointer: Control
## "", "card", "run" or "result".
var mode := ""

var _node: Node3D
var _card_of := -1
var _left := 0.0
var _lost := 0.0
var _times: Array[Label] = []
var _run_box: Control
var _tenths := -1
var _high := false


## A medal, or its empty place.
class MedalView extends Control:
	var medal := 0:
		set(value):
			if medal != value:
				medal = value
				queue_redraw()

	func _draw() -> void:
		if medal > 0:
			Icons.medal(self, size * 0.5, minf(size.x, size.y), MEDALS[medal])
		else:
			draw_circle(size * 0.5, size.x * 0.34, Color(MEDALS[medal], 0.35))
			draw_arc(size * 0.5, size.x * 0.34, 0.0, TAU, 24, Color(MEDALS[medal], 0.9), 3.0, true)


func _build() -> void:
	name = "ChallengeHud"
	pointer = Pointer.new()
	root.add_child(pointer)
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.13, 0.19, 0.37, 0.90)
	box.border_color = Color("5d79c4")
	box.set_border_width_all(3)
	box.set_corner_radius_all(26)
	box.content_margin_left = 20.0
	box.content_margin_right = 14.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", box)
	root.add_child(panel)
	panel.resized.connect(_settle)
	var row := _row(panel, 14)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	name_label = _label(texts, 26, CREAM, true)
	goal_label = _label(texts, 22)
	medal_row = _row(texts, 6)
	for i in 3:
		var view := MedalView.new()
		view.medal = 3 - i
		view.custom_minimum_size = Vector2(32, 32)
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal_row.add_child(view)
		_times.append(_label(medal_row, 22, SOFT))
	_run_box = VBoxContainer.new()
	_run_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_run_box.add_theme_constant_override("separation", -4)
	row.add_child(_run_box)
	time_label = _label(_run_box, 34, Color.WHITE, true)
	time_label.custom_minimum_size.x = 84.0
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label = _label(_run_box, 24, CREAM, true)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	medal_view = MedalView.new()
	medal_view.custom_minimum_size = Vector2(52, 52)
	medal_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(medal_view)
	quit_button = _button(row, "Bırak", _quit)
	quit_button.add_theme_font_size_override("font_size", 25)
	panel.visible = false
	Game.state_changed.connect(_on_state_changed)


func _row(parent: Node, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


## Called once by main.gd with the challenges of the level.
func follow(node: Node3D) -> void:
	_node = node
	node.started.connect(_on_started)
	node.progressed.connect(_on_progressed)
	node.ended.connect(_on_ended)


func _process(delta: float) -> void:
	if _node == null:
		return
	pointer.target = _node.target() if mode == "run" else Vector3.INF
	match mode:
		"run":
			_show_time(_node.clock)
			if _lost > 0.0:
				_lost -= delta
				if _lost <= 0.0:
					_fill_goal()
					_place()
		"result":
			if Game.is_playing():
				_left -= delta
				if _left <= 0.0:
					_set_mode("")
		_:
			if _card_of != _node.near:
				_card_of = _node.near
				_set_mode("card" if _card_of >= 0 else "")


func _set_mode(value: String) -> void:
	mode = value
	var one: Dictionary = {}
	match mode:
		"card":
			one = _node.list[_card_of]
			var best := List.best(_node.level_id, one.id)
			name_label.text = one.name
			_paint(goal_label, "Cesur modda dinleniyor" if Game.brave else one.goal, Color.WHITE)
			for i in 3:
				_times[i].text = seconds(one.times[i])
			time_label.text = seconds(best) if best > 0.0 else ""
			count_label.text = "En iyi" if best > 0.0 else ""
			medal_view.medal = List.medal(_node.level_id, one)
		"run":
			name_label.text = _node.entry().name
			_fill_goal()
	quit_button.visible = mode == "run"
	medal_row.visible = mode == "card" and not Game.brave
	_run_box.visible = not Game.brave and (time_label.text != "" or mode == "run")
	medal_view.visible = not Game.brave and (mode != "card" or medal_view.medal > 0)
	_refresh()
	if panel.visible:
		_place()
		Motion.fade(panel, 0.4, 0.15)


func _on_state_changed(_state: int) -> void:
	_refresh()


func _refresh() -> void:
	panel.visible = mode != "" and Game.is_playing()


## One digit behind the point, with the comma of the language.
static func seconds(value: float) -> String:
	var text := "%.1f" % (floorf(value * 10.0) / 10.0)
	return text if TranslationServer.get_locale().begins_with("en") else text.replace(".", ",")


func _paint(label: Label, text: String, color: Color) -> void:
	label.text = text
	label.add_theme_color_override("font_color", color)


func _fill_goal() -> void:
	_paint(goal_label, _node.entry().goal, Color.WHITE)


## Time that is gone and the medal it still gives.
func _show_time(clock: float) -> void:
	var tenths := int(clock * 10.0)
	if tenths == _tenths:
		return
	_tenths = tenths
	time_label.text = seconds(clock)
	medal_view.medal = List.medal_for(_node.entry(), maxf(clock, 0.01))


func _on_started(_index: int) -> void:
	_lost = 0.0
	_tenths = -1
	_show_time(0.0)
	_set_mode("run")


func _on_progressed(taken: int, all: int, lost: bool) -> void:
	count_label.text = "%d/%d" % [taken, all]
	if lost:
		_lost = LOST_SECONDS
		_paint(goal_label, "Yere değdin, baştan!", Color("ffb3a0"))
		_place()


func _on_ended(index: int, result: String, stats: Dictionary) -> void:
	var one: Dictionary = _node.list[index]
	_left = RESULT_SECONDS if result == "won" else RESULT_SECONDS * 0.6
	_card_of = -2
	name_label.text = one.name
	if result == "won":
		name_label.text = "Başardın!"
		time_label.text = seconds(stats.time)
		medal_view.medal = stats.medal
		count_label.text = ""
		if stats.first:
			_paint(goal_label, tr("+%d altın") % stats.coins, CREAM)
		elif stats.record:
			_paint(goal_label, "Yeni rekor!", CREAM)
		else:
			_paint(goal_label, tr("En iyi: %s") % seconds(List.best(_node.level_id, one.id)), Color.WHITE)
	else:
		_paint(goal_label, TEXTS[result], Color.WHITE)
		time_label.text = ""
		count_label.text = ""
		medal_view.medal = 0
	_set_mode("result")
	medal_view.visible = result == "won"
	_place()


func _quit() -> void:
	if mode == "run":
		Sfx.play(&"click")
		_node.give_up()


func _lay_out() -> void:
	var tall := 44.0 * TouchScale.units_per_point(get_viewport()) / root.scale.x
	quit_button.custom_minimum_size = Vector2(maxf(104.0, tall), maxf(82.0, tall))
	_place()


func _place() -> void:
	var span := free_span()
	span = Vector2(span.x + SIDE_GAP, span.y - SIDE_GAP)
	goal_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	goal_label.custom_minimum_size.x = 0.0
	panel.reset_size()
	var over := panel.size.x - (span.y - span.x)
	if over > 0.0:
		var narrow := (goal_label.get_parent() as Control).get_combined_minimum_size().x - over
		if narrow >= LEAST_GOAL:
			goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			goal_label.custom_minimum_size.x = narrow
			goal_label.size = Vector2(narrow, 0.0)
			panel.reset_size()
	_high = panel.size.x > span.y - span.x + 1.0
	if _high:
		# Narrow screens and buttons that were moved here.
		span = Vector2(0.0, root.size.x)
	panel.position = Vector2(clampf((span.x + span.y - panel.size.x) * 0.5, 0.0, root.size.x - panel.size.x), 0.0)
	_settle()


## The height changes once more when the goal has broken into lines.
func _settle() -> void:
	panel.position.y = HIGH if _high else root.size.y - BOTTOM - panel.size.y


func _input(event: InputEvent) -> void:
	if mode == "run" and Game.is_playing() and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_BACKSPACE:
		get_viewport().set_input_as_handled()
		_quit()
		return
	if mode == "run" and Game.is_playing() and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y:
		get_viewport().set_input_as_handled()
		_quit()
		return
	super(event)
