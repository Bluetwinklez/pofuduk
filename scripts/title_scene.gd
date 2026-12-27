extends Node3D
## The picture behind the title: a warm late-afternoon floating village with terraced gardens,
## thatched cottages, windmill, waterfalls, bridge, fountain, bunting, hot-air balloons, drifting
## dandelion seeds and the animals waving, the chosen one in front on a star pedestal.
## Made by main.gd for the title only and freed as soon as play starts; the HUD hides it while
## the hat shop shows the real player (set_shown).

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const Look := preload("res://scripts/look.gd")
const Motion := preload("res://scripts/motion.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")
const Props := preload("res://scripts/title_props.gd")

## Where it stands: out of sight of every level.
const FAR_AWAY := Vector3(0, 0, 4000)
const FOV := 30.0
const PITCH := deg_to_rad(-7.0)
## The place in front, then the others. An animal is at home in one of them, see HOMES.
const SPOTS: Array[Vector3] = [
	Vector3(0.05, 0.22, 1.0),
	Vector3(-1.38, 0.0, 0.1),
	Vector3(1.22, 0.0, 0.1),
	Vector3(-1.68, 1.0, -1.95),
	Vector3(0.05, 1.0, -2.15),
	Vector3(1.48, 1.0, -1.95),
	Vector3(-0.85, 1.0, -1.80),
	Vector3(2.60, 0.44, -1.70),
]
const HOMES: Array[String] = ["rabbit", "cat", "penguin", "frog", "chick", "fox", "raccoon", "crocodile"]
## The chosen animal is this much bigger than the others.
const FRONT_SIZE := 1.14
## Room an animal takes, for the framing and for the tests: half its width and its height.
const HALF := 0.47
const TALL := 1.36
## and the waving arm, which reaches out to the left of the picture.
const WAVE := 0.26
const HOP_SECONDS := 0.5
const GRASS: Array[Color] = [Color(0.44, 0.64, 0.27), Color(0.50, 0.69, 0.30), Color(0.37, 0.57, 0.24)]
const LIP := Color(0.34, 0.53, 0.22)
const ROCK: Array[Color] = [Color(0.57, 0.39, 0.28), Color(0.51, 0.35, 0.25), Color(0.62, 0.44, 0.32), Color(0.45, 0.31, 0.23)]
const ROCK_TIP := Color(0.39, 0.26, 0.19)
const SLAB: Array[Color] = [Color(0.86, 0.66, 0.51), Color(0.90, 0.72, 0.58), Color(0.82, 0.61, 0.48)]
const HAZE := Color(0.96, 0.85, 0.81)
const WATER := Color(0.44, 0.82, 0.99)
const MILL := Vector3(2.35, 2.35, -15.8)
const MILL_SIZE := 0.35
const MILL_YAW := -0.28
const FOUNTAIN_FOOT := Vector3(-2.05, 0.85, -5.35)
const FOUNTAIN_SCALE := 0.44
## Streaks of the waterfalls repeat after this many metres.
const FALL_STEP := 0.9

## [base position, scale, variant] for the distant hot-air balloons.
const BALLOON_SPOTS: Array[Array] = [
	[Vector3(1.1, 5.6, -32.0), 0.62, 0],
	[Vector3(-11.5, 7.2, -40.0), 0.55, 1],
	[Vector3(-5.0, 4.8, -46.0), 0.42, 2],
]

## [base position, scale, phase] for the drifting dandelion seeds.
const SEED_SPOTS: Array[Array] = [
	[Vector3(-6.2, 3.8, -14.0), 1.05, 0.0],
	[Vector3(-3.8, 4.8, -18.0), 0.95, 1.3],
	[Vector3(-0.9, 4.5, -15.5), 0.90, 2.6],
	[Vector3(1.6, 5.0, -21.0), 1.00, 3.9],
	[Vector3(4.5, 4.3, -17.0), 0.95, 5.1],
	[Vector3(6.2, 3.0, -13.0), 0.85, 0.7],
	[Vector3(-7.6, 1.9, -12.0), 0.90, 2.1],
	[Vector3(-2.6, 2.7, -11.5), 0.80, 4.4],
	[Vector3(3.1, 3.2, -13.5), 0.85, 5.8],
]

static var _land_cache: Dictionary = {}

var camera: Camera3D
var sun: DirectionalLight3D
## Animal id -> its model.
var animals := {}

var _level: Node3D
var _petals: Array[Node] = []
var _play_camera: Camera3D
var _paint: ShaderMaterial
var _environment: Environment
var _sails: Node3D
var _streaks: MeshInstance3D
var _clouds: MeshInstance3D
var _balloons: Array[MeshInstance3D] = []
var _seeds: MultiMeshInstance3D
var _fountain_material: ShaderMaterial
var _fountain_phase := 0.0
## Animal id -> {"from", "to": Vector3, "size_from", "size_to", "t"} of its way to its place.
var _ways := {}
var _chosen := ""
var _rng := RandomNumberGenerator.new()
var _grass_noise: FastNoiseLite


## `level` is hidden while this is shown, `play_camera` gets the picture back afterwards.
func setup(level: Node3D, play_camera: Camera3D) -> void:
	_level = level
	# Tests build the picture alone, without a level behind it.
	if is_instance_valid(level):
		_petals = level.find_children("Petals", "", true, false)
	_play_camera = play_camera


func _ready() -> void:
	position = FAR_AWAY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 90210
	_build_sky()
	_build_land()
	_dress(true)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = FOV
	camera.near = 0.5
	camera.far = 220.0
	camera.environment = _environment
	add_child(camera)
	var view := get_viewport().get_visible_rect()
	frame(Rect2(view.size * Vector2(0.5, 0.15), view.size * Vector2(0.46, 0.65)))
	Game.character_changed.connect(_on_character_changed)
	Game.hat_changed.connect(_on_hat_changed)
	Game.settings_changed.connect(_on_settings)
	_on_settings()
	set_shown(true)


func _exit_tree() -> void:
	if visible:
		set_shown(false)


func _on_character_changed(_id: String) -> void:
	_dress(false)


func _on_hat_changed(_id: String) -> void:
	_dress(false)


