extends Node3D
## "Kar Tepeleri": a climb over snowy peaks. Forward is -Z, then -X, -Z, +X, -Z, and at last
## around the summit. Three things level 1 does not have, each met four times on the way
## (safe, harder, combined, finale):
##   ice    - slippery floor:        pond, bridge with a corner, river with beetles, summit steps
##   plates - cracked snow that falls: over a snow bed, over the void, between ice, summit steps
##   wind   - columns of rising air:  onto a cliff, two in a row over the void, off ice, summit
## All key positions are in the data block below; every y is the height of the ground there.

const Parts := preload("res://scripts/level_parts.gd")
const SnowParts := preload("res://scripts/levels/parts_snow.gd")
const CoinFieldScript := preload("res://scripts/things/coin_field.gd")
const CageScript := preload("res://scripts/things/cage.gd")
const CrateScript := preload("res://scripts/things/crate.gd")
const EnemyScript := preload("res://scripts/things/enemy.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")
const GateScript := preload("res://scripts/things/gate.gd")
const ChallengesScript := preload("res://scripts/things/challenges.gd")
const ChallengeList := preload("res://scripts/things/challenge_list.gd")
const GoalScript := preload("res://scripts/things/goal.gd")
const Arena := preload("res://scripts/levels/arena_snow.gd")
const TreasureScript := preload("res://scripts/things/treasure.gd")
const HintScript := preload("res://scripts/things/hint.gd")
const CrumblePlateScript := preload("res://scripts/things/crumble_plate.gd")
const WindColumnScript := preload("res://scripts/things/wind_column.gd")
const Motion := preload("res://scripts/motion.gd")

# --- Layout data --------------------------------------------------------------------------------

## A fall ends this far below the lowest ground near the player, so nobody falls for seconds.
const FALL_DEPTH := 12.0
const FALL_LOOK_AROUND := 28.0
const FRIENDS_NEEDED := 3
## Enemies and crates farther away than this are not drawn.
const SMALL_THINGS_RANGE := 50.0
## Gold, silver, bronze in seconds, including the trip across the bridge and the fight.
const MEDAL_TIMES: Array[float] = [110.0, 180.0, 290.0]

const SPAWN := Vector3(0, 0, 8)

## Land: height, ovals [centre x, centre z, x radius, z radius], kind, depth (see parts_meadow.gd).
const ISLANDS := {
	"start": [0.0, [[0, 0, 10, 12], [-9, 3, 7, 6.5], [8, -2, 6.5, 8]], "root"],
	"shelf": [1.0, [[0, -20.5, 8.5, 6.5], [6, -22.5, 5, 4]], "root"],
	"floe": [1.4, [[-17.8, -25.7, 2.4, 2.4]], "root"],
	"camp": [1.8, [[-22, -43, 7, 7.5], [-23, -52, 8, 6.5]], "root"],
	"bed": [-0.2, [[-35.5, -43, 7, 5]], "root"],
	"ridge": [1.8, [[-48, -43, 8.5, 8.5], [-54, -37.5, 5.5, 5.5]], "root"],
	"perch": [4.2, [[-47, -75.2, 8.5, 7.5], [-54, -78.5, 5, 6], [-50.5, -85, 7, 6]], "root"],
	"cliff": [10.4, [[-47, -91, 8.5, 8], [-53, -94, 6, 6.5]], "slab", 2.2],
	"cliff_foot": [8.2, [[-42.8, -91.5, 4.3, 7.4], [-49, -96, 8, 5.4]], "base", 4.0],
	"needle": [13.6, [[-29.6, -91, 2.8, 2.8]], "root"],
	"islet": [14.8, [[-39.7, -99.2, 3, 3]], "root"],
	"high": [17.0, [[-12, -91, 8.6, 8], [-17, -97, 5, 5], [-8, -85, 5.5, 4.5]], "root"],
	"ledge": [12.2, [[-16.5, -105, 4, 3.6]], "root"],
	"gate": [22.6, [[21, -118, 11.5, 10.4], [12, -113.5, 6, 6], [31, -121, 6, 6]], "root"],
	"peak": [23.4, [[21, -143, 12.5, 12.5], [31.5, -149.5, 5.8, 5.8], [11, -148, 6, 6]], "root"],
}
## Ice over the void: centre of the top, size.
const ICE_SLABS: Array[Array] = [
	[Vector3(0, 1, -35), Vector3(4, 1, 12)],
	[Vector3(-5.5, 1, -43), Vector3(15, 1, 4)],
	[Vector3(4.45, 17, -91), Vector3(10.9, 1, 5)],
	[Vector3(21, 17, -95), Vector3(6.2, 1, 13)],
]
## Frozen pond on the first island: centre, radius.
const POND: Array = [Vector3(0, 0.06, -3), 4.6]
## Cracked plates (square, 3 m unless listed in PLATE_SIZES): centre of the top.
const PLATES: Array[Vector3] = [
	Vector3(-30.7, 1.8, -43), Vector3(-34.25, 1.8, -43), Vector3(-37.5, 1.8, -43),
	Vector3(-48, 2.4, -56.55), Vector3(-42.4, 3.0, -60.35), Vector3(-48, 3.6, -64.2),
	Vector3(15.15, 17, -91),
]
## Wider plates, where a running jump needs the room: index -> width. The ones after PLATES are
## those of the climb.
const PLATE_SIZES := {1: 3.5, 3: 3.6, 4: 3.6, 5: 3.6, 6: 3.6, 7: 3.6, 8: 3.6}
## Wind: foot of the column, height the player is carried to, radius.
const WINDS: Array[Array] = [
	[Vector3(-47, 4.2, -80), 11.9, 1.9],
	[Vector3(-35.2, 4, -91), 15.6, 2.1],
	[Vector3(-23.4, 7, -91), 18.5, 2.1],
	[Vector3(21, 10, -104.6), 24.1, 2.1],
	[Vector3(26.45, 29.5, -150.78), 38.5, 2.1],
	# Not on the main path: back up from the hidden ledge.
	[Vector3(-14.4, 12.2, -105.8), 18.6, 1.6],
]
## Steps around the summit: kind of each step, from the ground up. The last wind follows them.
const CLIMB: Array[StringName] = [&"ice", &"plate", &"ice", &"plate", &"snow"]
const CLIMB_RING := {"radius": 9.5, "first_angle": -28.0, "angle_step": -38.0, "rise": 1.5, "size": 1.9, "first_size": 2.35}
const SUMMIT := Vector3(21, 37, -143)
const SUMMIT_LIGHT := SUMMIT + Vector3(-1.4, 13.1, -6.2)
const SUMMIT_VIEWS: Array[Vector3] = [SPAWN, Vector3(0, 1, -18), Vector3(21, 17, -97)]
const SUMMIT_RADIUS := 6.3
const MOUNTAIN_FOOT := 7.2
const MOUNTAIN_NECK := 3.8
## Two rock walls for wall jumps, a short cut past the steps into the last wind: foot, size.
const SHAFT: Array[Array] = [
	[Vector3(29.5, 23.4, -150.6), Vector3(1.6, 7.5, 3.4)], [Vector3(34.1, 23.4, -150.6), Vector3(1.6, 9.5, 3.4)],
]
## The rock on the ridge that needs the jump after a ground pound: foot, size.
const POUND_ROCK: Array = [Vector3(-52.5, 1.8, -40), Vector3(3.6, 5.0, 3.6)]

