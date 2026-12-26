extends Node3D
## "Pofuduk Köyü": the village between the levels. No enemies, no damage, no goal; a fall only puts
## the player back at the start. Forward (-Z) is the fountain with the level gates on an arc behind
## it, one for each entry of Game.LEVELS. East is the hat stall, west the changing tent, south the
## houses. Angles below are degrees around the fountain: 0 = north (-Z), 90 = east.
##
## The village grows with the save: freed friends move in (villagers.gd), every finished level gets a
## monument by its gate and every treasure stands in the case (hub_decor.gd). The goal board shows
## three optional goals (hub_goals.gd, scripts/goals.gd). When all levels are finished more bunting
## hangs over the square, and the first time there are fireworks.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const PortalScript := preload("res://scripts/things/level_portal.gd")
const SpotScript := preload("res://scripts/things/hub_spot.gd")
const VillagersScript := preload("res://scripts/things/villagers.gd")
const CoinsScript := preload("res://scripts/things/village_coins.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")
const GoalsScript := preload("res://scripts/things/hub_goals.gd")
const FireworksScript := preload("res://scripts/things/hub_fireworks.gd")

# --- Layout data --------------------------------------------------------------------------------

const RADIUS := 19.5
const SPAWN := Vector3(0, 0, 7.4)
const FALL_HEIGHT := -8.0
const PLAZA := 6.4
const GATE_REACH := 13.0
## Angle between two gates, and the widest arc all of them may take. Up to six gates fit.
const GATE_STEP := 30.0
const GATE_ARC := 144.0
## Houses: angle, distance.
const HOUSES: Array[Vector2] = [Vector2(127, 14.6), Vector2(154, 14.8), Vector2(206, 14.8), Vector2(233, 14.6)]
const STALL := Vector2(98, 12.6)
const TENT := Vector2(-98, 12.6)
## Between the two middle gates.
const MILL := Vector2(0, 16.8)
const BOARD := Vector3(-3.5, 0, 3.2)
const BOARD_SIZE := 0.7
const ISLET := Vector3(0, 0.4, 24.2)
const TREES: Array[Vector2] = [Vector2(57, 17.7), Vector2(-57, 17.7), Vector2(46, 17.6), Vector2(-46, 17.7), Vector2(84, 17.4), Vector2(-84, 17.5),
	Vector2(112, 17.6), Vector2(-111, 17.6), Vector2(140, 17.7), Vector2(-140, 17.6), Vector2(168, 17.2), Vector2(-168, 17.4)]
const LAMPS: Array[Vector2] = [Vector2(28, 15.6), Vector2(-28, 15.6), Vector2(56, 15.2), Vector2(-56, 15.2), Vector2(114, 11.0), Vector2(-114, 11.0), Vector2(141, 11.2), Vector2(-141, 11.2)]
const POLES: Array[Vector2] = [Vector2(45, 15.4), Vector2(80, 14.8), Vector2(110, 14.4), Vector2(140, 13.2), Vector2(171, 14.6), Vector2(-171, 14.6), Vector2(-137, 16.6), Vector2(-110, 14.4), Vector2(-80, 14.8), Vector2(-45, 15.4)]
const POLE_HEIGHT := 5.6
## Places of the freed friends of each level: [stands, walks from, walks to]. The third one of a
## level sits at the fire.
const FRIEND_SPOTS: Array[Array] = [
	[Vector3(-6.9, 0, -4.6), Vector3(-5.0, 0, -2.6), Vector3(-3.3, 0, -4.5)],
	[Vector3(-3.9, 0, -7.3), Vector3(-1.9, 0, -4.7), Vector3(1.0, 0, -5.0)],
	[Vector3(0, 0, -8.4), Vector3(3.4, 0, -4.0), Vector3(5.2, 0, -1.6)],
	[Vector3(3.9, 0, -7.3), Vector3(8.9, 0, 3.8), Vector3(8.5, 0, 6.2)],
	[Vector3(6.9, 0, -4.6), Vector3(-5.5, 0, -0.9), Vector3(-5.3, 0, 1.5)],
	[Vector3(8.2, 0, -0.9), Vector3(5.2, 0, 0.2), Vector3(4.9, 0, 2.6)],
]
## Lives here from the start, close to where the player arrives.
const HOST_SPOT := Vector3(2.3, 0, 4.5)
const FIRE := Vector3(-5.9, 0, 7.1)
const CASE := Vector3(-8.4, 0, 3.7)
const GOALS := Vector3(5.8, 0, 6.2)
const GOALS_SIZE := 1.0
## Monuments stand beside the gates, away from the middle: metres to the side and to the front.
const MONUMENT := Vector2(2.75, 3.0)
## Extra strings of bunting for a finished village, between two POLES each.
const FEAST_LINES: Array[Vector2i] = [Vector2i(1, 8), Vector2i(2, 7), Vector2i(3, 6)]

