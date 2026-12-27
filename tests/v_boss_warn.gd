extends Node3D
## The marks on the floor before the attacks of the boss: the marked area is the area that is hit,
## it is there early enough, it goes away with the hit, and it is calm with reduced motion.
## A grid of dummies stands on the whole arena; the real hit code of the boss, the ring and the pods
## is asked for each of them. With a window it compares the drawn pixels and saves pictures instead:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/v_boss_warn.tscn

const LevelScript := preload("res://scripts/levels/level_forest.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Boss := preload("res://scripts/things/boss.gd")
const RingScript := preload("res://scripts/things/boss_ring.gd")
const PodScript := preload("res://scripts/things/boss_pod.gd")
const FOLDER := "res://build/shots/boss/"
const GRID := 0.75
## Places this near to the edge of an area may differ.
const EDGE := 0.12


class Dummy extends CharacterBody3D:
	var hurt := false

	func take_hit(_from: Vector3, _amount := 1) -> void:
		hurt = true

	func is_pounding() -> bool:
		return false

	func launch(_velocity: Vector3) -> void:
		pass


var _fails := 0
var _level: Node3D
var _boss: Node3D
var _mid := Vector3.ZERO
var _goal: Dummy  ## the one the boss aims at
var _probe: Dummy  ## the one that is asked
var _places: Array[Vector3] = []


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.merge({"level": "forest", "quality": 1, "reduce_motion": false, "hat": "", "face": "", "neck": "", "back": "", "character": "chick"}, true)
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	Game.apply_settings()
	_boss = _level.boss
	_mid = _boss.center
	_goal = Dummy.new()
	_probe = Dummy.new()
	add_child(_goal)
	add_child(_probe)
	Game.player = _goal
	_goal.global_position = _mid + Vector3(0, 0, 20)
	var steps := ceili(12.0 / GRID)
	for x in range(-steps, steps + 1):
		for z in range(-steps, steps + 1):
			var off := Vector3(x, 0, z) * GRID
			if off.length() < _boss.arena_radius - EDGE:
				_places.append(_mid + off)
	await _ticks(20)
	Game.start_level()
	_look()
	_floor()
	if DisplayServer.get_name() == "headless":
		await _attacks()
		print("     pictures NOT tested (needs a window)")
	else:
		await _pictures()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT v_boss_warn: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


## All attacks in each phase, without and with reduced motion.
func _attacks() -> void:
	for calm: bool in [false, true]:
		Game.set_setting("reduce_motion", calm)
		print("[reduce motion %s, %d places]" % ["on" if calm else "off", _places.size()])
		for run: Array in [[0, Vector3.ZERO, Vector3(0, 0, 7)], [1, Vector3(5, 0, -4), Vector3(-6, 0, 1)], [2, Vector3(-9, 0, 2), Vector3(-7, 0, -6)]]:
			if calm and run[0] == 1:
				continue
			await _charge(run[0], run[1], run[2], calm)
		await _slam(1, Vector3(4, 0, 3), calm)
		await _pods(calm)
	Game.set_setting("reduce_motion", false)
	await _reset_clears()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _look() -> void:
	var marks: MultiMeshInstance3D = _boss._marks
	var drawn := _boss.find_children("*", "MultiMeshInstance3D", true, false)
	_check(drawn.size() == 1 and marks.multimesh.mesh.get_surface_count() == 1 and marks.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "one MultiMesh with one surface and no shadow: one draw call")
	_check(not marks.visible, "nothing drawn while the boss sleeps")
	var pod := PodScript.new()
	add_child(pod)
	_check(pod.find_children("*", "GeometryInstance3D", true, false).size() == 1, "a pod has no ground mesh of its own")
	pod.free()


## The marks are cut at the arena's edge: everywhere inside there is flat floor right below.
func _floor() -> void:
	var worst := 0.0
	var holes := 0
	var space := get_world_3d().direct_space_state
	for i in 72:
		for share: float in [0.3, 0.7, 1.0]:
			var at: Vector3 = _mid + Vector3(sin(TAU * i / 72.0), 0, cos(TAU * i / 72.0)) * _boss.arena_radius * share
			var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5, Game.WORLD)
			query.hit_from_inside = false
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				holes += 1
			else:
				worst = maxf(worst, absf(hit.position.y - _mid.y))
	_check(holes == 0 and worst < 0.05, "flat floor under all marks: %d holes, off by %.3f m" % [holes, worst])
	_boss._marks.begin(0.0)
	_boss._marks.add_lane(_mid, Vector3.RIGHT, 50.0, 2.0, 1.0)
	_check(_boss._marks.covers(_mid + Vector3.RIGHT * 11.4) and not _boss._marks.covers(_mid + Vector3.RIGHT * 11.6), "marks end at the edge of the arena")
	_boss._marks.clear()