func set_shown(shown: bool) -> void:
	visible = shown
	set_process(shown)
	if is_instance_valid(_level):
		_level.visible = not shown
		_hold_petals()
	var wanted := camera if shown else _play_camera
	if is_instance_valid(wanted) and wanted.is_inside_tree():
		wanted.make_current()


## The petals (or snow) of the level fly around whatever camera is in use, so they wait as well.
func _hold_petals() -> void:
	var shown := not visible and int(Game.setting("quality")) > 0
	for entry: Node in _petals:
		if is_instance_valid(entry) and entry is Node3D:
			entry.visible = shown


## The model of the chosen animal.
func front() -> Node3D:
	return animals.get(_chosen)


## Puts the chosen animal alone on the render layer of the light that shines from the camera.
func light_front(layer: int) -> void:
	for id: String in animals:
		for part: VisualInstance3D in animals[id].find_children("*", "VisualInstance3D", true, false):
			part.layers = (part.layers | layer) if id == _chosen else (part.layers & ~layer)


## Rectangle of an animal on the canvas, at the place where it stands or goes to.
func screen_rect(id: String) -> Rect2:
	var spot: Vector3 = _ways[id].to
	return _project(_box_of(spot, _ways[id].size_to))


# --- Camera -------------------------------------------------------------------------------------

## Moves the camera so that the animals fill this rectangle of the canvas.
func frame(room: Rect2) -> void:
	var view := get_viewport().get_visible_rect().size
	if room.size.x < 10.0 or room.size.y < 10.0 or view.y < 10.0:
		return
	camera.basis = Basis.from_euler(Vector3(PITCH, 0, 0))
	var points := PackedVector3Array()
	for i in SPOTS.size():
		points.append_array(_box_of(SPOTS[i], FRONT_SIZE if i == 0 else 1.0))
	var middle := Vector3(0, 1.1, -0.5)
	var distance := 10.0
	camera.position = middle + camera.basis.z * distance
	for step in 8:
		var now := _project(points)
		var size := maxf(now.size.x / room.size.x, now.size.y / room.size.y)
		var per_metre := view.y / (2.0 * tan(deg_to_rad(FOV) * 0.5) * distance)
		# Room to spare is left on the side of the village.
		var off := Vector2(now.end.x - lerpf(room.get_center().x + now.size.x * 0.5, room.end.x, 0.85), now.get_center().y - room.get_center().y) / per_metre
		camera.position += camera.basis.x * off.x - camera.basis.y * off.y
		camera.position += camera.basis.z * distance * (size - 1.0)
		distance *= size


func _box_of(spot: Vector3, size: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for x: float in [-HALF - WAVE, HALF]:
		for y: float in [0.0, TALL]:
			for z: float in [-0.3, 0.3]:
				out.append(spot + Vector3(x, y, z) * size)
	return out


## Rectangle on the canvas around points in the space of this scene.
func _project(points: PackedVector3Array) -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var eye := camera.transform.affine_inverse()
	var focal := view.y * 0.5 / tan(deg_to_rad(FOV) * 0.5)
	var out := Rect2()
	for i in points.size():
		var at := eye * points[i]
		var on := view * 0.5 + Vector2(at.x, -at.y) * focal / maxf(-at.z, 0.01)
		out = Rect2(on, Vector2.ZERO) if i == 0 else out.expand(on)
	return out


# --- Light --------------------------------------------------------------------------------------

func _build_sky() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-36, -42, 0)
	sun.light_color = Color(1.0, 0.92, 0.82)
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	add_child(sun)
	var paint := ShaderMaterial.new()
	paint.shader = Look.SkyShader
	var style := {
		"top_color": Color(0.05, 0.50, 0.97),
		"horizon_color": Color(0.97, 0.84, 0.78),
		"bottom_color": Color(0.99, 0.82, 0.71),
		"glow_color": Color(1.0, 0.86, 0.70),
		"glow_amount": 0.24,
		"cloud_light": Color(1.0, 0.99, 0.96),
		"cloud_shade": Color(0.95, 0.85, 0.88),
		"cloud_amount": 0.34,
		"cloud_height": 0.19,
		"sea_amount": 0.35,
		"sun_disc": 0.0,
		"clouds": Look.CLOUDS,
		"sea": Look.CLOUD_SEA,
		"sun_direction": Vector3(-0.35, -0.04, -0.94).normalized(),
	}
	for key: String in style:
		paint.set_shader_parameter(key, style[key])
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = Sky.new()
	_environment.sky.sky_material = paint
	_environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.88, 0.89, 0.96)
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.fog_enabled = true
	_environment.fog_light_color = HAZE
	_environment.fog_density = 0.0016
	_environment.fog_sky_affect = 0.0
	_environment.fog_height = -8.5
	_environment.fog_height_density = 0.08
	_paint = ShaderMaterial.new()
	for key: String in Look.PLACES.hub.world:
		_paint.set_shader_parameter(key, Look.PLACES.hub.world[key])
	# Balanced warm late-afternoon tones so grass stays calm and pale surfaces keep shading.
	_paint.set_shader_parameter("dark_tint", Color(0.95, 0.92, 0.94))
	_paint.set_shader_parameter("light_tint", Color(1.0, 0.97, 0.89))
	_paint.set_shader_parameter("under_tint", Color(0.84, 0.77, 0.86))
	_paint.set_shader_parameter("rim_color", Color(1.0, 0.88, 0.74))
	_paint.set_shader_parameter("detail", Look.DETAILS.hub)
	_paint.set_shader_parameter("ground_amount", 0.16)
	_paint.set_shader_parameter("wall_amount", 0.20)
	_paint.set_shader_parameter("broad", 0.16)
	_paint.set_shader_parameter("pale_soft", 0.45)


func _on_settings() -> void:
	var low := int(Game.setting("quality")) == 0
	_paint.shader = Parts.PLAIN_SHADER if low else Parts.WORLD_SHADER
	_paint.set_shader_parameter("wind_amount", 0.0 if Motion.reduced() else 1.0)
	_hold_petals.call_deferred()  # after look.gd, which shows them again
	sun.light_energy = 0.54 * (1.55 if low else 1.0)
	sun.shadow_enabled = bool(Game.setting("shadows"))
	_environment.ambient_light_energy = 0.40 * (1.15 if low else 1.0)


# --- Scenery ------------------------------------------------------------------------------------

