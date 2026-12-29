extends Node3D
## "Mantar Ormanı": a mushroom forest at dusk. Forward is -Z, then +X, -Z, -X, and -Z to the end.
## The Mother Mushroom stands over the end of the way and can be seen from the first step.
## Two things the other levels do not have, each met four times on the way
## (safe, harder, combined, finale):
##   bounce caps - low bounce by themselves, high while jump is held; tilted ones throw forward:
##                 onto the terrace, up to a high cap, up to turning caps, after the gate
##   spin caps   - caps on branches that turn around a post:
##                 over a hollow, two against each other, high above a bounce cap, after the gate
## Beside the way: a wind column up to a crown with a view, and a shortcut from the grove over a
## wind column and a long root to the orange cap, for players who dare to dive into the wind.
## At the end the boss "Homur" (scripts/things/boss.gd) waits in an arena; when it is beaten,
## two mushrooms grow and make the way to the goal. Shelves lead on, round the Mother Mushroom.
## All key positions are in the data block below; every y is the height of the ground there.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const Canopy := preload("res://scripts/levels/forest_canopy.gd")
const LandKit := preload("res://scripts/levels/land_kit.gd")
const CoinFieldScript := preload("res://scripts/things/coin_field.gd")
const ChallengesScript := preload("res://scripts/things/challenges.gd")
const CageScript := preload("res://scripts/things/cage.gd")
const CrateScript := preload("res://scripts/things/crate.gd")
const EnemyScript := preload("res://scripts/things/enemy.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")
const GateScript := preload("res://scripts/things/gate.gd")
const GoalScript := preload("res://scripts/things/goal.gd")
const TreasureScript := preload("res://scripts/things/treasure.gd")
const HintScript := preload("res://scripts/things/hint.gd")
const BounceCapScript := preload("res://scripts/things/bounce_cap.gd")
const SpinCapsScript := preload("res://scripts/things/spin_caps.gd")
const GrowCapScript := preload("res://scripts/things/grow_cap.gd")
const RootGateScript := preload("res://scripts/things/root_gate.gd")
const WindScript := preload("res://scripts/things/wind_column.gd")
const BossScript := preload("res://scripts/things/boss.gd")

# --- Layout data --------------------------------------------------------------------------------

## A fall ends this far below the lowest ground near the player, so nobody falls for seconds.
const FALL_DEPTH := 11.0
const FALL_LOOK_AROUND := 26.0
const FRIENDS_NEEDED := 3
## Cages, enemies, crates and flags farther away than this are not drawn.
const SMALL_THINGS_RANGE := 38.0
## The boss, the exit roots and the goal: seen from the last climb on.
const FINALE_RANGE := 70.0
## Gold, silver, bronze in seconds, from the time of the test bot (tests/f_forest_run.gd): 130 s.
const MEDAL_TIMES: Array[float] = [190.0, 340.0, 585.0]

const SPAWN := Vector3(0, 0, 8)