func _stage(phase: int, from: Vector3, to: Vector3) -> void:
	_boss._clear_hazards()
	_boss.hits = phase
	_boss.global_position = _mid + from
	_goal.global_position = _mid + to
	var way := to - from
	_boss.rotation.y = atan2(-way.x, -way.z)
	_boss._turn = 0


## Follows an attack until `done`, asking `hits` every tick for every place. Compares the places hit
## with those marked, and measures how long each of them was marked before.
func _follow(what: String, calm: bool, hits: Callable, done: Callable) -> void:
	var since := PackedInt32Array()
	var hit_at := PackedInt32Array()
	since.resize(_places.size())
	since.fill(-1)
	hit_at.resize(_places.size())
	hit_at.fill(-1)
	var early := 0
	var lead := 100000
	var last := {}
	var jump := 0.0
	var back := 0.0
	var moved := false
	var most := 0
	var tick := 0
	# Places that were marked for the full MARK_MIN and yet never hit.
	var promised := {}
	while tick < 900:
		await get_tree().physics_frame
		tick += 1
		most = maxi(most, _boss._marks.areas.size())
		moved = moved or _boss._marks._phase != 0.0
		for area in _boss._marks.areas:
			var key := "%d %s" % [area.kind, area.at if area.kind == 2 else Vector3.ZERO]
			if last.has(key):
				back = maxf(back, last[key][0] - area.fill)
				jump = maxf(jump, absf(last[key][1] - area.strength))
			last[key] = [area.fill, area.strength]
		var asked: bool = hits.is_valid()
		for i in _places.size():
			if hit_at[i] >= 0:
				continue
			# Hit first: the mark of the wave is gone in the tick in which the ring passes.
			if asked and hits.call(_places[i]):
				hit_at[i] = tick
				if since[i] < 0:
					if not _at_edge(_places[i]):
						early += 1
				elif not _at_edge(_places[i]):
					lead = mini(lead, tick - since[i])
				continue
			if _boss._marks.covers(_places[i]):
				if since[i] < 0:
					since[i] = tick
				elif tick - since[i] >= int(Boss.MARK_MIN * 60.0) - 1:
					promised[i] = true
			elif since[i] >= 0:
				since[i] = -1
		if done.call():
			break
	var hit := 0
	var spared := 0
	for i in _places.size():
		if hit_at[i] >= 0:
			hit += 1
		elif promised.has(i) and not _near_hit(i, hit_at):
			spared += 1
	_check(hit > 10 and early == 0, "%s: %d places hit, %d of them without a mark" % [what, hit, early])
	_check(spared == 0, "%s: %d marked places never hit" % [what, spared])
	_check(lead / 60.0 >= Boss.MARK_MIN - 0.02, "%s: marked at least %.2f s before the hit" % [what, lead / 60.0])
	_check(back < 0.001 and jump < 0.25, "%s: fills without going back (%.3f), no flashing (step %.2f)" % [what, back, jump])
	_check(moved != calm, "%s: the pattern %s" % [what, "moves" if moved else "stands still"])
	print("     %s: up to %d areas in one draw call" % [what, most])


## Is this place within EDGE of an edge of the marks?
func _at_edge(place: Vector3) -> bool:
	var count := 0
	for off: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if _boss._marks.covers(place + off * EDGE):
			count += 1
	return count > 0 and count < 4


## A marked place that is not hit has to lie at the edge: a neighbour in the grid is hit.
func _near_hit(index: int, hit_at: PackedInt32Array) -> bool:
	for i in _places.size():
		if hit_at[i] >= 0 and _places[i].distance_to(_places[index]) < GRID * 1.01:
			return _edge_of_lane(_places[index])
	return false


## Exact distance to the edge of what the last attack marked.
var _shape := Callable()


func _edge_of_lane(place: Vector3) -> bool:
	return _shape.is_valid() and absf(float(_shape.call(place))) < EDGE


func _touch(place: Vector3) -> bool:
	_probe.hurt = false
	_probe.global_position = place
	_boss._check_touch(_probe)
	return _probe.hurt