## Sign texts [from, to] metres from the camera: they fade in over the first band and out over the
## second. So a text never lies across the screen, and none is a smudge far away.
const HANGING_NEAR := Vector2(3.0, 4.6)
const PLATE_NEAR := Vector2(1.6, 2.6)
const SIGN_FAR := Vector2(24.0, 30.0)
## Seen from the side a text fades between these (1 = straight from the front).
const SIGN_FACING := Vector2(0.18, 0.42)
## Distance to the middle of a gate's ring at which its card appears, and goes away again.
const CARD_NEAR := 3.4
const CARD_LEFT := 4.0

var portals: Array[Node3D] = []
var stall_spot: Area3D
var tent_spot: Area3D
var villagers: Node3D
var coins: Node3D
var goal_board: Node3D
## The flame of the fire place, null while nobody sits there.
var flame: MeshInstance3D
## Ids of the levels whose monument stands here.
var monuments: Array[String] = []

var _rng := RandomNumberGenerator.new()
## Shadow stand-ins of all sections: one mesh, one draw call.
var _shadows: Array[Array] = []
var _sails: Node3D
var _marker: Node3D
var _marker_height := 0.0
var _time := 0.0
## All texts in the village; the names of the stall and the tent hang free in the air.
var signs: Array[Label3D] = []
var hanging_signs: Array[Label3D] = []
var _gate_told := ""
## Where the player waits while a menu of the stall or the tent is open, turned to the building.
var _menu_stand := Transform3D.IDENTITY
var _menu_open := false


## Point on the lawn at this angle (degrees, 0 = north, 90 = east) and distance.
static func around(angle: float, reach: float, height := 0.0) -> Vector3:
	return Vector3(sin(deg_to_rad(angle)) * reach, height, -cos(deg_to_rad(angle)) * reach)


static func gate_angle(index: int, count: int) -> float:
	var step := minf(GATE_STEP, GATE_ARC / maxi(count - 1, 1))
	return (index - (count - 1) * 0.5) * step


## The hidden coins. Their number in this list is kept in the save: only add at the end.
static func coin_places() -> PackedVector3Array:
	var out := PackedVector3Array()
	for house in HOUSES:
		out.append(around(house.x, house.y, 4.45))
		out.append(around(house.x, house.y + 2.9, 0.7))
	for side: float in [-0.9, 0.9]:
		out.append(around(MILL.x, 18.7, 0.7) + Vector3(side, 0, 0))
	for side: float in [-3.0, 3.0]:
		out.append(around(STALL.x + side, STALL.y, 3.75))
	out.append(around(TENT.x, TENT.y + 3.0, 0.7))
	for angle: float in [36.0, -36.0, 73.0, -73.0]:
		out.append(around(angle, 17.6, 0.7))
	for i in 3:
		out.append(ISLET + Vector3(0.9 * (i - 1), 0.7, 0.3))
	return out