func _build_land() -> void:
	if _land_cache.is_empty():
		_cache_land_meshes()

	var scenery := _mesh_node("Scenery", _land_cache["scenery"], _paint)
	add_child(scenery)
	var shade := _mesh_node("Shadows", _land_cache["shadows"], null)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shade)

	var basin := Decor.fountain_stone()
	if basin:
		var water := Decor.fountain_water()
		water.position = FOUNTAIN_FOOT
		water.scale = Vector3.ONE * FOUNTAIN_SCALE
		add_child(water)
		_fountain_material = water.material_override as ShaderMaterial

	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.position = MILL + Basis(Vector3.UP, MILL_YAW) * Vector3(0, 5.4, 1.62) * MILL_SIZE
	_sails.rotation.y = MILL_YAW
	add_child(_sails)
	var turning := _mesh_node("Look", Parts.model("hub_sails"), _paint)
	turning.scale = Vector3.ONE * MILL_SIZE * 1.12
	_sails.add_child(turning)

	var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.vertex_color_use_as_albedo = true
	wet.vertex_color_is_srgb = true
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_mesh_node("Water", _land_cache["water"], wet))
	_streaks = _mesh_node("Streaks", _land_cache["streaks"], wet)
	_streaks.sorting_offset = 1.0
	add_child(_streaks)

	var cloud_mat := _distance_material(Color(1.0, 0.99, 0.97), Color(0.95, 0.84, 0.88), -14.0, -2.0)
	_clouds = _mesh_node("Clouds", _land_cache["clouds"], cloud_mat)
	add_child(_clouds)

	_build_balloons()
	_build_seeds()


