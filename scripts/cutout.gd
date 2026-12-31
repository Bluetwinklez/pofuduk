extends RefCounted
## Open the foreground around the animal and along its landing path.

const Parts := preload("res://scripts/level_parts.gd")
const Motion := preload("res://scripts/motion.gd")
const LIGHTS := preload("res://shaders/night_lights.gdshader")
## Swapped in only while the opening is on: a shader with discard is slow on phones.
const LIGHTS_CUT := preload("res://shaders/night_lights_cut.gdshader")
const VEIL := preload("res://shaders/veil_cut.gdshader")
const Gate := preload("res://scripts/things/gate.gd")
const GRASS_CUT := preload("res://shaders/world_grass_cut.gdshader")
const PLAIN_CUT := preload("res://shaders/world_plain_cut.gdshader")
## Share of the picture height.
const RADIUS := 0.42
const AHEAD_RADIUS := 0.16
## Round the animal when only a thin thing is in the way.
const THIN_RADIUS := 0.18
const FADE_SECONDS := 0.15
## The same two depths as in shaders/world_cut.gdshaderinc.
const NEAR_GONE := 2.6
const NEAR_KEPT := 4.6

static var cam21_centre := Vector2.ZERO
static var cam21_ahead := Vector2.ZERO
static var cam21_depth := 0.0
static var _level_id := 0
static var _lights: Array[ShaderMaterial] = []
## Gate curtains as [mesh, its own material, the one with the opening].
static var _veils: Array[Array] = []
static var _amount := 0.0
static var _radius := RADIUS
## The amount photo mode has put aside.
static var _kept := 0.0


static func reset() -> void:
	_amount = 0.0
	_radius = RADIUS
	_kept = 0.0
	_show_lights()
	_lights.clear()
	_show_veils(0.0)
	_veils.clear()
	_level_id = 0
	set_quality(int(Game.setting("quality")) == 0)


static func set_quality(low: bool) -> void:
	var world := Parts.vertex_material()
	var shader := Parts.PLAIN_SHADER if low else Parts.WORLD_SHADER
	if _amount > 0.0:
		shader = PLAIN_CUT if low else GRASS_CUT
	if world.shader != shader:
		world.shader = shader
	world.set_shader_parameter("cut_amount", _amount)


## Photo mode closes the opening and gets it back as it was: the paused rig cannot.
static func set_aside(away: bool) -> void:
	var amount := 0.0 if away else _kept
	_kept = _amount if away else 0.0
	_amount = amount
	set_quality(int(Game.setting("quality")) == 0)
	_show_lights()
	_show_veils(_amount)


static func _show_lights() -> void:
	var shader: Shader = LIGHTS_CUT if _amount > 0.0 else LIGHTS
	for light in _lights:
		if light.shader != shader:
			light.shader = shader
		light.set_shader_parameter("cut_amount", _amount)


## The glowing windows, gate trim and lamps are separate surfaces. Keep
## their unlit colours and give them the same opening as the walls.
static func _find_lights(camera: Camera3D) -> void:
	var level := camera.get_parent().get_parent().get_node_or_null(^"Level")
	if level == null or level.get_instance_id() == _level_id:
		return
	_level_id = level.get_instance_id()
	_lights.clear()
	_veils.clear()
	for node: Node in level.find_children("*", "Node3D", true, false):
		if node.get_script() == Gate and node._veil_material != null:
			var cut := ShaderMaterial.new()
			cut.shader = VEIL
			cut.set_shader_parameter("rays", node._veil_material.albedo_texture)
			_veils.append([node._veil, node._veil_material, cut])
	var steady: ShaderMaterial
	for node: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for i in node.mesh.get_surface_count():
			var mat := node.get_active_material(i)
			if mat is ShaderMaterial and (mat.shader == LIGHTS or mat.shader == LIGHTS_CUT):
				if not _lights.has(mat):
					_lights.append(mat)
			elif mat is StandardMaterial3D and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and mat.vertex_color_use_as_albedo and mat.albedo_color == Color.WHITE and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture == null:
				if steady == null:
					steady = ShaderMaterial.new()
					steady.shader = LIGHTS
					steady.set_shader_parameter("lantern_travel", 0.0)
					steady.set_shader_parameter("star_twinkle", 0.0)
					_lights.append(steady)
				if node.material_override == mat:
					node.material_override = steady
				else:
					node.set_surface_override_material(i, steady)


