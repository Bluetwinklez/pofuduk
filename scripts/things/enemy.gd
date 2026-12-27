extends CharacterBody3D
## Round beetle that walks between two points and turns at edges and walls.
## Defeated by a stomp, ground pound, roll or any attack. The spiky kind cannot be stomped.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const CoinLoot := preload("res://scripts/things/coin_loot.gd")
const BlobShadows := preload("res://scripts/things/blob_shadows.gd")
const RADIUS := 0.55
const HEIGHT := 0.9
const SPEED := 1.8
const TURN_PAUSE := 0.5
const GRAVITY := 25.0
## Beetles farther than this from the player stand still, to save time on phones.
const ACTIVE_DISTANCE := 45.0
const NOTICE_DISTANCE := 5.0
const NOTICE_RESET := 6.0
const Calm := preload("res://scripts/motion.gd")

static var _meshes := {}

## World positions of the two ends of the walk, on the ground.
var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var spiky := false
var defeated := false

var _target_b := true
var _pause := 0.0
var _walk := 0.0
var _look: MeshInstance3D
var _touching: Node3D
var _noticed := false


## Call before adding to the tree.
func setup(a: Vector3, b: Vector3, with_spikes := false) -> void:
	point_a = a
	point_b = b
	spiky = with_spikes
	position = a + Vector3.UP * 0.05


func _ready() -> void:
	collision_layer = Game.ENEMY
	collision_mask = Game.WORLD
	var node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	node.shape = shape
	node.position.y = 0.45
	add_child(node)
	_look = MeshInstance3D.new()
	_look.mesh = beetle_mesh(spiky)
	add_child(_look)
	BlobShadows.follow(self, _look, 0.95, 0.45)
	_build_touch_zone()


func _build_touch_zone() -> void:
	var zone := Area3D.new()
	zone.name = "Touch"
	zone.collision_layer = Game.TRIGGER
	zone.collision_mask = Game.PLAYER
	zone.monitorable = false
	var node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	node.shape = shape
	node.position.y = HEIGHT * 0.5
	zone.add_child(node)
	zone.body_entered.connect(_on_touch_entered)
	zone.body_exited.connect(_on_touch_exited)
	add_child(zone)


## Facing -Z. The primitives are only used when the model is missing.
static func beetle_mesh(with_spikes: bool) -> ArrayMesh:
	if not _meshes.has(with_spikes):
		var model := PlayerModel.model("spiky" if with_spikes else "beetle")
		if model:
			_meshes[with_spikes] = model
	if not _meshes.has(with_spikes):
		var pieces: Array[Array] = []
		var shell: StringName = &"red" if with_spikes else &"purple"
		pieces.append([Parts.ball(0.55, 12), shell, Parts.at(Vector3(0, 0.42, 0.05), Vector3(1, 0.8, 1.05))])
		pieces.append([Parts.ball(0.28, 8), &"dark", Parts.at(Vector3(0, 0.38, -0.5))])
		for x: float in [-1.0, 1.0]:
			pieces.append([Parts.ball(0.12, 8), &"white", Parts.at(Vector3(x * 0.15, 0.5, -0.7))])
			pieces.append([Parts.ball(0.06, 6), &"dark", Parts.at(Vector3(x * 0.15, 0.51, -0.8))])
			for z: float in [-0.25, 0.05, 0.35]:
				pieces.append([Parts.ball(0.12, 6), &"dark", Parts.at(Vector3(x * 0.45, 0.1, z))])
		if with_spikes:
			for spot: Vector3 in [Vector3(0, 0.95, 0.05), Vector3(0.3, 0.82, 0.05), Vector3(-0.3, 0.82, 0.05), Vector3(0, 0.82, 0.38), Vector3(0, 0.82, -0.25)]:
				pieces.append([Parts.cylinder(0.0, 0.12, 0.35, 6), &"white", Parts.at(spot)])
		_meshes[with_spikes] = Parts.merge(pieces)
	return _meshes[with_spikes]


func _physics_process(delta: float) -> void:
	if defeated:
		return
	if is_instance_valid(_touching):
		_check_touch(_touching)
		if defeated:
			return
	if is_instance_valid(Game.player):
		var far := Game.player.global_position.distance_squared_to(global_position)
		if far > NOTICE_RESET * NOTICE_RESET:
			_noticed = false
		elif not _noticed and far < NOTICE_DISTANCE * NOTICE_DISTANCE and Game.is_playing():
			_noticed = true
			if Game.player.has_method(&"notice_beetle"):
				Game.player.call(&"notice_beetle")
		if far > ACTIVE_DISTANCE * ACTIVE_DISTANCE:
			return
	_patrol(delta)


func _patrol(delta: float) -> void:
	var direction := Vector3.ZERO
	if _pause > 0.0:
		_pause -= delta
	else:
		var goal := point_b if _target_b else point_a
		var to_goal := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
		if to_goal.length() < 0.15:
			_turn_back()
		else:
			direction = to_goal.normalized()
			if is_on_floor() and not _ground_ahead(direction):
				_turn_back()
				direction = Vector3.ZERO
	var speed := SPEED * Game.danger_speed()
	velocity = Vector3(direction.x * speed, velocity.y - GRAVITY * delta, direction.z * speed)
	move_and_slide()
	if direction != Vector3.ZERO:
		if is_on_wall() and get_wall_normal().dot(direction) < -0.6:
			_turn_back()
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-8.0 * delta))
		_walk += delta * 12.0
	_look.rotation.z = sin(_walk) * 0.08
	_look.position.y = absf(sin(_walk)) * 0.05


func _turn_back() -> void:
	_target_b = not _target_b
	_pause = TURN_PAUSE


func _ground_ahead(direction: Vector3) -> bool:
	var from := global_position + direction * 0.8 + Vector3.UP * 0.4
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.2, Game.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _on_touch_entered(body: Node3D) -> void:
	if not body.has_method("take_hit"):
		return
	_touching = body
	_check_touch(body)


func _on_touch_exited(body: Node3D) -> void:
	if body == _touching:
		_touching = null


## Checked on entry and on every tick while the player stays inside the zone.
func _check_touch(player: Node3D) -> void:
	if defeated:
		return
	var from_above: bool = player.velocity.y < -0.5 and player.global_position.y > global_position.y + HEIGHT * 0.5
	if player.is_pounding():
		# On a spiky beetle the landing shockwave does the work.
		if not spiky:
			player.bounce()
			_defeat()
	elif player.is_rolling() or player.get(&"attack_hit") == 3:
		# The third hit hops: a touch before it lands must not hurt the one who strikes.
		_defeat()
	elif from_above and not spiky:
		player.bounce()
		_defeat()
	else:
		player.take_hit(global_position)


func hit(from: Node3D, kind: StringName) -> void:
	_defeat(kind == &"attack" and is_instance_valid(from) and from.get(&"attack_hit") == 3)


func _defeat(slam := false) -> void:
	if defeated:
		return
	defeated = true
	_touching = null
	set_deferred("collision_layer", 0)
	Sfx.play(&"enemy")
	if not slam:
		Haptics.tap(&"stomp")
		if Calm.shake():
			Game.shake.emit(0.15)
		Fx.hit_stop(self, 0.05)
	Fx.defeat(self, global_position + Vector3.UP * 0.4)
	CoinLoot.drop(get_parent(), global_position + Vector3.UP * 0.6, 1)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(_look, "scale", Vector3(1.4, 0.15, 1.4), 0.1)
	tween.tween_interval(0.2)
	tween.tween_property(_look, "scale", Vector3.ONE * 0.05, 0.12)
	tween.tween_callback(queue_free)