## Land: centre of the top, x radius, z radius, style (ForestParts.island), colour of a cap.
const ISLANDS := {
	"start": [Vector3(0, 0, 0), 10.0, 12.0, &"earth"],
	"terrace": [Vector3(0, 2, -19.5), 8.5, 6.5, &"stump"],
	"grove": [Vector3(18, 6.8, -38), 7.5, 8.0, &"earth"],
	"hollow": [Vector3(33, 4.9, -38), 9.0, 7.0, &"earth"],
	"clearing": [Vector3(48, 6.8, -38), 7.5, 7.5, &"cap", ForestParts.ORANGE],
	"islet": [Vector3(66.45, 6.8, -38), 3.0, 3.0, &"cap", ForestParts.RED],
	"knoll": [Vector3(48, 8, -79.6), 7.0, 6.2, &"cap", ForestParts.VIOLET],
	"lawn": [Vector3(-7, 15.6, -83.5), 10.0, 9.5, &"earth"],
	"porch": [Vector3(-7, 19, -130.2), 7.0, 5.0, &"stump"],
	"arena": [Vector3(-7, 19.4, -150), 14.6, 14.6, &"stump"],
	"goal": [Vector3(-7, 20.4, -186.6), 6.6, 6.6, &"earth"],
}
## Inlaid stones on the existing landings, stopping before each takeoff edge.
const STONE_TRAILS := {
	"start": [Vector3(0, 0, 7.8), Vector3(0, 0, -7.0), 8, 0.68],
	"terrace": [Vector3(0, 2, -16.9), Vector3(0, 2, -24.8), 6, 0.60],
	"grove": [Vector3(12.0, 6.8, -38), Vector3(24.7, 6.8, -38), 8, 0.67],
	"hollow": [Vector3(25.4, 4.9, -39.6), Vector3(39.9, 4.9, -39.6), 7, 0.53],
	"clearing": [Vector3(42.4, 6.8, -38), Vector3(48, 6.8, -38), 5, 0.50],
	"knoll": [Vector3(48, 8, -75.0), Vector3(48, 8, -79.6), 5, 0.44],
	"lawn": [Vector3(-.6, 15.6, -80), Vector3(-6.5, 15.6, -82.9), 5, 0.53],
	"porch": [Vector3(-7, 19, -126.0), Vector3(-7, 19, -130.0), 5, 0.47],
	"arena": [Vector3(-7, 19.4, -138.1), Vector3(-7, 19.4, -144.4), 5, 0.55],
	"goal": [Vector3(-7, 20.4, -182.0), Vector3(-7, 20.4, -187.0), 5, 0.55],
}
const TURNING_TRAILS: Array[Array] = [
	["clearing", Vector3(48, 6.8, -38.8), Vector3(48, 6.8, -44.5), 5, 0.48],
	["knoll", Vector3(47.6, 8, -79.6), Vector3(42.2, 8, -79.6), 5, 0.46],
	["lawn", Vector3(-7, 15.6, -83.5), Vector3(-7, 15.6, -91.8), 6, 0.60],
	["arena", Vector3(-7, 19.4, -155.5), Vector3(-7, 19.4, -163.3), 6, 0.57],
]
## Giant mushrooms to walk on: centre of the top, radius, colour.
const CAPS: Array[Array] = [
	[Vector3(0, 5.6, -36.6), 3.6, ForestParts.RED],
	[Vector3(7.6, 6.2, -38.4), 2.6, ForestParts.VIOLET],
	[Vector3(17.6, 11.4, -79.6), 3.6, ForestParts.ORANGE],
	[Vector3(18, 12, -59.8), 2.4, ForestParts.RED],
	[Vector3(64.2, 18, -79.6), 3.8, ForestParts.RED],
]
## Wind columns: foot, height the feet reach, radius. The first carries over the edge of the grove
## to the root of the shortcut, the second from the knoll up to the crown.
const WINDS: Array[Array] = [
	[Vector3(18, -4, -54), 13.4, 2.0],
	[Vector3(58.0, 1, -79.6), 19.4, 2.0],
]
## Upper side of the long root of the shortcut.
const ROOT_BRIDGE: Array[Vector3] = [Vector3(18, 11.96, -61.4), Vector3(16.4, 12.7, -66), Vector3(19.2, 12.9, -71), Vector3(17.7, 11.36, -76.8)]
## Bark platform before the arena, with a view of it: middle of its front edge, size, length of the steps.
const DAIS: Array = [Vector3(-7, 19, -132.0), Vector3(7.0, 1.3, 3.2), 1.9]
## The Mother Mushroom: foot of the stem at the height of the goal and collision radius.
const MOTHER: Array = [Vector3(-7, 20.4, -202), 6.0]
## Shelves round its stem: centre of the top, radius.
const SHELVES: Array[Array] = [
	[Vector3(-2.7, 22.0, -195.7), 1.7], [Vector3(0.6, 23.7, -200.2), 1.7], [Vector3(-0.4, 25.4, -205.8), 1.7], [Vector3(-5.4, 27.0, -209.5), 2.3],
]
## Fallen trunks to climb on: both ends of the axis, radius.
const LOGS: Array[Array] = [
	[Vector3(-8.0, 0.6, -6.6), Vector3(-4.6, 0.6, -9.4), 0.75], [Vector3(-13.6, 16.3, -78.2), Vector3(-9.4, 16.3, -75.8), 0.8],
	[Vector3(29.6, 5.6, -42.6), Vector3(26.2, 5.6, -39.8), 0.8],
]
## The tall one in the grove needs the jump after a ground pound.
const POUND_CAP: Array = [Vector3(19, 11.7, -32.4), 1.9, ForestParts.VIOLET]
## Bounce caps: centre of the top, radius, direction a tilted one throws in, stem length.
const BOUNCES: Array[Array] = [
	[Vector3(0, 0.63, -8.8), 2.0, Vector3.ZERO, 0.0],
	[Vector3(0, 1.6, -29.6), 2.2, Vector3.ZERO, 12.0],
	[Vector3(37.4, 7.6, -79.6), 2.2, Vector3.ZERO, 12.0],
	[Vector3(10.8, 11, -79.6), 2.0, Vector3.LEFT, 12.0],
	[Vector3(4.6, 11.6, -79.6), 2.0, Vector3.LEFT, 12.0],
	[Vector3(-7, 15.2, -109.8), 2.3, Vector3.ZERO, 12.0],
]
## Spin caps: centre at the height of the tops, reach, number, radius, seconds per turn, start angle.
## Number 1 and 2 turn like two gear wheels: their caps meet, so the start angles belong together.
const SPINS: Array[Array] = [
	[Vector3(33, 6.8, -38), 4.2, 3, 1.9, 14.0, 0.0],
	[Vector3(48, 6.8, -53), 4.2, 3, 1.8, 13.0, 0.0],
	[Vector3(48, 7.4, -66.2), 4.2, 3, 1.8, -13.0, PI / 3.0],
	[Vector3(28.4, 11.4, -79.6), 3.8, 3, 1.9, 13.0, 0.0],
	[Vector3(-7, 15.6, -100.3), 3.6, 3, 1.8, 12.0, 0.0],
	[Vector3(-7, 19, -118.6), 3.6, 3, 1.9, -12.0, 0.0],
]
const ARENA_RADIUS := 11.5
const ARENA_OPENING := 5.0
## These grow when the boss is beaten: centre of the top, radius, colour.
const GROW_CAPS: Array[Array] = [
	[Vector3(-7, 19.7, -168.9), 3.0, ForestParts.ORANGE],
	[Vector3(-7, 20.0, -175.7), 3.0, ForestParts.VIOLET],
]

## Caged friends: position, yaw in degrees, move needed ("" = on or next to the main path).
const CAGES: Array[Array] = [
	[Vector3(-5, 2, -20.5), 0.0, ""],
	[Vector3(17, 6.8, -43.8), 0.0, ""],
	[Vector3(66.95, 6.8, -38), -90.0, "dive"],
	[Vector3(52, 8, -82), -90.0, ""],
	[Vector3(19, 11.7, -32.2), 180.0, "pound jump"],
]
## Checkpoints: position, yaw of the way forward (0 = -Z, 90 = -X, -90 = +X).
const CHECKPOINTS: Array[Array] = [
	[Vector3(13.6, 6.8, -38), -90.0],
	[Vector3(48, 6.8, -40.4), 0.0],
	[Vector3(47, 8, -78.6), 90.0],
	[Vector3(-4.5, 15.6, -80), 0.0],
	[Vector3(-7, 19, -129.6), 0.0],
]
const GATE := Vector3(-7, 15.6, -89.6)
const GOAL := Vector3(-7, 20.4, -187.6)

