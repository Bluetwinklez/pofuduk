extends Node3D
## "Bulut Şatosu": floating courts in a sea of clouds at sunrise. The castle with its golden tower at
## the far end can be seen from the first step; the way leads there: -Z up two courts, +X over a chain
## of clouds, -Z with a windmill, -X along the castle wall, -Z over clouds and two more windmills.
## Two ideas, each shown in a safe place first:
##   cloud pads - sink under the player and throw them up (things/cloud_pad.gd): one on the lawn of the
##                start, one over a gap, a chain of three, two before the bell court. Jumping while the
##                golden ring is lit gives a much higher throw: a tower beside the way teaches it, the
##                shortcut from the garden to the castle wall needs it. The main way never needs it.
##   windmills  - carry level baskets round (things/sail_wheel.gd): one to ride alone, then two in a row
## All key positions are in the data block below; every y is the height of the ground there.

const Parts := preload("res://scripts/level_parts.gd")
const SkyParts := preload("res://scripts/levels/parts_sky.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const CoinFieldScript := preload("res://scripts/things/coin_field.gd")
const ChallengesScript := preload("res://scripts/things/challenges.gd")
const CageScript := preload("res://scripts/things/cage.gd")
const CrateScript := preload("res://scripts/things/crate.gd")
const EnemyScript := preload("res://scripts/things/enemy.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")
const GateScript := preload("res://scripts/things/gate.gd")
const GoalScript := preload("res://scripts/things/goal.gd")
const Arena := preload("res://scripts/levels/arena_sky.gd")
const TreasureScript := preload("res://scripts/things/treasure.gd")
const HintScript := preload("res://scripts/things/hint.gd")
const PlateScript := preload("res://scripts/things/crumble_plate.gd")
const PadScript := preload("res://scripts/things/cloud_pad.gd")
const WheelScript := preload("res://scripts/things/sail_wheel.gd")
const DistanceShader := preload("res://shaders/distance.gdshader")

# --- Layout data --------------------------------------------------------------------------------

## A fall ends this far below the lowest ground near the player, so nobody falls for seconds.
const FALL_DEPTH := 11.0
const FALL_LOOK_AROUND := 26.0
const FRIENDS_NEEDED := 3
## Cages, enemies, crates and flags farther away than this are not drawn.
const SMALL_THINGS_RANGE := 38.0
const MACHINE_RANGE := 70.0
const PLANT_RANGE := 34.0
## Sections farther away than this are drawn as plain shapes.
const FULL_RANGE := 72.0
## Gold, silver, bronze in seconds, including the detour to the storm court.
const MEDAL_TIMES: Array[float] = [150.0, 235.0, 375.0]

const SPAWN := Vector3(0, 0, 8)
## Courts that are built as one section (see _build_sections).
const SHARED_SECTIONS: Array[Array] = [["terrace", "shelf"], ["garden", "perch"], ["yard", "bell"]]

## Floating courts: centre of the top, x radius, z radius (parts_desert.gd, outline).
const ISLANDS := {
	"start": [Vector3(0, 0, 0), 9.5, 11.0],
	"terrace": [Vector3(0, 4.6, -17.5), 8.0, 6.5],
	"shelf": [Vector3(-12.2, 1.2, -17.5), 3.2, 3.4],
	"garden": [Vector3(0, 5, -44), 10.0, 9.0],
	"perch": [Vector3(8.4, 11.8, -63.6), 2.8, 2.8],
	"bailey": [Vector3(43, 9, -44), 10.0, 9.0],
	"millyard": [Vector3(43, 11.5, -78), 9.0, 9.0],
	"yard": [Vector3(0, 10.5, -78), 7.4, 8.0],
	"bell": [Vector3(0, 13, -109), 6.5, 6.0],
	"top": [Vector3(0, 15, -163.5), 18.0, 19.0],
}
## Cloud pads: centre of the top at rest, radius.
const PADS: Array[Array] = [
	[Vector3(0, 1.1, -6.8), 1.8],  # over safe ground
	[Vector3(0, 4.8, -29.2), 1.8],
	[Vector3(15.2, 5.2, -44), 1.8], [Vector3(21.4, 6.4, -46), 1.8], [Vector3(27.6, 7.6, -44), 1.8],
	[Vector3(0, 10.7, -91.6), 1.8], [Vector3(3.0, 11.8, -98.0), 1.8],
	[Vector3(-6.4, 6.1, -43.6), 1.6],  # 7: the tower that teaches the high throw
	[Vector3(4, 5.2, -57.4), 1.8], [Vector3(11.5, 12.0, -69.6), 1.8],  # shortcut
	[Vector3(-11.0, 2.3, -15.8), 1.4],  # 10: back up from the shelf
	[Vector3(14, 16.1, -170.8), 1.5],  # 11: beside the castle
]
## Blocks only the high throw reaches: foot, size.
const TOWERS: Array[Array] = [
	[Vector3(-6.4, 5, -48.4), Vector3(3.6, 7.5, 3.6)],
	[Vector3(14, 15, -175.6), Vector3(3.2, 7.5, 3.2)],
]
## Windmills: hub in the plane of the baskets. The last two turn together, so that one can step over.
const WHEELS: Array[Vector3] = [Vector3(43, 9.6, -61), Vector3(0, 13.4, -123), Vector3(0, 14, -136.45)]
const WHEEL_PERIOD := 14.0
const MILL_TOPS: Array[float] = [14.6, 19.0, 19.6]
## Cracked plates (3 m wide) on the way to the castle wall.
const PLATES: Array[Vector3] = [Vector3(30.9, 11.3, -78), Vector3(26.2, 11.0, -78)]
## Castle wall that is walked on: middle of the top, length, width.
const RAMPART: Array = [Vector3(15.0, 10.5, -78), 16.0, 4.4]

## Caged friends: position, yaw in degrees, move needed ("" = on or next to the main path).
const CAGES: Array[Array] = [
	[Vector3(-4.8, 4.6, -16), 0.0, ""],
	[Vector3(47.6, 9, -48.4), 0.0, ""],
	[Vector3(47.6, 11.5, -76), 0.0, ""],
	[Vector3(-6.4, 12.5, -48.8), 0.0, "high throw"],
	[Vector3(8.4, 11.8, -64.4), 0.0, "high throw"],
]
## Checkpoints: position, yaw of the way forward (0 = -Z, 90 = -X, -90 = +X).
const CHECKPOINTS: Array[Array] = [
	[Vector3(0, 4.6, -19), 0.0],
	[Vector3(1.4, 5, -43.4), -90.0],
	[Vector3(43, 9, -47), 0.0],
	[Vector3(42, 11.5, -77.2), 90.0],
	[Vector3(0, 10.5, -79), 0.0],
	[Vector3(0, 13, -107), 0.0],
]
const GATE := Vector3(0, 10.5, -82.4)
const GATE_YAW := 0.0
const GOAL := Vector3(0, 15, -164.5)
## The castle behind the goal: middle of its front.
const CASTLE := Vector3(0, 15, -170)
const CASTLE_SIZE := 0.9

## The castle on the horizon, out of reach: foot, size, yaw.
const FAR_CASTLE: Array = [Vector3(66, 20, -186), 1.5, -0.35]

## Hidden treasures (ground below them): on the shelf under the left edge of the first terrace; on top
## of the first windmill's tower; on the block behind the right tower of the castle.
const TREASURES: Array[Vector3] = [Vector3(-13.6, 1.2, -18.8), Vector3(38.0, 14.6, -61), Vector3(14, 22.5, -175.8)]

const CRATES: Array[Vector3] = [
	Vector3(6.6, 0, 3.4), Vector3(5.6, 4.6, -15), Vector3(-7, 5, -38), Vector3(37, 9, -38.6),
	Vector3(49, 11.5, -83), Vector3(-9, 15, -160),
]
## Enemies: one end of the walk, other end, spiky.
const ENEMIES: Array[Array] = [
	[Vector3(-6.4, 0, 2), Vector3(-2, 0, 2), false],
	[Vector3(2.4, 4.6, -20.8), Vector3(6, 4.6, -20.8), false],
	[Vector3(3, 5, -49), Vector3(7.4, 5, -49), false],
	[Vector3(36.4, 9, -48.4), Vector3(40.4, 9, -48.4), false],
	[Vector3(49, 9, -37.6), Vector3(49, 9, -43.4), true],
	[Vector3(-5, 10.5, -73.4), Vector3(3, 10.5, -73.4), false],
	[Vector3(-3.8, 13, -111.6), Vector3(-3.8, 13, -106), true],
	[Vector3(-4, 15, -155), Vector3(4, 15, -155), false],
]
## Hints: position, zone size, text. Button names match the touch buttons.
const HINTS: Array[Array] = [
	[Vector3(0, 0, -1.6), Vector3(14, 4, 2), "Buluta çık ve bekle: çöker, sonra seni yukarı fırlatır!"],
	[Vector3(0, 4.6, -21.6), Vector3(10, 4, 2), "Buluta atla, o seni karşıya fırlatsın!"],
	[Vector3(-6.4, 5, -40.6), Vector3(4.4, 4, 2), "Altın halka yanınca Zıpla: çok daha yükseğe!"],
	[Vector3(7.6, 5, -44), Vector3(2, 4, 8), "Buluttan buluta: yönü havada ver."],
	[Vector3(43, 9, -50.6), Vector3(8, 4, 2), "Değirmen sepeti gelince üstüne atla, tepeyi geçince in!"],
	[Vector3(36.4, 11.5, -78), Vector3(2, 4, 8), "Çatlak taş çöker. Üstünde durma, hemen zıpla!"],
	[Vector3(4, 5, -51), Vector3(5, 4, 2), "Ustalara kestirme: altın halkada Zıpla!"],
	[Vector3(0, 13, -113), Vector3(8, 4, 2), "İki değirmen! Sepetler yan yana gelince diğerine geç."],
]
## Props and plants: kind (parts_sky.gd, thing()), foot, size, yaw.
const PROPS: Array[Array] = [
	["turret", Vector3(-7.4, 0, -7.2), 1.15, 0.0], ["turret", Vector3(7.4, 0, -7.2), 1.15, 0.0], ["tree", Vector3(-7, 0, 6.4), 1.2, 0.0],
	["tree", Vector3(7.2, 0, 7), 1.1, 0.0], ["hedge", Vector3(-4.6, 0, 9.6), 1.0, 0.2], ["hedge", Vector3(4.6, 0, 9.6), 1.0, -0.2],
	["banner", Vector3(-3.4, 0, -9.4), 1.0, 0.0], ["banner", Vector3(3.4, 0, -9.4), 1.0, 0.0],
	["turret", Vector3(-6.2, 4.6, -22), 1.0, 0.0], ["tree", Vector3(6.6, 4.6, -18.6), 0.95, 0.0], ["banner", Vector3(5.6, 4.6, -22.6), 0.9, 0.0],
	["tree", Vector3(-14, 1.2, -15.8), 0.7, 0.0],
	["tree", Vector3(7.6, 5, -38.4), 1.2, 0.0], ["tree", Vector3(6.2, 5, -37), 0.9, 0.0], ["hedge", Vector3(-2.6, 5, -49.6), 1.0, 0.5],
	["hedge", Vector3(3.4, 5, -36.6), 1.0, 0.1], ["banner", Vector3(8.2, 5, -48.2), 1.0, 0.0], ["banner", Vector3(8.6, 5, -40), 1.0, 0.0],
	["turret", Vector3(35.4, 9, -51), 1.1, 0.0], ["turret", Vector3(50.6, 9, -51), 1.1, 0.0], ["tree", Vector3(42.4, 9, -37.4), 1.25, 0.0],
	["tree", Vector3(46, 9, -36.8), 1.0, 0.0], ["hedge", Vector3(50.6, 9, -47), 1.0, 1.57], ["banner", Vector3(40.4, 9, -52), 1.0, 0.0],
	["banner", Vector3(45.6, 9, -52), 1.0, 0.0],
	["turret", Vector3(49.6, 11.5, -71.6), 1.1, 0.0], ["tree", Vector3(36.6, 11.5, -71.8), 1.0, 0.0], ["tree", Vector3(49.6, 11.5, -79.6), 1.2, 0.0],
	["hedge", Vector3(42, 11.5, -85.8), 1.1, 0.0], ["banner", Vector3(35, 11.5, -82.2), 1.0, 0.0], ["banner", Vector3(35, 11.5, -73.8), 1.0, 0.0],
	["turret", Vector3(-5.8, 10.5, -80), 1.0, 0.0], ["tree", Vector3(-5.8, 10.5, -76), 1.0, 0.0], ["tree", Vector3(4.6, 10.5, -75.4), 0.85, 0.0],
	["turret", Vector3(5, 13, -112.6), 0.95, 0.0], ["tree", Vector3(4.8, 13, -105.6), 1.0, 0.0], ["banner", Vector3(2.4, 13, -114), 1.0, 0.0],
	["turret", Vector3(-12.6, 15, -149.6), 1.35, 0.0], ["turret", Vector3(12.6, 15, -149.6), 1.35, 0.0],
	["tree", Vector3(-6.4, 15, -151), 1.2, 0.0], ["tree", Vector3(6.4, 15, -151), 1.2, 0.0], ["tree", Vector3(-6.4, 15, -159), 1.2, 0.0], ["tree", Vector3(6.4, 15, -159), 1.2, 0.0],
	["hedge", Vector3(-6.4, 15, -155), 1.2, 1.57], ["hedge", Vector3(6.4, 15, -155), 1.2, 1.57],
	["banner", Vector3(-3.4, 15, -147), 1.1, 0.0], ["banner", Vector3(3.4, 15, -147), 1.1, 0.0],
	["banner", Vector3(-3.6, 15, -167.4), 1.2, 0.0], ["banner", Vector3(3.6, 15, -167.4), 1.2, 0.0],
	["tree", Vector3(-14.6, 15, -165), 1.4, 0.0], ["tree", Vector3(13.6, 15, -162), 1.3, 0.0],
]

## Side areas for the picture tour (tests/g_tour.gd): name, where the player stands, what he looks at.
const TOUR: Array[Array] = [
	["shelf", Vector3(-7, 4.6, -16.6), Vector3(-13, 1.2, -18)], ["high_tower", Vector3(-5.6, 5, -39), Vector3(-6.4, 9, -48)],
	["shortcut", Vector3(0, 5, -51.5), Vector3(8, 10, -64)], ["perch", Vector3(7.4, 11.8, -62.4), Vector3(12, 11.4, -72)],
	["mill_top", Vector3(43, 14.8, -60), Vector3(38, 14.6, -61.6)], ["castle_side", Vector3(12.6, 15, -165), Vector3(14, 18, -175)],
	["castle", Vector3(0, 15, -152), Vector3(0, 20, -170)],
]


## The way through the level, for the tests: [point on the ground, how to get there, what is used].
## "walk" covers running and plain jumps, "pad" ends on a cloud pad, "fly" is the throw from it,
## "wheel" rides the named windmills.
static func main_path() -> Array[Array]:
	return [
		[SPAWN, "walk"], [Vector3(0, 0, -2.6), "walk"], [PADS[0][0], "pad", 0], [Vector3(0, 4.6, -13.4), "fly"],
		[Vector3(0, 4.6, -19), "walk"], [Vector3(0, 4.6, -23), "walk"], [PADS[1][0], "pad", 1], [Vector3(0, 5, -36.8), "fly"],
		[Vector3(1, 5, -42.6), "walk"], [Vector3(8.8, 5, -44), "walk"],
		[PADS[2][0], "pad", 2], [PADS[3][0], "pad", 3], [PADS[4][0], "pad", 4], [Vector3(35.4, 9, -44), "fly"],
		[Vector3(43, 9, -45), "walk"], [Vector3(43, 9, -51.8), "walk"], [Vector3(43, 11.5, -70.6), "wheel", [0]],
		[Vector3(43, 11.5, -77), "walk"], [Vector3(35.2, 11.5, -78), "walk"], [PLATES[0], "walk"], [PLATES[1], "walk"],
		[Vector3(20.6, 10.5, -78), "walk"], [Vector3(8.4, 10.5, -78), "walk"], [Vector3(0, 10.5, -78.4), "walk"], [Vector3(0, 10.5, -85), "walk"],
		[PADS[5][0], "pad", 5], [PADS[6][0], "pad", 6], [Vector3(0, 13, -104.8), "fly"],
		[Vector3(0, 13, -108), "walk"], [Vector3(0, 13, -113.8), "walk"], [Vector3(0, 15, -146.4), "wheel", [1, 2]],
		[Vector3(0, 15, -156), "walk"], [Arena.BEND, "walk"], [Arena.SIDE, "walk"],
		[Arena.BEFORE, "walk"], [Arena.PORCH, "walk"],
		[Arena.ENTRY, "boss"], [Arena.PORCH, "walk"], [Arena.BEFORE, "walk"],
		[Arena.SIDE, "walk"], [Arena.BEND, "walk"], [GOAL, "walk"],
	]


## Billows of the sea of clouds far below.
static func sea_height(x: float, z: float) -> float:
	if SkyParts.SKY_NEW["clouds"]:
		return -23.0 + sin(x * 0.037 + z * 0.018) * 0.7 + cos(z * 0.034) * 0.8
	var big := absf(sin(x * 0.043 + 0.7 * sin(z * 0.031))) + absf(sin(z * 0.047 + 0.6 * sin(x * 0.037) + 1.0))
	var small := absf(sin(x * 0.13 + z * 0.05)) + absf(sin(z * 0.12 - x * 0.06))
	return -25.0 + big * 4.6 + small * 1.5 + smoothstep(-60.0, -200.0, z) * 9.0


# --- Building -----------------------------------------------------------------------------------

var landmark_position: Vector3 = CASTLE + Vector3.UP * 16.0  ## the level intro looks here
var camera_view := {"close_fov": 88.0, "close_lift": 2.35}
var boss: Node3D
var pads: Array[Node3D] = []
var wheels: Array[Node3D] = []
var _coins := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _grounds: Array[Vector3] = []
var _dust: CPUParticles3D
var _tick := 0


func _ready() -> void:
	_rng.seed = 20261226
	Game.friends_needed = FRIENDS_NEEDED
	Game.medal_times = MEDAL_TIMES.duplicate()
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	_build_sky()
	_build_sections()
	_build_things()
	_build_machines()
	_limit_ranges()
	_place_coins()
	_build_clouds()
	_build_world()
	_build_dust()
	_collect_grounds()
	Game.kill_y = _kill_height(SPAWN)
	Game.respawn_requested.connect(_on_respawn)
	ChallengesScript.add_to(self, "sky")


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % 10 == 0 and is_instance_valid(Game.player):
		Game.kill_y = _kill_height(Game.player.global_position)


func _process(_delta: float) -> void:
	if is_instance_valid(Game.player):
		_dust.global_position = Game.player.global_position + Vector3.UP * 2.0


## Small things far away cost a draw call or more each and are only a few pixels large.
func _limit_ranges() -> void:
	for child in get_children():
		var kind := String(child.name).rstrip("0123456789")
		var far := 0.0
		if kind in ["Cage", "Enemy", "Crate", "Checkpoint"]:
			far = SMALL_THINGS_RANGE
		elif kind in ["Pad", "Wheel", "Goal", "Plate"]:
			far = MACHINE_RANGE
		if far > 0.0:
			for look: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				# A shorter range set by the thing itself stays.
				if look.visibility_range_end == 0.0 or look.visibility_range_end > far:
					look.visibility_range_end = far


func _collect_grounds() -> void:
	for key: String in ISLANDS:
		_grounds.append(ISLANDS[key][0])
	for entry in PADS:
		_grounds.append(entry[0])
	_grounds.append_array(WHEELS)
	_grounds.append_array(PLATES)
	_grounds.append(RAMPART[0])
	_grounds.append(Arena.CENTER)


## The checkpoint can lie lower than the place of the fall: allow its height at once.
func _on_respawn(xform: Transform3D) -> void:
	Game.kill_y = _kill_height(xform.origin)


## Lowest ground around this place, minus the depth of a fall. Nothing near: the last value stays.
func _kill_height(pos: Vector3) -> float:
	var lowest := INF
	for ground in _grounds:
		if Vector2(ground.x - pos.x, ground.z - pos.z).length() < FALL_LOOK_AROUND:
			lowest = minf(lowest, ground.y)
	return Game.kill_y if lowest == INF else lowest - FALL_DEPTH


## Each section is one merged mesh, so what is behind the camera is not drawn. Neighbours that are
## seen together share a section: every section costs draw calls of its own.
func _build_sections() -> void:
	var done: Array = []
	for keys: Array in SHARED_SECTIONS:
		_section(keys)
		done.append_array(keys)
	for key: String in ISLANDS:
		if not done.has(key):
			_section([key])
	var wall := SkyParts.new(self, "SkyRampart")
	wall.rampart(RAMPART[0], RAMPART[1], RAMPART[2])
	wall.finish()
	# The tower of the first windmill is part of the bailey's section; the last two stand together.
	var mills := SkyParts.new(self, "SkyMills")
	mills.mill_tower(WHEELS[1], MILL_TOPS[1])
	mills.mill_tower(WHEELS[2], MILL_TOPS[2])
	mills.finish_far(FULL_RANGE)


func _section(keys: Array) -> void:
	var parts := SkyParts.new(self, "Sky" + String(keys[0]).capitalize())
	parts.compact_court_lod = true
	var path := main_path()
	for i in range(1, path.size()):
		if path[i][1] == "boss":
			parts.route.append(PackedVector3Array([Arena.BEND, GOAL]))
			break
		if path[i][1] == "walk":
			parts.route.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
		elif path[i][1] == "pad" and path[i - 1][1] == "walk":
			var from: Vector3 = path[i - 1][0]
			var to: Vector3 = path[i][0]
			if absf(to.y - from.y) <= 1.2:
				parts.sky_pad_approaches.append(PackedVector3Array([from, to]))
	if SkyParts.SKY_NEW["land"]:
		# Short paving runs lead back from the shelf and through the high shortcut perch.
		parts.route.append(PackedVector3Array([TREASURES[0], Vector3(-11.3, 1.2, -16.5)]))
		parts.route.append(PackedVector3Array([Vector3(6.8, 11.8, -62.3), Vector3(10.0, 11.8, -62.3)]))
	for key: String in keys:
		var island: Array = ISLANDS[key]
		var center: Vector3 = island[0]
		parts.island(island[0], island[1], island[2])
		parts.pave(island[0], island[1], island[2], [PADS[0][0]])
		parts.sky_decorate_court(key, center, island[1], island[2])
		for entry in PROPS:
			if _on_island(entry[1], island):
				var foot: Vector3 = entry[1]
				var yaw: float = entry[3]
				if SkyParts.SKY_NEW["court"] and entry[0] == "banner" and foot.x < center.x:
					yaw += PI
				parts.thing(entry[0], foot, entry[2], yaw)
		for entry in TOWERS:
			if _on_island(entry[0], island):
				parts.keep_block(entry[0], entry[1])
		if key == "top":
			_build_castle(parts)
		if key == "bailey":
			parts.mill_tower(WHEELS[0], MILL_TOPS[0])
	parts.finish_far(FULL_RANGE)


## The castle is a node of its own without a range: it can be seen from everywhere.
func _build_castle(parts: SkyParts) -> void:
	var look := MeshInstance3D.new()
	look.name = "Castle"
	if SkyParts.SKY_NEW["castle"]:
		look.mesh = Parts.model("sky_royal_keep")
	if look.mesh == null:
		look.mesh = ForestParts.model_mesh("sky_keep")
		# Keep the gold roof readable through the haze.
		var gold := look.mesh.surface_get_material(1).duplicate() as StandardMaterial3D
		gold.disable_fog = true
		look.mesh.surface_set_material(1, gold)
		look.scale = Vector3.ONE * CASTLE_SIZE
	look.position = CASTLE
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)
	parts.solid_box(CASTLE + Vector3(0, 4.2, -3.6), Vector3(14.6, 8.4, 8.4))
	for side: float in [-9.0, 9.0]:
		parts.solid_prism(CASTLE + Vector3(side, 16, -3.24), 2.9, 2.9, 16.0)


