extends Node3D
## Each channel starts at the low bank. The first hot spring is on dry land,
## the others travel with their decks and wake up at the far mooring.

const Parts := preload("res://scripts/levels/parts_palm.gd")
const Motion := preload("res://scripts/motion.gd")
const Fx := preload("res://scripts/fx.gd")
const Land := preload("res://scripts/levels/palm_land.gd")
const Raft := preload("res://scripts/things/palm_raft.gd")
const Vent := preload("res://scripts/things/palm_vent.gd")
const Cage := preload("res://scripts/things/cage.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Checkpoint := preload("res://scripts/things/checkpoint.gd")
const CoinField := preload("res://scripts/things/coin_field.gd")
const Gate := preload("res://scripts/things/gate.gd")
const Goal := preload("res://scripts/things/palm_goal.gd")
const Treasure := preload("res://scripts/things/treasure.gd")
const Hint := preload("res://scripts/things/hint.gd")
const Challenges := preload("res://scripts/things/challenges.gd")

const SPAWN := Vector3(0, 0, 10)
const KILL_Y := -8.0
const SEA_Y := -1.374  ## sea sheet height in palm_land.gd horizon_mesh()
const FRIENDS_NEEDED := 4
const MEDAL_TIMES: Array[float] = [175.0, 275.0, 385.0]
const GOAL := Vector3(0, 24, -483)
const GATE := Vector3(0, 24, -464)
const SPRING := Vector3(0, 0, -72)
const TREASURES: Array[Vector3] = [Vector3(19, 0, 3), Vector3(19, 4, -93), Vector3(-18, 24, -486)]
const CHANNELS: Array[Array] = [
	[Vector3(0, 1.2, -17.75), Vector3(0, 1.2, -51.75)],
	[Vector3(-16, 4, -109.75), Vector3(-16, 4, -143.75)],
	[Vector3(16, 8, -183.75), Vector3(16, 8, -217.75)],
	[Vector3(-16, 12, -257.75), Vector3(-16, 12, -291.75)],
	[Vector3(16, 16, -331.75), Vector3(16, 16, -365.75)],
	[Vector3(0, 20, -405.875), Vector3(0, 20, -439.875)],
]
# Fixed landing points on the high banks.
const LANDINGS: Array[Vector3] = [
	SPRING + Vector3.FORWARD * 8.5,
	Vector3(-16, 8, -154.5), Vector3(16, 12, -228.5),
	Vector3(-16, 16, -302.5), Vector3(16, 20, -376.5),
	Vector3(0, 24, -450.5),
]
const BANKS: Array[Vector3] = [
	Vector3(0, 0, -64), Vector3(0, 4, -93), Vector3(0, 8, -166),
	Vector3(0, 12, -240), Vector3(0, 16, -314), Vector3(0, 20, -388),
	Vector3(0, 24, -470),
]
const CAGES: Array[Vector3] = [
	Vector3(-6, 0, 3), Vector3(7, 0, -64), Vector3(-8, 4, -97),
	Vector3(7, 8, -166), Vector3(-6, 12, -240), Vector3(7, 16, -314),
]
const CHECKPOINTS: Array[Array] = [
	[Vector3(0, 0, -57), 0.0], [Vector3(0, 4, -82), 0.0],
	[Vector3(-16, 8, -154), 0.0], [Vector3(16, 12, -228), 0.0],
	[Vector3(-16, 16, -302), 0.0], [Vector3(16, 20, -376), 0.0],
	[Vector3(0, 24, -451), 0.0],
]
const ENEMIES: Array[Array] = [
	[Vector3(-10, 0, -68), Vector3(-6, 0, -68), false],
	[Vector3(3, 4, -88), Vector3(3, 4, -94), false],
	[Vector3(-11, 8, -172), Vector3(-11, 8, -179), false],
	[Vector3(12, 12, -243), Vector3(14, 12, -247), false],
	[Vector3(-12, 16, -320), Vector3(-15, 16, -321), false],
	[Vector3(-7, 20, -389), Vector3(-10, 20, -390), false],
	[Vector3(-10, 24, -458), Vector3(-7, 24, -458), false],
]
const HINTS: Array[Array] = [
	[Vector3(0, 1.2, -12), Vector3(9, 4, 6), "Salın üstüne çık, hemen yola çıkar."],
	[Vector3(0, 0, -68), Vector3(8, 4, 4), "Buhar ağzında bekle. Üç ışık yanınca yükseleceksin."],
	[Vector3(-16, 4, -103.75), Vector3(10, 4, 6), "Salın ortasında bekle. Karşı kıyıda buhar seni uçurur."],
]

var landmark_position := Vector3(0, 16, -129)
var camera_view := {"across": 72.0}
var rafts: Array[AnimatableBody3D] = []
var vents: Array[Area3D] = []
var _water_paint: ShaderMaterial
var _water_phase := 0.0
var _smoke_time := 0.0


static func main_path() -> Array[Array]:
	var path: Array[Array] = [
		[SPAWN, "walk"], [Vector3(-5, 0, 3), "cage", 0],
		[Vector3(0, 0, -4), "walk"], [Vector3(0, 1.2, -11), "walk"],
	]
	for i in CHANNELS.size():
		var start: Vector3 = CHANNELS[i][0]
		var end: Vector3 = CHANNELS[i][1]
		path.append([start + Vector3.BACK * 2.7, "walk"])
		path.append([start, "board", i])
		path.append([end, "ride", i])
		if i == 0:
			path.append([CHECKPOINTS[0][0], "walk"])
			path.append([Vector3(6, 0, -64), "cage", 1])
			path.append([Vector3(0, 0, -69), "walk"])
			path.append([SPRING, "vent", 0])
		else:
			path.append([end, "vent", i])
		path.append([CHECKPOINTS[i + 1][0], "land"])
		if i < 4:
			var cage: Vector3 = CAGES[i + 2]
			path.append([cage + Vector3.RIGHT * (-signf(cage.x)), "cage", i + 2])
	path.append([Vector3(0, 24, -460), "walk"])
	path.append([GOAL, "walk"])
	return path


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
	_build_horizon()
	Challenges.add_to(self, "palm")
	Fx.water_y = SEA_Y
	Fx.surface = _sea_surface


func _exit_tree() -> void:
	Fx.water_y = -INF
	Fx.surface = Callable()


## The sea sheet is raised near the islands (palm_land.gd water_sheet).
static func _sea_surface(at: Vector3) -> Vector3:
	var far := smoothstep(0.0, 55.0, maxf(absf(at.x) - 32.0, absf(at.z + 28.0) - 52.0))
	at.y = lerpf(-1.1, SEA_Y, far) + Land._water_wave(at.x, at.z)
	return at


func _build_horizon() -> void:
	var horizon := MeshInstance3D.new()
	horizon.name = "Horizon"
	horizon.mesh = Parts.horizon_mesh()
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horizon)


