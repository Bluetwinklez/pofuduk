extends Node3D
## "Kum Harabeleri": tables of rock and ruins in a sea of dunes. The great sun gate at the far end
## can be seen from the first step; the way leads there: -Z, +X up a ramp, -Z over the old aqueduct,
## -X through the market, and -Z up the temple stairs. Three ideas, each shown in a safe place first:
##   sun stones     - step on one and a door sinks or a bridge rises for a few seconds
##                    (things/sun_switch.gd): a door, a long bridge, a door behind two ball lanes,
##                    then a bridge and a flying stair up to the goal
##   stone balls    - roll along dark grooves (things/ball_lane.gd): across a court, down a ramp with
##                    places to change sides, twice across the yard, then in the temple climb
##   cracked stones - drop away under the player (things/crumble_plate.gd): one after a checkpoint,
##                    three on the aqueduct, four on the shortcut from the oasis to the market
## All key positions are in the data block below; every y is the height of the ground there.

const Parts := preload("res://scripts/level_parts.gd")
const DesertParts := preload("res://scripts/levels/parts_desert.gd")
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
const SwitchScript := preload("res://scripts/things/sun_switch.gd")
const SlabScript := preload("res://scripts/things/rising_slab.gd")
const DoorScript := preload("res://scripts/things/stone_door.gd")
const PlateScript := preload("res://scripts/things/crumble_plate.gd")
const SnowParts := preload("res://scripts/levels/parts_snow.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const BallLaneScript := preload("res://scripts/things/ball_lane.gd")
const DESERT_NEW := DesertParts.DESERT_NEW

# --- Layout data --------------------------------------------------------------------------------

## A fall ends this far below the lowest ground near the player, so nobody falls for seconds.
const FALL_DEPTH := 11.0
const FALL_LOOK_AROUND := 26.0
const FRIENDS_NEEDED := 3
## Cages, enemies, crates and flags farther away than this are not drawn.
const SMALL_THINGS_RANGE := 38.0
const MACHINE_RANGE := 62.0
const PLANT_RANGE := 34.0
## Sections farther away than this are drawn as plain shapes.
const FULL_RANGE := 72.0
## Gold, silver, bronze in seconds, from the time of the test bot (tests/d_desert_run.gd).
const MEDAL_TIMES: Array[float] = [90.0, 160.0, 280.0]

const SPAWN := Vector3(0, 0, 8)

## Sections whose shadow stand-ins are one mesh: they are near the player at the same time.
const SHADOW_GROUPS: Array[Array] = [
	["DesertStart", "DesertCourt", "DesertRamp"], ["DesertOasis", "DesertShortcut", "DesertYard"],
	["DesertAqueduct", "DesertMarket", "DesertFoot"], ["DesertClimb", "DesertStair", "DesertTop"],
]
## Tables of rock: centre of the top, x radius, z radius (DesertParts.outline).
const ISLANDS := {
	"start": [Vector3(0, 0, 0), 10.0, 12.0],
	"court": [Vector3(0, 1, -21), 8.5, 6.5],
	"terrace": [Vector3(0, 1, -44), 8.0, 7.5],
	"oasis": [Vector3(37, 6, -44), 10.5, 10.0],
	"shelf": [Vector3(39.6, 2.6, -31.2), 3.6, 2.4],
	"islet": [Vector3(59.3, 6, -44), 3.2, 3.2],
	"yard": [Vector3(37, 7, -71.8), 9.5, 9.6],
	"market": [Vector3(36.1, 8, -115.1), 11.0, 9.5],
	"foot": [Vector3(14.4, 9, -113.6), 8.0, 8.0],
	"stair": [Vector3(14.4, 14, -162), 8.0, 7.0],
	"top": [Vector3(14.4, 18.6, -199), 18.0, 16.5],
}
## Surface markers only. Gaps in the rows leave the switches, rolling lanes and takeoffs clear.
const TRAIL_STONES := {
	"start": [Vector2(0.0, 6.5), Vector2(0.4, 4.7), Vector2(0.9, 2.8),
		Vector2(0.6, 0.7), Vector2(0.0, -1.6), Vector2(-0.1, -3.9), Vector2(0.15, -8.5), Vector2(0, -10.5)],
	"court": [Vector2(0.1, -15.4), Vector2(-0.2, -16.9), Vector2(0.2, -18.4),
		Vector2(-0.1, -22.6), Vector2(0.2, -24.3), Vector2(0, -26.1)],
	"terrace": [Vector2(0.0, -38.0), Vector2(0.2, -39.7), Vector2(0.6, -41.3),
		Vector2(1.2, -43.0), Vector2(2.9, -44.8), Vector2(4.7, -46.1)],
	"oasis": [Vector2(29.7, -46.7), Vector2(31.8, -47.1), Vector2(33.8, -47.5),
		Vector2(36.0, -48.1), Vector2(37.0, -50.2), Vector2(37.0, -52.4)],
	"yard": [Vector2(36.9, -63.4), Vector2(36.8, -65.6), Vector2(36.9, -70.0),
		Vector2(37.2, -71.7), Vector2(37.0, -75.6), Vector2(37.0, -80.0)],
	"market": [Vector2(35.8, -107.3), Vector2(35.4, -109.3), Vector2(34.6, -111.6),
		Vector2(33.8, -113.2), Vector2(31.5, -113.6), Vector2(29.4, -113.5), Vector2(26.6, -113.6)],
	"foot": [Vector2(21.3, -113.6), Vector2(19.4, -113.6), Vector2(17.6, -114.3),
		Vector2(15.8, -114.8), Vector2(14.4, -115.8), Vector2(14.4, -120.6)],
	"stair": [Vector2(13.5, -155.8), Vector2(12.6, -157.5), Vector2(13.0, -159.7),
		Vector2(14.2, -161.4), Vector2(14.4, -166.2), Vector2(14.3, -168.4)],
	"top": [Vector2(14.4, -184.5), Vector2(14.2, -186.4), Vector2(14.5, -188.5),
		Vector2(14.2, -190.7), Vector2(14.5, -192.6), Vector2(14.4, -194.7)],
}
## Round steps on pillars: centre of the top, radius. All of them belong to the shortcut.
const DRUMS: Array[Array] = [
	[Vector3(26, 6.3, -57), 1.3], [Vector3(23.4, 6.9, -69.7), 1.3], [Vector3(23.4, 7.4, -82.4), 1.3], [Vector3(25, 7.8, -95.1), 1.3],
]
## Cracked stones (3 m wide): the first one, three on the aqueduct, then the shortcut.
const PLATES: Array[Vector3] = [
	Vector3(37, 6.5, -59.65),
	Vector3(37, 7.4, -87.15), Vector3(37, 7.8, -101.1), Vector3(33.6, 8, -104),
	Vector3(24.4, 6.6, -63.4), Vector3(23, 7.2, -76.1), Vector3(24.2, 7.6, -88.8), Vector3(26.6, 8, -101.4),
]
## Wider stones, where a running jump needs the room: index into PLATES -> width.
const PLATE_SIZES := {0: 3.6, 1: 3.6, 2: 3.6}
## Flat stone floors: centre of the top, size.
const FLOORS: Array[Array] = [
	[Vector3(28, 6.03, -44), Vector3(4.2, 1.0, 8.0)],
	[Vector3(14.4, 9, -131.8), Vector3(8.0, 1.0, 3.8)],
	[Vector3(14.4, 14.03, -155), Vector3(8.0, 1.0, 4.2)],
	[Vector3(37, 7.6, -92.85), Vector3(4.2, 1.0, 6.1)],
]
## Arches of the aqueduct that can be walked on, 6 m along X: middle of the top. The last one is a
## dive away from the others.
const BAYS: Array[Vector3] = [Vector3(43.6, 7.6, -91), Vector3(51, 7.6, -91), Vector3(65, 7.6, -91)]
const BAY_SIZE := Vector3(6.0, 0.9, 2.5)
## Ramps: middle of the low edge, middle of the high edge, width, blocks as [share of the way, side]
## (side 1 = right when going up). A block closes the strip between the groove and the low wall, so
## the player has to change sides across the groove.
const RAMPS: Array[Array] = [
	[Vector3(6.2, 1, -44), Vector3(26, 6, -44), 8.0, [[0.38, -1.0], [0.68, 1.0]]],
	[Vector3(14.4, 9, -133.4), Vector3(14.4, 14, -153), 8.0, [[0.30, 1.0], [0.52, -1.0], [0.74, 1.0]]],
]
## Middle of the free strip beside the groove of a ramp.
const RAMP_SIDE := 2.35
## Ball lanes: start on the ground, end, speed, seconds between two balls, start time, bursts at the end.
const LANES: Array[Array] = [
	[Vector3(-5.6, 1, -20.5), Vector3(9.0, 1, -20.5), 5.0, 5.4, 0.0, false],
	[Vector3(26, 6, -44), Vector3(8.18, 1.5, -44), 5.5, 4.8, 1.5, true],
	[Vector3(32.4, 7, -68), Vector3(47, 7, -68), 5.0, 5.0, 0.0, false],
	[Vector3(41.6, 7, -73.6), Vector3(27, 7, -73.6), 5.0, 5.0, 2.5, false],
	[Vector3(11.5, 9, -118), Vector3(22.9, 9, -118), 5.0, 5.0, 1.0, false],
	[Vector3(14.4, 14, -153), Vector3(14.4, 9.5, -135.36), 5.5, 4.4, 0.0, true],
	[Vector3(18.8, 14, -164), Vector3(6, 14, -164), 5.0, 5.0, 3.0, false],
]
## Rising slabs: centre of the top, size (z is the way across).
const SLABS: Array[Array] = [
	[Vector3(0, 1.03, -32), Vector3(3.6, 0.6, 10.2)],
	[Vector3(14.4, 9.03, -125.4), Vector3(3.6, 0.6, 9.2)],
	[Vector3(14.4, 15.2, -171.4), Vector3(3.8, 0.6, 3.6)],
	[Vector3(14.4, 16.5, -175.6), Vector3(3.8, 0.6, 3.6)],
	[Vector3(14.4, 17.8, -179.8), Vector3(3.8, 0.6, 3.6)],
]
## Doors in walls along X: foot of the doorway, length of the wall to the left and right.
const DOORS: Array[Array] = [
	[Vector3(0, 0, -6), 10.7, 10.7],
	[Vector3(37, 7, -78), 10.2, 10.2],
]
## Sun stones: position, seconds, slabs, doors, place where the way is won for good.
const SWITCHES: Array[Array] = [
	[Vector3(3.2, 0, 0.5), 10.0, [], [0], Vector3(0, 0, -9)],
	[Vector3(3.0, 1, -23.6), 9.0, [0], [], Vector3(0, 1, -39)],
	[Vector3(34.2, 7, -64.6), 12.0, [], [1], Vector3(37, 7, -80.2)],
	[Vector3(17, 9, -111.6), 11.0, [1], [], Vector3(14.4, 9, -131.6)],
	[Vector3(10.4, 14, -160.2), 15.0, [2, 3, 4], [], Vector3(14.4, 18.6, -184.6)],
]

## Caged friends: position, yaw in degrees, move needed ("" = on or next to the main path).
const CAGES: Array[Array] = [
	[Vector3(-4.6, 1, -17), 0.0, ""],
	[Vector3(42.6, 6, -49), 0.0, ""],
	[Vector3(33.6, 8, -118.8), 0.0, ""],
	[Vector3(59.9, 6, -44), -90.0, "dive"],
	[Vector3(-4, 5.9, -48), 0.0, "pound jump"],
]
## High blocks that need the jump after a ground pound: foot, size. The second one repeats the
## trick of the first behind a statue at the sun gate.
const POUND_BLOCKS: Array[Array] = [
	[Vector3(-4, 1, -48), Vector3(3.2, 4.9, 3.2)],
	[Vector3(26.4, 18.6, -200.6), Vector3(3.4, 4.9, 3.4)],
]
## Checkpoints: position, yaw of the way forward (0 = -Z, 90 = -X, -90 = +X).
const CHECKPOINTS: Array[Array] = [
	[Vector3(0, 1, -24.2), 0.0],
	[Vector3(1.6, 1, -44), -90.0],
	[Vector3(37, 6, -50.6), 0.0],
	[Vector3(37, 7, -80.3), 0.0],
	[Vector3(19.8, 9, -113.6), 90.0],
	[Vector3(12.4, 14, -158.2), 0.0],
]
const GATE := Vector3(27.2, 8, -113.6)
const GATE_YAW := 90.0
const GOAL := Vector3(14.4, 18.6, -195)
## The great sun gate behind the goal: middle of its front.
const TEMPLE := Vector3(14.4, 18.6, -203)

## Hidden treasures (ground below them): on the shelf under the edge of the oasis, beside the
## waterfall; on the watch tower of the market, over an awning and a roof; on the high block behind
## the right statue of the sun gate.
const TREASURES: Array[Vector3] = [Vector3(42, 2.6, -31.4), Vector3(44.4, 14.2, -112.8), Vector3(26.4, 23.5, -200.8)]
## Watch tower of the market: foot, size.
const TOWER: Array = [Vector3(44.4, 8, -112.8), Vector3(2.8, 6.2, 2.8)]
## Step beside the awning, the start of the climb: foot, size.
const STEP: Array = [Vector3(36.2, 8, -119), Vector3(1.6, 1.2, 1.8)]
## Walls of the hut: foot, size.
const HUT: Array[Array] = [
	[Vector3(32, 6, -39.8), Vector3(4.2, 2.9, 0.6)],
	[Vector3(30.2, 6, -38.4), Vector3(0.6, 2.4, 2.4)],
	[Vector3(33.8, 6, -38.4), Vector3(0.6, 2.7, 2.4)],
]
## Stepped temples in the distance: middle of the front terrace, size, yaw.
const STEPS: Array[Array] = [[Vector3(-34, 7, -84), 1.35, 0.55], [Vector3(78, 9, -40), 1.2, -0.9]]
const POND: Array = [Vector3(39.6, 6, -40.6), 3.3, 2.5]
## Lookout beside the first door: foot and size of the block, then the stairs up to it.
const LOOKOUT: Array[Vector3] = [Vector3(7.4, 0, 5.6), Vector3(4.2, 1.6, 4.4), Vector3(7.4, 0, 0.0), Vector3(7.4, 1.6, 3.4)]

const CRATES: Array[Vector3] = [
	Vector3(8.2, 1.6, 6.6), Vector3(5, 1, -17.6), Vector3(4, 1, -39.6), Vector3(31.6, 6, -50),
	Vector3(66.4, 7.6, -91), Vector3(44.6, 8, -109.2),
]
## Enemies: one end of the walk, other end, spiky.
const ENEMIES: Array[Array] = [
	[Vector3(-7, 0, 3.4), Vector3(-2.5, 0, 3.4), false],
	[Vector3(-6, 1, -41), Vector3(-1.8, 1, -41), false],
	[Vector3(40, 6, -46), Vector3(45, 6, -46), false],
	[Vector3(45, 6, -43.4), Vector3(45, 6, -38.4), true],
	[Vector3(39.4, 7, -65), Vector3(42, 7, -65), false],
	[Vector3(31, 8, -111.6), Vector3(39, 8, -111.6), false],
	[Vector3(10.4, 9, -109.5), Vector3(10.4, 9, -114.5), true],
	[Vector3(10.4, 18.6, -188), Vector3(18.4, 18.6, -188), false],
]
## Hints: position, zone size, text. Button names match the touch buttons.
const HINTS: Array[Array] = [
	[Vector3(0, 0, 4.4), Vector3(14, 4, 2), "Güneş taşına bas, kapı açılsın!"],
	[Vector3(0, 1, -16.2), Vector3(12, 4, 2), "Yuvarlanan taş! Geçsin, sonra koş."],
	[Vector3(0, 1, -24.6), Vector3(12, 4, 2), "Güneş taşı köprüyü kaldırır. Işıklar sönmeden geç!"],
	[Vector3(4.6, 1, -44), Vector3(2, 4, 9), "Koyu yoldan uzak dur, kenardan çık!"],
	[Vector3(43.6, 6, -44), Vector3(2.4, 4, 5), "Karşı adaya: havada Vur, ileri atıl!"],
	[Vector3(-4, 1, -44.6), Vector3(5, 4, 1.6), "Havada Yuvarlan, yere değince Zıpla!"],
	[Vector3(37, 6, -52.4), Vector3(8, 4, 2), "Çatlak taş çöker. Üstünde durma, hemen zıpla!"],
	[Vector3(14.4, 14, -159.4), Vector3(12, 4, 2), "Son güneş taşı: basamaklardan tepeye koş!"],
]
## Broken walls on the edges: from, to, height.
const WALLS: Array[Array] = [
	[Vector3(-9.3, 0, 2.4), Vector3(-9.3, 0, -4.8), 2.6], [Vector3(-7.7, 1, -23.4), Vector3(-7.7, 1, -26.2), 2.2],
	[Vector3(4.2, 1, -51), Vector3(6.2, 1, -51), 2.2], [Vector3(30.4, 6, -35.4), Vector3(35.4, 6, -35.0), 1.8],
	[Vector3(44.6, 7, -64), Vector3(44.6, 7, -66.2), 2.4], [Vector3(28.6, 7, -66), Vector3(28.6, 7, -71.4), 2.4],
	[Vector3(6.9, 9, -109), Vector3(6.9, 9, -116.4), 2.6], [Vector3(20.9, 14, -156.8), Vector3(20.9, 14, -161), 2.2],
	[Vector3(-2.6, 18.6, -190), Vector3(-2.6, 18.6, -202), 3.0],
]
## Ruins and plants: kind (parts_desert.gd, thing()), foot, size, yaw.
const RUINS: Array[Array] = [
	["palm", Vector3(-7.6, 0, -2.8), 1.1, 0.6], ["palm", Vector3(4.2, 0, 10), 1.2, 2.6], ["cactus", Vector3(-4.4, 0, 10.4), 1.0, 0.4],
	["stall", Vector3(-7.3, 0, 7.6), 1.0, PI / 2], ["pot", Vector3(-4.9, 0, 6.2), 1.0, 0.0], ["pot", Vector3(-5.2, 0, 5.4), 0.8, 1.0],
	["banner", Vector3(-3.6, 0, -4.9), 1.0, 0.0], ["banner", Vector3(3.2, 0, -4.9), 1.0, 0.0],
	["column", Vector3(-4.6, 0, -9), 0.9, 0.0], ["column", Vector3(4.6, 0, -9), 0.9, 0.0], ["stub", Vector3(7.8, 0, -10), 0.9, 0.0],
	["arch", Vector3(0, 1, -25.6), 1.3, 0.0], ["fennec", Vector3(6.4, 1, -24.8), 0.42, 0.0], ["column", Vector3(6.8, 1, -17), 0.8, 0.0],
	["palm", Vector3(6, 1, -49.2), 1.1, 3.4], ["stub", Vector3(6.4, 1, -39.2), 0.9, 0.0], ["column", Vector3(-6.2, 1, -39.2), 0.9, 0.0],
	["palm", Vector3(43.8, 6, -38), 1.25, 2.9], ["palm", Vector3(36.4, 6, -36.4), 1.1, 1.8], ["palm", Vector3(34.9, 6, -42), 0.95, 0.2],
	["palm", Vector3(45.6, 6, -37.4), 1.05, 0.9], ["palm", Vector3(29, 6, -36.6), 1.0, 2.2], ["pot", Vector3(35.2, 6, -51.6), 0.9, 0.0],
	["cactus", Vector3(43, 6, -52), 1.0, 2.0], ["rock", Vector3(46, 6, -49), 1.1, 0.0], ["banner", Vector3(29.8, 6, -52), 1.0, 0.0],
	["cactus", Vector3(60.1, 6, -42), 0.8, 0.8], ["pot", Vector3(37.4, 2.6, -31.2), 0.8, 0.0],
	["column", Vector3(29.8, 7, -76.4), 0.9, 0.0], ["cactus", Vector3(44.6, 7, -70.8), 1.0, 0.7], ["pot", Vector3(43.3, 7, -66.2), 1.0, 0.0],
	["banner", Vector3(33.4, 7, -76.9), 1.0, 0.0], ["banner", Vector3(40.2, 7, -76.9), 1.0, 0.0], ["column", Vector3(44.4, 7, -76.2), 0.9, 0.0],
	["stall", Vector3(31.4, 8, -108.6), 1.0, PI], ["stall", Vector3(41.4, 8, -109.2), 1.0, PI], ["stall", Vector3(39.2, 8, -118.6), 1.0, 0.0],
	["house", Vector3(44.4, 8, -118.6), 1.0, -PI / 2], ["house", Vector3(28.9, 8, -120.4), 1.0, 0.3],
	["palm", Vector3(37.2, 8, -122.6), 1.1, 1.0], ["pot", Vector3(35.6, 8, -121.6), 1.0, 0.0], ["pot", Vector3(34.6, 8, -122.2), 0.8, 0.0],
	["palm", Vector3(8.4, 9, -120), 1.2, 0.8], ["column", Vector3(12.4, 9, -107), 0.9, 0.0], ["column", Vector3(19.6, 9, -107), 0.9, 0.0],
	["arch", Vector3(14.4, 14, -166.6), 1.3, 0.0], ["pot", Vector3(18.4, 14, -159), 1.0, 0.0], ["stub", Vector3(8.2, 14, -157), 0.9, 0.0],
	["fennec", Vector3(3.6, 18.6, -193.4), 0.9, 0.25], ["fennec", Vector3(25.2, 18.6, -193.4), 0.9, -0.25],
	["palm", Vector3(-0.6, 18.6, -186.6), 1.2, 2.7], ["palm", Vector3(29.4, 18.6, -186.6), 1.2, 0.4], ["pot", Vector3(7.6, 18.6, -201.2), 1.0, 0.0],
	["pot", Vector3(6.4, 18.6, -201.6), 0.8, 0.0], ["banner", Vector3(10.4, 18.6, -184.4), 1.0, 0.0], ["banner", Vector3(17.6, 18.6, -184.4), 1.0, 0.0],
	["column", Vector3(9.4, 18.6, -190.6), 1.0, 0.0], ["column", Vector3(19.4, 18.6, -190.6), 1.0, 0.0], ["column", Vector3(9.4, 18.6, -198), 1.15, 0.0], ["column", Vector3(19.4, 18.6, -198), 1.15, 0.0],
]

## Side areas for the picture tour (tests/d_tour.gd): name, where the player stands, what he looks at.
const TOUR: Array[Array] = [
	["high_block", Vector3(1.6, 1, -42), Vector3(-4, 1, -48)], ["waterfall", Vector3(38, 2.6, -29.6), Vector3(41, 2.6, -34)],
	["islet", Vector3(45, 6, -44), Vector3(59, 6, -44)], ["rooftops", Vector3(36, 8, -112), Vector3(44, 8, -117)],
	["shortcut", Vector3(28, 6, -51.5), Vector3(24.4, 6.6, -63)], ["aqueduct", Vector3(37, 7.6, -91), Vector3(51, 7.6, -91)],
	["behind_statue", Vector3(23, 18.6, -197), Vector3(27, 18.6, -201)], ["lookout", Vector3(7.4, 1.6, 6), Vector3(12, 1.6, -40)],
]


## Point on a ramp: share of the way up, side as in RAMPS (0 = in the groove).
static func ramp_point(index: int, share: float, side: float) -> Vector3:
	var from: Vector3 = RAMPS[index][0]
	var to: Vector3 = RAMPS[index][1]
	var right := (to - from).normalized().cross(Vector3.UP).normalized()
	return from.lerp(to, share) + right * side * RAMP_SIDE


## The way through the level, for the tests: [point on the ground, how to get there, what is used].
## "walk" covers running and plain jumps, "press" ends on a sun stone, "slab" goes over the named
## rising slabs. Ball lanes are crossed wherever a leg goes through one.
static func main_path() -> Array[Array]:
	return [
		[SPAWN, "walk"], [SWITCHES[0][0], "press", [0]], [Vector3(0, 0, -3.6), "walk"], [Vector3(0, 0, -9), "walk"],
		[Vector3(0, 0, -11), "walk"], [Vector3(0, 1, -17.4), "walk"], [Vector3(0, 1, -23.6), "walk"],
		[SWITCHES[1][0], "press", [1]], [Vector3(0, 1, -26), "walk"], [Vector3(0, 1, -39), "slab", [0]],
		[Vector3(1.6, 1, -44), "walk"], [ramp_point(0, 0.08, 1.0), "walk"], [ramp_point(0, 0.53, 1.0), "walk"],
		[ramp_point(0, 0.53, -1.0), "walk"], [ramp_point(0, 1.0, -1.0), "walk"], [Vector3(31.4, 6, -46.6), "walk"],
		[Vector3(37, 6, -48.6), "walk"], [Vector3(37, 6, -53.2), "walk"], [PLATES[0], "walk"], [Vector3(37, 7, -63.4), "walk"],
		[SWITCHES[2][0], "press", [2]], [Vector3(37, 7, -65.8), "walk"], [Vector3(37, 7, -70.8), "walk"], [Vector3(37, 7, -76), "walk"],
		[Vector3(37, 7, -80.2), "walk"], [PLATES[1], "walk"], [Vector3(37, 7.6, -91.6), "walk"], [PLATES[2], "walk"], [PLATES[3], "walk"],
		[Vector3(35.8, 8, -107.4), "walk"], [Vector3(34.4, 8, -113.6), "walk"], [Vector3(26.4, 8, -113.6), "walk"],
		[Vector3(20.6, 9, -113.6), "walk"], [SWITCHES[3][0], "press", [3]], [Vector3(14.4, 9, -115.6), "walk"], [Vector3(14.4, 9, -120.6), "walk"],
		[Vector3(14.4, 9, -131.2), "slab", [1]], [ramp_point(1, 0.06, -1.0), "walk"], [ramp_point(1, 0.41, -1.0), "walk"],
		[ramp_point(1, 0.41, 1.0), "walk"], [ramp_point(1, 0.63, 1.0), "walk"], [ramp_point(1, 0.63, -1.0), "walk"],
		[ramp_point(1, 1.0, -1.0), "walk"], [Vector3(12, 14, -158), "walk"], [SWITCHES[4][0], "press", [4]],
		[Vector3(14.4, 14, -161.4), "walk"], [Vector3(14.4, 14, -168), "walk"], [Vector3(14.4, 18.6, -184.6), "slab", [2, 3, 4]], [GOAL, "walk"],
	]


## The shortcut from the oasis to the market, stone by stone.
static func shortcut() -> Array[Vector3]:
	return [Vector3(28.2, 6, -50.6), DRUMS[0][0], PLATES[4], DRUMS[1][0], PLATES[5], DRUMS[2][0], PLATES[6], DRUMS[3][0], PLATES[7], Vector3(27.6, 8, -108.6)]


## Height of the dune sea far below: it climbs with the way, so the cliffs never get endless.
static func dune_height(x: float, z: float) -> float:
	var base := lerpf(-20.0, 1.0, smoothstep(-50.0, -215.0, z))
	var crest := 1.0 - absf(sin(x * 0.045 + 0.6 * sin(z * 0.03) + 0.4))
	return base + crest * 4.2 + 1.2 * sin(x * 0.09 + z * 0.07)


# --- Building -----------------------------------------------------------------------------------

var switches: Array[Node3D] = []
var lanes: Array[Node3D] = []
var slabs: Array[Node3D] = []
var doors: Array[Node3D] = []
var _coins := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _grounds: Array[Vector3] = []
var _dust: CPUParticles3D
var _tick := 0


func _ready() -> void:
	_rng.seed = 20261225
	Game.friends_needed = FRIENDS_NEEDED
	Game.medal_times = MEDAL_TIMES.duplicate()
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	_build_sky()
	_build_sections()
	_build_things()
	_build_machines()
	_limit_ranges()
	_place_coins()
	_scatter_plants()
	if not DESERT_NEW.far:
		_build_clouds()
	_build_world()
	if not DESERT_NEW.far:
		_build_dust()
	_collect_grounds()
	Game.kill_y = _kill_height(SPAWN)
	Game.respawn_requested.connect(_on_respawn)
	ChallengesScript.add_to(self, "desert")


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % 10 == 0 and is_instance_valid(Game.player):
		Game.kill_y = _kill_height(Game.player.global_position)


func _process(_delta: float) -> void:
	if is_instance_valid(_dust) and is_instance_valid(Game.player):
		_dust.global_position = Game.player.global_position + Vector3.UP * 2.0


## Small things far away cost a draw call or more each and are only a few pixels large.
func _limit_ranges() -> void:
	for child in get_children():
		var kind := String(child.name).rstrip("0123456789")
		var far := 0.0
		if kind in ["Cage", "Enemy", "Crate", "Checkpoint", "Switch"]:
			far = SMALL_THINGS_RANGE
		elif kind in ["Balls", "Slab", "Door", "Goal", "Plate"]:
			far = MACHINE_RANGE
		if far > 0.0:
			for look: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				# A shorter range set by the thing itself stays.
				if look.visibility_range_end == 0.0 or look.visibility_range_end > far:
					look.visibility_range_end = far


func _collect_grounds() -> void:
	for key: String in ISLANDS:
		_grounds.append(ISLANDS[key][0])
	for entry in DRUMS + SLABS + FLOORS:
		_grounds.append(entry[0])
	_grounds.append_array(PLATES)
	_grounds.append_array(BAYS)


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


## Each section is one merged mesh, so what is behind the camera is not drawn. The numbers are
## indices into DRUMS, FLOORS, RAMPS, LANES and DOORS.
func _build_sections() -> void:
	_section("Start", ["start"], [], [], [], [], [0])
	_section("Court", ["court", "terrace"], [], [], [], [0], [])
	_section("Ramp", [], [], [0], [0], [1], [])
	_section("Oasis", ["oasis", "shelf"], [], [], [], [], [])
	_section("Shortcut", ["islet"], [0, 1, 2, 3], [], [], [], [])
	_section("Yard", ["yard"], [], [], [], [2, 3], [1])
	_section("Aqueduct", [], [], [3], [], [], [])
	_section("Market", ["market"], [], [], [], [], [])
	_section("Foot", ["foot"], [], [], [], [4], [])
	_section("Climb", [], [], [1, 2], [1], [5], [])
	_section("Stair", ["stair"], [], [], [], [6], [])
	_section("Top", ["top"], [], [], [], [], [])
	DesertParts.share_shadows(self, SHADOW_GROUPS)


# Visual overrides at existing collision anchors. Each entry keeps its original kind.
const DESERT_DRESSING := {
	Vector3(4.2, 0, 10): "palm_small",
	Vector3(-0.6, 18.6, -186.6): "palm",
	Vector3(29.4, 18.6, -186.6): "palm",
	Vector3(41.4, 8, -109.2): "canopy",
	Vector3(-5.2, 0, 5.4): "pots",
	Vector3(43.3, 7, -66.2): "pots",
	Vector3(7.6, 18.6, -201.2): "pots",
	Vector3(8.2, 14, -157): "columns",
}


func _section(section_name: String, islands: Array, drums: Array, floors: Array, ramps: Array, own_lanes: Array, walls: Array) -> void:
	var parts := DesertParts.new(self, "Desert" + section_name)
	var path := main_path()
	for i in range(1, path.size()):
		parts.route.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	var clear: Array[Vector3] = []
	for entry in SWITCHES:
		clear.append(entry[0])
	for key: String in islands:
		var top: Vector3 = ISLANDS[key][0]
		parts.island(top, ISLANDS[key][1], ISLANDS[key][2], dune_height(top.x, top.z))
		if DESERT_NEW.trail:
			if TRAIL_STONES.has(key):
				var direction := Vector3.FORWARD
				if key == "oasis":
					direction = Vector3.RIGHT
				elif key == "foot":
					direction = Vector3.LEFT
				parts.desert_trail(top, TRAIL_STONES[key], direction)
			_edge(parts, key, false)
		else:
			parts.pave(top, ISLANDS[key][1], ISLANDS[key][2], clear)
			_edge(parts, key, true)
		for entry in RUINS:
			if _on_island(entry[1], ISLANDS[key]):
				parts.desert_dress = DESERT_DRESSING.get(entry[1], "")
				parts.thing(entry[0], entry[1], entry[2], entry[3])
		for entry in WALLS:
			if _on_island(entry[0], ISLANDS[key]):
				parts.ruin_wall(entry[0], entry[1], entry[2])
	for index: int in drums:
		parts.drum_step(DRUMS[index][0], DRUMS[index][1])
	for index: int in floors:
		parts.floor_slab(FLOORS[index][0], FLOORS[index][1])
	for index: int in ramps:
		var data: Array = RAMPS[index]
		parts.ramp(data[0], data[1], data[2])
		for block: Array in data[3]:
			_ramp_block(parts, index, block[0], block[1])
	for index: int in own_lanes:
		parts.lane(LANES[index][0], LANES[index][1], LANES[index][5])
	for index: int in walls:
		parts.door_wall(DOORS[index][0], DOORS[index][1], DOORS[index][2])
	match section_name:
		"Start":
			_block(parts, LOOKOUT[0], LOOKOUT[1])
			parts.stairs(LOOKOUT[2], LOOKOUT[3], 2.4)
		"Court":
			_block(parts, POUND_BLOCKS[0][0], POUND_BLOCKS[0][1])
		"Oasis":
			parts.pond(POND[0], POND[1], POND[2])
			parts.waterfall(POND[0] + Vector3.BACK * 2.3, Vector3(39.6, 6, -33.8), Vector3(39.6, 2.6, -33.7), 1.8)
			for wall in HUT:
				parts.stone(wall[0], wall[1], DesertParts.STONE_LIGHT)
				if wall[1].x > 3.0:
					parts.hut_course(wall[0], wall[1])
				parts.paint(Parts.box(Vector3(wall[1].x + 0.12, 0.4, wall[1].z + 0.12)), DesertParts.STONE_LOW, Parts.at(wall[0] + Vector3.UP * 0.2))
		"Aqueduct":
			parts.prop("desert_bay", Parts.at(FLOORS[3][0] + Vector3.DOWN, Vector3(0.62, 2.0, 1.2), Vector3(0, PI / 2, 0)))
			for bay in BAYS:
				parts.solid_box(bay + Vector3.DOWN * BAY_SIZE.y * 0.5, BAY_SIZE)
				var arch: ArrayMesh = Parts.model("desert3_arch")
				if arch != null and bay != BAYS[1]:
					parts.paint(Parts.box(BAY_SIZE), DesertParts.STONE_LIGHT, Parts.at(bay + Vector3.DOWN * 0.45))
					parts._look(arch, &"", Parts.at(bay + Vector3.DOWN * 10.0, Vector3(0.84, 1.0, 1.0)))
				else:
					parts.prop("desert_bay", Parts.at(bay, Vector3(1, 2.0, 1)))
				parts._cast(Parts.box(BAY_SIZE), Parts.at(bay + Vector3.DOWN * 0.5))
		"Market":
			if DESERT_NEW.market:
				parts.desert_block(TOWER[0], TOWER[1], true)
			else:
				_block(parts, TOWER[0], TOWER[1])
			_block(parts, STEP[0], STEP[1])
		"Top":
			_block(parts, POUND_BLOCKS[1][0], POUND_BLOCKS[1][1])
			_build_temple(parts)
	# Plaster courts at the set pieces: under each sun stone, before the doors and at the temple.
	for entry in SWITCHES:
		for key: String in islands:
			if _on_island(entry[0], ISLANDS[key]):
				parts.court(entry[0], Vector2(2.5, 0.0))
	match section_name:
		"Start":
			parts.court(Vector3(0, 0, -4.2), Vector2(7.0, 3.2))
		"Yard":
			parts.court(Vector3(37, 7, -76.2), Vector2(7.0, 3.0))
		"Top":
			parts.court(Vector3(14.4, 18.6, -194.5), Vector2(11.0, 15.0))
	if DESERT_NEW.machines:
		_sun_inlays(parts, section_name)
	if section_name in ["Yard", "Market", "Foot", "Stair", "Top"]:
		parts.finish_far(FULL_RANGE)
	else:
		parts.finish()


## Low red stones (only with `kerb`) along both sides of the way over this table of rock, here and there a plant
## behind them. All of it is only to look at, and it leaves out everything that
## stands, rolls or walks there and the rim where a jump lands.
func _edge(parts: DesertParts, key: String, kerb: bool) -> void:
	if key in ["shelf", "islet"]:
		return
	var top: Vector3 = ISLANDS[key][0]
	var free := func(spot: Vector3) -> bool: return _on_island(spot, ISLANDS[key], 0.86) and _edge_free(spot, 1.7)
	var places := SnowParts.edge_places(parts.route, top.y, free)
	var blocks: Array[Array] = []
	# A stone is missing here and there.
	for i in places.size():
		if i % 6 != 4:
			blocks.append(places[i])
	if blocks.is_empty():
		return
	if kerb:
		parts._look(SnowParts.edge_mesh(blocks, [DesertParts.STONE_LOW.lightened(0.06), DesertParts.STONE.darkened(0.04)] as Array[Color], DesertParts.STONE.lightened(0.08)), &"", Transform3D.IDENTITY)
	for i in blocks.size():
		var here: Vector3 = blocks[i][0]
		var nearest := here
		var least := INF
		for leg in parts.route:
			if absf(leg[0].y - top.y) < 0.15 or absf(leg[1].y - top.y) < 0.15:
				var on := Geometry3D.get_closest_point_to_segment(here, Vector3(leg[0].x, here.y, leg[0].z), Vector3(leg[1].x, here.y, leg[1].z))
				if on.distance_to(here) < least:
					least = on.distance_to(here)
					nearest = on
		var spot := here + (here - nearest).normalized() * 1.35
		if not _on_island(spot, ISLANDS[key], 0.88) or not _edge_free(spot, 1.9) or i % 3 == 2:
			continue
		if parts.route.any(func(leg: PackedVector3Array) -> bool: return Geometry3D.get_closest_point_to_segment(spot, leg[0], leg[1]).distance_to(spot) < 3.4):
			continue
		if i % 5 == 0 and least > 2.3 and _edge_free(spot, 2.6):
			parts.agave(spot, 0.82, Color("5e8f4a"))


func _edge_free(spot: Vector3, room: float) -> bool:
	for line: Array in LANES + ENEMIES + WALLS:
		if absf(line[0].y - spot.y) < 0.6 and SnowParts.off_line(spot, line[0], line[1]) < room + 0.4:
			return false
	for door in DOORS:
		if absf(door[0].y - spot.y) < 0.3 and absf(door[0].z - spot.z) < 1.6:
			return false
	var taken: Array[Vector3] = [GATE, GOAL, TOWER[0], STEP[0]]
	for list: Array in [CAGES, CHECKPOINTS, SWITCHES, HUT]:
		for entry: Array in list:
			taken.append(entry[0])
	for entry in RUINS:
		taken.append(entry[1])
	taken.append_array(CRATES)
	for place in taken:
		if absf(place.y - spot.y) < 0.6 and Vector2(place.x - spot.x, place.z - spot.z).length() < room:
			return false
	# Room for larger things: floors, the ends of slabs and ramps, blocks and the pond.
	for box: Array in FLOORS + POUND_BLOCKS + SLABS + [[LOOKOUT[0], LOOKOUT[1]], [LOOKOUT[2], Vector3(3, 1, 7)], [POND[0], Vector3(7.4, 1, 8)]]:
		if absf(box[0].y - spot.y) < 0.7 and absf(box[0].x - spot.x) < box[1].x * 0.5 + 0.9 and absf(box[0].z - spot.z) < box[1].z * 0.5 + 1.6:
			return false
	return true


func _sun_inlays(parts: DesertParts, section: String) -> void:
	# Leave the two crossing lanes visible. The moving decks carry their own stripes.
	var runs: Array[Array] = []
	match section:
		"Start":
			runs.append([SWITCHES[0][0], DOORS[0][0]])
		"Court":
			runs.append([SWITCHES[1][0], Vector3(0, 1, -26.9)])
		"Yard":
			runs.append([SWITCHES[2][0], Vector3(37, 7, -66.75)])
			runs.append([Vector3(37, 7, -69.25), Vector3(37, 7, -72.35)])
			runs.append([Vector3(37, 7, -74.85), DOORS[1][0]])
		"Foot":
			runs.append([SWITCHES[3][0], Vector3(14.4, 9, -116.75)])
			runs.append([Vector3(14.4, 9, -119.25), Vector3(14.4, 9, -120.8)])
		"Stair":
			runs.append([SWITCHES[4][0], Vector3(14.4, 14, -162.75)])
			runs.append([Vector3(14.4, 14, -165.25), Vector3(14.4, 14, -169.6)])
	if not runs.is_empty():
		parts.sun_tiles(runs)


## The sun temple is a node of its own without a range or fog: the landmark keeps its terracotta
## and gold from the first step on.
func _build_temple(parts: DesertParts) -> void:
	var look := MeshInstance3D.new()
	look.name = "SunGate"
	var temple: ArrayMesh = Parts.model("desert3_temple") if DESERT_NEW.temple else null
	if temple != null:
		# A copy: the loaded model is shared.
		look.mesh = temple.duplicate()
		var clear := StandardMaterial3D.new()
		clear.vertex_color_use_as_albedo = true
		clear.vertex_color_is_srgb = true
		clear.albedo_color = Color(0.96, 0.93, 0.92)
		clear.roughness = 1.0
		clear.metallic_specular = 0.0
		clear.disable_fog = true
		look.mesh.surface_set_material(0, clear)
	else:
		look.mesh = ForestParts.model_mesh("desert_temple")
	look.position = TEMPLE
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)
	if temple != null:
		_temple_solids(parts, temple)
		return
	parts.solid_box(TEMPLE + Vector3(0, 6, -3.2), Vector3(16, 12, 3.4))
	for side: float in [-1.0, 1.0]:
		parts.solid_box(TEMPLE + Vector3(side * 11.5, 10, -4), Vector3(10, 20, 8.4))


