extends Area3D
## Hidden treasure: a golden acorn that turns and bobs, found once per save. A few metres away it
## sparkles and hums softly. One that was found in an earlier run is only a pale ghost.
## The node stands on the ground below it. In a brave run one that is not found yet stays away.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const MODEL := "treasure_acorn"
const FLOAT_HEIGHT := 0.95
const REACH := 0.95
const SPARKLE_RANGE := 11.0
const HUM_RANGE := 9.0
const HUM_DB := -13.0
const HUM_RATE := 11025
const HUM_SECONDS := 2
## Farther away it is a few pixels large and would only cost a draw call.
const LOOK_RANGE := 42.0

const GHOST_SHADER := "
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.97, 0.85);
	ALPHA = 0.10 + 0.75 * rim * rim;
}"

## Number in the level, 0..2. Set before adding to the tree.
var index := 0
var ghost := false

var _look: MeshInstance3D
var _sparkles: CPUParticles3D
var _hum: AudioStreamPlayer
var _taken := false
var _paused_entry := false
var _age := 0.0

static var _hum_stream: AudioStreamWAV
static var _ghost_material: ShaderMaterial
static var _spark_mesh: Mesh


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost = Game.has_treasure(Game.level_id(), index)
	collision_layer = 0 if ghost else Game.TRIGGER
	collision_mask = 0 if ghost else Game.PLAYER
	monitoring = not ghost
	monitorable = false
	_look = MeshInstance3D.new()
	_look.mesh = Parts.model(MODEL)
	if _look.mesh == null:
		_look.mesh = Parts.merge([[Parts.ball(0.4, 10), &"gold", Parts.at(Vector3.ZERO, Vector3(1, 1.3, 1))]])
	_look.position.y = FLOAT_HEIGHT
	_look.visibility_range_end = LOOK_RANGE
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_look)
	if Game.brave and not ghost:
		visible = false
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		set_process(false)
		return
	if ghost:
		_look.material_override = _ghost_look()
		return
	var node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = REACH
	node.shape = shape
	node.position.y = FLOAT_HEIGHT
	add_child(node)
	_build_sparkles()
	_hum = AudioStreamPlayer.new()
	_hum.stream = _hum_sound()
	add_child(_hum)
	body_entered.connect(_on_body_entered)
	Game.state_changed.connect(_on_state_changed)


func _process(delta: float) -> void:
	if _taken:
		return
	_age += delta
	_look.rotation.y = _age * (0.6 if ghost else 1.8)
	_look.position.y = FLOAT_HEIGHT + sin(_age * 2.4) * 0.09
	if not ghost:
		_notice()


## Sparkle and hum depend on how near the player is.
func _notice() -> void:
	var far := INF
	if is_instance_valid(Game.player):
		far = Game.player.global_position.distance_to(global_position)
	_sparkles.visible = far < SPARKLE_RANGE
	_sparkles.emitting = _sparkles.visible
	var heard: bool = far < HUM_RANGE and Game.is_playing() and not Sfx.muted and Sfx.sound_volume > 0.0
	if heard:
		var near := 1.0 - far / HUM_RANGE
		_hum.volume_db = HUM_DB + linear_to_db(maxf(near * Sfx.sound_volume, 0.001))
	if heard != _hum.playing:
		_hum.playing = heard


func _on_state_changed(state: int) -> void:
	if not _paused_entry or state == Game.State.PAUSED:
		return
	_paused_entry = false
	if state == Game.State.PLAYING and is_instance_valid(Game.player) and overlaps_body(Game.player):
		_on_body_entered(Game.player)


func _on_body_entered(body: Node3D) -> void:
	if Game.room_active and Game.state == Game.State.PAUSED and body == Game.player:
		_paused_entry = true
		return
	if _taken or not Game.is_playing() or not Game.collect_treasure(index):
		return
	_taken = true
	set_deferred("monitoring", false)
	_hum.stop()
	_sparkles.visible = false
	Sfx.play(&"friend", 1.25)
	Haptics.tap(&"treasure")
	Sfx.play(&"coin", 0.7)
	Fx.treasure(self, global_position + Vector3.UP * FLOAT_HEIGHT)
	var tween := create_tween().set_parallel()
	tween.tween_property(_look, "position:y", FLOAT_HEIGHT + 1.7, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_look, "rotation:y", _look.rotation.y + TAU * 2.0, 0.9)
	tween.tween_property(_look, "scale", Vector3.ONE * 1.45, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_look, "scale", Vector3.ONE * 0.01, 0.25).set_delay(0.7)
	tween.chain().tween_callback(queue_free)


func _build_sparkles() -> void:
	_sparkles = CPUParticles3D.new()
	_sparkles.mesh = _spark()
	_sparkles.amount = 9
	_sparkles.lifetime = 1.3
	_sparkles.position.y = FLOAT_HEIGHT
	_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparkles.emission_sphere_radius = 0.75
	_sparkles.direction = Vector3.UP
	_sparkles.spread = 35.0
	_sparkles.gravity = Vector3.ZERO
	_sparkles.initial_velocity_min = 0.35
	_sparkles.initial_velocity_max = 0.9
	var swell := Curve.new()
	swell.add_point(Vector2(0, 0))
	swell.add_point(Vector2(0.35, 1))
	swell.add_point(Vector2(1, 0))
	_sparkles.scale_amount_curve = swell
	_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparkles.visible = false
	_sparkles.emitting = false
	add_child(_sparkles)


static func _spark() -> Mesh:
	if _spark_mesh == null:
		var ball := Parts.ball(0.07, 4)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.95, 0.6)
		ball.material = mat
		_spark_mesh = ball
	return _spark_mesh


static func _ghost_look() -> ShaderMaterial:
	if _ghost_material == null:
		_ghost_material = ShaderMaterial.new()
		_ghost_material.shader = Shader.new()
		_ghost_material.shader.code = GHOST_SHADER
	return _ghost_material


## A quiet chord that swells and fades. Every tone fits a whole number of times into the loop.
static func _hum_sound() -> AudioStreamWAV:
	if _hum_stream:
		return _hum_stream
	var count := HUM_RATE * HUM_SECONDS
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := TAU * i / float(HUM_RATE)
		var value := sin(t * 330.0) * 0.4 + sin(t * 495.0) * 0.25 + sin(t * 660.5) * 0.2
		data.encode_s16(i * 2, int(value * (0.65 + 0.35 * sin(t * 1.5)) * 24000.0))
	_hum_stream = AudioStreamWAV.new()
	_hum_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_hum_stream.mix_rate = HUM_RATE
	_hum_stream.data = data
	_hum_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_hum_stream.loop_end = count
	return _hum_stream
