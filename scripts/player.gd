extends CharacterBody3D
## The player's animal: movement, attacks, damage and the procedural animation of its model.
## Reads only the input actions, relative to the active camera. Origin is at the feet.

## A landing, 0 (light) to 1 (longest fall); a ground pound sends more. The camera dips a little.
signal impact(power: float)

const PlayerModel := preload("res://scripts/player_model.gd")
const ModelFace := preload("res://scripts/model_face.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Motion := preload("res://scripts/limb_motion.gd")
const AttackPose := preload("res://scripts/things/attack_pose.gd")
const LandingRing := preload("res://scripts/landing_ring.gd")
const WearTrail := preload("res://scripts/things/wear_trail.gd")
var _wear_trail: WearTrail

# Ground and air movement
const RUN_SPEED := 7.0
const STICK_GAIN := 1.12  ## full speed is reached a little before the edge of the stick
const GROUND_ACCEL := 65.0
const GROUND_DECEL := 55.0
const AIR_ACCEL := 45.0
const AIR_DECEL := 25.0
const GLIDE_DECEL := 4.0  ## no input after a wall jump or spring: keep the momentum
const OVERSPEED_DECEL := 14.0
const TURN_RATE := 16.0
const ICE_GROUP := &"ice"  ## floors in this group are slippery
const ICE_ACCEL := 0.28  ## share of the normal grip when steering
const ICE_DECEL := 0.13  ## share of the normal grip when letting go

# Jump
const GRAVITY_UP := 29.5
const GRAVITY_DOWN := 36.0
const MAX_FALL := 22.0
const JUMP_HEIGHT := 2.6
const TAP_HEIGHT := 1.1
const SUPER_JUMP_HEIGHT := 4.0
const JUMP_MAX_SPEED := 8.5  ## horizontal speed kept when jumping out of a roll or slide
const COYOTE_TIME := 0.12
const BUFFER_TIME := 0.12
const APEX_SPEED := 2.3  ## slower than this up or down, a held jump floats a little
const APEX_GRAVITY := 0.5  ## share of the gravity while it floats
const CORNER_SLIP := 0.25  ## the head may clip a ceiling edge by this much and still pass it
const EDGE_STEP := 0.2  ## the feet may miss a ledge by this much and still get on it

# Attacks
const ATTACK_TIME := 0.32
const ATTACK_LUNGE := 9.0
const ATTACK_HIT_FROM := 0.02
const ATTACK_HIT_TO := 0.24
const CHAIN_WINDOW := 0.45
const ATTACK_LENGTHS := [ATTACK_TIME, 0.30, 0.42]
const ATTACK_WINDOWS := [Vector2(ATTACK_HIT_FROM, ATTACK_HIT_TO), Vector2(0.08, 0.22), Vector2(0.26, 0.35)]
const ATTACK_SPEEDS := [ATTACK_LUNGE, 5.0, 6.0]
const ATTACK_PITCHES := [1.0, 1.12, 1.26]
const SLAM_LIFT_AT := 0.04
const SLAM_HOP_TIME := 0.28
const SLAM_HOP_HEIGHT := 0.6
const SLAM_GRAVITY := 8.0 * SLAM_HOP_HEIGHT / (SLAM_HOP_TIME * SLAM_HOP_TIME)
const ATTACK_EDGE_MARGIN := 0.14
const ATTACK_EDGE_DROP := 0.30
const DIVE_SPEED := 12.0
const DIVE_LIFT := 4.0
const DIVE_BURST_TIME := 0.25
const DIVES_PER_JUMP := 1
const SLIDE_TIME := 0.35
const SLIDE_DECEL := 26.0
const ROLL_SPEED := 11.0
const ROLL_TIME := 0.5
const ROLL_COOLDOWN := 0.2
const CRAWL_SPEED := 4.0
const POUND_HANG_TIME := 0.18
const POUND_SPEED := 24.0
const POUND_RADIUS := 1.8
const POUND_LOCK_TIME := 0.12
const SUPER_JUMP_WINDOW := 0.2

# Walls and ledges
const WALL_MAX_NORMAL_Y := 0.342  ## cos(70 degrees)
const WALL_SLIDE_SPEED := 2.5
const WALL_JUMP_HEIGHT := 2.2
const WALL_JUMP_PUSH := 6.5
const WALL_STEER_LOCK := 0.22
const WALL_COYOTE := 0.12
const LEDGE_MIN := 0.9  ## height of a reachable edge above the feet
const LEDGE_MAX := 1.7
const LEDGE_HANG := 1.15  ## the feet hang this far below the edge
const LEDGE_MAX_RISE := 3.0
const LEDGE_FLOOR := 0.6  ## no hanging with the floor this near under the feet (a cage on a terrace)
const LEDGE_COOLDOWN := 0.3
const CLIMB_TIME := 0.28

# Damage
const INVULNERABLE_TIME := 1.2
const RESPAWN_GRACE := 1.0
const HIT_GRACE := 0.2  ## touching an enemy that was just hit does not hurt
const HURT_TIME := 0.32
const KNOCKBACK := 7.0
const KNOCKBACK_UP := 6.0

# Body
const RADIUS := 0.4
const HEIGHT := 1.1
const LOW_HEIGHT := 0.6
const SHADOW_RANGE := 14.0

# Look only: nothing here moves the body
const SQUASH_HZ := 4.4
const SQUASH_DAMP := 0.42
const SQUASH_MIN := -0.42
const SQUASH_MAX := 0.38
const FLIGHT_STRETCH := 0.2  ## longer along the flight path at full fall speed
const FOOT_REACH := 0.26  ## a planted foot goes from this far ahead to this far behind
const FOOT_LIFT := 0.17
const STEP_SOUND_DB := -21.0
const TURN_SQUASH_PAUSE := 0.3
# Blades of the propeller hat, radians a second
const BLADES_IDLE := 2.5
const BLADES_RUN := 14.0
const BLADES_AIR := 22.0
const BLADES_PICKUP := 40.0  ## how fast they speed up and run down
const HURT_STOP := 0.07  ## seconds
const FLASH_TIME := 0.07
const Calm := preload("res://scripts/motion.gd")

enum Move { NORMAL, ATTACK, DIVE, SLIDE, ROLL, POUND_HANG, POUND_FALL, POUND_LAND, HURT, LEDGE, CLIMB }

var move: int = Move.NORMAL
## Current STRIKE variation (1..3), or 0 outside Move.ATTACK.
var attack_hit := 0

var _chain_left := 0.0
var _chain_hit := 0
var _chain_queued := false
var _slam_hopping := false
var _slam_lifted := false
var _slam_landed := false
var _slam_floor_y := 0.0
var _attack_floor := RayCast3D.new()
var _hit_query := PhysicsShapeQueryParameters3D.new()
var _coin_times := Vector4(-INF, -INF, -INF, -INF)
var _coins_seen := 0
var _coin_happy_until := 0.0
var _dizzy_at := 0.0

var _move_time := 0.0
var _grounded := false
var _on_ice := false
var _below := {}  ## the last look straight down, see ground_below
var _force_air := false  ## set by bounce, launch and knockback until the next move
var _splashed := false
var _heading := Vector3.FORWARD
var _carry := Vector3.ZERO  ## platform speed kept while in the air
var _glide := false

var _coyote := 0.0
var _jump_buffer := 0.0
var _attack_buffer := 0.0
var _roll_buffer := 0.0
var _jump_cut := false  ## releasing jump may still shorten this jump
var _jump_from := 0.0
var _can_float := false  ## an ordinary jump, not yet landed
var _super_window := 0.0
var _dives := DIVES_PER_JUMP
var _roll_cooldown := 0.0

var _wall_normal := Vector3.ZERO
var _wall_time := 0.0
var _wall_sliding := false
var _steer_lock := 0.0
var _ledge_cooldown := 0.0
var _ledge_body: Node3D
var _ledge_hang := Vector3.ZERO  ## in the ledge body's space
var _ledge_top := Vector3.ZERO
var _ledge_forward := Vector3.ZERO

var _invulnerable := 0.0
var _hit_grace := 0.0
var _hit_ids := {}
var _friends := 0

var _collider: CollisionShape3D
var _tall := CapsuleShape3D.new()
var _low := SphereShape3D.new()
var _headroom := CapsuleShape3D.new()
var _hit_sphere := SphereShape3D.new()

# Visual
var _visual: Node3D  ## squash and stretch, origin at the feet
var _spin: Node3D  ## lean and rolling, origin at the middle of the body
var _model: ModelFace
var _rest := {}
var _squash := 0.0  ## positive is tall and thin
var _squash_speed := 0.0
var _flight := Vector3.ZERO  ## direction and amount of the stretch in flight, in the body's space
var _cycle := 0.0  ## gait: one whole number is one step of each foot
var _footfalls := 0
var _foot_l := Vector3.ZERO  ## x: tilt, y: height, z: forward and back
var _foot_r := Vector3.ZERO
var _yaw_rate := 0.0
var _head_lead := 0.0
var _bank := 0.0
var _idle := 0.0
var _turn_pause := 0.0
var _limbs: Array[Motion.Limb] = []
var _cape: Motion.Limb  ## or null
var _cape_rest := Transform3D.IDENTITY
var _hat: Motion.Limb  ## or null
var _blades: Node3D  ## of the propeller hat, or null
var _blade_angle := 0.0
var _blade_rate := BLADES_IDLE
var _drive := Motion.Drive.new()
var _attack_poses: Array
var _flash := 0.0
var _tint: StandardMaterial3D  ## the soft hurt tint of reduced motion
var _tinted: Array[MeshInstance3D] = []
var _flash_kept := {}  ## mesh node -> its own material override
var _clock := 0.0
var _shadow: MeshInstance3D
var _shadow_material: StandardMaterial3D
var _trail: CPUParticles3D

static var _flash_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("player")
	Game.player = self
	collision_layer = Game.PLAYER
	collision_mask = Game.WORLD
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	platform_floor_layers = Game.WORLD
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_UPWARD_VELOCITY
	_attack_floor.collision_mask = Game.WORLD
	_attack_floor.enabled = false
	_attack_floor.target_position = Vector3.DOWN * (0.35 + ATTACK_EDGE_DROP)
	add_child(_attack_floor)
	_hit_query.shape = _hit_sphere
	_hit_query.collision_mask = Game.ENEMY | Game.HITTABLE
	_hit_query.collide_with_areas = true
	_build_body()
	_build_visual()
	_build_shadow()
	_build_dust()
	_wear_trail = WearTrail.new()
	_wear_trail.top_level = true
	add_child(_wear_trail)
	_wear_trail.global_transform = Transform3D.IDENTITY
	add_child(LandingRing.new())
	_rebuild_model(Game.character_id())
	Game.character_changed.connect(_rebuild_model)
	Game.hat_changed.connect(func(_hat: String) -> void: _rebuild_model(Game.character_id()))
	Game.respawn_requested.connect(_respawn)
	Game.state_changed.connect(_on_state_changed)
	Game.friends_changed.connect(_on_friends_changed)
	Game.coins_changed.connect(_on_coins_changed)
	Game.checkpoint_reached.connect(func(_place: Transform3D) -> void: _show_mood(&"happy", 0.9))
	Game.treasure_collected.connect(func(_index: int, _count: int) -> void: _show_mood(&"happy", 1.0))


# --- API used by the level and the enemies ---

func take_hit(from_pos: Vector3, amount := 1) -> void:
	if not Game.world_playing() or _invulnerable > 0.0 or _hit_grace > 0.0:
		return
	_invulnerable = INVULNERABLE_TIME
	Sfx.play(&"hurt")
	Haptics.tap(&"hurt")
	Game.shake.emit(0.45)
	Fx.hurt(self, global_position + Vector3.UP * 0.7)
	_show_mood(&"hurt", 0.6)
	if not Game.damage(amount):
		return  # the last heart: Game already sent the player to the checkpoint
	var away := _flat(global_position - from_pos)
	away = away.normalized() if away.length() > 0.05 else global_basis.z
	velocity = away * KNOCKBACK + Vector3.UP * KNOCKBACK_UP
	_set_move(Move.HURT)
	_leave_ground()
	_dizzy_at = _clock + 0.6
	_squash = -0.3
	if not Calm.reduced():
		_start_flash()
	Fx.hit_stop(self, HURT_STOP)


func bounce(strength := 11.0) -> void:
	velocity.y = strength
	_set_move(Move.NORMAL)
	_leave_ground()
	_dives = DIVES_PER_JUMP
	_spring_up(0.9)
	_show_mood(&"happy", 0.8)


func launch(vel: Vector3) -> void:
	velocity = vel
	_set_move(Move.NORMAL)
	_leave_ground()
	_glide = true
	_dives = DIVES_PER_JUMP
	_spring_up(1.1)
	_show_mood(&"surprise", 0.65)


func notice_beetle() -> void:
	if Game.is_playing() and _model.mood in [&"", &"sleepy"]:
		_show_mood(&"surprise", 0.55)


func is_invulnerable() -> bool:
	return _invulnerable > 0.0


## True from the start of a ground pound until just after the landing, because enemy touch
## zones report the contact one physics frame late.
func is_pounding() -> bool:
	return move == Move.POUND_HANG or move == Move.POUND_FALL or move == Move.POUND_LAND


func is_rolling() -> bool:
	return move == Move.ROLL


func is_airborne() -> bool:
	return not _grounded and move != Move.LEDGE and move != Move.CLIMB


## The ground straight under the feet: {position, normal, height above it}. Empty over a hole
## or higher than SHADOW_RANGE.
func ground_below() -> Dictionary:
	if _below.is_empty():
		return {}
	return {"position": _below.position, "normal": _below.normal, "height": global_position.y - _below.position.y}


# --- Main loop ---

func _physics_process(delta: float) -> void:
	var last_y := global_position.y
	_move_time += delta
	_clock += delta
	_tick_timers(delta)
	var wish := _read_input()
	_grounded = is_on_floor() and not _force_air
	_force_air = false
	if _grounded:
		_coyote = COYOTE_TIME
		_carry = _flat(get_platform_velocity())

	if move == Move.LEDGE or move == Move.CLIMB:
		_update_ledge(wish)
	else:
		var attacking := move == Move.ATTACK
		_update_move(wish, delta)
		if move == Move.ATTACK or (attacking and move == Move.NORMAL and _grounded):
			_guard_attack_edge(delta)
		_apply_gravity(delta)
		_apply_body_shape()
		if not _grounded:
			_forgive(wish, delta)
		var fall_speed := -velocity.y
		move_and_slide()
		_after_move(wish, fall_speed)
		if move == Move.ATTACK and attack_hit < 3 and not is_on_floor():
			_clear_chain()

	_update_attack_face()
	_face_heading(delta)
	_animate(delta)
	_update_shadow()
	if Game.is_playing():
		var moving: bool = _flat(velocity).length_squared() > 4.0 or not is_on_floor()
		_wear_trail.sample(delta, global_position + Vector3.UP * 0.22 - _heading * 0.22,
			moving and move != Move.LEDGE and move != Move.CLIMB)
	var fell := false
	var water: float = Fx.water_at(self, global_position)
	if global_position.y >= water:
		_splashed = false
	elif is_finite(water):
		if not _splashed and ((velocity.y < 0.0 and last_y >= water)
				or (global_position.y < water - 1.0 and not is_on_floor())):
			_splashed = true
			Fx.splash(self, Vector3(global_position.x, water, global_position.z))
			Sfx.play(&"whoosh", 0.6, -8.0)
		if global_position.y < water - 1.0 and not is_on_floor():
			fell = true
			Game.fall_out()
	if not fell and global_position.y < Game.kill_y:
		Game.fall_out()


func _tick_timers(delta: float) -> void:
	_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_attack_buffer = maxf(_attack_buffer - delta, 0.0)
	_chain_left = maxf(_chain_left - delta, 0.0)
	_roll_buffer = maxf(_roll_buffer - delta, 0.0)
	_super_window = maxf(_super_window - delta, 0.0)
	_roll_cooldown = maxf(_roll_cooldown - delta, 0.0)
	_wall_time = maxf(_wall_time - delta, 0.0)
	_steer_lock = maxf(_steer_lock - delta, 0.0)
	_ledge_cooldown = maxf(_ledge_cooldown - delta, 0.0)
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_hit_grace = maxf(_hit_grace - delta, 0.0)


## Fills the press buffers and returns the wanted direction in the world, length 0..1.
func _read_input() -> Vector3:
	if not Game.is_playing():
		_clear_buffers()
		return Vector3.ZERO
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = BUFFER_TIME
	if Input.is_action_just_pressed("attack"):
		_attack_buffer = BUFFER_TIME
	if Input.is_action_just_pressed("roll"):
		_roll_buffer = BUFFER_TIME
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back", Native.move_dead_zone())
	if stick == Vector2.ZERO:
		return Vector3.ZERO
	var back := Vector3.BACK
	var camera := get_viewport().get_camera_3d()
	if camera:
		back = _flat(camera.global_basis.z)
		if back.length() < 0.1:  # looking straight down
			back = _flat(camera.global_basis.y) * -1.0
		back = back.normalized()
	var right := Vector3.UP.cross(back)
	var strength := minf(stick.length() * STICK_GAIN, 1.0)
	return (right * stick.x + back * stick.y).normalized() * strength


func _update_move(wish: Vector3, delta: float) -> void:
	match move:
		Move.NORMAL:
			_update_normal(wish, delta)
		Move.ATTACK:
			_update_attack(wish, delta)
		Move.DIVE:
			_update_dive(wish, delta)
		Move.SLIDE:
			_update_slide(wish, delta)
		Move.ROLL:
			_update_roll(wish, delta)
		Move.POUND_HANG:
			velocity = Vector3.ZERO
			if _move_time >= POUND_HANG_TIME:
				_set_move(Move.POUND_FALL)
				velocity.y = -POUND_SPEED
		Move.POUND_FALL:
			velocity = Vector3(0.0, -POUND_SPEED, 0.0)
		Move.POUND_LAND:
			velocity.x = 0.0
			velocity.z = 0.0
			if not _try_jump() and _move_time >= POUND_LOCK_TIME:
				_set_move(Move.NORMAL)
		Move.HURT:
			_steer(Vector3.ZERO, 0.0, 12.0, delta)
			if _move_time >= HURT_TIME:
				_set_move(Move.NORMAL)


func _update_normal(wish: Vector3, delta: float) -> void:
	if wish != Vector3.ZERO:
		_heading = wish.normalized()
	if _grounded:
		_notice_sharp_turn()
		_steer(wish * RUN_SPEED, GROUND_ACCEL, GROUND_DECEL, delta)
	elif _steer_lock > 0.0:
		# Just left a wall: ignore steering back into it.
		var along := wish - _wall_normal * minf(wish.dot(_wall_normal), 0.0)
		var sideways := along - _wall_normal * along.dot(_wall_normal)
		_steer(_wall_normal * WALL_JUMP_PUSH + sideways * RUN_SPEED * 0.6, AIR_ACCEL, 0.0, delta)
		_heading = _wall_normal
	else:
		_steer(_carry + wish * RUN_SPEED, AIR_ACCEL, 0.0, delta, wish == Vector3.ZERO)

	if _try_jump():
		return
	if _attack_buffer > 0.0:
		if _grounded:
			_start_attack(wish, _next_attack())
		elif _dives > 0:
			_start_dive(wish)
	elif _roll_buffer > 0.0:
		if _grounded:
			if _roll_cooldown <= 0.0:
				_start_roll(wish)
		else:
			_start_pound()


## Moves the horizontal velocity toward `goal`. Speed above the goal in the same direction
## (after a dive or a roll) fades slowly instead of being cut.
func _steer(goal: Vector3, accel: float, decel: float, delta: float, air_idle := false) -> void:
	# Only ordinary running slides. Attacks, dives and rolls keep their normal braking, and
	# speed above a run brakes normally first, so a lunge on ice does not shoot off an edge.
	if _grounded and _on_ice and move == Move.NORMAL and _flat(velocity).length() <= RUN_SPEED + 0.5:
		accel *= ICE_ACCEL
		decel *= ICE_DECEL
	var flat := _flat(velocity)
	if air_idle:
		flat = flat.move_toward(goal, (GLIDE_DECEL if _glide else AIR_DECEL) * delta)
	elif goal == Vector3.ZERO:
		flat = flat.move_toward(goal, decel * delta)
	else:
		var speed := flat.length()
		if speed > goal.length() and flat.dot(goal) > 0.0:
			var fade := OVERSPEED_DECEL * (2.0 if _grounded else 1.0)
			goal = goal.normalized() * move_toward(speed, goal.length(), fade * delta)
		flat = flat.move_toward(goal, accel * delta)
	velocity.x = flat.x
	velocity.z = flat.z


func _apply_gravity(delta: float) -> void:
	if move == Move.ATTACK and _slam_hopping:
		velocity.y -= SLAM_GRAVITY * delta
		return
	if move == Move.POUND_HANG or move == Move.POUND_FALL or (_grounded and velocity.y <= 0.0):
		return
	if _jump_cut and velocity.y > 0.0 and not Input.is_action_pressed("jump"):
		# Released early: keep just enough speed for the lowest jump.
		var left := maxf(TAP_HEIGHT - (global_position.y - _jump_from), 0.05)
		velocity.y = minf(velocity.y, _jump_speed(left))
		_jump_cut = false
	var pull := GRAVITY_UP if velocity.y > 0.0 else GRAVITY_DOWN
	if _can_float and move == Move.NORMAL and absf(velocity.y) < APEX_SPEED and Input.is_action_pressed("jump"):
		pull *= APEX_GRAVITY
	velocity.y -= pull * delta
	var limit := WALL_SLIDE_SPEED if _wall_sliding else MAX_FALL
	velocity.y = maxf(velocity.y, -limit)


## Start speed for a jump of this height, corrected for the fixed physics step.
func _jump_speed(height: float) -> float:
	return sqrt(2.0 * GRAVITY_UP * height) + GRAVITY_UP * 0.5 / Engine.physics_ticks_per_second


# --- Jumping ---

func _try_jump() -> bool:
	if _jump_buffer <= 0.0:
		return false
	if _super_window > 0.0 and _grounded:
		_jump(SUPER_JUMP_HEIGHT, false)
		Sfx.play(&"jump", 0.8)
		_puff(1.4)
		return true
	if _grounded or _coyote > 0.0:
		_jump(JUMP_HEIGHT, true)
		Sfx.play(&"jump", randf_range(0.96, 1.04))
		_puff(0.6)
		return true
	if _wall_time > 0.0:
		_wall_jump()
		return true
	return false


func _jump(height: float, can_cut: bool) -> void:
	velocity.y = _jump_speed(height)
	if can_cut:
		# A little slower at the start, so that floating at the top does not make the jump higher.
		velocity.y = _jump_speed(height - APEX_SPEED * APEX_SPEED * (1.0 / APEX_GRAVITY - 1.0) / (2.0 * GRAVITY_UP))
	var flat := _flat(velocity).limit_length(JUMP_MAX_SPEED)
	velocity.x = flat.x
	velocity.z = flat.z
	_set_move(Move.NORMAL)
	_leave_ground()
	_jump_cut = can_cut
	_can_float = can_cut
	_jump_from = global_position.y
	_spring_up(1.0 if height <= JUMP_HEIGHT else 1.3)


func _wall_jump() -> void:
	_jump(WALL_JUMP_HEIGHT, false)
	velocity.x = _wall_normal.x * WALL_JUMP_PUSH
	velocity.z = _wall_normal.z * WALL_JUMP_PUSH
	_heading = _wall_normal
	_steer_lock = WALL_STEER_LOCK
	_carry = Vector3.ZERO
	_glide = true
	_dives = DIVES_PER_JUMP
	Sfx.play(&"walljump")
	_puff(0.7)


func _leave_ground() -> void:
	_clear_chain()
	_force_air = true
	_grounded = false
	_coyote = 0.0
	_jump_buffer = 0.0
	_super_window = 0.0
	_wall_time = 0.0
	_wall_sliding = false
	_steer_lock = 0.0
	_jump_cut = false
	_can_float = false
	_glide = false


# --- Forgiveness in the air ---

## Small misses are put right before the body moves.
func _forgive(wish: Vector3, delta: float) -> void:
	if move != Move.NORMAL and move != Move.DIVE:
		return
	if velocity.y > 0.5:
		_slip_past_corner(delta)
	elif velocity.y <= 0.0:
		_step_onto_edge(wish if move == Move.NORMAL else _heading, delta)


## The head clips the edge of a ceiling: move aside instead of ending the jump.
func _slip_past_corner(delta: float) -> void:
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, Vector3.UP * velocity.y * delta, hit) or hit.get_normal().y > -0.2:
		return
	var away := _flat(global_position - hit.get_position())
	var clipped := RADIUS - away.length()
	if clipped > CORNER_SLIP or clipped < 0.0:
		return
	var aside := away.normalized() * (clipped + 0.02)
	if test_move(global_transform, aside) or test_move(global_transform.translated(aside), Vector3.UP * RADIUS):
		return
	global_position += aside