## The drawn temple: a hull round each of its five sloped tiers, boxes [from, to] in its own space
## for the steps, cheeks and pilasters. The dark doorway in the lowest tier stays closed.
func _temple_solids(parts: DesertParts, temple: Mesh) -> void:
	for piece: PackedVector3Array in Parts.mesh_parts(temple):
		var bounds := AABB(piece[0], Vector3.ZERO)
		for point in piece:
			bounds = bounds.expand(point)
		if bounds.size.x < 13.0 or bounds.size.y < 2.0 or bounds.size.y > 5.5:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = Transform3D(Basis.IDENTITY, TEMPLE) * piece
		parts._add_shape(shape, Vector3.ZERO)
	var boxes: Array[Array] = []
	# Five steps up to the doorway.
	var tops: Array[float] = [0.52, 1.06, 1.6, 2.14, 2.68]
	var fronts: Array[float] = [2.4, 1.95, 1.5, 1.05, 0.7]
	for i in 5:
		boxes.append([Vector3(-3.6, 0, 0), Vector3(3.6, tops[i], fronts[i])])
	for side: float in [-1.0, 1.0]:
		# The cheeks of the stair and the pilasters.
		boxes.append([Vector3(side * 2.4, 0, -1.9), Vector3(side * 4.8, 8.72, 0.3)])
		boxes.append([Vector3(side * 9.2, 0, -2.8), Vector3(side * 12.4, 10.94, 0.2)])
	for box: Array in boxes:
		var from: Vector3 = box[0]
		var to: Vector3 = box[1]
		parts.solid_box(TEMPLE + (from + to) * 0.5, (to - from).abs())


