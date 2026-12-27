extends MultiMeshInstance3D
## Six short-lived marks share one unlit draw. No collision, lights or transparent sorting.

const Extras := preload("res://scripts/extras.gd")
const Motion := preload("res://scripts/motion.gd")
const CAPACITY := 6
const LIFE := 0.48
const INTERVAL := 0.09
const COLORS := {"leaves": Color("80d74e"), "stars": Color("ffcf53"),
	"bubbles": Color("70ddff"), "snow": Color("edfaff"), "petals": Color("fa91c7"), "sparks": Color("ff9f49")}

class Mark:
	var place: Vector3
	var age := 0.0
	var angle: float

static var _meshes: Dictionary[String, ArrayMesh] = {}
var _marks: Array[Mark] = []
var _left := 0.0
var _id := ""


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.trail_changed.connect(_configure)
	Game.settings_changed.connect(_configure)
	_configure()


func _configure() -> void:
	var id: String = "" if Motion.reduced() else Extras.trail_id()
	if id == _id:
		return
	_id = id
	clear()
	if _id.is_empty():
		return
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.instance_count = CAPACITY
	if not _meshes.has(id):
		_meshes[id] = _make_mesh(id)
	multimesh.mesh = _meshes[id]
	multimesh.visible_instance_count = 0


func clear() -> void:
	_marks.clear()
	_left = 0.0
	if multimesh != null:
		multimesh.visible_instance_count = 0
	hide()


## The emitter stays at the world origin; previous marks don't follow the animal.
func sample(delta: float, point: Vector3, emitting: bool) -> void:
	if _id.is_empty():
		return
	for mark: Mark in _marks:
		mark.age += delta
	while not _marks.is_empty() and _marks[0].age >= LIFE:
		_marks.pop_front()
	_left -= delta
	if emitting and _left <= 0.0:
		_left = INTERVAL if int(Game.setting("particles")) > 0 else INTERVAL * 1.6
		var mark := Mark.new()
		mark.place = point + Vector3(randf_range(-0.09, 0.09), 0.0, randf_range(-0.09, 0.09))
		mark.angle = randf_range(-0.85, 0.85)
		if _marks.size() == CAPACITY:
			_marks.pop_front()
		_marks.append(mark)
	for i: int in _marks.size():
		var mark: Mark = _marks[i]
		var scale_factor: float = 0.17 * (1.0 - 0.85 * mark.age / LIFE)
		var turn := Basis.from_euler(Vector3(0.35, mark.angle, mark.angle + 1.8 * mark.age))
		var position_at_age := mark.place + Vector3.UP * mark.age * 0.28
		multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * scale_factor), position_at_age))
	multimesh.visible_instance_count = _marks.size()
	visible = not _marks.is_empty()


static func _make_mesh(id: String) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"bubbles":
			for i: int in 10:
				var a := Vector2.UP.rotated(TAU * i / 10.0)
				var b := Vector2.UP.rotated(TAU * (i + 1) / 10.0)
				_triangle(surface, a, b, b * 0.71)
				_triangle(surface, a, b * 0.71, a * 0.71)
		"snow":
			for i: int in 3:
				var a := Vector2.UP.rotated(PI * i / 3.0)
				var side := a.orthogonal() * 0.14
				_triangle(surface, a, a * 0.8 + side, -a * 0.8 + side)
				_triangle(surface, a, -a * 0.8 + side, -a)
				_triangle(surface, -a, -a * 0.8 - side, a * 0.8 - side)
				_triangle(surface, -a, a * 0.8 - side, a)
		"stars", "sparks":
			var tips: int = 5 if id == "stars" else 4
			for i: int in 2 * tips:
				var a := Vector2.UP.rotated(PI * i / tips) * (1.0 if i % 2 == 0 else 0.37)
				var b := Vector2.UP.rotated(PI * (i + 1) / tips) * (0.37 if i % 2 == 0 else 1.0)
				_triangle(surface, Vector2.ZERO, a, b)
		_:
			var shape := PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.50, -0.36),
				Vector2(0.42, 0.36), Vector2(0.0, 1.0), Vector2(-0.45, 0.45), Vector2(-0.54, -0.25)])
			if id == "petals":
				shape = PackedVector2Array([Vector2(0.0, 0.87), Vector2(0.69, 0.33), Vector2(0.62, -0.46),
					Vector2(0.24, -0.79), Vector2(-0.34, -0.88), Vector2(-0.68, -0.28), Vector2(-0.59, 0.46)])
			for i: int in shape.size():
				_triangle(surface, Vector2.ZERO, shape[i], shape[(i + 1) % shape.size()])
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORS[id]
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	return surface.commit()


static func _triangle(surface: SurfaceTool, a: Vector2, b: Vector2, c: Vector2) -> void:
	for point: Vector2 in [a, b, c]:
		surface.add_vertex(Vector3(point.x, point.y, 0.0))
