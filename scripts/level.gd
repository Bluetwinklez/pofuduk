extends Node3D
## "Çayır Adaları": floating meadows on the way to the great tree. Forward is -Z, the way swings to
## the left up the cliff beside the waterfall, then right (+X) over the rock arch, then on to the tree.
## All key positions are in the data block below; every y is the height of the ground there.
##
## One idea per section: start = run and jump, broken bridge = a gap; mill = beetles and the spring;
## gorge = ride; cliff = climb; high meadow = beetles among ruins; rock arch = balance; thorn garden =
## weave; zigzag platforms = the ride again, twice and sideways; old gate = rest; tower = wall jumps;
## great tree = the climb round the trunk.
## Off the way: the hollow under the bridge, the pillars from the mill rock to the waterfall (short
## cut with dives), the cave behind the waterfall, the dive island, the tower.

const Parts := preload("res://scripts/levels/parts_meadow.gd")
const CoinFieldScript := preload("res://scripts/things/coin_field.gd")
const CageScript := preload("res://scripts/things/cage.gd")
const CrateScript := preload("res://scripts/things/crate.gd")
const EnemyScript := preload("res://scripts/things/enemy.gd")
const Stream := preload("res://scripts/levels/meadow_stream.gd")
const MovingPlatformScript := preload("res://scripts/things/meadow_raft.gd")
const SpringScript := preload("res://scripts/things/spring.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")
const GateScript := preload("res://scripts/things/gate.gd")
const ChallengesScript := preload("res://scripts/things/challenges.gd")
const ChallengeList := preload("res://scripts/things/challenge_list.gd")
const GoalScript := preload("res://scripts/things/goal.gd")
const TreasureScript := preload("res://scripts/things/treasure.gd")
const HazardScript := preload("res://scripts/things/hazard.gd")
const HintScript := preload("res://scripts/things/hint.gd")

# --- Layout data --------------------------------------------------------------------------------

const KILL_Y := -12.0
## Enemies and crates farther away than this are not drawn.
const SMALL_THINGS_RANGE := 50.0
const FRIENDS_NEEDED := 3
## Gold, silver, bronze in seconds. The test bot (tests/b_run.gd) needs 65 s without a mistake.
const MEDAL_TIMES: Array[float] = [95.0, 170.0, 290.0]

const SPAWN := Vector3(0, 0, 10)

## Land: height, ovals [centre x, centre z, x radius, z radius], kind, depth (see parts_meadow.gd).
const ISLANDS := {
	"start": [0.0, [[0, 3, 12, 12], [-10, -2, 7, 7], [9, -1, 8, 9]], "root"],
	"terrace": [1.2, [[0, -15.5, 9.5, 7.5], [7, -19, 5, 4.5]], "root"],
	"hollow": [-3.4, [[-5, -29, 5, 4.5], [-4, -35, 3.5, 4]], "root"],
	"mill": [2.4, [[0, -45, 11, 10], [-10, -50, 8, 9], [9, -52, 8, 8], [1, -57, 8, 6]], "root"],
	"loft": [6.0, [[8.5, -54, 4, 4]], "wall", 3.6],
	"pillar_a": [5.4, [[19.5, -63.6, 2, 2]], "root"],
	"pillar_b": [4.6, [[13.15, -73.75, 2, 2]], "root"],
	"foot": [2.4, [[0, -87, 8.5, 8], [9, -90, 7, 6], [9.5, -97, 4, 5]], "root"],
	"shelf_a": [3.9, [[-3.5, -93, 2.8, 2.4]], "wall", 1.5],
	"shelf_b": [5.4, [[-8.6, -94.2, 2.4, 2.4]], "root"],
	"shelf_c": [6.9, [[-13, -97.8, 2.5, 2.4]], "root"],
	"side": [2.4, [[-22.25, -83.4, 5.8, 5.5]], "root"],
	"high": [8.4, [[0, -109, 12, 14], [10, -104, 11, 9.5], [-11, -108, 7.5, 8.5], [8, -116, 8, 7]], "slab", 2.2],
	"massif": [6.2, [[0, -108, 9, 13], [-11, -108, 7, 8], [16.5, -103, 4.3, 6.5], [8, -112, 11, 9.5]], "base", 5.8],
	"thorn": [10.0, [[37, -113, 11.5, 8], [44, -119, 7, 7], [33, -119.5, 6, 5.5]], "root"],
	"stone": [11.2, [[50.1, -137.9, 2.4, 2.4]], "root"],
	"gate": [12.6, [[37, -153, 11, 10], [45, -155, 6, 6], [29.5, -156, 6, 6]], "root"],
	"tree": [13.4, [[37, -182, 12.5, 13], [36, -173, 7, 6], [46, -178, 7, 8]], "root"],
	"tower": [13.4, [[14.6, -182, 6.6, 6]], "root"],
	"crown": [28.6, [[37, -182, 6, 6]], "slab", 0.8],
}
## One merged mesh each: what stands on them belongs to the same mesh.
const SECTIONS := {
	"Start": ["start", "terrace"], "Mill": ["hollow", "mill", "loft", "pillar_a", "pillar_b"],
	"Cliff": ["foot", "shelf_a", "shelf_b", "shelf_c", "side"], "High": ["high", "massif"],
	"Thorn": ["thorn", "stone"], "Gate": ["gate"], "Tree": ["tree", "tower", "crown"],
}
## Sections whose shadow stand-ins are one mesh: they are near the player at the same time.
const SHADOW_GROUPS: Array[Array] = [["IslandStart", "IslandMill"], ["IslandGate", "IslandTree"]]
## Wooden bridges: ends, width, rise in the middle. The first two are the halves of a broken one.
const BRIDGES: Array[Array] = [
	[Vector3(0, 1.2, -22.6), Vector3(0, 2.0, -27.0), 3.0, 0.25],
	[Vector3(0, 2.0, -29.2), Vector3(0, 2.4, -35.6), 3.0, 0.25],
	[Vector3(37, 12.6, -162.7), Vector3(37, 13.4, -167.4), 3.4, 0.35],
]
## Natural rock bridge from the high meadow to the thorn garden: ends, width, rise.
const ROCK_ARCH := [Vector3(14.2, 8.4, -113), Vector3(27, 10, -113), 2.2, 1.0]
## Moving platforms: end A, end B, seconds for one way.
const MOVERS: Array[Array] = [
	[Vector3(0, 2.4, -66.3), Vector3(0, 2.4, -76.2), 2.8],
	[Vector3(41, 10.2, -128.8), Vector3(49.1, 10.8, -132.5), 2.4],
	[Vector3(44.8, 11.4, -139.6), Vector3(36, 12.4, -140.2), 2.8],
]
## Round steps that climb around the great tree, over its western side to the back.
const SPIRAL := {"steps": 8, "radius": 9.5, "first_angle": -20.0, "angle_step": -36.8, "rise": 1.7, "size": 1.8, "first_size": 2.2, "first_turn": 3.5}
const TRUNK_RADIUS := 3.5