## Climbable block with a coloured band and a light top that can be read from afar.
func _block(parts: DesertParts, foot: Vector3, size: Vector3) -> void:
	if DESERT_NEW.ruins:
		parts.desert_block(foot, size)
		return
	parts.stone(foot, size)
	parts.paint(Parts.box(Vector3(size.x + 0.14, 0.3, size.z + 0.14)), DesertParts.STONE_LIGHT, Parts.at(foot + Vector3.UP * (size.y - 0.14)))
	parts.paint(Parts.box(Vector3(size.x + 0.08, 0.3, size.z + 0.08)), DesertParts.BLUE, Parts.at(foot + Vector3.UP * (size.y - 0.75)))
	parts.paint(Parts.box(Vector3(size.x + 0.16, 0.4, size.z + 0.16)), DesertParts.STONE_LOW, Parts.at(foot + Vector3.UP * 0.2))


## Broken wall across the free strip of a ramp, from the low wall to the groove.
func _ramp_block(parts: DesertParts, index: int, share: float, side: float) -> void:
	var from: Vector3 = RAMPS[index][0]
	var to: Vector3 = RAMPS[index][1]
	var turn := DesertParts.way_basis(from, to)
	var foot := from.lerp(to, share) + turn.x * side * 2.45 + Vector3.DOWN * 0.3
	var yaw := atan2(turn.z.x, turn.z.z)
	if DESERT_NEW.ruins:
		parts.desert_block(foot, Vector3(2.3, 2.3, 0.9), false, yaw)
		return
	parts.stone(foot, Vector3(2.3, 2.3, 0.9), DesertParts.STONE_LIGHT, yaw)
	var flat := Basis(Vector3.UP, yaw)
	parts.paint(Parts.box(Vector3(2.38, 0.28, 0.98)), DesertParts.BLUE, Transform3D(flat, foot + Vector3.UP * 1.75))
	parts.paint(Parts.box(Vector3(1.1, 0.4, 0.9)), DesertParts.STONE, Transform3D(flat, foot + turn.x * side * 0.55 + Vector3.UP * 2.45))


