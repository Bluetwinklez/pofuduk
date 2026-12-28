extends Node3D
## Kristal Mağara: safe practice, an echo crossing, a mushroom crossing, then both at the chasm.
## The overlook and the geode room branch off the main route.

const CavePilot := preload("res://scripts/levels/cave_pilot.gd")
const Parts := preload("res://scripts/levels/parts_cave.gd")
const Motion := preload("res://scripts/motion.gd")
const Resonator := preload("res://scripts/things/cave_resonator.gd")
const Cap := preload("res://scripts/things/cave_cap.gd")
const Cage := preload("res://scripts/things/cage.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Checkpoint := preload("res://scripts/things/checkpoint.gd")
const CoinField := preload("res://scripts/things/coin_field.gd")
const Gate := preload("res://scripts/things/gate.gd")
const Goal := preload("res://scripts/things/cave_goal.gd")
const Treasure := preload("res://scripts/things/treasure.gd")
const Hint := preload("res://scripts/things/hint.gd")
const Challenges := preload("res://scripts/things/challenges.gd")

const SPAWN := Vector3(0, 0, 9)
const KILL_Y := -12.0
const FRIENDS_NEEDED := 4
const MEDAL_TIMES: Array[float] = [100.0, 190.0, 360.0]
const GOAL := Vector3(10, 2.6, -131)
const GATE := Vector3(80, 2, -91)
const OVERLOOK := Vector3(11, 1, -91)
const HIDDEN_ROOM := Vector3(28, 0, -45)
const TREASURES: Array[Vector3] = [Vector3(-8, 0, 8), Vector3(31, 0, -43), Vector3(3, 2.6, -134)]

# Centre of the top, X/Z size, depth, bridge.
const SHELVES: Array[Array] = [
	[Vector3(0, 0, 0), Vector2(22, 26), 5.5, false],
	[Vector3(0, 0, -19), Vector2(5, 12), 2.4, true],
	[Vector3(0, 0, -40), Vector2(32, 30), 7.6, false],
	[Vector3(0, 1, -80), Vector2(32, 30), 6.0, false],
	[Vector3(36, 1.5, -80), Vector2(30, 30), 5.6, false],
	[Vector3(55, 1.5, -80), Vector2(4, 5), 2.1, true],
	[Vector3(61, 2, -80), Vector2(4, 5), 2.5, true],
	[Vector3(80, 2, -80), Vector2(30, 32), 6.4, false],
	[Vector3(80, 2.6, -126), Vector2(32, 30), 6.0, false],
	[Vector3(46.5, 2.6, -127), Vector2(35, 5), 2.6, true],
	[Vector3(13, 2.6, -127), Vector2(32, 30), 8.0, false],
	[Vector3(18, 0, -49), Vector2(4, 4.6), 2.7, true],
	[HIDDEN_ROOM, Vector2(16, 14), 5.5, false],
]
const RESONATORS: Array[Array] = [
	[Vector3(-4, 0, -3), 12.0, [[Vector3(-5, 0.65, -6.5), Vector2(3.6, 3.6)]]],
	[Vector3(0, 0, -51.5), 15.0, [[Vector3(0, 0.45, -57.8), Vector2(4.4, 3.5)], [Vector3(0, 0.85, -62), Vector2(4.4, 3.0)]]],
	[Vector3(78, 2, -93.4), 16.0, [[Vector3(80, 2.6, -103.0), Vector2(6.4, 6.0)], [Vector3(80, 2.6, -109.0), Vector2(5.0, 3.4)]]],
]
# Cap, drawn landing, required resonator (-1 means no requirement).
const CAPS: Array[Array] = [
	[Vector3(5, 0, -3.4), Vector3(5, 0, -10.8), -1],
	[Vector3(14, 1, -80), Vector3(24, 1.5, -80), -1],
	[Vector3(23, 1.5, -85), Vector3(12, 1, -85), -1],
	[Vector3(80, 2, -93.6), Vector3(80, 2.6, -103), 2],
]
const CAGES: Array[Vector3] = [
	Vector3(-6, 0, 2), Vector3(11, 0, -39), Vector3(-9, 1, -83),
	Vector3(40, 1.5, -69), Vector3(89, 2, -85), Vector3(17, 2.6, -118),
]
const CHECKPOINTS: Array[Array] = [
	[Vector3(0, 0, -47), 0.0], [Vector3(0, 1, -70), 0.0],
	[Vector3(28, 1.5, -80), -90.0], [Vector3(80, 2, -82), 0.0],
	[Vector3(80, 2.6, -116), 0.0], [Vector3(24, 2.6, -127), 90.0],
]
const ENEMIES: Array[Array] = [
	[Vector3(-8, 0, -34), Vector3(-11, 0, -45), false],
	[Vector3(13, 0, -30), Vector3(13, 0, -34), false],
	[Vector3(-12, 1, -72), Vector3(-12, 1, -79), false],
	[Vector3(34, 1.5, -87), Vector3(44, 1.5, -91), false],
	[Vector3(87, 2, -70), Vector3(89, 2, -80), false],
	[Vector3(90, 2.6, -129), Vector3(90, 2.6, -137), false],
	[Vector3(7, 2.6, -118), Vector3(12, 2.6, -115), false],
]
const HINTS: Array[Array] = [
	[Vector3(-4, 0, -0.5), Vector3(8, 4, 5), "Kristale vur. Basamaklar süre dolana kadar kalır."],
	[Vector3(5, 0, -0.8), Vector3(6, 4, 4), "Mantara bas, havada yönü bırak ve ışıklı yayı izle."],
	[Vector3(0, 0, -49), Vector3(7, 4, 3), "Sayı sıfırlanmadan aydınlık taşlardan karşıya geç."],
	[Vector3(80, 2, -89.6), Vector3(8, 4, 3), "Önce kristale vur, sonra mantara bas."],
	[OVERLOOK, Vector3(4, 3, 4), "Şelale seyirliği"],
]

const COIN_LINES: Array[Array] = [
	[Vector3(0, 0, 6), Vector3(0, 0, -11), 9],
	[Vector3(0, 0, -14), Vector3(0, 0, -26), 7],
	[Vector3(0, 0, -30), Vector3(10, 0, -39), 7],
	[Vector3(9, 0, -40), Vector3(0, 0, -51), 7],
	[Vector3(0, 1, -66), Vector3(0, 1, -76), 6],
	[Vector3(-8, 1, -83), Vector3(10, 1, -82), 9],
	[Vector3(25, 1.5, -80), Vector3(49, 1.5, -80), 10],
	[Vector3(55, 1.5, -80), Vector3(55, 1.5, -80), 1],
	[Vector3(61, 2, -80), Vector3(61, 2, -80), 1],
	[Vector3(66, 2, -80), Vector3(80, 2, -89), 9],
	[Vector3(80, 2.6, -113), Vector3(80, 2.6, -127), 7],
	[Vector3(76, 2.6, -127), Vector3(28, 2.6, -127), 17],
	[Vector3(18, 2.6, -127), Vector3(12, 2.6, -130), 4],
	[Vector3(16.5, 0, -49), Vector3(27, 0, -49), 5],
]

var light_only := false
var landmark_position := Vector3(0, 5.7, -28)
var camera_view := {"across": 76.0}
var resonators: Array[Node3D] = []
var caps: Array[Node3D] = []
var _water_paint: ShaderMaterial
var _water_phase := 0.0


static func main_path() -> Array[Array]:
	return [
		[SPAWN, "walk"], [Vector3(-5, 0, 2), "cage", 0],
		[Vector3(-4, 0, -1.4), "hit", 0], [Vector3(-5, 0.65, -6.5), "jump"],
		[Vector3(5, 0, -1.9), "walk"], [CAPS[0][0], "cap", 0],
		[CAPS[0][1], "land"], [Vector3(0, 0, -11), "walk"],
		[Vector3(0, 0, -29), "walk"], [Vector3(9, 0, -39), "cage", 1],
		[CHECKPOINTS[0][0], "walk"], [Vector3(0, 0, -49.8), "hit", 1],
		[Vector3(0, 0, -54.1), "walk"], [RESONATORS[1][2][0][0], "jump"],
		[RESONATORS[1][2][1][0], "jump"], [Vector3(0, 1, -66.4), "jump"],
		[CHECKPOINTS[1][0], "walk"], [Vector3(-9, 1, -81), "cage", 2],
		[Vector3(11.5, 1, -80), "walk"], [CAPS[1][0], "cap", 1], [CAPS[1][1], "land"],
		[CHECKPOINTS[2][0], "walk"], [Vector3(38, 1.5, -69), "cage", 3],
		[Vector3(47, 1.5, -80), "walk"], [Vector3(50, 1.5, -80), "walk"],
		[SHELVES[5][0], "jump"], [SHELVES[6][0], "jump"], [Vector3(66.4, 2, -80), "jump"],
		[CHECKPOINTS[3][0], "walk"], [Vector3(87, 2, -85), "cage", 4],
		[Vector3(80, 2, -88), "walk"], [Vector3(78, 2, -92.0), "hit", 2],
		[CAPS[3][0], "cap", 3], [CAPS[3][1], "land"], [RESONATORS[2][2][1][0], "jump"],
		[Vector3(80, 2.6, -113), "walk"], [CHECKPOINTS[4][0], "walk"],
		[Vector3(80, 2.6, -127), "walk"], [Vector3(52, 2.6, -127), "walk"], [CHECKPOINTS[5][0], "walk"],
		[Vector3(17, 2.6, -120), "cage", 5], [Vector3(14, 2.6, -129), "walk"], [GOAL, "walk"],
	]


func _ready() -> void:
	Game.kill_y = KILL_Y
	Game.friends_needed = FRIENDS_NEEDED
	Game.medal_times = MEDAL_TIMES.duplicate()
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	_build_environment()
	_build_sections()
	_build_mechanics()
	_build_things()
	_place_coins()
	Challenges.add_to(self, "cave")


func _process(delta: float) -> void:
	if not Motion.reduced() and Game.is_playing():
		_water_phase = fposmod(_water_phase + delta * 0.44, 1.0)
		_water_paint.set_shader_parameter("flow_phase", _water_phase)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.sky = Sky.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("26233e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d5e3ff")
	env.ambient_light_energy = 1.08
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("26233e")
	env.fog_density = 0.006
	env.fog_height = -6.0
	env.fog_height_density = 0.022
	world.environment = env
	add_child(world)
	# The same scene fill as the other levels. All local colour is baked into the meshes.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -23, 0)
	sun.light_color = Color("e0efff")
	sun.light_energy = 0.76
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.add_to_group("sun")
	add_child(sun)


func _build_sections() -> void:
	var shell := Parts.new(self, "Cavern")
	var kit := CavePilot.new()
	var ready_kit: bool = Parts.CaveStyle.V2["cave"] and not light_only and kit.load_kit()
	shell.cavern_shell(ready_kit)
	_water_paint = shell.waterfall()
	shell.cave_finish()

	var all_keep := _gather_gameplay_points()
	for i in SHELVES.size():
		var row: Array = SHELVES[i]
		var top: Vector3 = row[0]
		var size: Vector2 = row[1]
		var is_bridge: bool = row[3]
		var parts := Parts.new(self, "Shelf%d" % i)
		var extra := _shelf_extra(i, top, size, is_bridge, all_keep)
		parts.shelf(top, size, row[2], is_bridge, extra)
		if not is_bridge and not ready_kit:
			_decorate_shelf(parts, i, top, size)
		parts.cave_finish()
		if ready_kit:
			var looks := get_node("Shelf%d/Looks" % i) as MeshInstance3D
			looks.visibility_range_end = 54.0
	if not light_only:
		kit.build(self, ready_kit)
	else:
		kit.free()


func _gather_gameplay_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p: Vector3 in [SPAWN, GOAL, GATE, OVERLOOK, HIDDEN_ROOM]:
		pts.append(Vector2(p.x, p.z))
	for p: Vector3 in TREASURES:
		pts.append(Vector2(p.x, p.z))
	for p: Vector3 in CAGES:
		pts.append(Vector2(p.x, p.z))
	for row: Array in CHECKPOINTS:
		var p: Vector3 = row[0]
		pts.append(Vector2(p.x, p.z))
	for row: Array in ENEMIES:
		var a: Vector3 = row[0]
		var b: Vector3 = row[1]
		pts.append(Vector2(a.x, a.z))
		pts.append(Vector2(b.x, b.z))
	for row: Array in RESONATORS:
		var p: Vector3 = row[0]
		pts.append(Vector2(p.x, p.z))
	for row: Array in CAPS:
		var a: Vector3 = row[0]
		var b: Vector3 = row[1]
		pts.append(Vector2(a.x, a.z))
		pts.append(Vector2(b.x, b.z))
	for row: Array in COIN_LINES:
		var a: Vector3 = row[0]
		var b: Vector3 = row[1]
		pts.append(Vector2(a.x, a.z))
		pts.append(Vector2(b.x, b.z))
	for stop: Array in main_path():
		var p: Vector3 = stop[0]
		pts.append(Vector2(p.x, p.z))
	var ch_list := preload("res://scripts/things/challenge_list.gd").of("cave")
	for entry: Dictionary in ch_list:
		var post: Vector3 = entry["post"]
		var face: Vector3 = entry["face"]
		pts.append(Vector2(post.x, post.z))
		pts.append(Vector2(face.x, face.z))
		var marks: Array = entry["marks"]
		for m: Vector3 in marks:
			pts.append(Vector2(m.x, m.z))
	return pts


func _shelf_extra(index: int, top: Vector3, size: Vector2, is_bridge: bool, all_keep: PackedVector2Array) -> Dictionary:
	if is_bridge:
		return {"along_x": index != 1}
	var keep_inside := PackedVector2Array()
	var hx := size.x * 0.5 + 0.5
	var hz := size.y * 0.5 + 0.5
	for p in all_keep:
		if absf(p.x - top.x) <= hx and absf(p.y - top.z) <= hz:
			keep_inside.append(p)
	var cuts: Array = [3.2, 3.2, 3.2, 3.2]
	var straight_edges: Array = []
	var path := PackedVector2Array()
	var glow_hints := PackedVector2Array()
	match index:
		0:
			cuts = [2.8, 2.8, 2.8, 2.8]
			straight_edges = [0]
			path = PackedVector2Array([Vector2(0, 11.5), Vector2(-1.2, 6.0), Vector2(1.4, 0.5), Vector2(0.4, -6.5), Vector2(0, -13.0)])
			glow_hints = PackedVector2Array([Vector2(-8.8, -4.5), Vector2(9.0, 3.0), Vector2(-8.4, -9.8)])
		2:
			cuts = [3.4, 3.0, 2.2, 3.4]
			straight_edges = [0, 1, 2]
			path = PackedVector2Array([Vector2(0, -25), Vector2(1.5, -31), Vector2(4.0, -37), Vector2(1.8, -44), Vector2(0, -51.5), Vector2(0, -55)])
			glow_hints = PackedVector2Array([Vector2(-13.2, -28.5), Vector2(-13.4, -50.5), Vector2(13.2, -52.5), Vector2(7.5, -27.5)])
		3:
			cuts = [3.2, 3.2, 2.6, 3.2]
			straight_edges = [1, 2]
			path = PackedVector2Array([Vector2(0, -65), Vector2(-1.5, -72), Vector2(2.5, -79), Vector2(14, -80)])
			glow_hints = PackedVector2Array([Vector2(-13.2, -68.0), Vector2(-13.2, -89.0), Vector2(-5.5, -67.5), Vector2(13.4, -91.8)])
		4:
			cuts = [3.4, 3.4, 3.4, 3.4]
			straight_edges = [1, 3]
			path = PackedVector2Array([Vector2(24, -80), Vector2(28, -80), Vector2(35, -77.5), Vector2(43, -81), Vector2(51, -80)])
			glow_hints = PackedVector2Array([Vector2(24.2, -68.5), Vector2(47.5, -68.5), Vector2(24.5, -91.8), Vector2(48.0, -91.5)])
		7:
			cuts = [3.4, 3.4, 3.4, 3.4]
			straight_edges = [0, 3]
			path = PackedVector2Array([Vector2(65, -80), Vector2(73, -79.5), Vector2(80, -82), Vector2(80, -91), Vector2(80, -96)])
			glow_hints = PackedVector2Array([Vector2(68.5, -67.5), Vector2(68.6, -93.0), Vector2(91.8, -67.5), Vector2(91.8, -93.0)])
		8:
			cuts = [3.2, 3.2, 2.6, 3.2]
			straight_edges = [2, 3]
			path = PackedVector2Array([Vector2(80, -111), Vector2(80, -116), Vector2(78, -124), Vector2(71, -127.5), Vector2(64, -127)])
			glow_hints = PackedVector2Array([Vector2(67.5, -114.5), Vector2(92.5, -114.5), Vector2(67.5, -137.5), Vector2(82.5, -137.5)])
		10:
			cuts = [3.4, 3.4, 3.4, 3.4]
			straight_edges = [1]
			path = PackedVector2Array([Vector2(29, -127), Vector2(24, -127), Vector2(18, -128.5), Vector2(13, -129.5), Vector2(10, -131)])
			glow_hints = PackedVector2Array([Vector2(7.6, -132.6), Vector2(0.5, -115.5), Vector2(25.5, -115.5), Vector2(25.0, -138.0)])
		12:
			cuts = [1.8, 1.8, 1.8, 0.5]
			straight_edges = [3]
			path = PackedVector2Array([Vector2(20, -49), Vector2(24.5, -47), Vector2(28, -45), Vector2(31, -43)])
			glow_hints = PackedVector2Array([Vector2(28, -50), Vector2(34, -45), Vector2(28, -40)])
	return {
		"cuts": cuts,
		"keep_inside": keep_inside,
		"straight_edges": straight_edges,
		"path": path,
		"glow_hints": glow_hints,
		"no_moss": index == 12,
	}


func _decorate_shelf(parts: Parts, index: int, top: Vector3, size: Vector2) -> void:
	match index:
		0:
			# First glade: warm welcoming mushrooms and small violet/cyan crystals
			parts.mushroom_group(Vector3(-8.8, top.y, -4.5), 3.1, Parts.CYAN, 3)
			parts.mushroom_group(Vector3(9.0, top.y, 3.0), 2.9, Parts.AMBER, 2)
			parts.cluster(Vector3(-8.4, top.y, -9.8), 2.6, Parts.VIOLET)
			parts.cluster(Vector3(-9.5, top.y, 3.5), 1.9, Parts.CYAN)
		2:
			# Echo hall: tall dramatic crystal spires
			parts.cluster(Vector3(-13.2, top.y, -28.5), 5.2, Parts.VIOLET)
			parts.cluster(Vector3(-13.4, top.y, -50.5), 5.8, Parts.VIOLET)
			parts.cluster(Vector3(13.2, top.y, -52.5), 4.6, Parts.CYAN)
			parts.cluster(Vector3(7.5, top.y, -27.5), 4.2, Parts.VIOLET)
			parts.mushroom_group(Vector3(-6.5, top.y, -51.8), 2.7, Parts.VIOLET, 2)
			parts.mushroom_group(Vector3(12.6, top.y, -43.5), 2.5, Parts.CYAN, 2)
		3:
			# Mushroom garden & waterfall overlook
			parts.mushroom_group(Vector3(-13.2, top.y, -68.0), 3.8, Parts.CYAN, 3)
			parts.mushroom_group(Vector3(-13.2, top.y, -89.0), 3.5, Parts.AMBER, 3)
			parts.mushroom_group(Vector3(-5.5, top.y, -67.5), 3.1, Parts.VIOLET, 2)
			parts.mushroom_group(Vector3(13.0, top.y, -68.5), 3.3, Parts.AMBER, 2)
			parts.cluster(Vector3(-13.5, top.y, -83.5), 3.0, Parts.VIOLET)
			parts.cluster(OVERLOOK + Vector3(2.4, 0.0, -0.8), 1.5, Parts.CYAN)
		4:
			# Cavern crossing
			parts.mushroom_group(Vector3(24.2, top.y, -68.5), 3.4, Parts.VIOLET, 2)
			parts.mushroom_group(Vector3(47.5, top.y, -68.5), 3.2, Parts.CYAN, 2)
			parts.cluster(Vector3(24.5, top.y, -91.8), 3.6, Parts.VIOLET)
			parts.cluster(Vector3(48.0, top.y, -91.5), 3.0, Parts.AMBER)
		7:
			# Chasm with columns
			parts.cluster(Vector3(68.5, top.y, -67.5), 4.4, Parts.VIOLET)
			parts.cluster(Vector3(68.6, top.y, -93.0), 3.8, Parts.CYAN)
			parts.mushroom_group(Vector3(91.8, top.y, -67.5), 3.3, Parts.AMBER, 3)
			parts.cluster(Vector3(91.8, top.y, -93.0), 3.6, Parts.VIOLET)
		8:
			# Crystal terrace
			parts.cluster(Vector3(67.5, top.y, -114.5), 4.4, Parts.AMBER)
			parts.cluster(Vector3(92.5, top.y, -114.5), 5.0, Parts.VIOLET)
			parts.mushroom_group(Vector3(67.5, top.y, -137.5), 3.2, Parts.CYAN, 2)
			parts.cluster(Vector3(82.5, top.y, -137.5), 4.2, Parts.VIOLET)
		10:
			# Crystal ring gate behind the goal
			parts.crystal_ring_gate(GOAL + Vector3(-2.4, 0.0, -1.6), deg_to_rad(65.0))
			parts.cluster(Vector3(0.5, top.y, -115.5), 4.2, Parts.VIOLET)
			parts.mushroom_group(Vector3(25.5, top.y, -115.5), 3.1, Parts.AMBER, 2)
			parts.mushroom_group(Vector3(25.0, top.y, -138.0), 3.3, Parts.CYAN, 3)
			parts.cluster(Vector3(0.5, top.y, -139.0), 3.6, Parts.CYAN)
		12:
			# Glittering geode room
			parts.geode_lining(HIDDEN_ROOM, size)
			parts.mushroom_group(HIDDEN_ROOM + Vector3(4.5, 0.0, -3.5), 2.3, Parts.CYAN, 2)


func _build_mechanics() -> void:
	for i in RESONATORS.size():
		var row: Array = RESONATORS[i]
		var crystal := Resonator.new()
		crystal.duration = row[1]
		crystal.steps.assign(row[2])
		_put(crystal, "Resonator%d" % i, row[0])
		resonators.append(crystal)
	for i in CAPS.size():
		var row: Array = CAPS[i]
		var cap := Cap.new()
		cap.landing = row[1]
		if row[2] >= 0:
			cap.resonator = resonators[row[2]]
		_put(cap, "CaveCap%d" % i, row[0])
		caps.append(cap)


func _build_things() -> void:
	for i in CAGES.size():
		var cage := Cage.new()
		cage.friend_index = i
		_put(cage, "Cage%d" % (i + 1), CAGES[i])
	for i in CHECKPOINTS.size():
		var flag := Checkpoint.new()
		flag.order = i
		var turn: float = CHECKPOINTS[i][1]
		if turn != 0.0:
			var forward := Vector3.RIGHT if turn < 0.0 else Vector3.LEFT
			flag.basis = Basis(forward.cross(Vector3.UP), Vector3.UP, -forward)
		_put(flag, "Checkpoint%d" % i, CHECKPOINTS[i][0])
	for i in ENEMIES.size():
		var enemy := Enemy.new()
		enemy.setup(ENEMIES[i][0], ENEMIES[i][1], ENEMIES[i][2])
		enemy.name = "Enemy%d" % i
		add_child(enemy)
	for i in TREASURES.size():
		var acorn := Treasure.new()
		acorn.index = i
		_put(acorn, "Treasure%d" % i, TREASURES[i])
	for i in HINTS.size():
		var hint := Hint.new()
		hint.size = HINTS[i][1]
		hint.text = HINTS[i][2]
		_put(hint, "Hint%d" % i, HINTS[i][0])
	_put(Gate.new(), "Gate", GATE)
	_put(Goal.new(), "Goal", GOAL)
	for child in get_children():
		if String(child.name).begins_with("Shelf") or child.name == &"Cavern" or child is CavePilot:
			continue
		for piece: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
			var distance := 55.0 if child.name in [&"Goal", &"Gate"] else 36.0
			if piece.visibility_range_end == 0.0 or piece.visibility_range_end > distance:
				piece.visibility_range_end = distance
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place_coins() -> void:
	var positions := PackedVector3Array()
	for line in COIN_LINES:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var count: int = line[2]
		for i in count:
			positions.append(a.lerp(b, float(i) / maxi(1, count - 1)) + Vector3.UP * 0.72)
	# Only permanent ground and flight arcs hold coins, so Brave mode never depends on waiting.
	for cap in [caps[0], caps[1]]:
		for i in range(1, 4):
			positions.append(cap.arc_point(i * 0.22) + Vector3.UP * 0.5)
	var field := CoinField.new()
	_put(field, "Coins", Vector3.ZERO)
	field.place(positions)
	field.set_instance_shader_parameter("coin_brightness", 0.88)


func _put(node: Node3D, node_name: String, at: Vector3) -> void:
	node.name = node_name
	node.position = at
	add_child(node)
