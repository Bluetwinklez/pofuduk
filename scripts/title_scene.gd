extends Node3D
## The picture behind the title: a small floating village and the animals waving, the chosen
## one in front. Made by main.gd for the title only and freed as soon as play starts; the HUD hides
## it while the hat shop shows the real player (set_shown). It stands far away from the level, which
## is not drawn meanwhile, and has its own sun, sky and camera, so it looks the same in every place.
##
## The scenery is one mesh made from the models of the village and a few flat-shaded islands. Each
## animal is the player's own model with the parts that stay still joined together.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const Look := preload("res://scripts/look.gd")
const Motion := preload("res://scripts/motion.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")

## Where it stands: out of sight of every level.
const FAR_AWAY := Vector3(0, 0, 4000)
const FOV := 30.0
const PITCH := deg_to_rad(-7.0)
## The place in front, then the others. An animal is at home in one of them, see HOMES.
const SPOTS: Array[Vector3] = [Vector3(0.05, 0.12, 1.0), Vector3(-1.38, 0, 0.1), Vector3(1.42, 0, 0.1),
	Vector3(-1.45, 1.0, -1.9), Vector3(0.0, 1.0, -2.1), Vector3(1.5, 1.0, -1.9),
	Vector3(-0.65, 0, -0.98), Vector3(0.68, 0, -1.01)]
const HOMES: Array[String] = ["rabbit", "cat", "penguin", "frog", "chick", "fox", "raccoon", "crocodile"]
## The chosen animal is this much bigger than the others.
const FRONT_SIZE := 1.14
## Room an animal takes, for the framing and for the tests: half its width and its height.
const HALF := 0.47
const TALL := 1.36
## and the waving arm, which reaches out to the left of the picture.
const WAVE := 0.26
const HOP_SECONDS := 0.5
const GRASS: Array[Color] = [Color(0.50, 0.76, 0.27), Color(0.55, 0.80, 0.30), Color(0.46, 0.72, 0.26)]
const LIP := Color(0.36, 0.62, 0.22)
const ROCK: Array[Color] = [Color(0.62, 0.43, 0.33), Color(0.56, 0.38, 0.31), Color(0.68, 0.49, 0.37), Color(0.52, 0.36, 0.32)]
const SLAB: Array[Color] = [Color(0.88, 0.62, 0.48), Color(0.92, 0.68, 0.53), Color(0.84, 0.57, 0.45)]
const WOOD := Color(0.62, 0.40, 0.25)
const WOOD_LIGHT := Color(0.74, 0.50, 0.31)
const HAZE := Color(0.66, 0.78, 0.98)
const DEEP := Color(0.52, 0.72, 1.0)
const WATER := Color(0.45, 0.76, 0.98)
const MILL := Vector3(1.0, 2.35, -16.5)
const MILL_SIZE := 0.40
const FOUNTAIN_FOOT := Vector3(-2.9, 0.45, -7.1)
const FOUNTAIN_SCALE := 0.34
## Streaks of the waterfall repeat after this many metres.
const FALL_STEP := 0.9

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
var _fountain_material: ShaderMaterial
var _fountain_phase := 0.0
## Animal id -> {"from", "to": Vector3, "size_from", "size_to", "t"} of its way to its place.
var _ways := {}
var _chosen := ""
var _rng := RandomNumberGenerator.new()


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
	Game.character_changed.connect(func(_id: String) -> void: _dress(false))
	Game.hat_changed.connect(func(_id: String) -> void: _dress(false))
	Game.settings_changed.connect(_on_settings)
	_on_settings()
	set_shown(true)


