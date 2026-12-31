extends Node3D
## LIGHT: a clear night. Silver-blue moonlight falls from behind the player's left shoulder, strong enough that no face is black; every lantern adds a warm glow.
## PLACE: "Fener Vadisi", gardens of moss that float in a valley full of mist, with pale stepping stones, light stone rims, pines and blossom trees.
## FOCAL POINT: "Koca Fener", a lantern as high as a house on a red tower at the far end, right under a huge full moon. It is what the player sees first and walks towards.
## WAY: -Z to the garden, +X over two islets to the orchard, -Z up to the yard (or round by the quiet eastern islets), -X over the stone bridge to the gate court, -Z up to the great lantern.
## READING: warm = lanterns lit = amber squares hold; cool = lanterns out = blue discs with a crescent hold. The way is the brightest ground, all edges have a light rim.
##
## Main idea (things/lantern_field.gd): any hit on any lantern switches all of them. Shown over the
## lawn of the start, then over one gap, then in a sequence with a lantern on every islet, then
## together with the bounce mushrooms of the forest. There is a lantern on every piece of ground from
## which a switched way leads on, so nobody is ever stuck; a fall leads back to a checkpoint beside one.
## Two ways lead from the orchard to the yard: lanterns and mushrooms, or cracked plates and beetles.
## All key positions are in the data block below; every y is the height of the ground there.