## The feet arrive a little below the top of a ledge: lift them onto it.
func _step_onto_edge(wish: Vector3, delta: float) -> void:
	if wish == Vector3.ZERO:
		return
	var forward := wish.normalized()
	var reach := forward * maxf(velocity.dot(forward) * delta, 0.03)
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, reach, hit) or hit.get_normal().y > 0.64:
		return  # nothing there, or a floor to land on
	var into := -_flat(hit.get_normal()).normalized()
	if forward.dot(into) < 0.3:
		return
	var above: Vector3 = hit.get_position() + into * 0.1
	above.y = global_position.y + EDGE_STEP
	var top := _ray(above, above + Vector3.DOWN * EDGE_STEP)
	if top.is_empty() or top.normal.y < 0.7:
		return
	var lift: Vector3 = Vector3.UP * (top.position.y - global_position.y + 0.02)
	if test_move(global_transform, lift) or test_move(global_transform.translated(lift), reach + into * 0.1):
		return
	global_position += lift
	velocity.y = 0.0


# --- Attacks ---

func _next_attack() -> int:
	return _chain_hit + 1 if _chain_left > 0.0 and _chain_hit in [1, 2] else 1


func _clear_chain() -> void:
	_chain_left = 0.0
	_chain_hit = 0
	_chain_queued = false


