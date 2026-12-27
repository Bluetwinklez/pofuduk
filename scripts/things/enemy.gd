extends CharacterBody3D
## Round beetle that roams round its home (the spiked kind walks a straight line) and turns at
## edges, walls and keep-outs (things/enemy_roam.gd). It looks at a near player but never chases.
## Defeated by a stomp, ground pound, roll or any attack. The spiky kind cannot be stomped.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const CoinLoot := preload("res://scripts/things/coin_loot.gd")
const BlobShadows := preload("res://scripts/things/blob_shadows.gd")
const Roam := preload("res://scripts/things/enemy_roam.gd")
const Calm := preload("res://scripts/motion.gd")
const RADIUS := 0.55
const HEIGHT := 0.9
const SPEED := 1.8
const ROAM_SPEED := 2.0
const REST_MIN := 0.3
const REST_MAX := 1.2
## Tries for a new goal before the beetle falls back on an end of its old walk.
const GOAL_TRIES := 12
const GOAL_MIN := 1.5
## A roaming beetle checks this far ahead, again after every PROBE_EVERY metres.
const LOOK_AHEAD := 0.3
const PROBE_EVERY := 0.15
## Samples of a possible new way looked at in one tick.
const WAY_SAMPLES := 4
const NOTICE_RANGE := 5.0
const FORGET_RANGE := 7.0
const NOTICE_TIME := 0.8
const NOTICE_HOP := 0.2
const PLAY_HOP := 0.35
const TURN_PAUSE := 0.5
const GRAVITY := 25.0
## Beetles farther than this from the player stand still, to save time on phones.
const ACTIVE_DISTANCE := 45.0

enum State { WALK, PAUSE, NOTICE }
const ROOM_DEFEATED := 1
const ROOM_NOTICING := 2
const ROOM_HOP := 4
const ROOM_MOVING := 8

static var _meshes := {}

## World positions of the two ends of the walk, on the ground.
var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var spiky := false
var defeated := false
## With position and heading (rotation.y) this is all that moves a beetle; see place().
var state := State.WALK
var goal := Vector3.ZERO

var _has_goal := false
var _started := false
var _home: Array = []
var _rng := RandomNumberGenerator.new()
var _tries := 0
var _way: Roam.Way
var _probed := Vector3.INF
var _clock := 0.0
var _hop := 0.0
var _hop_time := 1.0
var _hop_height := 0.0
var _next_hop := 5.0
var _noticed := false
var _target_b := true
var _pause := 0.0
var _walk := 0.0
var _look: MeshInstance3D
var _touching: Node3D
var room_stomp: Callable
var _room_puppet := false
var _room_target := Vector3.ZERO
var _room_move := false
var _room_positioned := false
var _room_local_defeat := false
var _prediction_until := 0
var _room_hop_flag := false


## Call before adding to the tree.
func setup(a: Vector3, b: Vector3, with_spikes := false) -> void:
	point_a = a
	point_b = b
	spiky = with_spikes
	position = a + Vector3.UP * 0.05


## Puts the beetle somewhere from outside; it chooses its next goal from there.
func place(at: Vector3, heading: float, new_state := State.PAUSE) -> void:
	global_position = at
	rotation.y = heading
	velocity = Vector3.ZERO
	state = new_state
	_has_goal = false
	_started = true
	_way = null
	_probed = Vector3.INF
	_tries = 0
	_pause = TURN_PAUSE
	reset_physics_interpolation()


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
	if defeated or _prediction_until > 0:
		return
	if is_instance_valid(_touching):
		_check_touch(_touching)
		if defeated:
			return
	if _room_puppet:
		_move_puppet(delta)
		return
	if is_instance_valid(Game.player) and Game.player.global_position.distance_squared_to(global_position) > ACTIVE_DISTANCE * ACTIVE_DISTANCE:
		return
	_patrol(delta)