func _on_island(pos: Vector3, island: Array, margin := 1.0) -> bool:
	var top: Vector3 = island[0]
	if absf(pos.y - top.y) > 0.1:
		return false
	return SkyParts.table_reach(pos, top, island[1], island[2]) < margin


func _build_things() -> void:
	for i in CAGES.size():
		var cage := CageScript.new()
		cage.friend_index = i
		_put(cage, "Cage%d" % (i + 1), CAGES[i][0], CAGES[i][1])
	for i in CHECKPOINTS.size():
		var checkpoint := CheckpointScript.new()
		checkpoint.order = i
		_put(checkpoint, "Checkpoint%d" % (i + 1), CHECKPOINTS[i][0], CHECKPOINTS[i][1])
	for i in ENEMIES.size():
		var enemy := EnemyScript.new()
		enemy.name = "Enemy%d" % i
		enemy.setup(ENEMIES[i][0], ENEMIES[i][1], ENEMIES[i][2])
		add_child(enemy)
	for i in CRATES.size():
		_put(CrateScript.new(), "Crate%d" % i, CRATES[i])
	for i in HINTS.size():
		var hint := HintScript.new()
		hint.size = HINTS[i][1]
		hint.text = HINTS[i][2]
		_put(hint, "Hint%d" % i, HINTS[i][0])
	_put(GateScript.new(), "Gate", GATE, GATE_YAW)
	_put(GoalScript.new(), "Goal", GOAL)
	boss = Arena.build(self, get_node(^"Goal") as Area3D, CHECKPOINTS.size())
	for i in TREASURES.size():
		var treasure := TreasureScript.new()
		treasure.index = i
		_put(treasure, "Treasure%d" % i, TREASURES[i])