func _exit_tree() -> void:
	if visible:
		set_shown(false)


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
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var paint := ShaderMaterial.new()
	paint.shader = Look.SkyShader
	var style := {"top_color": Color(0.36, 0.63, 0.99), "horizon_color": Color(0.70, 0.84, 1.0), "bottom_color": Color(0.40, 0.67, 1.0),
		"glow_color": Color(1.0, 0.97, 0.88), "glow_amount": 0.2, "cloud_light": Color(0.96, 0.96, 1.0), "cloud_shade": Color(0.74, 0.80, 0.98),
		"cloud_amount": 0.0, "sea_amount": 0.0, "sun_disc": 0.0, "clouds": Look.CLOUDS, "sea": Look.CLOUD_SEA,
		"sun_direction": Vector3(-0.42, 0.34, -0.84).normalized()}
	for key: String in style:
		paint.set_shader_parameter(key, style[key])
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = Sky.new()
	_environment.sky.sky_material = paint
	_environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.92, 0.92, 1.0)
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.fog_enabled = true
	_environment.fog_light_color = Color(0.50, 0.72, 1.0)
	_environment.fog_density = 0.004
	_environment.fog_sky_affect = 0.0
	_environment.fog_height = -1.2
	_environment.fog_height_density = 0.55
	_paint = ShaderMaterial.new()
	for key: String in Look.PLACES.hub.world:
		_paint.set_shader_parameter(key, Look.PLACES.hub.world[key])
	# Warmer shade than in the village itself: the rock faces look at the camera and lie in it.
	_paint.set_shader_parameter("dark_tint", Color(0.97, 0.93, 0.95))
	_paint.set_shader_parameter("under_tint", Color(0.86, 0.80, 0.88))
	_paint.set_shader_parameter("detail", Look.DETAILS.hub)
	_paint.set_shader_parameter("ground_amount", 0.05)
	_paint.set_shader_parameter("wall_amount", 0.08)
	_paint.set_shader_parameter("broad", 0.12)


func _on_settings() -> void:
	var low := int(Game.setting("quality")) == 0
	_paint.shader = Parts.PLAIN_SHADER if low else Parts.WORLD_SHADER
	_paint.set_shader_parameter("wind_amount", 0.0 if Motion.reduced() else 1.0)
	_hold_petals.call_deferred()  # after look.gd, which shows them again
	sun.light_energy = 0.78 * (1.55 if low else 1.0)
	sun.shadow_enabled = bool(Game.setting("shadows"))
	_environment.ambient_light_energy = 0.50 * (1.15 if low else 1.0)


# --- Scenery ------------------------------------------------------------------------------------

