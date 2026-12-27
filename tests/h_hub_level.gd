extends Node3D
## Structure of the village: gates, coins, friends, spots, and that it is no level.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 20000 res://tests/h_hub_level.tscn

const HubScript := preload("res://scripts/levels/level_hub.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Villagers := preload("res://scripts/things/villagers.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")
const WATER_TRIANGLE_LIMIT: int = 220

var _fails := 0


func _ready() -> void:
	var saved: Dictionary = Game.save.duplicate(true)
	var locale: String = Game.device_locale
	var muted: bool = Sfx.muted
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	Game.in_hub = true
	Game.save.hub_coins = 0
	Game.save.character = "chick"
	Game.save.level = "snow"
	Game.save.levels = {
		"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 5},
		"snow": {"best_time": 200.0, "best_friends": 2, "medal": 1, "done": true, "stars": 1, "treasures": 2},
	}
	await _full_village()
	await _fresh_village()
	await _one_time_coins()
	await _fountain()
	_more_levels()
	_no_level()
	Game.in_hub = false
	Game.save = saved
	Game.device_locale = locale
	Sfx.set_muted(muted)
	Game.apply_settings()
	Game._save()
	print("RESULT hub level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _build() -> Node3D:
	Game.reset_run()
	var hub: Node3D = HubScript.new()
	add_child(hub)
	for i in 4:
		await get_tree().physics_frame
	return hub


func _full_village() -> void:
	var hub: Node3D = await _build()
	_check(hub.portals.size() == Game.LEVELS.size(), "one gate per level: %d" % hub.portals.size())
	for i in hub.portals.size():
		var gate: Node3D = hub.portals[i]
		var id: String = Game.LEVELS[i].id
		var record := Game.level_record(id)
		_check(gate.entry.id == id and gate.get_node("NameLabel").text == Game.level_name(id), "gate %d has the name of %s" % [i, id])
		_check(gate.stars == record.stars and gate.treasures == record.treasures and gate.medal == record.medal, "gate %s shows the save" % id)
		_check(gate.THEMES.has(id), "gate %s has its own look" % id)
		for k in range(i + 1, hub.portals.size()):
			_check(gate.position.distance_to(hub.portals[k].position) > 6.4, "gates %d and %d stand apart" % [i, k])
		_check(absf(_ground(gate.spot.global_position)) < 0.05, "ring of %s is on the lawn" % id)
	_check(hub.get_node("Board/Stars").text == "4/%d" % Game.max_stars(), "board stars: %s" % hub.get_node("Board/Stars").text)
	_check(hub.get_node("Board/Treasures").text == "3/%d" % Game.max_treasures(), "board treasures: %s" % hub.get_node("Board/Treasures").text)
	_check(hub.villagers.count == 4, "7 friends give 4 villagers: %d" % hub.villagers.count)
	_check(hub.villagers.find_children("*", "CollisionObject3D", true, false).is_empty(), "villagers have no collision")
	_check(Villagers.wanted(0) == 0 and Villagers.wanted(1) == 1 and Villagers.wanted(100) == Villagers.MOST_OF_LEVEL, "number of villagers of a level grows and is capped")
	_check(hub.FRIEND_SPOTS.size() >= Game.LEVELS.size() and hub.villagers.seats.size() >= Game.LEVELS.size(), "a place for every villager")
	for i in Game.LEVELS.size():
		for spot: Vector3 in hub.FRIEND_SPOTS[i]:
			_check(absf(_ground(spot)) < 0.05, "villager place %s is on the lawn" % spot)
			for gate: Node3D in hub.portals:
				_check(gate.spot.global_position.distance_to(spot) > 1.7, "and not in the ring of %s" % gate.entry.id)
		_check(absf(_ground(hub.villagers.seats[i]) ) < 0.05, "seat %d stands on the lawn" % i)
	_check(absf(_ground(hub.HOST_SPOT)) < 0.05, "the host stands on the lawn")
	var places: PackedVector3Array = hub.coin_places()
	_check(places.size() == 20 and hub.coins.multimesh.instance_count == 20, "20 coins")
	for pos in places:
		var gap := pos.y - _ground(pos)
		_check(gap > 0.35 and gap < 1.4, "coin at %s floats %.2f m over solid ground" % [pos, gap])
	_check(absf(_ground(hub.SPAWN)) < 0.05, "start on the ground")
	_check(hub.stall_spot != null and hub.tent_spot != null, "stall and tent have rings")
	var enemies := hub.find_children("*", "CollisionObject3D", true, false).filter(
		func(node: CollisionObject3D) -> bool: return node.collision_layer & (Game.ENEMY | Game.HITTABLE) != 0)
	_check(enemies.is_empty(), "nothing that hurts or can be hit")
	hub.free()
	await get_tree().process_frame


func _fresh_village() -> void:
	Game.save.levels = {}
	var hub: Node3D = await _build()
	_check(hub.villagers.count == 0, "no villagers in a new game")
	_check(hub.get_node("Board/Stars").text == "0/%d" % Game.max_stars(), "empty board")
	hub.free()
	await get_tree().process_frame


func _fountain() -> void:
	var hub: HubScript = (await _build()) as HubScript
	hub.set_process(false)
	var water: MeshInstance3D = hub.get_node_or_null("FountainWater") as MeshInstance3D
	var audio: AudioStreamPlayer3D = hub.get_node_or_null("FountainAudio") as AudioStreamPlayer3D
	_check(water != null and water.mesh != null and audio != null, "village owns a water mesh and positional audio")
	if water == null or water.mesh == null or audio == null:
		hub.free()
		return
	_check(water.mesh.get_surface_count() == 1 and water.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"water uses one surface without a shadow pass")
	var material: ShaderMaterial = water.material_override as ShaderMaterial
	_check(material != null and material.shader == Decor.WATER_SHADER, "fountain shader on the water mesh")
	if water.mesh.get_surface_count() != 1 or material == null:
		hub.free()
		return
	_water_geometry(water.mesh)

	var player := Node3D.new()
	add_child(player)
	Game.player = player
	Game.start_level()
	var reduced: bool = bool(Game.setting("reduce_motion"))
	var quality: int = int(Game.setting("quality"))
	Game.save.reduce_motion = false
	Game.save.quality = 1
	var sound: float = Sfx.sound_volume
	Sfx.set_muted(false)
	Sfx.set_volumes(Sfx.music_volume, 1.0, Sfx.ui_volume)
	var start: float = float(material.get_shader_parameter(&"flow_phase"))
	hub._update_fountain(0.1)
	var normal: float = fposmod(float(material.get_shader_parameter(&"flow_phase")) - start, 1.0)
	_check(is_equal_approx(normal, 0.1 * Decor.WATER_SPEED / Decor.WATER_WAVELENGTH), "water scroll advances in metres per second")
	_check(audio.playing and audio.stream is AudioStreamWAV, "water loop begins near the player")
	var loop: AudioStreamWAV = audio.stream as AudioStreamWAV
	_check(loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end * 2 == loop.data.size(), "water loops over the whole sample")
	_check(hub._splash_stream == 0, "medium quality leaves splash particles off")

	Game.save.reduce_motion = true
	Game.save.quality = 2
	player.position.x = HubScript.FOUNTAIN_SOUND_REACH + 0.1
	start = float(material.get_shader_parameter(&"flow_phase"))
	hub._update_fountain(0.1)
	var calm: float = fposmod(float(material.get_shader_parameter(&"flow_phase")) - start, 1.0)
	_check(is_equal_approx(calm, normal * 0.4), "reducing motion slows the same phase to forty percent")
	_check(not audio.playing, "water is silent beyond nine metres")
	player.position = Vector3.ZERO
	hub._update_fountain(0.1)
	_check(hub._splash_stream == 0, "reduce motion suppresses the splash")
	Game.save.reduce_motion = false
	Sfx.set_muted(true)
	hub._update_fountain(0.1)
	_check(not audio.playing and hub._splash_stream != 0, "high quality emits a splash while mute silences the loop")
	Game.player = null
	player.free()
	hub._update_fountain(0.1)
	_check(not audio.playing, "fountain handles a departing player")
	Game.save.reduce_motion = reduced
	Game.save.quality = quality
	Sfx.set_muted(bool(Game.save.muted))
	Sfx.set_volumes(Sfx.music_volume, sound, Sfx.ui_volume)
	hub.free()
	await get_tree().process_frame


func _water_geometry(mesh: Mesh) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var triangles: int = mesh.get_faces().size() / 3
	_check(triangles > 0 and triangles <= WATER_TRIANGLE_LIMIT, "water triangles: %d (limit %d)" % [triangles, WATER_TRIANGLE_LIMIT])
	_check(vertices.size() == colors.size() and vertices.size() == uvs.size(), "water vertices have part colours and UVs")
	if vertices.size() != colors.size() or vertices.size() != uvs.size():
		return
	var basin_edge: float = 0.0
	var dome_top: float = 0.0
	var lips: int = 0
	var landings: int = 0
	for i: int in vertices.size():
		var point: Vector3 = vertices[i]
		if colors[i].r < 0.25 and is_equal_approx(point.y, 0.48):
			basin_edge = maxf(basin_edge, Vector2(point.x, point.z).length())
		elif colors[i].r < 0.75:
			dome_top = maxf(dome_top, point.y)
		elif is_equal_approx(uvs[i].x, 0.5):
			if is_zero_approx(uvs[i].y) and is_equal_approx(point.y, 1.7):
				lips += 1
			if uvs[i].y > 1.22 and is_equal_approx(point.y, 0.48):
				landings += 1
	_check(is_equal_approx(basin_edge, 1.9) and dome_top > 1.76, "basin fits inside the rim and a dome rises above the bowl")
	_check(lips == 8 and landings == 8, "eight ribbons flow down from the bowl into the basin")


## Touching a coin pays once; the next visit does not place it again.
func _one_time_coins() -> void:
	var hub: Node3D = await _build()
	Game.start_level()
	var bank := Game.bank()
	var player: CharacterBody3D = PlayerScript.new()
	player.position = hub.coin_places()[1] + Vector3.DOWN * 0.6
	add_child(player)
	for i in 20:
		await get_tree().physics_frame
	_check(Game.bank() == bank + 1, "coin pays into the wallet once: %d" % (Game.bank() - bank))
	_check(Game.has_hub_coin(1) and not Game.has_hub_coin(0), "coin 1 is remembered")
	hub.free()
	player.free()
	hub = await _build()
	_check(hub.coins.multimesh.instance_count == 19, "19 coins on the next visit: %d" % hub.coins.multimesh.instance_count)
	hub.free()
	Game.save.hub_coins = (1 << 20) - 1
	hub = await _build()
	_check(hub.coins.multimesh.instance_count == 0, "no coins when all are found")
	hub.free()
	await get_tree().process_frame


## A sixth level gets a gate of their own without new code.
func _more_levels() -> void:
	for count in [5, 6]:
		var apart: float = HubScript.around(HubScript.gate_angle(0, count), HubScript.GATE_REACH).distance_to(HubScript.around(HubScript.gate_angle(1, count), HubScript.GATE_REACH))
		_check(apart > 6.4 and absf(HubScript.gate_angle(count - 1, count)) <= 80.01, "%d gates fit, %.1f m apart" % [count, apart])
	var gate: Node3D = preload("res://scripts/things/level_portal.gd").new()
	gate.entry = {"id": "clouds", "name": "Bulut Kalesi", "script": ""}
	gate.index = 5
	add_child(gate)
	_check(gate.get_node("NameLabel").text == "Bulut Kalesi" and gate.stars == 0 and gate.spot != null, "an unknown level gets a plain gate")
	gate.free()


func _no_level() -> void:
	for entry in Game.LEVELS:
		_check(entry.id != Game.HUB.id, "the village is no level")
	_check(not Game.set_level("hub"), "the village cannot be chosen as a level")
	Game.in_hub = true
	_check(Game.max_stars() == Game.LEVELS.size() * 3 and Game.max_treasures() == Game.LEVELS.size() * 3, "totals unchanged")
	Game.reset_run()
	Game.start_level()
	_check(Game.damage(1) and Game.hearts == Game.max_hearts, "nothing hurts here")
	Game.complete_level()
	_check(Game.state == Game.State.PLAYING, "no finish here")
	_check(not Game.collect_treasure(0), "no treasure here")
	Game.reset_run()


func _ground(pos: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.3, pos + Vector3.DOWN * 10.0, Game.WORLD)
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	return found.position.y if found else -100.0


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)