## Hidden treasures (ground below them): in the hollow under the turning caps, behind the round
## mushrooms; on the crown above the knoll, up the wind; on the last shelf behind the Mother Mushroom.
const TREASURES: Array[Vector3] = [Vector3(39.5, 4.9, -42), Vector3(66.2, 18, -79.6), Vector3(-5.9, 27, -209.7)]

const CRATES: Array[Vector3] = [
	Vector3(6, 0, 3), Vector3(5.5, 2, -21.5), Vector3(23, 6.8, -41.5), Vector3(33, 4.9, -43),
	Vector3(43, 6.8, -34), Vector3(-13, 15.6, -86),
]
## Enemies: one end of the walk, other end, spiky.
const ENEMIES: Array[Array] = [
	[Vector3(-6, 0, -1), Vector3(-1.5, 0, -1), false],
	[Vector3(1.5, 2, -17), Vector3(6, 2, -17), false],
	[Vector3(20.5, 6.8, -35.5), Vector3(20.5, 6.8, -41), false],
	[Vector3(28, 4.9, -35.4), Vector3(38, 4.9, -35.4), false],
	[Vector3(51.5, 6.8, -35.5), Vector3(51.5, 6.8, -41), true],
	[Vector3(44.5, 8, -77), Vector3(51.5, 8, -77), false],
	[Vector3(-12, 15.6, -84), Vector3(-3, 15.6, -84), false],
	[Vector3(-14, 15.6, -80.6), Vector3(-9.5, 15.6, -80.6), true],
]
## Hints: position, zone size, text. Button names match the touch buttons.
const HINTS: Array[Array] = [
	[Vector3(0, 0, -4.6), Vector3(12, 4, 2), "Zıplayan mantar! Üstüne çık."],
	[Vector3(0, 2, -24), Vector3(12, 4, 2), "Zıpla'yı basılı tut: daha yükseğe!"],
	[Vector3(23.6, 6.8, -38), Vector3(2, 4, 9), "Mantarlar dönüyor! Yaklaşınca bin."],
	[Vector3(17, 6.8, -34.6), Vector3(6, 4, 2.4), "Havada Yuvarlan, yere değince Zıpla!"],
	[Vector3(53.8, 6.8, -38), Vector3(2, 4, 6), "Karşı adaya: havada Vur, ileri atıl!"],
	[Vector3(42.6, 8, -79.6), Vector3(2, 4, 7), "Zıpla'yı basılı tut, dönen mantara kon!"],
	[Vector3(18, 6.8, -43.6), Vector3(7, 4, 2), "Kestirme! Havada Vur, rüzgâra atıl."],
	[Vector3(52.6, 8, -79.6), Vector3(2, 4, 5), "Rüzgâra gir, seni yukarı taşır!"],
]
## Tall mushrooms: foot, size, colour.
const TALLS: Array[Array] = [
	[Vector3(-6.8, 0, 4), 1.25, ForestParts.RED], [Vector3(7.6, 0, -2), 1.0, ForestParts.VIOLET],
	[Vector3(-7.4, 0, -4), 0.9, ForestParts.ORANGE], [Vector3(-6, 2, -16.6), 0.9, ForestParts.VIOLET],
	[Vector3(23.4, 6.8, -34.5), 0.9, ForestParts.RED], [Vector3(13.4, 6.8, -43), 0.8, ForestParts.ORANGE],
	[Vector3(26.5, 4.9, -40.5), 0.7, ForestParts.VIOLET],
	[Vector3(51, 6.8, -32.9), 1.1, ForestParts.ORANGE], [Vector3(42.6, 6.8, -41.2), 0.9, ForestParts.VIOLET],
	[Vector3(47, 8, -84.4), 1.1, ForestParts.RED], [Vector3(53, 8, -77.4), 0.9, ForestParts.VIOLET],
	[Vector3(-15, 15.6, -82.6), 1.2, ForestParts.VIOLET], [Vector3(1, 15.6, -85.5), 1.0, ForestParts.RED],
	[Vector3(-12.4, 19, -131), 0.9, ForestParts.ORANGE], [Vector3(-1.6, 19, -131), 0.9, ForestParts.RED],
	[Vector3(-11.8, 20.4, -188.6), 1.1, ForestParts.VIOLET], [Vector3(-2.2, 20.4, -188.6), 1.1, ForestParts.RED],
]
## Groups of round mushrooms: foot, size, colour.
const TWINS: Array[Array] = [
	[Vector3(5.2, 0, 7.5), 1.0, ForestParts.ORANGE], [Vector3(-4.5, 0, 8.4), 0.8, ForestParts.VIOLET],
	[Vector3(6.6, 2, -18.6), 0.9, ForestParts.RED], [Vector3(38.6, 4.9, -41), 0.9, ForestParts.RED],
	[Vector3(47.4, 6.8, -32.2), 0.9, ForestParts.RED], [Vector3(-13.6, 15.6, -88), 0.9, ForestParts.ORANGE],
	[Vector3(-0.6, 15.6, -88), 0.9, ForestParts.VIOLET], [Vector3(-9.4, 20.4, -191.4), 0.9, ForestParts.ORANGE],
]
const STUMPS: Array[Array] = [
	[Vector3(5.4, 0, -7.6), 0.9], [Vector3(22.6, 6.8, -44), 0.8], [Vector3(-5.4, 0, 1.6), 0.8],
]

## Side areas for the picture tour (tests/f_tour.gd): name, where the player stands, what he looks at.
const TOUR: Array[Array] = [
	["pound_cap", Vector3(14, 6.8, -36), Vector3(19, 6.8, -32)], ["hollow", Vector3(36, 4.9, -36), Vector3(39.5, 4.9, -42)],
	["islet", Vector3(54, 6.8, -38), Vector3(66, 6.8, -38)], ["shortcut", Vector3(18, 6.8, -44), Vector3(18, 6.8, -60)],
	["root", Vector3(18, 12, -60), Vector3(18, 12, -76)], ["crown", Vector3(51, 8, -79.6), Vector3(60, 8, -79.6)],
	["crown_view", Vector3(65.5, 18, -78), Vector3(-7, 18, -160)], ["shelves", Vector3(-3, 20.4, -189), Vector3(-2, 20.4, -200)],
]