## Caged friends: position, yaw in degrees, move needed ("" = on or next to the main path).
const CAGES: Array[Array] = [
	[Vector3(-4.5, 1, -22), 0.0, ""],
	[Vector3(-42, 4.2, -76), 0.0, ""],
	[Vector3(-39.7, 14.8, -100.3), 0.0, "dive"],
	[Vector3(-9, 17, -95.5), -90.0, ""],
	[Vector3(-52.5, 6.8, -40), 90.0, "pound jump"],
]
## Checkpoints: position, yaw of the way forward (0 = -Z, 90 = -X, -90 = +X).
const CHECKPOINTS: Array[Array] = [
	[Vector3(-18.5, 1.8, -43), 90.0],
	[Vector3(-47, 4.2, -70.5), 0.0],
	[Vector3(-16.5, 17, -91), -90.0],
	[Vector3(21, 22.6, -111), 0.0],
	[Vector3(21, 23.4, -133), 0.0],
]
const GATE := Vector3(21, 22.6, -120)
const GOAL := SUMMIT

## Hidden treasures (ground below them): in the cave behind the frozen waterfall; in the snow bed
## under the cracked plates; on a ledge below the back of the high island.
const TREASURES: Array[Vector3] = [Vector3(-51.3, 4.2, -87.4), Vector3(-35.5, -0.2, -39.6), Vector3(-18.0, 12.2, -104.2)]