func _put(node: Node3D, node_name: String, pos: Vector3, yaw := 0.0) -> void:
	node.name = node_name
	node.position = pos
	node.rotation_degrees.y = yaw
	add_child(node)


func _build_machines() -> void:
	for i in PLATES.size():
		var plate := PlateScript.new()
		_put(plate, "Plate%d" % i, PLATES[i])
		if SkyParts.SKY_NEW["machines"]:
			# Reuse the mesh node driven by the plate's shake, fall and regrow phases.
			for child: Node in plate.get_children():
				if child is MeshInstance3D:
					(child as MeshInstance3D).mesh = SkyParts.court_plate(plate.size, PlateScript.THICKNESS)
					break
	for i in PADS.size():
		var pad := PadScript.new()
		pad.name = "Pad%d" % i
		pad.setup(PADS[i][0], PADS[i][1])
		add_child(pad)
		pads.append(pad)
	for i in WHEELS.size():
		var wheel := WheelScript.new()
		wheel.name = "Wheel%d" % i
		wheel.setup(WHEELS[i], WHEEL_PERIOD)
		add_child(wheel)
		wheels.append(wheel)


# --- Coins --------------------------------------------------------------------------------------

func _place_coins() -> void:
	_line(Vector3(0, 0, 5.4), Vector3(0, 0, 0.6), 4)
	# Coins above a cloud show how high it throws by itself.
	_rise(PADS[0][0], 1.6, 3.6, 3)
	_line(Vector3(0, 4.6, -14), Vector3(0, 4.6, -17), 3)
	_ring(Vector3(-12.4, 1.2, -18.4), 1.6, 4)
	_arc(PADS[1][0], Vector3(0, 5, -36.8), 4)
	_line(Vector3(3.4, 5, -44), Vector3(8, 5, -44), 3)
	_rise(PADS[7][0], 2.0, 7.0, 4)
	_arc(PADS[2][0], PADS[3][0], 3)
	_arc(PADS[3][0], PADS[4][0], 3)
	_arc(PADS[4][0], Vector3(35.4, 9, -44), 3)
	_ring(Vector3(43, 9, -40.6), 1.8, 5)
	_line(Vector3(43, 9, -48.6), Vector3(43, 9, -51), 2)
	_line(WHEELS[0] + Vector3(0, 6.0, 1.6), WHEELS[0] + Vector3(0, 6.0, -1.6), 3)
	_line(Vector3(43, 11.5, -71), Vector3(43, 11.5, -75), 3)
	for plate in PLATES:
		_coins.append(plate + Vector3.UP * 0.8)
	_line(Vector3(20.4, 10.5, -78), Vector3(9, 10.5, -78), 6)
	_line(Vector3(0, 10.5, -83.6), Vector3(0, 10.5, -85.2), 2)
	_arc(PADS[5][0], PADS[6][0], 3)
	_arc(PADS[6][0], Vector3(0, 13, -104.8), 3)
	# The shortcut pays for the skill.
	_rise(PADS[8][0], 2.0, 7.0, 4)
	_line(Vector3(6.8, 11.8, -62.3), Vector3(10.0, 11.8, -62.3), 4)
	_arc(PADS[9][0], Vector3(11.5, 10.5, -77.4), 3)
	_line(Vector3(0, 13, -109), Vector3(0, 13, -113), 3)
	for i in [1, 2]:
		_line(WHEELS[i] + Vector3(0, 6.0, 1.2), WHEELS[i] + Vector3(0, 6.0, -1.2), 2)
	_line(Vector3(-2, 15, -148.6), Vector3(-2, 15, -160), 5)
	_line(Vector3(2, 15, -148.6), Vector3(2, 15, -160), 5)
	_rise(PADS[11][0], 2.0, 7.0, 3)
	var field := CoinFieldScript.new()
	field.name = "Coins"
	add_child(field)
	field.place(_coins)