func _patrol(delta: float) -> void:
	if not _started:
		_start()
	_clock += delta
	_notice()
	var direction := Vector3.ZERO
	match state:
		State.NOTICE:
			_pause -= delta
			_face(Game.player.global_position - global_position if is_instance_valid(Game.player) else Vector3.ZERO, delta)
			if _pause <= 0.0:
				state = State.WALK if _has_goal else State.PAUSE
		State.PAUSE:
			_pause -= delta
			if not _has_goal and is_on_floor():
				_pick_goal()
			if _pause <= 0.0 and _has_goal:
				state = State.WALK
		State.WALK:
			var to_goal := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
			if not _has_goal:
				state = State.PAUSE
			elif to_goal.length() < 0.15:
				if _roams():
					_rest(_rng.randf_range(REST_MIN, REST_MAX))
				else:
					_turn_back()
			else:
				direction = to_goal.normalized()
				if is_on_floor() and (not _roams() or _probed.distance_to(global_position) > PROBE_EVERY):
					if _may_step(direction):
						_probed = global_position
					else:
						_turn_back()
						direction = Vector3.ZERO
	var speed := (ROAM_SPEED if _roams() else SPEED) * Game.danger_speed()
	velocity = Vector3(direction.x * speed, velocity.y - GRAVITY * delta, direction.z * speed)
	move_and_slide()
	if direction != Vector3.ZERO:
		if is_on_wall() and get_wall_normal().dot(direction) < -0.6:
			_turn_back()
		_face(direction, delta)
	_animate(delta, speed if direction != Vector3.ZERO else 0.0)


## Late, not in setup(): the level is complete now.
func _start() -> void:
	_started = true
	var index := String(name).to_int()
	_rng.seed = 7919 * (index + 1)
	_next_hop = _rng.randf_range(4.0, 7.0)
	_home = Roam.home(point_a, point_b, spiky, Game.level_id(), index)
	goal = point_b
	_has_goal = true


func _roams() -> bool:
	return _home[1] > 0.0


func _low() -> float:
	return minf(point_a.y, point_b.y)


func _high() -> float:
	return maxf(point_a.y, point_b.y)


func _face(direction: Vector3, delta: float) -> void:
	if direction.x != 0.0 or direction.z != 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-8.0 * delta))


func _rest(seconds: float) -> void:
	state = State.PAUSE
	_pause = seconds
	_has_goal = false
	_tries = 0
	_way = null
	_probed = Vector3.INF


## A few samples a tick, so the ground probes are spread over the pause.
func _pick_goal() -> void:
	if not _roams():
		goal = point_b if _target_b else point_a
		_has_goal = true
		return
	if _way == null:
		_tries += 1
		if _tries > GOAL_TRIES:
			# Nowhere to go by chance: an end of the old walk, as far as the ground allows.
			_target_b = not _target_b
			goal = point_b if _target_b else point_a
			_has_goal = true
			return
		var angle := _rng.randf() * TAU
		var far: float = _home[1] * sqrt(_rng.randf())
		var middle: Vector3 = _home[0]
		var want := Vector3(middle.x + cos(angle) * far, global_position.y, middle.z + sin(angle) * far)
		_way = Roam.Way.new(Roam.keep_out(get_parent()), global_position, want)
	if _way.look(get_world_3d().direct_space_state, Roam.keep_out(get_parent()), _low(), _high(), WAY_SAMPLES):
		var spot := _way.spot
		_way = null
		if Vector2(spot.x - global_position.x, spot.z - global_position.z).length() >= GOAL_MIN:
			goal = spot
			_has_goal = true


## True when the next bit of the way may be walked. The straight walk keeps its old edge rule.
func _may_step(direction: Vector3) -> bool:
	if not _roams():
		return _ground_ahead(direction)
	var space := get_world_3d().direct_space_state
	var next := global_position + direction * LOOK_AHEAD
	if not Roam.ground(space, next, _low(), _high()):
		return false
	if Roam.clear(space, next, _low(), _high()):
		var out := Roam.keep_out(get_parent())
		return not Roam.kept_out(out, next) or Roam.kept_out(out, global_position)
	# Already in a tight place (put there, or an old walk beside a wall): only the edge rule.
	return not Roam.clear(space, global_position, _low(), _high()) and _ground_ahead(direction)


