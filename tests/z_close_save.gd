extends Node

var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func exercise() -> void:
	Game._save()
	Game.state = Game.State.PLAYING
	var wallet := Game.bank()
	Game.add_coins(7)
	Game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	check(Game.bank() == wallet + 7, "closing immediately after pickup preserves coins")

func _run() -> void:
	var label: String = get_script().resource_path.get_file().get_basename()
	var original_path := Game.SAVE_PATH
	var original := Game.save
	var unsaved := Game._unsaved
	var saved_at := Game._saved_at
	var state := Game.state
	var hub := Game.in_hub
	var skip := Game.skip_title
	var brave := Game.brave
	var paused := get_tree().paused
	Game.SAVE_PATH = "user://%s_%d.json" % [label, OS.get_process_id()]
	Game.save = Game._fresh.duplicate(true)
	await exercise()
	Game.erase_save_files()
	Game.save = original
	Game.SAVE_PATH = original_path
	Game._unsaved = unsaved
	Game._saved_at = saved_at
	Game.in_hub = hub
	Game.skip_title = skip
	Game.brave = brave
	Game.state = state
	get_tree().paused = paused
	Game.apply_settings()
	print("RESULT %s: %s" % [label, "OK" if failures == 0 else "FAIL %d" % failures])
	get_tree().quit(int(failures > 0))