const CRATES: Array[Vector3] = [
	Vector3(6, 0, 4), Vector3(-26, 1.8, -39.5), Vector3(-42.4, 1.8, -47), Vector3(-52.5, 10.4, -93),
	Vector3(28, 22.6, -112), Vector3(29, 23.4, -137.5),
]
## Enemies: one end of the walk, other end, spiky.
const ENEMIES: Array[Array] = [
	[Vector3(0, 1, -23), Vector3(5.5, 1, -23), false],
	[Vector3(-22, 1.8, -39), Vector3(-22, 1.8, -44.5), false],
	[Vector3(-45, 1.8, -47.5), Vector3(-51.5, 1.8, -47.5), false],
	[Vector3(-51, 4.2, -73.5), Vector3(-44.5, 4.2, -73.5), false],
	[Vector3(-44, 10.4, -94), Vector3(-44, 10.4, -88), false],
	[Vector3(-12, 17, -87), Vector3(-12, 17, -94.5), false],
	[Vector3(5.5, 17, -89.5), Vector3(5.5, 17, -92.5), true],
	[Vector3(16, 22.6, -114.5), Vector3(26, 22.6, -114.5), false],
	[Vector3(30, 23.4, -140), Vector3(30, 23.4, -146), true],
	[Vector3(12, 23.4, -140), Vector3(12, 23.4, -147), false],
]
## Hints: position, zone size, text. Button names match the touch buttons.
const HINTS: Array[Array] = [
	[Vector3(0, 0, 3.5), Vector3(12, 4, 2.5), "Buz kaygan! Dönmeden önce yavaşla."],
	[Vector3(0, 1, -26), Vector3(10, 4, 2), "Dar buz! Köşede acele etme."],
	[Vector3(-27, 1.8, -43), Vector3(2.5, 4, 9), "Çatlak kar düşer! Durma, koş."],
	[Vector3(-52.5, 1.8, -36.7), Vector3(5, 4, 3), "Havada Yuvarlan, yere değince Zıpla!"],
	[Vector3(-47, 4.2, -76.5), Vector3(9, 4, 2), "Rüzgâra gir, seni yukarı taşır!"],
	[Vector3(-39.8, 10.4, -91), Vector3(2.4, 4, 6), "Boşluktaki rüzgâra atla!"],
	[Vector3(-35.2, 14, -92), Vector3(3.6, 3, 2.4), "Karşı adaya: havada Vur, ileri atıl!"],
	[Vector3(21, 23.4, -131.5), Vector3(12, 4, 2), "Buz tacına tırman!"],
	[Vector3(-7.0, 1, -22.6), Vector3(2.4, 4, 3), "Kestirme: Zıpla, havada Vur!"],
	[Vector3(31.8, 23.4, -147.6), Vector3(4, 4, 2.4), "Kestirme: duvardan duvara zıpla!"],
]
const PINES: Array[Array] = [
	[Vector3(-14, 0, 5.6), 1.1], [Vector3(-7.6, 0, 7.2), 1.2], [Vector3(12, 0, -5.4), 1.2], [Vector3(7.5, 0, -1.5), 1.0], [Vector3(-7.2, 0, -3.5), 0.9], [Vector3(5.2, 0, -8.6), 1.1],
	[Vector3(-6.5, 1, -19), 0.9], [Vector3(6.8, 1, -19.5), 1.1],
	[Vector3(-17.5, 1.8, -46.75), 1.1], [Vector3(-29.0, 1.8, -49.6), 0.9], [Vector3(-22.6, 1.8, -56), 1.3],
	[Vector3(-43, 1.8, -37.6), 1.2], [Vector3(-56, 1.8, -36), 1.2],
	[Vector3(-56, 4.2, -76), 1.2], [Vector3(-41, 4.2, -71.5), 0.9],
	[Vector3(-53.4, 10.4, -88), 1.0], [Vector3(-43, 10.4, -96.8), 1.1],
	[Vector3(-15, 17, -96.6), 1.0], [Vector3(-8, 17, -85.5), 1.2],
	[Vector3(13, 22.6, -113), 1.2], [Vector3(30, 22.6, -117.5), 1.1], [Vector3(12.4, 22.6, -122.5), 0.9],
	[Vector3(32, 23.4, -142.5), 1.0], [Vector3(8.6, 23.4, -150), 1.3], [Vector3(20.5, 23.4, -153.4), 1.0],
]
## Snowy rocks: foot, radius, height.
const ROCKS: Array[Array] = [
	[Vector3(-4.5, 0, 8.2), 1.2, 1.4], [Vector3(-50.5, 10.4, -96), 1.3, 2.0],
	[Vector3(15, 22.6, -119.5), 1.6, 2.6], [Vector3(27, 22.6, -119.5), 1.6, 2.6],
]
## Snowmen: foot, yaw in degrees of the face (0 = +Z).
const SNOWMEN: Array[Array] = [
	[Vector3(3.6, 0, 3.4), -20.0], [Vector3(16.2, 22.6, -110.8), 25.0], [Vector3(-16.6, 1.8, -47.0), 60.0],
]
## Log cabins: foot, yaw in degrees of the door (0 = +Z).
const CABINS: Array[Array] = [
	[Vector3(-10.5, 0, 1.2), 65.0], [Vector3(-27, 1.8, -53.6), 25.0], [Vector3(-18.2, 1.8, -53.4), -20.0],
]
## Groups of ice crystals: foot, size.
const CRYSTALS: Array[Array] = [
	[Vector3(9.8, 0, 1.6), 1.1], [Vector3(9.2, 1, -23.6), 0.9], [Vector3(-56.2, 4.2, -80.6), 1.2], [Vector3(-54.2, 4.2, -87.2), 0.8],
	[Vector3(-19.4, 17, -98.2), 1.1], [Vector3(9, 22.6, -114.6), 1.4], [Vector3(33.4, 22.6, -122), 1.5],
	[Vector3(12.6, 23.4, -136.6), 1.2],
]
## Arches of ice over the way: foot, width inside, yaw.
const ARCHES: Array[Array] = [[Vector3(0, 1, -25.2), 4.4, 0.0], [Vector3(-5, 17, -91), 5.0, 90.0]]
## Lamps and fences: model, foot, yaw, size.
const PROPS: Array[Array] = [
	["hub_lamp", Vector3(-3.4, 0, 6), 0.0, 1.0], ["hub_lamp", Vector3(3.2, 0, -10), 0.0, 1.0],
	["hub_lamp", Vector3(-18, 1.8, -40), 0.0, 1.0], ["hub_lamp", Vector3(-23.2, 1.8, -51), 0.0, 1.0],
	["hub_lamp", Vector3(18, 22.6, -110), 0.0, 1.0],
	["fence", Vector3(-12.5, 0, 8.4), -30.0, 1.0], ["fence", Vector3(-15.4, 0, 1.0), 80.0, 1.0], ["fence", Vector3(4.6, 0, 9.8), 25.0, 1.0],
	["fence", Vector3(-24.5, 1.8, -36.6), 10.0, 1.0], ["fence", Vector3(-30.2, 1.8, -52), 80.0, 1.0],
	["fence", Vector3(-54.4, 4.2, -73.4), 60.0, 1.0], ["fence", Vector3(-4.2, 17, -83.4), 30.0, 1.0],
]
## Land in the distance, out of reach: top, radius, with a cabin, yaw in degrees.
const FAR_SHELVES: Array[Array] = [[Vector3(33, 1.5, -33), 9.5, true, -35.0], [Vector3(-80, 1.0, -58), 9.0, false, 60.0]]
const IGLOO: Array = [Vector3(-21, 1.8, -47.9), 2.0]


static var ISLAND_TOP := _tops()  ## centre of the first oval of each land


static func _tops() -> Dictionary:
	var tops := {}
	for key: String in ISLANDS:
		var one: Array = ISLANDS[key][1][0]
		tops[key] = Vector3(one[0], ISLANDS[key][0], one[1])
	return tops


## The way through the level, for the tests: [point on the ground, how to get there].
## "walk" covers running and plain jumps; "wind" names the column that is used on the way (index).
static func main_path() -> Array[Array]:
	var path: Array[Array] = [
		[SPAWN, "walk"], [Vector3(0, 0, 3), "walk"], [Vector3(0, 0.06, -3), "walk"], [Vector3(0, 0, -10.5), "walk"],
		[Vector3(0, 1, -16), "walk"], [Vector3(0, 1, -25.5), "walk"],
		[Vector3(0, 1, -31), "walk"], [Vector3(0, 1, -42.5), "walk"], [Vector3(-11, 1, -43), "walk"],
		[Vector3(-17, 1.8, -43), "walk"], [Vector3(-27.5, 1.8, -43), "walk"],
		[PLATES[0], "walk"], [PLATES[1], "walk"], [PLATES[2], "walk"],
		[Vector3(-41.5, 1.8, -43), "walk"], [Vector3(-48, 1.8, -49.5), "walk"],
		[PLATES[3], "walk"], [PLATES[4], "walk"], [PLATES[5], "walk"],
		[Vector3(-47, 4.2, -70), "walk"], [Vector3(-47, 4.2, -77), "walk"],
		[Vector3(-47, 10.4, -85.5), "wind", 0], [Vector3(-40.5, 10.4, -91), "walk"],
		[ISLAND_TOP.needle, "wind", 1], [Vector3(-17.5, 17, -91), "wind", 2],
		[Vector3(-5, 17, -91), "walk"], [Vector3(0.5, 17, -91), "walk"], [Vector3(8.6, 17, -91), "walk"],
		[PLATES[6], "walk"], [Vector3(20.5, 17, -91), "walk"], [Vector3(21, 17, -99.5), "walk"],
		[Vector3(21, 22.6, -110), "wind", 3], [Vector3(21, 22.6, -118.5), "walk"],
		[Vector3(21, 22.6, -126.5), "walk"], [Vector3(21, 23.4, -132.5), "walk"],
	]
	for i in CLIMB.size():
		path.append([climb_step(i), "walk"])
	path.append([Arena.LANDING, "wind", 4])
	path.append([Arena.PORCH, "walk"])
	path.append([Arena.ENTRY, "walk"])
	path.append([Arena.CENTER + Vector3.LEFT * 8.0, "boss"])
	path.append([Arena.ENTRY, "walk"])
	path.append([Arena.PORCH, "walk"])
	path.append([Arena.LANDING, "walk"])
	path.append([GOAL, "walk"])
	return path


