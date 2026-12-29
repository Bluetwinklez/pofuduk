extends Node3D
## "Pawhop Köyü": the village between the levels. No enemies, no damage, no goal; a fall only puts
## the player back at the start. Forward (-Z) is the fountain with the level gates on an arc behind
## it, one for each entry of Game.LEVELS. East is the hat stall, west the changing tent, south the
## houses. Paths between kerb stones lead from the arrival to every gate, the stall and the tent; a
## hedge along the edge is the frame. Angles below are degrees around the fountain: 0 = north (-Z), 90 = east.
##
## The village grows with the save: freed friends move in (villagers.gd), every finished level gets a
## monument by its gate and every treasure stands in the case (hub_decor.gd). The goal board shows
## three optional goals (hub_goals.gd, scripts/goals.gd). The first complete visit has fireworks.

const Parts := preload("res://scripts/level_parts.gd")
const Market := preload("res://scripts/levels/village_market.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const PortalScript := preload("res://scripts/things/level_portal.gd")
const SpotScript := preload("res://scripts/things/hub_spot.gd")
const VillagersScript := preload("res://scripts/things/villagers.gd")
const CoinsScript := preload("res://scripts/things/village_coins.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")
const GoalsScript := preload("res://scripts/things/hub_goals.gd")
const FireworksScript := preload("res://scripts/things/hub_fireworks.gd")
const TreatsScript := preload("res://scripts/things/village_treats.gd")
const Fx := preload("res://scripts/fx.gd")
const Motion := preload("res://scripts/motion.gd")

# --- Layout data --------------------------------------------------------------------------------

const RADIUS := 19.5
const SPAWN := Vector3(0, 0, 9.0)
const FALL_HEIGHT := -8.0
const PLAZA := 6.4
const FOUNTAIN_SOUND_REACH: float = 9.0
const FOUNTAIN_SOUND_DB: float = -21.0
const FOUNTAIN_SPLASH_INTERVAL: float = 0.37
const FOUNTAIN_SPLASH_REACH: float = 12.0
const DISTANCE_DETAIL: float = 17.0
const DETAIL_HYSTERESIS: float = 1.0
const GATE_REACH := 16.6
## Angle between two gates, and the widest arc all of them may take. All gates stand on the north
## side: the arrival, its camera and the way to the islet need the south.
const GATE_STEP := 30.0
const GATE_ARC := 159.0
## Houses: angle, distance.
const HOUSES: Array[Vector2] = [Vector2(131, 14.6), Vector2(157, 14.8), Vector2(202, 14.8), Vector2(229, 14.6)]
## Far enough round and out that neither stands before the outer gates, from the arrival or from the
## ring of the gate, and still in the picture of the arrival.
const STALL := Vector2(102, 13.4)
const TENT := Vector2(-106, 13.4)
## Distance from the stall and the tent to their rings.
const STALL_RING := 3.0
## Their name plates turn a little from the square toward the arrival.
const SIGN_AIM := Vector3(0, 0, 4.5)
const TENT_RING := 3.5
const MILL := Vector2(0, 16.8)
## The kiosk uses the original village totals footprint.
const BOARD := Vector3(-4.75, 0, 5.2)
const BOARD_SIZE := 0.64
const KIOSK_OFFSET := Vector3(-0.72, 0, 0)
const MILL_SCALE := Vector3(0.84, 1.0, 0.66)
const AXLE := Vector3(0, 10.2, 1.88)
const WELL_LIFT := 0.058
const WELL_STRETCH := 1.066
const WATER_LEVEL := WELL_LIFT + Decor.BASIN_Y * WELL_STRETCH
const ISLET := Vector3(0, 0.4, 24.2)
const TREES: Array[Vector2] = [Vector2(57, 17.7), Vector2(-57, 17.7), Vector2(23, 18.1), Vector2(-23, 18.1), Vector2(91, 17.4), Vector2(-91, 17.5),
	Vector2(112, 17.6), Vector2(-111, 17.6), Vector2(140, 17.7), Vector2(-140, 17.6), Vector2(168, 17.2), Vector2(-168, 17.4)]
const LAMPS: Array[Vector2] = [Vector2(23, 13.7), Vector2(-23, 13.7), Vector2(45.4, 17.2), Vector2(-45.4, 17.2), Vector2(120, 12.2), Vector2(-114, 11.0), Vector2(141, 11.2), Vector2(-141, 11.2)]
const POLES: Array[Vector2] = [Vector2(45, 15.4), Vector2(86, 15.6), Vector2(117, 16.6), Vector2(147, 12.2), Vector2(171, 14.6), Vector2(-171, 14.6), Vector2(-146.5, 17.0), Vector2(-114, 16.8), Vector2(-86, 15.6), Vector2(-45, 15.4)]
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
	[Vector3(-4.8, 0, 10.0), Vector3(6.7, 0, 7.0), Vector3(5.9, 0, 9.8)],
	[Vector3(-8.4, 0, 1.0), Vector3(-7.8, 0, -2.0), Vector3(-9.6, 0, -3.4)],
]
## Lives here from the start, close to where the player arrives.
const HOST_SPOT := Vector3(2.3, 0, 4.5)
const FIRE := Vector3(-6.4, 0, 8.2)
const CASE := Vector3(-9.3, 0, 4.9)
const GOALS := Vector3(3.3, 0, 8.2)
const GOALS_SIZE := 0.66
## Half the width of the way from the arrival and of the ways to the gates.
const BROAD := 1.45
const NARROW := 0.95
## The round place of earth around a ring.
const RING_PLACE := 2.08
## Clumps of flowers, x and z: beside the paths, the rings and the places of the animals.
const FLOWERS: Array[Vector2] = [Vector2(-2.3, 7.5), Vector2(2.2, 6.9), Vector2(-2.2, 9.7), Vector2(2.1, 9.3), Vector2(-2.1, 12.6), Vector2(2.2, 12.9),
	Vector2(4.6, 7.7), Vector2(-3.6, 6.2), Vector2(7.2, 4.7), Vector2(10.4, 6.0), Vector2(6.8, 10.4), Vector2(-8.2, 10.6), Vector2(-9.7, -0.5), Vector2(9.7, -0.5),
	Vector2(0, -7.2), Vector2(-15.0, -1.0), Vector2(15.4, -0.8), Vector2(-3.4, 16.2), Vector2(3.5, 15.9),
	Vector2(6.9, -15.4), Vector2(-7.0, -15.3), Vector2(12.6, -11.0), Vector2(-12.7, -10.9), Vector2(6.9, 3.3), Vector2(-6.1, -3.9), Vector2(6.1, -3.9), Vector2(-3.5, -6.3), Vector2(3.5, -6.3),
	Vector2(-2.6, 7.0), Vector2(-7.9, 5.9), Vector2(3.9, 9.9), Vector2(-14.0, 7.0), Vector2(14.1, 5.2)]