const COTTAGE := [Vector3(-10.5, 0, 2.5), 55.0]
const WELL := [Vector3(-5.6, 0, -3.6), 20.0]
const WINDMILL := [Vector3(-11, 2.4, -50.5), 40.0, 1.35]
## Ruined gateways to walk through: position, yaw. Broken columns: position, size.
const GATEWAYS: Array[Array] = [[Vector3(0, 2.4, -61.2), 0.0], [Vector3(12.4, 8.4, -113), 90.0]]
const PILLARS: Array[Array] = [
	[Vector3(4.5, 8.4, -118.5), 1.2], [Vector3(-1.5, 8.4, -119), 0.8], [Vector3(-6, 8.4, -115.5), 1.1],
	[Vector3(32.6, 12.6, -147.5), 1.2], [Vector3(41, 12.6, -147.5), 1.0], [Vector3(20, 13.4, -179), 0.8],
	[Vector3(-26.25, 2.4, -81.8), 0.9],
]
## Ponds: centre, x radius, z radius. The high one feeds the waterfall in front of the cave.
const PONDS: Array[Array] = [
	[Vector3(9.5, 0, 0.5), 4.2, 3.2], [Vector3(9, 8.4, -99.2), 3.4, 3.6], [Vector3(9, 2.4, -91.9), 3.8, 2.4],
]
const FALL := {"top": Vector3(9, 8.42, -94.15), "bottom": 2.4, "width": 3.6}

## Caged friends: position, yaw in degrees, move needed ("" = on or next to the main path).
const CAGES: Array[Array] = [
	[Vector3(0, 1.2, -16), 0.0, ""],
	[Vector3(7.0, 6.0, -54.5), 90.0, "spring"],
	[Vector3(-24.25, 2.4, -84.4), -90.0, "dive"],
	[Vector3(46.5, 10, -118.5), 0.0, ""],
	[Vector3(10, 19.4, -182), 90.0, "wall jump"],
]
## Checkpoints: position, yaw of the way forward (0 = -Z, -90 = +X).
const CHECKPOINTS: Array[Array] = [
	[Vector3(0, 2.4, -39), 0.0],
	[Vector3(0, 2.4, -83), 0.0],
	[Vector3(-7, 8.4, -106.5), -90.0],
	[Vector3(41, 10, -121.5), 0.0],
	[Vector3(36.5, 12.6, -146), 0.0],
	[Vector3(37, 13.4, -170.6), 0.0],
]
const GATE := Vector3(37, 12.6, -157)
const GOAL := Vector3(37, 28.6, -182)

## Hidden treasures (ground below them): in the cave behind the waterfall; in the hollow under the
## broken bridge, below the overhang of the mill island; on the tower's right wall (wall jumps,
## then a jump across).
const TREASURES: Array[Vector3] = [Vector3(9.5, 2.4, -99.2), Vector3(-4, -3.4, -36.4), Vector3(17.6, 20.9, -182)]

const SPRINGS: Array[Vector3] = [Vector3(2.7, 2.4, -54), Vector3(-5.8, -3.4, -26.0)]
## The second spring has to throw out of the hollow.
const SPRING_SPEEDS: Array[float] = [17.0, 21.5]
const CRATES: Array[Vector3] = [
	Vector3(7.5, 0, -6.5), Vector3(-15, 2.4, -46), Vector3(-13.9, 2.4, -44.8), Vector3(-12, 8.4, -111),
	Vector3(31, 10, -121.5), Vector3(45.5, 12.6, -153), Vector3(46, 13.4, -171.6),
]
## Enemies: one end of the walk, other end, spiky.
const ENEMIES: Array[Array] = [
	[Vector3(-5, 2.4, -44.5), Vector3(4.5, 2.4, -44.5), false],
	[Vector3(-5, 2.4, -57.5), Vector3(-1.5, 2.4, -52.5), false],
	[Vector3(-1, 8.4, -104), Vector3(4.5, 8.4, -105), false],
	[Vector3(1, 8.4, -114.8), Vector3(8, 8.4, -115.2), false],
	[Vector3(37.5, 10, -110.4), Vector3(43.5, 10, -110.4), true],
	[Vector3(28.5, 13.4, -178), Vector3(28.5, 13.4, -187), false],
	[Vector3(46.5, 13.4, -184), Vector3(46.5, 13.4, -175), true],
]
## Thorns: position, half size.
const THORNS: Array[Array] = [
	[Vector3(32.3, 10, -109.6), Vector2(1.6, 1.5)], [Vector3(32.3, 10, -116.6), Vector2(1.6, 1.5)],
	[Vector3(36.4, 10, -118.8), Vector2(1.4, 1.2)],
]
## Hints: position, zone size, text. Button names match the touch buttons.
const HINTS: Array[Array] = [
	[Vector3(0, 0, 10), Vector3(6, 4, 4), "Sol çubukla yürü! Büyük ağaca ulaş."],
	[Vector3(0, 0, -4), Vector3(12, 4, 2.5), "Zıpla! Basılı tut, daha yükseğe çık."],
	[Vector3(0, 1.2, -12), Vector3(12, 4, 2.5), "Kafese vur!"],
	[Vector3(0, 2.4, -41.2), Vector3(14, 4, 2), "Yuvarlan ya da üstüne zıpla!"],
	[Vector3(-6.3, 2.4, -86.5), Vector3(2.5, 4, 4), "Zıpla, havada Vur: ileri atıl!"],
	[Vector3(9, 2.4, -88), Vector3(6, 4, 3), "Şelalenin arkasından bir ışık sızıyor..."],
	[Vector3(-10, 8.4, -110.5), Vector3(5, 4, 3), "Havada Yuvarlan: yere çakıl!"],
	[Vector3(15, 13.4, -177.5), Vector3(5, 4, 3), "Duvara zıpla, tekrar Zıpla!"],
]
const TREES: Array[Array] = [
	[Vector3(-8, 0, 10), 1.2], [Vector3(13.5, 0, -5), 1.1], [Vector3(-14, 0, -4.5), 1.0], [Vector3(10, 0, 7.5), 0.9],
	[Vector3(-6.5, 1.2, -18), 1.0], [Vector3(-7, 1.2, -13), 0.8],
	[Vector3(-7.5, 2.4, -39.5), 1.2], [Vector3(-14, 2.4, -56), 0.9], [Vector3(13.5, 2.4, -48), 1.1],
	[Vector3(12.6, 2.4, -87), 0.9], [Vector3(-22.75, 2.4, -80.4), 0.9],
	[Vector3(-14.5, 8.4, -106), 1.0], [Vector3(17, 8.4, -106.5), 1.2], [Vector3(-3.5, 8.4, -119.5), 1.0],
	[Vector3(30, 10, -120), 0.9], [Vector3(48, 10, -122), 1.0],
	[Vector3(28.5, 12.6, -152), 1.1], [Vector3(47, 12.6, -157.5), 1.0],
	[Vector3(48.5, 13.4, -187), 0.9],
]
## Boulders: foot, radius, height. The one in the thorn garden hides coins.
const BOULDERS: Array[Array] = [
	[Vector3(45.6, 10, -112.6), 1.8, 2.6], [Vector3(30.8, 12.6, -157), 1.6, 2.2], [Vector3(43.2, 12.6, -157), 1.6, 2.2],
	[Vector3(6.5, 0, 10.5), 1.3, 1.5], [Vector3(-5.6, 2.4, -92.5), 1.0, 1.5], [Vector3(15, 2.4, -91), 1.1, 1.6],
]