func _ready() -> void:
	_rng.seed = 41225
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	Game.kill_y = FALL_HEIGHT
	_build_sky()
	_build_ground()
	_build_middle()
	_build_houses()
	_build_gates()
	_build_stall()
	_build_tent()
	_build_plants()
	_build_far()
	_build_shadows()
	villagers = VillagersScript.new()
	villagers.name = "Villagers"
	villagers.places = FRIEND_SPOTS
	villagers.host_place = HOST_SPOT
	villagers.fire = FIRE
	for i in Decor.SEATS:
		villagers.seats.append(Decor.seat(FIRE, i))
	add_child(villagers)
	villagers.bubble.board = goal_board
	if villagers.sitting > 0:
		_light_fire()
	coins = CoinsScript.new()
	coins.name = "Coins"
	add_child(coins)
	coins.place_new(coin_places())
	for gate in portals:
		signs.append(gate.get_node("NameLabel"))
	for label: Label3D in get_node("Board").get_children():
		signs.append(label)
	signs.append(goal_board.texts)
	Game.state_changed.connect(_on_state_changed)
	_celebrate.call_deferred()


## Once in the life of a save: the first visit after the last level was finished.
func _celebrate() -> void:
	if Game.save.hub_party or not Game.is_playing() or not Game.all_levels_done():
		return
	Game.save.hub_party = true
	Game._save()
	var show := FireworksScript.new()
	show.name = "Fireworks"
	add_child(show)
	Game.toast.emit("Bütün adalar tamam! Köyde bayram var ★")


func _on_state_changed(state: int) -> void:
	if state == Game.State.PLAYING and _menu_open:
		# The camera of the menu stands before the building's front. Turned to the building, the
		# player has it behind the back at once; otherwise it would swing through the tent.
		_menu_open = false
		Game.respawn_requested.emit(_menu_stand)
		# No blinking as after a fall: nothing can hurt here.
		if is_instance_valid(Game.player):
			Game.player.set(&"_invulnerable", 0.0)
	_update_signs()


func _process(delta: float) -> void:
	_time += delta
	_sails.rotation.z = -_time * 0.6
	_marker.position.y = _marker_height + 0.25 * absf(sin(_time * 3.0))
	_marker.rotation.y = _time * 1.5
	if flame:
		flame.scale = Vector3(1.0 + 0.07 * sin(_time * 9.0), 1.0 + 0.13 * sin(_time * 7.3) + 0.06 * sin(_time * 17.0), 1.0 + 0.07 * cos(_time * 8.1))
		flame.rotation.y = 0.3 * sin(_time * 1.7)
	_update_signs()
	_update_card()


## Shows a text only where it can be read: from its front, not too close and not too far.
func _update_signs() -> void:
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye == null:
		return
	for label in signs:
		var way := eye.global_position - label.global_position
		var far := way.length()
		var hanging := label in hanging_signs
		var near := HANGING_NEAR if hanging else PLATE_NEAR
		var facing := label.global_basis.z.normalized().dot(way / maxf(far, 0.01))
		var alpha := smoothstep(near.x, near.y, far) * (1.0 - smoothstep(SIGN_FAR.x, SIGN_FAR.y, far)) \
				* smoothstep(SIGN_FACING.x, SIGN_FACING.y, facing)
		# The menus of the stall and the tent have headings of their own.
		if hanging and Game.state == Game.State.TITLE:
			alpha = 0.0
		# Coarse steps: every change builds the text again.
		alpha = snappedf(alpha, 0.125)
		if label.visible != (alpha > 0.0):
			label.visible = alpha > 0.0
		if label.visible and label.modulate.a != alpha:
			label.modulate.a = alpha
			label.outline_modulate.a = alpha


## Tells the HUD which gate the player stands before.
func _update_card() -> void:
	if not Game.is_playing() or not is_instance_valid(Game.player):
		return
	var here := Game.player.global_position
	var id := ""
	for gate in portals:
		if gate.spot.global_position.distance_to(here) < (CARD_LEFT if gate.entry.id == _gate_told else CARD_NEAR):
			id = gate.entry.id
			break
	if id != _gate_told:
		_gate_told = id
		Game.gate_near.emit(id)


# --- Sky ----------------------------------------------------------------------------------------