func _start_attack(wish: Vector3, hit := 1) -> void:
	_attack_buffer = 0.0
	_aim(wish)
	_set_move(Move.ATTACK)
	attack_hit = hit
	_chain_hit = hit
	_chain_left = CHAIN_WINDOW
	_chain_queued = false
	_slam_lifted = false
	_slam_landed = false
	var speed: float = ATTACK_SPEEDS[hit - 1]
	velocity.x = _heading.x * speed
	velocity.z = _heading.z * speed
	_squash = -0.1
	_kick_squash(0.6)
	Sfx.play(&"attack", ATTACK_PITCHES[hit - 1])


func _update_attack(wish: Vector3, delta: float) -> void:
	var hit := attack_hit
	var window: Vector2 = ATTACK_WINDOWS[hit - 1]
	if _attack_buffer > 0.0 and _grounded:
		if hit < 3 and _chain_left > 0.0:
			_chain_queued = true
		_attack_buffer = 0.0
	if hit == 3 and not _slam_lifted and _grounded and _move_time >= SLAM_LIFT_AT:
		_slam_floor_y = global_position.y
		_leave_ground()
		_slam_lifted = true
		_slam_hopping = true
		velocity.y = SLAM_GRAVITY * (SLAM_HOP_TIME + delta) * 0.5
	if hit < 3 and _move_time > 0.12:
		_steer(wish * RUN_SPEED * 0.4, GROUND_DECEL, GROUND_DECEL, delta)
	elif hit == 3 and _move_time > window.x:
		# Brakes against what carries the body: on a moving floor the hop comes down where it began.
		var carried := Vector3.ZERO if is_on_floor() else _carry
		velocity -= carried
		_steer(Vector3.ZERO, 0.0, GROUND_DECEL, delta)
		velocity += carried

	if _move_time >= window.x and _move_time <= window.y:
		match hit:
			1: _strike(&"attack", _reach(0.75, 0.55), 0.8)
			2: _strike(&"attack", _reach(0.0, 0.55), 1.0)
			3: _strike(&"attack", _reach(0.0, 0.3), 1.2)
	if move != Move.ATTACK:
		return
	if hit == 3 and not _slam_landed and _grounded and _move_time >= window.x:
		_land_slam()

	if hit == 1 and _try_jump():
		return
	if _move_time > window.y:
		if hit > 1 and _try_jump():
			return
		if _roll_buffer > 0.0 and _grounded:
			_start_roll(wish)
			return
		if hit > 1 and not _grounded and _attack_buffer > 0.0 and _dives > 0:
			_start_dive(wish)
			return
	if _move_time >= float(ATTACK_LENGTHS[hit - 1]):
		if _chain_queued and _grounded:
			_start_attack(wish, hit + 1)
		else:
			_set_move(Move.NORMAL)
	elif hit == 1 and not (_grounded or _coyote > 0.0):
		_set_move(Move.NORMAL)