## Straight up over a cloud.
func _rise(pad: Vector3, from: float, to: float, count: int) -> void:
	for i in count:
		_coins.append(pad + Vector3.UP * lerpf(from, to, i / float(count - 1)))


## Along the flight from a cloud to the next place.
func _arc(from: Vector3, to: Vector3, count: int) -> void:
	for i in count:
		var share := (i + 1.0) / (count + 1.0)
		_coins.append(from.lerp(to, share) + Vector3.UP * (0.7 + 13.0 * share * (1.0 - share)))


## Straight row on the ground.
func _line(from: Vector3, to: Vector3, count: int) -> void:
	for i in count:
		_coins.append(from.lerp(to, i / float(count - 1)) + Vector3.UP * 0.7)


func _ring(center: Vector3, radius: float, count: int) -> void:
	for i in count:
		var angle := TAU * i / count
		_coins.append(center + Vector3(sin(angle) * radius, 0.7, cos(angle) * radius))


# --- Sky, light and background ------------------------------------------------------------------

func _build_sky() -> void:
	var sky_look := ProceduralSkyMaterial.new()
	var clear_air: bool = SkyParts.SKY_NEW["clouds"]
	var horizon := Color("cadbff") if clear_air else Color(1.0, 0.82, 0.72)
	sky_look.sky_top_color = Color(0.36, 0.60, 0.92)
	sky_look.sky_horizon_color = horizon
	sky_look.sky_curve = 0.12
	sky_look.ground_horizon_color = horizon
	sky_look.ground_bottom_color = Color(0.96, 0.78, 0.80)
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.80, 0.94)
	env.ambient_light_energy = 0.52 if clear_air else 0.58
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("c2d4fc") if clear_air else Color(1.0, 0.84, 0.80)
	env.fog_density = 0.00165 if clear_air else 0.0022
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-40, -36, 0)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 0.56 if clear_air else 0.66
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.0
	# One shadow pass, close range: the cheapest setting for phones.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	add_child(sun)


