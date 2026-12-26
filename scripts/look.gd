extends Node
## The painted look of a place. `apply(level)` finds the sky and the sun that the level built,
## gives them the place's colours, and sets up the one material shared by the scenery
## (LevelParts.vertex_material). The levels know nothing about it.

const Parts := preload("res://scripts/level_parts.gd")
const SkyShader := preload("res://shaders/sky.gdshader")
const CLOUDS := preload("res://textures/clouds.png")
const DETAILS := {
	"meadow": preload("res://textures/detail_meadow.png"),
	"snow": preload("res://textures/detail_snow.png"),
	"forest": preload("res://textures/detail_forest.png"),
	"desert": preload("res://textures/detail_desert.png"),
	"hub": preload("res://textures/detail_hub.png"),
	"sky": preload("res://textures/detail_hub.png"),  # the castle shares the stone of the village
}
## The sky swings this far (degrees) to each side in one period (seconds): drifting clouds.
const DRIFT := 9.0
const DRIFT_PERIOD := 420.0
## A sun without a shadow (lowest quality) is drawn together with the ambient light instead of
## being added on top of the finished colour, which comes out much darker. These make up for it.
const LOW_SUN := 2.3
const LOW_AMBIENT := 1.3

## One row per place. world: uniforms of shaders/world.gdshader. sky: of shaders/sky.gdshader.
## fill: energy of the menus' light on the previewed animal (scripts/hud.gd).
## sun: colour, energy; the angle stays the level's own, it decides which shadows are drawn. ambient: colour, energy. fog: colour, density.
const PLACES := {
	"meadow": {
		"world": {"ground_amount": 0.34, "wall_amount": 0.6, "ground_size": 3.4, "wall_size": 4.5, "leafy": 1.0,
			"dark_tint": Color(0.86, 0.96, 1.0), "light_tint": Color(1.0, 0.98, 0.84),
			"under_tint": Color(0.72, 0.74, 0.95), "rim_color": Color(0.75, 0.86, 1.0)},
		"sky": {"top_color": Color(0.13, 0.46, 0.92), "horizon_color": Color(0.74, 0.91, 1.0),
			"bottom_color": Color(0.42, 0.72, 0.96), "glow_color": Color(1.0, 0.97, 0.82), "glow_amount": 0.45,
			"cloud_light": Color(1.0, 0.99, 0.95), "cloud_shade": Color(0.60, 0.74, 0.96), "cloud_amount": 0.95},
		"fill": 0.55,
		"sun": [Color(1.0, 0.95, 0.80), 0.92],
		"ambient": [Color(0.66, 0.78, 1.0), 0.50],
		"fog": [Color(0.72, 0.89, 1.0), 0.0030],
	},
	"snow": {
		"world": {"ground_amount": 0.17, "wall_amount": 0.45, "ground_size": 7.0, "wall_size": 4.5, "leafy": 0.0,
			"dark_tint": Color(0.80, 0.90, 1.0), "light_tint": Color(1.0, 0.98, 0.95),
			"under_tint": Color(0.66, 0.74, 1.0), "rim_color": Color(0.70, 0.86, 1.0)},
		"sky": {"top_color": Color(0.27, 0.50, 0.84), "horizon_color": Color(0.86, 0.91, 0.99),
			"bottom_color": Color(0.56, 0.71, 0.92), "glow_color": Color(1.0, 0.90, 0.84), "glow_amount": 0.65,
			"cloud_light": Color(1.0, 0.97, 0.97), "cloud_shade": Color(0.66, 0.74, 0.93), "cloud_amount": 0.8},
		"fill": 0.7,
		"sun": [Color(1.0, 0.92, 0.82), 0.50],
		"ambient": [Color(0.56, 0.69, 0.98), 0.52],
		"fog": [Color(0.82, 0.89, 0.99), 0.0040],
	},
	"forest": {
		"world": {"ground_amount": 0.34, "wall_amount": 0.36, "ground_size": 4.2, "wall_size": 5.0, "leafy": 1.0,
			"dark_tint": Color(0.76, 0.90, 1.0), "light_tint": Color(1.0, 0.98, 0.82),
			"under_tint": Color(0.62, 0.62, 0.96), "rim_color": Color(1.0, 0.72, 0.50)},
		"sky": {"top_color": Color(0.10, 0.36, 0.52), "horizon_color": Color(1.0, 0.70, 0.52),
			"bottom_color": Color(0.42, 0.34, 0.62), "glow_color": Color(1.0, 0.80, 0.50), "glow_amount": 0.7,
			"cloud_light": Color(1.0, 0.76, 0.62), "cloud_shade": Color(0.46, 0.40, 0.68), "cloud_amount": 0.9},
		"fill": 0.55,
		"sun": [Color(1.0, 0.82, 0.60), 0.85],
		"ambient": [Color(0.66, 0.72, 0.98), 0.72],
		"fog": [Color(0.96, 0.67, 0.60), 0.0032],
	},
	"desert": {
		"world": {"ground_amount": 0.20, "wall_amount": 0.42, "ground_size": 6.0, "wall_size": 4.0, "leafy": 0.0,
			"dark_tint": Color(0.94, 0.86, 0.92), "light_tint": Color(1.0, 0.97, 0.84),
			"under_tint": Color(0.78, 0.66, 0.86), "rim_color": Color(1.0, 0.80, 0.56)},
		"sky": {"top_color": Color(0.12, 0.50, 0.80), "horizon_color": Color(1.0, 0.90, 0.72),
			"bottom_color": Color(0.95, 0.70, 0.50), "glow_color": Color(1.0, 0.94, 0.74), "glow_amount": 0.7,
			"cloud_light": Color(1.0, 0.96, 0.86), "cloud_shade": Color(0.93, 0.76, 0.68), "cloud_amount": 0.85},
		"fill": 0.6,
		"sun": [Color(1.0, 0.88, 0.66), 0.52],
		"ambient": [Color(0.80, 0.76, 0.92), 0.56],
		"fog": [Color(1.0, 0.87, 0.70), 0.0035],
	},
	"sky": {
		"world": {"ground_amount": 0.10, "wall_amount": 0.30, "ground_size": 9.0, "wall_size": 4.0, "leafy": 0.0,
			"dark_tint": Color(0.86, 0.86, 1.0), "light_tint": Color(1.0, 0.97, 0.88),
			"under_tint": Color(0.80, 0.70, 0.92), "rim_color": Color(1.0, 0.82, 0.70)},
		"sky": {"top_color": Color(0.34, 0.62, 0.95), "horizon_color": Color(1.0, 0.80, 0.68),
			"bottom_color": Color(0.96, 0.78, 0.82), "glow_color": Color(1.0, 0.95, 0.76), "glow_amount": 0.75,
			"cloud_light": Color(1.0, 0.96, 0.90), "cloud_shade": Color(0.95, 0.74, 0.76), "cloud_amount": 0.95},
		"fill": 0.5,
		"sun": [Color(1.0, 0.91, 0.74), 0.66],
		"ambient": [Color(0.80, 0.78, 1.0), 0.54],
		"fog": [Color(1.0, 0.86, 0.82), 0.0032],
	},
	"hub": {
		"world": {"ground_amount": 0.24, "wall_amount": 0.4, "ground_size": 6.0, "wall_size": 4.0, "leafy": 1.0,
			"dark_tint": Color(0.88, 0.94, 1.0), "light_tint": Color(1.0, 0.97, 0.86),
			"under_tint": Color(0.80, 0.72, 0.92), "rim_color": Color(1.0, 0.88, 0.76)},
		"sky": {"top_color": Color(0.20, 0.58, 0.92), "horizon_color": Color(0.96, 0.93, 0.90),
			"bottom_color": Color(0.70, 0.82, 0.94), "glow_color": Color(1.0, 0.90, 0.70), "glow_amount": 0.55,
			"cloud_light": Color(1.0, 0.97, 0.91), "cloud_shade": Color(0.72, 0.76, 0.95), "cloud_amount": 0.9},
		"fill": 0.25,
		"sun": [Color(1.0, 0.92, 0.76), 0.70],
		"ambient": [Color(0.78, 0.82, 1.0), 0.54],
		"fog": [Color(1.0, 0.92, 0.86), 0.0030],
	},
}

