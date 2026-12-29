extends RefCounted
## A little room to see the animal through a post on the camera's side.

const Parts := preload("res://scripts/level_parts.gd")
const Motion := preload("res://scripts/motion.gd")
const GRASS_CUT := preload("res://shaders/world_grass_cut.gdshader")
const PLAIN_CUT := preload("res://shaders/world_plain_cut.gdshader")
## Share of the picture height.
const RADIUS := 0.16

static var _amount := 0.0


static func reset() -> void:
	_amount = 0.0
	set_quality(int(Game.setting("quality")) == 0)


static func set_quality(low: bool) -> void:
	var world := Parts.vertex_material()
	var shader := Parts.PLAIN_SHADER if low else Parts.WORLD_SHADER
	if _amount > 0.0:
		shader = PLAIN_CUT if low else GRASS_CUT
	if world.shader != shader:
		world.shader = shader
	world.set_shader_parameter("cut_amount", _amount)


static func update(camera: Camera3D, chest: Vector3, wanted: bool, delta: float,
		feet_y := INF) -> void:
	var goal := 1.0 if wanted else 0.0
	if _amount == 0.0 and goal == 0.0:
		return
	var seconds := 0.15 if wanted else 0.25
	_amount = goal if Motion.reduced() else move_toward(_amount, goal, delta / seconds)
	if is_equal_approx(_amount, goal):
		_amount = goal
	set_quality(int(Game.setting("quality")) == 0)
	if _amount == 0.0:
		return
	var world := Parts.vertex_material()
	var view := camera.get_camera_transform()
	var size := camera.get_viewport().get_visible_rect().size
	world.set_shader_parameter("cut_centre", camera.unproject_position(chest) / size)
	world.set_shader_parameter("cut_radius", RADIUS)
	# Match -VERTEX.z even when the animal is off centre.
	world.set_shader_parameter("cut_depth", view.basis.z.dot(view.origin - chest) - 0.4)
	world.set_shader_parameter("cut_feet", chest.y - 0.55 if feet_y == INF else feet_y)