## `far`: not drawn when the middle of the group is farther than this (0 = always drawn).
func _multimesh(node_name: String, mesh: Mesh, places: Array[Transform3D], far := 0.0) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = far
	add_child(node)


## A few long flat clouds near the horizon.
func _build_clouds() -> void:
	var puffs: Array[Transform3D] = []
	for i in 5:
		var angle := _rng.randf() * TAU
		var pos := Vector3(18, _rng.randf_range(50, 95), -85) + Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(190, 230)
		var size := _rng.randf_range(5, 9)
		for k in 3:
			var offset := Vector3((k - 1) * size * 1.4, _rng.randf_range(-0.1, 0.1) * size, _rng.randf_range(-0.4, 0.4) * size)
			var profile := Vector3(1.55, 0.65, 1.0) if SkyParts.SKY_NEW["clouds"] else Vector3(1.9, 0.35, 1.0)
			puffs.append(Parts.at(pos + offset, profile * size * (1.0 if k == 1 else 0.7)))
	var ball := Parts.ball(1.0, 8 if SkyParts.SKY_NEW["clouds"] else 6)
	ball.material = SkyParts.unshaded(Color("efc8de") if SkyParts.SKY_NEW["clouds"] else Color(1.0, 0.88, 0.88))
	_multimesh("Clouds", ball, puffs)