static func climb_step(index: int) -> Vector3:
	var center: Vector3 = ISLAND_TOP.peak
	var angle := deg_to_rad(CLIMB_RING.first_angle + CLIMB_RING.angle_step * index)
	return center + Vector3(sin(angle) * CLIMB_RING.radius, CLIMB_RING.rise * (index + 1), cos(angle) * CLIMB_RING.radius)


# --- Building -----------------------------------------------------------------------------------

var landmark_position := SUMMIT_LIGHT
var boss: Node3D
var _coins := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _grounds: Array[Vector3] = []
var _snowfall: CPUParticles3D
var _tick := 0
var _legs: Array[PackedVector3Array] = []
var _window_paint: StandardMaterial3D
var _window_time := 0.0


func _ready() -> void:
	_rng.seed = 20261226
	Game.friends_needed = FRIENDS_NEEDED
	Game.medal_times = MEDAL_TIMES.duplicate()
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	_build_sky()
	_build_sections()
	_build_summit_views()
	_build_things()
	_limit_ranges()
	_place_coins()
	_scatter_snow()
	_build_clouds()
	_build_backdrop()
	_build_window_light()
	_build_snowfall()
	_collect_grounds()
	Game.kill_y = _kill_height(SPAWN)
	Game.respawn_requested.connect(_on_respawn)
	ChallengesScript.add_to(self, "snow")


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % 10 == 0 and is_instance_valid(Game.player):
		Game.kill_y = _kill_height(Game.player.global_position)


func _process(delta: float) -> void:
	_flicker_windows(delta)
	if is_instance_valid(Game.player):
		_snowfall.global_position = Game.player.global_position + Vector3.UP * 8.0


func _flicker_windows(delta: float) -> void:
	var alpha := 1.0
	if not Motion.reduced():
		_window_time += delta
		alpha = 0.83 + 0.11 * sin(_window_time * 2.6) + 0.06 * sin(_window_time * 6.7)
	if _window_paint.albedo_color.a != alpha:
		_window_paint.albedo_color.a = alpha


func _collect_grounds() -> void:
	for key: String in ISLANDS:
		if ISLANDS[key][2] != "base":
			for one: Array in ISLANDS[key][1]:
				_grounds.append(Vector3(one[0], ISLANDS[key][0], one[1]))
	for entry in ICE_SLABS:
		_grounds.append(entry[0])
	_grounds.append_array(PLATES)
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


## Each section is one merged mesh, so what is behind the camera is not drawn.
func _build_sections() -> void:
	var legs := _route()
	var openings := _kerb_openings(legs)
	_section("Start", ["start", "shelf", "floe"], [0, 1], legs, openings)
	_section("Camp", ["camp", "bed", "ridge"], [], legs, openings)
	_section("Perch", ["perch", "cliff", "cliff_foot"], [], legs, openings)
	_section("Needle", ["needle", "islet"], [], legs, openings)
	_section("High", ["high", "ledge"], [2, 3], legs, openings)
	_section("Gate", ["gate"], [], legs, openings)
	_section("Peak", ["peak"], [], legs, openings)


## The way on foot, drawn as trodden snow, and small paths to the doors.
func _route() -> Array[PackedVector3Array]:
	var legs: Array[PackedVector3Array] = []
	var path := main_path()
	for i in range(1, path.size()):
		if path[i][1] == "walk" and path[i][0].y < SUMMIT.y - 7.0:
			legs.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	legs.append(PackedVector3Array([Vector3(0, 0, 4), Vector3(-7.6, 0, 2.6)]))
	legs.append(PackedVector3Array([Vector3(-24.2, 1.8, -43), Vector3(-25.2, 1.8, -50.4)]))
	legs.append(PackedVector3Array([Vector3(-18.3, 1.8, -43), Vector3(-18.6, 1.8, -50.4)]))
	legs.append(PackedVector3Array([Vector3(-48, 4.2, -77), Vector3(-51.2, 4.2, -85)]))
	return legs


func _section(section_name: String, islands: Array, slabs: Array, legs: Array[PackedVector3Array], openings: Array[PackedVector3Array]) -> void:
	var parts := SnowParts.new(self, "Snow" + section_name)
	for key: String in islands:
		parts.land(ISLANDS[key], legs, key, openings, POND)
		_dress(parts, key)
		if not SnowParts.SNOW_NEW["stones"]:
			parts.edge_blocks(_edge_blocks(key))
	for index: int in slabs:
		parts.ice_slab(ICE_SLABS[index][0], ICE_SLABS[index][1])
	match section_name:
		"Start":
			parts.ice_disc(POND[0], POND[1], 0.06)
			parts.far_shelf(FAR_SHELVES[0][0], FAR_SHELVES[0][1], FAR_SHELVES[0][2], deg_to_rad(FAR_SHELVES[0][3]))
		"Camp":
			parts.block(POUND_ROCK[0], POUND_ROCK[1])
			parts.igloo(IGLOO[0], IGLOO[1], deg_to_rad(20))
			parts.far_shelf(FAR_SHELVES[1][0], FAR_SHELVES[1][1], FAR_SHELVES[1][2], deg_to_rad(FAR_SHELVES[1][3]))
		"Perch":
			parts.ice_curtain(Vector3(-54.6, 8.9, -86.6), Vector3(-48.0, 8.9, -83.1), 3.3)
		"Peak":
			_build_climb(parts)
			for wall in SHAFT:
				parts.block(wall[0], wall[1])
	parts.finish()