func _on_island(pos: Vector3, island: Array, margin := 1.0) -> bool:
	var top: Vector3 = island[0]
	if absf(pos.y - top.y) > 0.1:
		return false
	return DesertParts.table_reach(pos, top, island[1], island[2]) < margin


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
	for i in TREASURES.size():
		var treasure := TreasureScript.new()
		treasure.index = i
		_put(treasure, "Treasure%d" % i, TREASURES[i])


func _put(node: Node3D, node_name: String, pos: Vector3, yaw := 0.0) -> void:
	node.name = node_name
	node.position = pos
	node.rotation_degrees.y = yaw
	add_child(node)


## Cracked stones, sun stones with their doors and slabs, and the balls.
func _build_machines() -> void:
	for i in PLATES.size():
		var plate := PlateScript.new()
		plate.sand = true
		plate.size = PLATE_SIZES.get(i, PlateScript.SIZE)
		_put(plate, "Plate%d" % i, PLATES[i])
	for i in SLABS.size():
		var slab := SlabScript.new()
		slab.name = "Slab%d" % i
		slab.setup(SLABS[i][0], SLABS[i][1])
		add_child(slab)
		slabs.append(slab)
	for i in DOORS.size():
		var door := DoorScript.new()
		_put(door, "Door%d" % i, DOORS[i][0])
		doors.append(door)
	for i in SWITCHES.size():
		var data: Array = SWITCHES[i]
		var opens: Array[Node3D] = []
		for index: int in data[2]:
			opens.append(slabs[index])
		for index: int in data[3]:
			opens.append(doors[index])
		var stone := SwitchScript.new()
		stone.name = "Switch%d" % i
		stone.setup(data[0], data[1], opens, data[4])
		add_child(stone)
		switches.append(stone)
	for i in LANES.size():
		var data: Array = LANES[i]
		var balls := BallLaneScript.new()
		balls.name = "Balls%d" % i
		balls.setup(data[0], data[1], data[2], data[3], data[4], data[5])
		add_child(balls)
		lanes.append(balls)