# --- The sea of clouds ------------------------------------------------------------------------------

## Everything around the way that nobody can reach is one mesh without shadows or collision: the sea
## of clouds, small floating towers, and towers of cloud on the horizon.
func _build_world() -> void:
	var pieces: Array[Array] = [[_sea(), &"", Transform3D.IDENTITY]]
	if SkyParts.SKY_NEW["clouds"]:
		_cloud_sea(pieces)
	else:
		_far_towers(pieces)
		_far_castle(pieces)
		_horizon(pieces)
	var world := MeshInstance3D.new()
	world.name = "World"
	world.mesh = Parts.merge(pieces)
	world.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if SkyParts.SKY_NEW["clouds"]:
		var paint := ShaderMaterial.new()
		paint.shader = DistanceShader
		paint.set_shader_parameter("sun_direction", ($Sun as DirectionalLight3D).global_basis.z)
		paint.set_shader_parameter("shade_tint", Color("e2cdf2"))
		paint.set_shader_parameter("light_tint", Color("fff7f6"))
		world.material_override = paint
	add_child(world)


func _cloud_sea(pieces: Array[Array]) -> void:
	var puff := SkyParts.shaded(Parts.ball(1.0, 11), Color("dcbfec"), Color("ffecf2"))
	var middle := Vector3(18, 0, -84)
	# Separate banks rise from the sea around the route, leaving the gaps open under the jumps.
	for i in 8:
		var angle := TAU * (i + 0.4) / 8.0
		var side := Vector3(cos(angle), 0, -sin(angle))
		var inner := i % 2 == 1
		var shelf := middle + Vector3(sin(angle) * (79.0 if inner else 105.0), -22.8,
			cos(angle) * (109.0 if inner else 137.0))
		var wide := 16.0 + 4.0 * sin(i * 1.4)
		for k in 3:
			var offset := side * (k - 1) * wide * 0.91
			var lift := Vector3.UP * (wide * 0.34 if k == 1 else wide * 0.14)
			var puff_size := Vector3(wide, wide * 0.78, wide * 0.92) * (1.0 if k == 1 else 0.72)
			pieces.append([puff, &"", Parts.at(shelf + offset + lift, puff_size)])
	# Distant little keeps sit up in the haze where their silhouettes are readable.
	var stone := Color("bcb4df")
	for shelf: Vector3 in [Vector3(-64, -1, -97), Vector3(82, 2, -121), Vector3(-53, 3, -193), Vector3(74, 6, -200)]:
		pieces.append([SkyParts.shaded(Parts.ball(1.0, 10), Color("a99bc9"), Color("d9c4e5")), &"",
			Parts.at(shelf + Vector3.DOWN * 0.8, Vector3(6.7, 1.65, 4.3))])
		for i in 3:
			var foot := shelf + Vector3((i - 1) * 2.15, 0, 0)
			var high := 3.5 if i == 1 else 2.5
			pieces.append([SkyParts.far_shaft(0.77, 0.93, high, 8, stone), &"", Parts.at(foot + Vector3.UP * high * 0.5)])
			pieces.append([SkyParts.far_shaft(0.0, 1.03, 1.37, 8, Color("cb9fc5") if i == 1 else Color("9da9d8"), false), &"",
				Parts.at(foot + Vector3.UP * (high + 0.685))])