func _charge(phase: int, from: Vector3, to: Vector3, calm: bool) -> void:
	_stage(phase, from, to)
	_boss._enter(Boss.State.WARN_CHARGE)
	# The aim has to follow somebody who walks, and then stand still.
	var walk := Vector3(0.03, 0, 0.02)
	var line := {"from": Vector3.ZERO, "to": Vector3.ZERO}
	var watch := func(place: Vector3) -> bool:
		return _boss.state == Boss.State.CHARGE and _touch(place)
	var end := func() -> bool:
		_goal.global_position += walk
		if _boss.state == Boss.State.WARN_CHARGE:
			line.from = _boss.global_position
		line.to = _boss.global_position
		return _boss.state == Boss.State.DIZZY
	_shape = func(place: Vector3) -> float:
		return Geometry3D.get_closest_point_to_segment(place, line.from, line.to).distance_to(place) - Boss.TOUCH_RADIUS
	await _follow("charge %d" % (phase + 1), calm, watch, end)
	await _ticks(2)
	_check(_boss._marks.areas.is_empty(), "charge %d: the mark is gone at the wall" % (phase + 1))


func _slam(phase: int, from: Vector3, calm: bool) -> void:
	_stage(phase, from, Vector3(0, 0, -8))
	_boss._enter(Boss.State.WARN_SLAM)
	_shape = Callable()
	var ring: Array = [null]
	var watch := func(place: Vector3) -> bool:
		if ring[0] == null and _boss.state == Boss.State.CHASE:
			ring[0] = _boss._hazards.back()
		if ring[0] == null or not is_instance_valid(ring[0]):
			return false
		# The body lands on what is right below it.
		if ring[0].radius < 2.2 and _touch(place):
			return true
		var kept: Node = Game.player
		_probe.hurt = false
		_probe.global_position = place
		Game.player = _probe
		ring[0]._physics_process(0.0)
		ring[0]._hit = false
		Game.player = kept
		return _probe.hurt
	var end := func() -> bool:
		_goal.global_position = _mid + Vector3(0, 6, -8)  # up in the air: the ring passes below
		if _boss.state == Boss.State.CHASE:
			_boss._age = 0.0
			_boss.global_position = _mid + from
		return ring[0] != null and (not is_instance_valid(ring[0]) or ring[0].radius > 22.0)
	await _follow("slam", calm, watch, end)
	_check(_boss._marks.areas.is_empty(), "slam: the mark is gone when the ring has passed")


func _pods(calm: bool) -> void:
	_stage(2, Vector3(0, 0, -5), Vector3(2, 0, 4))
	_boss._enter(Boss.State.WARN_PODS)
	var middles: Array[Vector3] = []
	var watch := func(place: Vector3) -> bool:
		var struck := false
		for hazard: Variant in _boss._hazards:
			if is_instance_valid(hazard) and hazard is PodScript and hazard.progress() >= 0.985:
				var kept: Node = Game.player
				_probe.hurt = false
				_probe.global_position = place
				Game.player = _probe
				var puffs: Node = hazard.get_parent()
				var before := puffs.get_child_count()
				hazard._burst()
				while puffs.get_child_count() > before:
					puffs.get_child(-1).free()
				hazard.set_physics_process(true)
				Game.player = kept
				struck = struck or _probe.hurt
		return struck
	var end := func() -> bool:
		if middles.is_empty():
			for hazard: Variant in _boss._hazards:
				if is_instance_valid(hazard):
					middles.append(hazard.global_position)
		if _boss.state == Boss.State.CHASE:
			_boss._age = 0.0
		var left: Array = _boss._hazards.filter(func(h: Variant) -> bool: return is_instance_valid(h) and not h.is_queued_for_deletion())
		return not middles.is_empty() and left.is_empty()
	_shape = func(place: Vector3) -> float:
		var near := 100.0
		for middle in middles:
			near = minf(near, Vector2(place.x - middle.x, place.z - middle.z).length() - PodScript.HIT_RADIUS)
		return near
	await _follow("pods", calm, watch, end)
	await _ticks(2)
	_check(middles.size() == Boss.POD_COUNT and _boss._marks.areas.is_empty(), "pods: %d marks, gone with the last one" % middles.size())