static var ISLAND_TOP := _tops()  ## centre of the first oval of each land


static func _tops() -> Dictionary:
	var tops := {}
	for key: String in ISLANDS:
		var one: Array = ISLANDS[key][1][0]
		tops[key] = Vector3(one[0], ISLANDS[key][0], one[1])
	return tops


## The way through the level, for tests/b_level.gd: [point on the ground, how to get there].
## "walk" covers running and plain jumps; "ride" is a moving platform trip (platform index, end).
static func main_path() -> Array[Array]:
	var path: Array[Array] = [
		[SPAWN, "walk"], [Vector3(0, 0, -5), "walk"], [Vector3(0, 1.2, -11), "walk"],
		[Vector3(2.8, 1.2, -16), "walk"], [Vector3(0, 1.2, -21.5), "walk"],
		[Vector3(0, 2.0, -26.8), "walk"], [Vector3(0, 2.0, -29.6), "walk"], [Vector3(0, 2.4, -38), "walk"],
		[Vector3(-0.5, 2.4, -52), "walk"], [Vector3(0, 2.4, -61.6), "walk"],
		[MOVERS[0][0], "walk", 0, 0], [MOVERS[0][1], "ride", 0, 1], [Vector3(0, 2.4, -81), "walk", 0, 1],
		[Vector3(-1.5, 2.4, -88.5), "walk"], [Vector3(-3.7, 3.9, -92.8), "walk"], [Vector3(-8.6, 5.4, -94.2), "walk"],
		[Vector3(-13, 6.9, -97.8), "walk"], [Vector3(-11.5, 8.4, -104), "walk"], [Vector3(-7, 8.4, -106.5), "walk"],
		[Vector3(3, 8.4, -110.5), "walk"], [Vector3(10, 8.4, -113), "walk"], [Vector3(13.6, 8.4, -113), "walk"],
		[Vector3(28, 10, -113), "walk"], [Vector3(36, 10, -113), "walk"], [Vector3(41, 10, -119.5), "walk"],
		[Vector3(41, 10, -124.2), "walk"],
		[MOVERS[1][0], "walk", 1, 0], [MOVERS[1][1], "ride", 1, 1], [ISLAND_TOP.stone, "walk", 1, 1],
		[MOVERS[2][0], "walk", 2, 0], [MOVERS[2][1], "ride", 2, 1], [Vector3(36.5, 12.6, -146), "walk", 2, 1],
		[Vector3(37, 12.6, -155), "walk"], [Vector3(37, 12.6, -161), "walk"], [Vector3(37, 13.4, -170.6), "walk"],
	]
	for i in int(SPIRAL.steps):
		path.append([spiral_step(i), "walk"])
	path.append([GOAL + (spiral_step(SPIRAL.steps - 1) - GOAL).slide(Vector3.UP).limit_length(4.0), "walk"])
	path.append([GOAL, "walk"])
	return path


static func spiral_step(index: int) -> Vector3:
	# The first step stands a little further back: it is wider, and the leap off it needs its room.
	var angle := deg_to_rad(SPIRAL.first_angle + SPIRAL.angle_step * index + (SPIRAL.first_turn if index == 0 else 0.0))
	var ground: float = ISLANDS.tree[0]
	return Vector3(GOAL.x + sin(angle) * SPIRAL.radius, ground + SPIRAL.rise * (index + 1), GOAL.z + cos(angle) * SPIRAL.radius)


# --- Building -----------------------------------------------------------------------------------

var _coins := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _sails: MeshInstance3D
var _turn_wheel := false
var _cover := 0.93
var landmark_position := GOAL + Vector3.UP * 5.0


func _ready() -> void:
	_rng.seed = 20261225
	Game.kill_y = KILL_Y
	Game.friends_needed = FRIENDS_NEEDED
	Game.medal_times = MEDAL_TIMES.duplicate()
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	_build_sky()
	var legs := _route()
	var openings := _kerb_openings(legs)
	for section: String in SECTIONS:
		_section(section, legs, openings)
	Parts.share_shadows(self, SHADOW_GROUPS)
	_build_water()
	_build_sails()
	_build_things()
	_limit_ranges()
	_place_coins()
	_scatter_plants()
	_build_clouds()
	_build_backdrop()
	ChallengesScript.add_to(self, "meadow")


## The windmill turns; the waterfall grows thin while the player is in the cave behind it.
func _process(delta: float) -> void:
	if _turn_wheel:
		_sails.rotate_object_local(Vector3.RIGHT, delta * 0.38)
	else:
		_sails.rotate_object_local(Vector3.BACK, delta * 0.7)
	var player := Game.player as Node3D
	var hidden := false
	if is_instance_valid(player) and player.is_inside_tree():
		var pos := player.global_position
		hidden = absf(pos.x - FALL.top.x) < 5.0 and pos.y < FALL.top.y - 1.5 and pos.z < FALL.top.z + 0.6 and pos.z > FALL.top.z - 10.0
	var want := 0.22 if hidden else 0.93
	if _cover != want:
		_cover = move_toward(_cover, want, delta * 2.5)
		Parts.fall_material().set_shader_parameter("cover", _cover)


## Each section is one merged mesh, so what is behind the camera is not drawn.
func _section(section_name: String, legs: Array[PackedVector3Array], openings: Array[PackedVector3Array]) -> void:
	var parts := Parts.new(self, "Island" + section_name)
	parts.route = legs
	for key: String in SECTIONS[section_name]:
		parts.land(ISLANDS[key], key, openings)
		if key in ["massif", "crown"]:
			continue
		_dress(parts, key)
		if Parts.KIT_LAND:
			parts.stream_banks(key)
			Stream.dress(parts, key, ISLANDS)
		_decorate(parts, key)
	match section_name:
		"Start":
			parts.cottage(COTTAGE[0], deg_to_rad(COTTAGE[1]))
			parts.well(WELL[0], deg_to_rad(WELL[1]))
			parts.bridge(BRIDGES[0][0], BRIDGES[0][1], BRIDGES[0][2], BRIDGES[0][3])
		"Mill":
			parts.windmill(WINDMILL[0], deg_to_rad(WINDMILL[1]), WINDMILL[2])
			parts.bridge(BRIDGES[1][0], BRIDGES[1][1], BRIDGES[1][2], BRIDGES[1][3])
		"High":
			parts.rock_arch(ROCK_ARCH[0], ROCK_ARCH[1], ROCK_ARCH[2], ROCK_ARCH[3])
		"Gate":
			parts.bridge(BRIDGES[2][0], BRIDGES[2][1], BRIDGES[2][2], BRIDGES[2][3])
		"Tree":
			_build_climb(parts)
			_build_tower(parts)
	parts.finish()