## The way through the level, for the tests: [point on the ground, how to get there, what is used].
## "walk" covers running and plain jumps; "bounce" names the bounce caps used in turn, "spin" the
## spin caps; "boss" is the fight.
static func main_path() -> Array[Array]:
	return [
		[SPAWN, "walk"], [Vector3(0, 0, -4), "walk"],
		[Vector3(0, 2, -17), "bounce", [0]], [Vector3(0, 2, -24.6), "walk"],
		[Vector3(0, 5.6, -35.6), "bounce", [1]], [CAPS[1][0], "walk"], [Vector3(13, 6.8, -38), "walk"],
		[Vector3(24, 6.8, -38), "walk"], [Vector3(43, 6.8, -38), "spin", [0]],
		[Vector3(48, 6.8, -39), "walk"], [Vector3(48, 6.8, -44.3), "walk"],
		[Vector3(48, 8, -75), "spin", [1, 2]], [Vector3(46, 8, -79.6), "walk"], [Vector3(42.2, 8, -79.6), "walk"],
		[CAPS[2][0], "bounce spin", [2, 3]], [Vector3(15.2, 11.4, -79.6), "walk"],
		[Vector3(-1, 15.6, -80), "bounce", [3, 4]], [Vector3(-4.5, 15.6, -80), "walk"], [Vector3(-7, 15.6, -84), "walk"], [Vector3(-7, 15.6, -91.8), "walk"],
		[Vector3(-7, 19, -127), "spin bounce spin", [4, 5, 5]],
		[Vector3(-7, 19, -129.4), "walk"], [Vector3(-7, 20.3, -133.4), "walk"], [Vector3(-7, 19.4, -140.5), "walk"],
		[Vector3(-7, 19.4, -150), "boss"], [Vector3(-7, 19.4, -163.4), "walk"],
		[GROW_CAPS[0][0], "walk"], [GROW_CAPS[1][0], "walk"], [Vector3(-7, 20.4, -182), "walk"], [GOAL, "walk"],
	]


# --- Building -----------------------------------------------------------------------------------

var boss: Node3D
var landmark_position: Vector3 = MOTHER[0] + Vector3.UP * 16.0  ## the level intro looks here
var _coins := PackedVector3Array()
var _grounds: Array[Vector3] = []
var _tick := 0


func _ready() -> void:
	Game.friends_needed = FRIENDS_NEEDED
	Game.medal_times = MEDAL_TIMES.duplicate()
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	_build_sky()
	_build_sections()
	_build_things()
	_build_boss()
	_limit_ranges()
	_place_coins()
	_build_world()
	_build_undergrowth()
	_build_far_forest()
	_build_mother()
	_collect_grounds()
	Game.kill_y = _kill_height(SPAWN)
	Game.respawn_requested.connect(_on_respawn)
	ChallengesScript.add_to(self, "forest")


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % 10 == 0 and is_instance_valid(Game.player):
		Game.kill_y = _kill_height(Game.player.global_position)


## Small things far away cost a draw call or more each and are only a few pixels large.
func _limit_ranges() -> void:
	for child in get_children():
		var kind := String(child.name).rstrip("0123456789")
		var far := 0.0
		if kind in ["Cage", "Enemy", "Crate", "Checkpoint"]:
			far = SMALL_THINGS_RANGE
		elif kind in ["Boss", "Exit", "Goal", "Wind"]:
			far = FINALE_RANGE
		if far > 0.0:
			for look: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				# A shorter range set by the thing itself stays.
				if look.visibility_range_end == 0.0 or look.visibility_range_end > far:
					look.visibility_range_end = far


func _collect_grounds() -> void:
	for key: String in ISLANDS:
		_grounds.append(ISLANDS[key][0])
	for entry in CAPS + BOUNCES + SPINS + GROW_CAPS + SHELVES:
		_grounds.append(entry[0])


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


## Each section is one merged mesh, so what is behind the camera is not drawn. Every section costs
## draw calls of its own, so islands that are seen together share one.
func _build_sections() -> void:
	_section("Start", ["start", "terrace", "grove"], [0, 1, 3])
	_section("Hollow", ["hollow", "clearing", "islet"], [])
	_section("Knoll", ["knoll"], [2, 4])
	_section("Finale", ["lawn", "porch", "arena", "goal"], [])
	if ForestParts.FOREST_NEW["land"]:
		Parts.share_shadows(self, [["ForestHollow", "ForestKnoll"]])


func _section(section_name: String, islands: Array, caps: Array) -> void:
	var parts := ForestParts.new(self, "Forest" + section_name)
	parts.pools = Canopy.POOLS
	parts.dapples = Canopy.DAPPLES
	parts.trees = Canopy.TREES[section_name]
	var path := main_path()
	for i in range(1, path.size()):
		parts.route.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	for key: String in islands:
		parts.trail.clear()
		if STONE_TRAILS.has(key):
			var line: Array = STONE_TRAILS[key]
			parts.trail.append(line[0])
			parts.trail.append(line[1])
			for turn in TURNING_TRAILS:
				if turn[0] == key:
					parts.trail.append(turn[1])
					parts.trail.append(turn[2])
			if ForestParts.FOREST_NEW["stones"]:
				parts.stone_trail(line[0], line[1], line[2], line[3])
		parts.callv("island", ISLANDS[key])
		_dress(parts, ISLANDS[key])
	for trail in TURNING_TRAILS:
		if ForestParts.FOREST_NEW["stones"] and trail[0] in islands:
			parts.stone_trail(trail[1], trail[2], trail[3], trail[4])
	for index: int in caps:
		parts.cap(CAPS[index][0], CAPS[index][1], CAPS[index][2])
	match section_name:
		"Start":
			parts.root_arch(Vector3(0, 0, -10.6), 5.4, 8.6)
			_pound_cap(parts)
			parts.root_bridge(ROOT_BRIDGE, 0.75, 14)
		"Hollow":
			# Foot of the turning post, so nobody runs through it.
			parts.shaft(SPINS[0][0] + Vector3.DOWN * 1.9, 0.75, 1.9)
			parts.pond(SPINS[0][0] + Vector3.DOWN * 1.9, 3.4, 2.6)
		"Finale":
			parts.root_arch(Vector3(-7, 15.6, -91.6), 4.6, 6.4)
			parts.arena_wall(ISLANDS.arena[0], ARENA_RADIUS, ARENA_OPENING)
			parts.bark_dais(DAIS[0], DAIS[1], DAIS[2])
			parts.root_arch(DAIS[0] + Vector3(0, 0, -1.6), 4.4, 6.6, 0.7)
			for entry in SHELVES:
				parts.shelf(entry[0], entry[1], ForestParts.VIOLET)
	Canopy.dress(section_name, parts)
	parts.finish()


