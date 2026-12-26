extends MultiMeshInstance3D
## The areas a boss is about to hit, drawn flat on the floor of its arena: all of them in one draw
## call. The boss calls begin(), then add_lane / add_wave / add_spot for everything that is coming,
## then finish(), every physics tick; an area that is not named again is gone.
## Three shapes, so that they can be told apart without their colours: a lane with arrows (step
## aside), a floor full of rings (jump), a spot with four pointers (walk off it).
## `fill` runs from 0 to 1 at the moment of the hit. Sizes are those of the hit test, measured to the
## middle of the player. With reduced motion the patterns stand still; only the fill grows.

const SHADER := preload("res://shaders/boss_marks.gdshader")
const Calm := preload("res://scripts/motion.gd")
enum Kind { LANE, WAVE, SPOT }
const MOST := 10
const LIFT := 0.06
## Arrows and rings that pass in a second.
const PACE := 0.8

## Areas of this tick: {kind, at, dir, length, radius, inner, fill, strength}. Read by the tests.
var areas: Array[Dictionary] = []

var _center := Vector3.ZERO
var _arena := 1000.0
var _phase := 0.0


## Call before adding to the tree. Nothing is drawn outside this circle.
func setup(center: Vector3, arena_radius: float) -> void:
	_center = center
	_arena = arena_radius


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("arena", Vector3(_center.x, _center.z, _arena))
	mat.render_priority = -1  # under the effects, like the shadow spots
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(_center - Vector3(_arena, 0.5, _arena), Vector3(_arena * 2.0, 1.0, _arena * 2.0))
	visible = false


func begin(delta: float) -> void:
	areas.clear()
	_phase = 0.0 if Calm.reduced() else fposmod(_phase + delta * PACE, 1.0)


## Everything within `radius` of the straight way from `from`, `length` metres along `dir`.
func add_lane(from: Vector3, dir: Vector3, length: float, radius: float, fill: float, strength := 1.0) -> void:
	_add({"kind": Kind.LANE, "at": from, "dir": Vector3(dir.x, 0, dir.z).normalized(), "length": length, "radius": radius, "inner": 0.0, "fill": fill, "strength": strength})


## The whole floor up to `radius`, without the part inside `inner` that the wave has passed.
func add_wave(at: Vector3, radius: float, inner: float, fill: float, strength := 1.0) -> void:
	_add({"kind": Kind.WAVE, "at": at, "dir": Vector3.BACK, "length": 0.0, "radius": radius, "inner": inner, "fill": fill, "strength": strength})


func add_spot(at: Vector3, radius: float, fill: float, strength := 1.0) -> void:
	_add({"kind": Kind.SPOT, "at": at, "dir": Vector3.BACK, "length": 0.0, "radius": radius, "inner": 0.0, "fill": fill, "strength": strength})


func _add(area: Dictionary) -> void:
	if areas.size() < MOST:
		areas.append(area)


func finish() -> void:
	for i in areas.size():
		var area := areas[i]
		var dir: Vector3 = area.dir
		var wide: float = area.radius * 2.0
		var middle: Vector3 = area.at + dir * float(area.length) * 0.5
		middle.y = _center.y + LIFT
		multimesh.set_instance_transform(i, Transform3D(Vector3.UP.cross(dir) * wide, Vector3.UP, dir * (wide + float(area.length)), middle))
		multimesh.set_instance_color(i, Color(1, 1, 1, area.strength))
		multimesh.set_instance_custom_data(i, Color(area.kind, clampf(area.fill, 0.0, 1.0), area.inner, _phase))
	multimesh.visible_instance_count = areas.size()
	visible = not areas.is_empty()


func clear() -> void:
	areas.clear()
	finish()


## Is this place on the floor marked? The same shapes as in the shader.
func covers(place: Vector3) -> bool:
	if Vector2(place.x - _center.x, place.z - _center.z).length() > _arena:
		return false
	for area in areas:
		var off: Vector3 = place - area.at
		off.y = 0.0
		off -= (area.dir as Vector3) * clampf(off.dot(area.dir), 0.0, area.length)
		if off.length() < float(area.radius) and off.length() >= float(area.inner):
			return true
	return false