## Trees, boulders and ruins that stand on this land.
func _dress(parts: Parts, key: String) -> void:
	for entry in TREES:
		if _room(entry[0], key) > 0.0:
			if Parts.KIT_LAND:
				parts.stream_tree(entry[0], entry[1])
			else:
				parts.tree(entry[0], entry[1])
	for entry in BOULDERS:
		if _room(entry[0], key) > 0.0:
			parts.boulder(entry[0], entry[1], entry[2])
	for entry in PILLARS:
		if _room(entry[0], key) > 0.0:
			parts.pillar(entry[0], entry[1])
	for entry in GATEWAYS:
		if _room(entry[0], key) > 0.0:
			parts.gateway(entry[0], deg_to_rad(entry[1]))
	for entry in PONDS:
		if _room(entry[0], key) > 0.0:
			for i in 9:
				var angle: float = TAU * i / 9.0 + entry[0].x
				var spot: Vector3 = entry[0] + Vector3(sin(angle) * entry[1], 0, cos(angle) * entry[2]) * 1.04
				if _room(spot, key) > 0.2:
					parts.pebble_visual(spot, 0.2 + 0.1 * (i % 3))


## Free ground round a place on this land; negative when it is somewhere else.
func _room(pos: Vector3, key: String) -> float:
	var land: Array = ISLANDS[key]
	if absf(pos.y - land[0]) > 0.1:
		return -1.0
	return Parts.inside(Parts.outline(land[1]), Vector2(pos.x, pos.z))


## Walked legs of the main path, for the sandy trail painted on the grass.
func _route() -> Array[PackedVector3Array]:
	var legs: Array[PackedVector3Array] = []
	var path := main_path()
	# The spiral around the great tree is left out: it runs through the air.
	for i in range(1, path.size() - int(SPIRAL.steps) - 1):
		if path[i][1] == "walk":
			legs.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	# Side ways: to the cottage door, to the mill, to the waterfall, to the tower.
	legs.append(PackedVector3Array([Vector3(0, 0, 3.5), Vector3(-7.6, 0, 3.6)]))
	legs.append(PackedVector3Array([Vector3(-0.4, 2.4, -49), Vector3(-8.6, 2.4, -48)]))
	legs.append(PackedVector3Array([Vector3(-0.8, 2.4, -85.5), Vector3(7.5, 2.4, -88)]))
	legs.append(PackedVector3Array([Vector3(34, 13.4, -172), Vector3(26, 13.4, -181)]))
	return legs


## Signposts beside the hint zones: position, yaw.
const SIGNS: Array[Array] = [
	[Vector3(-5.2, 0, 7.0), 20.0], [Vector3(-3.0, 0, -5.4), 20.0], [Vector3(-3.4, 1.2, -13.2), 20.0],
	[Vector3(-3.2, 2.4, -41.6), 20.0], [Vector3(-6.6, 2.4, -83.4), 60.0], [Vector3(-9.6, 8.4, -112.6), 20.0],
	[Vector3(11.4, 13.4, -178.0), 10.0], [Vector3(3.4, 8.4, -108), -60.0],
]


func _signs(parts: Parts, key: String) -> void:
	for entry in SIGNS:
		if _room(entry[0], key) > 0.0:
			parts.prop("sign", Parts.at(entry[0], Vector3.ONE, Vector3(0, deg_to_rad(entry[1]), 0)))


func _kerb_openings(legs: Array[PackedVector3Array]) -> Array[PackedVector3Array]:
	var openings := legs.duplicate()
	for crossing: Array in [BRIDGES[0], BRIDGES[1], BRIDGES[2], ROCK_ARCH]:
		var a: Vector3 = crossing[0]
		var b: Vector3 = crossing[1]
		var along := (b - a).slide(Vector3.UP).normalized()
		var across := along.cross(Vector3.UP) * float(crossing[2]) * 0.5
		for side: float in [-1.0, 1.0]:
			openings.append(PackedVector3Array([a - along * 1.5 + across * side, b + along * 1.5 + across * side]))
	# The dive island, the waterfall cave, the loft shortcut and the tower leap.
	openings.append(PackedVector3Array([Vector3(-8.6, 2.4, -86), Vector3(-24.25, 2.4, -84.4)]))
	openings.append(PackedVector3Array([FALL.top, TREASURES[0]]))
	openings.append(PackedVector3Array([Vector3(7, 6, -54.5), ISLAND_TOP.pillar_a, ISLAND_TOP.pillar_b, Vector3(6, 2.4, -81)]))
	openings.append(PackedVector3Array([Vector3(19, 13.4, -182), spiral_step(2), spiral_step(3)]))
	openings.append(PackedVector3Array([Vector3(34, 13.4, -172), spiral_step(0), spiral_step(1)]))
	for spot in _busy_spots():
		openings.append(PackedVector3Array([spot]))
	for spot in _challenge_spots():
		openings.append(PackedVector3Array([spot]))
	return openings


func _challenge_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for entry: Dictionary in ChallengeList.of("meadow"):
		spots.append(entry.post)
		for spot: Vector3 in entry.get("marks", entry.get("drops", [])):
			spots.append(spot)
	return spots