## Middle of the hedge along the edge, and how much of a side of the island one piece takes.
const HEDGE_REACH := 18.5
## Monuments stand beside the gates, away from the middle: metres to the side and to the front.
const MONUMENT := Vector2(2.75, 4.2)
## The windmill island far away: angle, distance, size.
const FAR_MILL := Vector3(16.8, 95.0, 0.82)

## Sign texts [from, to] metres from the camera: they fade in over the first band and out over the
## second. So a text never lies across the screen, and none is a smudge far away.
const HANGING_NEAR := Vector2(3.0, 4.6)
const PLATE_NEAR := Vector2(1.6, 2.6)
const SIGN_FAR := Vector2(24.0, 30.0)
## The names of the gates stay: the middle ones are read from the arrival.
const GATE_FAR := Vector2(40.0, 48.0)
## The names of the stall and the tent only come near their building: farther off they were cut by
## the counter and the posts in front of them.
const HANGING_FAR := Vector2(11.0, 13.0)
## Around the arrival the camera looks up a little more than elsewhere, and in the whole village it
## keeps a wider opening on screens that are not wide: the signs of all gates stand clear of the
## buttons at the top. Only around the arrival: the lower camera would stand behind the lamps.
const CAMERA_PITCH := deg_to_rad(-14.0)
const PITCH_REACH := 4.5
const CAMERA_ACROSS := 80.0
## Seen from the side a text fades between these (1 = straight from the front).
const SIGN_FACING := Vector2(0.18, 0.42)
## Distance to the middle of a gate's ring at which its card appears, and goes away again.
const CARD_NEAR := 3.4
const CARD_LEFT := 4.0

## Read by camera_rig.gd.
var camera_view := {"across": CAMERA_ACROSS}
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
var _water_material: ShaderMaterial
var _water_phase: float = 0.0
var _market := Market.new()
var _new_well := false
var _new_mill := false
var _sail_angle := 0.0
var _water_audio: AudioStreamPlayer3D
var _splash_left: float = 0.0
var _splash_stream: int = 0
var _distance_looks: Array[HubParts.DistanceLook] = []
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


## Set before the village enters the tree: it then builds nothing by itself, and whoever made it
## calls the steps of `pending` in order, a few a frame (main.gd, behind the title).
var staged := false
var pending: Array[Callable] = []


func _ready() -> void:
	_rng.seed = 41225
	Game.set_checkpoint(Transform3D(Basis.IDENTITY, SPAWN + Vector3.UP * 0.1), false)
	Game.kill_y = FALL_HEIGHT
	pending = [_build_sky, _build_camera_hint, _build_ground]
	for i in Game.LEVELS.size():
		pending.append(_build_gate.bind(i))
	pending.append_array([_build_middle, _build_middle_gates, _build_middle_end, _build_houses,
			_build_plants, _build_far, _build_shadows, _build_villagers, _build_rest])
	if not staged:
		for step in pending:
			step.call()
		pending.clear()


func _build_villagers() -> void:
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


func _build_rest() -> void:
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
	if state != Game.State.PLAYING and is_instance_valid(_water_audio) and _water_audio.playing:
		_water_audio.stop()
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
	if _sails:
		_sail_angle -= delta * (0.085 if Motion.reduced() else 0.17)
		_sails.rotation.z = _sail_angle
	if _marker:
		_marker.position.y = _marker_height + 0.25 * absf(sin(_time * 3.0))
		_marker.rotation.y = _time * 1.5
	if flame:
		flame.scale = Vector3(1.0 + 0.07 * sin(_time * 9.0), 1.0 + 0.13 * sin(_time * 7.3) + 0.06 * sin(_time * 17.0), 1.0 + 0.07 * cos(_time * 8.1))
		flame.rotation.y = 0.3 * sin(_time * 1.7)
	_update_signs()
	_update_card()
	_update_fountain(delta)
	_update_distance_looks()