func _build_sky() -> void:
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.36, 0.72, 0.88)
	look.sky_horizon_color = Color(1.0, 0.94, 0.86)
	look.sky_curve = 0.14
	look.ground_horizon_color = Color(1.0, 0.94, 0.86)
	look.ground_bottom_color = Color(0.70, 0.84, 0.92)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = look
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.88, 0.96)
	env.ambient_light_energy = 0.56
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("sun")
	# From behind the arriving player, so the gates' fronts are lit.
	sun.rotation_degrees = Vector3(-46, 28, 0)
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	add_child(sun)


func _finish(parts: HubParts) -> void:
	parts.give_shadows(_shadows)
	parts.finish()


func _build_shadows() -> void:
	var proxy := MeshInstance3D.new()
	proxy.name = "Shadows"
	proxy.mesh = Parts.merge(_shadows)
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(proxy)
	_shadows.clear()


# --- Ground and buildings -----------------------------------------------------------------------

func _build_ground() -> void:
	var parts := HubParts.new(self, "Ground")
	parts.island(Vector3.ZERO, RADIUS, RADIUS)
	parts.plaza(Vector3.ZERO, PLAZA)
	var count := Game.LEVELS.size()
	for i in count:
		var angle := gate_angle(i, count)
		parts.way(around(angle, PLAZA + 0.9), around(angle, GATE_REACH - 3.8))
	parts.way(around(STALL.x, PLAZA + 0.9), around(STALL.x, STALL.y - 4.6))
	parts.way(around(TENT.x, PLAZA + 0.9), around(TENT.x, TENT.y - 5.0))
	for house in HOUSES:
		parts.way(around(house.x, PLAZA + 0.9), around(house.x, house.y - 3.2))
	parts.way(around(180, PLAZA + 0.9), around(180, RADIUS - 1.2))
	# One mesh with the islet behind the houses: a draw call less.
	parts.island(ISLET, 2.1, 2.1)
	parts.prop("tree_fruit", Parts.at(ISLET + Vector3(0, 0, 1.35), Vector3.ONE * 0.62))
	parts.solid_prism(ISLET + Vector3(0, 2, 1.35), 0.2, 0.2, 2.0)
	_finish(parts)


func _build_middle() -> void:
	var parts := HubParts.new(self, "Middle")
	var fountain := Parts.model("hub_fountain")
	if fountain:
		parts._look(fountain, &"", Transform3D.IDENTITY)
	parts.solid_prism(Vector3.UP * 0.6, 2.2, 2.2, 0.6)
	parts.solid_prism(Vector3.UP * 1.75, 0.9, 0.9, 1.4)
	parts._cast(Parts.cylinder(2.1, 2.1, 0.5, 12), Parts.at(Vector3.UP * 0.25))
	parts._cast(Parts.cylinder(0.85, 0.3, 1.4, 8), Parts.at(Vector3.UP * 1.0))
	for i in LAMPS.size():
		parts.post("hub_lamp", around(LAMPS[i].x, LAMPS[i].y), i * 0.5, 0.26, 3.1)
	_build_board(parts)
	_build_progress(parts)
	var mill := around(MILL.x, MILL.y)
	parts.post("hub_mill", mill, 0.0, 1.75, 6.0)
	_finish(parts)
	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.position = mill + Vector3(0, 5.4, 1.62)
	_sails.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := MeshInstance3D.new()
	look.mesh = Parts.model("hub_sails")
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sails.add_child(look)
	add_child(_sails)


## What stands in the village for the player's progress, and the goal board.
func _build_progress(parts: HubParts) -> void:
	Decor.fire_place(parts, FIRE)
	Decor.treasure_case(parts, CASE, HubParts.yaw_to(CASE, SPAWN + Vector3(-1, 0, -2)))
	var turn := HubParts.yaw_to(GOALS, SPAWN + Vector3(0, 0, 1.5))
	Decor.goal_board(parts, GOALS, turn, GOALS_SIZE)
	goal_board = GoalsScript.new()
	goal_board.name = "Goals"
	goal_board.transform = Parts.at(GOALS, Vector3.ONE * GOALS_SIZE, Vector3(0, turn, 0))
	add_child(goal_board)
	for i in Game.LEVELS.size():
		if Game.level_record(Game.LEVELS[i].id).done:
			var foot := monument_place(i, Game.LEVELS.size())
			Decor.monument(parts, Game.LEVELS[i].id, foot, HubParts.yaw_to(foot, Vector3.ZERO))
			monuments.append(Game.LEVELS[i].id)