## Bushes, mushrooms, logs, fences and signs. No collision, so they stay near the rims and
## away from the path and from everything that can be used.
func _decorate(parts: Parts, key: String) -> void:
	_signs(parts, key)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var kinds: Array[String] = ["fence", "bush", "mushroom", "fence", "log", "fence", "bush"]
	if Parts.KIT_LAND:
		kinds = ["fence", "bush", "poppies", "stones", "bush", "fence", "poppies"]
	var busy := _busy_spots()
	var route := _route()
	var height: float = ISLANDS[key][0]
	var rim := Parts.outline(ISLANDS[key][1])
	var around := 0.0
	for i in rim.size():
		around += rim[i].distance_to(rim[(i + 1) % rim.size()])
	var wanted := clampi(int(around / 8.0), 0, 9)
	var placed := 0
	for attempt in 90:
		if placed >= wanted:
			break
		var kind := kinds[placed % kinds.size()]
		var i := rng.randi() % rim.size()
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var inward := (b - a).orthogonal().normalized()
		var edge := a.lerp(b, rng.randf_range(0.3, 0.7))
		if not Geometry2D.is_point_in_polygon(edge + inward * 0.2, rim):
			inward = -inward
		var spot := edge + inward * (0.55 if kind == "fence" else rng.randf_range(1.0, 2.4))
		var pos := Vector3(spot.x, height, spot.y)
		if not _is_free(pos, busy, route, 2.2 if kind in ["fence", "log"] else 1.8) or _covered(pos, key):
			continue
		# Fences follow the edge; the rest is turned freely.
		var yaw := atan2(inward.x, inward.y) if kind == "fence" else rng.randf() * TAU
		var size := 1.0 if kind == "fence" else rng.randf_range(0.85, 1.2)
		# A fence is long: it stays further from the water than a tuft does.
		if Parts.KIT_LAND and kind == "fence" and Stream.clear_of(pos, ISLANDS) < 1.6:
			continue
		if Parts.KIT_LAND:
			var prop_scale := Vector3.ONE * size
			if kind == "bush":
				prop_scale.y = 0.75
			if kind == "stones":
				pos.y -= 0.23
			parts.stream_prop(kind, Parts.at(pos, prop_scale, Vector3(0, yaw, 0)))
			if kind == "poppies":
				var bud := pos + Vector3(0.52, 0, 0.28)
				if _room(bud, key) > 0.4:
					parts.stream_prop(kind, Parts.at(bud, Vector3.ONE * 0.68))
		elif kind == "fence":
			var pose := Parts.at(pos, Vector3.ONE, Vector3(0, yaw, 0))
			if key in ["start", "foot"]:
				parts.front_fence(pose)
			else:
				parts.prop("fence", pose)
		else:
			parts.prop(kind, Parts.at(pos, Vector3.ONE * size, Vector3(0, yaw, 0)))
		busy.append(pos)
		placed += 1


## True where other land, a building or water lies on top of this place.
func _covered(pos: Vector3, key: String) -> bool:
	for other: String in ISLANDS:
		var height: float = ISLANDS[other][0]
		if other != key and height > pos.y and height < pos.y + 6.5:
			if Parts.inside(Parts.outline(ISLANDS[other][1]), Vector2(pos.x, pos.z)) > -0.5:
				return true
	if Parts.KIT_LAND:
		if Stream.clear_of(pos, ISLANDS) < 0.8:
			return true
		# No scenery against a challenge post either.
		for one: Dictionary in ChallengeList.LIST["meadow"]:
			if pos.distance_to(one.post) < 2.0:
				return true
	for entry in PONDS:
		if absf(entry[0].y - pos.y) < 0.5 and Vector2((pos.x - entry[0].x) / (entry[1] + 0.6), (pos.z - entry[0].z) / (entry[2] + 0.6)).length() < 1.0:
			return true
	for entry: Array in [[COTTAGE[0], 3.6], [WINDMILL[0], 3.2], [WELL[0], 1.5]]:
		if pos.distance_to(entry[0]) < entry[1]:
			return true
	if Vector2(pos.x - GOAL.x, pos.z - GOAL.z).length() < 5.6 and pos.y < GOAL.y - 1.0:
		return true
	return absf(pos.y - ISLANDS.tower[0]) < 0.1 and absf(pos.x - 14.0) < 5.6 and absf(pos.z + 182.0) < 3.2


func _busy_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = [SPAWN, GATE, GATE + Vector3(3, 0, 0), GATE - Vector3(3, 0, 0), GOAL]
	for list: Array in [CAGES, CHECKPOINTS, TREES, BOULDERS, THORNS, SIGNS, PILLARS, GATEWAYS]:
		for entry: Array in list:
			spots.append(entry[0])
	for entry in GATEWAYS:
		for side: float in [-2.75, 2.75]:
			spots.append(entry[0] + Basis(Vector3.UP, deg_to_rad(entry[1])) * Vector3(side, 0, 0))
	for entry in CHECKPOINTS:
		spots.append(entry[0] + Basis(Vector3.UP, deg_to_rad(entry[1])) * Vector3(2.2, 0, 0))
	for enemy in ENEMIES:
		for i in 5:
			spots.append((enemy[0] as Vector3).lerp(enemy[1], i / 4.0))
	spots.append_array(SPRINGS)
	spots.append_array(CRATES)
	spots.append_array(TREASURES)
	spots.append(spiral_step(0))
	spots.append(spiral_step(1))
	return spots


func _is_free(pos: Vector3, busy: Array[Vector3], route: Array[PackedVector3Array], room: float) -> bool:
	for spot in busy:
		if absf(spot.y - pos.y) < 2.0 and Vector2(spot.x - pos.x, spot.z - pos.z).length() < room + 0.4:
			return false
	var flat := Vector2(pos.x, pos.z)
	for leg in route:
		if minf(leg[0].y, leg[1].y) > pos.y + 3.0:
			continue
		var near := Geometry2D.get_closest_point_to_segment(flat, Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z))
		if flat.distance_to(near) < room + 0.4:
			return false
	return true


func _build_climb(parts: Parts) -> void:
	var base := Vector3(GOAL.x, ISLANDS.tree[0], GOAL.z)
	parts.landmark_tree(base, TRUNK_RADIUS, GOAL.y - base.y - 0.8, 95.0, 330.0)
	for i in int(SPIRAL.steps):
		# The first step is a stump that stands on the ground.
		if i == 0:
			# The first one is wider: the jump starts close to its side and lands far on it.
			parts.disc(spiral_step(i), SPIRAL.first_size if i == 0 else SPIRAL.size, SPIRAL.rise)
		else:
			parts.branch_step(spiral_step(i), SPIRAL.size, base, TRUNK_RADIUS)


## Two walls 3 m apart with the rest of a back wall between them; the fifth cage waits on the left
## one, the third treasure on the right one. The back wall is too high for a jump and a ledge grab,
## the right wall too far from the climb for a plain jump. From there a leap reaches the third step of the climb.
func _build_tower(parts: Parts) -> void:
	var ground: float = ISLANDS.tower[0]
	parts.old_wall(Vector3(11.25, ground, -182), Vector3(4.5, 6.0, 5.0))
	parts.old_wall(Vector3(17.6, ground, -182), Vector3(2.2, 7.5, 5.0))
	parts.old_wall(Vector3(15.0, ground, -184.2), Vector3(3.0, 4.7, 0.6), false)