func _update_fountain(delta: float) -> void:
	if _water_material == null or not is_instance_valid(_water_audio):
		return
	var reduced: bool = Motion.reduced()
	var motion_scale: float = Decor.REDUCED_WATER_SPEED if reduced else 1.0
	_water_phase = Decor.advance_fountain(_water_material, _water_phase, delta, motion_scale)
	var distance: float = INF
	if Game.is_playing() and is_instance_valid(Game.player):
		var player: Node3D = Game.player
		if player.is_inside_tree() and not player.is_queued_for_deletion():
			distance = player.global_position.distance_to(_water_audio.global_position)
	if not Sfx.muted and Sfx.sound_volume > 0.0 and distance < FOUNTAIN_SOUND_REACH:
		var gain: float = (1.0 - smoothstep(0.0, FOUNTAIN_SOUND_REACH, distance)) * Sfx.sound_volume
		_water_audio.volume_db = FOUNTAIN_SOUND_DB + linear_to_db(maxf(gain, 0.0001))
		if not _water_audio.playing:
			if _water_audio.stream == null:
				_water_audio.stream = Sfx.fountain_water()
			_water_audio.play()
	elif _water_audio.playing:
		_water_audio.stop()

	if int(Game.setting("quality")) != 2 or reduced or distance >= FOUNTAIN_SPLASH_REACH:
		_splash_left = 0.0
		return
	_splash_left -= delta
	if _splash_left <= 0.0:
		_splash_left = FOUNTAIN_SPLASH_INTERVAL
		var hit: Vector3 = Decor.stream_direction(_splash_stream) * Decor.STREAM_LANDING + Vector3.UP * Decor.BASIN_Y
		_splash_stream = (_splash_stream + 3) % Decor.STREAMS
		if _new_well:
			hit.y = WATER_LEVEL
		Fx.step(self, to_global(hit))


func _update_distance_looks() -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		return
	var here: Vector3 = to_local(eye.global_position)
	for look: HubParts.DistanceLook in _distance_looks:
		if not is_instance_valid(look.node):
			continue
		var threshold: float = DISTANCE_DETAIL + (DETAIL_HYSTERESIS if look.node.mesh == look.near else 0.0)
		var mesh: Mesh = look.far if here.distance_squared_to(look.center) > threshold * threshold else look.near
		if look.node.mesh != mesh:
			look.node.mesh = mesh


## Shows a text only where it can be read: from its front, not too close and not too far.
func _update_signs() -> void:
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye == null:
		return
	for label in signs:
		if label.has_meta(&"market_name") and label.get_meta(&"market_name") != label.atr(label.text):
			Market.fit_name(label)
		var way := eye.global_position - label.global_position
		var far := way.length()
		var hanging := label in hanging_signs
		var near := HANGING_NEAR if hanging else PLATE_NEAR
		var facing := label.global_basis.z.normalized().dot(way / maxf(far, 0.01))
		var away := HANGING_FAR if hanging else (GATE_FAR if label.name == &"NameLabel" else SIGN_FAR)
		var alpha := smoothstep(near.x, near.y, far) * (1.0 - smoothstep(away.x, away.y, far)) \
				* smoothstep(SIGN_FACING.x, SIGN_FACING.y, facing)
		# The menus of the stall and the tent have headings of their own.
		if hanging and Game.state == Game.State.TITLE:
			alpha = 0.0
		if label == goal_board.texts:
			var close: float = goal_board.closeness(far)
			goal_board.show_far(alpha, close)
			alpha *= close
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


## Read by camera_rig.gd.
func _build_camera_hint() -> void:
	var place := Node3D.new()
	place.name = "ArrivalView"
	place.position = SPAWN
	place.set_meta(&"camera", {"radius": PITCH_REACH, "pitch": CAMERA_PITCH})
	place.add_to_group(&"camera_hint")
	add_child(place)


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
	var count := Game.LEVELS.size()
	var angles: Array[float] = []
	for i in count:
		var angle := gate_angle(i, count)
		angles.append(angle)
		var end := around(angle, GATE_REACH - PortalScript.SPOT.z)
		parts.market_route.append(Vector2.ZERO)
		parts.market_route.append(Vector2(end.x, end.z))
	parts.market_route.append(Vector2.ZERO)
	parts.market_route.append(Vector2(0, RADIUS - 0.9))
	parts.island(Vector3.ZERO, RADIUS, RADIUS)
	parts.plaza(Vector3.ZERO, PLAZA)
	for angle in angles:
		_ring_way(parts, angle, GATE_REACH - PortalScript.SPOT.z)
	Market.planters(parts, self, angles)
	_ring_way(parts, STALL.x, STALL.y - STALL_RING)
	_ring_way(parts, TENT.x, TENT.y - TENT_RING)
	_main_way(parts)
	_plaza_edge(parts)
	parts.dirt_round(FIRE, 2.0)
	_hedges(parts)
	# One mesh with the islet behind the houses: a draw call less.
	parts.island(ISLET, 2.1, 2.1)
	parts.prop("tree_fruit", Parts.at(ISLET + Vector3(0, 0, 1.35), Vector3.ONE * 0.62))
	parts.solid_prism(ISLET + Vector3(0, 2, 1.35), 0.2, 0.2, 2.0)
	_finish(parts)