static func monument_place(index: int, count: int) -> Vector3:
	var angle := gate_angle(index, count)
	var gate := Transform3D(Basis(Vector3.UP, HubParts.yaw_to(around(angle, 1.0), Vector3.ZERO)), around(angle, GATE_REACH))
	# Seen from the square +X of a gate is to the right.
	return gate * Vector3(MONUMENT.x * (1.0 if angle >= 0.0 else -1.0), 0, MONUMENT.y)


func _light_fire() -> void:
	flame = MeshInstance3D.new()
	flame.name = "Flame"
	flame.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	flame.mesh = Decor.flame()
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position = FIRE + Vector3.UP * 0.12
	add_child(flame)


## Totals of all levels, turned to the arriving player.
func _build_board(parts: HubParts) -> void:
	var turn := Vector3(0, HubParts.yaw_to(BOARD, SPAWN + Vector3(0, 0, 3)), 0)
	var place := Parts.at(BOARD, Vector3.ONE * BOARD_SIZE, turn)
	var mesh := Parts.model("hub_board")
	if mesh:
		parts._look(mesh, &"", place)
	parts.solid_turned(BOARD + Vector3.UP * 1.3, Vector3(2.5, 2.6, 0.3), turn)
	parts._cast(Parts.box(Vector3(3.3, 2.5, 0.1)), place.translated_local(Vector3.UP * 2.0))
	parts._look(Parts.model("hub_star"), &"", place.translated_local(Vector3(-0.95, 2.0, 0.12)).scaled_local(Vector3.ONE * 0.72))
	parts._look(Parts.model("hub_nut"), &"", place.translated_local(Vector3(-0.95, 1.25, 0.12)).scaled_local(Vector3.ONE * 0.66))
	var texts := {
		"Heading": [Game.HUB.name, 0.46, Vector3(0, 2.72, 0.12)],
		"Stars": ["%d/%d" % [Game.total_stars(), Game.max_stars()], 0.72, Vector3(0.4, 2.0, 0.12)],
		"Treasures": ["%d/%d" % [Game.total_treasures(), Game.max_treasures()], 0.72, Vector3(0.4, 1.25, 0.12)],
	}
	var holder := Node3D.new()
	holder.name = "Board"
	holder.transform = place
	add_child(holder)
	for key: String in texts:
		var label := HubParts.label(texts[key][0], texts[key][1], 2.9, Color("fff3b0") if key == "Heading" else Color.WHITE)
		label.name = key
		label.position = texts[key][2]
		holder.add_child(label)


func _build_houses() -> void:
	var parts := HubParts.new(self, "Houses")
	for i in HOUSES.size():
		var foot := around(HOUSES[i].x, HOUSES[i].y)
		parts.house(foot, HubParts.yaw_to(foot, Vector3.ZERO), HubParts.ROOFS[i % HubParts.ROOFS.size()])
	_finish(parts)
	var line := HubParts.new(self, "Bunting")
	for i in POLES.size():
		line.pole(around(POLES[i].x, POLES[i].y), POLE_HEIGHT, HubParts.FLAGS[i % 3])
		if i > 0:
			line.bunting(_pole_top(i - 1), _pole_top(i))
	if Game.all_levels_done():
		for pair in FEAST_LINES:
			line.bunting(_pole_top(pair.x), _pole_top(pair.y), 0.5, 1.25)
	_finish(line)


static func _pole_top(index: int) -> Vector3:
	return around(POLES[index].x, POLES[index].y, POLE_HEIGHT - 0.1)