func _build_water() -> void:
	var pieces: Array[Array] = []
	if Parts.KIT_LAND:
		pieces.append([Stream.channel(ISLANDS), &"", Transform3D.IDENTITY])
	else:
		for entry in PONDS:
			pieces.append([Parts.pond(entry[0] + Vector3.UP * 0.03, entry[1], entry[2]), &"", Transform3D.IDENTITY])
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = Parts.merge(pieces)
	water.material_override = Parts.water_material()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# The sheet leaves the lip in a small curve, then drops into the pool.
	var top: Vector3 = FALL.top
	var line: Array[Vector3] = [top + Vector3(0, 0, -1.6), top + Vector3(0, -0.04, 0.0), top + Vector3(0, -0.5, 0.5), Vector3(top.x, FALL.bottom + 0.02, top.z + 0.8)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var run := 0.0
	var whole := 0.0
	for i in range(1, line.size()):
		whole += line[i].distance_to(line[i - 1])
	for i in line.size():
		if i > 0:
			run += line[i].distance_to(line[i - 1])
		for side: float in [-0.5, 0.5]:
			tool.set_uv(Vector2(side + 0.5, run / whole))
			tool.set_normal(Vector3.BACK)
			tool.add_vertex(line[i] + Vector3(side * FALL.width, 0, 0))
	var fall := MeshInstance3D.new()
	fall.name = "Waterfall"
	fall.mesh = Stream.falls(ISLANDS, FALL) if Parts.KIT_LAND else tool.commit()
	fall.material_override = Parts.fall_material()
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Parts.fall_material().set_shader_parameter("cover", _cover)
	add_child(fall)


func _build_sails() -> void:
	_sails = MeshInstance3D.new()
	_sails.name = "Sails"
	if Parts.KIT_LAND:
		_sails.mesh = Parts.model("stream_wheel")
		if _sails.mesh != null:
			_turn_wheel = true
			_sails.position = WINDMILL[0] + Vector3(2.4, 2.1, 0)
			add_child(_sails)
			Parts.camera_mesh(_sails, _sails.mesh, Transform3D.IDENTITY)
			return
	_sails.mesh = Parts.model("hub_sails")
	if _sails.mesh == null:
		_sails.mesh = Parts.merge([[Parts.box(Vector3(5.0, 0.5, 0.1)), &"white", Transform3D.IDENTITY], [Parts.box(Vector3(0.5, 5.0, 0.1)), &"white", Transform3D.IDENTITY]])
	var turn := Basis(Vector3.UP, deg_to_rad(WINDMILL[1]))
	_sails.transform = Transform3D(turn.scaled(Vector3.ONE * WINDMILL[2]), WINDMILL[0] + turn * Vector3(0, 5.4, 1.6) * WINDMILL[2])
	add_child(_sails)


func _build_things() -> void:
	for i in CAGES.size():
		var cage := CageScript.new()
		cage.friend_index = i
		_put(cage, "Cage%d" % (i + 1), CAGES[i][0], CAGES[i][1])
	for i in CHECKPOINTS.size():
		var checkpoint := CheckpointScript.new()
		checkpoint.order = i
		_put(checkpoint, "Checkpoint%d" % (i + 1), CHECKPOINTS[i][0], CHECKPOINTS[i][1])
		if not Parts.MEADOW_NEW["flag_pole"]:
			for child in checkpoint.get_children():
				var pole := child as MeshInstance3D
				if pole != null and pole.position == CheckpointScript.FLAG_SIDE:
					pole.mesh = Parts.old_meadow_prop("flag_pole")
					break
	for i in MOVERS.size():
		var mover := MovingPlatformScript.new()
		mover.name = "Mover%d" % i
		mover.setup(MOVERS[i][0], MOVERS[i][1], MOVERS[i][2])
		add_child(mover)
		if Parts.KIT_LAND:
			Stream.raft(mover)
	for i in ENEMIES.size():
		var enemy := EnemyScript.new()
		enemy.name = "Enemy%d" % i
		enemy.setup(ENEMIES[i][0], ENEMIES[i][1], ENEMIES[i][2])
		add_child(enemy)
	for i in SPRINGS.size():
		var spring := SpringScript.new()
		spring.launch_velocity = Vector3.UP * SPRING_SPEEDS[i]
		_put(spring, "Spring%d" % i, SPRINGS[i])
	for i in CRATES.size():
		_put(CrateScript.new(), "Crate%d" % i, CRATES[i])
	for i in THORNS.size():
		var thorns := HazardScript.new()
		thorns.half = THORNS[i][1]
		_put(thorns, "Thorns%d" % i, THORNS[i][0])
	for i in HINTS.size():
		var hint := HintScript.new()
		hint.size = HINTS[i][1]
		hint.text = HINTS[i][2]
		_put(hint, "Hint%d" % i, HINTS[i][0])
	_put(GateScript.new(), "Gate", GATE)
	if Parts.KIT_LAND:
		var material := get_node("Gate").get("_veil_material") as StandardMaterial3D
		if material != null:
			Stream.veil(material)
	_put(GoalScript.new(), "Goal", GOAL)
	for i in TREASURES.size():
		var treasure := TreasureScript.new()
		treasure.index = i
		_put(treasure, "Treasure%d" % i, TREASURES[i])


func _put(node: Node3D, node_name: String, pos: Vector3, yaw := 0.0) -> void:
	node.name = node_name
	node.position = pos
	node.rotation_degrees.y = yaw
	add_child(node)


## Small things this far away are a few pixels large; each costs a draw call or more.
const RANGES := {"Enemy": SMALL_THINGS_RANGE, "Crate": SMALL_THINGS_RANGE, "Thorns": 55.0, "Spring": 60.0, "Cage": 62.0, "Checkpoint": 75.0}


func _limit_ranges() -> void:
	for child in get_children():
		var kind := String(child.name).rstrip("0123456789")
		if RANGES.has(kind):
			for look: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				if look.visibility_range_end == 0.0 or look.visibility_range_end > RANGES[kind]:
					look.visibility_range_end = RANGES[kind]


# --- Coins --------------------------------------------------------------------------------------

func _place_coins() -> void:
	# Start: the trail leads over the step to the cage, then over the hole in the bridge.
	_line(Vector3(0, 0, 5), Vector3(0, 0, -4), 4)
	_arc(Vector3(0, 0, -6), Vector3(0, 1.2, -10), 3, 1.2)
	_arc(BRIDGES[0][1], BRIDGES[1][0], 3, 1.3)
	_line(Vector3(0, 2.5, -33), Vector3(0, 2.4, -37), 2)
	_line(Vector3(-0.2, 2.4, -44), Vector3(-0.4, 2.4, -56), 4)
	# The hollow under the bridge.
	_ring(Vector3(-4.4, -3.4, -31), 1.6, 5)
	# Up from the spring, then the pillars of the short cut.
	_line(Vector3(2.7, 4.2, -54), Vector3(2.7, 6.2, -54), 2)
	_ring(ISLAND_TOP.pillar_a, 1.0, 3)
	_ring(ISLAND_TOP.pillar_b, 1.0, 3)
	# Gorge, dive island, waterfall cave.
	_line(Vector3(0, 2.4, -68.5), Vector3(0, 2.4, -74.5), 3)
	_arc(Vector3(-8.6, 2.4, -86), Vector3(-16.6, 2.4, -85.2), 3, 1.6)
	_ring(Vector3(-21.05, 2.4, -84.4), 1.4, 4)
	_line(Vector3(9.5, 2.4, -94.8), Vector3(9.5, 2.4, -97), 2)
	# The cliff: one coin above each shelf.
	for key: String in ["shelf_a", "shelf_b", "shelf_c"]:
		_coins.append(ISLAND_TOP[key] + Vector3.UP * 0.7)
	_line(Vector3(-3, 8.4, -108.2), Vector3(8, 8.4, -112.4), 4)
	for i in 5:
		_coins.append(Parts._curve(ROCK_ARCH[0], ROCK_ARCH[1], ROCK_ARCH[3], (i + 0.5) / 5.0) + Vector3.UP * 0.7)
	# Thorn garden: the safe lane, and a stash behind the boulder.
	_line(Vector3(29.5, 10, -113), Vector3(35.5, 10, -113), 3)
	_line(Vector3(38, 10, -115.6), Vector3(40.4, 10, -118.8), 2)
	_line(Vector3(47.3, 10, -110.9), Vector3(48, 10, -113.2), 3)
	# Zigzag: above the platforms' ways.
	_line(Vector3(43.3, 10.35, -129.85), Vector3(46.9, 10.65, -131.5), 2)
	_line(Vector3(42.4, 11.65, -139.75), Vector3(38.2, 12.15, -140.05), 2)
	_line(Vector3(36.8, 12.6, -149), Vector3(37, 12.6, -154), 2)
	_line(Vector3(37, 13.0, -163.4), Vector3(37, 13.2, -166.4), 2)
	# The climb: one coin per step, three up the tower, a ring around the goal.
	for i in int(SPIRAL.steps):
		_coins.append(spiral_step(i) + Vector3.UP * 0.7)
	_line(Vector3(15, 14.6, -182), Vector3(15, 18.4, -182), 3)
	_arc(Vector3(18.7, 20.9, -182), spiral_step(2) + Vector3(-1.8, 0, 0), 3, 0.9)
	_ring(GOAL, 4.2, 6)
	var field := CoinFieldScript.new()
	field.name = "Coins"
	add_child(field)
	field.place(_coins)


## Straight row on the ground.
func _line(from: Vector3, to: Vector3, count: int) -> void:
	for i in count:
		_coins.append(from.lerp(to, i / float(count - 1)) + Vector3.UP * 0.7)


## Row that follows a jump from one point to the other.
func _arc(from: Vector3, to: Vector3, count: int, height: float) -> void:
	for i in count:
		var t := (i + 1) / float(count + 1)
		_coins.append(from.lerp(to, t) + Vector3.UP * (0.7 + height * 4.0 * t * (1.0 - t)))


func _ring(center: Vector3, radius: float, count: int) -> void:
	for i in count:
		var angle := TAU * i / count
		_coins.append(center + Vector3(sin(angle) * radius, 0.7, cos(angle) * radius))


# --- Sky, light and background ------------------------------------------------------------------

func _build_sky() -> void:
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color(0.25, 0.56, 0.93)
	sky_look.sky_horizon_color = Color(0.78, 0.91, 0.99)
	sky_look.ground_horizon_color = Color(0.78, 0.91, 0.99)
	sky_look.ground_bottom_color = Color(0.55, 0.78, 0.96)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.90, 0.99)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.96, 0.87)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.0
	# One shadow pass, close range: the cheapest setting for phones.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


