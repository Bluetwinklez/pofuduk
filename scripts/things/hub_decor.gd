extends RefCounted
## What the village gets for progress: a monument per finished level, the treasure case, the fire
## place and the frame of the goal board. Everything is added to a section of the caller
## (parts_hub.gd), so it costs no draw calls of its own. The front of each is +Z.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const Portal := preload("res://scripts/things/level_portal.gd")
const WATER_SHADER := preload("res://shaders/fountain.gdshader")

const BASIN_RADIUS: float = 1.9
const BASIN_Y: float = 0.48
const BOWL_Y: float = 1.70
const STREAMS: int = 8
const STREAM_LANDING: float = 1.40
const WATER_SPEED: float = 1.4
const REDUCED_WATER_SPEED: float = 0.4
const WATER_WAVELENGTH: float = 0.56
## Sides of the water surfaces; the basin's corners lie under the sixteen corners of the stone rim.
const _BOWLSIDE: int = 12
const _BASINSIDE: int = 16
const _STREAM_STEPS: int = 4
const _JETS: int = 6
const _JET_STEPS: int = 3
const _SPRAY: int = 3

static var _cloth_models: Dictionary[String, ArrayMesh] = {}

static var _stone_fountain: ArrayMesh
static var _water_geometry: ArrayMesh

const STONE := Color(0.82, 0.76, 0.70)
const WOOD := Color(0.66, 0.43, 0.26)
const WOOD_DARK := Color(0.46, 0.29, 0.19)
const GOLD := Color(1.0, 0.80, 0.22)
const SNOW := Color(0.95, 0.98, 1.0)
const GLOW := Color(1.0, 0.86, 0.42)
const PAPER := Color(1.0, 0.96, 0.84)

## Fire place: distance of the seats from the fire and their height.
const SEATS := 8
## The seats stand on this arc (degrees); the rest of the circle is open toward the arriving player.
const SEAT_ARC := Vector2(128.0, 360.0)
const SEAT_REACH := 1.94
## The paper lantern is as wide as its roof up to the top: its solid has that size (radius, height), so
## that the camera never looks through it.
const PAPER_SIZE := 0.68
const PAPER_SOLID := Vector2(0.46, 1.66)
const SEAT_HEIGHT := 0.26
## Goal board: the plank wall that holds the papers.
const WALL := Vector3(3.4, 3.0, 0.14)
const WALL_MIDDLE := 1.85


## Water and spray are baked into the source prop. Keep the warm stone, tile and gold
## faces here so the same basin can take moving water in the village and on the title.
static func fountain_stone() -> ArrayMesh:
	if _stone_fountain == null:
		var source: ArrayMesh = Parts.model("hub_fountain")
		if source == null:
			return null
		var arrays: Array = source.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var kept := PackedInt32Array()
		for i: int in range(0, indices.size(), 3):
			var shade: Color = colors[indices[i]]
			if shade.b > shade.r and shade.g > shade.r:
				continue
			kept.append(indices[i])
			kept.append(indices[i + 1])
			kept.append(indices[i + 2])
		_stone_fountain = Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, kept)
	return _stone_fountain


static func fountain_water() -> MeshInstance3D:
	if _water_geometry == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_water_bowls(surface)
		_water_streams(surface)
		_water_jets(surface)
		_water_spray(surface)
		_water_geometry = surface.commit()
	var water := MeshInstance3D.new()
	water.name = "FountainWater"
	water.mesh = _water_geometry
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter(&"wavelength", WATER_WAVELENGTH)
	water.material_override = material
	return water


static func advance_fountain(material: ShaderMaterial, phase: float, delta: float, motion_scale: float) -> float:
	phase = fposmod(phase + WATER_SPEED * motion_scale * delta / WATER_WAVELENGTH, 1.0)
	material.set_shader_parameter(&"flow_phase", phase)
	return phase


static func stream_direction(stream: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, TAU * stream / STREAMS)


## Fan in the basin and a shallow dome inside the upper bowl. Both edges end inside stone.
static func _water_bowls(surface: SurfaceTool) -> void:
	_water_fan(surface, 0, _BASINSIDE, BASIN_RADIUS, BASIN_Y, BASIN_Y, 0.0)
	_water_fan(surface, 1 + _BASINSIDE, _BOWLSIDE, 0.84, BOWL_Y + 0.2, BOWL_Y + 0.02, 0.5)