## Worn earth from the square to the ring, with a soft edge around the approach.
func _ring_way(parts: HubParts, angle: float, reach: float) -> void:
	var ring := around(angle, reach)
	var start := around(angle, PLAZA)
	var opening := asin((NARROW + 0.1) / RING_PLACE)
	if HubParts.VILLAGE_NEW["paving"]:
		var half := 1.5 if reach > STALL.y else NARROW
		parts.dirt(start, around(angle, reach - 1.05), half)
		parts.dirt_round(ring, RING_PLACE, 18, start - ring, half)
		if reach > STALL.y:
			for side: float in [-1.0, 1.0]:
				var line := PackedVector3Array()
				for j in 7:
					var dist := lerpf(PLAZA + 0.95, reach - RING_PLACE, j / 6.0)
					var width := 1.57 + 0.10 * sin(j * 1.6 + deg_to_rad(angle))
					line.append(around(angle, dist) + around(angle + 90.0, width * side))
				parts.kerb(line)
		return
	parts.dirt(start, ring, NARROW)
	parts.dirt_round(ring, RING_PLACE)
	var home := deg_to_rad(-angle)
	for side: float in [-1.0, 1.0]:
		var beside := around(angle + 90.0, (NARROW + 0.1) * side)
		parts.kerb(PackedVector3Array([around(angle, PLAZA + 0.2) + beside, around(angle, reach - RING_PLACE * cos(opening)) + beside]))
		# Seen from the ring, the square lies at this angle.
		if side < 0.0:
			parts.kerb_arc(ring, RING_PLACE, home + opening, home + deg_to_rad(112.0))
		else:
			parts.kerb_arc(ring, RING_PLACE, home - deg_to_rad(112.0), home - opening)


## The way the player arrives on, down to the edge toward the islet.
func _main_way(parts: HubParts) -> void:
	var last := RADIUS - 0.9
	parts.dirt(around(180, PLAZA - 0.1), around(180, last), BROAD)
	for side: float in [-1.0, 1.0]:
		var x := (BROAD + 0.1) * side
		# Opens like a funnel toward the square.
		parts.kerb(PackedVector3Array([Vector3(x + 0.75 * side, 0, PLAZA - 0.1), Vector3(x + 0.18 * side, 0, PLAZA + 0.75), Vector3(x, 0, PLAZA + 1.6), Vector3(x, 0, last)]))
		if not HubParts.VILLAGE_NEW["paving"]:
			parts.dirt(Vector3(x - 0.3 * side, 0, PLAZA - 0.3), Vector3(x - 0.3 * side, 0, PLAZA + 1.2), 0.5)


## Kerb around the square, open where a way begins.
func _plaza_edge(parts: HubParts) -> void:
	var edge := PLAZA + 0.13
	var gaps: Array[Vector2] = [Vector2(0.0, asin((BROAD + 0.95) / edge))]
	var narrow := asin(1.65 / edge)
	var ways: Array[float] = [STALL.x, TENT.x]
	for i in Game.LEVELS.size():
		ways.append(gate_angle(i, Game.LEVELS.size()))
	for way in ways:
		# From degrees with 0 = north to radians with 0 = +Z.
		gaps.append(Vector2(fposmod(PI - deg_to_rad(way), TAU), narrow))
	gaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for i in gaps.size():
		var next := gaps[(i + 1) % gaps.size()] + (Vector2(TAU, 0) if i == gaps.size() - 1 else Vector2.ZERO)
		if next.x - next.y > gaps[i].x + gaps[i].y:
			parts.kerb_arc(Vector3.ZERO, edge, gaps[i].x + gaps[i].y, next.x - next.y)


## Two pieces along every side of the island. Open in the south, where the islet is, and in the north
## behind the mill, where two coins lie.
func _hedges(parts: HubParts) -> void:
	for i in Parts.SIDES:
		var turn := TAU * (i + 0.5) / Parts.SIDES
		for side: float in [-1.0, 1.0]:
			var foot := Basis(Vector3.UP, turn) * Vector3(side * (HubParts.HEDGE.x * 0.5 + 0.03), 0, HEDGE_REACH)
			if absf(foot.x) > 3.2:
				parts.hedge(foot, turn)


## The middle section, in three steps.
var _middle: HubParts