static func update(camera: Camera3D, chest: Vector3, wanted: bool, delta: float,
		feet_y := INF, ahead := Vector3.INF, wide := true) -> void:
	var goal := 1.0 if wanted else 0.0
	var size_goal := RADIUS if wide else THIN_RADIUS
	if _amount == 0.0:
		_radius = size_goal
	elif wanted:
		_radius = size_goal if Motion.reduced() else move_toward(_radius, size_goal, (RADIUS - THIN_RADIUS) * delta / FADE_SECONDS)
	if _amount == 0.0 and goal == 0.0:
		return
	_amount = goal if Motion.reduced() else move_toward(_amount, goal, delta / FADE_SECONDS)
	if is_equal_approx(_amount, goal):
		_amount = goal
	set_quality(int(Game.setting("quality")) == 0)
	if _amount == 0.0:
		_show_lights()
		_show_veils(0.0)
		return
	_find_lights(camera)
	_show_lights()
	var view := camera.get_camera_transform()
	var size := camera.get_viewport().get_visible_rect().size
	cam21_centre = camera.unproject_position(chest) / size
	cam21_ahead = cam21_centre if ahead == Vector3.INF or camera.is_position_behind(ahead) else camera.unproject_position(ahead) / size
	# Match -VERTEX.z even when the animal is off centre.
	cam21_depth = view.basis.z.dot(view.origin - chest) - 0.4
	_apply(Parts.vertex_material(), chest.y - 0.55 if feet_y == INF else feet_y)
	for light in _lights:
		_apply(light, chest.y - 0.55 if feet_y == INF else feet_y)
	_show_veils(_amount)
	for veil in _veils:
		_apply(veil[2], chest.y - 0.55 if feet_y == INF else feet_y)


## The curtain keeps its own material while nothing is open; its colour is still the gate's to tween.
static func _show_veils(amount: float) -> void:
	for veil in _veils:
		if not is_instance_valid(veil[0]):
			continue
		var mesh: MeshInstance3D = veil[0]
		if amount > 0.0:
			veil[2].set_shader_parameter("tint", (veil[1] as StandardMaterial3D).albedo_color)
			mesh.material_override = veil[2]
		else:
			mesh.material_override = null


static func _apply(material: ShaderMaterial, feet: float) -> void:
	material.set_shader_parameter("cut_amount", _amount)
	material.set_shader_parameter("cut_centre", cam21_centre)
	material.set_shader_parameter("cut_ahead", cam21_ahead)
	material.set_shader_parameter("cut_radius", _radius)
	material.set_shader_parameter("cut_depth", cam21_depth)
	material.set_shader_parameter("cut_feet", feet)


static func opens(camera: Camera3D, point: Vector3) -> bool:
	if _amount <= 0.0:
		return false
	var view := camera.get_camera_transform()
	var depth := view.basis.z.dot(view.origin - point)
	if depth <= 0.0 or depth >= cam21_depth:
		return false
	# Nearer than this the shader takes at least 85 % of every surface away.
	if (1.0 - smoothstep(NEAR_GONE, NEAR_KEPT, depth)) * _amount >= 0.85:
		return true
	var size := camera.get_viewport().get_visible_rect().size
	var scale := Vector2(size.aspect(), 1.0)
	var line := (cam21_ahead - cam21_centre) * scale
	var at := (camera.unproject_position(point) / size - cam21_centre) * scale
	var along := clampf(at.dot(line) / maxf(line.length_squared(), 0.000001), 0.0, 1.0)
	# Only count the fully clear core, never the dithered fringe.
	return at.length() < _radius * _amount or (at - line * along).length() < AHEAD_RADIUS * _amount