static func _water_fan(surface: SurfaceTool, first: int, sides: int, radius: float, middle: float, rim: float, part: float) -> void:
	_water_vertex(surface, Vector3.UP * middle, Vector2.ZERO, part)
	for i: int in sides:
		var edge: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / sides) * radius
		_water_vertex(surface, edge + Vector3.UP * rim, Vector2(edge.x, edge.z), part)
	for i: int in sides:
		surface.add_index(first)
		surface.add_index(first + 1 + (i + 1) % sides)
		surface.add_index(first + 1 + i)


## Each strip has a crease so that the stream still has some width seen from the side.
## V measures the distance along the stream in metres, increasing from lip to basin.
static func _water_streams(surface: SurfaceTool) -> void:
	var first: int = 1 + _BASINSIDE + 1 + _BOWLSIDE
	for stream: int in STREAMS:
		var radial: Vector3 = stream_direction(stream)
		var across: Vector3 = radial.cross(Vector3.UP)
		var distance: float = 0.0
		var previous := Vector3.ZERO
		for step: int in range(_STREAM_STEPS + 1):
			var t: float = float(step) / _STREAM_STEPS
			var radius: float = lerpf(0.93, STREAM_LANDING, t)
			var center: Vector3 = radial * radius + Vector3.UP * lerpf(BOWL_Y, BASIN_Y, t * t)
			if step > 0:
				distance += previous.distance_to(center)
			previous = center
			var width: float = lerpf(0.145, 0.11, t) + 0.06 * pow(t, 6.0)
			_water_vertex(surface, center - across * width, Vector2(0.0, distance), 1.0)
			# Flat at the lip, so that the crease does not stick out of the stone rim.
			_water_vertex(surface, center + radial * width * 0.6 * minf(t * 4.0, 1.0), Vector2(0.5, distance), 1.0)
			_water_vertex(surface, center + across * width, Vector2(1.0, distance), 1.0)
			var here: int = first + step * 3
			if step == 0:
				continue
			for side: int in 2:
				var index: int = here + side
				for corner: int in [index - 3, index, index + 1, index - 3, index + 1, index - 2]:
					surface.add_index(corner)
		first += (_STREAM_STEPS + 1) * 3


## Small arcs from the spout under the star into the upper bowl.
static func _water_jets(surface: SurfaceTool) -> void:
	var first: int = 1 + _BASINSIDE + 1 + _BOWLSIDE + STREAMS * (_STREAM_STEPS + 1) * 3
	for jet: int in _JETS:
		var radial: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * (jet + 0.25) / _JETS)
		var across: Vector3 = radial.cross(Vector3.UP)
		var distance: float = 0.0
		var previous := Vector3.ZERO
		for step: int in range(_JET_STEPS + 1):
			var t: float = float(step) / _JET_STEPS
			var center: Vector3 = radial * lerpf(0.09, 0.72, t) + Vector3.UP * (lerpf(2.17, 1.74, t * t) + 0.14 * sin(PI * t))
			if step > 0:
				distance += previous.distance_to(center)
			previous = center
			var width: float = lerpf(0.06, 0.10, t)
			_water_vertex(surface, center - across * width, Vector2(0.0, distance), 1.0)
			_water_vertex(surface, center + across * width, Vector2(1.0, distance), 1.0)
			if step > 0:
				var here: int = first + step * 2
				for corner: int in [here - 2, here, here + 1, here - 2, here + 1, here - 1]:
					surface.add_index(corner)
		first += (_JET_STEPS + 1) * 2


## A crown of three drops' points where each stream hits the basin; the shader makes them leap.
static func _water_spray(surface: SurfaceTool) -> void:
	var first: int = 1 + _BASINSIDE + 1 + _BOWLSIDE + STREAMS * (_STREAM_STEPS + 1) * 3 + _JETS * (_JET_STEPS + 1) * 2
	for stream: int in STREAMS:
		var foot: Vector3 = stream_direction(stream) * STREAM_LANDING + Vector3.UP * BASIN_Y
		for k: int in _SPRAY:
			var out: Vector3 = stream_direction(stream).rotated(Vector3.UP, TAU * k / _SPRAY)
			var side: Vector3 = out.cross(Vector3.UP)
			# Blue tells the crowns apart in time.
			var beat: float = fposmod(stream * 0.375 + k / float(_SPRAY), 1.0)
			_water_vertex(surface, foot + out * 0.07 - side * 0.085, Vector2(0.0, 0.0), 1.0, 1.0, beat)
			_water_vertex(surface, foot + out * 0.07 + side * 0.085, Vector2(1.0, 0.0), 1.0, 1.0, beat)
			_water_vertex(surface, foot + out * 0.23 + Vector3.UP * 0.21, Vector2(0.0, 1.0), 1.0, 1.0, beat)
			for corner: int in 3:
				surface.add_index(first + corner)
			first += 3


