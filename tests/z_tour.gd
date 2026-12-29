extends Node

const Tour := preload("res://scripts/tour.gd")
const IDS := ["meadow", "snow", "forest", "desert", "sky", "lantern", "cave", "palm"]
const TITLE_S := 1

class Errors extends Logger:
	var found: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != Logger.ERROR_TYPE_WARNING:
			found.append("%s:%d %s" % [file, line, rationale if rationale else code])


var _errors := Errors.new()
var _failed := 0
var _normal_path := ""
var _before := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(_errors)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		print("FAIL z_tour: ", message)
		_failed += 1


func _snapshot() -> Dictionary:
	var files := {}
	for suffix: String in ["", ".bak", ".tmp", ".broken"]:
		var path := _normal_path + suffix
		if FileAccess.file_exists(path):
			files[path] = FileAccess.get_sha256(path)
	return files


func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	_normal_path = Game.SAVE_PATH
	var project := FileAccess.get_file_as_string("res://project.godot")
	_check(not project.is_empty() and not project.contains("pofuduk/tour") and
			not ProjectSettings.has_setting("pofuduk/tour"), "(a) project.godot")
	Game.save = Game._fresh.duplicate(true)
	if tree.change_scene_to_file("res://main.tscn") != OK:
		_check(false, "main.tscn")
		_finish()
		return
	await tree.scene_changed
	_check(not tree.current_scene.has_node("Tour") and not Tour.wanted() and
			Tour.said.is_empty() and not tree.root.has_node("TourBeat") and
			not is_equal_approx(tree.root.scaling_3d_scale, 0.3), "(b) Tour")
	if _failed > 0:
		_finish()
		return

	# The plain game above may save: let it finish and leave before the save files are noted.
	for i in 30:
		await tree.process_frame
	tree.unload_current_scene()
	for i in 5:
		await tree.process_frame
	Game._save_if_changed()
	_before = _snapshot()
	var ids := IDS.duplicate()
	var args := OS.get_cmdline_user_args()
	if "first" in args:
		ids = IDS.slice(0, 4)
		Tour._end = 4
	elif "second" in args:
		ids = IDS.slice(4)
		Tour._next = 4
	ids.append("hub")
	ProjectSettings.set_setting("pofuduk/tour", true)
	ProjectSettings.set_setting("pofuduk/tour_title_s", TITLE_S)
	ProjectSettings.set_setting("pofuduk/tour_beat_s", 1.0)
	var started := Time.get_ticks_msec()
	if tree.change_scene_to_file("res://main.tscn") != OK:
		_check(false, "main.tscn")
		_finish()
		return
	await tree.scene_changed
	_check(tree.current_scene.has_node("Tour") and Game.SAVE_PATH == Tour.SAVE, "(c) Tour")
	var elapsed := 0.0
	var total := 0.0
	var seen := 0
	var visited := 0
	var fallen: Array[String] = []
	while total < 290.0 and _errors.found.is_empty():
		await tree.process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		total += delta
		# A teleport that drops the animal off the world counts as a fall.
		if not Game.in_hub and Game.falls > 0 and not fallen.has(Game.level_id()):
			fallen.append(Game.level_id())
			_check(false, "fall in " + Game.level_id())
		while seen < Tour.said.size():
			var line := Tour.said[seen]
			seen += 1
			_check(not line.ends_with(" STUCK"), line)
			if line == "tour: go":
				_check(Time.get_ticks_msec() - started >= TITLE_S * 1000, "title left early")
			if line.ends_with(" ok"):
				_check(visited < ids.size() and line == "tour: %s ok" % ids[visited], line)
				print("z_tour: %s %.2f s" % [line.get_slice(" ", 1), elapsed])
				elapsed = 0.0
				visited += 1
		if seen > 0 and Tour.said.back().begins_with("tour: done "):
			break
	var beat: Node = tree.root.get_node_or_null("TourBeat")
	_check(beat != null and beat.get("beats") > 3, "heartbeat")
	_check(int(Game.save.quality) == 0 and not Game.save.shadows and
			is_equal_approx(tree.root.scaling_3d_scale, 0.3), "low graphics")
	for id: String in ids:
		for step: String in ["set_level", "main start", "level built", "main ready", "playing"]:
			_check(Tour.said.has("tour: stage %s %s" % [id, step]), "stage %s %s" % [id, step])
	_check(Tour.said.count("tour: start") == 1, "tour: start")
	_check(Tour.said.count("tour: go") == 1, "tour: go")
	for id: String in ids:
		_check(Tour.said.count("tour: %s view" % id) == 1, "%s view" % id)
		_check(Tour.said.count("tour: %s ok" % id) == 1, "%s ok" % id)
	_check(Tour.said.count("tour: done %d" % ids.size()) == 1, "tour: done %d" % ids.size())
	_check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("jump"),
			"a key is still held")
	_finish()


func _finish() -> void:
	_check(_before == _snapshot(), _normal_path)
	OS.remove_logger(_errors)
	for error: String in _errors.found:
		_check(false, error)
	print("RESULT z_tour: ", "ok" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(0 if _failed == 0 else 1)