# --- Coins --------------------------------------------------------------------------------------

func _place_coins() -> void:
	_line(Vector3(0, 0, 5.5), Vector3(2.4, 0, 2.6), 3)
	_line(Vector3(6.4, 1.6, 4.6), Vector3(6.4, 1.6, 6.8), 3)
	_line(Vector3(0, 0, -8), Vector3(0, 0, -11), 3)
	# Coins in a groove wait for players who dare to run after a ball.
	_line(Vector3(-2.6, 1, -20.5), Vector3(5.8, 1, -20.5), 4)
	# Above a sunken bridge coins show where the way will be.
	_line(SLABS[0][0] + Vector3.BACK * 2.4, SLABS[0][0] + Vector3.FORWARD * 2.4, 5)
	_line(ramp_point(0, 0.2, 1.0), ramp_point(0, 0.48, 1.0), 3)
	_line(ramp_point(0, 0.62, -1.0), ramp_point(0, 0.92, -1.0), 3)
	# Down the stream to the hidden shelf.
	_line(Vector3(37.6, 6, -37), Vector3(37.6, 6, -34.8), 2)
	_ring(Vector3(42, 2.6, -31.4), 1.3, 3)
	_line(Vector3(31.4, 6, -38.4), Vector3(32.6, 6, -38.4), 2)
	_line(Vector3(50, 7.4, -44), Vector3(53, 7.4, -44), 2)
	_ring(ISLANDS.islet[0], 2.2, 4)
	for i in [0, 1, 2, 3]:
		_coins.append(PLATES[i] + Vector3.UP * 0.8)
	_line(Vector3(35, 7, -68), Vector3(42.6, 7, -68), 3)
	_line(Vector3(39.4, 7, -73.6), Vector3(31, 7, -73.6), 3)
	# Shortcut and the end of the aqueduct pay for the risk.
	for stone in shortcut().slice(1, 9):
		_coins.append(stone + Vector3.UP * 0.8)
	_line(BAYS[0] + Vector3.LEFT * 1.5, BAYS[1] + Vector3.RIGHT * 1.5, 4)
	_line(BAYS[2] + Vector3.LEFT * 1.8, BAYS[2] + Vector3.RIGHT * 0.2, 4)
	_line(Vector3(37.8, 8, -114.6), Vector3(30.6, 8, -114.6), 4)
	# Awning, roof, tower: one coin shows each step.
	_coins.append(Vector3(38.4, 11.3, -118.6))
	_coins.append(Vector3(44.4, 12.4, -118))
	_line(Vector3(14.4, 9, -117), Vector3(14.4, 9, -120), 2)
	_line(SLABS[1][0] + Vector3.BACK * 1.6, SLABS[1][0] + Vector3.FORWARD * 2.4, 4)
	_line(ramp_point(1, 0.14, -1.0), ramp_point(1, 0.38, -1.0), 3)
	_line(ramp_point(1, 0.46, 1.0), ramp_point(1, 0.62, 1.0), 2)
	_line(ramp_point(1, 0.7, -1.0), ramp_point(1, 0.94, -1.0), 3)
	for i in range(2, 5):
		_coins.append(SLABS[i][0] + Vector3.UP * 0.8)
	_line(Vector3(11.8, 18.6, -186), Vector3(11.8, 18.6, -193), 4)
	_line(Vector3(17, 18.6, -186), Vector3(17, 18.6, -193), 4)
	_ring(Vector3(3.6, 18.6, -199.4), 1.2, 4)
	var field := CoinFieldScript.new()
	field.name = "Coins"
	add_child(field)
	field.place(_coins)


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
	sky_look.sky_top_color = Color("2168bb")
	sky_look.sky_horizon_color = Color(1.0, 0.88, 0.66)
	sky_look.sky_curve = 0.12
	sky_look.ground_horizon_color = Color(1.0, 0.88, 0.66)
	sky_look.ground_bottom_color = Color(0.93, 0.62, 0.42)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.90, 0.80, 0.86)
	env.ambient_light_energy = 0.58
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(1.0, 0.85, 0.66)
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(1.0, 0.90, 0.72)
	sun.light_energy = 0.66
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.0
	# One shadow pass, close range: the cheapest setting for phones.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	add_child(sun)


