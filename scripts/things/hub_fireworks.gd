extends Node3D
## Fireworks over the gates, once, when every level is finished. Frees itself.
## All sparks of all bursts are one MultiMesh of small flat stars turned to the camera: one draw
## call and at most EMITTERS x SPARKS x 6 triangles.

const Motion := preload("res://scripts/motion.gd")
const COLORS: Array[Color] = [Color(1.0, 0.82, 0.28), Color(0.96, 0.40, 0.42), Color(0.36, 0.78, 0.96), Color(0.74, 0.54, 1.0), Color(0.52, 0.90, 0.46)]
const BURSTS := 12
const PAUSE := 0.45
## At most three bursts are in the air at a time.
const EMITTERS := 3
const SPARKS := 40
const LIFE := 1.25
const SPARK_SIZE := 0.17
const SPEED := Vector2(5.0, 7.0)
const DAMPING := Vector2(2.5, 3.5)
const FALL := 2.4

var shots := 0

var _wait := 0.6
var _multi: MultiMesh
## Each {age, at, color, sparks: [velocity, damping, size]}; age past LIFE = over.
var _bursts: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	var star := _spark_mesh()
	star.surface_set_material(0, paint)
	_multi = MultiMesh.new()
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	_multi.use_colors = true
	_multi.mesh = star
	_multi.instance_count = EMITTERS * SPARKS
	_multi.visible_instance_count = 0
	var sparks := MultiMeshInstance3D.new()
	sparks.name = "Sparks"
	sparks.multimesh = _multi
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.custom_aabb = AABB(Vector3(-24, -4, -24), Vector3(48, 24, 48))
	add_child(sparks)
	for i in EMITTERS:
		_bursts.append({"age": LIFE, "at": Vector3.ZERO, "color": Color.WHITE, "sparks": []})
	Sfx.play(&"win")


## Six-sided dot of radius 1.
static func _spark_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 6:
		var angle := TAU * i / 6
		points.append(Vector3(sin(angle), cos(angle), 0))
	# A fan of six around the middle.
	points.append(Vector3.ZERO)
	var indices := PackedInt32Array()
	for i in 6:
		indices.append_array(PackedInt32Array([6, i, (i + 1) % 6]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(delta: float) -> void:
	_move(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	if shots >= Motion.count(BURSTS):
		queue_free()
		return
	var angle := deg_to_rad(-44.0 + 88.0 * fposmod(shots * 0.382, 1.0))
	_start(_bursts[shots % EMITTERS], Vector3(sin(angle) * 15.0, 7.6 + 2.2 * fposmod(shots * 0.618, 1.0), -cos(angle) * 15.0), COLORS[shots % COLORS.size()])
	Sfx.play(&"spring", 0.7 + 0.1 * (shots % 4), -8.0)
	shots += 1
	_wait = (PAUSE if not Motion.reduced() else LIFE) if shots < Motion.count(BURSTS) else 1.6


func _start(burst: Dictionary, at: Vector3, color: Color) -> void:
	burst.age = 0.0
	burst.at = at
	burst.color = color
	var sparks: Array[Vector3] = []
	var drag := PackedVector2Array()
	for i in Motion.count(SPARKS):
		var way := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		sparks.append(way * _rng.randf_range(SPEED.x, SPEED.y))
		drag.append(Vector2(_rng.randf_range(DAMPING.x, DAMPING.y), _rng.randf_range(1.2, 2.0)))
	burst.sparks = sparks
	burst.drag = drag


## Every spark flies out, slows down, sinks and shrinks.
func _move(delta: float) -> void:
	var shown := 0
	for burst in _bursts:
		if burst.age >= LIFE:
			continue
		burst.age += delta
		var age: float = minf(burst.age, LIFE)
		var part := age / LIFE
		var fade := lerpf(1.0, 0.8, part / 0.6) if part < 0.6 else lerpf(0.8, 0.0, (part - 0.6) / 0.4)
		for i in burst.sparks.size():
			var velocity: Vector3 = burst.sparks[i]
			var speed := velocity.length()
			var drag: Vector2 = burst.drag[i]
			var time := minf(age, speed / drag.x)
			var pos: Vector3 = burst.at + velocity / speed * (speed * time - 0.5 * drag.x * time * time) + Vector3.DOWN * 0.5 * FALL * age * age
			_multi.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * maxf(SPARK_SIZE * drag.y * fade, 0.001)), pos))
			_multi.set_instance_color(shown, burst.color)
			shown += 1
	_multi.visible_instance_count = shown