func _kerb_openings(legs: Array[PackedVector3Array]) -> Array[PackedVector3Array]:
	var openings := legs.duplicate()
	for slab: Array in ICE_SLABS:
		var center: Vector3 = slab[0]
		var size: Vector3 = slab[1]
		var span := Vector3(size.x * 0.5 + 1.5, 0.0, 0.0) if size.x > size.z else Vector3(0.0, 0.0, size.z * 0.5 + 1.5)
		openings.append(PackedVector3Array([center - span, center + span]))
	for plate: Vector3 in PLATES:
		openings.append(PackedVector3Array([plate]))
	for wind: Array in WINDS:
		openings.append(PackedVector3Array([wind[0]]))
	openings.append(PackedVector3Array([Vector3(-6.4, 1, -22.9), ISLAND_TOP.floe, Vector3(-22.4, 1.8, -38.5)]))
	openings.append(PackedVector3Array([Vector3(-35.2, 14, -91), ISLAND_TOP.islet, ISLAND_TOP.needle]))
	openings.append(PackedVector3Array([Vector3(-48, 4.2, -77), TREASURES[0]]))
	openings.append(PackedVector3Array([Vector3(-17, 17, -97.5), TREASURES[2]]))
	openings.append(PackedVector3Array([Vector3(21, 23.4, -132.5), climb_step(0)]))
	openings.append(PackedVector3Array([Vector3(29.5, 23.4, -150.6), Vector3(34.1, 23.4, -150.6)]))
	openings.append(PackedVector3Array([GATE, GOAL, POUND_ROCK[0], IGLOO[0]]))
	for list: Array in [CAGES, CHECKPOINTS, PINES, ROCKS, SNOWMEN, CABINS, CRYSTALS, ARCHES]:
		for entry: Array in list:
			openings.append(PackedVector3Array([entry[0]]))
	for entry: Array in PROPS:
		openings.append(PackedVector3Array([entry[1]]))
	for spot: Vector3 in CRATES:
		openings.append(PackedVector3Array([spot]))
	for entry: Dictionary in ChallengeList.of("snow"):
		openings.append(PackedVector3Array([entry.post]))
		for spot: Vector3 in entry.get("marks", entry.get("drops", [])):
			openings.append(PackedVector3Array([spot]))
	return openings


## Everything that stands on this land.
func _dress(parts: SnowParts, key: String) -> void:
	for entry in PINES:
		if _room(entry[0], key) > 0.0:
			parts.pine(entry[0], entry[1])
	for entry in ROCKS:
		if _room(entry[0], key) > 0.0:
			parts.rock(entry[0], entry[1], entry[2])
	for entry in SNOWMEN:
		if _room(entry[0], key) > 0.0:
			parts.snowman(entry[0], deg_to_rad(entry[1]))
	for entry in CABINS:
		if _room(entry[0], key) > 0.0:
			parts.cabin(entry[0], deg_to_rad(entry[1]))
	for entry in CRYSTALS:
		if _room(entry[0], key) > 0.0:
			parts.crystals(entry[0], entry[1])
	for entry in ARCHES:
		if _room(entry[0], key) > 0.0:
			parts.ice_arch(entry[0], entry[1], deg_to_rad(entry[2]))
	for entry in PROPS:
		if _room(entry[1], key) > 0.0:
			parts.prop(entry[0], entry[1], deg_to_rad(entry[2]), entry[3])


## Blocks of ice along both sides of the way over this land, and around the pond. They leave out
## everything that stands or moves there, and the rim where a jump lands.
func _edge_blocks(key: String) -> Array[Array]:
	if ISLANDS[key][2] == "base" or key in ["floe", "needle", "islet", "bed"]:
		return []
	var y: float = ISLANDS[key][0]
	var blocks := SnowParts.edge_places(_route(), y, func(spot: Vector3) -> bool: return _room(spot, key) > 1.1 and _edge_free(spot, y))
	if key == "start":
		for i in 20:
			var angle := TAU * i / 20.0
			var spot := Vector3(POND[0].x, y, POND[0].z) + Vector3(sin(angle), 0, cos(angle)) * (POND[1] + 0.55)
			if absf(spot.x) > SnowParts.EDGE_OUT - 0.3 and _edge_free(spot, y) and not blocks.any(func(other: Array) -> bool: return other[0].distance_to(spot) < 1.1):
				blocks.append(SnowParts.edge_block(spot, angle))
	return blocks


func _edge_free(spot: Vector3, y: float) -> bool:
	if absf(y - POND[0].y) < 0.2 and Vector2(spot.x - POND[0].x, spot.z - POND[0].z).length() < POND[1] + 0.5:
		return false
	for enemy in ENEMIES:
		if absf(enemy[0].y - y) < 0.2 and SnowParts.off_line(spot, enemy[0], enemy[1]) < 1.3:
			return false
	var taken: Array[Vector3] = [GATE]
	for list: Array in [CAGES, CHECKPOINTS, WINDS, PINES, ROCKS, SNOWMEN, CRYSTALS, CABINS]:
		for entry: Array in list:
			taken.append(entry[0])
	for entry in PROPS:
		taken.append(entry[1])
	taken.append_array(CRATES)
	for place in taken:
		if absf(place.y - y) < 0.6 and Vector2(place.x - spot.x, place.z - spot.z).length() < 1.7:
			return false
	for arch in ARCHES:
		if absf(arch[0].y - y) < 0.2 and arch[0].distance_to(spot) < arch[1] * 0.5 + 1.6:
			return false
	return true