func _build_land() -> void:
	var looks: Array[Array] = []
	var casts: Array[Array] = []
	# Where the animals stand: the meadow in front and the step behind it.
	_land(looks, Vector3(0.5, 0, -0.9), 3.7, 3.1, 1.9, 20)
	_land(looks, Vector3(1.25, 1.0, -4.0), 3.75, 2.75, 1.1, 18)
	# The village behind them, on three terraces.
	_land(looks, Vector3(-1.9, 0.45, -8.2), 4.15, 4.3, 1.8, 20)
	_land(looks, Vector3(0.6, 1.45, -12.2), 4.9, 3.2, 1.2, 18)
	_land(looks, Vector3(1.4, 2.35, -16.2), 3.5, 2.5, 1.2, 16)
	# The islet at the other end of the bridge, and islands far away.
	_land(looks, Vector3(-8.9, 0.35, -8.4), 1.55, 1.3, 1.1, 14)
	_far_islands(looks)

	_mill(looks)
	_house(looks, Vector3(-4.0, 0.45, -9.3), 0.42, 0.55)
	_house(looks, Vector3(-1.2, 1.45, -12.4), 0.42, 0.35)
	_house(looks, Vector3(3.6, 1.45, -12.6), 0.42, -0.3)
	var basin := Decor.fountain_stone()
	if basin:
		looks.append([basin, &"", Parts.at(FOUNTAIN_FOOT, Vector3.ONE * FOUNTAIN_SCALE)])
		var water := Decor.fountain_water()
		water.position = FOUNTAIN_FOOT
		water.scale = Vector3.ONE * FOUNTAIN_SCALE
		add_child(water)
		_fountain_material = water.material_override as ShaderMaterial
	_path(looks)
	_bridge(looks)
	for spot: Array in [["tree_round", Vector3(-5.3, 0.45, -8.6), 0.40], ["tree_round", Vector3(-2.7, 0.45, -10.4), 0.52],
			["tree_fruit", Vector3(-3.0, 1.45, -13.0), 0.38], ["tree_round", Vector3(-0.8, 2.35, -16.0), 0.40], ["tree_pine", Vector3(3.2, 2.35, -16.6), 0.42],
			["tree_round", Vector3(5.0, 1.45, -12.2), 0.42], ["tree_round", Vector3(-9.5, 0.35, -8.7), 0.36], ["tree_pine", Vector3(-8.5, 0.35, -9.1), 0.26]]:
		_model(looks, spot[0], spot[1], spot[2], spot[1].x * 2.0)
	# The big old tree on the right.
	_model(looks, "tree_round", Vector3(3.45, 1.0, -4.9), 0.82, 0.6)
	casts.append([Parts.ball(1.3, 8), &"", Parts.at(Vector3(3.45, 3.4, -4.9))])
	casts.append([Parts.cylinder(0.25, 0.4, 2.6, 6), &"", Parts.at(Vector3(3.45, 2.0, -4.9))])
	for spot: Array in [["bush", Vector3(-2.55, 0, -0.9), 0.55], ["bush", Vector3(3.55, 0, -0.5), 0.75], ["rock_a", Vector3(2.75, 0, 0.75), 0.34],
			["rock_b", Vector3(-1.95, 0, -1.35), 0.30], ["rock_b", Vector3(2.75, 1.0, -2.5), 0.36], ["bush", Vector3(-1.95, 1.0, -3.2), 0.5],
			["bush", Vector3(-3.7, 0.45, -5.6), 0.42], ["rock_a", Vector3(-4.35, 0.45, -5.7), 0.28], ["bush", Vector3(1.9, 1.45, -10.6), 0.5],
			["hub_flowers", Vector3(-1.95, 0, 0.85), 0.42], ["hub_flowers", Vector3(2.2, 0, 1.25), 0.36], ["hub_flowers", Vector3(0.75, 1.0, -1.75), 0.36],
			["bush", Vector3(-8.2, 0.35, -7.7), 0.3], ["grass_tuft", Vector3(-0.85, 0, 1.35), 0.5], ["grass_tuft", Vector3(1.2, 0, 1.5), 0.5]]:
		_model(looks, spot[0], spot[1], spot[2], spot[1].z * 1.7)
	for i in 3:
		_model(looks, "fence", Vector3(-5.6 + i * 0.70, 0.45, -7.5 + i * 0.1), 0.36, -0.12)
	# A round step for the chosen animal, and the shade under all feet, which also stands in for
	# the real shadows on the lowest quality.
	var step := Parts.cylinder(0.66, 0.74, 0.12, 14)
	step.cap_bottom = false
	looks.append([HubParts.painted(step, Color(0.80, 0.66, 0.54)), &"", Parts.at(SPOTS[0] + Vector3.DOWN * 0.06)])
	looks.append([_disc(0.55, Color(0.88, 0.74, 0.58)), &"", Parts.at(SPOTS[0] + Vector3.UP * 0.004)])
	for i in SPOTS.size():
		looks.append([_disc(0.36, Color(0.70, 0.56, 0.46) if i == 0 else GRASS[2].darkened(0.22)), &"", Parts.at(SPOTS[i] + Vector3.UP * 0.012, Vector3(1.05, 1, 0.8))])

	var scenery := _mesh_node("Scenery", Parts.merge(looks), _paint)
	add_child(scenery)
	var shade := _mesh_node("Shadows", Parts.merge(casts), null)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shade)

	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.position = MILL + Basis(Vector3.UP, -0.35) * Vector3(0, 5.4, 1.62) * MILL_SIZE
	_sails.rotation.y = -0.35
	add_child(_sails)
	var turning := _mesh_node("Look", Parts.model("hub_sails"), _paint)
	turning.scale = Vector3.ONE * MILL_SIZE * 1.12
	_sails.add_child(turning)
	_build_water()
	_build_clouds()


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