func _build_gates() -> void:
	var count := Game.LEVELS.size()
	for i in count:
		var gate: Node3D = PortalScript.new()
		gate.name = "Gate_%s" % Game.LEVELS[i].id
		gate.entry = Game.LEVELS[i]
		gate.index = i
		gate.position = around(gate_angle(i, count), GATE_REACH)
		gate.rotation.y = HubParts.yaw_to(gate.position, Vector3.ZERO)
		add_child(gate)
		portals.append(gate)
		for piece: Array in gate.shadows:
			_shadows.append([piece[0], piece[1], gate.transform * piece[2]])
		if Game.LEVELS[i].id == Game.level_id():
			_build_marker(gate)


## A bouncing arrow over the gate of the level chosen on the title screen (or played last).
func _build_marker(gate: Node3D) -> void:
	_marker = Node3D.new()
	_marker.name = "Marker"
	_marker_height = 5.05
	_marker.position = gate.position + Vector3.UP * _marker_height
	_marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var pieces: Array[Array] = [
		[HubParts.painted(Parts.cylinder(0.55, 0.0, 0.75, 4), Color(1.0, 0.80, 0.16)), &"", Parts.at(Vector3.UP * 0.375)],
		[HubParts.painted(Parts.cylinder(0.24, 0.24, 0.6, 4), Color(1.0, 0.90, 0.40)), &"", Parts.at(Vector3.UP * 1.0)],
	]
	var look := MeshInstance3D.new()
	look.mesh = Parts.merge(pieces)
	look.mesh.surface_set_material(0, HubParts.unshaded(Color.WHITE, true))
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(look)
	add_child(_marker)


# --- Stall and tent -----------------------------------------------------------------------------

func _build_stall() -> void:
	var foot := around(STALL.x, STALL.y)
	var turn := Vector3(0, HubParts.yaw_to(foot, Vector3.ZERO), 0)
	var place := Parts.at(foot, Vector3.ONE, turn)
	var parts := HubParts.new(self, "Stall")
	var mesh := Parts.model("hub_stall")
	if mesh:
		parts._look(mesh, &"", place)
	parts.solid_turned(place * Vector3(0, 1.3, 0.2), Vector3(4.1, 2.6, 2.1), turn)
	parts.solid_turned(place * Vector3(0, 2.86, 0), Vector3(4.2, 0.2, 2.5), Vector3(deg_to_rad(16), turn.y, 0))
	parts._cast(Parts.box(Vector3(4.1, 0.08, 2.4)), place * Parts.at(Vector3(0, 2.84, 0), Vector3.ONE, Vector3(deg_to_rad(16), 0, 0)))
	parts._cast(Parts.box(Vector3(3.8, 0.9, 0.6)), place * Parts.at(Vector3(0, 0.45, 0.55)))
	# The hats of the shop on the counter and the shelf.
	var shown := 0
	for hat in Game.HATS:
		var look := Parts.model("hat_%s" % hat.id) if hat.id != "" else null
		if look == null or shown >= 6:
			continue
		var spot := Vector3(-1.25 + 1.25 * (shown % 3), 1.02 if shown < 3 else 1.62, 0.6 if shown < 3 else -0.62)
		parts._look(look, &"", place * Parts.at(spot, Vector3.ONE * 1.25, Vector3(0, PI + 0.3, 0)))
		shown += 1
	parts.crate_step(place * Vector3(3.0, 0, 0.3), turn.y + 0.2)
	stall_spot = _menu_spot(parts, "StallSpot", place, Vector3(0, 0, 3.0), Color(1.0, 0.66, 0.66), "shop")
	_finish(parts)
	_sign("Şapkalar", place * Vector3(0, 3.45, 0.9), turn.y)