func _notice() -> void:
	if not is_instance_valid(Game.player) or not Game.player.is_inside_tree():
		return
	var to := Game.player.global_position - global_position
	var far := Vector2(to.x, to.z).length()
	if far > FORGET_RANGE:
		_noticed = false
	elif far < NOTICE_RANGE and absf(to.y) < 2.5 and not _noticed:
		_noticed = true
		_start_hop(NOTICE_HOP, 0.3)
		if Game.is_playing() and Game.player.has_method(&"notice_beetle"):
			Game.player.call(&"notice_beetle")
		# The spiked kind is a timing hazard: it hops but does not stop.
		if _roams():
			state = State.NOTICE
			_pause = NOTICE_TIME


func _start_hop(seconds: float, height: float) -> void:
	_hop_time = seconds
	_hop = seconds
	_hop_height = 0.0 if Calm.reduced() else height


## Looks only: waddle while walking, breathing and looking round while resting, a hop now and then.
func _animate(delta: float, speed: float) -> void:
	_walk += delta * speed * 6.5
	if not _room_puppet:
		_next_hop -= delta
		if _next_hop <= 0.0:
			_next_hop = _rng.randf_range(4.0, 7.0)
			_start_hop(PLAY_HOP, 0.22)
	var moving := speed > 0.0
	var calm := 0.4 if Calm.reduced() else 1.0
	var blend := 1.0 - exp(-10.0 * delta)
	var turn := sin(_clock * 3.2 + float(_rng.seed % 7)) * 0.55 * calm if state == State.PAUSE else 0.0
	_look.rotation.y = lerpf(_look.rotation.y, turn, blend)
	_look.rotation.z = sin(_walk) * 0.12 * calm if moving else lerpf(_look.rotation.z, 0.0, blend)
	_look.rotation.x = lerpf(_look.rotation.x, -0.08 * calm if moving else 0.0, blend)
	var lift := absf(sin(_walk)) * 0.07 * calm if moving else 0.0
	var stretch := sin(_walk * 2.0) * 0.05 if moving else sin(_clock * 4.0) * 0.035
	if _hop > 0.0:
		_hop = maxf(_hop - delta, 0.0)
		var up := sin(PI * (1.0 - _hop / _hop_time))
		lift += up * _hop_height
		stretch += up * _hop_height * 0.6
	_look.position.y = lift
	# Width stays: the contact spot on the ground follows it.
	_look.scale = Vector3(1.0, 1.0 + stretch * calm, 1.0)


## Gives the goal up: the old walk turns round, a roaming beetle chooses anew.
func _turn_back() -> void:
	_target_b = not _target_b
	_rest(TURN_PAUSE)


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
	if defeated or _prediction_until > 0:
		return
	var from_above: bool = player.velocity.y < -0.5 and player.global_position.y > global_position.y + HEIGHT * 0.5
	if player.is_pounding():
		# On a spiky beetle the landing shockwave does the work.
		if not spiky:
			_defeat()
			player.bounce()
	elif player.is_rolling() or player.get(&"attack_hit") == 3:
		# The third hit hops: a touch before it lands must not hurt the one who strikes.
		_defeat()
	elif from_above and not spiky:
		_defeat()
		player.bounce()
	else:
		player.take_hit(global_position)


func hit(from: Node3D, kind: StringName) -> void:
	_defeat(kind == &"attack" and is_instance_valid(from) and from.get(&"attack_hit") == 3)


