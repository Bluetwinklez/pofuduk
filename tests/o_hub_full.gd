extends Node3D
## The village with every friend of every level freed: everyone has a place of his own, the fire is
## open toward the arriving player, and nobody stands in a ring, a monument or another animal.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 20000 res://tests/o_hub_full.tscn

const HubScript := preload("res://scripts/levels/level_hub.gd")
const Villagers := preload("res://scripts/things/villagers.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")
const Talk := preload("res://scripts/things/hub_talk.gd")
## Two animals side by side, and an animal beside a body or a ring.
const APART := 1.05
## The side of the fire without seats, in degrees to each side of the way from the start.
const OPEN := 38.0

var _fails := 0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.in_hub = true
	Game.save.merge({"character": "chick", "hat": "", "face": "", "neck": "", "back": "", "level": "meadow", "hub_coins": 0, "hub_party": true}, true)
	for friends in range(1, 6):
		await _village(friends)
	for animal: String in ["fox", "frog"]:
		Game.save.character = animal
		await _village(5)
	Game.in_hub = false
	Game.save = saved
	Game._save()
	print("RESULT hub full: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _village(friends: int) -> void:
	print("[%d friends of every level, player is the %s]" % [friends, Game.save.character])
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"best_time": 60.0, "best_friends": friends, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	Game.reset_run()
	var hub: Node3D = HubScript.new()
	add_child(hub)
	for i in 6:
		await get_tree().physics_frame
	var folk: Array[Dictionary] = hub.villagers._folk
	var want: int = Game.LEVELS.size() * Villagers.wanted(friends)
	_check(hub.villagers.count == want and folk.size() == want + 1, "%d friends and the host" % want)
	_check(hub.villagers.sitting == (Game.LEVELS.size() if Villagers.wanted(friends) > 2 else 0), "%d at the fire" % hub.villagers.sitting)
	_check(hub.monuments.size() == Game.LEVELS.size(), "%d monuments" % hub.monuments.size())
	for group: Dictionary in hub.villagers._groups:
		_check(group.multi.instance_count == group.size and group.multi.mesh != null, "%s: %d of %s" % [group.node.name, group.size, group.animal])
	var closest := INF
	for i in folk.size():
		_check(not hub.villagers.lines_of(i).is_empty(), "villager %d has something to say" % i)
		for spot: Vector3 in [folk[i].home, folk[i].goal]:
			_check(absf(_ground(spot)) < 0.05 or folk[i].habit == Villagers.Habit.SIT, "%s is on the lawn" % spot)
			for k in Game.LEVELS.size():
				_check(HubScript.monument_place(k, Game.LEVELS.size()).distance_to(spot) > APART, "%s is clear of monument %d" % [spot, k])
			for gate: Node3D in hub.portals:
				_check(gate.spot.global_position.distance_to(spot) > 1.7, "%s is not in the ring of %s" % [spot, gate.entry.id])
			for other in range(i):
				closest = minf(closest, _way_apart(folk[i], folk[other]))
	_check(closest > APART, "closest two animals, with their walks: %.2f m" % closest)
	var way := HubScript.SPAWN - HubScript.FIRE
	for i in Decor.SEATS:
		var side := Decor.seat(HubScript.FIRE, i) - HubScript.FIRE
		var turn := absf(rad_to_deg(Vector2(way.x, way.z).angle_to(Vector2(side.x, side.z))))
		_check(turn > OPEN, "seat %d leaves the front open: %.0f degrees" % [i, turn])
	hub.free()
	await get_tree().process_frame


## Smallest distance between the places of two animals or between the lines they walk.
func _way_apart(a: Dictionary, b: Dictionary) -> float:
	var found := Geometry3D.get_closest_points_between_segments(a.home, a.goal + Vector3.RIGHT * 0.001, b.home, b.goal + Vector3.RIGHT * 0.001)
	return found[0].distance_to(found[1])


func _ground(pos: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 3.0, pos + Vector3.DOWN * 12.0, Game.WORLD)
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	return found.position.y if found else -100.0


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)
