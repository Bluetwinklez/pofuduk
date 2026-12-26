extends Node3D
## Wide soft mushroom that throws the player up on every landing: low by itself, high while the
## jump button is held (or pressed just after the bounce). A tilted one also throws forward.
## The node stands at the centre of the cap's top.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const LOW_HEIGHT := 2.5
const HIGH_HEIGHT := 5.0
## The player's gravity while rising (player.gd).
const RISE_GRAVITY := 29.5
const TILT := deg_to_rad(13.0)
const PUSH := 6.0
## Pressing jump this long after a low bounce still makes it a high one.
const LATE_PRESS := 0.16
## Height of the dome for radius 1 in the model, and how much it is flattened.
const DOME := 0.42
const FLATTEN := 0.75
const REST := 0.2

var radius := 2.0
## Direction a tilted cap throws in; zero for a flat one.
var push := Vector3.ZERO
## Length of the stem below the cap; 0 for one that sits on the ground.
var stem_length := 0.0
var bounces := 0
var last_was_high := false

var _rider: CharacterBody3D
var _rest := 0.0
var _late := 0.0
var _look: Node3D


## Call before adding to the tree. `top` is the centre of the cap's surface.
func setup(top: Vector3, wide: float, direction := Vector3.ZERO, stem := 0.0) -> void:
	position = top
	radius = wide
	push = direction.normalized()
	stem_length = stem


static func speed_for(height: float) -> float:
	return sqrt(2.0 * RISE_GRAVITY * height) + RISE_GRAVITY * 0.5 / 60.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tilted := Node3D.new()
	tilted.name = "Tilted"
	if push != Vector3.ZERO:
		tilted.basis = Basis(Vector3.UP.cross(push).normalized(), TILT)
	add_child(tilted)
	_build_solid(tilted)
	_build_zone(tilted)
	_look = Node3D.new()
	_look.position.y = -dome_height()
	tilted.add_child(_look)
	_build_visual()
	set_physics_process(false)


func dome_height() -> float:
	return DOME * radius * FLATTEN


func _build_solid(parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Game.WORLD
	body.collision_mask = 0
	var points := PackedVector3Array()
	# Outline of the dome: share of the radius, share of the dome height.
	for ring: Vector2 in [Vector2(0.95, 0.0), Vector2(0.93, 0.35), Vector2(0.66, 0.80), Vector2(0.30, 0.98)]:
		for i in 14:
			var angle := TAU * i / 14.0
			points.append(Vector3(sin(angle) * ring.x * radius, (ring.y - 1.0) * dome_height(), cos(angle) * ring.x * radius))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var node := CollisionShape3D.new()
	node.shape = shape
	body.add_child(node)
	parent.add_child(body)


func _build_zone(parent: Node3D) -> void:
	var zone := Area3D.new()
	zone.name = "Bounce"
	zone.collision_layer = Game.TRIGGER
	zone.collision_mask = Game.PLAYER
	zone.monitorable = false
	var shape := CylinderShape3D.new()
	shape.radius = radius * 0.86
	shape.height = dome_height() + 0.12
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = 0.12 - shape.height * 0.5
	zone.add_child(node)
	zone.body_entered.connect(_on_entered)
	zone.body_exited.connect(_on_exited)
	parent.add_child(zone)


func _build_visual() -> void:
	var cap := MeshInstance3D.new()
	cap.mesh = ForestParts.model_mesh("forest_bounce")
	cap.scale = Vector3(radius, radius * FLATTEN, radius)
	_look.add_child(cap)
	if stem_length > 0.0:
		var stem := MeshInstance3D.new()
		stem.mesh = Parts.merge(ForestParts.stem_pieces(Vector3.DOWN * 0.1, 0.42, stem_length))
		stem.position.y = -dome_height()
		stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stem)


func _on_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.has_method("launch"):
		_rider = body
		set_physics_process(true)
		_try_bounce()


func _on_exited(body: Node3D) -> void:
	# The physics loop goes on until the late press window is over.
	if body == _rider:
		_rider = null


func _physics_process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	if _late > 0.0:
		_late -= delta
		if Input.is_action_just_pressed("jump") and is_instance_valid(Game.player):
			_late = 0.0
			last_was_high = true
			Game.player.velocity.y += speed_for(HIGH_HEIGHT) - speed_for(LOW_HEIGHT)
			Sfx.play(&"spring", 1.25)
	if is_instance_valid(_rider):
		_try_bounce()
	elif _rest <= 0.0 and _late <= 0.0:
		set_physics_process(false)


func _try_bounce() -> void:
	if _rest > 0.0 or _rider.velocity.y > 0.5 or not Game.is_playing():
		return
	# A ground pound counts as a held button.
	var high: bool = Input.is_action_pressed("jump") or _rider.is_pounding()
	var flat := Vector3(_rider.velocity.x, 0, _rider.velocity.z).limit_length(7.0)
	if push != Vector3.ZERO:
		flat = push * PUSH
	_rider.launch(flat + Vector3.UP * speed_for(HIGH_HEIGHT if high else LOW_HEIGHT))
	bounces += 1
	last_was_high = high
	_rest = REST
	_late = 0.0 if high else LATE_PRESS
	Sfx.play(&"spring", 1.25 if high else 1.0)
	_wobble(high)


func _wobble(high: bool) -> void:
	_look.scale = Vector3(1.22, 0.45, 1.22) if high else Vector3(1.12, 0.65, 1.12)
	var tween := create_tween()
	tween.tween_property(_look, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if high:
		Parts.puff(self, global_position, Color(1.0, 0.86, 0.45), 8, 4.0)