func _cache_land_meshes() -> void:
	_grass_noise = FastNoiseLite.new()
	_grass_noise.seed = 7
	_grass_noise.frequency = 0.25
	var looks: Array[Array] = []
	var casts: Array[Array] = []

	# Front meadow, stepped animal terrace, fountain terrace, waterfall source terrace, village terraces and right bridge bank.
	_land(looks, Vector3(-0.05, 0.0, -0.85), 2.95, 2.90, 1.9, 22, 0.0, true)
	_land(looks, Vector3(0.25, 1.0, -3.65), 3.45, 2.45, 1.25, 20)
	_land(looks, Vector3(-2.15, 0.85, -5.8), 2.15, 2.65, 1.6, 20)
	_land(looks, Vector3(-4.25, 3.05, -11.4), 2.10, 2.20, 2.2, 16)
	_land(looks, Vector3(0.8, 1.75, -10.3), 4.8, 3.8, 1.5, 20)
	_land(looks, Vector3(2.3, 2.35, -15.6), 4.2, 2.4, 1.4, 18)
	_land(looks, Vector3(5.45, 0.15, -3.2), 2.15, 2.25, 1.6, 18)
	_far_islands(looks)

	# Stepped stairs between terraces.
	looks.append([Props.stone_stairs(4, 0.88, 0.85, 1.15), &"", Parts.at(Vector3(-1.95, 0.0, -1.95), Vector3.ONE, Vector3(0, -0.18, 0))])
	looks.append([Props.stone_stairs(4, 0.92, 0.75, 1.10), &"", Parts.at(Vector3(-0.35, 1.0, -5.85), Vector3.ONE, Vector3(0, -0.05, 0))])
	looks.append([Props.stone_stairs(3, 0.90, 0.60, 0.95), &"", Parts.at(Vector3(1.75, 1.75, -12.9), Vector3.ONE, Vector3(0, -0.10, 0))])

	# Windmill and thatched cottages.
	_model(looks, "hub_mill", MILL, MILL_SIZE, MILL_YAW)
	var cottage := Props.thatched_cottage()
	for home: Array in [
		[Vector3(-1.95, 1.75, -9.85), 0.46, 0.35],
		[Vector3(0.15, 2.35, -14.2), 0.46, 0.22],
		[Vector3(4.55, 2.35, -14.3), 0.46, -0.25],
		[Vector3(5.45, 0.15, -4.35), 0.48, -0.58],
	]:
		looks.append([cottage, &"", Parts.at(home[0], Vector3.ONE * float(home[1]), Vector3(0, float(home[2]), 0))])

	# Fountain basin on the middle-left terrace.
	var basin := Decor.fountain_stone()
	if basin:
		looks.append([basin, &"", Parts.at(FOUNTAIN_FOOT, Vector3.ONE * FOUNTAIN_SCALE)])

	_path(looks)
	Props.add_bridge(looks, Vector3(2.05, 0.0, -1.55), Vector3(3.95, 0.15, -2.05), 0.44, 0.88)

	# Wooden fences along the fountain terrace and right cottage bank.
	var fence := Props.fence_section(3, 1.5)
	for f: Array in [
		[Vector3(-3.15, 0.85, -6.1), 0.55],
		[Vector3(-3.75, 0.85, -5.0), 1.35],
		[Vector3(4.75, 0.15, -1.6), 0.40],
	]:
		looks.append([fence, &"", Parts.at(f[0], Vector3.ONE * 0.85, Vector3(0, float(f[1]), 0))])

	# Full rows of pastel bunting hanging well above the ground.
	Props.add_bunting(looks, Vector3(-2.75, 0.68, -0.35), Vector3(-1.85, 0.68, 1.15), 0.16, 0.24, 0.70)
	Props.add_bunting(looks, Vector3(-3.30, 2.45, -8.85), Vector3(-1.40, 2.45, -8.50), 0.26, 0.26, 0.75)
	Props.add_bunting(looks, Vector3(3.40, 3.05, -10.2), Vector3(5.30, 3.05, -11.4), 0.28, 0.26, 0.78)
	Props.add_bunting(looks, Vector3(4.25, 0.98, -2.40), Vector3(6.15, 0.98, -3.50), 0.24, 0.26, 0.84)

	# Trees framing the terraces, waterfall and windmill (keeping the waterfall gap clear).
	for spot: Array in [
		["tree_round", Vector3(-5.15, 3.05, -11.5), 0.46],
		["tree_round", Vector3(-2.75, 1.75, -9.60), 0.40],
		["tree_fruit", Vector3(-3.85, 1.75, -10.8), 0.40],
		["tree_round", Vector3(-1.25, 1.75, -11.6), 0.42],
		["tree_pine", Vector3(1.10, 2.35, -15.9), 0.42],
		["tree_pine", Vector3(3.70, 2.35, -16.0), 0.42],
		["tree_round", Vector3(5.75, 2.35, -14.8), 0.44],
		["tree_round", Vector3(6.55, 0.15, -3.5), 0.46],
		["tree_pine", Vector3(6.45, 0.15, -5.0), 0.34],
	]:
		_model(looks, spot[0], spot[1], spot[2], (spot[1] as Vector3).x * 1.9)

	# The large shade tree on the right terrace.
	_model(looks, "tree_round", Vector3(4.5, 1.75, -9.0), 0.76, 0.6)
	casts.append([Props.painted(Parts.ball(1.20, 8), Color.WHITE), &"", Parts.at(Vector3(4.5, 3.95, -9.0))])
	casts.append([Props.painted(Parts.cylinder(0.24, 0.38, 2.3, 6), Color.WHITE), &"", Parts.at(Vector3(4.5, 2.65, -9.0))])

	# Round bushes tucked along edges, stairs, bridge and cottages.
	var bush_spots: Array[Array] = [
		[Vector3(-2.35, 0.0, 0.35), 0.52],
		[Vector3(-2.25, 0.0, -1.15), 0.44],
		[Vector3(2.15, 0.0, 0.55), 0.44],
		[Vector3(2.35, 0.0, -0.55), 0.40],
		[Vector3(-1.55, 0.0, 1.45), 0.42],
		[Vector3(1.65, 0.0, 1.35), 0.42],
		[Vector3(2.25, 1.0, -2.55), 0.52],
		[Vector3(-2.25, 1.0, -3.05), 0.48],
		[Vector3(-3.30, 0.85, -4.65), 0.50],
		[Vector3(-1.35, 0.85, -6.55), 0.46],
		[Vector3(-3.35, 3.05, -10.5), 0.48],
		[Vector3(1.25, 1.75, -10.4), 0.48],
		[Vector3(3.35, 1.75, -11.5), 0.52],
		[Vector3(4.65, 0.15, -3.35), 0.46],
		[Vector3(6.25, 0.15, -2.45), 0.52],
		[Vector3(1.15, 2.35, -14.1), 0.46],
	]
	for i in bush_spots.size():
		var entry: Array = bush_spots[i]
		looks.append([Props.bush(i % 3), &"", Parts.at(entry[0], Vector3.ONE * float(entry[1]), Vector3(0, float(i) * 1.4, 0))])

	# Colourful flower patches and grass tufts around the pedestal, path and terraces.
	var flower_spots: Array[Array] = [
		[Vector3(-1.35, 0.0, 1.35), 0.92],
		[Vector3(-0.75, 0.0, 1.45), 0.85],
		[Vector3(0.85, 0.0, 1.45), 0.88],
		[Vector3(1.45, 0.0, 1.15), 0.95],
		[Vector3(-2.05, 0.0, 0.70), 0.86],
		[Vector3(1.95, 0.0, 0.70), 0.82],
		[Vector3(-2.05, 0.0, -0.55), 0.82],
		[Vector3(1.85, 0.0, -1.15), 0.80],
		[Vector3(-0.15, 0.0, -0.15), 0.76],
		[Vector3(0.80, 0.0, -0.15), 0.76],
		[Vector3(-1.45, 0.85, -4.45), 0.85],
		[Vector3(-2.85, 0.85, -4.85), 0.88],
		[Vector3(-0.85, 1.0, -2.95), 0.82],
		[Vector3(0.85, 1.0, -2.95), 0.82],
		[Vector3(4.55, 0.15, -2.65), 0.86],
		[Vector3(5.25, 0.15, -1.75), 0.82],
		[Vector3(0.45, 1.75, -10.3), 0.86],
		[Vector3(2.45, 1.75, -10.6), 0.86],
	]
	for i in flower_spots.size():
		var entry: Array = flower_spots[i]
		looks.append([Props.flower_patch(i % 3), &"", Parts.at(entry[0], Vector3.ONE * float(entry[1]), Vector3(0, float(i) * 2.1, 0))])

	for spot: Array in [
		["rock_a", Vector3(2.35, 0.0, 0.80), 0.28],
		["rock_b", Vector3(-1.85, 0.0, -1.35), 0.28],
		["rock_a", Vector3(-3.35, 0.85, -5.6), 0.28],
		["grass_tuft", Vector3(-0.95, 0.0, 1.20), 0.50],
		["grass_tuft", Vector3(1.10, 0.0, 1.25), 0.50],
	]:
		_model(looks, spot[0], spot[1], spot[2], (spot[1] as Vector3).z * 1.7)

	# Carved two-stepped grey-beige pedestal with raised golden star under the chosen animal, and soft ground shade under the others.
	looks.append([Props.pedestal(), &"", Parts.at(Vector3(SPOTS[0].x, 0.0, SPOTS[0].z))])
	for i in range(1, SPOTS.size()):
		var shade_col := Color(0.46, 0.30, 0.18) if i == 7 else GRASS[2].darkened(0.22)
		looks.append([_disc(0.30, shade_col),
			&"", Parts.at(SPOTS[i] + Vector3.UP * 0.012, Vector3(1.0, 1.0, 0.78))])

	_land_cache["scenery"] = Props.merge(looks)
	_land_cache["shadows"] = Props.merge(casts)
	var water_meshes: Array[ArrayMesh] = _build_water_meshes()
	_land_cache["water"] = water_meshes[0]
	_land_cache["streaks"] = water_meshes[1]
	_land_cache["clouds"] = _build_clouds_mesh()


func _mesh_node(node_name: String, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _model(looks: Array[Array], model_name: String, foot: Vector3, size: float, yaw := 0.0) -> void:
	var mesh := Parts.model(model_name)
	if mesh:
		looks.append([mesh, &"", Parts.at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))])


static func _disc(radius: float, color: Color) -> Array:
	var points := PackedVector3Array()
	for i in 14:
		points.append(Vector3(sin(TAU * i / 14), 0, cos(TAU * i / 14)) * radius)
	return Props.top(points, color)