## Dry grass on the islands, never on the path or in a ball lane. Each island has its own
## MultiMesh, so the ones out of view or far away are not drawn.
func _scatter_plants() -> void:
	var tuft := Parts.model("desert_tuft")
	var count := 0
	for key: String in ISLANDS:
		var island: Array = ISLANDS[key]
		var places: Array[Transform3D] = []
		for i in int(island[1] * island[2] * 0.2):
			var angle := _rng.randf() * TAU
			var reach := sqrt(_rng.randf()) * 0.98
			var pos: Vector3 = island[0] + Vector3(sin(angle) * island[1], 0, cos(angle) * island[2]) * reach
			var turn := Vector3(0, _rng.randf() * TAU, 0)
			var size := _rng.randf_range(0.8, 1.5)
			if _free_ground(pos):
				places.append(Parts.at(pos, Vector3.ONE * size, turn))
		if not DESERT_NEW.plants or key in ["oasis", "start"]:
			_multimesh("Tufts%d" % count, tuft, places, PLANT_RANGE + maxf(island[1], island[2]))
		count += 1


func _free_ground(pos: Vector3) -> bool:
	var path := main_path()
	for i in range(1, path.size()):
		if Geometry3D.get_closest_point_to_segment(pos, path[i - 1][0], path[i][0]).distance_to(pos) < 1.3:
			return false
	for entry in LANES:
		var back: Vector3 = (entry[0] - entry[1]).normalized() * 2.4
		if Geometry3D.get_closest_point_to_segment(pos, entry[0] + back, entry[1]).distance_to(pos) < 1.8:
			return false
	for entry in SWITCHES:
		if pos.distance_to(entry[0]) < 2.1:
			return false
	for wall in HUT + POUND_BLOCKS + [TOWER, STEP, [LOOKOUT[0], LOOKOUT[1]]]:
		if absf(pos.x - wall[0].x) < wall[1].x * 0.5 + 0.2 and absf(pos.z - wall[0].z) < wall[1].z * 0.5 + 0.2 and absf(pos.y - wall[0].y) < 0.1:
			return false
	for entry in DOORS:
		if absf(pos.z - entry[0].z) < 1.0 and absf(pos.y - entry[0].y) < 0.1:
			return false
	return Vector2((pos.x - POND[0].x) / (POND[1] + 0.6), (pos.z - POND[0].z) / (POND[2] + 0.6)).length() > 1.0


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
	if DisplayServer.get_name() == "headless":
		multi.set_meta(&"places", places)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = far
	add_child(node)