func _land_slam() -> void:
	_slam_landed = true
	# The hop took the floor's motion into the air; the floor gives it again from here on.
	velocity.x -= _carry.x
	velocity.z -= _carry.z
	_squash = -0.24
	_kick_squash(-0.55)
	Sfx.play(&"pound", 1.28, -6.0)
	Haptics.tap(&"pound")
	if Calm.shake():
		Game.shake.emit(0.3)
	Fx.ring(self, global_position, 1.5)


## Probe beyond the next step, leaving support ahead of the capsule even when braking.
func _guard_attack_edge(delta: float) -> void:
	if not _grounded and not _slam_hopping:
		return
	# In the air the hop also carries the floor's own motion, which is never braked.
	var carried := Vector3.ZERO if is_on_floor() else _carry
	var flat := _flat(velocity) - carried
	if flat.length_squared() < 0.0001:
		return
	var origin := global_position
	if _slam_hopping:
		origin.y = _slam_floor_y
	var step := flat * delta
	var margin := flat.normalized() * ATTACK_EDGE_MARGIN
	if _attack_support(origin + step + margin):
		return
	var share := 0.5 if _attack_support(origin + step * 0.5 + margin) else 0.0
	velocity.x = carried.x + flat.x * share
	velocity.z = carried.z + flat.z * share


func _attack_support(point: Vector3) -> bool:
	_attack_floor.global_position = point + Vector3.UP * 0.35
	_attack_floor.force_raycast_update()
	return _attack_floor.is_colliding() and _attack_floor.get_collision_normal().y >= cos(floor_max_angle)


func _start_dive(wish: Vector3) -> void:
	_attack_buffer = 0.0
	_dives -= 1
	if _wall_sliding:
		_heading = _wall_normal
	else:
		_aim(wish)
	_leave_ground()
	_carry = Vector3.ZERO
	_set_move(Move.DIVE)
	velocity = _heading * DIVE_SPEED + Vector3.UP * DIVE_LIFT
	_kick_squash(0.4)
	Sfx.play(&"dive")
	_puff(0.5)


func _update_dive(wish: Vector3, delta: float) -> void:
	if _move_time > DIVE_BURST_TIME:
		var goal := wish * RUN_SPEED if wish != Vector3.ZERO else _heading * RUN_SPEED
		_steer(goal, AIR_ACCEL * 0.5, 0.0, delta)
		if wish != Vector3.ZERO and wish.dot(_heading) > 0.0:
			_heading = _heading.slerp(wish.normalized(), minf(4.0 * delta, 1.0)).normalized()
	_strike(&"dive", _reach(0.6, 0.5), 0.75)
	if _roll_buffer > 0.0:
		_start_pound()


func _update_slide(wish: Vector3, delta: float) -> void:
	_steer(Vector3.ZERO, 0.0, SLIDE_DECEL, delta)
	if _move_time < 0.15:
		_strike(&"dive", _reach(0.6, 0.5), 0.75)
	if _try_jump():
		return
	if _roll_buffer > 0.0 and _grounded:
		_start_roll(wish)
	elif _move_time >= SLIDE_TIME or not (_grounded or _coyote > 0.0):
		_set_move(Move.NORMAL)


func _start_roll(wish: Vector3) -> void:
	_roll_buffer = 0.0
	_aim(wish)
	_set_move(Move.ROLL)
	velocity.x = _heading.x * ROLL_SPEED
	velocity.z = _heading.z * ROLL_SPEED
	_kick_squash(-0.45)
	Sfx.play(&"roll")
	_puff(0.8)


func _update_roll(wish: Vector3, delta: float) -> void:
	var rolling := _move_time < ROLL_TIME
	if rolling:
		if wish != Vector3.ZERO and wish.dot(_heading) > -0.3:
			_heading = _heading.slerp(wish.normalized(), minf(5.0 * delta, 1.0)).normalized()
		velocity.x = _heading.x * ROLL_SPEED
		velocity.z = _heading.z * ROLL_SPEED
		_strike(&"roll", _reach(0.45, 0.4), 0.7)
	else:
		# Out of speed but under a low ceiling: crawl until there is room to stand.
		if wish != Vector3.ZERO:
			_heading = wish.normalized()
		_steer(wish * CRAWL_SPEED, GROUND_ACCEL, GROUND_DECEL, delta)
	if rolling and _jump_buffer <= 0.0 and (_grounded or _roll_buffer <= 0.0):
		return
	if not _has_headroom(global_position):
		return
	_roll_cooldown = ROLL_COOLDOWN
	if _try_jump():
		return
	if not _grounded and _roll_buffer > 0.0:
		_start_pound()
	elif not rolling:
		_set_move(Move.NORMAL)