func _pound_cap(parts: ForestParts) -> void:
	var top: Vector3 = POUND_CAP[0]
	var height := top.y - float(ISLANDS.grove[0].y)
	parts.cap(top, POUND_CAP[1], POUND_CAP[2])
	parts.fat_stem(top + Vector3.DOWN * height, POUND_CAP[1] * ForestParts.CAP_SOLID, height - 0.8)


## Mushrooms and stumps that stand on this island.
func _dress(parts: ForestParts, island: Array) -> void:
	for entry in TALLS:
		if _on_island(entry[0], island):
			parts.tall(entry[0], entry[1], entry[2])
	for entry in TWINS:
		if _on_island(entry[0], island):
			parts.twin(entry[0], entry[1], entry[2])
	for entry in STUMPS:
		if _on_island(entry[0], island):
			parts.stump(entry[0], entry[1])
	for entry in LOGS:
		if _on_island(Vector3(entry[0].x, island[0].y, entry[0].z), island) and absf(entry[0].y - island[0].y) < 1.0:
			parts.log_trunk(entry[0], entry[1], entry[2])


func _on_island(pos: Vector3, island: Array, margin := 1.0) -> bool:
	var top: Vector3 = island[0]
	if absf(pos.y - top.y) > 0.1:
		return false
	return Vector2((pos.x - top.x) / island[1], (pos.z - top.z) / island[2]).length() < margin


func _build_things() -> void:
	for i in CAGES.size():
		var cage := CageScript.new()
		cage.friend_index = i
		_put(cage, "Cage%d" % (i + 1), CAGES[i][0], CAGES[i][1])
	for i in CHECKPOINTS.size():
		var checkpoint := CheckpointScript.new()
		checkpoint.order = i
		_put(checkpoint, "Checkpoint%d" % (i + 1), CHECKPOINTS[i][0], CHECKPOINTS[i][1])
	for i in BOUNCES.size():
		var cap := BounceCapScript.new()
		cap.name = "Bounce%d" % i
		var top: Vector3 = BOUNCES[i][0]
		cap.setup(top, BOUNCES[i][1], BOUNCES[i][2], top.y - ForestParts.floor_height(top.x, top.z) if BOUNCES[i][3] > 0.0 else 0.0)
		add_child(cap)
	for i in WINDS.size():
		var wind := WindScript.new()
		wind.name = "Wind%d" % i
		wind.setup(WINDS[i][0], WINDS[i][1], WINDS[i][2])
		add_child(wind)
	for i in SPINS.size():
		var spin := SpinCapsScript.new()
		spin.name = "Spin%d" % i
		var data: Array = SPINS[i]
		spin.setup(data[0], data[1], data[2], data[3], data[4], data[5])
		# The visual is built synchronously in the new body's _ready().
		ForestParts.reverse_spin = float(data[4]) < 0.0
		add_child(spin)
		ForestParts.reverse_spin = false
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
	_put(GateScript.new(), "Gate", GATE)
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


## The arena: the entrance closes when the fight starts, the exit opens when it is won.
func _build_boss() -> void:
	var center: Vector3 = ISLANDS.arena[0]
	boss = BossScript.new()
	boss.name = "Boss"
	boss.setup(center, ARENA_RADIUS)
	add_child(boss)
	var entrance := RootGateScript.new()
	entrance.closed = false
	_put(entrance, "Entrance", center + Vector3.BACK * (ARENA_RADIUS + 0.9))
	var exit := RootGateScript.new()
	exit.solid = true
	_put(exit, "Exit", center + Vector3.FORWARD * (ARENA_RADIUS + 0.9))
	var caps: Array[Node] = []
	for i in GROW_CAPS.size():
		var cap := GrowCapScript.new()
		cap.name = "Grow%d" % i
		cap.setup(GROW_CAPS[i][0], GROW_CAPS[i][1], GROW_CAPS[i][2])
		add_child(cap)
		caps.append(cap)
	boss.fight_started.connect(entrance.set_closed.bind(true))
	boss.fight_reset.connect(entrance.set_closed.bind(false))
	boss.beaten.connect(func() -> void:
		entrance.set_closed(false)
		exit.set_closed(false)
		Sfx.play(&"gate")
		for i in caps.size():
			caps[i].grow(0.4 + 0.5 * i))


# --- Coins --------------------------------------------------------------------------------------