var place := ""
var environment: Environment
var sun: DirectionalLight3D
var _time := 0.0


## The place that is being built now.
static func current_place() -> String:
	return "hub" if Game.in_hub else String(Game.level_entry().id)


## Restyles a built level that is in the tree. The node that keeps it up lives inside the level
## and goes with it.
static func apply(level: Node3D, wanted := "") -> Node:
	var look: Node = load("res://scripts/look.gd").new()
	look.name = "Look"
	look.place = current_place() if wanted == "" else wanted
	if not PLACES.has(look.place):
		look.place = "meadow"
	level.add_child(look)
	return look


func _ready() -> void:
	var level := get_parent()
	for node in level.find_children("*", "WorldEnvironment", true, false):
		environment = (node as WorldEnvironment).environment
	for node in level.find_children("*", "DirectionalLight3D", true, false):
		sun = node
	var style: Dictionary = PLACES[place]
	if sun:
		sun.light_color = style.sun[0]
	if environment:
		_style_environment(style)
	_share_material(level)
	var world := Parts.vertex_material()
	for key: String in style.world:
		world.set_shader_parameter(key, style.world[key])
	world.set_shader_parameter("detail", DETAILS[place])
	Game.settings_changed.connect(_on_settings)
	_on_settings()


func _style_environment(style: Dictionary) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = SkyShader
	for key: String in style.sky:
		paint.set_shader_parameter(key, style.sky[key])
	paint.set_shader_parameter("clouds", CLOUDS)
	if sun:
		paint.set_shader_parameter("sun_direction", sun.global_basis.z)
	environment.sky.sky_material = paint
	environment.ambient_light_color = style.ambient[0]
	environment.fog_enabled = true
	environment.fog_light_color = style.fog[0]
	environment.fog_density = style.fog[1]
	environment.fog_sky_affect = 0.0


## The snow level has a matt vertex-colour material of its own. Its surfaces get the shared one.
func _share_material(level: Node) -> void:
	if place != "snow":
		return
	var own: Material = load("res://scripts/levels/parts_snow.gd").matt()
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		if mesh is ArrayMesh:
			for i in mesh.get_surface_count():
				if mesh.surface_get_material(i) == own:
					mesh.surface_set_material(i, Parts.vertex_material())


func _on_settings() -> void:
	var low := int(Game.setting("quality")) == 0
	Parts.vertex_material().shader = Parts.PLAIN_SHADER if low else Parts.WORLD_SHADER
	if sun:
		sun.light_energy = PLACES[place].sun[1] * (LOW_SUN if low else 1.0)
	if environment:
		environment.ambient_light_energy = PLACES[place].ambient[1] * (LOW_AMBIENT if low else 1.0)
	set_process(not low and environment != null)


func _process(delta: float) -> void:
	_time += delta
	environment.sky_rotation.y = deg_to_rad(DRIFT) * sin(_time * TAU / DRIFT_PERIOD)