func _start_pound() -> void:
	_roll_buffer = 0.0
	_leave_ground()
	_carry = Vector3.ZERO
	velocity = Vector3.ZERO
	_kick_squash(-0.5)  # gathers itself in the air before the fall
	_set_move(Move.POUND_HANG)
	Sfx.play(&"dive", 1.3)


func _land_pound() -> void:
	_set_move(Move.POUND_LAND)
	_super_window = SUPER_JUMP_WINDOW
	_show_mood(&"dizzy", 0.5)
	_strike(&"pound", global_position + Vector3.UP * 0.3, POUND_RADIUS)
	_squash = -0.3
	_kick_squash(-0.7)
	Sfx.play(&"pound")
	Haptics.tap(&"pound")
	Game.shake.emit(0.6)
	impact.emit(1.3)
	_puff(2.0)
	Fx.ring(self, global_position, POUND_RADIUS * 1.25)


## Turns toward the stick at once, so attacks go where the player points.
func _aim(wish: Vector3) -> void:
	if wish != Vector3.ZERO:
		_heading = wish.normalized()
	rotation.y = atan2(-_heading.x, -_heading.z)


func _reach(forward: float, height: float) -> Vector3:
	return global_position + _heading * forward + Vector3.UP * height


## Calls hit() once per move on everything that can be hit inside the sphere.
func _strike(kind: StringName, center: Vector3, radius: float) -> void:
	_hit_sphere.radius = radius
	_hit_query.transform = Transform3D(Basis.IDENTITY, center)
	var slam := kind == &"attack" and attack_hit == 3
	for result in get_world_3d().direct_space_state.intersect_shape(_hit_query, 24):
		var other := result.collider as Node3D
		if other == null or _hit_ids.has(result.collider_id) or not other.has_method(&"hit"):
			continue
		_hit_ids[result.collider_id] = true
		_hit_grace = HIT_GRACE
		if kind != &"pound" and not slam and Calm.shake():
			Game.shake.emit(0.2)
		var boss_hit: bool = other.has_method(&"is_vulnerable") and other.is_vulnerable()
		if boss_hit and not slam:
			Fx.hit_stop(self, HURT_STOP)
		var alive: bool = slam and other.get(&"defeated") == false
		other.call(&"hit", self, kind)
		if slam and is_instance_valid(other) and ((alive and other.get(&"defeated") == true)
				or (boss_hit and other.has_method(&"is_fighting") and not other.is_fighting())):
			Fx.hit_stop(self, 0.06)


# --- After the body moved ---

func _after_move(wish: Vector3, fall_speed: float) -> void:
	_wall_sliding = false
	if is_on_floor():
		# Only a landing ends the hop: the lift tick can still touch the floor, and the edge
		# brake must stay on in the air.
		if move == Move.ATTACK and attack_hit == 3 and _slam_hopping and velocity.y <= 0.0:
			_slam_hopping = false
			if _move_time >= ATTACK_WINDOWS[2].x:
				_land_slam()
		if not _grounded and velocity.y <= 0.1:
			_land(0.0 if attack_hit == 3 else fall_speed)
		return
	if is_on_wall() and absf(get_wall_normal().y) < WALL_MAX_NORMAL_Y:
		_wall_normal = _flat(get_wall_normal()).normalized()
		_wall_time = WALL_COYOTE
		if move == Move.DIVE and _hit_ids.is_empty() and _heading.dot(_wall_normal) < -0.7:
			_set_move(Move.NORMAL)
	if move != Move.NORMAL or wish == Vector3.ZERO:
		return
	if _ledge_cooldown <= 0.0 and velocity.y < LEDGE_MAX_RISE and _try_ledge(wish):
		return
	if _wall_time >= WALL_COYOTE and velocity.y < 0.0 and wish.normalized().dot(_wall_normal) < -0.3:
		_wall_sliding = true


func _land(fall_speed: float) -> void:
	_dives = DIVES_PER_JUMP
	_carry = Vector3.ZERO
	_glide = false
	_can_float = false
	_steer_lock = 0.0
	_wall_time = 0.0
	if move == Move.POUND_FALL or move == Move.POUND_HANG:
		_land_pound()
		return
	if move == Move.DIVE:
		_set_move(Move.SLIDE, true)
		_puff(1.0)
	if fall_speed > 4.0:
		var weight := clampf(fall_speed / MAX_FALL, 0.0, 1.0)
		_squash = minf(_squash, 0.0)
		_kick_squash(-lerpf(0.2, 1.0, weight * weight))
		impact.emit(weight)
		Sfx.play(&"land", 1.0, lerpf(-10.0, 0.0, clampf(fall_speed / MAX_FALL, 0.0, 1.0)))
		_puff(fall_speed / 20.0)
	if fall_speed > 20.0:
		Game.shake.emit(0.2)


# --- Ledges ---

## Looks for a wall in front whose top edge is within reach and has room to stand on.
func _try_ledge(wish: Vector3) -> bool:
	var forward := wish.normalized()
	var chest := global_position + Vector3.UP * (LEDGE_MIN - 0.1)
	var wall := _ray(chest, chest + forward * (RADIUS + 0.3))
	if wall.is_empty() or absf(wall.normal.y) > WALL_MAX_NORMAL_Y:
		return false
	var into := -_flat(wall.normal).normalized()
	if forward.dot(into) < 0.5:
		return false
	var above: Vector3 = wall.position + into * 0.15
	above.y = global_position.y + LEDGE_MAX
	var top := _ray(above, above + Vector3.DOWN * (LEDGE_MAX - LEDGE_MIN))
	if top.is_empty() or top.normal.y < 0.7 or not top.collider is Node3D:
		return false
	var edge: Vector3 = top.position
	var hang: Vector3 = wall.position - into * (RADIUS + 0.02)
	hang.y = edge.y - LEDGE_HANG
	if not _has_headroom(edge + into * 0.3) or not _has_headroom(Vector3(hang.x, edge.y, hang.z)):
		return false
	if not _ray(hang + Vector3.UP * 0.5, hang + Vector3.DOWN * LEDGE_FLOOR).is_empty():
		return false  # the floor is right below: stepping down is better than hanging
	_ledge_body = top.collider
	var to_local := _ledge_body.global_transform.affine_inverse()
	_ledge_hang = to_local * hang
	_ledge_top = to_local * (edge + into * 0.3)
	_ledge_forward = to_local.basis * into
	velocity = Vector3.ZERO
	_leave_ground()
	_carry = Vector3.ZERO
	_set_move(Move.LEDGE)
	_clear_buffers()
	Sfx.play(&"grab")
	return true


## Hanging and climbing move the body directly, following the ledge if it moves.
func _update_ledge(wish: Vector3) -> void:
	if not is_instance_valid(_ledge_body) or not _ledge_body.is_inside_tree() \
			or (_ledge_body.has_method(&"is_solid") and not _ledge_body.is_solid()):
		# The thing held on to is gone (for example a plate that dropped away).
		_ledge_cooldown = LEDGE_COOLDOWN
		_set_move(Move.NORMAL)
		return
	var xform := _ledge_body.global_transform
	var hang := xform * _ledge_hang
	var top := xform * _ledge_top
	_heading = _flat(xform.basis * _ledge_forward).normalized()
	if move == Move.LEDGE:
		global_position = global_position.lerp(hang, minf(_move_time / 0.08, 1.0))
		if _jump_buffer > 0.0:
			_jump_buffer = 0.0
			_set_move(Move.CLIMB)
			_spring_up(0.5)
			Sfx.play(&"jump", 1.2, -6.0)
		elif _roll_buffer > 0.0 or wish.dot(_heading) < -0.5:
			_clear_buffers()
			_ledge_cooldown = LEDGE_COOLDOWN
			velocity = -_heading * 1.5
			_set_move(Move.NORMAL)
		return
	var t := minf(_move_time / CLIMB_TIME, 1.0)
	var over := Vector3(hang.x, top.y + 0.04, hang.z)
	if t < 0.6:
		global_position = hang.lerp(over, ease(t / 0.6, 0.6))
	else:
		global_position = over.lerp(top + Vector3.UP * 0.04, (t - 0.6) / 0.4)
	if t >= 1.0:
		_ledge_cooldown = LEDGE_COOLDOWN
		velocity = Vector3.ZERO
		_set_move(Move.NORMAL)


