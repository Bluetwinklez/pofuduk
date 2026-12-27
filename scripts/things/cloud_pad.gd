extends AnimatableBody3D
## Soft cloud that sinks under the player, waits a moment and throws them up. By itself it throws
## LOW_THROW high; a jump pressed while it is deep down (the golden ring is lit) throws HIGH_THROW
## high. A jump before that is only an ordinary jump. The node rests at the centre of its top.

const Parts := preload("res://scripts/level_parts.gd")
const SkyParts := preload("res://scripts/levels/parts_sky.gd")
const Calm := preload("res://scripts/motion.gd")
const LOW_THROW := 4.2
const HIGH_THROW := 7.5
const DEPTH := 1.0
const SINK_TIME := 0.5
const HOLD_TIME := 0.35
## From this share of the depth on, a jump is a high one.
const DEEP := 0.7
## Pressing jump this long after the cloud threw the player still counts.
const LATE_PRESS := 0.16
const RETURN_TIME := 0.4
const THICKNESS := 0.8
## The player's gravity while rising (player.gd).
const RISE_GRAVITY := 29.5

enum Phase { REST, SINK, RETURN }

static var _mesh: ArrayMesh
static var _ring: Mesh

var radius := 1.8
var phase: int = Phase.REST
var throws := 0
var high_throws := 0

var _home := Vector3.ZERO
var _depth := 0.0
var _time := 0.0
var _late := 0.0
var _was_on := false
var _look: Node3D
var _glow: MeshInstance3D


## Call before adding to the tree. `top` is the centre of the cloud's top at rest.
func setup(top: Vector3, wide := 1.8) -> void:
	position = top
	radius = wide


## Start speed that carries the feet `rise` metres up.
static func speed_for(rise: float) -> float:
	return sqrt(2.0 * RISE_GRAVITY * maxf(rise, 0.1)) + RISE_GRAVITY * 0.5 / 60.0


func is_deep() -> bool:
	return phase == Phase.SINK and _depth >= DEPTH * DEEP


func _ready() -> void:
	_home = position
	collision_layer = Game.WORLD
	collision_mask = 0
	sync_to_physics = true
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = THICKNESS
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = -THICKNESS * 0.5
	add_child(node)
	_look = Node3D.new()
	_look.name = "Look"
	add_child(_look)
	if _mesh == null:
		_mesh = SkyParts.pad_mesh()
		_ring = SkyParts.pad_ring()
	var puffs := MeshInstance3D.new()
	puffs.mesh = _mesh
	puffs.scale = Vector3(radius, 1.0, radius)
	_look.add_child(puffs)
	_glow = MeshInstance3D.new()
	_glow.mesh = _ring
	_glow.scale = Vector3(radius, 1.0, radius)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	_look.add_child(_glow)


func _physics_process(delta: float) -> void:
	var rider := Game.player as CharacterBody3D if is_instance_valid(Game.player) else null
	var on := rider != null and _stands_on(rider)
	if _late > 0.0:
		_late -= delta
		if rider != null and Input.is_action_just_pressed("jump") and rider.velocity.y > 5.0:
			_late = 0.0
			_throw(rider, true)
	match phase:
		Phase.SINK:
			if on:
				_time += delta
				if rider.is_pounding():
					_time = maxf(_time, SINK_TIME)
				if _time >= SINK_TIME + HOLD_TIME:
					_throw(rider, false)
					_late = LATE_PRESS
			elif rider != null and _was_on and rider.velocity.y > 5.0 and is_deep():
				# The player has just jumped off by itself: make it the high throw.
				_throw(rider, true)
			else:
				_return()
			if phase == Phase.SINK:
				var share := 1.0 - minf(_time / SINK_TIME, 1.0)
				_depth = DEPTH * (1.0 - share * share)
		_:
			_depth = move_toward(_depth, 0.0, DEPTH / RETURN_TIME * delta)
			if on:
				_sink()
			elif _depth == 0.0:
				phase = Phase.REST
	_was_on = on
	if _glow.visible != is_deep():
		_glow.visible = is_deep()
		if _glow.visible:
			Sfx.play(&"spring", 1.7, -14.0)
	var goal := _home + Vector3.DOWN * _depth
	if position != goal:
		position = goal


func _stands_on(rider: CharacterBody3D) -> bool:
	if not rider.is_on_floor() or not Game.is_playing():
		return false
	var offset := rider.global_position - (_home + Vector3.DOWN * _depth)
	return Vector2(offset.x, offset.z).length() < radius + 0.3 and absf(offset.y) < 0.4


func _sink() -> void:
	phase = Phase.SINK
	# Goes on from where the cloud is, also when it was on its way up.
	_time = SINK_TIME * (1.0 - sqrt(1.0 - _depth / DEPTH))
	Sfx.play(&"land", 0.7, -6.0)
	_squash(Vector3(1.10, 0.8, 1.10))


func _return() -> void:
	phase = Phase.RETURN


func _throw(rider: CharacterBody3D, high: bool) -> void:
	var flat := Vector3(rider.velocity.x, 0, rider.velocity.z).limit_length(7.0)
	var height := _home.y + (HIGH_THROW if high else LOW_THROW)
	rider.launch(flat + Vector3.UP * speed_for(height - rider.global_position.y))
	throws += 1
	if high:
		high_throws += 1
	_return()
	_squash(Vector3(0.82, 1.5, 0.82) if high else Vector3(0.9, 1.25, 0.9))
	Sfx.play(&"spring", 1.3 if high else 0.95)
	Parts.puff(get_parent(), _home, Color(1.0, 0.86, 0.45) if high else Color(1.0, 0.96, 0.97), 12 if high else 7, 5.0 if high else 3.0)


## Looks only: jumps to this shape and swings back.
func _squash(shape: Vector3) -> void:
	if Calm.reduced():
		_look.scale = Vector3.ONE
		return
	_look.scale = shape
	var tween := create_tween()
	tween.tween_property(_look, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
