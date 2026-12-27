extends Node3D
## Kristal Mağara: safe practice, an echo crossing, a mushroom crossing, then both at the chasm.
## The overlook and the geode room branch off the main route.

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
	env.background_color = Color("4b496f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d1d7ff")
	env.ambient_light_energy = 0.84
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.environment = env
	add_child(world)
	# The same scene fill as the other levels. All local colour is baked into the meshes.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -23, 0)
	sun.light_color = Color("dbebff")
	sun.light_energy = 0.47
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.add_to_group("sun")
	add_child(sun)


func _build_sections() -> void:
	var shell := Parts.new(self, "Cavern")
	shell.cavern_shell()
	_water_paint = shell.waterfall()
	shell.cluster(landmark_position + Vector3.DOWN * 10.0 + Vector3.LEFT * 12, 12.0, Parts.CYAN)
	shell.cluster(Vector3(21, 0, -40.5), 5.8, Parts.VIOLET)
	shell.cluster(Vector3(23, 0, -41.6), 4.2, Parts.CYAN)
	shell.cave_finish()
	for i in SHELVES.size():
		var row: Array = SHELVES[i]
		var top: Vector3 = row[0]
		var size: Vector2 = row[1]
		var parts := Parts.new(self, "Shelf%d" % i)
		parts.shelf(top, size, row[2], row[3])
		if not row[3] and i != 12:
			for side: float in [-1.0, 1.0]:
				var edge := side * (size.x * 0.5 - 2.1)
				var color: Color = [Parts.CYAN, Parts.VIOLET, Parts.AMBER][posmod(i + int(side), 3)]
				parts.mushroom(top + Vector3(edge, 0, size.y * 0.30), 3.5 + (i % 3) * 0.55, color)
				parts.mushroom(top + Vector3(edge * 0.91, 0, -size.y * 0.28), 2.65, color)
				parts.cluster(top + Vector3(edge * 0.89, 0, -size.y * 0.39), 2.24, color)
		if i == 3:
			parts.cluster(OVERLOOK + Vector3(2.2, 0, 0), 1.1, Parts.CYAN)
		if i == 12:
			parts.cluster(HIDDEN_ROOM + Vector3(-5, 0, 2.5), 4.2, Parts.VIOLET)
			parts.cluster(HIDDEN_ROOM + Vector3(5.4, 0, -3.8), 3.2, Parts.AMBER)
			parts.mushroom(HIDDEN_ROOM + Vector3(5.0, 0, 4.8), 3.3, Parts.CYAN)
		parts.cave_finish()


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
		if String(child.name).begins_with("Shelf") or child.name == &"Cavern":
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


func _put(node: Node3D, node_name: String, at: Vector3) -> void:
	node.name = node_name
	node.position = at
	add_child(node)