## A few long flat clouds near the horizon.
func _build_clouds() -> void:
	var puffs: Array[Transform3D] = []
	for i in 6:
		var angle := _rng.randf() * TAU
		var pos := Vector3(18, _rng.randf_range(60, 105), -95) + Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(190, 230)
		var size := _rng.randf_range(5, 9)
		for k in 3:
			var offset := Vector3((k - 1) * size * 1.4, _rng.randf_range(-0.1, 0.1) * size, _rng.randf_range(-0.4, 0.4) * size)
			puffs.append(Parts.at(pos + offset, Vector3(1.9, 0.3, 1.0) * size * (1.0 if k == 1 else 0.7)))
	var ball := Parts.ball(1.0, 5 if DESERT_NEW.far else 6)
	ball.material = DesertParts.unshaded(Color(1.0, 0.94, 0.84))
	_multimesh("Clouds", ball, puffs)


# --- The dune sea ----------------------------------------------------------------------------------

## Everything around the way that nobody can reach is one mesh without shadows or collision: dunes,
## a drowned city, the far end of the aqueduct, and table mountains on the horizon.
func _build_world() -> void:
	var pieces: Array[Array] = [[_dunes(), &"", Transform3D.IDENTITY]]
	if DESERT_NEW.far:
		_desert_distance(pieces)
	else:
		_far_city(pieces)
		_horizon(pieces)
	var world := MeshInstance3D.new()
	world.name = "World"
	world.mesh = Parts.merge(pieces)
	world.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(world)


func _desert_distance(pieces: Array[Array]) -> void:
	# Keep the buried statues and the broken aqueduct, with room around their silhouettes.
	for data: Array in [[-34.0, -46.0, 3.0, 2.1, 0.9], [66.0, -140.0, 4.0, 2.0, -1.0]]:
		pieces.append([Parts.model("desert_fennec"), &"", Parts.at(_on_dune(data[0], data[1], data[2]),
			Vector3.ONE * float(data[3]), Vector3(0, data[4], 0))])
	for i: int in [0, 1, 4]:
		pieces.append([Parts.model("desert_bay"), &"", Parts.at(Vector3(82 + i * 9.0, 7.6 - i * 0.7, -91 - i * 2.0),
			Vector3(1.5, 2.0, 1.4), Vector3(0, 0.22, 0.02 * i))])
	for data: Array in STEPS:
		var top: Vector3 = data[0]
		var scale_factor: float = data[1]
		var yaw: float = data[2]
		pieces.append([_desert_mesa(top, 12.0 * scale_factor, 9.7 * scale_factor,
			top.y - dune_height(top.x, top.z) + 1.0, yaw, Color("b97256")), &"", Transform3D.IDENTITY])
		pieces.append([Parts.model("desert_steps"), &"", Parts.at(top, Vector3.ONE * scale_factor, Vector3(0, yaw, 0))])
	# A smaller sanctuary frames the west-facing market gate. The main temple is due north.
	var west := Vector3(-41, 7.4, GATE.z)
	pieces.append([_desert_mesa(west, 12.0, 11.0, 16.0, 0.35, Color("b97558")), &"", Transform3D.IDENTITY])
	pieces.append([Parts.model("desert_steps"), &"",
		Parts.at(west, Vector3.ONE * 1.22, Vector3(0, PI * 0.5, 0))])
	# Varied flat-topped masses in three depth bands, kept below the sun temple's silhouette.
	for row in 3:
		var count := 4 + row
		var radius := 90.0 + row * 81.0
		var tone: Color = [Color("a45840"), Color("a06354"), Color("945e61")][row]
		for i in count:
			var angle := TAU * (i + 0.29 * row) / count + _rng.randf_range(-0.16, 0.16)
			var out := Vector3(sin(angle), 0, cos(angle)) * radius
			var spot := Vector3(18, 0, -95) + out
			var height := _rng.randf_range(14.0, 29.0) + row * 5.0
			var wide := _rng.randf_range(13.0, 32.0) + row * 4.0
			if _way_distance(spot) < wide * 1.55 + 8.0:
				continue
			var crest := dune_height(spot.x, spot.z) + height - 3.0
			if spot.z < -178.0 and absf(spot.x - TEMPLE.x) < 65.0:
				crest = minf(crest, 11.0)
				height = crest - dune_height(spot.x, spot.z) + 4.0
			spot.y = crest
			pieces.append([_desert_mesa(spot, wide, wide * _rng.randf_range(0.55, 0.9), height,
				_rng.randf() * TAU, tone), &"", Transform3D.IDENTITY])
	for spot: Vector3 in [Vector3(-74, 15, -205), Vector3(112, 17, -175), Vector3(-96, 14, -20), Vector3(116, 13, -5)]:
		# Bare tables: the sun temple is the only temple with a gold disc.
		pieces.append([_desert_mesa(spot, 15.0, 12.0, 30.0, spot.x * 0.05, Color("b96b50")), &"", Transform3D.IDENTITY])


static func _desert_mesa(top: Vector3, width: float, depth: float, height: float, turn: float, tint: Color) -> ArrayMesh:
	var rim := PackedVector2Array()
	for i in 12:
		var angle := TAU * i / 12.0
		var rough := 1.0 + sin(i * 2.5 + top.x) * 0.075
		rim.append(Vector2(sin(angle) * width, cos(angle) * depth).rotated(turn) * rough)
	var scale_factor := minf(width, depth)
	var rings: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(height * 0.13, scale_factor * 0.04, 0.40),
		Vector3(height * 0.16, scale_factor * 0.07, 0.48), Vector3(height * 0.27, scale_factor * 0.08, 0.52),
		Vector3(height * 0.30, scale_factor * 0.11, 0.56), Vector3(height * 0.55, scale_factor * 0.14, 0.72),
		Vector3(height, scale_factor * 0.42, 1.0),
	]
	var tones: Array[Color] = [tint.lightened(0.20), tint, tint.lightened(0.24), tint.lightened(0.24),
		tint.darkened(0.12), tint, tint.lerp(Color("c38a66"), 0.45)]
	return DesertParts.desert_layers(top, rim, rings, tones, true)


func _dunes() -> ArrayMesh:
	var xs := PackedFloat32Array([-420, -230, -160])
	var zs := PackedFloat32Array([-560, -390, -320])
	for i in 17:
		xs.append(-112 + i * 16.25)
	for i in 22:
		zs.append(-270 + i * 16.1)
	xs.append_array([200, 270, 460])
	zs.append_array([120, 190, 380])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z in zs:
		for x in xs:
			var here := dune_height(x, z)
			var slope := Vector3(dune_height(x - 2.0, z) - dune_height(x + 2.0, z), 4.0, dune_height(x, z - 2.0) - dune_height(x, z + 2.0)).normalized()
			verts.append(Vector3(x, here, z))
			normals.append(slope)
			var tone := clampf(0.5 + slope.x * 1.1, 0.0, 1.0)
			colors.append(DesertParts.DUNE_LOW.lerp(DesertParts.DUNE, minf(tone * 1.6, 1.0)).lerp(DesertParts.DUNE_LIGHT, maxf(tone * 2.0 - 1.0, 0.0)))
	for k in zs.size() - 1:
		for i in xs.size() - 1:
			var a := k * xs.size() + i
			indices.append_array(PackedInt32Array([a, a + 1, a + xs.size() + 1, a, a + xs.size() + 1, a + xs.size()]))
	return DesertParts._colored_mesh(verts, normals, colors, indices)