static func _water_vertex(surface: SurfaceTool, point: Vector3, uv: Vector2, part: float, spray: float = 0.0, beat: float = 0.0) -> void:
	surface.set_color(Color(part, spray, beat))
	surface.set_uv(uv)
	surface.add_vertex(point)


## Shared shape: a round stone foot with the sign of the level on it.
static func monument(parts: HubParts, level: String, foot: Vector3, yaw: float) -> void:
	var place := Parts.at(foot, Vector3.ONE, Vector3(0, yaw, 0))
	var solid := PAPER_SOLID if level == "lantern" else Vector2(0.36, 1.3)
	parts.solid_prism(foot + Vector3.UP * solid.y, solid.x, solid.x, solid.y)
	parts.paint(Parts.cylinder(0.56, 0.64, 0.2, 12), STONE, place.translated_local(Vector3.UP * 0.1))
	parts.paint(Parts.cylinder(0.46, 0.50, 0.12, 12), STONE.lightened(0.35), place.translated_local(Vector3.UP * 0.26))
	parts._cast(Parts.cylinder(0.3, 0.4, 1.3, 6), place.translated_local(Vector3.UP * 0.65))
	var top := place.translated_local(Vector3.UP * 0.32)
	match level:
		"meadow": _flag(parts, top)
		"snow": _lantern(parts, top)
		"forest": _mushroom_lamp(parts, top)
		"desert": _sun_stone(parts, top)
		"sky": _cloud_banner(parts, top)
		"lantern": _paper_lantern(parts, top.scaled_local(Vector3.ONE * PAPER_SIZE))
		"palm":
			parts.paint(Parts.cylinder(0.24, 0.46, 0.8, 8), Color("995859"), top.translated_local(Vector3.UP * 0.4))
			parts.paint(Parts.cylinder(0.21, 0.24, 0.1, 8), Color("ffa33b"), top.translated_local(Vector3.UP * 0.84))
		"cave": parts._look(preload("res://scripts/levels/parts_cave.gd").crystal(Vector3.ZERO, 0.28, 1.05, Color("82d8ec"), Vector3(0.17, 0, 0)), &"", top)
		_: _star(parts, top)


static func _flag(parts: HubParts, top: Transform3D) -> void:
	parts.paint(Parts.cylinder(0.05, 0.07, 2.1, 7), Color(0.98, 0.96, 0.90), top.translated_local(Vector3.UP * 1.05))
	parts.paint(Parts.ball(0.12, 7), GOLD, top.translated_local(Vector3.UP * 2.14))
	_monument_cloth(parts, "flag", top.translated_local(Vector3(0.62, 1.74, 0)))
	for i in 4:
		var angle := TAU * i / 4 + 0.6
		_model(parts, "flower", top.translated_local(Vector3(sin(angle) * 0.34, -0.04, cos(angle) * 0.34)).scaled_local(Vector3.ONE * 1.15))


static func _lantern(parts: HubParts, top: Transform3D) -> void:
	parts.paint(Parts.cylinder(0.36, 0.42, 0.26, 8), SNOW, top.translated_local(Vector3.UP * 0.13))
	parts.paint(Parts.ball(0.24, 8), GLOW, top.translated_local(Vector3.UP * 0.52))
	for i in 4:
		var angle := TAU * (i + 0.5) / 4
		parts.paint(Parts.cylinder(0.075, 0.085, 0.52, 6), Color(0.72, 0.87, 0.98), top.translated_local(Vector3(sin(angle) * 0.29, 0.5, cos(angle) * 0.29)))
	parts.paint(Parts.cylinder(0.42, 0.44, 0.12, 8), SNOW, top.translated_local(Vector3.UP * 0.80))
	parts.paint(Parts.cylinder(0.08, 0.40, 0.34, 8), SNOW, top.translated_local(Vector3.UP * 1.03))
	parts.paint(Parts.ball(0.12, 7), Color(0.72, 0.87, 0.98), top.translated_local(Vector3.UP * 1.26))