func _sea() -> ArrayMesh:
	var xs := PackedFloat32Array([-420, -260, -170])
	var zs := PackedFloat32Array([-560, -390, -300])
	for i in 19:
		xs.append(-110 + i * 14.6)
	for i in 21:
		zs.append(-245 + i * 15.6)
	xs.append_array([210, 290, 460])
	zs.append_array([120, 200, 380])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z in zs:
		for x in xs:
			var here := sea_height(x, z)
			var slope := Vector3(sea_height(x - 3.0, z) - sea_height(x + 3.0, z), 6.0, sea_height(x, z - 3.0) - sea_height(x, z + 3.0)).normalized()
			verts.append(Vector3(x, here, z))
			normals.append(slope)
			# Lit peach tops, pink valleys.
			var tone := clampf((here + 25.0 - smoothstep(-60.0, -200.0, z) * 9.0) / 11.0, 0.0, 1.0)
			if SkyParts.SKY_NEW["clouds"]:
				var wash := 0.5 + 0.5 * sin(x * 0.019 - z * 0.022)
				colors.append(Color(Color("f6d3ec").lerp(Color("ffe2ef"), wash), Parts.MODEL_ALPHA))
			else:
				colors.append(Color(Color(0.82, 0.46, 0.58).lerp(Color(0.93, 0.59, 0.58), minf(tone * 2.0, 1.0)).lerp(Color(0.97, 0.76, 0.67), maxf(tone * 2.0 - 1.0, 0.0)), 1.0))
	for k in zs.size() - 1:
		for i in xs.size() - 1:
			var a := k * xs.size() + i
			indices.append_array(PackedInt32Array([a, a + 1, a + xs.size() + 1, a, a + xs.size() + 1, a + xs.size()]))
	return SkyParts._colored_mesh(verts, normals, colors, indices)


func _way_distance(pos: Vector3) -> float:
	var nearest := INF
	for key: String in ISLANDS:
		var top: Vector3 = ISLANDS[key][0]
		nearest = minf(nearest, Vector2(top.x - pos.x, top.z - pos.z).length() - maxf(ISLANDS[key][1], ISLANDS[key][2]))
	for entry: Vector3 in [PADS[1][0], PADS[3][0], PADS[6][0], WHEELS[0], WHEELS[1], WHEELS[2], RAMPART[0]]:
		nearest = minf(nearest, Vector2(entry.x - pos.x, entry.z - pos.z).length() - 6.0)
	nearest = minf(nearest, Vector2(Arena.CENTER.x - pos.x, Arena.CENTER.z - pos.z).length() - Arena.RADIUS)
	return nearest