## A floating piece of land: smooth warm grass on top, warm earthy rock below.
func _land(looks: Array[Array], top: Vector3, rx: float, rz: float, deep: float, sides: int, pale := 0.0, hang_vine := false) -> void:
	var faces := HubParts.Faces.new()
	var rings: Array[PackedVector3Array] = []
	var shape: Array[Vector3] = [
		Vector3(0.55, 0.0, 0.10),
		Vector3(1.0, 0.0, 0.05),
		Vector3(1.015, -0.16 * sqrt(deep), 0.05),
		Vector3(0.95, -0.20 * sqrt(deep), 0.05),
		Vector3(0.90, -0.75 * deep, 0.10),
		Vector3(0.62, -1.7 * deep, 0.16),
		Vector3(0.16, -2.9 * deep, 0.3),
	]
	var wave := PackedFloat32Array()
	for i in sides:
		wave.append(_rng.randf_range(-1.0, 1.0))
	for k in shape.size():
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * (i + (0.5 if k in [0, 5] else 0.0)) / sides
			var own := wave[i] if k in [1, 2, 3] else _rng.randf_range(-1.0, 1.0)
			var reach := shape[k].x * (1.0 + own * shape[k].z)
			var down := shape[k].y * (1.0 + (_rng.randf_range(-0.25, 0.25) if k in [2, 4, 5] else 0.0))
			ring.append(top + Vector3(sin(angle) * rx * reach, down, cos(angle) * rz * reach))
		rings.append(ring)
	var tint := func(color: Color) -> Color: return color.lerp(HAZE, pale)
	var c_top := _grass_at(top, 0.0, pale)
	var c_mid := PackedColorArray()
	var c_rim := PackedColorArray()
	for i in sides:
		c_mid.append(_grass_at(rings[0][i], 0.55, pale))
		c_rim.append(_grass_at(rings[1][i], 1.0, pale))
	for i in sides:
		var next := (i + 1) % sides
		faces.add(PackedVector3Array([top, rings[0][i], rings[0][next]]), Vector3.UP, GRASS[0],
			PackedColorArray([c_top, c_mid[i], c_mid[next]]))
		faces.add(PackedVector3Array([rings[0][i], rings[1][i], rings[1][next]]), Vector3.UP, GRASS[0],
			PackedColorArray([c_mid[i], c_rim[i], c_rim[next]]))
		faces.add(PackedVector3Array([rings[0][i], rings[1][next], rings[0][next]]), Vector3.UP, GRASS[0],
			PackedColorArray([c_mid[i], c_rim[next], c_mid[next]]))
		for k in range(1, rings.size() - 1):
			if k == 2:
				continue
			var color: Color = LIP if k == 1 else ROCK[_rng.randi() % ROCK.size()].darkened(0.05 * (k - 3))
			if k >= 5 and pale == 0.0:
				color = color.lerp(ROCK_TIP, 0.55)
			_facet(faces, top, [rings[k][i], rings[k + 1][i], rings[k][next]], tint.call(color))
			_facet(faces, top, [rings[k][next], rings[k + 1][i], rings[k + 1][next]], tint.call(color.lightened(0.04) if k == 1 else color.darkened(0.04)))
	looks.append([Props.shape(faces.verts, faces.normals, _plain(faces.colors), faces.indices), &"", Transform3D.IDENTITY])
	if hang_vine:
		var best := 0
		var best_dist := INF
		var wanted := Vector3(-1.35, 0.0, 1.75)
		for i in sides:
			var d := rings[1][i].distance_squared_to(wanted)
			if d < best_dist:
				best_dist = d
				best = i
		var p_top := rings[1][best]
		var p_bot := rings[4][best].lerp(rings[4][(best + 1) % sides], 0.35)
		var out := Vector2(p_top.x - top.x, p_top.z - top.z).normalized()
		var dr := Vector2(p_bot.x - p_top.x, p_bot.z - p_top.z).dot(out)
		var dy := p_top.y - p_bot.y
		var cliff_pitch := atan2(-dr, dy)
		var vine_pitch := atan2(0.23, 0.86)
		var yaw := atan2(out.x, out.y)
		var xform := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(cliff_pitch - vine_pitch, -0.45, 0.45)),
			p_top + Vector3(out.x, 0.0, out.y) * 0.04 + Vector3.DOWN * 0.02)
		looks.append([Props.vine_cluster(), &"", xform])


func _grass_at(point: Vector3, reach: float, pale: float) -> Color:
	var patch := _grass_noise.get_noise_2d(point.x, point.z)
	var col := GRASS[0].lerp(GRASS[1], smoothstep(0.05, 0.35, -patch))
	col = col.lerp(GRASS[2], smoothstep(0.05, 0.35, patch) * 0.75 + smoothstep(0.75, 1.0, reach) * 0.45)
	return col.lerp(HAZE, pale)


## Triangle with its own normal, seen from outside of `top`'s axis.
func _facet(faces: HubParts.Faces, top: Vector3, points: Array, color: Color) -> void:
	var normal := ((points[1] - points[0]) as Vector3).cross(points[2] - points[0]).normalized()
	var out: Vector3 = (points[0] + points[1] + points[2]) / 3.0 - top
	out.y = 0.0
	if normal.dot(out) < 0.0:
		normal = -normal
	faces.add(PackedVector3Array(points), normal, color)


## The vertex alpha that keeps the plain colour, see shaders/world_grass.gdshader.
static func _plain(colors: PackedColorArray) -> PackedColorArray:
	for i in colors.size():
		colors[i].a = Parts.MODEL_ALPHA
	return colors


func _box(looks: Array[Array], size: Vector3, color: Color, at: Transform3D) -> void:
	color.a = Parts.MODEL_ALPHA
	looks.append([Props.painted(Parts.box(size), color), &"", at])


## Small floating islands gently blending into the horizon haze.
func _far_islands(looks: Array[Array]) -> void:
	var cottage := Props.thatched_cottage()
	for one: Array in [
		[Vector3(-12.5, 1.8, -28), 1.9, 0.45, "tree_round", 0.45],
		[Vector3(-16.5, -1.2, -21), 2.3, 0.35, "cottage", 0.42],
		[Vector3(-7.2, 3.2, -44), 1.8, 0.58, "tree_pine", 0.44],
		[Vector3(12.5, 2.2, -36), 2.0, 0.50, "tree_round", 0.45],
	]:
		_land(looks, one[0], one[1], float(one[1]) * 0.8, float(one[1]) * 0.62, 12, float(one[2]))
		var kind: String = one[3]
		var mesh: Variant = cottage if kind == "cottage" else Parts.model(kind)
		if mesh:
			looks.append([Props.hazy(mesh, HAZE, float(one[2])), &"", Parts.at(one[0], Vector3.ONE * float(one[4]), Vector3(0, 0.5, 0))])
			if kind == "cottage":
				var tree_mesh := Parts.model("tree_round")
				if tree_mesh:
					looks.append([Props.hazy(tree_mesh, HAZE, float(one[2])), &"", Parts.at((one[0] as Vector3) + Vector3(-1.3, 0, -0.4), Vector3.ONE * 0.42)])