func _scatter_plants() -> void:
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var legs := _route()
	for key: String in ISLANDS:
		if key in ["massif", "crown"]:
			continue
		for one: Array in ISLANDS[key][1]:
			var area: float = one[2] * one[3]
			for i in int(area * 0.30):
				_scatter_one(key, one, legs, grass)
			# Flowers stand in small groups.
			for i in int(area * 0.026):
				var heart := _scatter_one(key, one, legs, flowers)
				for k in 2 if heart != Vector3.INF else 0:
					var spot := heart + Vector3(sin(k * 2.6 + i), 0, cos(k * 2.6 + i)) * _rng.randf_range(0.45, 0.8)
					if _room(spot, key) > 0.4:
						flowers.append(Parts.at(spot, Vector3.ONE * _rng.randf_range(0.8, 1.3), Vector3(0, _rng.randf() * TAU, 0)))
	var tuft := Parts.model("grass_tuft")
	# Quiet ground: two tufts of three. Thinned here, so that the random sequence stays.
	var thinned: Array[Transform3D] = []
	for i in grass.size():
		if i % 3 != 0:
			thinned.append(grass[i])
	_multimesh("Grass", tuft if tuft else _grass_mesh(), thinned)
	var colors: Array[Color] = [Color(1, 0.95, 0.6), Color(1, 0.6, 0.7), Color(0.95, 0.95, 1), Color(0.75, 0.6, 1)]
	if Parts.KIT_LAND:
		# The bank clusters already share the section mesh.
		return
	var daisy := _daisy_mesh()
	_multimesh("Flowers", daisy if daisy else _flower_mesh(), flowers, colors)


## One plant at a free place of this lobe, never on the drawn path. Returns the place or INF.
func _scatter_one(key: String, one: Array, legs: Array[PackedVector3Array], out: Array[Transform3D]) -> Vector3:
	var angle := _rng.randf() * TAU
	var reach := sqrt(_rng.randf())
	var pos := Vector3(one[0] + sin(angle) * one[2] * reach, ISLANDS[key][0], one[1] + cos(angle) * one[3] * reach)
	if _room(pos, key) < 0.4 or _covered(pos, key):
		return Vector3.INF
	for leg in legs:
		if absf(leg[0].y - pos.y) < 0.5 or absf(leg[1].y - pos.y) < 0.5:
			if Geometry2D.get_closest_point_to_segment(Vector2(pos.x, pos.z), Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z)).distance_to(Vector2(pos.x, pos.z)) < 1.3:
				return Vector3.INF
	out.append(Parts.at(pos, Vector3.ONE * _rng.randf_range(0.8, 1.4), Vector3(0, _rng.randf() * TAU, 0)))
	return pos


func _grass_mesh() -> Mesh:
	var blade := Parts.cylinder(0.0, 0.07, 0.4, 4)
	return Parts.merge([
		[blade, &"grass_dark", Parts.at(Vector3(0, 0.18, 0))],
		[blade, &"grass_dark", Parts.at(Vector3(0.12, 0.14, 0.04), Vector3.ONE * 0.8, Vector3(0, 0, -0.35))],
		[blade, &"grass_dark", Parts.at(Vector3(-0.1, 0.14, -0.06), Vector3.ONE * 0.8, Vector3(0.2, 0, 0.35))],
	])


func _flower_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.append_from(Parts.cylinder(0.02, 0.03, 0.3, 4), 0, Parts.at(Vector3.UP * 0.15))
	tool.append_from(Parts.ball(0.11, 6), 0, Parts.at(Vector3.UP * 0.32, Vector3(1, 0.6, 1)))
	var mesh := tool.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mesh.surface_set_material(0, mat)
	return mesh