func _build_window_light() -> void:
	var places: Array[Array] = []
	for entry in CABINS:
		places.append([entry[0], deg_to_rad(entry[1]), 1.0])
	var far: Array = FAR_SHELVES[0]
	var yaw := deg_to_rad(far[3])
	places.append([far[0] + Basis(Vector3.UP, yaw) * Vector3(far[1] * 0.42, 0, -far[1] * 0.2), yaw, 1.1])
	var node := MeshInstance3D.new()
	node.name = "WindowLight"
	node.mesh = SnowParts.window_light(places)
	_window_paint = node.mesh.surface_get_material(0) as StandardMaterial3D
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Distance from this place to the edge of the land; negative when it is not on it.
func _room(pos: Vector3, key: String) -> float:
	if absf(pos.y - ISLANDS[key][0]) > 0.1:
		return -INF
	return SnowParts.Shapes.inside(SnowParts.Shapes.outline(ISLANDS[key][1]), Vector2(pos.x, pos.z))


func _build_climb(parts: SnowParts) -> void:
	parts.summit(ISLAND_TOP.peak, SUMMIT, MOUNTAIN_FOOT, MOUNTAIN_NECK, SUMMIT_RADIUS)
	# Open on the side where the last wind sets the player down.
	parts.crown(SUMMIT, SUMMIT_RADIUS - 0.8, 147.0, 48.0)
	_build_star()
	for i in CLIMB.size():
		match CLIMB[i]:
			&"ice":
				# The first step stands on the ground, the others float.
				parts.ice_disc(climb_step(i), CLIMB_RING.first_size if i == 0 else CLIMB_RING.size, CLIMB_RING.rise if i == 0 else 0.6, i == 0)
			&"snow":
				parts.step(climb_step(i), CLIMB_RING.size)


## Open up the view of the crown from the start, the first shelf and the high ice bridge.
func _build_summit_views() -> void:
	for i in SUMMIT_VIEWS.size():
		var view := Node3D.new()
		view.position = SUMMIT_VIEWS[i]
		view.set_meta(&"camera", {"radius": 9.0, "distance": 0.0, "pitch": deg_to_rad(5.0 if i == 2 else -3.0)})
		view.add_to_group(&"camera_hint")
		add_child(view)


## The light over the summit is visible from several directions, including from below.
func _build_star() -> void:
	var star := MeshInstance3D.new()
	star.name = "Star"
	var core := Parts.ball(1.65, 6)
	var glint := Parts.cylinder(0.0, 0.82, 2.5, 4)
	var rays: Array[Array] = [[core, &"", Transform3D.IDENTITY]]
	for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]:
		var turn := Basis(Vector3.RIGHT, PI) if direction == Vector3.DOWN else Basis(Quaternion(Vector3.UP, direction))
		rays.append([glint, &"", Transform3D(turn, direction * 2.3)])
	star.mesh = Parts.merge(rays)
	var gold := _unshaded(Color(1.0, 0.75, 0.16))
	gold.disable_fog = true
	star.mesh.surface_set_material(0, gold)
	star.position = SUMMIT_LIGHT
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(star)


func _build_things() -> void:
	for i in CAGES.size():
		var cage := CageScript.new()
		cage.friend_index = i
		_put(cage, "Cage%d" % (i + 1), CAGES[i][0], CAGES[i][1])
	for i in CHECKPOINTS.size():
		var checkpoint := CheckpointScript.new()
		checkpoint.order = i
		_put(checkpoint, "Checkpoint%d" % (i + 1), CHECKPOINTS[i][0], CHECKPOINTS[i][1])
	var plates := PLATES.duplicate()
	for i in CLIMB.size():
		if CLIMB[i] == &"plate":
			plates.append(climb_step(i))
	for i in plates.size():
		var plate := CrumblePlateScript.new()
		plate.size = PLATE_SIZES.get(i, CrumblePlateScript.SIZE)
		_put(plate, "Plate%d" % i, plates[i])
	for i in WINDS.size():
		var wind := WindColumnScript.new()
		wind.name = "Wind%d" % i
		wind.setup(WINDS[i][0], WINDS[i][1], WINDS[i][2])
		add_child(wind)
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


## Small things this far away are a few pixels large; each costs a draw call or more.
const RANGES := {"Enemy": SMALL_THINGS_RANGE, "Crate": SMALL_THINGS_RANGE, "Cage": 62.0, "Checkpoint": 75.0}


func _limit_ranges() -> void:
	for child in get_children():
		var kind := String(child.name).rstrip("0123456789")
		if RANGES.has(kind):
			for look: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				if look.visibility_range_end == 0.0 or look.visibility_range_end > RANGES[kind]:
					look.visibility_range_end = RANGES[kind]


# --- Coins --------------------------------------------------------------------------------------