func _process(delta: float) -> void:
	if Game.is_playing() and not Motion.reduced():
		_water_phase = fposmod(_water_phase + delta * 0.38, 1.0)
		_water_paint.set_shader_parameter("flow_phase", _water_phase)
		if int(Game.setting("quality")) > 0:
			_smoke_time += delta
			for plume: Node3D in get_tree().get_nodes_in_group("palm_smoke"):
				plume.position.x = 0.7 * sin(_smoke_time * 0.5)
				plume.position.y = 0.42 * sin(_smoke_time * 0.67)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.sky = Sky.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ffceac")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3d5")
	env.ambient_light_energy = 0.84
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.environment = env
	add_child(world)
	# The same scene fill as the other levels. All local colour is baked into the meshes.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -23, 0)
	sun.light_color = Color("fff1d2")
	sun.light_energy = 0.47
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.add_to_group("sun")
	add_child(sun)


func _build_sections() -> void:
	var shore := Parts.new(self, "Beach")
	shore.beach()
	shore.finish()
	shore._root.get_node("Looks").visibility_range_end = 125.0
	for i in BANKS.size():
		var center: Vector3 = BANKS[i]
		var parts := Parts.new(self, "Bank%d" % i)
		var depth := 36.0
		if i == 0:
			depth = 20.0
		elif i == 1:
			depth = 34.0
		elif i == 6:
			depth = 52.0
		parts.bank(center, depth, i)
		if i == 0:
			parts.gangway(CHANNELS[0][1])
		if i == 1 or i == 2:
			_water_paint = parts.finish_cascades(_water_paint)
		parts.finish()
		parts._root.get_node("Looks").visibility_range_end = 125.0
	for i in CHANNELS.size():
		var channel := Parts.new(self, "Current%d" % i)
		channel.current(CHANNELS[i][0], CHANNELS[i][1])
		if i == 0:
			channel.cascade(Vector3(-11, 6, -38))
			channel.cascade(Vector3(11, 6, -38))
			_water_paint = channel.finish_cascades(_water_paint)
		if i == 1:
			channel.volcano(Vector3(0, 3, -129))
		channel.finish()
		channel._root.get_node("Looks").visibility_range_end = 125.0


func _build_mechanics() -> void:
	var spring := Vent.new()
	spring.landing = LANDINGS[0]
	_put(spring, "Spring", SPRING)
	vents.append(spring)
	for i in CHANNELS.size():
		var raft := Raft.new()
		raft.setup(CHANNELS[i][0], CHANNELS[i][1], 8.0)
		_put(raft, "Raft%d" % i, raft.position)
		rafts.append(raft)
		if i > 0:
			var vent := Vent.new()
			vent.raft = raft
			vent.landing = LANDINGS[i]
			raft.vent = vent
			raft.add_child(vent)
			vents.append(vent)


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
		if child.name == &"Beach" or String(child.name).begins_with("Bank") or String(child.name).begins_with("Current"):
			continue
		for piece: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
			var distance := 55.0 if child.name in [&"Goal", &"Gate"] else 30.0
			if child is Raft and piece.name == &"Deck":
				distance = 50.0
			if piece.visibility_range_end == 0.0 or piece.visibility_range_end > distance:
				piece.visibility_range_end = distance
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place_coins() -> void:
	var positions := PackedVector3Array()
	var path := main_path()
	for i in range(1, path.size()):
		var from: Vector3 = path[i - 1][0]
		var to: Vector3 = path[i][0]
		if path[i][1] not in ["walk", "cage"] or from.y != to.y:
			continue
		var count := floori(from.distance_to(to) / 3.0)
		for j in range(1, count):
			positions.append(from.lerp(to, float(j) / count) + Vector3.UP * 0.72)
	var field := CoinField.new()
	_put(field, "Coins", Vector3.ZERO)
	field.place(positions)


func _put(node: Node3D, node_name: String, at: Vector3) -> void:
	node.name = node_name
	node.position = at
	add_child(node)