static func _mushroom_lamp(parts: HubParts, top: Transform3D) -> void:
	parts.paint(Parts.cylinder(0.13, 0.19, 0.9, 8), Color(1.0, 0.95, 0.86), top.translated_local(Vector3.UP * 0.45))
	parts.paint(Parts.cylinder(0.20, 0.40, 0.08, 10), GLOW, top.translated_local(Vector3.UP * 0.88))
	parts.paint(_dome(), Color(0.62, 0.42, 0.86), top.translated_local(Vector3.UP * 0.92).scaled_local(Vector3(0.58, 0.44, 0.58)))
	for i in 5:
		var angle := TAU * i / 5
		parts.paint(Parts.ball(0.08, 5), GLOW, top.translated_local(Vector3(sin(angle) * 0.44, 1.18, cos(angle) * 0.44)))
	_model(parts, "forest_glow", top.translated_local(Vector3(0.22, -0.05, 0.3)).scaled_local(Vector3.ONE * 0.8))


static func _sun_stone(parts: HubParts, top: Transform3D) -> void:
	parts.paint(Parts.cylinder(0.22, 0.32, 0.4, 6), Color(0.88, 0.66, 0.44), top.translated_local(Vector3.UP * 0.2))
	var disc := top.translated_local(Vector3.UP * 0.92)
	var flat := Basis(Vector3.RIGHT, PI / 2)
	parts.paint(Parts.cylinder(0.40, 0.40, 0.16, 14), Color(0.98, 0.76, 0.40), disc * Transform3D(flat, Vector3.ZERO))
	parts.paint(Parts.cylinder(0.27, 0.27, 0.22, 12), Color(1.0, 0.62, 0.22), disc * Transform3D(flat, Vector3.ZERO))
	for i in 10:
		var turn := Basis(Vector3.BACK, TAU * i / 10)
		parts.paint(Parts.cylinder(0.0, 0.11, 0.24, 4), Color(1.0, 0.70, 0.26), disc * Transform3D(turn, turn * Vector3(0, 0.50, 0)))


static func _cloud_banner(parts: HubParts, top: Transform3D) -> void:
	for spot: Vector4 in [Vector4(0, 0.10, 0.05, 0.30), Vector4(0.30, 0.06, 0.0, 0.22), Vector4(-0.30, 0.06, 0.08, 0.22), Vector4(0.05, 0.05, 0.28, 0.19)]:
		parts.paint(Parts.ball(spot.w, 8), Color(1.0, 0.98, 0.98), top.translated_local(Vector3(spot.x, spot.y, spot.z)))
	_monument_cloth(parts, "sky_banner", top.scaled_local(Vector3.ONE * 0.62))


static func _monument_cloth(parts: HubParts, model_name: String, place: Transform3D) -> void:
	if not HubParts.VILLAGE_NEW["cloth"]:
		_model(parts, model_name, place)
		return
	if not _cloth_models.has(model_name):
		var source: ArrayMesh = Parts.model(model_name)
		if source == null:
			return
		var arrays: Array = source.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in points.size():
			var point: Vector3 = points[i]
			if model_name == "flag":
				colors[i].a = lerpf(0.973, 0.54, clampf((point.x + 0.55) / 1.11, 0.0, 1.0))
			elif point.x > 0.07 and point.y > 2.34 and point.y < 3.37:
				# The pole, foot and finial remain rigid.
				colors[i].a = lerpf(0.973, 0.54, clampf((point.x - 0.07) / 1.48, 0.0, 1.0))
		_cloth_models[model_name] = Parts._colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
	parts._look(_cloth_models[model_name], &"", place)