## Flat stepping slabs from the pedestal to the stairs, fountain, bridge and cottages.
func _path(looks: Array[Array]) -> void:
	var legs: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-0.95, 0.0, 0.95), Vector3(-1.55, 0.0, 0.15), Vector3(-1.85, 0.0, -0.85), Vector3(-1.95, 0.0, -1.80)]),
		PackedVector3Array([Vector3(-2.15, 0.85, -3.35), Vector3(-2.10, 0.85, -4.45)]),
		PackedVector3Array([Vector3(-1.95, 0.85, -6.00), Vector3(-1.25, 0.85, -6.00)]),
		PackedVector3Array([Vector3(1.10, 0.0, -0.65), Vector3(1.65, 0.0, -1.15), Vector3(2.05, 0.0, -1.55)]),
		PackedVector3Array([Vector3(4.00, 0.15, -2.10), Vector3(4.90, 0.15, -3.10)]),
		PackedVector3Array([Vector3(0.0, 1.75, -7.25), Vector3(0.65, 1.75, -9.20), Vector3(1.35, 1.75, -11.40), Vector3(1.75, 1.75, -12.75)]),
	]
	var number := 0
	for leg in legs:
		for i in leg.size() - 1:
			var ahead := leg[i + 1] - leg[i]
			var count := maxi(roundi(ahead.length() / 0.42), 1)
			var side := ahead.normalized().cross(Vector3.UP) * 0.34
			for k in count:
				var from := leg[i] + ahead * (float(k) / float(count)) + Vector3.UP * 0.02
				var to := leg[i] + ahead * ((float(k) + 0.90) / float(count)) + Vector3.UP * 0.02
				var color := Color(SLAB[number % 3], Parts.MODEL_ALPHA)
				number += 1
				looks.append([Props.top(PackedVector3Array([from + side, to + side, to - side, from - side]), color), &"", Transform3D.IDENTITY])


## Two waterfalls, a tall one left of the fountain and one off the bridge stream. All their edges
## are soft: the sides and the foot of a sheet of water thin out into the air.
func _build_water_meshes() -> Array[ArrayMesh]:
	var sheet := HubParts.Faces.new()
	var lines := HubParts.Faces.new()

	var main := Transform3D(Basis(Vector3.UP, -0.18), Vector3(-4.15, 3.05, -9.35))
	_fall(sheet, lines, main, 1.7, 4.8, 9)
	# The water on its terrace.
	_soft_strip(sheet, main * Vector3(0, 0.05, -1.8), main * Vector3(0, 0.05, 0.1), main.basis.x * 0.9, WATER.lightened(0.16))

	var stream := Basis(Vector3.UP, -0.22)
	var middle := Vector3(3.10, -0.01, -2.00)
	_soft_strip(sheet, middle + stream * Vector3(0, 0, -1.9), middle + stream * Vector3(0, 0, 1.9), stream.x * 0.68, WATER)
	_fall(sheet, lines, Transform3D(stream, Vector3(3.45, -0.02, -0.32)), 1.05, 3.0, 5)

	var out: Array[ArrayMesh] = [_water_mesh(sheet), _water_mesh(lines)]
	return out


func _water_mesh(faces: HubParts.Faces) -> ArrayMesh:
	return Props.mesh_of(Props.faces_shape(faces))


## A flat band of water lying from `from` to `to`, `side` to each hand of its middle.
func _soft_strip(faces: HubParts.Faces, from: Vector3, to: Vector3, side: Vector3, color: Color) -> void:
	var clear := Color(color, 0.0)
	for hand: float in [-1.0, 1.0]:
		faces.add(PackedVector3Array([from, to, to + side * hand * 0.6, from + side * hand * 0.6]), Vector3.UP, color)
		faces.add(PackedVector3Array([from + side * hand * 0.6, to + side * hand * 0.6, to + side * hand, from + side * hand]),
			Vector3.UP, color, PackedColorArray([color, color, clear, clear]))


func _fall(sheet: HubParts.Faces, lines: HubParts.Faces, at: Transform3D, width: float, drop: float, streaks: int) -> void:
	const ACROSS := 8
	const DOWN := 14
	var mist := Color(0.93, 0.96, 1.0)
	var spot := func(u: float, v: float) -> Vector3:
		var wide := width * (0.92 + 0.30 * v)
		return at * Vector3((u - 0.5) * wide + 0.05 * sin(v * 11.0 + u * 3.0), -drop * v, 0.16 * sin(PI * u) + 0.10 * v)
	var tone := func(u: float, v: float) -> Color:
		var color := WATER.lerp(Color(0.72, 0.93, 1.0), 0.5 + 0.5 * sin(u * 14.0 + v * 2.2))
		color = color.lerp(mist, maxf(1.0 - v * 9.0, smoothstep(0.35, 0.85, v)))
		color.a = smoothstep(0.0, 0.3, minf(u, 1.0 - u)) * (1.0 - smoothstep(0.55, 1.0, v))
		return color
	for k in DOWN:
		for i in ACROSS:
			var u := Vector2(float(i), float(i + 1)) / ACROSS
			var v := Vector2(float(k), float(k + 1)) / DOWN
			sheet.add(PackedVector3Array([spot.call(u.x, v.x), spot.call(u.y, v.x), spot.call(u.y, v.y), spot.call(u.x, v.y)]),
				at.basis.z, Color.WHITE, PackedColorArray([tone.call(u.x, v.x), tone.call(u.y, v.x), tone.call(u.y, v.y), tone.call(u.x, v.y)]))
	# Foam on the lip and mist where the water is lost.
	for i in 5:
		var x := (float(i) / 4.0 - 0.5) * width * 0.75
		_puff(sheet, at * Vector3(x, -0.03, 0.24), at.basis, Vector2(0.26, 0.13), Color(1, 1, 1, 0.8))
		_puff(sheet, at * Vector3(x * 1.3, -drop * (0.80 + 0.05 * float(i % 2)), 0.36), at.basis, Vector2(0.55, 0.42), Color(mist, 0.65))
	# Short faint glints, which run down.
	for k in int(drop / FALL_STEP) - 1:
		for i in streaks:
			if (i + k * 3) % 3 == 0:
				continue
			var u := 0.2 + 0.6 * fposmod(float(i) * 0.381 + float(k) * 0.17, 1.0)
			var v := (float(k) + fposmod(float(i) * 0.618, 1.0)) * FALL_STEP / drop
			var glint := Color(1, 1, 1, 0.7 * (1.0 - smoothstep(0.35, 0.75, v)))
			_puff(lines, (spot.call(u, v) as Vector3) + at.basis.z * 0.03, at.basis, Vector2(0.045, 0.30), glint)