# --- State helpers ---

func _set_move(next: int, keep_hits := false) -> void:
	if next != Move.ATTACK:
		attack_hit = 0
		_slam_hopping = false
		if next != Move.NORMAL:
			_clear_chain()
	move = next
	_move_time = 0.0
	if not keep_hits:
		_hit_ids.clear()


func _clear_buffers() -> void:
	_jump_buffer = 0.0
	_attack_buffer = 0.0
	_roll_buffer = 0.0
	_clear_chain()


func _respawn(xform: Transform3D) -> void:
	_wear_trail.clear()
	_heading = -_flat(xform.basis.z).normalized()
	if _heading == Vector3.ZERO:
		_heading = Vector3.FORWARD
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-_heading.x, -_heading.z)), xform.origin)
	velocity = Vector3.ZERO
	_set_move(Move.NORMAL)
	_leave_ground()
	_clear_buffers()
	_carry = Vector3.ZERO
	_dives = DIVES_PER_JUMP
	_splashed = false
	_invulnerable = maxf(_invulnerable, RESPAWN_GRACE)
	_squash = -0.25
	_squash_speed = 0.0
	_flight = Vector3.ZERO
	reset_physics_interpolation()
	_update_shadow()
	_shadow.reset_physics_interpolation()
	_dizzy_at = 0.0
	_show_mood(&"surprise", 0.65)


func _on_state_changed(state: int) -> void:
	_wear_trail.clear()
	if state == Game.State.WON:
		_set_move(Move.NORMAL)
		_show_mood(&"happy", 1.0)
	elif state == Game.State.PLAYING:
		_heading = -_flat(global_basis.z).normalized()


## Also sent when a cage registers and at the start of the level: only more friends than before count.
func _on_friends_changed(rescued: int, _total: int) -> void:
	if rescued > _friends:
		_show_mood(&"happy", 1.0)
	_friends = rescued


func _on_coins_changed(count: int) -> void:
	if count < _coins_seen:
		_coin_times = Vector4(-INF, -INF, -INF, -INF)
		_coin_happy_until = 0.0
	var amount := count - _coins_seen
	_coins_seen = count
	if amount <= 0 or not Game.is_playing():
		return
	if (amount >= 5 or _clock - _coin_times[mini(amount, 4) - 1] <= 2.0) and _clock >= _coin_happy_until:
		_coin_happy_until = _clock + 0.8
		_show_mood(&"happy", 0.8)
	for i in mini(amount, 4):
		_coin_times = Vector4(_coin_times.y, _coin_times.z, _coin_times.w, _clock)


func _update_attack_face() -> void:
	if _dizzy_at > 0.0 and _clock >= _dizzy_at:
		_dizzy_at = 0.0
		_show_mood(&"dizzy", 0.5)
	var effort := _wall_sliding or move == Move.LEDGE or move == Move.CLIMB \
			or attack_hit == 3 or move == Move.POUND_HANG or move == Move.POUND_FALL
	_model.set_effort(effort)


func _show_mood(mood: StringName, seconds: float) -> void:
	if _model:
		_model.set_mood(mood, seconds)


## The low shape is used only while rolling; the change waits for the physics step because
## a hit or a respawn can arrive in the middle of a physics callback.
func _apply_body_shape() -> void:
	var low := move == Move.ROLL
	var wanted: Shape3D = _low if low else _tall
	if _collider.shape != wanted:
		_collider.shape = wanted
		_collider.position.y = (LOW_HEIGHT if low else HEIGHT) * 0.5


## Room for the standing body here? The probe is narrower than the body, so a wall next to
## the player does not count as a ceiling.
func _has_headroom(feet: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _headroom
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (HEIGHT - _headroom.height * 0.5))
	query.collision_mask = Game.WORLD
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Game.WORLD, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# --- Building ---

func _build_body() -> void:
	_tall.radius = RADIUS
	_tall.height = HEIGHT
	_low.radius = LOW_HEIGHT * 0.5
	_headroom.radius = LOW_HEIGHT * 0.5
	_headroom.height = HEIGHT - 0.1
	_collider = CollisionShape3D.new()
	_collider.shape = _tall
	_collider.position.y = HEIGHT * 0.5
	add_child(_collider)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_spin = Node3D.new()
	_spin.position.y = HEIGHT * 0.5
	_visual.add_child(_spin)


func _rebuild_model(id: String) -> void:
	_end_flash()
	_soft_tint(0.0)
	if _model:
		_spin.remove_child(_model)
		_model.queue_free()
	_model = PlayerModel.build(id, Game.worn(), "", true, true, Game.has_coat(id)) as ModelFace
	_model.bake_looks()
	_model.position.y = -HEIGHT * 0.5
	_spin.add_child(_model)
	_rest.clear()
	for part: String in ["Head", "FootL", "FootR"]:
		var node := _model.get_node_or_null(part) as Node3D
		if node:
			_rest[part] = {"node": node, "at": node.position}
	_find_limbs()
	_attack_poses = AttackPose.POSES.get(id, AttackPose.POSES["chick"])
	_spring_up(0.8)


## Tail always; ears and arms when the animal has them, as children of the model or of its head.
## The cape and the hat when they are worn. Everything starts at rest.
func _find_limbs() -> void:
	_limbs.clear()
	_cape = null
	_hat = null
	_blades = _model.get_node_or_null("Head/Blades") as Node3D
	_drive.forget()
	var worn: String = Game.wear_id("back")
	if worn == "cape" and _model.has_node("Body/Acc") and not _model.get_node("Body/Acc").has_meta(&"layered"):
		_cape = Motion.Limb.new()
		_cape.node = _model.get_node("Body/Acc")
		_cape.setup(&"Cape")
		_cape_rest = _cape.node.transform
		if PlayerModel.CAPE_FITS.has(Game.character_id()):
			_cape.room = 0.2  # a big tail stands right behind the hem
	if _model.has_node("Head/Hat"):
		_hat = Motion.Limb.new()
		_hat.node = _model.get_node("Head/Hat")
		_hat.setup(&"Hat")
		_hat.at = _hat.node.position
	for part: String in ["Tail", "EarL", "EarR", "ArmL", "ArmR"]:
		var node := _model.get_node_or_null(part) as Node3D
		var on_head := node != null and part.begins_with("Ear")
		if node == null:
			node = _model.get_node_or_null("Head/" + part) as Node3D
		if node == null:
			continue
		var limb := Motion.Limb.new()
		limb.node = node
		limb.part = part
		limb.at = node.position
		limb.side = 0.0 if part == "Tail" else (-1.0 if part.ends_with("L") else 1.0)
		limb.setup(StringName(part.left(-1) if part != "Tail" else part))
		limb.on_head = on_head
		if part == "Tail" and worn in PlayerModel.HIDES.tail:
			limb.room = 0.13
			limb.keep_below(0.025)
		elif part == "Tail" and worn == "backpack":
			limb.room = 0.5
			limb.keep_below(0.04)
		elif part == "Tail" and Game.character_id() in ["cat", "raccoon"]:
			# The tip of the curled tail stands right behind the head, which nods and turns.
			limb.lean = 0.12
			limb.keep_below(0.02)
		elif part.begins_with("Ear") and _hat:
			limb.room = 0.3
			limb.keep_out(0.0)
		_limbs.append(limb)


func _build_shadow() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	_shadow_material = StandardMaterial3D.new()
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.albedo_texture = texture
	_shadow_material.albedo_color = Color(0.05, 0.06, 0.15, 0.45)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = _shadow_material
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadow"
	_shadow.mesh = plane
	_shadow.top_level = true
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


func _build_dust() -> void:
	_trail = Fx.trail()
	_trail.position = Vector3(0, 0.06, 0.25)
	add_child(_trail)
	Fx.warm_up.call_deferred(self)


# --- Visual, all in the physics step so that physics interpolation smooths it ---

func _face_heading(delta: float) -> void:
	if not Game.is_playing():
		_yaw_rate = 0.0
		return
	var goal := atan2(-_heading.x, -_heading.z)
	var before := rotation.y
	rotation.y = lerp_angle(rotation.y, goal, 1.0 - exp(-TURN_RATE * delta))
	_yaw_rate = angle_difference(before, rotation.y) / maxf(delta, 0.0001)


## Knocks the squash spring: positive makes the body tall, negative flat. 1 is a strong knock.
func _kick_squash(power: float) -> void:
	_squash_speed += power * TAU * SQUASH_HZ * 0.8