func _place_coins() -> void:
	# First bounces: a column of coins shows how high each one can throw.
	_line(Vector3(0, 0, 4.5), Vector3(0, 0, -2.5), 4)
	_line(Vector3(0, 1.8, -8.8), Vector3(0, 4.2, -8.8), 3)
	_line(Vector3(0, 2, -19), Vector3(0, 2, -23), 3)
	_line(Vector3(0, 2.8, -29.6), Vector3(0, 5.6, -29.6), 4)
	_ring(CAPS[0][0], 2.2, 4)
	_ring(CAPS[1][0], 1.4, 3)
	_line(Vector3(16, 6.8, -38), Vector3(23, 6.8, -38), 3)
	# Spin caps: coins above the way of the caps.
	_ring(SPINS[0][0], SPINS[0][1], 6)
	_line(Vector3(29, 4.9, -34), Vector3(37, 4.9, -34), 2)
	_line(Vector3(58.6, 8.4, -38), Vector3(61.4, 8.2, -38), 2)
	_ring(ISLANDS.islet[0], 2.0, 3)
	# Shortcut: the wind, the long root. Crown and shelves.
	_line(Vector3(18, 10, -54), Vector3(18, 12.4, -54), 2)
	for t: float in [0.12, 0.38, 0.62, 0.88]:
		_coins.append(ForestParts.bend(ROOT_BRIDGE, 14)[roundi(t * 14)] + Vector3.UP * 0.8)
	_line(Vector3(58, 11, -79.6), Vector3(58, 17, -79.6), 3)
	_ring(CAPS[4][0], 2.4, 4)
	for i in 3:
		_coins.append(SHELVES[i][0] + Vector3.UP * 0.8)
	_ring(SPINS[1][0], SPINS[1][1], 6)
	_ring(SPINS[2][0], SPINS[2][1], 5)
	_line(Vector3(45, 8, -79.6), Vector3(42, 8, -79.6), 2)
	_line(Vector3(37.4, 8.8, -79.6), Vector3(37.4, 11.4, -79.6), 4)
	_ring(SPINS[3][0], SPINS[3][1], 6)
	_ring(CAPS[2][0], 2.2, 3)
	_arc(Vector3(10.8, 11, -79.6), Vector3(4.6, 11.6, -79.6), 3, 2.0)
	_line(Vector3(3.4, 13.4, -79.6), Vector3(1.6, 15.8, -79.6), 2)
	_line(Vector3(-7, 15.6, -83.4), Vector3(-7, 15.6, -87), 3)
	_ring(SPINS[4][0], SPINS[4][1], 6)
	_line(Vector3(-7, 16.4, -109.8), Vector3(-7, 18.8, -109.8), 3)
	_ring(SPINS[5][0], SPINS[5][1], 5)
	# The way to the goal.
	_ring(ISLANDS.goal[0], 4.6, 6)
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
	sky_look.sky_top_color = Color("245750")
	sky_look.sky_horizon_color = Color("6aa892")
	sky_look.ground_horizon_color = Color("6aa892")
	sky_look.ground_bottom_color = Color("31645a")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b2d9c8")
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("6aa892")
	env.fog_density = 0.0038
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-38, 40, 0)
	sun.light_color = Color(1.0, 0.86, 0.70)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.0
	# One shadow pass, close range: the cheapest setting for phones.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	add_child(sun)


# --- Undergrowth --------------------------------------------------------------------------------

## Clusters of small and middle mushrooms and ferns beside the way. All stay below 1 m and have no
## collision. Each island has its own mesh, so that the far ones are not drawn.
func _build_undergrowth() -> void:
	var path := main_path()
	var number := 0
	for key: String in ISLANDS:
		if key == "arena":
			continue
		var island: Array = ISLANDS[key]
		var top: Vector3 = island[0]
		var matt: Array[Array] = []
		var taken: Array[Vector3] = []
		for i in range(1, path.size()):
			var from: Vector3 = path[i - 1][0]
			var to: Vector3 = path[i][0]
			if absf(from.y - top.y) > 0.1 and absf(to.y - top.y) > 0.1:
				continue
			var along := Vector3(to.x - from.x, 0, to.z - from.z)
			var length := along.length()
			if length < 0.5:
				continue
			along /= length
			var across := along.cross(Vector3.UP)
			for k in int(length / 2.2) + 1:
				for side: float in [-1.0, 1.0]:
					number += 1
					var spot := Vector3(from.x, top.y, from.z) + along * (k * 2.2 + 0.9 * sin(number * 2.3)) + across * side * (2.5 + 1.1 * absf(sin(number * 1.7)))
					if taken.size() >= 14 or not _room_for_growth(spot, island, taken):
						continue
					taken.append(spot)
					_cluster(matt, spot, number)
		if matt.is_empty():
			continue
		var node := MeshInstance3D.new()
		node.name = "Undergrowth_" + key
		node.mesh = Parts.merge(matt)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 30.0 + maxf(island[1], island[2])
		add_child(node)


func _room_for_growth(spot: Vector3, island: Array, taken: Array[Vector3]) -> bool:
	if not _on_island(spot, island, 0.84):
		return false
	for other in taken:
		if other.distance_to(spot) < 2.4:
			return false
	var path := main_path()
	for i in range(1, path.size()):
		if Geometry3D.get_closest_point_to_segment(spot, path[i - 1][0], path[i][0]).distance_to(spot) < 2.1:
			return false
	for entry in ENEMIES:
		if Geometry3D.get_closest_point_to_segment(spot, entry[0], entry[1]).distance_to(spot) < 1.5:
			return false
	for entry: Array in CAGES + CHECKPOINTS + TALLS + TWINS + STUMPS:
		if (entry[0] as Vector3).distance_to(spot) < 1.6:
			return false
	for pos: Vector3 in CRATES + TREASURES:
		if pos.distance_to(spot) < 1.5:
			return false
	for entry: Array in BOUNCES + SPINS:
		if (entry[0] as Vector3).distance_to(spot) < 3.0:
			return false
	for entry in LOGS:
		if Geometry3D.get_closest_point_to_segment(spot, entry[0], entry[1]).distance_to(spot) < 1.8:
			return false
	var pound: Vector3 = POUND_CAP[0]
	return Vector2(spot.x - pound.x, spot.z - pound.z).length() > 2.8