func _house(looks: Array[Array], foot: Vector3, size: float, yaw: float) -> void:
	_model(looks, "meadow_cottage", foot, size, yaw)


func _mill(looks: Array[Array]) -> void:
	_model(looks, "hub_mill", MILL, MILL_SIZE, -0.35)


static func _disc(radius: float, color: Color) -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 14:
		points.append(Vector3(sin(TAU * i / 14), 0, cos(TAU * i / 14)) * radius)
	return HubParts._top(points, color)


## A floating piece of land with flat facets: `top` is the middle of its grass, `deep` the size of
## the rock below. `pale` mixes in haze for what is far away.
func _land(looks: Array[Array], top: Vector3, rx: float, rz: float, deep: float, sides: int, pale := 0.0) -> void:
	var faces := HubParts.Faces.new()
	var rings: Array[PackedVector3Array] = []
	# [share of the radius, height, how uneven]
	var shape: Array[Vector3] = [Vector3(0.55, 0.0, 0.10), Vector3(1.0, 0.0, 0.05), Vector3(1.015, -0.16 * sqrt(deep), 0.05), Vector3(0.95, -0.20 * sqrt(deep), 0.05),
		Vector3(0.90, -0.75 * deep, 0.10), Vector3(0.62, -1.7 * deep, 0.16), Vector3(0.16, -2.9 * deep, 0.3)]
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
	for i in sides:
		var next := (i + 1) % sides
		faces.add(PackedVector3Array([top, rings[0][i], rings[0][next]]), Vector3.UP, tint.call(GRASS[0]))
		faces.add(PackedVector3Array([rings[0][i], rings[1][i], rings[1][next]]), Vector3.UP, tint.call(GRASS[_rng.randi() % 3]))
		faces.add(PackedVector3Array([rings[0][i], rings[1][next], rings[0][next]]), Vector3.UP, tint.call(GRASS[_rng.randi() % 3]))
		for k in range(1, rings.size() - 1):
			if k == 2:
				continue  # the underside of the grass
			var color: Color = LIP if k == 1 else ROCK[_rng.randi() % ROCK.size()].darkened(0.05 * (k - 3))
			_facet(faces, top, [rings[k][i], rings[k + 1][i], rings[k][next]], tint.call(color))
			_facet(faces, top, [rings[k][next], rings[k + 1][i], rings[k + 1][next]], tint.call(color.lightened(0.04) if k == 1 else color.darkened(0.04)))
	if pale == 0.0:
		# The rock melts into the blue below.
		for i in faces.verts.size():
			faces.colors[i] = faces.colors[i].lerp(DEEP, smoothstep(-1.2, -4.6, faces.verts[i].y))
	looks.append([HubParts._colored_mesh(faces.verts, faces.normals, _plain(faces.colors), faces.indices), &"", Transform3D.IDENTITY])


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
	looks.append([HubParts.painted(Parts.box(size), color), &"", at])