## A short crouch that shoots up into a stretch. The body itself leaves the ground at once, so
## the crouch costs no response time.
func _spring_up(power: float) -> void:
	_squash = -0.2 * power
	_squash_speed = 0.0
	_kick_squash(power)


## Running one way and pushing the stick the other way: dig in, with dust from the feet.
func _notice_sharp_turn() -> void:
	var flat := _flat(velocity)
	if _turn_pause > 0.0 or flat.length() < 4.5 or flat.normalized().dot(_heading) > -0.3:
		return
	_turn_pause = TURN_SQUASH_PAUSE
	_kick_squash(-0.5)
	Fx.step(self, global_position + flat.normalized() * 0.3)
	Fx.step(self, global_position + flat.normalized() * 0.15)
	Sfx.play(&"roll", 1.6, -14.0)


func _animate(delta: float) -> void:
	var speed := _flat(velocity).length() if move == Move.NORMAL else 0.0
	var running := clampf(speed / RUN_SPEED, 0.0, 1.0) if _grounded else 0.0
	_idle = _idle + delta if _grounded and speed < 0.3 and move == Move.NORMAL else 0.0
	_turn_pause = maxf(_turn_pause - delta, 0.0)
	_animate_shape(delta)
	_animate_body(delta, running)
	_animate_feet(delta, speed, running)
	_animate_limbs(delta, running)
	_spin.rotation.y = 0.0
	if attack_hit > 0:
		_animate_attack_pose()
	var calm := Calm.reduced()
	_visual.visible = calm or _invulnerable <= 0.0 or fmod(_invulnerable, 0.16) < 0.1
	_soft_tint(Calm.hurt_alpha(_invulnerable, INVULNERABLE_TIME) if calm else 0.0)
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_end_flash()
	_trail.emitting = _wall_sliding or move == Move.SLIDE or (_grounded and move == Move.ROLL) \
			or (move == Move.DIVE and _move_time < DIVE_BURST_TIME)


## Squash and stretch: up and down from the feet, and along the flight path from the middle.
## Both keep the volume.
func _animate_shape(delta: float) -> void:
	var breath := sin(_clock * 2.4) * 0.012 if _idle > 0.0 else 0.0
	var state := Fx.spring(Vector2(_squash, _squash_speed), breath, SQUASH_HZ, SQUASH_DAMP, delta)
	_squash = clampf(state.x, SQUASH_MIN, SQUASH_MAX)
	_squash_speed = state.y
	var wanted := Vector3.ZERO
	if not _grounded and (move == Move.NORMAL or move == Move.DIVE or move == Move.POUND_FALL):
		var pace := velocity.length()
		if pace > 6.0:
			var amount := FLIGHT_STRETCH * minf((pace - 6.0) / 14.0, 1.0) * (1.7 if move == Move.DIVE else 1.0)
			wanted = global_basis.inverse() * velocity / pace * amount
	_flight = _flight.lerp(wanted, 1.0 - exp(-20.0 * delta))

	var tall := 1.0 + _squash
	var wide := 1.0 / sqrt(tall)
	var stretch := _flight.length()
	if stretch < 0.002:
		_visual.transform = Transform3D(Basis.from_scale(Vector3(wide, tall, wide)), Vector3.ZERO)
		return
	var axis := _flight / stretch
	var thin := 1.0 / sqrt(1.0 + stretch)
	var along := axis * (1.0 + stretch - thin)
	var bend := Basis(along * axis.x, along * axis.y, along * axis.z)
	bend.x.x += thin
	bend.y.y += thin
	bend.z.z += thin
	var middle := Vector3.UP * HEIGHT * 0.5 * tall
	_visual.transform = Transform3D(bend * Basis.from_scale(Vector3(wide, tall, wide)), middle - bend * middle)


## Lean, bank, roll and the bob of the run.
func _animate_body(delta: float, running: float) -> void:
	var pitch := 0.0
	var size := 1.0
	var center := HEIGHT * 0.5
	var snap := 1.0 - exp(-18.0 * delta)
	var spinning := false
	match move:
		Move.NORMAL:
			pitch = -0.16 * running
			# Lowest with a foot straight below the body, highest between two steps.
			center += (0.5 - 0.5 * cos(2.0 * TAU * (_cycle - _duty(running) * 0.5))) * 0.09 * running
			if not _grounded:
				pitch = clampf(-velocity.y * 0.015, -0.15, 0.2)
		Move.DIVE, Move.SLIDE:
			pitch = -1.3
			center = 0.45
		Move.ROLL:
			spinning = true
			size = 0.62
			center = 0.33
			if _move_time < ROLL_TIME:
				_spin.rotation.x -= TAU * 2.0 / ROLL_TIME * delta
			else:
				_spin.rotation.x -= _flat(velocity).length() / 0.33 * delta
		Move.POUND_HANG:
			spinning = true
			_spin.rotation.x = -TAU * _move_time / POUND_HANG_TIME
		Move.HURT:
			pitch = 0.5
		Move.LEDGE:
			pitch = 0.12
	if not spinning:
		_spin.rotation.x = lerpf(wrapf(_spin.rotation.x, -PI, PI), pitch, snap)
	# Leans into a curve like a runner.
	var bank := clampf(_yaw_rate * 0.035, -0.24, 0.24) * running
	_bank = lerpf(_bank, bank, 1.0 - exp(-10.0 * delta))
	_spin.rotation.z = 0.0 if spinning else _bank
	_spin.scale = Vector3.ONE * lerpf(_spin.scale.x, size, snap)
	_spin.position.y = lerpf(_spin.position.y, center, minf(snap * 1.6, 1.0))

	# The head looks where the body is about to go. Standing for a while, it looks around.
	var lead := clampf(angle_difference(rotation.y, atan2(-_heading.x, -_heading.z)) * 0.6, -0.55, 0.55)
	lead += sin(_clock * 0.9) * sin(_clock * 0.37) * 0.45 * smoothstep(1.5, 3.0, _idle)
	_head_lead = lerpf(_head_lead, lead, 1.0 - exp(-14.0 * delta))
	var nod := 0.0
	if not _grounded and move == Move.NORMAL:
		nod = clampf(velocity.y * 0.018, -0.3, 0.2)
	_pose("Head", Vector3(0, sin(_clock * 2.2) * 0.012, 0),
			Vector3(nod, _head_lead, sin(TAU * _cycle) * 0.05 * running))


## The authored limbs use their original pivots. Ears follow the posed head.
func _animate_attack_pose() -> void:
	var hit := attack_hit
	var u := clampf(_move_time / float(ATTACK_LENGTHS[hit - 1]), 0.0, 1.0)
	var channels: Dictionary = _attack_poses[hit - 1]
	var calm := Calm.reduced()
	var turn_share := 0.76 if calm else 1.0
	var turn := AttackPose.sample(channels, "Body", hit, u) * turn_share
	if hit == 2:
		turn.y += AttackPose.spin(u, calm)
	_spin.rotation = turn
	# From the feet; _animate_shape() writes the whole transform again in the next tick.
	_visual.basis = Basis.from_scale(AttackPose.size(hit, u, calm)) * _visual.basis
	var grown := Basis.from_scale(Vector3.ONE * AttackPose.growth(hit, u))
	_pose("Head", Vector3.ZERO, AttackPose.sample(channels, "Head", hit, u) * turn_share)
	_pose("FootL", AttackPose.sample(channels, "FootLAt", hit, u), AttackPose.sample(channels, "FootL", hit, u) * turn_share)
	_pose("FootR", AttackPose.sample(channels, "FootRAt", hit, u), AttackPose.sample(channels, "FootR", hit, u) * turn_share)
	var head: Node3D = _rest.Head.node
	for limb in _limbs:
		var part: String = limb.part
		if not limb.node.visible:
			continue
		var basis := limb.pose()
		if channels.has(part):
			basis = Basis.from_euler(AttackPose.sample(channels, part, hit, u) * turn_share * maxf(limb.room, 0.45))
			if part != "Tail":  # a grown tail would sweep the ground
				basis *= grown
		if limb.on_head:
			limb.node.transform = head.transform * Transform3D(basis, limb.at - _rest.Head.at)
		else:
			limb.node.transform = Transform3D(basis, limb.at)


## The part of a step during which the foot stands on the ground: less when running.
func _duty(running: float) -> float:
	return lerpf(0.5, 0.3, running)