## The daisy model. The colour of each copy is for the white petals only, so the other colours
## travel in the UVs, which the instance colour does not touch.
func _daisy_mesh() -> ArrayMesh:
	var source := Parts.model("flower")
	if source == null:
		return null
	var arrays := source.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var red_green := PackedVector2Array()
	var blue_petal := PackedVector2Array()
	for color in colors:
		red_green.append(Vector2(color.r, color.g))
		blue_petal.append(Vector2(color.b, 1.0 if minf(color.r, color.b) > 0.9 else 0.0))
	arrays[Mesh.ARRAY_TEX_UV] = red_green
	arrays[Mesh.ARRAY_TEX_UV2] = blue_petal
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _flower_shader == null:
		_flower_shader = Shader.new()
		_flower_shader.code = FLOWER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _flower_shader
	mesh.surface_set_material(0, mat)
	return mesh


func _multimesh(node_name: String, mesh: Mesh, places: Array[Transform3D], colors: Array[Color] = []) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = not colors.is_empty()
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
		if multi.use_colors:
			multi.set_instance_color(i, colors[i % colors.size()])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	if DisplayServer.get_name() == "headless":
		multi.set_meta(&"places", places)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static var _flower_shader: Shader  ## kept between level loads so it compiles once

const FLOWER_SHADER := "
shader_type spatial;
void fragment() {
	vec3 color = UV2.y > 0.5 ? COLOR.rgb : vec3(UV.x, UV.y, UV2.x);
	if (!OUTPUT_IS_SRGB) {
		color = pow(color, vec3(2.2));
	}
	ALBEDO = color;
	ROUGHNESS = 0.9;
}"


func _unshaded(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


## Puffy clouds: a floor of them far below, and some around the islands but never on the path.
func _build_clouds() -> void:
	var cloud := _cloud_mesh()
	var puffs: Array[Transform3D] = []
	for i in 30:
		var below := i < 16
		var pos := Vector3(_rng.randf_range(-80, 110), _rng.randf_range(-40, -26), _rng.randf_range(-250, 60))
		if not below:
			var side := -1.0 if i % 2 == 0 else 1.0
			pos = Vector3(15 + side * _rng.randf_range(65, 120), _rng.randf_range(5, 45), _rng.randf_range(-260, 50))
		var size := _rng.randf_range(5, 11)
		for k in 3:
			var offset := Vector3((k - 1) * size * 1.1, _rng.randf_range(-0.1, 0.2) * size, _rng.randf_range(-0.4, 0.4) * size)
			# The model is a whole cloud, so only the middle spot is used.
			if cloud == null:
				puffs.append(Parts.at(pos + offset, Vector3(1.3, 0.6, 1.0) * size * (1.0 if k == 1 else 0.7)))
			elif k == 1:
				puffs.append(Parts.at(pos + offset, Vector3(1.1, 0.8, 1.0) * size, Vector3(0, sin(i * 2.3) * 0.5, 0)))
	if cloud == null:
		var ball := Parts.ball(1.0, 10)
		ball.material = _unshaded(Color(0.96, 0.98, 1.0))
		_multimesh("Clouds", ball, puffs)
	else:
		_multimesh("Clouds", cloud, puffs)


## The cloud model, unshaded, with a soft blue shade baked into its underside.
func _cloud_mesh() -> ArrayMesh:
	var source := Parts.model("cloud")
	if source == null:
		return null
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var light := clampf(0.55 + normals[i].y * 0.35 + points[i].y * 0.35, 0.0, 1.0)
		colors[i] = Color(0.80, 0.88, 0.98).lerp(Color(1.0, 1.0, 1.0), light)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := _unshaded(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mesh.surface_set_material(0, mat)
	return mesh


## Pale peaks on the horizon and, nearer, hazy islands with trees: the world goes on out there.
func _build_backdrop() -> void:
	var places: Array[Transform3D] = []
	for i in 14:
		var angle := TAU * i / 14.0 + _rng.randf_range(-0.15, 0.15)
		var out := Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(230, 280)
		var height := _rng.randf_range(35, 80)
		places.append(Parts.at(Vector3(18, height * 0.5 - 40, -90) + out, Vector3(height * 0.6, height, height * 0.6)))
	if not Parts.KIT_LAND:
		var peak := Parts.cylinder(0.12, 1.0, 1.0, 7)
		peak.material = _unshaded(Color(0.66, 0.81, 0.93))
		_multimesh("Backdrop", peak, places)
	if Parts.MEADOW_NEW["far"] and _build_far_meadow():
		return
	var far: Array[Transform3D] = []
	for entry in FAR_ISLANDS:
		far.append(Parts.at(entry[0], Vector3.ONE * entry[1], Vector3(0, entry[0].x, 0)))
	_multimesh("FarIslands", Parts.far_island(Color(0.72, 0.87, 0.96)), far)


func _build_far_meadow() -> bool:
	var models: Array[ArrayMesh] = [Parts.model("meadow_far_a"), Parts.model("meadow_far_b"), Parts.model("meadow_far_c")]
	if models.has(null):
		return false
	var pieces: Array[Array] = []
	for i in FAR_ISLANDS.size():
		var entry: Array = FAR_ISLANDS[i]
		var center: Vector3 = entry[0]
		var size: float = entry[1]
		pieces.append([models[i % models.size()], &"", Parts.at(center, Vector3(1.0, 0.65, 0.84) * size, Vector3(0, center.x, 0))])
	var oak := Parts.model("meadow_oak_crown_far")
	if oak != null:
		# Beyond and to the left of the course, lower than the playable oak crown.
		var spot := Vector3(-60.0, 23.9, -170.0)
		pieces.append([Parts.cylinder(1.32, 1.85, 4.8, 7), &"wood_dark", Parts.at(spot + Vector3.UP * 2.4)])
		pieces.append([oak, &"", Parts.at(spot + Vector3.UP * 4.35, Vector3.ONE * 0.92)])
	var node := MeshInstance3D.new()
	node.name = "FarIslands"
	node.mesh = Parts.merge(pieces)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return true


## Distant islands: position, size.
const FAR_ISLANDS: Array[Array] = [
	[Vector3(-70, 6, -60), 13.0], [Vector3(-95, -8, -130), 20.0], [Vector3(-60, 22, -170), 11.0],
	[Vector3(85, -4, -40), 15.0], [Vector3(110, 18, -120), 18.0], [Vector3(98, 4, -205), 16.0],
	[Vector3(-40, 2, -235), 17.0], [Vector3(20, 14, -285), 20.0], [Vector3(70, 30, -262), 12.0],
	[Vector3(-55, -6, 45), 14.0], [Vector3(60, 10, 60), 13.0],
]
