extends Node3D
## What the village shows for three saves (new game, half way, everything done), what the villagers
## say, that the feast comes once, and that node counts stay the same from visit to visit.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/z_hub_progress.tscn

const HubScript := preload("res://scripts/levels/level_hub.gd")
const Villagers := preload("res://scripts/things/villagers.gd")
const Talk := preload("res://scripts/things/hub_talk.gd")
const PlayerScript := preload("res://scripts/player.gd")
const VISITS := 6

var _fails := 0
var _nodes := {}
var _toasts: Array[String] = []


## Also used by tests/z_hub_shots.gd.
static func apply_save(state: String) -> void:
	Game.save.merge({"character": "chick", "hat": "", "face": "", "neck": "", "back": "", "level": "meadow", "bank": 0, "hub_coins": 0, "goals": {}, "level_coins": {}, "hub_party": false, "levels": {}}, true)
	match state:
		"mid":
			Game.save.merge({"level": "forest", "bank": 148, "level_coins": {"meadow": [57, 94]}, "levels": {
				"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7},
				"snow": {"best_time": 200.0, "best_friends": 5, "medal": 1, "done": true, "stars": 3, "treasures": 2},
				"forest": {"best_time": 0.0, "best_friends": 3, "medal": 0, "done": false, "stars": 0, "treasures": 1},
			}}, true)
		"complete":
			var levels := {}
			for entry in Game.LEVELS:
				levels[entry.id] = {"best_time": 60.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
			Game.save.merge({"level": "sky", "bank": 900, "levels": levels}, true)


func _ready() -> void:
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	var saved := Game.save.duplicate(true)
	Game.in_hub = true
	Game.toast.connect(func(text: String) -> void: _toasts.append(text))
	await _state("fresh", {"villagers": 0, "sitting": 0, "monuments": 0, "treasures": 0})
	await _state("mid", {"villagers": 8, "sitting": 2, "monuments": 2, "treasures": 5})
	await _state("complete", {"villagers": Game.LEVELS.size() * Villagers.MOST_OF_LEVEL, "sitting": Game.LEVELS.size(), "monuments": Game.LEVELS.size(), "treasures": Game.max_treasures()})
	_talk()
	await _speech()
	await _feast()
	await _visits()
	Game.in_hub = false
	Game.save = saved
	Game._save()
	print("RESULT hub progress: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _open() -> Node3D:
	Game.reset_run()
	var hub: Node3D = HubScript.new()
	add_child(hub)
	Game.start_level()
	for i in 4:
		await get_tree().physics_frame
	return hub


func _close(hub: Node3D) -> void:
	hub.free()
	await get_tree().process_frame


func _state(state: String, want: Dictionary) -> void:
	print("[%s]" % state)
	apply_save(state)
	var hub: Node3D = await _open()
	_check(hub.villagers.count == want.villagers, "%d friends live here: %d" % [want.villagers, hub.villagers.count])
	_check(hub.villagers.sitting == want.sitting and (hub.flame != null) == (want.sitting > 0), "%d sit at the fire, burning: %s" % [hub.villagers.sitting, hub.flame != null])
	_check(hub.monuments.size() == want.monuments, "%d monuments" % hub.monuments.size())
	_check(Game.total_treasures() == want.treasures, "%d treasures in the save for the case" % Game.total_treasures())
	_check(hub.goal_board.texts.text.count("\n") == 6 and Game.goals.active().size() == 3, "three goals on the board: %s" % hub.goal_board.texts.text.replace("\n", " / "))
	for i in Game.LEVELS.size():
		var place := HubScript.monument_place(i, Game.LEVELS.size())
		var stands := _ground(place + Vector3.UP * 4.0) > 0.5
		_check(stands == Game.level_record(Game.LEVELS[i].id).done, "monument of %s stands: %s" % [Game.LEVELS[i].id, stands])
		for gate: Node3D in hub.portals:
			_check(place.distance_to(gate.spot.global_position) > 2.0, "monument %d is clear of the ring of %s" % [i, gate.entry.id])
	# Nobody arrives in a ring, and no gate stands behind the arriving player, where the camera is.
	for gate: Node3D in hub.portals:
		var ring: Vector3 = gate.spot.global_position
		_check(Vector2(ring.x - HubScript.SPAWN.x, ring.z - HubScript.SPAWN.z).length() > 4.0 and gate.global_position.z < HubScript.SPAWN.z, "%s gate is clear of the arrival" % gate.entry.id)
	var colours := _nut_colours(hub)
	_check(colours == want.treasures + 2, "golden caps in the middle mesh: %d for %d treasures" % [colours, want.treasures])
	var draws := 0
	for node in hub.villagers.find_children("*", "GeometryInstance3D", true, false):
		draws += 1
		_check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts no shadow" % node.name)
	_check(draws <= 9, "villagers need at most 9 draw calls: %d" % draws)
	_nodes[state] = hub.find_children("*", "", true, false).size()
	print("     %d nodes" % _nodes[state])
	await _close(hub)


## Nuts in full colour in the section "Middle": the sign of the board and of the case are two more.
func _nut_colours(hub: Node3D) -> int:
	var nut := preload("res://scripts/level_parts.gd").model("hub_nut")
	var colors: PackedColorArray = nut.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var cream := colors[0]
	var per_nut := colors.count(cream)
	var found := 0
	for node in hub.find_children("*", "MeshInstance3D", true, false):
		if node.get_parent().name == "Middle" and node.name != "Shadows":
			found += (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray).count(cream)
	return found / per_nut


func _talk() -> void:
	print("[hints]")
	apply_save("fresh")
	_check(Talk.hints()[0].contains("Çayır Adaları"), "new game: %s" % " | ".join(Talk.hints()))
	apply_save("mid")
	_check(Talk.hints()[0].contains("Mantar Ormanı") and Talk.hints().any(func(line: String) -> bool: return line.contains("Kar Tepeleri")), "half way: %s" % " | ".join(Talk.hints()))
	apply_save("complete")
	_check(Talk.hints()[-1].contains("Bütün adaları"), "all done: %s" % " | ".join(Talk.hints()))
	Game.save.levels.sky = {"best_time": 60.0, "best_friends": 4, "medal": 2, "done": true, "stars": 5, "treasures": 3}
	var lines := Talk.hints()
	_check(lines.size() == 3 and lines[0].contains("kafeste") and lines[1] == "Bir hazine hâlâ Bulut Şatosu bölümünde saklı!" and lines[2].contains("altın madalya"), "last things: %s" % " | ".join(lines))
	for entry in Game.LEVELS:
		_check(Talk.lines_of(entry.id, 1).size() == 2 and Talk.lines_of(entry.id, 1)[0] != Talk.THANKS, "%s has a line of its own" % entry.id)


## Standing next to the host opens the bubble; all lines are said once, then it is quiet.
func _speech() -> void:
	print("[speech]")
	apply_save("mid")
	var hub: Node3D = await _open()
	var player: CharacterBody3D = PlayerScript.new()
	player.position = HubScript.HOST_SPOT + Vector3(-1.4, 0.05, 1.4)
	add_child(player)
	Game.player = player
	await _ticks(30)
	var bubble: Node3D = hub.villagers.bubble
	_check(bubble.visible and bubble.label.text == Talk.hints()[0], "host says: %s" % bubble.label.text)
	await _ticks(290)
	_check(bubble.label.text == Talk.hints()[1], "then: %s" % bubble.label.text)
	await _ticks(620)
	_check(not bubble.visible, "quiet when everything is said")
	player.global_position = Vector3(12, 0.05, -5)
	await _ticks(20)
	player.global_position = HubScript.FRIEND_SPOTS[1][0] + Vector3(1.2, 0.05, 0)
	await _ticks(30)
	_check(bubble.visible and bubble.label.text == Talk.HOME.snow, "friend from the snow: %s" % bubble.label.text)
	player.free()
	await _close(hub)


func _feast() -> void:
	print("[feast]")
	apply_save("complete")
	Game.save.levels.erase("sky")
	var hub: Node3D = await _open()
	_check(not hub.has_node("Fireworks") and not Game.save.hub_party, "no feast while a level is missing")
	var plain: int = hub.get_node("Bunting").find_children("*", "MeshInstance3D", true, false)[0].mesh.surface_get_array_len(0) if hub.has_node("Bunting") else 0
	await _close(hub)
	apply_save("complete")
	_toasts.clear()
	hub = await _open()
	_check(hub.has_node("Fireworks") and Game.save.hub_party, "fireworks on the first visit after the last level")
	_check(_toasts.size() == 1 and _toasts[0].contains("bayram"), "toast: %s" % ", ".join(_toasts))
	var more: int = hub.get_node("Bunting").find_children("*", "MeshInstance3D", true, false)[0].mesh.surface_get_array_len(0) if hub.has_node("Bunting") else 1
	_check(more > plain, "more bunting: %d instead of %d vertices" % [more, plain])
	var before := hub.find_children("*", "", true, false).size()
	await _ticks(600)
	_check(not hub.has_node("Fireworks"), "fireworks end by themselves (%d nodes, %d before)" % [hub.find_children("*", "", true, false).size(), before])
	await _close(hub)
	hub = await _open()
	_check(not hub.has_node("Fireworks"), "only once")
	await _close(hub)


func _visits() -> void:
	print("[visits]")
	for state: String in ["fresh", "mid", "complete"]:
		apply_save(state)
		Game.save.hub_party = true
		var counts: Array[int] = []
		var orphans: Array[int] = []
		var objects: Array[int] = []
		for i in VISITS:
			var hub: Node3D = await _open()
			counts.append(hub.find_children("*", "", true, false).size())
			await _close(hub)
			await get_tree().process_frame
			orphans.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
			objects.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
		_check(counts.min() == counts.max(), "%s: same nodes on every visit: %s" % [state, counts])
		_check(orphans.min() == orphans.max(), "%s: no orphans: %s" % [state, orphans])
		_check(objects[-1] <= objects[1] + 2, "%s: objects stay flat: %s" % [state, objects])


func _ground(pos: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * 12.0, Game.WORLD)
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	return found.position.y if found else -100.0


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)