## Small islands in the haze on the left, and mountains on the horizon.
func _far_islands(looks: Array[Array]) -> void:
	for one: Array in [[Vector3(-13.5, 1.6, -30), 1.9, 0.35, "tree_round", 0.45], [Vector3(-16.5, -1.6, -20), 2.3, 0.22, "meadow_cottage", 0.40],
			[Vector3(-8.0, 3.3, -46), 1.8, 0.55, "tree_pine", 0.45], [Vector3(-24.0, 3.2, -44), 2.4, 0.5, "tree_round", 0.6]]:
		_land(looks, one[0], one[1], one[1] * 0.8, one[1] * 0.62, 12, one[2])
		var mesh := Parts.model(one[3])
		if mesh:
			looks.append([HubParts.hazy(mesh, HAZE, one[2]), &"", Parts.at(one[0], Vector3.ONE * float(one[4]), Vector3(0, 0.5, 0))])
			if one[3] == "meadow_cottage":
				looks.append([HubParts.hazy(Parts.model("tree_round"), HAZE, one[2]), &"", Parts.at(one[0] + Vector3(-1.4, 0, -0.4), Vector3.ONE * 0.42)])
	for i in 7:
		var peak := Parts.cylinder(0.0, 1.0, 1.0, 6)
		var tone := HAZE.lerp(Color(0.60, 0.68, 0.95), 0.15 + 0.08 * (i % 3))
		var color := Color(tone, Parts.MODEL_ALPHA)
		looks.append([HubParts.painted(peak, color), &"", Parts.at(Vector3(-52.0 + i * 13.0, -3.0, -95.0 - 8.0 * (i % 2)), Vector3(15, 6.5 + 3.0 * ((i * 5) % 3), 9), Vector3(0, i * 0.7, 0))])


## Flat slabs from the animals to the fountain and up to the mill, with steps between the terraces.
func _path(looks: Array[Array]) -> void:
	var legs: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-1.35, 0.0, 0.9), Vector3(-1.75, 0.0, -0.4), Vector3(-1.95, 0.0, -1.8), Vector3(-2.3, 0.0, -3.0)]),
		PackedVector3Array([Vector3(-2.5, 0.45, -4.1), Vector3(-2.2, 0.45, -5.5), Vector3(-1.65, 0.45, -6.8), Vector3(-1.5, 0.45, -7.9)]),
		PackedVector3Array([Vector3(-1.6, 0.45, -7.9), Vector3(-0.6, 0.45, -8.8)]),
		PackedVector3Array([Vector3(-2.4, 0.45, -5.9), Vector3(-3.9, 0.45, -6.5), Vector3(-4.0, 0.45, -8.1)]),
		PackedVector3Array([Vector3(-0.1, 1.45, -9.4), Vector3(0.2, 1.45, -10.6), Vector3(0.4, 1.45, -12.4), Vector3(0.8, 1.45, -13.5)])]
	var number := 0
	for leg in legs:
		for i in leg.size() - 1:
			var ahead := leg[i + 1] - leg[i]
			var count := maxi(roundi(ahead.length() / 0.42), 1)
			var side := ahead.normalized().cross(Vector3.UP) * 0.36
			for k in count:
				var from := leg[i] + ahead * (k / float(count)) + Vector3.UP * 0.02
				var to := leg[i] + ahead * ((k + 0.93) / count) + Vector3.UP * 0.02
				var color := Color(SLAB[number % 3], Parts.MODEL_ALPHA)
				number += 1
				looks.append([HubParts._top(PackedVector3Array([from + side, to + side, to - side, from - side]), color), &"", Transform3D.IDENTITY])
	# Steps in front of the higher terraces: [foot, rise, how many, towards].
	for flight: Array in [[Vector3(-2.35, 0.0, -3.35), 0.45, 3, Vector3(-0.1, 0, -0.27)], [Vector3(-0.45, 0.45, -8.75), 1.0, 5, Vector3(0.08, 0, -0.2)]]:
		for k: int in flight[2]:
			var high: float = flight[1] * (k + 1) / float(flight[2])
			_box(looks, Vector3(0.85, high, 0.34), SLAB[k % 3], Parts.at(flight[0] + flight[3] * k + Vector3.UP * high * 0.5, Vector3.ONE, Vector3(0, 0.2, 0)))