## A soft spot facing the front: full in the middle, nothing at its rim.
func _puff(faces: HubParts.Faces, centre: Vector3, basis: Basis, radius: Vector2, color: Color) -> void:
	var clear := Color(color, 0.0)
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		faces.add(PackedVector3Array([centre, centre + basis.x * cos(a) * radius.x + basis.y * sin(a) * radius.y,
			centre + basis.x * cos(b) * radius.x + basis.y * sin(b) * radius.y]), basis.z, color,
			PackedColorArray([color, clear, clear]))


func _build_clouds_mesh() -> ArrayMesh:
	var cloud_a := Props.soft_cloud(0)
	var cloud_b := Props.soft_cloud(1)
	var pieces: Array[Array] = []
	for one: Array in [
		[Vector3(-8.2, -3.1, -9.0), 0.95, 0],
		[Vector3(-11.8, -2.9, -14.5), 1.20, 1],
		[Vector3(-15.5, -2.0, -21.0), 1.45, 0],
		[Vector3(7.2, -3.1, -4.5), 1.15, 1],
		[Vector3(11.0, -2.6, -11.0), 1.45, 0],
		[Vector3(15.0, -1.6, -18.5), 1.80, 1],
		[Vector3(-17.5, 4.8, -35.0), 1.75, 0],
		[Vector3(-5.0, 6.8, -42.0), 1.45, 1],
		[Vector3(11.5, 6.4, -32.0), 1.65, 0],
		[Vector3(5.5, 7.6, -40.0), 1.35, 1],
	]:
		var mesh := cloud_a if int(one[2]) == 0 else cloud_b
		pieces.append([mesh, &"", Parts.at(one[0], Vector3.ONE * float(one[1]), Vector3(0, (one[0] as Vector3).x * 0.08, 0))])
	return Props.merge(pieces)


func _build_balloons() -> void:
	var mat := _distance_material(Color(1.0, 0.98, 0.95), Color(0.88, 0.81, 0.90), -12.0, 4.0)
	for i in BALLOON_SPOTS.size():
		var spot: Array = BALLOON_SPOTS[i]
		var node := _mesh_node("Balloon%d" % i, Props.balloon(int(spot[2])), mat)
		node.position = spot[0]
		node.scale = Vector3.ONE * float(spot[1])
		add_child(node)
		_balloons.append(node)


func _build_seeds() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = Props.dandelion_seed()
	multi.instance_count = SEED_SPOTS.size()
	for i in SEED_SPOTS.size():
		var entry: Array = SEED_SPOTS[i]
		multi.set_instance_transform(i, Parts.at(entry[0], Vector3.ONE * float(entry[1]), Vector3(0.15, float(entry[2]), 0.12)))
	_seeds = MultiMeshInstance3D.new()
	_seeds.name = "DandelionSeeds"
	_seeds.multimesh = multi
	_seeds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_seeds)