## The steps are counted by the distance travelled, and a standing foot goes back exactly as fast
## as the body goes forward, so feet do not slide. Every footfall gives a little dust and sound.
func _animate_feet(delta: float, speed: float, running: float) -> void:
	var duty := _duty(running)
	var reach := FOOT_REACH * lerpf(0.45, 1.0, running)
	var energy := clampf(speed / 1.2, 0.0, 1.0) if _grounded else 0.0
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	var rate := 45.0
	if _grounded and speed > 0.05:
		_cycle += speed * delta * duty / (2.0 * reach)
		left = _foot(fposmod(_cycle, 1.0), duty, reach) * energy
		right = _foot(fposmod(_cycle + 0.5, 1.0), duty, reach) * energy
		var count := floori(_cycle * 2.0)
		if count != _footfalls:
			_footfalls = count
			if running > 0.35:
				_footfall(count % 2 == 0, reach)
	elif move == Move.LEDGE:
		left = Vector3(-0.5, -0.02, sin(_clock * 5.0) * 0.07)
		right = Vector3(-0.5, -0.02, -sin(_clock * 5.0) * 0.07)
		rate = 12.0
	elif not _grounded and (move == Move.NORMAL or move == Move.HURT):
		# Going up the feet trail with the toes down; coming down they reach for the ground.
		var down := smoothstep(4.0, -8.0, velocity.y)
		left = Vector3(-0.7, 0.0, 0.12).lerp(Vector3(0.25, -0.05, -0.08), down)
		right = Vector3(-0.5, 0.05, 0.0).lerp(Vector3(0.1, -0.03, 0.05), down)
		rate = 16.0
	var blend := 1.0 - exp(-rate * delta)
	_foot_l = _foot_l.lerp(left, blend)
	_foot_r = _foot_r.lerp(right, blend)
	_pose("FootL", Vector3(0, _foot_l.y, _foot_l.z), Vector3(_foot_l.x, 0, 0))
	_pose("FootR", Vector3(0, _foot_r.y, _foot_r.z), Vector3(_foot_r.x, 0, 0))


## One foot at `u` (0..1) of its step, starting when it touches the ground in front.
## x: tilt (positive is toes up), y: height, z: place (negative is ahead).
func _foot(u: float, duty: float, reach: float) -> Vector3:
	if u < duty:
		var s := u / duty
		var tilt := 0.3 * (1.0 - s / 0.2) if s < 0.2 else -0.6 * smoothstep(0.6, 1.0, s)
		return Vector3(tilt, 0.0, lerpf(-reach, reach, s))
	var t := (u - duty) / (1.0 - duty)
	return Vector3(lerpf(-0.6, 0.3, smoothstep(0.2, 1.0, t)), FOOT_LIFT * sin(PI * pow(t, 0.75)),
			lerpf(reach, -reach, lerpf(t, smoothstep(0.0, 1.0, t), 0.65)))


func _footfall(is_left: bool, reach: float) -> void:
	var side := -0.15 if is_left else 0.15
	Fx.step(self, global_position + global_basis * Vector3(side, 0.0, -reach * 0.3))
	if Sfx.streams.has(&"step"):
		Sfx.play(&"step", 1.0 if is_left else 1.08, STEP_SOUND_DB + 9.0)
	else:
		Sfx.play(&"land", 1.75 if is_left else 1.95, STEP_SOUND_DB)


## Tail, ears, arms, cape and hat swing after the body on springs (limb_motion.gd), and the blades of
## a propeller hat turn. Nothing is computed while the model is hidden.
func _animate_limbs(delta: float, running: float) -> void:
	if not _visual.is_visible_in_tree():
		return
	_drive.read(global_basis, velocity, clampf(_yaw_rate, -12.0, 12.0), _grounded)
	var up := _drive.up
	var stride := sin(TAU * (_cycle - _duty(running) * 0.5)) * running
	var head: Node3D = _rest.Head.node if _rest.has("Head") else null
	for limb in _limbs:
		if not limb.node.visible:
			continue
		var lift := 0.0
		var sway := 0.0
		match limb.kind:
			&"Tail":
				sway = sin(_clock * 3.0 + _cycle * TAU) * (0.2 + running * 0.2)
			&"Arm":  # against the leg of the same side; thrown up in a fall
				lift = -limb.side * stride * 0.75
				sway = limb.side * (clampf(up * -0.11, 0.35, 1.3) if not _grounded else 0.12 * running)
				if up < -3.0:
					sway += limb.side * sin(_clock * 26.0) * 0.18
		limb.advance(_drive, lift, sway, delta)
		if limb.on_head and head:
			limb.node.transform = head.transform * Transform3D(limb.pose(), limb.at - _rest.Head.at)
		else:
			limb.node.transform = Transform3D(limb.pose(), limb.at)
	if _cape:
		_cape.advance(_drive, sin(_clock * 11.0) * 0.05 * running, sin(_clock * 7.0) * 0.03 * running, delta)
		_cape.node.transform = Transform3D(_cape.pose() * _cape_rest.basis, _cape_rest.origin)
	if _hat and not _hat.node.has_meta(&"layered"):
		_hat.advance(_drive, 0.0, 0.0, delta)
		_hat.node.position = _hat.at + Vector3.UP * _hat.bend_angle()
	if _blades:
		_turn_blades(delta, running)


## Slowly while standing, fast on the run, fastest in the air; with reduced motion always slowly.
func _turn_blades(delta: float, running: float) -> void:
	var goal := BLADES_IDLE
	if Calm.reduced():
		_blade_rate = BLADES_IDLE
	elif is_airborne():
		goal = BLADES_AIR
	else:
		goal = lerpf(BLADES_IDLE, BLADES_RUN, running)
	_blade_rate = move_toward(_blade_rate, goal, BLADES_PICKUP * delta)
	_blade_angle = fposmod(_blade_angle + _blade_rate * delta, TAU)
	var hat := _hat.node.transform
	_blades.transform = Transform3D(hat.basis * Basis(Vector3.UP, _blade_angle), hat.origin)


## With reduced motion, instead of the hurt blink and flash: a tint over the animal that fades.
func _soft_tint(alpha: float) -> void:
	if alpha <= 0.0:
		for node: MeshInstance3D in _tinted:
			if is_instance_valid(node):
				node.material_overlay = null
		_tinted.clear()
		return
	if _tint == null:
		_tint = StandardMaterial3D.new()
		_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.albedo_color = Color(1.0, 0.42, 0.42, alpha)
	if _tinted.is_empty() and _model:
		for node: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if node.name != &"Lids" and node.material_overlay == null:
				node.material_overlay = _tint
				_tinted.append(node)


## One frame or two in a plain light colour: the hit is seen even when the sound is off.
func _start_flash() -> void:
	_end_flash()
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.albedo_color = Color(1.0, 0.62, 0.55)
	_flash = FLASH_TIME
	for node: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if node.name != &"Lids":
			_flash_kept[node] = node.material_override
			node.material_override = _flash_material


func _end_flash() -> void:
	_flash = 0.0
	for node: MeshInstance3D in _flash_kept:
		if is_instance_valid(node):
			node.material_override = _flash_kept[node]
	_flash_kept.clear()


func _pose(part: String, offset: Vector3, turn := Vector3.ZERO) -> void:
	if _rest.has(part):
		var node: Node3D = _rest[part].node
		node.position = _rest[part].at + offset
		node.rotation = turn


func _update_shadow() -> void:
	var from := global_position + Vector3.UP * 0.3
	var hit := _ray(from, from + Vector3.DOWN * SHADOW_RANGE)
	_below = hit
	_shadow.visible = not hit.is_empty()
	_on_ice = not hit.is_empty() and global_position.y - hit.position.y < 0.3 and (hit.collider as Node).is_in_group(ICE_GROUP)
	if hit.is_empty():
		return
	var far := clampf((from.y - 0.3 - hit.position.y) / SHADOW_RANGE, 0.0, 1.0)
	var up: Vector3 = hit.normal
	var side := up.cross(Vector3.FORWARD).normalized() if absf(up.z) < 0.99 else Vector3.RIGHT
	var size := lerpf(1.05, 0.6, far)
	_shadow.global_transform = Transform3D(
			Basis(side, up, side.cross(up)) * Basis.from_scale(Vector3(size, 1.0, size)), hit.position + up * 0.03)
	_shadow_material.albedo_color.a = lerpf(0.5, 0.12, far)


## One dust ring at the feet; `power` about 0.5 (jump) to 2 (ground pound).
func _puff(power: float) -> void:
	Fx.dust(self, global_position, power)
