extends Node
## Object counts over two rounds of all levels, village -> level -> village. Counts must stay flat.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/h_hub_leak.tscn

## Every level twice.
var ROUNDS: int = Game.LEVELS.size() * 2
## The first round of each level fills caches (scripts, models, sounds).
var SETTLE: int = Game.LEVELS.size() - 1

var _saved := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	_saved = Game.save.duplicate(true)
	Game.save.levels = {"meadow": {"best_time": 90.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 7},
		"snow": {"best_time": 0.0, "best_friends": 5, "medal": 0, "done": true, "stars": 3, "treasures": 0}}
	Game.save.level = "meadow"
	Game.save.hub_coins = 0
	get_parent().remove_child(self)
	tree.root.add_child(self)
	Sfx.finish_music()
	tree.change_scene_to_file("res://main.tscn")
	await _ticks(60)
	var village: Array[Dictionary] = []
	for i in ROUNDS:
		Game.set_level(Game.LEVELS[i % Game.LEVELS.size()].id, true)
		await _ticks(90)
		Game.enter_hub()
		await _ticks(90)
		# The menus of the village belong to a visit.
		var scene := tree.current_scene
		for menu: String in ["shop", "animals"]:
			Game.open_hub_menu(menu)
			await _ticks(5)
			scene.get_node("Hud").close_overlay()
			await _ticks(40)
		village.append(_snap())
		print("round %d in the village: %s" % [i + 1, village[-1]])
	var ok := true
	for key: String in ["objects", "nodes", "orphans", "resources", "connections"]:
		var values := village.slice(SETTLE).map(func(snap: Dictionary) -> int: return snap[key])
		var flat: bool = values.max() - values.min() <= (4 if key == "objects" else 0)
		ok = ok and flat
		print("ok   " if flat else "FAIL ", key, " flat from round %d on: %s" % [SETTLE + 1, values])
	Game.in_hub = false
	Game.save = _saved
	Game._save()
	print("RESULT hub leak: ", "ok" if ok else "FAILED")
	tree.quit(0 if ok else 1)


func _snap() -> Dictionary:
	var connections := 0
	for entry in Game.get_signal_list():
		connections += Game.get_signal_connection_list(entry.name).size()
	return {
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"connections": connections,
	}


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