## One middle mushroom with smaller ones round it, and a fern beside every second group.
func _cluster(matt: Array[Array], spot: Vector3, number: int) -> void:
	var kind: int = [0, 1, 0, 2, 1, 0, 3][number % 7]
	ForestParts.shroom(matt, spot, 0.72 + 0.24 * absf(sin(number * 3.1)), kind, number * 1.9)
	for i in 2 + number % 2:
		var angle := number * 1.3 + i * 2.2
		var beside := spot + Vector3(sin(angle), 0, cos(angle)) * (0.45 + 0.12 * i)
		ForestParts.shroom(matt, beside, 0.28 + 0.13 * i, kind, angle)
	if number % 2 == 0:
		var angle := number * 0.7
		ForestParts.frond(matt, spot + Vector3(cos(angle), 0, -sin(angle)) * 0.7, 0.55, angle)


# --- The far forest -----------------------------------------------------------------------------

## Trunks, crowns and tall mushrooms far from the way, in three tones that fade into the haze.
## Flat colours, no shadows and no collision; three meshes along the way, so that some are culled.
func _build_far_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1803
	var tones: Array[Color] = [Color("2c5849"), Color("437560"), Color("5a907c")]
	var warm: Array[Color] = [Color("c4573f"), Color("d09c4a"), Color("d9c490")]
	var bands: Array[Array] = [[] as Array[Array], [] as Array[Array], [] as Array[Array]]
	for column in 11:
		for row in 17:
			var x := -90.0 + column * 20.0 + rng.randf_range(-7.0, 7.0)
			var z := -260.0 + row * 20.0 + rng.randf_range(-7.0, 7.0)
			var away := _way_distance(Vector2(x, z))
			# Nothing competes with the Mother Mushroom.
			if away < 15.0 or away > 85.0 or (absf(x + 7.0) < 36.0 and z < -165.0):
				continue
			var step := 0 if away < 30.0 else (1 if away < 52.0 else 2)
			var foot := Vector3(x, ForestParts.floor_height(x, z) - 1.0, z)
			var pieces: Array = bands[clampi(int((z + 260.0) / 110.0), 0, 2)]
			var turn := Vector3(0, rng.randf() * TAU, 0)
			if (column + row) % 3 == 0 and step < 2:
				var height := rng.randf_range(9.0, 17.0)
				var wide := height * rng.randf_range(0.30, 0.40)
				var tint := warm[(column * 2 + row) % 3].lerp(tones[2], 0.18 + 0.27 * step)
				var stem := Color("d9cda6").lerp(tones[2], 0.25 + 0.3 * step)
				pieces.append([ForestParts.turned([[height, 0.0, tint], [height - wide * 0.28, wide * 0.72, tint],
					[height - wide * 0.62, wide, tint.darkened(0.14)], [height - wide * 0.52, wide * 0.18, stem.darkened(0.2)],
					[0.0, wide * 0.24, stem]], 8), &"", Parts.at(foot, Vector3.ONE, turn)])
			else:
				var height := rng.randf_range(20.0, 34.0)
				var wide := rng.randf_range(5.0, 8.5)
				var tone := tones[step]
				var low := tone.lerp(tones[2], 0.4)
				pieces.append([ForestParts.turned([[height, 0.6, tone], [height * 0.45, 0.9, tone], [0.0, 2.0, low]], 5), &"", Parts.at(foot, Vector3.ONE, turn)])
				pieces.append([ForestParts.turned([[height + wide * 0.45, 0.0, tone.lightened(0.07)], [height + wide * 0.12, wide * 0.75, tone],
					[height - wide * 0.06, wide, tone.darkened(0.06)], [height - wide * 0.02, 0.0, tone.darkened(0.2)]], 7), &"", Parts.at(foot, Vector3.ONE, turn)])
	for i in bands.size():
		var pieces: Array[Array] = bands[i]
		if pieces.is_empty():
			continue
		var node := MeshInstance3D.new()
		node.name = "FarForest%d" % i
		node.mesh = ForestParts.join([] as Array[Array], pieces)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


## Metres over the ground from the nearest thing the player can walk on.
func _way_distance(pos: Vector2) -> float:
	var nearest := INF
	for key: String in ISLANDS:
		var top: Vector3 = ISLANDS[key][0]
		nearest = minf(nearest, pos.distance_to(Vector2(top.x, top.z)) - maxf(ISLANDS[key][1], ISLANDS[key][2]))
	for entry: Array in CAPS + BOUNCES + SPINS + WINDS:
		nearest = minf(nearest, pos.distance_to(Vector2(entry[0].x, entry[0].z)) - 4.0)
	return nearest


## The floor, wind markers and shafts share the same draw batches throughout the route.
func _build_world() -> void:
	var matt: Array[Array] = [[_floor_mesh(), &"", Transform3D.IDENTITY]]
	var glow: Array[Array] = []
	_wind_markers(glow)
	var world := MeshInstance3D.new()
	world.name = "World"
	world.mesh = ForestParts.join(matt, glow)
	world.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(world)
	Canopy.shafts(self)


func _wind_markers(glow: Array[Array]) -> void:
	var cyan := Color("88ddc0")
	for entry in WINDS:
		var foot: Vector3 = entry[0]
		var upper: float = entry[1]
		var radius: float = entry[2]
		for step in 2:
			var at := Vector3(foot.x, upper - 2.15 + step * 1.38, foot.z)
			# Three open chevrons on the outside wall point upward.
			var mark := LandKit.Facets.new()
			for i in 3:
				var angle := i * TAU / 3.0 + step * 0.35
				var outward := Vector3(sin(angle), 0, cos(angle))
				var side := outward.cross(Vector3.UP) * 0.48
				var middle := at + outward * (radius + 0.015)
				var apex := middle + Vector3.UP * 0.30
				var inner := apex + Vector3.DOWN * 0.16
				var a := middle - side
				var b := middle + side
				mark.triangle(a, inner, apex, cyan, cyan, cyan)
				mark.triangle(b, apex, inner, cyan, cyan, cyan)
				mark.triangle(a, apex, inner, cyan, cyan, cyan)
				mark.triangle(b, inner, apex, cyan, cyan, cyan)
			glow.append([mark.mesh(), &"", Transform3D.IDENTITY])