func _defeat(slam := false) -> void:
	if defeated or _prediction_until > 0:
		return
	var keep := bool(room_stomp.call()) if room_stomp.is_valid() else false
	if keep and not Game.net.is_host():
		# Give immediate feedback while the host checks the contact. No loot yet.
		_prediction_until = Time.get_ticks_msec() + 1250
		collision_layer = 0
		_look.hide()
		Sfx.play(&"enemy")
		Fx.defeat(self, global_position + Vector3.UP * 0.4)
		return
	_room_local_defeat = keep
	defeated = true
	_touching = null
	_look.rotation = Vector3.ZERO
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
	tween.tween_callback(_finish_defeat if keep else queue_free)


func _finish_defeat() -> void:
	if _room_local_defeat:
		_look.hide()
	else:
		queue_free()


func room_record(id: int) -> Dictionary:
	var flags := ROOM_DEFEATED if defeated else 0
	if not defeated:
		if state == State.NOTICE:
			flags |= ROOM_NOTICING
		if _hop > 0.0:
			flags |= ROOM_HOP
		if Vector2(velocity.x, velocity.z).length_squared() > 0.05:
			flags |= ROOM_MOVING
	return {"id": id, "state": flags, "xz": Vector2(global_position.x, global_position.z)}


func apply_room_record(record: Dictionary) -> void:
	_room_puppet = true
	if _prediction_until > 0 and Time.get_ticks_msec() >= _prediction_until:
		_cancel_prediction()
	if record.is_empty() or defeated:
		return
	var flags: int = record.state
	if flags & ROOM_DEFEATED:
		room_defeat()
		return
	var xz: Vector2 = record.xz
	var target := Vector3(xz.x, global_position.y, xz.y)
	if not _room_positioned or target != Vector3(_room_target.x, global_position.y, _room_target.z):
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(xz.x, _high() + 2.0, xz.y), Vector3(xz.x, _low() - 2.0, xz.y), Game.WORLD)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not floor_hit.is_empty():
			target.y = (floor_hit.position as Vector3).y
		_room_target = target
		if not _room_positioned:
			global_position = target
			reset_physics_interpolation()
			_room_positioned = true
	_room_move = bool(flags & ROOM_MOVING)
	state = State.NOTICE if flags & ROOM_NOTICING else (State.WALK if _room_move else State.PAUSE)
	var hopping := bool(flags & ROOM_HOP)
	if hopping and not _room_hop_flag:
		_start_hop(PLAY_HOP, 0.22)
	_room_hop_flag = hopping


func _move_puppet(delta: float) -> void:
	if not _room_positioned:
		return
	var to := _room_target - global_position
	global_position = global_position.lerp(_room_target, 1.0 - exp(-12.0 * delta))
	if to.length_squared() > 0.0025:
		_face(to, delta)
	_clock += delta
	_animate(delta, ROAM_SPEED if _room_move else 0.0)


func take_room_authority(record: Dictionary) -> void:
	_cancel_prediction()
	if not record.is_empty() and not _room_positioned:
		apply_room_record(record)
	if _room_puppet and not defeated:
		var at := global_position
		var last_state := state
		_start()
		place(at, rotation.y, last_state)
	_room_puppet = false
	_room_positioned = false


func room_defeat() -> void:
	_prediction_until = 0
	if defeated:
		return
	defeated = true
	_touching = null
	collision_layer = 0
	_look.hide()


func confirm_room_defeat(reward: bool) -> void:
	room_defeat()
	if reward and not _room_local_defeat:
		_room_local_defeat = true
		CoinLoot.drop(get_parent(), global_position + Vector3.UP * 0.6, 1)


func _cancel_prediction() -> void:
	if _prediction_until > 0:
		_prediction_until = 0
		collision_layer = Game.ENEMY
		_look.show()


func suspend_room_beetle() -> void:
	if _room_puppet:
		take_room_authority({})


func leave_room_beetle(owned_defeat: bool) -> void:
	_cancel_prediction()
	room_stomp = Callable()
	_room_puppet = false
	_room_positioned = false
	if owned_defeat:
		_room_local_defeat = false
		queue_free()
		return
	if defeated:
		defeated = false
		collision_layer = Game.ENEMY
		_look.show()
	if not _started:
		_start()
	place(global_position, rotation.y)