func _build_tent() -> void:
	var foot := around(TENT.x, TENT.y)
	var turn := Vector3(0, HubParts.yaw_to(foot, Vector3.ZERO), 0)
	var place := Parts.at(foot, Vector3.ONE, turn)
	var parts := HubParts.new(self, "Tent")
	parts.post("hub_tent", foot, turn.y, 1.95, 3.0)
	# The roof and the curtains stand out from the wall: without these the camera slips into them.
	parts.solid_stump(foot + Vector3.UP * 1.95, 2.3, 0.25, 1.85)
	parts.solid_turned(place * Vector3(0, 0.95, 1.95), Vector3(2.1, 1.9, 0.7), turn)
	var mirror := Parts.model("hub_mirror")
	if mirror:
		parts._look(mirror, &"", place * Parts.at(Vector3(2.7, 0, 1.2), Vector3.ONE, Vector3(0, -0.35, 0)))
	parts.solid_turned(place * Vector3(2.7, 1.1, 1.2), Vector3(1.7, 2.2, 0.4), turn + Vector3(0, -0.35, 0))
	parts._cast(Parts.box(Vector3(1.4, 1.9, 0.1)), place * Parts.at(Vector3(2.7, 1.1, 1.2), Vector3.ONE, Vector3(0, -0.35, 0)))
	tent_spot = _menu_spot(parts, "TentSpot", place, Vector3(0, 0, 3.5), Color(0.80, 0.70, 1.0), "animals")
	_finish(parts)
	_sign("Hayvanını seç", place * Vector3(0, 2.75, 2.35), turn.y)


## A small hanging name plate.
func _sign(text: String, pos: Vector3, yaw: float) -> void:
	var label := HubParts.label(text, 0.62, 3.6)
	label.name = "Sign"
	label.position = pos
	label.rotation.y = yaw
	add_child(label)
	hanging_signs.append(label)
	signs.append(label)


## Ring in front of a building that opens one of the title screen's menus.
func _menu_spot(parts: HubParts, spot_name: String, place: Transform3D, offset: Vector3, tint: Color, menu: String) -> Area3D:
	SpotScript.add_ring(parts, place * offset, tint)
	var spot: Area3D = SpotScript.new()
	spot.name = spot_name
	spot.position = place * offset
	add_child(spot)
	# The menu's camera looks at the animal's face: it steps out of the ring and turns around, so
	# the building is behind it and the ring does not start again when the menu closes.
	var away := place * (offset + Vector3(0, 0, SpotScript.RADIUS + 0.6))
	away.y = 0.05
	var stand := Transform3D(Basis(Vector3.UP, place.basis.get_euler().y + PI), away)
	spot.chosen.connect(func() -> void:
		_menu_stand = Transform3D(Basis(Vector3.UP, stand.basis.get_euler().y + PI), away)
		_menu_open = true
		Game.respawn_requested.emit(stand)
		Game.open_hub_menu(menu))
	return spot


# --- Plants and background ----------------------------------------------------------------------

func _build_plants() -> void:
	# Four quarters, so that trees behind the camera are not drawn.
	for quarter in 4:
		var parts := HubParts.new(self, "Trees%d" % quarter)
		for i in TREES.size():
			var tree := TREES[i]
			if int(fposmod(tree.x, 360.0) / 90.0) != quarter:
				continue
			var foot := around(tree.x, tree.y)
			parts.prop("tree_fruit" if i % 3 == 0 else "tree_round", Parts.at(foot, Vector3.ONE * (0.95 + 0.12 * (i % 3)), Vector3(0, i * 1.9, 0)))
			parts.solid_prism(foot + Vector3.UP * 2.4, 0.3, 0.3, 2.4)
			parts.prop("bush", Parts.at(around(tree.x + 5.5, 18.0), Vector3.ONE * 1.1, Vector3(0, i * 2.3, 0)))
		_finish(parts)
	var flowers: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	for i in 260:
		var pos := around(_rng.randf() * 360.0, sqrt(_rng.randf_range(0.14, 0.93)) * RADIUS)
		if not _free_lawn(pos):
			continue
		var turn := Vector3(0, _rng.randf() * TAU, 0)
		if i % 5 == 0:
			flowers.append(Parts.at(pos, Vector3.ONE * _rng.randf_range(1.1, 1.6), turn))
		else:
			tufts.append(Parts.at(pos, Vector3.ONE * _rng.randf_range(0.8, 1.3), turn))
	_multimesh("Flowers", Parts.model("flower"), flowers)
	_multimesh("Tufts", Parts.model("grass_tuft"), tufts)