func _place_coins() -> void:
	# The pond, the first jump and the ice bridge.
	_line(Vector3(0, 0, 5.5), Vector3(0, 0, 2.5), 2)
	_ring(POND[0], 2.8, 6)
	_arc(Vector3(0, 0, -11), Vector3(0, 1, -15), 3, 1.3)
	_line(Vector3(0, 1, -31), Vector3(0, 1, -39), 4)
	_line(Vector3(-3, 1, -43), Vector3(-11, 1, -43), 4)
	# Plates: one coin each; a small find in the snow bed for those who fall.
	for plate in PLATES:
		_coins.append(plate + Vector3.UP * 0.7)
	_line(Vector3(-38, -0.2, -46), Vector3(-33, -0.2, -46), 3)
	_line(Vector3(-47, 4.2, -71.5), Vector3(-47, 4.2, -75.5), 3)
	# Wind: a coin line inside every column.
	_line(Vector3(-47, 6, -80), Vector3(-47, 11.4, -80), 4)
	_line(Vector3(-46, 10.4, -86.5), Vector3(-41, 10.4, -90.5), 3)
	_line(Vector3(-35.2, 10.5, -91), Vector3(-35.2, 14.5, -91), 3)
	_ring(ISLAND_TOP.needle, 1.6, 4)
	_line(Vector3(-23.4, 13.5, -91), Vector3(-23.4, 17.8, -91), 3)
	_ring(ISLAND_TOP.islet + Vector3(0, 0, 0.3), 2.2, 5)
	# The frozen river.
	_line(Vector3(-13.5, 17, -91), Vector3(-6, 17, -91), 3)
	_line(Vector3(1, 17, -91), Vector3(8.6, 17, -91), 4)
	_line(Vector3(21, 17, -92), Vector3(21, 17, -100), 4)
	_line(Vector3(21, 17.5, -104.6), Vector3(21, 23.4, -104.6), 4)
	_line(Vector3(21, 22.6, -113), Vector3(21, 22.6, -117), 2)
	_arc(Vector3(21, 22.6, -127.8), Vector3(21, 23.4, -131), 3, 1.3)
	# The climb: one coin per step, a line up the last wind, a ring around the goal.
	for i in CLIMB.size():
		_coins.append(climb_step(i) + Vector3.UP * 0.7)
	var last: Array = WINDS[4]
	_line(last[0] + Vector3.UP * 1.5, Vector3(last[0].x, last[1] - 0.6, last[0].z), 5)
	_ring(GOAL, 4.2, 6)
	# Side ways: over the floe, behind the igloo, into the cave, down to the ledge, up the shaft.
	_ring(ISLAND_TOP.floe, 1.0, 3)
	_line(Vector3(-22.2, 1.8, -50.8), Vector3(-20.0, 1.8, -51.2), 2)
	_line(Vector3(-50.6, 4.2, -83.0), Vector3(-51.0, 4.2, -85.2), 2)
	_line(Vector3(-17, 17, -99.0), Vector3(-17, 17, -101.0), 2)
	_line(Vector3(31.8, 25, -150.6), Vector3(31.8, 29.6, -150.6), 3)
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
	sky_look.sky_top_color = Color(0.22, 0.45, 0.82)
	sky_look.sky_horizon_color = Color(0.80, 0.90, 0.99)
	sky_look.ground_horizon_color = Color(0.80, 0.90, 0.99)
	sky_look.ground_bottom_color = Color(0.50, 0.68, 0.90)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.70, 0.95)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.88, 0.99)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.0
	# One shadow pass, close range: the cheapest setting for phones.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


## Low snow mounds and small blue crystals on the islands, never on the pond.
func _scatter_snow() -> void:
	_legs = _route()
	var mounds: Array[Transform3D] = []
	var crystals: Array[Transform3D] = []
	for key: String in ISLANDS:
		if ISLANDS[key][2] == "base":
			continue
		for one: Array in ISLANDS[key][1]:
			var area: float = one[2] * one[3]
			for i in int(area * 0.08):
				_scatter_one(key, one, mounds)
			for i in int(area * 0.05):
				_scatter_one(key, one, crystals)
	var mound := SnowParts.merge([[Parts.ball(0.48, 5 if SnowParts.SNOW_NEW["land"] else 7), &"snow_shade", Parts.at(Vector3.ZERO, Vector3(1.3, 0.28, 1.0))]])
	_multimesh("Mounds", mound, mounds)
	if SnowParts.SNOW_NEW["crystals"]:
		var shard := Parts.cylinder(0.0, 0.10, 0.52, 4)
		var crystal := SnowParts.merge([
			[shard, &"ice", Parts.at(Vector3(0, 0.22, 0))],
			[shard, &"icicle", Parts.at(Vector3(0.11, 0.15, 0.03), Vector3.ONE * 0.72, Vector3(0, 0, -0.5))],
		])
		_multimesh("Crystals", crystal, crystals)
	else:
		var shard := Parts.cylinder(0.0, 0.1, 0.55, 5)
		var crystal := SnowParts.merge([
			[shard, &"ice", Parts.at(Vector3(0, 0.22, 0))],
			[shard, &"icicle", Parts.at(Vector3(0.12, 0.15, 0.03), Vector3.ONE * 0.7, Vector3(0, 0, -0.5))],
			[shard, &"ice", Parts.at(Vector3(-0.1, 0.14, -0.06), Vector3.ONE * 0.65, Vector3(0.3, 0, 0.5))],
		])
		_multimesh("Crystals", crystal, crystals)


func _scatter_one(key: String, one: Array, out: Array[Transform3D]) -> void:
	var angle := _rng.randf() * TAU
	var reach := sqrt(_rng.randf())
	var pos := Vector3(one[0] + sin(angle) * one[2] * reach, ISLANDS[key][0], one[1] + cos(angle) * one[3] * reach)
	if _room(pos, key) < 0.7 or Vector2(pos.x - POND[0].x, pos.z - POND[0].z).length() < POND[1] + 0.5:
		return
	for leg in _legs:
		if absf(leg[0].y - pos.y) < 0.5 and Geometry3D.get_closest_point_to_segment(pos, leg[0], leg[1]).distance_to(pos) < 1.4:
			return
	out.append(Parts.at(pos, Vector3.ONE * _rng.randf_range(0.7, 1.4), Vector3(0, _rng.randf() * TAU, 0)))


func _multimesh(node_name: String, mesh: Mesh, places: Array[Transform3D]) -> void:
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
	add_child(node)


func _unshaded(color: Color, from_vertices := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = from_vertices
	mat.vertex_color_is_srgb = from_vertices
	return mat


## A sea of clouds far below and a few flat ones around, never on the path.
func _build_clouds() -> void:
	var cloud := _cloud_mesh() if SnowParts.SNOW_NEW["far"] else null
	var puffs: Array[Transform3D] = []
	for i in 30:
		var below := i < 20
		var pos := Vector3(_rng.randf_range(-130, 100), _rng.randf_range(-38, -24), _rng.randf_range(-230, 60))
		if not below:
			var angle := _rng.randf() * TAU
			pos = Vector3(-13, _rng.randf_range(10, 50), -75) + Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(120, 170)
		var size := _rng.randf_range(5, 11)
		for k in 3:
			var offset := Vector3((k - 1) * size * 1.2, _rng.randf_range(-0.1, 0.15) * size, _rng.randf_range(-0.4, 0.4) * size)
			if cloud == null:
				puffs.append(Parts.at(pos + offset, Vector3(1.5, 0.45, 1.0) * size * (1.0 if k == 1 else 0.7)))
			elif k == 1 and i < 24:
				puffs.append(Parts.at(pos + offset, Vector3(1.15, 0.80, 1.0) * size, Vector3(0, sin(i * 2.3) * 0.5, 0)))
	if cloud == null:
		var ball := Parts.ball(1.0, 10)
		ball.material = _unshaded(Color(0.97, 0.96, 1.0))
		_multimesh("Clouds", ball, puffs)
	else:
		_multimesh("Clouds", cloud, puffs)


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
		colors[i] = Color(0.84, 0.91, 0.99).lerp(Color(1.0, 1.0, 1.0), light)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _unshaded(Color.WHITE, true))
	return mesh


