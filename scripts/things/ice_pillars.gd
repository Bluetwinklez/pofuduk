extends Node3D
## The boss breaks these pillars. They return between rolls, when their space is clear.

const Parts := preload("res://scripts/level_parts.gd")
const SnowParts := preload("res://scripts/levels/parts_snow.gd")
const Calm := preload("res://scripts/motion.gd")
const RADIUS := 0.85
const HEIGHT := 3.2
const BACK_AFTER := 5.0

var hold := false
var _places: Array[Vector3] = []
var _wait: Array[float] = []
var _shapes: Array[CollisionShape3D] = []
var _copies: MultiMesh


func setup(middle: Vector3, places: Array[Vector3]) -> void:
	position = middle
	for spot in places:
		_places.append(spot - middle)


func _ready() -> void:
	_copies = MultiMesh.new()
	_copies.transform_format = MultiMesh.TRANSFORM_3D
	_copies.mesh = SnowParts.merge([
		[Parts.cylinder(RADIUS * 0.73, RADIUS, HEIGHT * 0.72, 6), &"ice", Parts.at(Vector3.UP * HEIGHT * 0.36)],
		[Parts.cylinder(0.0, RADIUS * 0.73, HEIGHT * 0.28, 6), &"icicle", Parts.at(Vector3.UP * HEIGHT * 0.86)],
		[Parts.cylinder(RADIUS * 0.97, RADIUS * 1.08, 0.26, 6), &"icicle", Parts.at(Vector3.UP * 0.13)],
	])
	_copies.instance_count = _places.size()
	var look := MultiMeshInstance3D.new()
	look.multimesh = _copies
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.visibility_range_end = 44.0
	add_child(look)
	var body := StaticBody3D.new()
	body.collision_layer = Game.WORLD
	body.collision_mask = 0
	add_child(body)
	for spot in _places:
		var shape := CylinderShape3D.new()
		shape.radius = RADIUS
		shape.height = HEIGHT
		var node := CollisionShape3D.new()
		node.shape = shape
		node.position = spot + Vector3.UP * HEIGHT * 0.5
		body.add_child(node)
		_shapes.append(node)
		_wait.append(0.0)
	_update_looks()


func count() -> int:
	return _places.size()


func place(i: int) -> Vector3:
	return to_global(_places[i])


func stands(i: int) -> bool:
	return _wait[i] <= 0.0


func shatter(i: int) -> void:
	_wait[i] = BACK_AFTER
	_shapes[i].set_deferred("disabled", true)
	_update_looks()
	Sfx.play(&"splinter", 1.2, 2.0)
	if not Calm.reduced():
		Parts.puff(self, place(i) + Vector3.UP, Color(0.55, 0.88, 1.0), 8, 4.0)


func restore() -> void:
	hold = false
	for i in count():
		_wait[i] = 0.0
		_shapes[i].set_deferred("disabled", false)
	_update_looks()


func _physics_process(delta: float) -> void:
	if hold or not Game.is_playing():
		return
	for i in count():
		if stands(i):
			continue
		_wait[i] = maxf(_wait[i] - delta, 0.001)
		if _wait[i] <= 0.001 and not _taken(place(i)):
			_wait[i] = 0.0
			_shapes[i].set_deferred("disabled", false)
			_update_looks()


func _update_looks() -> void:
	var visible_count := 0
	var headless := DisplayServer.get_name() == "headless"
	var places: Array[Transform3D] = []
	for i in count():
		if stands(i):
			var pose := Parts.at(_places[i], Vector3.ONE, Vector3(0, i * 1.3, 0))
			_copies.set_instance_transform(visible_count, pose)
			if headless:
				places.append(pose)
			visible_count += 1
	_copies.visible_instance_count = visible_count
	if headless:
		_copies.set_meta(&"places", places)


func _taken(spot: Vector3) -> bool:
	for body: Node3D in [Game.player, get_parent().get_node_or_null(^"Boss")]:
		if is_instance_valid(body) and (body.global_position - spot).slide(Vector3.UP).length() < RADIUS + 1.8:
			return true
	return false