func _reset_clears() -> void:
	_stage(1, Vector3.ZERO, Vector3(0, 0, 7))
	_boss._enter(Boss.State.WARN_SLAM)
	await _ticks(10)
	_check(_boss._marks.visible, "marks shown")
	Game.player = null
	_boss.reset()
	_check(not _boss._marks.visible and _boss._marks.areas.is_empty(), "sent back: no mark is left")
	_boss._enter(Boss.State.CHASE)
	Game.player = _goal


# --- Pictures -------------------------------------------------------------------------------------

func _shot(picture := "") -> Image:
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if picture != "":
		image.save_png(FOLDER + picture + ".png")
	return image


func _pictures() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var camera := Camera3D.new()
	camera.far = 300.0
	add_child(camera)
	camera.make_current()
	var player := PlayerScript.new()
	add_child(player)
	player.set_physics_process(false)
	Game.player = _goal
	_apply_look()
	# state, age, from, to, name, reduced motion
	var views: Array[Array] = [
		[Boss.State.WARN_CHARGE, 0.45, Vector3(0, 0, -4), Vector3(1.5, 0, 6), "warn_charge", false],
		[Boss.State.CHARGE, 0.35, Vector3(0, 0, -4), Vector3(1.5, 0, 6), "charge", false],
		[Boss.State.WARN_SLAM, 0.7, Vector3(0, 0, -3), Vector3(0, 0, 6), "warn_slam", false],
		[Boss.State.CHASE, 0.6, Vector3(0, 0, -3), Vector3(0, 0, 6), "slam_wave", false],
		[Boss.State.PODS, 0.95, Vector3(0, 0, -5), Vector3(0, 0, 5), "pods", false],
		[Boss.State.WARN_CHARGE, 0.45, Vector3(0, 0, -4), Vector3(1.5, 0, 6), "warn_charge_calm", true],
	]
	for view in views:
		Game.set_setting("reduce_motion", view[5])
		_stage(1, view[2], view[3])
		var first := {Boss.State.CHARGE: Boss.State.WARN_CHARGE, Boss.State.CHASE: Boss.State.WARN_SLAM, Boss.State.PODS: Boss.State.WARN_PODS}
		_boss._enter(first.get(view[0], view[0]))
		for i in 400:
			if _boss.state == view[0] and _boss._age >= view[1] - 0.01:
				break
			_goal.global_position = _mid + view[3] + (Vector3.UP * 5.0 if view[0] == Boss.State.CHASE else Vector3.ZERO)
			await get_tree().physics_frame
		get_tree().paused = true
		player.global_position = _mid + view[3]
		player.rotation.y = 0.0
		player.reset_physics_interpolation()
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 55.0
		camera.global_position = _mid + view[3] + Vector3(0, 5.2, 8.5)
		camera.look_at(_mid + view[3] + Vector3(0, 0.4, -3.0))
		await _shot(view[4])
		var with := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_boss._marks.hide()
		await _shot()
		var without := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_boss._marks.show()
		_check(with - without == 1, "%s: %d draw call for the marks" % [view[4], with - without])
		await _pixels(camera, view[4])
		get_tree().paused = false
	Game.set_setting("reduce_motion", false)
	player.free()
	camera.free()


## The look the game gives a level.
func _apply_look() -> void:
	var look: Script = load("res://scripts/look.gd")
	if look.has_method(&"apply"):
		look.call(&"apply", _level)


## From straight above, only the marks: every pixel that changes lies in a marked place and the
## other way round.
func _pixels(camera: Camera3D, what: String) -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24.0
	camera.global_position = _mid + Vector3.UP * 1.0
	camera.global_rotation = Vector3(-PI * 0.5, 0, 0)
	var bright := {}
	for show: bool in [false, true]:
		_boss._marks.visible = show
		bright[show] = await _shot()
	var size: Vector2 = Vector2(bright[true].get_size())
	var wrong := 0
	var seen := 0
	for x in range(0, int(size.x), 3):
		for y in range(0, int(size.y), 3):
			var spot := Vector2(x + 0.5, y + 0.5) / size * get_viewport().get_visible_rect().size
			var place := camera.project_position(spot, 1.0)
			var a: Color = bright[false].get_pixel(x, y)
			var b: Color = bright[true].get_pixel(x, y)
			var painted := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.02
			if painted:
				seen += 1
			if painted != _boss._marks.covers(place) and not _at_edge(place):
				# Something may stand on the floor there; paint outside is always wrong.
				if painted:
					wrong += 1
	_check(seen > 100 and wrong == 0, "%s: %d painted points, %d outside the marked area" % [what, seen, wrong])