func _build_middle() -> void:
	_middle = HubParts.new(self, "Middle")
	var parts := _middle
	var fountain := Parts.model("village3_well")
	_new_well = fountain != null
	if not _new_well:
		fountain = Parts.model("village_fountain")
	if fountain == null:
		fountain = Decor.fountain_stone()
	if fountain:
		parts._look(fountain, &"", Transform3D.IDENTITY)
	if _new_well:
		Parts.camera_box(self, Vector3.UP * 2.16, Vector3(0.68, 0.88, 0.68))
		for i in 12:
			var yaw := TAU * i / 12.0
			var ray := Vector3.BACK.rotated(Vector3.UP, yaw)
			Parts.camera_box(self, ray * 2.12 + Vector3.UP * 0.45, Vector3(1.24, 0.90, 0.75), yaw)
	parts.solid_prism(Vector3.UP * 0.6, 2.2, 2.2, 0.6)
	parts.solid_prism(Vector3.UP * 1.75, 0.9, 0.9, 1.4)
	parts._cast(Parts.cylinder(2.1, 2.1, 0.5, 12), Parts.at(Vector3.UP * 0.25))
	parts._cast(Parts.cylinder(0.85, 0.3, 1.4, 8), Parts.at(Vector3.UP * 1.0))
	var lamp: Array = Market.Batches.model_pair("village3_light")
	for i in LAMPS.size():
		var foot := around(LAMPS[i].x, LAMPS[i].y)
		var lit := i not in [2, 3]
		parts.post("hub_lamp", foot, i * 0.5, 0.26, 3.1, lit and lamp[0] == null)
		if not lit:
			Market.tree_on_post(parts, self, foot, 3.1, LAMPS[i].x)
		elif lamp[0] != null:
			var pose := Parts.at(foot, Vector3.ONE, Vector3(0, i * 0.5, 0))
			parts._look(lamp[0], &"", pose)
			if lamp[1] != null:
				_market.glow.append([lamp[1], &"", pose])
			parts._cast(Parts.cylinder(0.20, 0.23, 3.0, 8), Parts.at(foot + Vector3.UP * 1.5))
			Parts.camera_box(self, foot + Vector3.UP * 3.04, Vector3(0.84, 0.74, 0.84))
	_build_board(parts)
	_build_progress(parts)
	var mill := around(MILL.x, MILL.y)
	var tower := Parts.model("village3_mill")
	_new_mill = tower != null and Parts.model("village3_sails") != null
	parts.post("hub_mill", mill, 0.0, 1.75, 6.0, not _new_mill)
	if _new_mill:
		# Narrow the footprint around the two coins behind the tower.
		parts._look(tower, &"", Parts.at(mill, MILL_SCALE))
		parts._cast(Parts.cylinder(2.28, 2.65, 1.66, 10), Parts.at(mill + Vector3.UP * 0.83, MILL_SCALE))
		Parts.camera_box(self, mill + Vector3.UP * 0.84, Vector3(4.46, 1.68, 3.82))
		Parts.camera_box(self, mill + Vector3.UP * 3.48, Vector3(3.8, 3.92, 3.0))
		Parts.camera_box(self, mill + Vector3.UP * 4.75, Vector3(4.42, 1.14, 3.48))
		Parts.camera_box(self, mill + Vector3.UP * 9.9, Vector3(3.2, 9.3, 2.52))
		Parts.camera_box(self, mill + AXLE * MILL_SCALE + Vector3.BACK * 0.06, Vector3(9.0, 9.0, 0.58))
		parts._cast(Parts.cylinder(1.48, 2.28, 9.13, 10), Parts.at(mill + Vector3.UP * 6.085, MILL_SCALE))


func _build_middle_gates() -> void:
	var parts := _middle
	_batch_gates(parts)
	_build_stall(parts)
	_build_tent(parts)
	# Keep the old solid order. Only the ends of the single garland need supports.
	for i in POLES.size():
		var foot := around(POLES[i].x, POLES[i].y)
		parts.solid_prism(foot + Vector3.UP * POLE_HEIGHT, 0.16, 0.16, POLE_HEIGHT)
		if i == 0 or i == POLES.size() - 1:
			parts.paint(Parts.cylinder(0.12, 0.17, POLE_HEIGHT, 8), Color("905834"), Parts.at(foot + Vector3.UP * 2.8))
			parts._cast(Parts.cylinder(0.12, 0.16, POLE_HEIGHT, 6), Parts.at(foot + Vector3.UP * 2.8))
		else:
			Market.tree_on_post(parts, self, foot, POLE_HEIGHT, POLES[i].x)
	var spacing := 0.86 if Game.all_levels_done() else 1.35
	parts.bunting(_pole_top(0), _pole_top(POLES.size() - 1), 0.88, spacing)
	_market.finish_light(self)


func _build_middle_end() -> void:
	var parts := _middle
	_middle = null
	var mill := around(MILL.x, MILL.y)
	_finish(parts)
	var treats := TreatsScript.new()
	treats.name = "VillageTreats"
	treats.plaza = get_node("Middle/Looks") as MeshInstance3D
	add_child(treats)
	var water: MeshInstance3D = Decor.fountain_water()
	if _new_well:
		# Retain the shared water mesh, its UVs and the shader's local spray height.
		# Basin 0.57 m, lip 1.87 m, upper fan 0.84 m and landing 1.40 m.
		water.scale.y = WELL_STRETCH
		water.position.y = WELL_LIFT
	add_child(water)
	_water_material = water.material_override as ShaderMaterial
	_water_audio = AudioStreamPlayer3D.new()
	_water_audio.name = "FountainAudio"
	_water_audio.position.y = WATER_LEVEL if _new_well else Decor.BASIN_Y
	_water_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(_water_audio)
	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.position = mill + (AXLE * MILL_SCALE if _new_mill else Vector3(0, 5.4, 1.62))
	_sails.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := MeshInstance3D.new()
	look.mesh = Parts.model("village3_sails" if _new_mill else "hub_sails")
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sails.add_child(look)
	add_child(_sails)