func _floor_mesh() -> ArrayMesh:
	var xs := PackedFloat32Array([-400, -220, -140])
	var zs := PackedFloat32Array([-540, -370, -290])
	for i in 15:
		xs.append(-98 + i * 15.0)
	for i in 21:
		zs.append(-245 + i * 15.0)
	xs.append_array([160, 250, 440])
	zs.append_array([110, 190, 380])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z in zs:
		for x in xs:
			var here := ForestParts.floor_height(x, z)
			verts.append(Vector3(x, here, z))
			normals.append(Vector3(ForestParts.floor_height(x - 2.0, z) - ForestParts.floor_height(x + 2.0, z), 4.0, ForestParts.floor_height(x, z - 2.0) - ForestParts.floor_height(x, z + 2.0)).normalized())
			colors.append(Color("214b43").lerp(Color("426c49"), 0.5 + 0.5 * sin(x * 0.11 + z * 0.17)))
			colors[-1].a = Parts.MODEL_ALPHA  # no pattern: far below it would only flicker
	for k in zs.size() - 1:
		for i in xs.size() - 1:
			var a := k * xs.size() + i
			indices.append_array(PackedInt32Array([a, a + 1, a + xs.size() + 1, a, a + xs.size() + 1, a + xs.size()]))
	return Parts._colored_mesh(verts, normals, colors, indices)


## The landmark uses the existing stem centre behind the ring. The roots stay within
## the stem's collision, leaving the last four shelves clear.
func _build_mother() -> void:
	var foot: Vector3 = MOTHER[0]
	var thick: float = MOTHER[1]
	var pair := ForestParts.model_pair("hollow_mother")
	var look := MeshInstance3D.new()
	look.name = "Mother"
	look.position = foot
	if pair[0] != null:
		var skin: ArrayMesh = pair[0]
		var arrays := skin.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var point := points[i] * 2.34
			if point.y < 6.0:
				var flat := Vector2(point.x, point.z).limit_length(5.76)
				point.x = flat.x
				point.z = flat.y
			points[i] = point
		look.mesh = Parts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])
	else:
		look.mesh = ForestParts.giant(35.0, 21.0, 5.7, ForestParts.RED, ForestParts.COLORS[&"stem"], 16)
	var lights: Array[Array] = []
	var frames: Array[Array] = []
	_house(look.mesh, frames, lights)
	# Extend the buried stem to the valley floor without widening its collision.
	var depth := foot.y - ForestParts.floor_height(foot.x, foot.z) + 1.0
	var root := ForestParts.turned([[0.6, 5.46, ForestParts.COLORS[&"stem"]],
		[-0.15, 5.65, ForestParts.COLORS[&"stem_low"]], [-depth * 0.62, 5.75, ForestParts.BARK_LIGHT],
		[-depth, 7.2, ForestParts.MIST]], 16)
	var pieces: Array[Array] = [[look.mesh, &"", Transform3D.IDENTITY], [root, &"", Transform3D.IDENTITY]]
	pieces.append_array(frames)
	look.mesh = ForestParts.join(pieces, lights)
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)
	Parts.camera_mesh(self, look.mesh, look.transform, foot.y + 12.0)
	var body := StaticBody3D.new()
	body.name = "MotherStem"
	body.collision_layer = Game.WORLD
	body.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = thick * 0.97
	shape.height = 34.0
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = 5.0
	body.add_child(node)
	body.position = foot
	add_child(body)


## Somebody lives in the Mother Mushroom: a little door and round windows with cross bars, set on
## the front of the stem (+z) where a ray from outside meets it.
func _house(stem: Mesh, frames: Array[Array], lights: Array[Array]) -> void:
	var solid := stem.generate_triangle_mesh()
	var wood := Color("8a5a37")
	var gold := Color("ffd77a")
	# [turn round the stem, height, radius, is the door]
	for data: Array in [[0.0, 2.4, 1.7, true], [-0.42, 5.2, 0.85, false], [0.36, 7.6, 0.85, false], [-0.10, 10.4, 0.75, false]]:
		var out := Vector3(sin(data[0]), 0, cos(data[0]))
		var high := Vector3.UP * float(data[1])
		var hit := solid.intersect_segment(high + out * 30.0, high)
		if hit.is_empty():
			continue
		var size: float = data[2]
		var at: Vector3 = hit.position
		var face := Parts.at(at + out * 0.12, Vector3.ONE, Vector3(0, data[0], 0))
		var flat := Basis(Vector3.RIGHT, PI / 2)
		var tall := 1.35 if data[3] else 1.0
		frames.append([ForestParts.painted(Parts.cylinder(size, size, 0.5, 12), wood), &"", face * Transform3D(Basis.from_scale(Vector3(1, tall, 1)) * flat, Vector3.ZERO)])
		lights.append([ForestParts.painted(Parts.cylinder(size * 0.74, size * 0.74, 0.5, 12), Color("c98b4a") if data[3] else gold), &"",
			face * Transform3D(Basis.from_scale(Vector3(1, tall, 1)) * flat, Vector3(0, 0, 0.07))])
		if data[3]:
			frames.append([ForestParts.painted(Parts.box(Vector3(0.12, size * 2.1, 0.1)), wood), &"", face.translated_local(Vector3(0, 0, 0.36))])
			lights.append([ForestParts.painted(Parts.box(Vector3(0.2, 0.2, 0.14)), gold), &"", face.translated_local(Vector3(size * 0.42, 0, 0.38))])
			continue
		for bar: Vector3 in [Vector3(0.14, size * 1.6, 0.1), Vector3(size * 1.6, 0.14, 0.1)]:
			frames.append([ForestParts.painted(Parts.box(bar), wood), &"", face.translated_local(Vector3(0, 0, 0.36))])