## Small floating islands with a tower or a group of trees, and heads of cloud out of the sea.
func _far_towers(pieces: Array[Array]) -> void:
	var puff := SkyParts.shaded(Parts.ball(1.0, 6), Color(0.86, 0.56, 0.64), Color(0.98, 0.84, 0.80))
	var placed := 0
	for attempt in 500:
		if placed >= 19:
			break
		var x := _rng.randf_range(-80, 115)
		var z := _rng.randf_range(-215, 40)
		var away := _way_distance(Vector3(x, 0, z))
		if away < 13.0 or away > 65.0:
			continue
		placed += 1
		if placed % 2:
			var foot := Vector3(x, sea_height(x, z) + 1.0, z)
			var size := _rng.randf_range(4.5, 9.0)
			for k in 3:
				pieces.append([puff, &"", Parts.at(foot + Vector3((k - 1) * size * 1.0, (0.45 if k == 1 else 0.1) * size, (k % 2) * size * 0.4), Vector3(1.0, 0.8, 1.0) * size * (1.0 if k == 1 else 0.7))])
			continue
		var top := Vector3(x, _rng.randf_range(-4, 9) + smoothstep(-40.0, -160.0, z) * 9.0, z)
		var wide := _rng.randf_range(3.0, 5.5)
		pieces.append([SkyParts.far_shaft(wide, wide * 0.95, 0.9, 10, SkyParts.COURT_LIGHT), &"", Parts.at(top + Vector3.DOWN * 0.45)])
		pieces.append([SkyParts.painted(Parts.cylinder(wide * 0.95, 0.3, wide * 1.7, 10), SkyParts.CLIFF_MID), &"", Parts.at(top + Vector3.DOWN * (0.9 + wide * 0.85))])
		for k in 3:
			var angle := TAU * k / 3.0 + x
			pieces.append([puff, &"", Parts.at(top + Vector3(sin(angle) * wide * 0.8, -2.0, cos(angle) * wide * 0.8), Vector3(1.3, 0.7, 1.3) * wide * 0.5)])
		var high := _rng.randf_range(7, 12)
		var thick := wide * 0.42
		pieces.append([SkyParts.far_shaft(thick, thick * 1.1, high, 8, SkyParts.WALL), &"", Parts.at(top + Vector3.UP * high * 0.5)])
		pieces.append([SkyParts.far_shaft(thick * 1.2, thick * 1.2, 0.8, 8, SkyParts.WALL_LIGHT), &"", Parts.at(top + Vector3.UP * high)])
		pieces.append([SkyParts.far_shaft(0.0, thick * 1.45, thick * 2.4, 8, SkyParts.ROOF if placed % 4 else SkyParts.FLAG), &"", Parts.at(top + Vector3.UP * (high + 0.4 + thick * 1.2))])
		if wide > 4.0:
			pieces.append([SkyParts.far_shaft(0.9, 0.9, high * 0.5, 8, SkyParts.WALL), &"", Parts.at(top + Vector3(wide * 0.6, high * 0.25, 0.6))])
			pieces.append([SkyParts.far_shaft(0.0, 1.3, 1.8, 8, SkyParts.GOLD), &"", Parts.at(top + Vector3(wide * 0.6, high * 0.5 + 0.9, 0.6))])


## Pink castle on a bank of cloud, off to the side of the one the way leads to.
func _far_castle(pieces: Array[Array]) -> void:
	var foot: Vector3 = FAR_CASTLE[0]
	var size: float = FAR_CASTLE[1]
	pieces.append([Parts.model("sky_castle"), &"", Parts.at(foot, Vector3.ONE * size, Vector3(0, FAR_CASTLE[2], 0))])
	var puff := SkyParts.shaded(Parts.ball(1.0, 7), SkyParts.CLOUD_LOW, SkyParts.CLOUD)
	for spot: Array in [[Vector3(-11, -5.6, 3), 6.0], [Vector3(0, -7.6, 4), 8.0], [Vector3(11, -5.8, 2), 6.6], [Vector3(-4, -13, 0), 9.0], [Vector3(7, -13, -1), 8.0]]:
		pieces.append([puff, &"", Parts.at(foot + spot[0] * size, Vector3(1.3, 0.8, 1.0) * spot[1] * size)])


## Heaps of cloud all around, the far row paler.
func _horizon(pieces: Array[Array]) -> void:
	for row in 2:
		var count := 13 if row == 0 else 10
		var low := Color(0.86, 0.52, 0.62) if row == 0 else Color(0.92, 0.62, 0.66)
		var high := Color(0.98, 0.80, 0.74) if row == 0 else Color(0.98, 0.84, 0.78)
		var puff := SkyParts.shaded(Parts.ball(1.0, 7), low, high)
		for i in count:
			var angle := TAU * (i + 0.5 * row) / count + _rng.randf_range(-0.1, 0.1)
			var out := Vector3(sin(angle), 0, cos(angle)) * (190.0 if row == 0 else 260.0)
			var size := _rng.randf_range(15, 25) + row * 8.0
			var foot := Vector3(18, -18, -85) + out
			var side := Vector3(cos(angle), 0, -sin(angle))
			for k in 3:
				pieces.append([puff, &"", Parts.at(foot + side * (k - 1) * size * 0.95 + Vector3.UP * (0.35 * size if k == 1 else 0.0), Vector3.ONE * size * (1.0 if k == 1 else 0.68))])


## A little bright mist that drifts with the wind around the player.
func _build_dust() -> void:
	var grain := Parts.ball(0.04, 4)
	grain.material = SkyParts.unshaded(Color(1.0, 0.93, 0.70))
	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.mesh = grain
	_dust.amount = 16 if SkyParts.SKY_NEW["clouds"] else 26
	_dust.lifetime = 5.0
	_dust.preprocess = 5.0
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(13, 3.0, 13)
	_dust.direction = Vector3(1, 0.1, 0.3)
	_dust.spread = 12.0
	_dust.gravity = Vector3.ZERO
	_dust.initial_velocity_min = 0.8
	_dust.initial_velocity_max = 1.6
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dust)
	_dust.global_position = SPAWN + Vector3.UP * 2.0