## What stands in the village for the player's progress, and the goal board.
func _build_progress(parts: HubParts) -> void:
	Decor.fire_place(parts, FIRE)
	Decor.treasure_case(parts, CASE, HubParts.yaw_to(CASE, SPAWN + Vector3(-1, 0, -2)))
	var turn := HubParts.yaw_to(GOALS, SPAWN + Vector3(0, 0, 1.5))
	var kiosk := Parts.model("village3_kiosk")
	if kiosk:
		# The former notice has a solid of its own. A slim open trellis
		# marks its footprint at the entrance to the square.
		var frame := Parts.at(GOALS, Vector3.ONE * GOALS_SIZE, Vector3(0, turn, 0))
		parts.solid_turned(frame * Vector3(0, 1.7, 0), Vector3(Decor.WALL.x, 3.4, 0.3) * GOALS_SIZE, Vector3(0, turn, 0))
		Market.trellis(parts, frame)
	else:
		Decor.goal_board(parts, GOALS, turn, GOALS_SIZE)
	goal_board = GoalsScript.new()
	goal_board.name = "Goals"
	goal_board.transform = Parts.at(GOALS, Vector3.ONE * GOALS_SIZE, Vector3(0, turn, 0))
	if kiosk:
		goal_board.transform = _kiosk_pose().translated_local(KIOSK_OFFSET) * Parts.at(Vector3(-0.83, 1.06, 0.08), Vector3.ONE * 0.41)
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


## Both displays use the same two-panel kiosk, turned toward the arrival.
static func _kiosk_yaw() -> float:
	return HubParts.yaw_to(BOARD, SPAWN + Vector3(0, 0, 3))


static func _kiosk_pose() -> Transform3D:
	return Parts.at(BOARD, Vector3.ONE, Vector3(0, _kiosk_yaw(), 0))


func _build_board(parts: HubParts) -> void:
	var frame := _kiosk_pose()
	var turn := Vector3(0, _kiosk_yaw(), 0)
	parts.solid_turned(BOARD + Vector3.UP * 1.3, Vector3(2.5, 2.6, 0.3), turn)
	var mesh := Parts.model("village3_kiosk")
	var modern := mesh != null
	var place := frame
	if modern:
		place = frame.translated_local(KIOSK_OFFSET)
		Market.kiosk_back(parts, place)
		Parts.camera_box(self, place.origin + Vector3.UP * 1.4, Vector3(3.75, 2.8, 0.68), turn.y)
		Parts.camera_box(self, place.origin + Vector3.UP * 3.1, Vector3(4.16, 0.94, 1.12), turn.y)
	else:
		mesh = Parts.model("village_board" if HubParts.VILLAGE_NEW["boards"] else "hub_board")
		place = frame.scaled_local(Vector3.ONE * BOARD_SIZE)
	if mesh:
		parts._look(mesh, &"", place)
	parts._cast(Parts.box(Vector3(3.3, 2.5, 0.1)), place.translated_local(Vector3.UP * 2.0))
	var holder := Node3D.new()
	holder.name = "Board"
	holder.transform = place
	if modern:
		holder.transform = place * Parts.at(Vector3(0.83, 1.81, 0.10), Vector3.ONE * 0.41)
	add_child(holder)
	var texts := {
		"Heading": [Game.HUB.name, 0.46, Vector3(0, 2.72, 0.12)],
		"Stars": ["%d/%d" % [Game.total_stars(), Game.max_stars()], 0.72, Vector3(0.4, 2.0, 0.12)],
		"Treasures": ["%d/%d" % [Game.total_treasures(), Game.max_treasures()], 0.72, Vector3(0.4, 1.25, 0.12)],
	}
	for key: String in texts:
		var color := Color("fff3b0") if key == "Heading" else Color.WHITE
		var label := HubParts.label(texts[key][0], texts[key][1], 2.9, color)
		label.name = key
		label.position = texts[key][2]
		if modern:
			label.position -= Vector3(0, 1.92, 0.12)
			label.modulate = Market.INK
			label.outline_size = 0
		holder.add_child(label)
	for i in 2:
		var icon := Parts.model("hub_star" if i == 0 else "hub_nut")
		var pos := Vector3(-0.95, 2.0 - i * 0.75, 0.12)
		if modern:
			pos -= Vector3(0, 1.92, 0.12)
		if icon:
			parts._look(icon, &"", holder.transform * Parts.at(pos, Vector3.ONE * (0.72 if i == 0 else 0.66)))


func _build_houses() -> void:
	var parts := HubParts.new(self, "Houses")
	var far_pieces: Array[Array] = []
	var center := Vector3.ZERO
	for i in HOUSES.size():
		var foot := around(HOUSES[i].x, HOUSES[i].y)
		center += foot
		parts.house(foot, HubParts.yaw_to(foot, Vector3.ZERO), HubParts.ROOFS[i % HubParts.ROOFS.size()], far_pieces)
	_finish(parts)
	_distance_looks.append(parts.distance_look(center / HOUSES.size(), far_pieces))
	var ridge := HubParts.new(self, "MarketSkyline")
	Market.skyline(ridge, self)
	_finish(ridge)
	# Scenery only: without shapes its body would be an empty entry in the world.
	ridge._body.free()


static func _pole_top(index: int) -> Vector3:
	return around(POLES[index].x, POLES[index].y, POLE_HEIGHT - 0.1)


func _build_gate(i: int) -> void:
	var count := Game.LEVELS.size()
	var gate: Node3D = PortalScript.new()
	gate.name = "Gate_%s" % Game.LEVELS[i].id
	gate.entry = Game.LEVELS[i]
	gate.index = i
	gate.position = around(gate_angle(i, count), GATE_REACH)
	gate.rotation.y = HubParts.yaw_to(gate.position, Vector3.ZERO)
	add_child(gate)
	portals.append(gate)
	if Game.LEVELS[i].id == Game.level_id():
		_build_marker(gate)