## Pale ice mountains with smooth silhouettes and three far snow shelves with pines.
func _build_backdrop() -> void:
	if SnowParts.SNOW_NEW["far"]:
		var pieces: Array[Array] = []
		var mountain := _mountain_mesh()
		for i in 14:
			var angle := TAU * i / 14.0 + _rng.randf_range(-0.10, 0.10)
			var out := Vector3(sin(angle), 0, cos(angle)) * (190.0 if i % 3 == 0 else 248.0)
			var height := _rng.randf_range(44.0, 62.0) if i % 3 == 0 else _rng.randf_range(76.0, 114.0)
			var spot := Vector3(-13, -48, -75) + out
			pieces.append([mountain, &"", Parts.at(spot, Vector3(height * _rng.randf_range(0.55, 0.78), height, height * 0.56), Vector3(0, _rng.randf() * TAU, 0))])
		for shelf: Array in [
			[Vector3(5.0, 3.0, -66.0), 7.5, 0.4, 0.12],
			[Vector3(-72.0, 6.0, -122.0), 10.0, -0.8, 0.20],
			[Vector3(56.0, 15.0, -135.0), 9.5, 1.1, 0.20],
		]:
			pieces.append_array(SnowParts.far_shelf_pieces(shelf[0], shelf[1], shelf[2], shelf[3]))
		var node := MeshInstance3D.new()
		node.name = "Backdrop"
		node.mesh = Parts.merge(pieces)
		node.mesh.surface_set_material(0, _unshaded(Color.WHITE, true))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		return
	var places: Array[Transform3D] = []
	for i in 15:
		var angle := TAU * i / 15.0 + _rng.randf_range(-0.12, 0.12)
		var out := Vector3(sin(angle), 0, cos(angle)) * (185.0 if i % 3 == 0 else 250.0)
		var height := _rng.randf_range(38, 60) if i % 3 == 0 else _rng.randf_range(70, 120)
		places.append(Parts.at(Vector3(-13, -48, -75) + out, Vector3(height * _rng.randf_range(0.5, 0.75), height, height * 0.55), Vector3(0, _rng.randf() * TAU, 0)))
	var pieces: Array[Array] = []
	for peak: Array in [[0.0, 0.0, 1.0, 1.0], [0.85, 0.25, 0.68, 0.8], [-0.75, -0.3, 0.55, 0.75], [0.3, -0.7, 0.45, 0.6]]:
		var spot := Vector3(peak[0], 0, peak[1])
		var tall: float = peak[2]
		var wide: float = peak[3]
		var turn := Vector3(0, peak[0] * 3.0, 0)
		pieces.append([Parts.cylinder(0.36, 1.0, 0.64, 6), &"far_rock", Parts.at(spot + Vector3.UP * 0.32 * tall, Vector3(wide, tall, wide), turn)])
		pieces.append([Parts.cylinder(0.0, 0.36, 0.36, 6), &"far_snow", Parts.at(spot + Vector3.UP * 0.82 * tall, Vector3(wide, tall, wide), turn)])
	var massif := SnowParts.merge(pieces)
	massif.surface_set_material(0, _unshaded(Color(1.0, 1.0, 1.0), true))
	_multimesh("Backdrop", massif, places)


func _mountain_mesh() -> ArrayMesh:
	var pieces: Array[Array] = []
	var lower := Parts.cylinder(0.56, 1.0, 0.52, 6)
	lower.cap_top = false
	lower.cap_bottom = false
	var upper := Parts.cylinder(0.14, 0.56, 0.48, 6)
	upper.cap_bottom = false
	for peak: Array in [[0.0, 0.0, 1.0, 1.05], [0.82, 0.22, 0.68, 0.76], [-0.72, -0.25, 0.54, 0.68]]:
		var spot := Vector3(peak[0], 0.0, peak[1])
		var tall: float = peak[2]
		var wide: float = peak[3]
		var turn := Vector3(0.0, peak[0] * 2.4, 0.0)
		pieces.append([lower, &"far_rock", Parts.at(spot + Vector3.UP * 0.26 * tall, Vector3(wide, tall, wide), turn)])
		pieces.append([upper, &"far_snow", Parts.at(spot + Vector3.UP * 0.76 * tall, Vector3(wide, tall, wide), turn)])
	var raw := SnowParts.merge(pieces)
	var arrays := raw.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals := Parts.soft_normals(verts, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 110.0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var h := clampf(verts[i].y, 0.0, 1.0)
		colors[i] = Color(0.32, 0.52, 0.86).lerp(Color(0.84, 0.92, 1.0), smoothstep(0.28, 0.88, h))
	return Parts._colored_mesh(verts, normals, colors, arrays[Mesh.ARRAY_INDEX])


## Light snowfall that follows the player.
func _build_snowfall() -> void:
	var flake := Parts.ball(0.04, 6)
	flake.material = _unshaded(Color(1, 1, 1))
	_snowfall = CPUParticles3D.new()
	_snowfall.name = "Snowfall"
	_snowfall.mesh = flake
	_snowfall.amount = 70
	_snowfall.lifetime = 5.0
	_snowfall.preprocess = 5.0
	_snowfall.local_coords = false
	_snowfall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snowfall.emission_box_extents = Vector3(14, 1.5, 14)
	_snowfall.direction = Vector3(0.25, -1, 0.1)
	_snowfall.spread = 12.0
	_snowfall.gravity = Vector3.ZERO
	_snowfall.initial_velocity_min = 1.6
	_snowfall.initial_velocity_max = 2.8
	_snowfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snowfall.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_snowfall)
	_snowfall.global_position = SPAWN + Vector3.UP * 8.0