func _free_lawn(pos: Vector3) -> bool:
	if pos.length() < PLAZA + 0.5:
		return false
	var count := Game.LEVELS.size()
	var lines: Array[float] = [STALL.x, TENT.x, 180.0]
	for i in count:
		lines.append(gate_angle(i, count))
	for house in HOUSES:
		lines.append(house.x)
	for angle in lines:
		if Geometry3D.get_closest_point_to_segment(pos, Vector3.ZERO, around(angle, RADIUS)).distance_to(pos) < 1.6:
			return false
	for i in count:
		if pos.distance_to(around(gate_angle(i, count), GATE_REACH)) < 3.5:
			return false
	for spot: Vector3 in [CASE, GOALS, FIRE]:
		if pos.distance_to(spot) < 2.0:
			return false
	for i in count:
		if pos.distance_to(monument_place(i, count)) < 0.9:
			return false
	for spot in HOUSES + [STALL, TENT, MILL]:
		if pos.distance_to(around(spot.x, spot.y)) < 3.4:
			return false
	return true


func _multimesh(node_name: String, mesh: Mesh, places: Array[Transform3D]) -> void:
	if mesh == null:
		return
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


## Clouds, and behind every gate a small island far away in the colours of its level.
func _build_far() -> void:
	var puffs: Array[Transform3D] = []
	for i in 17:
		var below := i < 4
		var pos := around(_rng.randf() * 360.0, _rng.randf_range(35, 80), _rng.randf_range(-30, -18))
		if not below:
			pos = around(i * 27.7 + 138.5, _rng.randf_range(120, 160), _rng.randf_range(22, 62))
		var size := _rng.randf_range(4, 6.5) if below else _rng.randf_range(6, 10)
		for k in 3:
			var offset := Vector3((k - 1) * size * 1.1, _rng.randf_range(-0.1, 0.1) * size, _rng.randf_range(-0.3, 0.3) * size)
			puffs.append(Parts.at(pos + offset, Vector3(1.4, 0.7, 1.0) * size * (1.0 if k == 1 else 0.7)))
	var ball := Parts.ball(1.0, 7)
	# Far away: two bands are round enough.
	ball.rings = 2
	ball.material = HubParts.unshaded(Color(1.0, 0.98, 0.96))
	_multimesh("Clouds", ball, puffs)
	var pieces: Array[Array] = []
	var count := Game.LEVELS.size()
	for i in count:
		var theme: Dictionary = portals[i]._theme()
		var center := around(gate_angle(i, count) * 1.12 + 9.0, 105.0, 6.0 + 5.0 * (i % 2))
		var near: Color = theme.near
		var haze := Color(0.96, 0.95, 0.94)
		pieces.append([HubParts.painted(Parts.cylinder(9.0, 8.4, 2.0, 10), near.lerp(haze, 0.25)), &"", Parts.at(center)])
		pieces.append([HubParts.painted(Parts.cylinder(8.4, 1.0, 9.0, 10), Color(0.72, 0.56, 0.58).lerp(haze, 0.3)), &"", Parts.at(center + Vector3.DOWN * 5.5)])
		for k in 3:
			var hill := center + Vector3(4.2 * (k - 1), 1.0, -1.5 * (k % 2))
			var tall := 5.0 + 2.5 * (k % 2)
			var dome := Parts.ball(1.0, 8)
			dome.rings = 2
			pieces.append([HubParts.painted(dome, (theme.far as Color).lerp(haze, 0.2)), &"", Parts.at(hill, Vector3(3.4, tall, 3.0))])
	var node := MeshInstance3D.new()
	node.name = "FarIslands"
	node.mesh = Parts.merge(pieces)
	node.mesh.surface_set_material(0, HubParts.unshaded(Color.WHITE, true))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