const Parts := preload("res://scripts/level_parts.gd")
const LanternParts := preload("res://scripts/levels/parts_lantern.gd")
const LanternModels := preload("res://scripts/levels/lantern_models.gd")
const LanternValley := preload("res://scripts/levels/lantern_valley.gd")
const SnowParts := preload("res://scripts/levels/parts_snow.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const FieldScript := preload("res://scripts/things/lantern_field.gd")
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
const PlateScript := preload("res://scripts/things/crumble_plate.gd")
const BounceScript := preload("res://scripts/things/bounce_cap.gd")
const Motion := preload("res://scripts/motion.gd")
const NightLightsShader := preload("res://shaders/night_lights.gdshader")

# --- Layout data --------------------------------------------------------------------------------

## A fall ends this far below the lowest ground near the player, so nobody falls for seconds.
const FALL_DEPTH := 11.0
const FALL_LOOK_AROUND := 26.0
const FRIENDS_NEEDED := 3
## Cages, enemies, crates and flags farther away than this are not drawn.
const SMALL_THINGS_RANGE := 38.0
const MACHINE_RANGE := 70.0
## Sections farther away than this are drawn as plain shapes.
const FULL_RANGE := 54.0
## Gold, silver, bronze in seconds, from the time of the test bot (tests/o_lantern_run.gd).
const MEDAL_TIMES: Array[float] = [95.0, 170.0, 290.0]
const AMBER := &"amber"
const MOON := &"moon"

const SPAWN := Vector3(0, 0, 8)
## Gardens that are built as one section (see _build_sections).
const SHARED_SECTIONS: Array[Array] = [["terrace", "shelf"], ["islet_a", "islet_b"], ["quiet_a", "quiet_b", "quiet_c"], ["court", "perch"], ["islet_d", "islet_e"], ["top", "back"]]

## Floating gardens: centre of the top, x radius, z radius (parts_desert.gd, outline).
const ISLANDS := {
	"start": [Vector3(0, 0, 0), 9.5, 11.0],
	"terrace": [Vector3(0, 4.6, -17.5), 8.0, 6.5],
	"shelf": [Vector3(19.6, 5.4, -17.5), 3.0, 3.2],
	"garden": [Vector3(0, 5.6, -42.2), 9.5, 9.0],
	"islet_a": [Vector3(21.4, 6.8, -42), 2.7, 2.7],
	"islet_b": [Vector3(36.0, 8.4, -42), 2.7, 2.7],
	"orchard": [Vector3(57, 10, -42), 9.5, 9.0],
	"islet_c": [Vector3(57, 12.8, -69.0), 2.8, 2.8],
	"quiet_a": [Vector3(69, 10.9, -53.6), 3.4, 3.4],
	"quiet_b": [Vector3(71, 12.2, -66.5), 3.2, 3.2],
	"quiet_c": [Vector3(66.6, 13.7, -80), 3.2, 3.2],
	"yard": [Vector3(57, 15.4, -91.6), 8.5, 8.5],
	"court": [Vector3(0, 16.4, -91.6), 9.5, 8.5],
	"perch": [Vector3(-26.0, 17.0, -91.6), 2.8, 2.8],
	"islet_d": [Vector3(0, 17.8, -112.4), 2.8, 2.8],
	"islet_e": [Vector3(0, 21.0, -131.4), 2.8, 2.8],
	"top": [Vector3(0, 22.4, -159.4), 16.0, 16.0],
	"back": [Vector3(-28.4, 23.4, -160), 2.8, 2.8],
}
## Stepping stones, in local XZ, between the existing arrivals, landmarks and takeoffs.
const PAVING := {
	"start": [Vector2(0, 7.7), Vector2(-0.45, 3.0), Vector2(0.55, 0.2), Vector2(-0.55, -3.5)],
	"terrace": [Vector2(0.0, 5.1), Vector2(-0.85, 1.8), Vector2(-0.60, -1.7), Vector2(0.1, -5.8)],
	"shelf": [Vector2(-2.0, 0.1), Vector2(-0.55, 0.75), Vector2(1.4, 0.3)],
	"garden": [Vector2(0, 7.4), Vector2(0.65, 2.9), Vector2(1.7, -0.35), Vector2(5.1, -1.1), Vector2(8.2, 0.15)],
	"islet_a": [Vector2(-1.8, 0.22), Vector2(0, 0.40), Vector2(1.85, 0.12)],
	"islet_b": [Vector2(-1.8, 0.10), Vector2(0, -0.23), Vector2(1.85, 0.03)],
	"orchard": [Vector2(-7.6, 0.05), Vector2(-3.2, -1.0), Vector2(0.5, -2.4), Vector2(1.2, -5.3), Vector2(0, -8.2)],
	"islet_c": [Vector2(0.05, 1.9), Vector2(0.18, 0.1), Vector2(-0.1, -1.9)],
	"quiet_a": [Vector2(-1.85, 1.5), Vector2(0.2, 0.35), Vector2(0.85, -2.05)],
	"quiet_b": [Vector2(-0.8, 2.0), Vector2(-0.4, 0.25), Vector2(-0.95, -2.0)],
	"quiet_c": [Vector2(0.4, 2.0), Vector2(-0.3, 0.1), Vector2(-0.95, -1.8)],
	"yard": [Vector2(0, 6.5), Vector2(-0.7, 2.9), Vector2(-2.1, 0.1), Vector2(-5.2, -0.65), Vector2(-7.4, 0)],
	"court": [Vector2(8.2, 0), Vector2(4.7, -0.45), Vector2(1.4, -0.4), Vector2(-0.55, -2.25), Vector2(-0.70, -7.6)],
	"perch": [Vector2(1.95, 0.1), Vector2(0.55, -0.45), Vector2(-1.5, 0.1)],
	"islet_d": [Vector2(0.05, 1.95), Vector2(-0.16, 0.15), Vector2(0, -1.95)],
	"islet_e": [Vector2(0.06, 1.9), Vector2(-0.15, 0.2), Vector2(0.05, -1.95)],
	"top": [Vector2(0, 14.2), Vector2(-0.68, 10.1), Vector2(0.42, 6.5), Vector2(0.05, 1.0)],
	"back": [Vector2(1.90, -0.46), Vector2(0.2, -0.4), Vector2(-1.55, 0.35)],
}
## Platforms that the lanterns switch: centre of the top, which set.
const PLATFORMS: Array[Array] = [
	# Over the lawn of the start: the discs are the steps up to the terrace.
	[Vector3(-4.6, 1.1, -2.4), AMBER], [Vector3(0, 1.7, -5.6), MOON], [Vector3(0, 3.2, -9.0), MOON],
	# Terrace to garden; the one at the side leads to the shelf.
	[Vector3(0, 4.9, -26.7), AMBER], [Vector3(0, 5.2, -30.9), AMBER], [Vector3(12.4, 5.0, -17.5), AMBER],
	# Garden to orchard, over the two islets.
	[Vector3(12.3, 5.9, -42), MOON], [Vector3(16.1, 6.3, -42), MOON],
	[Vector3(26.9, 7.2, -42), AMBER], [Vector3(31.0, 7.8, -42), AMBER],
	[Vector3(41.4, 8.8, -42), MOON], [Vector3(45.2, 9.4, -42), MOON],
	# From the mushrooms up to the islet and the yard.
	[Vector3(57, 11.6, -59.6), AMBER], [Vector3(57, 12.2, -63.8), AMBER], [Vector3(57, 14.9, -79.6), MOON],
	# Yard to bridge, bridge to court.
	[Vector3(45.7, 15.5, -91.6), AMBER], [Vector3(41.5, 15.6, -91.6), AMBER],
	[Vector3(17.0, 15.9, -91.6), MOON], [Vector3(12.8, 16.2, -91.6), MOON],
	# To the caged friend beside the court: from the square through the floating lantern onto the disc.
	[Vector3(-12.6, 16.6, -91.6), AMBER], [Vector3(-20.4, 16.8, -91.6), MOON],
	# Up to the great lantern.
	[Vector3(0, 16.8, -103.0), AMBER], [Vector3(0, 17.3, -107.2), AMBER],
	[Vector3(0, 19.6, -122.4), MOON], [Vector3(0, 20.3, -126.4), MOON],
	[Vector3(0, 21.4, -136.8), AMBER], [Vector3(0, 21.9, -141.0), AMBER],
	# From the great garden to the islet behind it.
	[Vector3(-19.0, 22.7, -160), MOON], [Vector3(-23.2, 23.0, -160), MOON],
]
## Lanterns: foot of the post (or the middle of a floating one), floating.
const LANTERNS: Array[Array] = [
	[Vector3(2.6, 0, -1.6), false], [Vector3(2.4, 4.6, -21.4), false], [Vector3(6.4, 5.6, -44.4), false],
	[Vector3(22.4, 6.8, -43.6), false], [Vector3(37.0, 8.4, -43.6), false], [Vector3(59.4, 10, -48.0), false],
	[Vector3(58.6, 12.8, -70.0), false], [Vector3(51.2, 15.4, -93.8), false], [Vector3(23.4, 15.8, -90.4), false],
	[Vector3(2.4, 16.4, -97.4), false], [Vector3(1.6, 17.8, -113.4), false], [Vector3(1.6, 21.0, -132.4), false],
	[Vector3(3.0, 22.4, -147.0), false], [Vector3(-12.6, 22.4, -157.6), false],
	[Vector3(-16.4, 18.8, -91.6), true],
]
const FLOATING := 14
## Bounce mushrooms: centre of the top, radius, length of the stem.
const CAPS: Array[Array] = [
	[Vector3(57, 10.4, -54.6), 1.8, 6.0], [Vector3(57, 13.0, -74.6), 1.7, 6.0], [Vector3(0, 18.0, -117.9), 1.7, 6.0],
	[Vector3(51.4, 10.5, -39.6), 1.3, 0.0],  # beside the block with the treasure
]
## Block only the high bounce reaches: foot, size.
const BLOCK: Array = [Vector3(51.4, 10, -36.2), Vector3(3.2, 5.0, 3.2)]
## Cracked plates (3 m wide) of the quiet way.
const PLATES: Array[Vector3] = [Vector3(70.0, 11.5, -60.1), Vector3(68.8, 12.9, -73.3)]
## Stone bridge: middle of the top, length, width.
const BRIDGE: Array = [Vector3(29.4, 15.8, -91.6), 18.0, 4.4]

## Caged friends: position, yaw in degrees, move needed ("" = no more than running and jumping).
const CAGES: Array[Array] = [
	[Vector3(-4.8, 4.6, -16), 0.0, ""],
	[Vector3(-4.8, 5.6, -44.6), 0.0, ""],
	[Vector3(62.4, 10, -44.6), 0.0, ""],
	[Vector3(72.0, 12.2, -67.6), 0.0, ""],
	[Vector3(-27.0, 17.0, -92.4), 90.0, "dive"],
]
## Checkpoints: position, yaw of the way forward (0 = -Z, 90 = -X, -90 = +X).
const CHECKPOINTS: Array[Array] = [
	[Vector3(0, 4.6, -18.6), 0.0],
	[Vector3(1.4, 5.6, -41.4), -90.0],
	[Vector3(57, 10, -44), 0.0],
	[Vector3(56, 15.4, -91), 90.0],
	[Vector3(0, 16.4, -92), 0.0],
	[Vector3(0, 21.0, -131.4), 0.0],
]
const GATE := Vector3(0, 16.4, -95.6)
const GATE_YAW := 0.0
const GOAL := Vector3(0, 22.4, -160.4)
## The great lantern behind the goal: middle of its foot.
const TOWER := Vector3(0, 22.4, -166.75)
const TOWER_SIZE := 0.94

## Lantern tower in the distance, out of reach: foot, size, yaw.
const FAR_TOWER: Array = [Vector3(42, 13, -176), 1.5, -0.3]
## Three rows behind and beside the route. Each island has one silhouette.
const DISTANT_GARDENS: Array[Array] = [
	[Vector3(-28, 3, -44), 4.5, false], [Vector3(38, -2, -17), 3.8, false],
	[Vector3(-31, 8, -78), 6.5, true], [Vector3(33, 7, -71), 5.3, false],
	[Vector3(84, 8, -42), 4.8, false], [Vector3(-46, 12, -123), 6.2, false],
	[Vector3(33, 11, -126), 7.4, true], [Vector3(83, 13, -117), 6.3, false],
	[Vector3(-40, 13, -180), 7.6, false], [Vector3(42, 13, -176), 8.3, true],
	[Vector3(-79, 9, -208), 8.2, false], [Vector3(96, 9, -192), 8.0, false],
]

## Hidden treasures (ground below them): on the shelf beside the terrace; on the block in the
## orchard; on the islet behind the great garden.
const TREASURES: Array[Vector3] = [Vector3(20.6, 5.4, -18.4), Vector3(51.4, 15.0, -36.2), Vector3(-29.0, 23.4, -160.6)]

const CRATES: Array[Vector3] = [
	Vector3(6.6, 0, 3.4), Vector3(5.6, 4.6, -15), Vector3(-7, 5.6, -37), Vector3(63.4, 10, -36.6),
	Vector3(62.4, 15.4, -95.6), Vector3(-10, 22.4, -151),
]
## Enemies: one end of the walk, other end, spiky.
const ENEMIES: Array[Array] = [
	[Vector3(-6.4, 0, 2.4), Vector3(-2, 0, 2.4), false],
	[Vector3(3, 5.6, -48), Vector3(-3, 5.6, -48), false],
	[Vector3(-4, 5.6, -37.4), Vector3(3, 5.6, -37.4), false],
	[Vector3(51, 10, -46.6), Vector3(55, 10, -46.6), false],
	[Vector3(69, 10.9, -55.2), Vector3(69, 10.9, -52.0), false],
	[Vector3(54, 15.4, -97), Vector3(60, 15.4, -97), true],
	[Vector3(28, 15.8, -91.6), Vector3(35, 15.8, -91.6), false],
	[Vector3(-4, 22.4, -153), Vector3(4, 22.4, -153), false],
]
## Hints: position, zone size, text. Button names match the touch buttons.
const HINTS: Array[Array] = [
	[Vector3(0, 0, 1.0), Vector3(14, 4, 2), "Fenere vur: söner, ay taşları belirir!"],
	[Vector3(0, 4.6, -20.4), Vector3(10, 4, 2), "Fener yanınca kehribar kareler tutar, sönünce ay taşları."],
	[Vector3(21.4, 6.8, -42), Vector3(5, 4, 5), "Her adacıkta bir fener var: vur, bak, zıpla!"],
	[Vector3(57, 10, -47.6), Vector3(8, 4, 2), "Mantar seni fırlatır. Önce feneri yak!"],
	[Vector3(64.6, 10, -44), Vector3(2, 4, 8), "Sakin yol: çatlak taşta durma, hemen zıpla!"],
	[Vector3(-7.2, 16.4, -91.6), Vector3(2, 4, 8), "Ustalara: havada fenere Vur, karşıya atıl!"],
]
## Props and plants: kind (parts_lantern.gd, thing()), foot, size, yaw.
const PROPS: Array[Array] = [
	["pine", Vector3(-7.4, 0, -4.6), 1.1, 0.4], ["blossom", Vector3(7.2, 0, -5.2), 1.15, 1.2], ["blossom", Vector3(-7.2, 0, 6.4), 1.0, 2.2], ["pine", Vector3(7.8, 0, 7.0), 0.9, 3.0],
	["stone", Vector3(-2.2, 0, 3.2), 1.0, 0.0], ["stone", Vector3(3.0, 0, 3.2), 1.0, 0.5],
	["bells", Vector3(-4.6, 0, 7.6), 1.3, 0.0], ["bells", Vector3(4.4, 0, 0.6), 1.2, 1.0], ["bells", Vector3(-6.6, 0, -1.0), 1.4, 2.0], ["bells", Vector3(5.0, 0, -7.4), 1.3, 0.6],
	["blossom", Vector3(-6.0, 4.6, -20.2), 0.95, 0.0], ["pine", Vector3(6.2, 4.6, -20.6), 0.8, 1.6], ["bells", Vector3(-6.4, 4.6, -14.4), 1.2, 0.3], ["bells", Vector3(3.2, 4.6, -13.2), 1.2, 1.3],
	["stone", Vector3(21.0, 5.4, -16.0), 0.9, 0.2], ["bells", Vector3(18.6, 5.4, -19.4), 1.2, 0.0],
	["blossom", Vector3(-7.0, 5.6, -41.4), 1.25, 0.8], ["pine", Vector3(6.6, 5.6, -36.4), 1.05, 2.4], ["pine", Vector3(-6.4, 5.6, -48.2), 0.95, 0.4], ["blossom", Vector3(6.4, 5.6, -48.6), 0.95, 2.0],
	["stone", Vector3(-1.6, 5.6, -36.0), 1.0, 0.0], ["bells", Vector3(3.6, 5.6, -39.0), 1.3, 0.5], ["bells", Vector3(-3.4, 5.6, -46.8), 1.3, 1.7],
	["bells", Vector3(20.0, 6.8, -40.6), 1.1, 0.0], ["bells", Vector3(37.2, 8.4, -40.4), 1.1, 1.0], ["stone", Vector3(35.0, 8.4, -40.2), 0.85, 0.4],
	["blossom", Vector3(50.6, 10, -47.8), 1.05, 0.0], ["blossom", Vector3(64.2, 10, -40.6), 1.2, 1.1], ["pine", Vector3(58.6, 10, -35.6), 1.05, 2.0], ["blossom", Vector3(55.0, 10, -35.2), 0.9, 2.7],
	["stone", Vector3(54.8, 10, -49.4), 1.0, 0.0], ["bells", Vector3(60.6, 10, -38.4), 1.3, 0.0], ["bells", Vector3(52.8, 10, -44.6), 1.3, 1.1],
	["stone", Vector3(55.4, 12.8, -68.4), 0.85, 0.0], ["bells", Vector3(58.6, 12.8, -67.6), 1.1, 0.7],
	["pine", Vector3(70.9, 10.9, -51.8), 0.8, 1.0], ["bells", Vector3(67.0, 10.9, -54.8), 1.2, 0.0], ["bells", Vector3(69.0, 12.2, -65.0), 1.2, 0.4], ["blossom", Vector3(68.4, 13.7, -81.2), 0.75, 0.0], ["bells", Vector3(65.0, 13.7, -78.4), 1.2, 1.4],
	["pine", Vector3(50.6, 15.4, -87.2), 0.9, 0.3], ["blossom", Vector3(63.0, 15.4, -91.6), 1.1, 0.0], ["blossom", Vector3(51.4, 15.4, -97.6), 1.0, 1.7], ["stone", Vector3(54.4, 15.4, -86.4), 1.0, 0.0], ["stone", Vector3(59.6, 15.4, -86.4), 1.0, 0.0],
	["bells", Vector3(60.4, 15.4, -93.4), 1.3, 0.0], ["bells", Vector3(62.8, 15.4, -89.0), 1.3, 0.8],
	["pine", Vector3(6.6, 16.4, -86.6), 1.0, 0.7], ["blossom", Vector3(-6.4, 16.4, -86.6), 1.15, 0.0], ["bells", Vector3(3.4, 16.4, -86.6), 1.3, 0.0], ["bells", Vector3(-3.6, 16.4, -88.4), 1.2, 1.0], ["pine", Vector3(-6.8, 16.4, -97.0), 0.9, 2.0], ["stone", Vector3(-1.6, 16.4, -98.6), 0.9, 0.0],
	["bells", Vector3(-26.6, 17.0, -89.8), 1.1, 0.0], ["bells", Vector3(-1.6, 17.8, -111.4), 1.1, 0.0], ["bells", Vector3(-1.7, 21.0, -132.6), 1.1, 0.0], ["stone", Vector3(-1.7, 21.0, -130.0), 0.85, 0.0],
	["stone", Vector3(-2.8, 22.4, -146.6), 1.1, 0.0], ["stone", Vector3(3.0, 22.4, -153.6), 1.1, 0.0], ["stone", Vector3(-3.0, 22.4, -153.6), 1.1, 0.0],
	["blossom", Vector3(8.6, 22.4, -150.6), 1.3, 0.0], ["blossom", Vector3(-8.0, 22.4, -148.8), 1.25, 1.0], ["pine", Vector3(12.0, 22.4, -157.0), 1.3, 2.0], ["blossom", Vector3(12.0, 22.4, -166.0), 1.2, 0.4], ["pine", Vector3(-11.6, 22.4, -167.0), 1.25, 1.2],
	["bells", Vector3(6.4, 22.4, -157.4), 1.4, 0.9], ["bells", Vector3(-6.4, 22.4, -156.6), 1.4, 0.4], ["bells", Vector3(-9.0, 22.4, -163.4), 1.4, 1.3],
	["bells", Vector3(-27.4, 23.4, -161.6), 1.1, 0.0],
]

## Side areas for the picture tour (tests/o_tour.gd): name, where the player stands, what he looks at.
const TOUR: Array[Array] = [
	["shelf", Vector3(6, 4.6, -17), Vector3(20.0, 5.4, -18)], ["orchard_block", Vector3(53, 10, -42), Vector3(51.4, 13, -36)],
	["quiet_way", Vector3(64, 10, -47), Vector3(71, 12, -66)], ["quiet_top", Vector3(71, 12.2, -65), Vector3(60, 15, -88)],
	["perch", Vector3(-7, 16.4, -91), Vector3(-26, 17.4, -91.6)], ["back", Vector3(-12, 22.4, -159), Vector3(-28, 23.4, -160)],
	["great_lantern", Vector3(0, 22.4, -150), Vector3(0, 32, -169)],
]


## The way through the level, for the tests: [point on the ground, how to get there, lit]. "walk"
## covers running and plain jumps, "field" ends on a switched platform or leaves one (the third value
## says whether the lanterns must be lit), "hit" is a stop beside lantern number [2], "cap" ends on
## the bounce mushroom and "fly" is the throw from it.
static func main_path() -> Array[Array]:
	return [
		[SPAWN, "walk"], [Vector3(1.6, 0, -1.4), "walk"], [Vector3(1.6, 0, -1.4), "hit", 0],
		[Vector3(0, 0, -2.8), "walk"], [PLATFORMS[1][0], "field", false], [PLATFORMS[2][0], "field", false], [Vector3(0, 4.6, -12.6), "field", false],
		[Vector3(0, 4.6, -18.6), "walk"], [Vector3(1.4, 4.6, -21.2), "walk"], [Vector3(1.4, 4.6, -21.2), "hit", 1], [Vector3(0, 4.6, -23.2), "walk"],
		[PLATFORMS[3][0], "field", true], [PLATFORMS[4][0], "field", true], [Vector3(0, 5.6, -35.0), "field", true],
		[Vector3(1.4, 5.6, -41.4), "walk"], [Vector3(6.2, 5.6, -43.2), "walk"], [Vector3(6.2, 5.6, -43.2), "hit", 2], [Vector3(8.6, 5.6, -42), "walk"],
		[PLATFORMS[6][0], "field", false], [PLATFORMS[7][0], "field", false], [Vector3(20.6, 6.8, -42), "field", false],
		[Vector3(22.0, 6.8, -42.5), "hit", 3], [Vector3(23.0, 6.8, -42), "walk"], [PLATFORMS[8][0], "field", true], [PLATFORMS[9][0], "field", true], [Vector3(35.2, 8.4, -42), "field", true],
		[Vector3(36.6, 8.4, -42.5), "hit", 4], [Vector3(37.6, 8.4, -42), "walk"], [PLATFORMS[10][0], "field", false], [PLATFORMS[11][0], "field", false], [Vector3(49.4, 10, -42), "field", false],
		[Vector3(57, 10, -44), "walk"], [Vector3(58.4, 10, -47.6), "walk"], [Vector3(58.4, 10, -47.6), "hit", 5], [Vector3(57, 10, -50.2), "walk"],
		[CAPS[0][0], "cap", 0], [PLATFORMS[12][0], "fly", true], [PLATFORMS[13][0], "field", true], [Vector3(57, 12.8, -68), "field", true],
		[Vector3(57.4, 12.8, -69.8), "hit", 6], [Vector3(57, 12.8, -71), "walk"], [CAPS[1][0], "cap", 1], [PLATFORMS[14][0], "fly", false], [Vector3(57, 15.4, -85.2), "field", false],
		[Vector3(56, 15.4, -91), "walk"], [Vector3(51.6, 15.4, -92.6), "walk"], [Vector3(51.6, 15.4, -92.6), "hit", 7], [Vector3(49.4, 15.4, -91.6), "walk"],
		[PLATFORMS[15][0], "field", true], [PLATFORMS[16][0], "field", true], [Vector3(37.2, 15.8, -91.6), "field", true],
		[Vector3(24.4, 15.8, -91.4), "walk"], [Vector3(24.4, 15.8, -91.4), "hit", 8], [Vector3(21.2, 15.8, -91.9), "walk"],
		[PLATFORMS[17][0], "field", false], [PLATFORMS[18][0], "field", false], [Vector3(8.4, 16.4, -91.6), "field", false],
		[Vector3(0, 16.4, -92), "walk"], [Vector3(0, 16.4, -96.8), "walk"], [Vector3(1.2, 16.4, -97.6), "walk"], [Vector3(1.2, 16.4, -97.6), "hit", 9], [Vector3(0, 16.4, -99.4), "walk"],
		[PLATFORMS[21][0], "field", true], [PLATFORMS[22][0], "field", true], [Vector3(0, 17.8, -111.4), "field", true],
		[Vector3(0.4, 17.8, -113.2), "hit", 10], [Vector3(0, 17.8, -114.4), "walk"], [CAPS[2][0], "cap", 2], [PLATFORMS[23][0], "fly", false], [PLATFORMS[24][0], "field", false], [Vector3(0, 21.0, -130.2), "field", false],
		[Vector3(0, 21.0, -131.4), "walk"], [Vector3(0.4, 21.0, -132.2), "hit", 11], [Vector3(0, 21.0, -133.4), "walk"],
		[PLATFORMS[25][0], "field", true], [PLATFORMS[26][0], "field", true], [Vector3(0, 22.4, -145.2), "field", true],
		[Vector3(0, 22.4, -152), "walk"], [GOAL, "walk"],
	]


## The mist at the bottom of the valley.
static func mist_height(x: float, z: float) -> float:
	return LanternValley.mist_height(x, z)


# --- Building -----------------------------------------------------------------------------------

var landmark_position: Vector3 = TOWER + Vector3.UP * 13.0  ## the level intro looks here
var field: Node3D
var caps: Array[Node3D] = []
var _coins := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _grounds: Array[Vector3] = []
var _paper_lights: Array[Array] = []
var _tower_pieces: Array[Array] = []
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
	_build_world()
	_build_dust()
	_collect_grounds()
	Game.kill_y = _kill_height(SPAWN)
	Game.respawn_requested.connect(_on_respawn)
	ChallengesScript.add_to(self, "lantern")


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
		elif kind in ["Bounce", "Goal", "Plate"]:
			far = MACHINE_RANGE
		if far > 0.0:
			for look: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				# A shorter range set by the thing itself stays.
				if look.visibility_range_end == 0.0 or look.visibility_range_end > far:
					look.visibility_range_end = far


func _collect_grounds() -> void:
	for key: String in ISLANDS:
		_grounds.append(ISLANDS[key][0])
	_grounds.append_array(PLATES)
	_grounds.append(BRIDGE[0])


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
	var bridge := LanternParts.new(self, "LanternBridge")
	bridge.ground_lamps.append(LANTERNS[8][0])
	bridge.rampart(BRIDGE[0], BRIDGE[1], BRIDGE[2])
	_paper_lights.append_array(bridge.paper_lights)
	bridge.finish_far(FULL_RANGE)
	Parts.share_shadows(self, [
		["GardenStart", "GardenTerrace"],
		["GardenGarden", "GardenIsletA", "GardenOrchard"],
		["GardenIsletC", "GardenQuietA", "GardenYard"],
		["LanternBridge", "GardenCourt", "GardenIsletD", "GardenTop"],
	])


func _section(keys: Array) -> void:
	var parts := LanternParts.new(self, "Garden" + String(keys[0]).to_pascal_case())
	var path: Array[Array] = main_path()
	for i in range(1, path.size()):
		if path[i][1] in ["walk", "hit"] and path[i][0] != path[i - 1][0]:
			parts.route.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	var section_blossoms := 0
	for key: String in keys:
		var island: Array = ISLANDS[key]
		var way := PackedVector2Array(PAVING[key])
		parts.garden_way = way
		parts.ground_lamps = PackedVector3Array()
		for entry: Array in LANTERNS:
			if not entry[1] and _on_island(entry[0], island):
				parts.ground_lamps.append(entry[0])
		if LanternParts.LANTERN_NEW["stone_lanterns"]:
			for entry: Array in PROPS:
				if entry[0] == "stone" and _on_island(entry[1], island):
					parts.ground_lamps.append(entry[1])
		if key == "top":
			parts.ground_lamps.append(TOWER)
		parts.island(island[0], island[1], island[2])
		parts.pave_route(island[0], island[1], island[2], _paving_gaps(), way)
		if not LanternParts.LANTERN_NEW["land"]:
			_edge(parts, island)
		var garden_props: Array[Array] = []
		for entry in PROPS:
			if _on_island(entry[1], island):
				var kind: String = entry[0]
				var foot: Vector3 = entry[1]
				var size: float = entry[2]
				var yaw: float = entry[3]
				var visual_kind := ""
				if kind == "bells" and LanternParts.LANTERN_NEW["flowers"]:
					var center: Vector3 = island[0]
					var reach := LanternParts.table_reach(foot, center, island[1], island[2])
					foot = center.lerp(foot, clampf(0.83 / reach, 1.0, 1.55)) if reach > 0.01 else foot
				elif kind == "blossom":
					if section_blossoms == 0:
						section_blossoms += 1
					else:
						visual_kind = "pine"
				elif key == "start" and kind == "stone" and foot.x < 0.0:
					visual_kind = "post"
					yaw = 0.0
				parts.thing(kind, foot, size, yaw, visual_kind)
				garden_props.append([kind if visual_kind.is_empty() else visual_kind, foot, size, yaw])
		_dress_garden(parts, island, way, garden_props, path)
		if key == "orchard":
			parts.keep_block(BLOCK[0], BLOCK[1])
		if key == "top":
			_build_tower(parts)
	_paper_lights.append_array(parts.paper_lights)
	parts.finish_far(FULL_RANGE)


func _dress_garden(parts: LanternParts, island: Array, way: PackedVector2Array, props: Array[Array], path: Array[Array]) -> void:
	var anchors: Array[Array] = props.duplicate()
	for lamp in parts.ground_lamps:
		if not props.any(func(prop: Array) -> bool: return prop[0] == "stone" and prop[1] == lamp):
			anchors.append(["stone", lamp, 1.0, 0.0])
	var taken: Array[Vector3] = [GATE, GOAL, TOWER, BLOCK[0], SPAWN]
	taken.append_array(CRATES)
	taken.append_array(TREASURES)
	taken.append_array(PLATES)
	for list: Array in [PLATFORMS, CAPS, CAGES, CHECKPOINTS]:
		for entry: Array in list:
			taken.append(entry[0])
	for step: Array in path:
		taken.append(step[0])
	for prop_entry: Array in props:
		taken.append(prop_entry[1])
	parts.rim_rocks(island[0], island[1], island[2], way, taken)
	var broad: bool = minf(island[1], island[2]) >= 4.0
	var tufts := 0
	var mushrooms := 0
	for anchor in anchors:
		var kind: String = anchor[0]
		var foot: Vector3 = anchor[1]
		var size: float = anchor[2]
		var yaw: float = anchor[3]
		match kind:
			"blossom":
				_garden_scatter(parts, island, way, taken, foot, yaw, size, "petal", 5)
			"stone":
				_garden_scatter(parts, island, way, taken, foot, yaw, size, "stone", 2)
			"pine":
				if broad and tufts < 2:
					tufts += _garden_scatter(parts, island, way, taken, foot, yaw, size, "tuft", 1)
			"bells":
				if broad and mushrooms == 0:
					mushrooms += _garden_scatter(parts, island, way, taken, foot, yaw, size, "mushroom", 2)


func _garden_scatter(parts: LanternParts, island: Array, way: PackedVector2Array, taken: Array[Vector3],
		foot: Vector3, yaw: float, size: float, kind: String, count: int) -> int:
	var top: Vector3 = island[0]
	var placed := 0
	for i in 12:
		var angle := yaw + 2.39996 * i
		var radius := (0.68 + 0.13 * (i % 5)) * size
		var spot := foot + Vector3(cos(angle), 0.0, sin(angle)) * radius
		if not _on_island(spot, island, 0.84):
			continue
		if LanternParts.garden_way_distance(Vector2(spot.x - top.x, spot.z - top.z), way) < 1.65:
			continue
		if taken.any(func(p: Vector3) -> bool: return absf(p.y - spot.y) < 2.0 and Vector2(p.x - spot.x, p.z - spot.z).length() < 1.45):
			continue
		if parts.route.any(func(leg: PackedVector3Array) -> bool:
			return absf(leg[0].y - spot.y) < 0.2 and absf(leg[1].y - spot.y) < 0.2 and SnowParts.off_line(spot, leg[0], leg[1]) < 1.45):
			continue
		parts.garden_detail(kind, spot, angle, 0.78 + 0.11 * (i % 4), placed)
		placed += 1
		if placed == count:
			break
	return placed


## Low violet stones here and there beside the way over this garden, only to look at. They leave out
## everything that stands or walks there, the switched platforms and the rim where a jump lands.
func _edge(parts: LanternParts, island: Array) -> void:
	var top: Vector3 = island[0]
	if maxf(island[1], island[2]) < 4.0:
		return
	var taken: Array[Vector3] = [GATE, GOAL, TOWER, BLOCK[0]]
	for list: Array in [LANTERNS, CAGES, CHECKPOINTS]:
		for entry: Array in list:
			taken.append(entry[0])
	for entry in PROPS:
		taken.append(entry[1])
	taken.append_array(CRATES)
	var free := func(spot: Vector3) -> bool:
		if not _on_island(spot, island, 0.86):
			return false
		for enemy in ENEMIES:
			if absf(enemy[0].y - top.y) < 0.2 and SnowParts.off_line(spot, enemy[0], enemy[1]) < 1.6:
				return false
		for entry: Array in PLATFORMS + CAPS:
			if absf(entry[0].y - top.y) < 3.5 and Vector2(entry[0].x - spot.x, entry[0].z - spot.z).length() < 2.6:
				return false
		return taken.all(func(place: Vector3) -> bool: return absf(place.y - top.y) > 0.6 or Vector2(place.x - spot.x, place.z - spot.z).length() > 2.4)
	var blocks: Array[Array] = []
	var places := SnowParts.edge_places(parts.route, top.y, free)
	for i in places.size():
		if i % 5 < 3:
			blocks.append(places[i])
	if not blocks.is_empty():
		parts._look(SnowParts.edge_mesh(blocks, [LanternParts.MASONRY_LOW.lightened(0.12), LanternParts.MASONRY] as Array[Color], LanternParts.MASONRY.lightened(0.16)), &"", Transform3D.IDENTITY)


## Clearance used by the original procedural paving.
func _paving_gaps() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for entry in LANTERNS:
		out.append(entry[0])
	return out


## The great lantern has no range limit: it is the landmark visible from spawn and grows as you climb.
func _build_tower(parts: LanternParts) -> void:
	var pair := LanternModels.model_pair("night_great")
	var tower_matt: ArrayMesh = pair[0]
	var tower_glow: ArrayMesh = pair[1]
	var tower_pose := Parts.at(TOWER, Vector3.ONE * 1.02)
	if tower_matt != null or tower_glow != null:
		if tower_matt != null:
			_tower_pieces.append([tower_matt, &"", tower_pose])
			LanternParts.camera_mesh(parts._root, tower_matt, tower_pose, TOWER.y + 1.5)
		if tower_glow != null:
			_paper_lights.append([_brighten_great_paper(tower_glow), &"", tower_pose])
	else:
		var look := MeshInstance3D.new()
		look.name = "GreatLantern"
		look.mesh = ForestParts.model_mesh("lantern_great").duplicate() as ArrayMesh
		var glow := look.mesh.surface_get_material(1).duplicate() as StandardMaterial3D
		glow.disable_fog = true
		look.mesh.surface_set_material(1, glow)
		look.position = TOWER
		look.scale = Vector3.ONE * TOWER_SIZE
		look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(look)
	if tower_matt != null:
		# As drawn: the two plinth steps, the four pillars and what hangs between them.
		for mesh: ArrayMesh in pair:
			if mesh == null:
				continue
			for piece: PackedVector3Array in Parts.mesh_parts(mesh):
				var shape := ConvexPolygonShape3D.new()
				shape.points = tower_pose * piece
				var bounds := tower_pose * AABB(piece[0], Vector3.ZERO)
				for point: Vector3 in shape.points:
					bounds = bounds.expand(point)
				# Only what a body can reach, and nothing small: the roofs are high above.
				if bounds.position.y < TOWER.y + 5.0 and bounds.size.y >= 0.5:
					parts._add_shape(shape, Vector3.ZERO)
		return
	parts.solid_prism(TOWER + Vector3.UP * 1.2 * TOWER_SIZE, 6.4 * TOWER_SIZE, 6.4 * TOWER_SIZE, 1.2 * TOWER_SIZE)
	parts.solid_prism(TOWER + Vector3.UP * 20.0 * TOWER_SIZE, 5.0 * TOWER_SIZE, 5.0 * TOWER_SIZE, 20.0 * TOWER_SIZE)


static func _brighten_great_paper(source: ArrayMesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	var low := Color("ffea9e")
	var high := Color("ffbe58")
	for i in verts.size():
		var t := clampf((verts[i].y - 3.1) / 5.6, 0.0, 1.0)
		colors[i] = low.lerp(high, t)
	return Parts._colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


func _on_island(pos: Vector3, island: Array, margin := 1.0) -> bool:
	var top: Vector3 = island[0]
	if absf(pos.y - top.y) > 0.1:
		return false
	return LanternParts.table_reach(pos, top, island[1], island[2]) < margin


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


func _build_machines() -> void:
	LanternModels.prepare_swap_looks()
	for i in PLATES.size():
		_put(PlateScript.new(), "Plate%d" % i, PLATES[i])
	for i in CAPS.size():
		var cap := BounceScript.new()
		cap.name = "Bounce%d" % i
		cap.setup(CAPS[i][0], CAPS[i][1], Vector3.ZERO, CAPS[i][2])
		add_child(cap)
		caps.append(cap)
	field = FieldScript.new()
	field.name = "Lanterns"
	var rim := LanternModels.amber_rim() if LanternParts.LANTERN_NEW["switch_pads"] else PackedVector2Array()
	field.setup(PLATFORMS, LANTERNS, rim)
	add_child(field)


# --- Coins --------------------------------------------------------------------------------------

func _place_coins() -> void:
	_line(Vector3(0, 0, 5.4), Vector3(0, 0, 1.4), 4)
	_coins.append(PLATFORMS[0][0] + Vector3.UP * 0.7)
	_over([1, 2])
	_line(Vector3(0, 4.6, -13.6), Vector3(0, 4.6, -16.6), 3)
	_over([3, 4, 5])
	_ring(Vector3(19.4, 5.4, -17.3), 1.6, 4)
	_line(Vector3(0, 5.6, -35.6), Vector3(0, 5.6, -39), 3)
	_ring(Vector3(-4.8, 5.6, -40.6), 1.6, 4)
	_over([6, 7, 8, 9, 10, 11])
	_line(Vector3(50, 10, -42), Vector3(55, 10, -42.8), 4)
	_rise(CAPS[0][0], 1.4, 2.8, 2)
	_over([12, 13])
	_rise(CAPS[1][0], 1.4, 2.8, 2)
	_over([14])
	_rise(CAPS[3][0], 1.6, 5.4, 4)
	# The quiet way pays a little more for its length.
	_ring(Vector3(69, 10.9, -53.6), 1.8, 5)
	_line(PLATES[0], PLATES[0], 1)
	_line(Vector3(69.6, 12.2, -66), Vector3(70.4, 12.2, -68.4), 3)
	_line(PLATES[1], PLATES[1], 1)
	_ring(Vector3(66.6, 13.7, -80), 1.6, 5)
	_line(Vector3(57, 15.4, -86), Vector3(57, 15.4, -89), 3)
	_over([15, 16])
	_line(Vector3(36.4, 15.8, -91.6), Vector3(26.4, 15.8, -91.6), 6)
	_over([17, 18])
	_line(Vector3(7, 16.4, -91.6), Vector3(3, 16.4, -91.6), 3)
	_over([19, 20])
	_over([21, 22])
	_rise(CAPS[2][0], 1.4, 2.8, 2)
	_over([23, 24, 25, 26])
	_line(Vector3(-2, 22.4, -147), Vector3(-2, 22.4, -157.4), 5)
	_line(Vector3(2, 22.4, -149), Vector3(2, 22.4, -157.4), 4)
	_over([27, 28])
	var coins := CoinFieldScript.new()
	coins.name = "Coins"
	add_child(coins)
	coins.place(_coins)


## Straight up over a mushroom.
func _rise(pad: Vector3, from: float, to: float, count: int) -> void:
	for i in count:
		_coins.append(pad + Vector3.UP * lerpf(from, to, i / float(count - 1)))


## One coin over each of these switched platforms.
func _over(which: Array) -> void:
	for i: int in which:
		_coins.append(PLATFORMS[i][0] + Vector3.UP * 0.75)


## Straight row on the ground.
func _line(from: Vector3, to: Vector3, count: int) -> void:
	for i in count:
		_coins.append(from.lerp(to, i / float(maxi(count - 1, 1))) + Vector3.UP * 0.7)


func _ring(center: Vector3, radius: float, count: int) -> void:
	for i in count:
		var angle := TAU * i / count
		_coins.append(center + Vector3(sin(angle) * radius, 0.7, cos(angle) * radius))


# --- Sky, light and background ------------------------------------------------------------------

func _build_sky() -> void:
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color("0c1638")
	sky_look.sky_horizon_color = Color("1f356e")
	sky_look.sky_curve = 0.12
	sky_look.ground_horizon_color = Color("1f356e")
	sky_look.ground_bottom_color = Color("101c42")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9dc2c8")
	env.ambient_light_energy = 0.74
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("1f356e")
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-40, -36, 0)
	sun.light_color = Color(0.86, 0.90, 1.0)
	sun.light_energy = 0.62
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
	if DisplayServer.get_name() == "headless":
		multi.set_meta(&"places", places)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = far
	add_child(node)


# --- The valley -----------------------------------------------------------------------------------

## Everything around the way that nobody can reach: one lit mesh (mist, far gardens, hills) and one
## that shines by itself (moon, stars, paper lanterns that drift up out of the valley).
func _build_world() -> void:
	var pieces: Array[Array] = [[LanternValley.build_river(), &"", Transform3D.IDENTITY]]
	pieces.append_array(_tower_pieces)
	_tower_pieces.clear()
	var lights: Array[Array] = _paper_lights.duplicate()
	_paper_lights.clear()
	LanternValley.add_house_groups(pieces, lights)
	LanternValley.add_distant_islands(pieces, DISTANT_GARDENS)
	LanternValley.add_hills(pieces, _rng)
	LanternValley.add_moon_and_stars(lights, _rng, _plate)
	LanternValley.add_sky_lanterns(lights, _rng, _way_distance, _paper)
	var world := MeshInstance3D.new()
	world.name = "World"
	world.mesh = Parts.merge(pieces)
	world.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(world)
	var night := MeshInstance3D.new()
	night.name = "NightLights"
	night.mesh = Parts.merge(lights)
	var glow := ShaderMaterial.new()
	glow.shader = NightLightsShader
	_style_night_lights(glow)
	Game.settings_changed.connect(_style_night_lights.bind(glow))
	night.mesh.surface_set_material(0, glow)
	night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(night)


func _style_night_lights(glow: ShaderMaterial) -> void:
	var calm := Motion.reduced()
	glow.set_shader_parameter("lantern_travel", 0.45 if calm else 0.9)
	glow.set_shader_parameter("star_twinkle", 0.0 if calm else 0.45)


func _way_distance(pos: Vector3) -> float:
	var nearest := INF
	for key: String in ISLANDS:
		var top: Vector3 = ISLANDS[key][0]
		nearest = minf(nearest, Vector2(top.x - pos.x, top.z - pos.z).length() - maxf(ISLANDS[key][1], ISLANDS[key][2]))
	for entry in PLATFORMS:
		nearest = minf(nearest, Vector2(entry[0].x - pos.x, entry[0].z - pos.z).length() - 1.7)
	return minf(nearest, Vector2(BRIDGE[0].x - pos.x, BRIDGE[0].z - pos.z).length() - BRIDGE[1] * 0.5)


## Flat round plate that looks to +Z.
static func _plate(radius: float, color: Color, sides: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in sides:
		verts.append(Vector3(sin(TAU * i / sides), cos(TAU * i / sides), 0) * radius)
		normals.append(Vector3.BACK)
		colors.append(color)
	for i in range(1, sides - 1):
		indices.append_array(PackedInt32Array([0, i, i + 1]))
	return LanternParts._colored_mesh(verts, normals, colors, indices)


## Paper lantern that floats: warm, brighter below, where the flame is.
static func _paper(alpha := 1.0) -> ArrayMesh:
	var shade := Parts.cylinder(0.62, 0.42, 1.1, 6)
	shade.cap_top = false
	var arrays := shade.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	var low := Color(1.0, 0.92, 0.58, alpha)
	var high := Color(1.0, 0.60, 0.26, alpha)
	for point in points:
		colors.append(low.lerp(high, point.y / shade.height + 0.5))
	return LanternParts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


## Fireflies around the player.
func _build_dust() -> void:
	var grain := Parts.ball(0.05, 4)
	grain.material = LanternParts.unshaded(Color(1.0, 0.92, 0.46))
	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.mesh = grain
	_dust.amount = 30
	_dust.lifetime = 5.0
	_dust.preprocess = 5.0
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(13, 3.0, 13)
	_dust.direction = Vector3(1, 0.1, 0.3)
	_dust.spread = 70.0
	_dust.gravity = Vector3.ZERO
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 0.8
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dust)
	_dust.global_position = SPAWN + Vector3.UP * 2.0