func _distance_material(light_tint: Color, shade_tint: Color, haze_low: float, haze_high: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Look.DistanceShader
	mat.set_shader_parameter("light_tint", light_tint)
	mat.set_shader_parameter("shade_tint", shade_tint)
	mat.set_shader_parameter("haze", HAZE)
	# Point toward the upper-front sun direction so clouds and balloons keep round volume.
	var sun_dir := (sun.basis.z + Vector3(0.0, 0.25, 0.10)).normalized() if sun else Vector3(-0.35, 0.72, 0.60).normalized()
	mat.set_shader_parameter("sun_direction", sun_dir)
	mat.set_shader_parameter("haze_own", false)
	mat.set_shader_parameter("haze_low", haze_low)
	mat.set_shader_parameter("haze_high", haze_high)
	return mat


# --- Animals ------------------------------------------------------------------------------------

## Makes the animals that are missing or wear something else, and sends everybody to their place.
func _dress(at_once: bool) -> void:
	var chosen := Game.shown_character_id()
	var worn: Dictionary = Game.worn()
	for id in HOMES:
		var wear: Dictionary = worn if id == chosen else {}
		var alternate: bool = Game.has_coat(id)
		var old: Node3D = animals.get(id)
		if old and old.get_meta(&"wear") == wear and old.get_meta(&"alternate") == alternate:
			continue
		var node := _animal(id, wear, alternate)
		if old:
			node.transform = old.transform
			old.free()
		animals[id] = node
	var spare := HOMES.find(chosen)
	for i in HOMES.size():
		var id := HOMES[i]
		var place := 0 if id == chosen else (spare if i == 0 else i)
		var size := FRONT_SIZE if place == 0 else 1.0
		var way: Dictionary = _ways.get(id, {})
		if at_once or Motion.reduced() or way.is_empty():
			_ways[id] = {"from": SPOTS[place], "to": SPOTS[place], "size_from": size, "size_to": size, "t": 1.0}
		elif way.to != SPOTS[place]:
			var node: Node3D = animals[id]
			_ways[id] = {"from": Vector3(node.position.x, minf(node.position.y, way.to.y), node.position.z), "to": SPOTS[place],
				"size_from": node.scale.x, "size_to": size, "t": 0.0}
	if chosen != _chosen and not at_once:
		animals[chosen].set_mood(&"happy", 1.4)
	_chosen = chosen
	_pose(0.0)


## The player's animal with fewer parts: what never moves on its own is joined to the body and the
## head. Moving wear keeps its own surface, as do the waving arm and lids.
func _animal(id: String, wear: Dictionary, alternate: bool) -> Node3D:
	var node := PlayerModel.build(id, wear, "", false, true, alternate)
	node.set_meta(&"wear", wear)
	var body: MeshInstance3D = node.get_node("Body")
	var head: MeshInstance3D = node.get_node("Head")
	for pair: Array in [[body, ["Tail", "FootL", "FootR", "ArmL"]], [head, ["EarL", "EarR"]]]:
		var trunk: MeshInstance3D = pair[0]
		var pieces: Array[Array] = [[trunk.mesh, &"", Transform3D.IDENTITY]]
		var joined: Array[Node] = []
		for part: String in pair[1]:
			var limb := node.get_node_or_null(part) as MeshInstance3D
			if limb:
				if limb.visible:
					pieces.append([limb.mesh, &"", trunk.transform.affine_inverse() * limb.transform])
				joined.append(limb)
		for worn: Node in trunk.get_children():
			if worn is MeshInstance3D and worn.name not in [&"Lids", &"Blades"] and not worn.has_meta(&"wear_rate"):
				var piece := worn as MeshInstance3D
				pieces.append([piece.mesh, &"", piece.transform])
				joined.append(piece)
		trunk.mesh = Parts.merge(pieces)
		trunk.mesh.surface_set_material(0, PlayerModel._shared_material())
		for limb in joined:
			limb.free()
	var arm := node.get_node_or_null("ArmR") as Node3D
	if arm:
		node.set_meta(&"shoulder", arm.position)
	add_child(node)
	return node


func _process(delta: float) -> void:
	var time := Time.get_ticks_msec() * 0.001  # goes on when another level is chosen
	var calm := Motion.reduced()
	var pace := Motion.turn()
	_sails.rotation.z = -time * 0.6 * pace
	_streaks.position.y = 0.0 if calm else -fposmod(time * 1.5, FALL_STEP)
	if _clouds:
		_clouds.position.x = 0.0 if calm else 0.9 * sin(time * 0.05 * pace)
	if _fountain_material and not calm:
		_fountain_phase = Decor.advance_fountain(_fountain_material, _fountain_phase, delta, 1.0)
	for i in _balloons.size():
		var spot: Array = BALLOON_SPOTS[i]
		var base: Vector3 = spot[0]
		if calm:
			_balloons[i].position = base
			_balloons[i].rotation = Vector3.ZERO
		else:
			_balloons[i].position = base + Vector3(0.55 * sin(time * 0.14 + float(i) * 1.7), 0.35 * sin(time * 0.28 + float(i) * 2.3), 0.0)
			_balloons[i].rotation = Vector3(0.0, 0.12 * sin(time * 0.20 + float(i)), 0.04 * sin(time * 0.35 + float(i)))
	if _seeds and _seeds.multimesh:
		var multi := _seeds.multimesh
		for i in SEED_SPOTS.size():
			var entry: Array = SEED_SPOTS[i]
			var base: Vector3 = entry[0]
			var scale_s: float = float(entry[1])
			var phase: float = float(entry[2])
			if calm:
				multi.set_instance_transform(i, Parts.at(base, Vector3.ONE * scale_s, Vector3(0.15, phase, 0.12)))
			else:
				var drift := fposmod(time * 0.28 + phase, 6.0) - 3.0
				var pos := base + Vector3(drift * 0.85, 0.32 * sin(time * 0.7 + phase) + drift * 0.14, 0.25 * cos(time * 0.4 + phase))
				var rot := Vector3(0.18 * sin(time * 0.9 + phase), phase + time * 0.25, 0.22 * cos(time * 0.8 + phase))
				multi.set_instance_transform(i, Parts.at(pos, Vector3.ONE * scale_s, rot))
	_pose(delta)


## Everybody breathes, looks around and waves in turn; the chosen one waves most of the time.
func _pose(delta: float) -> void:
	var time := Time.get_ticks_msec() * 0.001
	var calm := Motion.reduced()
	for i in HOMES.size():
		var id := HOMES[i]
		var node: Node3D = animals[id]
		var way: Dictionary = _ways[id]
		way.t = minf(way.t + delta / HOP_SECONDS, 1.0)
		var t: float = way.t
		var size := lerpf(way.size_from, way.size_to, t)
		var hop := sin(PI * t)
		var breath := 0.0 if calm else sin(time * 2.4 + i * 1.3) * 0.012
		var glad := 0.0
		if id == _chosen and t >= 1.0 and not calm:
			# A little jump now and then.
			glad = maxf(sin(fposmod(time, 4.2) * TAU / 0.9), 0.0) if fposmod(time, 4.2) < 0.45 else 0.0
		node.position = way.from.lerp(way.to, smoothstep(0.0, 1.0, t)) + Vector3.UP * (hop * 0.55 + glad * 0.10)
		var out := 1.0 - breath * 0.5
		node.basis = Basis(Vector3.UP, PI - 0.09 * node.position.x - (0.12 if node.position.y > 0.5 else 0.0)) \
				* Basis.from_scale(Vector3(out, 1.0 + breath, out) * size)
		var head: Node3D = node.get_node("Head")
		var sway := 0.35 if calm else 1.0
		head.rotation = Vector3(0.03 * sin(time * 1.1 + i), 0.16 * sin(time * 0.7 + i * 1.9), 0.07 * sin(time * 0.9 + i * 2.6)) * sway
		var arm := node.get_node_or_null("ArmR") as Node3D
		if arm:
			var turn := fposmod(time * 0.16 + i * 0.29, 1.0)
			var wave := 1.0 if id == _chosen else smoothstep(0.0, 0.05, turn) * (1.0 - smoothstep(0.62, 0.68, turn))
			# Stretched out to the side: straight up it would vanish behind the big head.
			var angle := lerpf(0.12, 1.95 + (0.0 if calm else 0.30 * sin(time * 8.0 + i)), wave)
			arm.position = node.get_meta(&"shoulder") + Vector3(0.05, 0.02, -0.10) * wave
			arm.basis = Basis(Vector3.BACK, angle) * Basis.from_scale(Vector3(1.0, lerpf(1.0, 1.45, wave), 1.0))