## An arched wooden bridge from the village to the islet.
func _bridge(looks: Array[Array]) -> void:
	var from := Vector3(-7.75, 0.35, -7.9)
	var to := Vector3(-5.6, 0.45, -7.6)
	var turn := atan2(-(to.z - from.z), to.x - from.x)
	var count := 9
	for i in count + 1:
		var t := i / float(count)
		var spot := from.lerp(to, t) + Vector3.UP * 0.42 * sin(PI * t)
		var tilt := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.5 * cos(PI * t))
		_box(looks, Vector3(0.24, 0.07, 0.8), WOOD_LIGHT if i % 2 else WOOD_LIGHT.darkened(0.08), Transform3D(tilt, spot))
		for side: float in [-0.4, 0.4]:
			var rail := spot + Basis(Vector3.UP, turn) * Vector3(0, 0, side)
			_box(looks, Vector3(0.26, 0.07, 0.07), WOOD, Transform3D(tilt, rail + Vector3.UP * 0.36))
			_box(looks, Vector3(0.26, 0.12, 0.06), WOOD.darkened(0.1), Transform3D(tilt, rail + Vector3.DOWN * 0.08))
			if i % 3 == 0:
				_box(looks, Vector3(0.12, 0.55, 0.12), WOOD, Parts.at(rail + Vector3.UP * 0.2, Vector3.ONE, Vector3(0, turn, 0)))


## The waterfall under the bridge: a still sheet and lighter streaks that run down over it.
func _build_water() -> void:
	var foot := Vector3(-5.75, 0.36, -7.0)
	var sheet: Array[Array] = []
	var turn := -0.35
	_box(sheet, Vector3(1.0, 5.0, 0.3), WATER, Parts.at(foot + Vector3(0, -2.5, 0), Vector3.ONE, Vector3(0, turn, 0)))
	_box(sheet, Vector3(1.0, 0.04, 1.6), WATER.lightened(0.15), Parts.at(foot + Vector3(0.25, 0.10, -0.75), Vector3.ONE, Vector3(0, turn, 0)))
	add_child(_mesh_node("Water", Parts.merge(sheet), _paint))
	var lines: Array[Array] = []
	for k in 5:
		for i in 4:
			var spot := Vector3(-0.36 + i * 0.24, -FALL_STEP * (k + 0.22 * ((i * 3) % 4)) - 0.35, 0.16)
			_box(lines, Vector3(0.09, 0.42, 0.02), Color(0.86, 0.95, 1.0), Transform3D(Basis.IDENTITY, spot))
	_streaks = _mesh_node("Streaks", Parts.merge(lines), _paint)
	_streaks.position = foot
	_streaks.rotation.y = turn
	add_child(_streaks)


func _build_clouds() -> void:
	var puff := Parts.model("cloud")
	if puff == null:
		return
	var pieces: Array[Array] = []
	for one: Array in [[Vector3(-14.5, -2.6, -17), 1.5], [Vector3(-9.0, -3.2, -13), 1.3], [Vector3(-20, 3.0, -34), 2.0], [Vector3(7.5, 6.8, -26), 1.5],
			[Vector3(-5.5, 4.6, -34), 1.6], [Vector3(-12.0, -3.6, -11), 1.1]]:
		pieces.append([puff, &"", Parts.at(one[0], Vector3.ONE * float(one[1]), Vector3(0, one[0].x, 0))])
	_clouds = _mesh_node("Clouds", Parts.merge(pieces), _paint)
	add_child(_clouds)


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
	var pace := Motion.turn()
	_sails.rotation.z = -time * 0.6 * pace
	_streaks.position.y = 0.36 - (0.0 if Motion.reduced() else fposmod(time * 1.5, FALL_STEP))
	if _clouds:
		_clouds.position.x = 0.9 * sin(time * 0.05 * pace)
	if _fountain_material and not Motion.reduced():
		_fountain_phase = Decor.advance_fountain(_fountain_material, _fountain_phase, delta, 1.0)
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