## A paper lantern under a small roof on two posts, as in the valley.
static func _paper_lantern(parts: HubParts, top: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		parts.paint(Parts.cylinder(0.05, 0.06, 1.5, 6), Color(0.86, 0.24, 0.38), top.translated_local(Vector3(side * 0.38, 0.75, 0)))
	parts.paint(Parts.cylinder(0.16, 0.30, 0.22, 10), GLOW, top.translated_local(Vector3.UP * 1.09))
	parts.paint(Parts.cylinder(0.30, 0.30, 0.26, 10), GLOW.lightened(0.3), top.translated_local(Vector3.UP * 0.85))
	parts.paint(Parts.cylinder(0.30, 0.16, 0.22, 10), GLOW, top.translated_local(Vector3.UP * 0.61))
	for high: float in [0.49, 0.72, 0.98, 1.21]:
		var wide := 0.18 if high < 0.5 or high > 1.2 else 0.32
		parts.paint(Parts.cylinder(wide, wide, 0.05, 10), Color(0.93, 0.46, 0.14), top.translated_local(Vector3.UP * high))
	parts.paint(Parts.cylinder(0.10, 0.66, 0.34, 6), Color(0.48, 0.34, 0.80), top.translated_local(Vector3.UP * 1.62))
	parts.paint(Parts.ball(0.10, 6), GOLD, top.translated_local(Vector3.UP * 1.84))


## For a level that has no monument of its own.
static func _star(parts: HubParts, top: Transform3D) -> void:
	parts.paint(Parts.cylinder(0.1, 0.16, 0.6, 7), STONE, top.translated_local(Vector3.UP * 0.3))
	_model(parts, "hub_star", top.translated_local(Vector3.UP * 1.0).scaled_local(Vector3(1, 1, 2)))


## Upper half of a ball with a flat underside.
static func _dome() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 1.0
	mesh.is_hemisphere = true
	mesh.radial_segments = 12
	mesh.rings = 3
	return mesh


## Shelves with a place for every treasure: one column per level in its colour, dark where one is
## missing.
static func treasure_case(parts: HubParts, foot: Vector3, yaw: float) -> void:
	var turn := Vector3(0, yaw, 0)
	var place := Parts.at(foot, Vector3.ONE, turn)
	var columns := Game.LEVELS.size()
	var rows := Game.TREASURES_PER_LEVEL
	var step := Vector2(3.0 / columns, 0.54)
	var width := 3.16
	var height := rows * step.y + 0.12
	var low := 0.42
	parts.solid_turned(place * Vector3(0, (low + height) * 0.5, 0), Vector3(width + 0.2, low + height, 0.6), turn)
	parts._cast(Parts.box(Vector3(width, low + height, 0.4)), place.translated_local(Vector3.UP * (low + height) * 0.5))
	for side: float in [-1.0, 1.0]:
		parts.paint(Parts.box(Vector3(0.12, low + height, 0.5)), WOOD, place.translated_local(Vector3(side * width * 0.5, (low + height) * 0.5, 0)))
	for row in rows + 1:
		parts.paint(Parts.box(Vector3(width, 0.08, 0.5)), WOOD, place.translated_local(Vector3(0, low + row * step.y, 0)))
	parts.paint(Parts.box(Vector3(width + 0.36, 0.14, 0.66)), GOLD, place.translated_local(Vector3(0, low + height + 0.0, 0)))
	_model(parts, "hub_nut", place.translated_local(Vector3(0, low + height + 0.36, 0)).scaled_local(Vector3(0.62, 0.62, 1.4)))
	for column in columns:
		var id: String = Game.LEVELS[column].id
		var tint: Color = Portal.THEMES[id].tint if Portal.THEMES.has(id) else Color(0.8, 0.8, 0.9)
		var x := (column - (columns - 1) * 0.5) * step.x
		parts.paint(Parts.box(Vector3(step.x - 0.03, height - 0.1, 0.04)), tint.darkened(0.25), place.translated_local(Vector3(x, low + height * 0.5, -0.20)))
		for row in rows:
			var nut := place.translated_local(Vector3(x, low + (rows - row - 0.5) * step.y, 0.04)).scaled_local(Vector3(0.35, 0.40, 0.7))
			if Game.has_treasure(id, row):
				parts._look(HubParts.front(Parts.model("hub_nut")), &"", nut)
			else:
				parts.paint(HubParts.front(Parts.model("hub_nut")), tint.darkened(0.55), nut.scaled_local(Vector3(0.86, 0.86, 0.3)))


## Stones, logs and seats. The flame is a node of its own (level_hub.gd), once somebody sits here.
static func fire_place(parts: HubParts, foot: Vector3) -> void:
	parts.paint(Parts.cylinder(0.62, 0.66, 0.05, 10), Color(0.42, 0.34, 0.32), Parts.at(foot + Vector3.UP * 0.03))
	for i in 9:
		var angle := TAU * i / 9
		parts.paint(Parts.ball(0.19, 5), STONE if i % 2 else STONE.darkened(0.2),
			Parts.at(foot + Vector3(sin(angle) * 0.62, 0.08, cos(angle) * 0.62), Vector3(1.0, 0.8, 1.0), Vector3(0, i, 0)))
	for i in 3:
		var lean := Basis(Vector3.UP, TAU * i / 3) * Basis(Vector3.RIGHT, deg_to_rad(58))
		parts.paint(Parts.cylinder(0.07, 0.09, 0.74, 6), WOOD_DARK, Transform3D(lean, foot + Vector3.UP * 0.22))
	parts.solid_prism(foot + Vector3.UP * 0.3, 0.7, 0.7, 0.3)
	for i in SEATS:
		var spot := seat(foot, i)
		parts.paint(Parts.cylinder(0.30, 0.32, SEAT_HEIGHT, 9), WOOD, Parts.at(spot + Vector3.DOWN * SEAT_HEIGHT * 0.5))
		parts.paint(Parts.cylinder(0.24, 0.24, 0.02, 9), WOOD.lightened(0.45), Parts.at(spot + Vector3.UP * 0.005))


## Top of a seat. The side toward the arriving player stays open.
static func seat(foot: Vector3, index: int) -> Vector3:
	var angle := deg_to_rad(lerpf(SEAT_ARC.x, SEAT_ARC.y, float(index) / (SEATS - 1)))
	return foot + Vector3(sin(angle) * SEAT_REACH, SEAT_HEIGHT, cos(angle) * SEAT_REACH)


static func flame() -> ArrayMesh:
	var pieces: Array[Array] = []
	for part: Array in [[Color(1.0, 0.45, 0.14), 0.30, 0.86, Vector3.ZERO], [Color(1.0, 0.45, 0.14), 0.17, 0.52, Vector3(0.19, 0, 0.08)],
			[Color(1.0, 0.45, 0.14), 0.16, 0.46, Vector3(-0.18, 0, 0.05)], [Color(1.0, 0.82, 0.26), 0.20, 0.54, Vector3(0, 0, 0.14)],
			[Color(1.0, 0.82, 0.26), 0.20, 0.54, Vector3(0, 0, -0.14)]]:
		var tall: float = part[2]
		pieces.append([HubParts.painted(Parts.cylinder(0.0, part[1], tall, 6), part[0]), &"", Parts.at((part[3] as Vector3) + Vector3.UP * tall * 0.5)])
	var mesh := Parts.merge(pieces)
	mesh.surface_set_material(0, HubParts.unshaded(Color.WHITE, true))
	return mesh


## Two posts, a wall of planks and a small roof. The papers and texts are hub_goals.gd.
static func goal_board(parts: HubParts, foot: Vector3, yaw: float, size: float) -> void:
	var turn := Vector3(0, yaw, 0)
	var place := Parts.at(foot, Vector3.ONE * size, turn)
	parts.solid_turned(place * Vector3(0, 1.7, 0), Vector3(WALL.x, 3.4, 0.3) * size, turn)
	parts._cast(Parts.box(Vector3(WALL.x, WALL.y, 0.1)), place.translated_local(Vector3.UP * WALL_MIDDLE))
	var frame: ArrayMesh = Parts.model("village_goals") if HubParts.VILLAGE_NEW["boards"] else null
	if frame:
		parts._look(frame, &"", place)
		return
	for side: float in [-1.0, 1.0]:
		parts.paint(Parts.cylinder(0.11, 0.13, 3.4, 8), WOOD_DARK, place.translated_local(Vector3(side * (WALL.x * 0.5 + 0.06), 1.7, 0)))
		parts.paint(Parts.box(Vector3(WALL.x * 0.5 + 0.42, 0.13, 0.62)), HubParts.ROOFS[1],
			place * Parts.at(Vector3(side * (WALL.x * 0.25 + 0.10), 3.62, 0), Vector3.ONE, Vector3(0, 0, -side * 0.20)))
	for i in 5:
		var high := WALL.y / 5.0
		parts.paint(Parts.box(Vector3(WALL.x, high - 0.02, WALL.z)), WOOD if i % 2 else WOOD.lightened(0.10),
			place.translated_local(Vector3(0, WALL_MIDDLE + (i - 2) * high, 0)))


static func _model(parts: HubParts, model_name: String, xform: Transform3D) -> void:
	var mesh := Parts.model(model_name)
	if mesh:
		parts._look(mesh, &"", xform)