## Keep gate triggers and labels on their own nodes. Only missing imports
## use the original arch, picture and sign.
func _batch_gates(parts: HubParts) -> void:
	var fallback: Array[Array] = []
	var holder: MeshInstance3D
	for gate in portals:
		var arch := gate.get_node("Arch/Looks") as MeshInstance3D
		var picture := gate.get_node("Picture") as MeshInstance3D
		if not _market.door(parts, gate):
			for piece: Array in gate.shadows:
				_shadows.append([piece[0], piece[1], gate.transform * piece[2]])
			parts._look(arch.mesh, &"", gate.transform)
			if holder == null:
				holder = picture
			fallback.append([picture.mesh, &"", gate.transform * picture.transform])
		gate.shadows.clear()
		arch.mesh = null
		picture.mesh = null
	if holder:
		var local := holder.global_transform.affine_inverse() * global_transform
		for piece in fallback:
			piece[2] = local * (piece[2] as Transform3D)
		holder.mesh = Parts.merge(fallback)
		holder.material_override = HubParts.unshaded(Color.WHITE, true)


## A bouncing arrow over the gate of the level chosen on the title screen (or played last).
func _build_marker(gate: Node3D) -> void:
	_marker = Node3D.new()
	_marker.name = "Marker"
	_marker_height = 5.43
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

func _build_stall(batch: HubParts) -> void:
	var foot := around(STALL.x, STALL.y)
	var turn := Vector3(0, HubParts.yaw_to(foot, Vector3.ZERO), 0)
	var place := Parts.at(foot, Vector3.ONE, turn)
	var parts := HubParts.new(self, "Stall")
	var mesh := Parts.model("village3_stand")
	var new_stand := mesh != null
	if not new_stand:
		mesh = Parts.model("village_stall" if HubParts.VILLAGE_NEW["market"] else "hub_stall")
	if mesh:
		parts._look(mesh, &"", place)
	if new_stand:
		Parts.camera_box(self, place * Vector3(0, 2.36, 1.13), Vector3(4.1, 0.47, 0.18), turn.y)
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
		if new_stand:
			spot.y = 0.98 if shown < 3 else 1.63
		# The counter and the back wall hide one side of them for good.
		var turned := Vector3(0, PI + 0.3, 0)
		var hidden := (Basis.from_euler(turned).inverse() * Vector3.FORWARD).snapped(Vector3.ONE * 0.001)
		parts._look(HubParts.without(look, hidden, 0.25), &"", place * Parts.at(spot, Vector3.ONE * 1.25, turned))
		shown += 1
	parts.crate_step(place * Vector3(3.0, 0, 0.3), turn.y + 0.2)
	stall_spot = _menu_spot(parts, "StallSpot", place, Vector3(0, 0, STALL_RING), Color(1.0, 0.66, 0.66), "shop")
	parts.give_shadows(_shadows)
	parts.give_looks(batch._pieces)
	_sign("Şapkalar", place * Vector3(0, 2.92, 1.5), HubParts.yaw_to(foot, SIGN_AIM))