func _way_distance(pos: Vector3) -> float:
	var nearest := INF
	for key: String in ISLANDS:
		var top: Vector3 = ISLANDS[key][0]
		nearest = minf(nearest, Vector2(top.x - pos.x, top.z - pos.z).length() - maxf(ISLANDS[key][1], ISLANDS[key][2]))
	for entry in PLATES + BAYS:
		nearest = minf(nearest, Vector2(entry.x - pos.x, entry.z - pos.z).length() - 2.0)
	return nearest


func _on_dune(x: float, z: float, sink := 0.0) -> Vector3:
	return Vector3(x, dune_height(x, z) - sink, z)


## Half buried ruins between the tables of rock and beyond them.
func _far_city(pieces: Array[Array]) -> void:
	var pale := DesertParts.STONE_LIGHT
	var warm := DesertParts.STONE
	var low := DesertParts.STONE_LOW
	# One lost statue looks at the start from the dunes, a second one lies further on.
	pieces.append([Parts.model("desert_fennec"), &"", Parts.at(_on_dune(-34, -46, 3.0), Vector3.ONE * 2.1, Vector3(0.05, 0.9, 0.12))])
	pieces.append([Parts.model("desert_fennec"), &"", Parts.at(_on_dune(66, -140, 4.0), Vector3.ONE * 2.0, Vector3(0, -1.0, -0.2))])
	# The aqueduct goes on to the east, more and more broken.
	for i in 7:
		if i != 3:
			pieces.append([Parts.model("desert_bay"), &"", Parts.at(Vector3(82 + i * 9.0, 7.6 - i * 0.7, -91 - i * 2.0), Vector3(1.5, 2.0, 1.4), Vector3(0, 0.22, 0.02 * i))])
	for spot: Vector2 in [Vector2(-52, -150), Vector2(92, -170)]:
		var foot := _on_dune(spot.x, spot.y, 3.0)
		for k in 5:
			var wide := 26.0 - k * 4.8
			pieces.append([DesertParts.painted(Parts.box(Vector3(wide, 4.4, wide)), [warm, pale, low][k % 3]), &"", Parts.at(foot + Vector3.UP * (2.2 + k * 4.2), Vector3.ONE, Vector3(0, spot.x, 0))])
		pieces.append([DesertParts.far_shaft(0.0, 2.6, 4.0, 4, Color(1.0, 0.76, 0.20)), &"", Parts.at(foot + Vector3.UP * 23.4, Vector3.ONE, Vector3(0, spot.x + PI / 4, 0))])
	# Stepped temples on tables of rock of their own, turned towards the way.
	for data: Array in STEPS:
		var top: Vector3 = data[0]
		var size: float = data[1]
		pieces.append([Parts.model("desert_steps"), &"", Parts.at(top, Vector3.ONE * size, Vector3(0, data[2], 0))])
		for band: Array in [[0.0, 2.0, 13.0, 13.4, DesertParts.SAND], [2.0, 9.0, 12.6, 11.4, DesertParts.ROCK_TOP], [9.0, 40.0, 11.2, 7.5, DesertParts.ROCK_MID]]:
			pieces.append([DesertParts.far_shaft(band[2] * size, band[3] * size, band[1] - band[0], 9, band[4], band[0] == 0.0), &"", Parts.at(top + Vector3.DOWN * (band[0] + band[1]) * 0.5, Vector3(1, 1, 0.8), Vector3(0, data[2], 0))])
	var placed := 0
	for attempt in 400:
		if placed >= 24:
			break
		var x := _rng.randf_range(-75, 120)
		var z := _rng.randf_range(-215, 45)
		var away := _way_distance(Vector3(x, 0, z))
		if away < 9.0 or away > 62.0:
			continue
		placed += 1
		var foot := _on_dune(x, z, 1.0)
		var yaw := _rng.randf() * TAU
		match placed % 6:
			0:  # needle of stone
				var high := _rng.randf_range(14, 22)
				pieces.append([DesertParts.far_shaft(1.0, 1.7, high, 4, pale), &"", Parts.at(foot + Vector3.UP * high * 0.5, Vector3.ONE, Vector3(0.04, yaw, 0.05))])
				pieces.append([DesertParts.far_shaft(0.0, 1.05, 2.2, 4, Color(1.0, 0.76, 0.20)), &"", Parts.at(foot + Vector3.UP * (high + 0.9), Vector3.ONE, Vector3(0.04, yaw, 0.05))])
			1, 4:  # row of columns, some broken
				for k in 4:
					var spot := Vector3(x + cos(yaw) * k * 5.0, 0, z + sin(yaw) * k * 5.0)
					spot = _on_dune(spot.x, spot.z, 1.0)
					var high := 12.0 if k % 3 else _rng.randf_range(4, 8)
					pieces.append([DesertParts.far_shaft(1.0, 1.25, high, 6, warm if k % 2 else pale), &"", Parts.at(spot + Vector3.UP * high * 0.5)])
					if high == 12.0:
						pieces.append([DesertParts.painted(Parts.box(Vector3(3.2, 1.0, 3.2)), low), &"", Parts.at(spot + Vector3.UP * 12.3, Vector3.ONE, Vector3(0, -yaw, 0))])
			2:  # dome
				pieces.append([DesertParts.far_shaft(4.6, 5.0, 7.0, 8, warm), &"", Parts.at(foot + Vector3.UP * 3.5)])
				pieces.append([DesertParts.painted(Parts.ball(4.7, 8), DesertParts.BLUE.lightened(0.15)), &"", Parts.at(foot + Vector3.UP * 7.0, Vector3(1, 0.9, 1))])
			3:  # flat houses
				for k in 3:
					var size := Vector3(7, 5.0 + k * 2.2, 6)
					pieces.append([DesertParts.painted(Parts.box(size), [pale, warm, DesertParts.SAND_LIGHT][k]), &"", Parts.at(foot + Vector3(cos(yaw) * k * 6.5, size.y * 0.5 - 1.0, sin(yaw) * k * 6.5), Vector3.ONE, Vector3(0, -yaw + k * 0.2, 0))])
			5:  # needle of rock with bands
				var high := _rng.randf_range(16, 28)
				var wide := _rng.randf_range(3.5, 6.0)
				for band: Array in [[0.0, 0.55, 1.0, 0.8, DesertParts.ROCK_LOW], [0.55, 0.68, 0.84, 0.82, DesertParts.ROCK_BAND], [0.68, 1.0, 0.74, 0.5, DesertParts.ROCK_MID]]:
					var part: float = band[1] - band[0]
					pieces.append([DesertParts.far_shaft(wide * band[3], wide * band[2], high * part, 8, band[4]), &"", Parts.at(foot + Vector3.UP * high * (band[0] + part * 0.5), Vector3.ONE, Vector3(0, yaw, 0))])


## Table mountains in two rows, the far row paler.
func _horizon(pieces: Array[Array]) -> void:
	for row in 2:
		var count := 12 if row == 0 else 11
		var tone := Color("aa624f") if row == 0 else Color("9c6462")
		for i in count:
			var angle := TAU * (i + 0.5 * row) / count + _rng.randf_range(-0.12, 0.12)
			var out := Vector3(sin(angle), 0, cos(angle)) * (200.0 if row == 0 else 270.0)
			var height := _rng.randf_range(34, 72) + row * 18.0
			var wide := height * _rng.randf_range(0.5, 1.3)
			var place := Parts.at(Vector3(18, -26, -95) + out, Vector3(wide, height, wide * 0.8), Vector3(0, _rng.randf() * TAU, 0))
			for band: Array in [[0.0, 0.45, 0.95, 0.72, tone.darkened(0.06)], [0.44, 0.56, 0.70, 0.66, tone.lightened(0.28)], [0.55, 0.86, 0.64, 0.56, tone], [0.85, 1.0, 0.54, 0.50, tone.lightened(0.18)]]:
				pieces.append([DesertParts.far_shaft(band[3], band[2], band[1] - band[0], 6, band[4], band[1] == 1.0), &"", place * Parts.at(Vector3.UP * (band[0] + band[1]) * 0.5)])


## A little golden dust that drifts with the wind around the player.
func _build_dust() -> void:
	var grain := Parts.ball(0.04, 4)
	grain.material = DesertParts.unshaded(Color(1.0, 0.93, 0.70))
	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.mesh = grain
	_dust.amount = 26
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