func _build_tent(batch: HubParts) -> void:
	var foot := around(TENT.x, TENT.y)
	var turn := Vector3(0, HubParts.yaw_to(foot, Vector3.ZERO), 0)
	var place := Parts.at(foot, Vector3.ONE, turn)
	var parts := HubParts.new(self, "Tent")
	parts.post("village_tent" if HubParts.VILLAGE_NEW["market"] else "hub_tent", foot, turn.y, 1.95, 3.0)
	# The roof and the curtains stand out from the wall: without these the camera slips into them.
	parts.solid_stump(foot + Vector3.UP * 1.95, 2.3, 0.25, 1.85)
	parts.solid_turned(place * Vector3(0, 0.95, 1.95), Vector3(2.1, 1.9, 0.7), turn)
	var mirror := Parts.model("hub_mirror")
	if mirror:
		parts._look(mirror, &"", place * Parts.at(Vector3(2.7, 0, 1.2), Vector3.ONE, Vector3(0, -0.35, 0)))
	parts.solid_turned(place * Vector3(2.7, 1.1, 1.2), Vector3(1.7, 2.2, 0.4), turn + Vector3(0, -0.35, 0))
	parts._cast(Parts.box(Vector3(1.4, 1.9, 0.1)), place * Parts.at(Vector3(2.7, 1.1, 1.2), Vector3.ONE, Vector3(0, -0.35, 0)))
	tent_spot = _menu_spot(parts, "TentSpot", place, Vector3(0, 0, TENT_RING), Color(0.80, 0.70, 1.0), "animals")
	parts.give_shadows(_shadows)
	parts.give_looks(batch._pieces)
	_sign("Hayvanını seç", place * Vector3(0, 2.75, 2.35), HubParts.yaw_to(foot, SIGN_AIM))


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
	var village_planting: bool = HubParts.VILLAGE_NEW["planting"]
	var bloom: ArrayMesh = HubParts._tops(Parts.model("village_flowers")) if village_planting else null
	for quarter in 4:
		var parts := HubParts.new(self, "Trees%d" % quarter)
		var distant: Array[Array] = []
		var center := Vector3.ZERO
		var count: int = 0
		for i in TREES.size():
			var tree := TREES[i]
			if int(fposmod(tree.x, 360.0) / 90.0) != quarter:
				continue
			var foot := around(tree.x, tree.y)
			var asset := "village3_tree" if Parts.model("village3_tree") else "tree_round"
			var height := 0.75 if absf(tree.x) >= 140.0 else 1.0
			var tree_scale := Vector3(0.73, height, 0.73)
			var yaw := HubParts.yaw_to(foot, Vector3.ZERO) + 0.42 * sin(i * 1.9)
			parts.village_tree(asset, Parts.at(foot, tree_scale, Vector3(0, yaw, 0)), distant)
			Parts.camera_box(self, foot + Vector3.UP * 3.48 * height, Vector3(3.0, 3.1 * height, 2.4), yaw)
			parts.solid_prism(foot + Vector3.UP * 2.4, 0.3, 0.3, 2.4)
			if village_planting:
				var inward := -foot.normalized()
				parts.tuft(foot + inward * 0.84 + inward.cross(Vector3.UP) * 0.32, i * 1.91, 0.80)
				if bloom and i in [2, 7, 10]:
					var beside := foot + inward * 1.12 - inward.cross(Vector3.UP) * 0.46
					parts._look(bloom, &"", Parts.at(beside, Vector3.ONE * 0.72, Vector3(0, i * 1.73, 0)))
			center += foot
			count += 1
		for i in FLOWERS.size():
			var spot := Vector3(FLOWERS[i].x, 0, FLOWERS[i].y)
			if int(fposmod(rad_to_deg(atan2(spot.x, -spot.z)), 360.0) / 90.0) == quarter:
				if village_planting:
					if i not in [0, 1, 6, 7, 10, 11, 30, 32]:
						continue
					if bloom:
						var place := Parts.at(spot, Vector3.ONE * (0.90 + 0.17 * (i % 3)), Vector3(0, i * 2.17, 0))
						parts._look(bloom, &"", place)
					if i in [0, 1, 6, 7, 30]:
						parts.tuft(spot + Vector3(0.53 if spot.x > 0.0 else -0.53, 0, 0.16), i * 1.71, 0.88)
				else:
					parts.flowers(spot, i, 1.0 + 0.12 * (i % 3), distant)
				center += spot
				count += 1
		_finish(parts)
		if count > 0:
			_distance_looks.append(parts.distance_look(center / count, distant))
	if village_planting:
		return
	var tufts: Array[Transform3D] = []
	for i in 260:
		var pos := around(_rng.randf() * 360.0, sqrt(_rng.randf_range(0.14, 0.93)) * RADIUS)
		if not _free_lawn(pos):
			continue
		var turn := Vector3(0, _rng.randf() * TAU, 0)
		tufts.append(Parts.at(pos, Vector3.ONE * _rng.randf_range(0.8, 1.3), turn))
	_multimesh("Tufts", HubParts.without(Parts.model("grass_tuft"), Vector3.DOWN, 0.9), tufts)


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
	if absf(pos.x) < BROAD + 0.5 and pos.z > 0.0:
		return false
	for spot: Vector3 in [CASE, GOALS, FIRE, BOARD]:
		if pos.distance_to(spot) < 2.3:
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


## Clouds and the distant islands behind the market.
func _build_far() -> void:
	var pieces: Array[Array] = []
	var puff: SphereMesh = Parts.ball(1.0, 7)
	puff.rings = 1
	var cloud: ArrayMesh = HubParts.painted(puff, Color(1.0, 0.98, 0.96, 0.5))
	# The clouds below the village are the sky's own (shaders/sky.gdshader).
	var cloud_groups := 8 if HubParts.VILLAGE_NEW["horizon"] else 13
	for i in cloud_groups:
		var step := 45.0 if HubParts.VILLAGE_NEW["horizon"] else 27.7
		var pos := around(i * step + 249.3, _rng.randf_range(120, 160), _rng.randf_range(22, 62))
		var size := _rng.randf_range(6, 10)
		for k in 3:
			var offset := Vector3((k - 1) * size * 1.1, _rng.randf_range(-0.1, 0.1) * size, _rng.randf_range(-0.3, 0.3) * size)
			pieces.append([cloud, &"", Parts.at(pos + offset, Vector3(1.4, 0.7, 1.0) * size * (1.0 if k == 1 else 0.7))])
	if HubParts.VILLAGE_NEW["horizon"]:
		var islands: ArrayMesh = HubParts.Kit.far_ring(PackedVector3Array(), HubParts.PALETTE)
		pieces.append([HubParts.hazy(islands, Color("97bbcd"), 0.36), &"", Transform3D.IDENTITY])
	else:
		_legacy_horizon(pieces)
	var node := MeshInstance3D.new()
	node.name = "FarIslands"
	node.mesh = Parts.merge(pieces)
	node.mesh.surface_set_material(0, HubParts.unshaded(Color.WHITE, true))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _legacy_horizon(pieces: Array[Array]) -> void:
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
			dome.rings = 1
			pieces.append([HubParts.painted(dome, (theme.far as Color).lerp(haze, 0.2)), &"", Parts.at(hill, Vector3(3.4, tall, 3.0))])
	var mill := Parts.model("hub_far")
	if mill:
		var place := around(FAR_MILL.x, FAR_MILL.y, 8.6)
		pieces.append([HubParts.hazy(mill, Color(0.93, 0.95, 0.98), 0.14), &"", Parts.at(place, Vector3.ONE * FAR_MILL.z, Vector3(0, HubParts.yaw_to(place, SPAWN), 0))])
