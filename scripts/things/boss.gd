extends CharacterBody3D
## "Homur", the grumpy beetle with a mushroom cap, in a round arena.
## It charges, runs into the wall and is dizzy: only then a stomp, a ground pound or any other
## hit counts. Three hits win. After the first hit it also slams the ground (a ring to jump
## over), after the second it shakes seed pods from above (a shadow shows where they land).
## Every attack has a warning pose with a colour flash and a sound of at least WARN_MIN seconds, and
## the area it will hit is shown on the floor (boss_marks.gd) for at least MARK_MIN seconds.
## The node stands on the arena floor; the fight starts when the player walks in and starts over
## whenever the player is sent back to the checkpoint.

signal fight_started
signal fight_reset
signal beaten

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const CoinLoot := preload("res://scripts/things/coin_loot.gd")
const BlobShadows := preload("res://scripts/things/blob_shadows.gd")
const RingScript := preload("res://scripts/things/boss_ring.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Calm := preload("res://scripts/motion.gd")
const PodScript := preload("res://scripts/things/boss_pod.gd")
const Marks := preload("res://scripts/things/boss_marks.gd")

enum State { WAIT, INTRO, CHASE, WARN_CHARGE, CHARGE, DIZZY, RECOVER, HURT, WARN_SLAM, SLAM, WARN_PODS, PODS, BEATEN }

const HEALTH := 3
const SIZE := 0.9
const TOUCH_RADIUS := 1.95
## Height of the cap above the floor, standing and while it lies there dizzy.
const TOP := 2.5
const TOP_DIZZY := 1.65
const WARN_MIN := 0.6
## The marked area stands still for at least this long before anything hits there.
const MARK_MIN := 0.7
## One value for each phase (number of hits taken).
const WALK_SPEED: Array[float] = [2.0, 2.4, 2.8]
const CHASE_TIME: Array[float] = [1.7, 1.4, 1.2]
const CHARGE_WARN: Array[float] = [1.1, 0.95, 0.85]
const CHARGE_SPEED: Array[float] = [10.0, 11.5, 13.0]
const DIZZY_TIME: Array[float] = [4.5, 4.0, 3.6]
const SLAM_WARN: Array[float] = [0.9, 0.9, 0.8]
const PODS_WARN := 0.8
## The aim is fixed this long before the charge starts, so a step aside is enough.
const AIM_LOCK := MARK_MIN
## The middle of the boss stays this far from the wall.
const WALL_GAP := 1.7
const SLAM_TIME := 0.65
const SLAM_HEIGHT := 2.4
const POD_COUNT := 5
const PODS_TIME := 2.0
const HURT_TIME := 1.1
const RECOVER_TIME := 0.7
## Attacks of each phase, in turn. A charge always ends in a chance to hit.
const PATTERNS: Array[Array] = [
	[State.WARN_CHARGE],
	[State.WARN_SLAM, State.WARN_CHARGE],
	[State.WARN_PODS, State.WARN_CHARGE, State.WARN_SLAM, State.WARN_CHARGE],
]
const REWARD_COINS := 12
const WARN_COLOR := Color(1.0, 0.55, 0.1)
const TIP_PAUSE_MSEC := 5000

var state: int = State.WAIT
## Hits taken so far.
var hits := 0
var center := Vector3.ZERO
var arena_radius := 11.5

var _age := 0.0
var _turn := 0
var _aim := Vector3.BACK
var _walk := 0.0
var _next_tip := 0
var _rng := RandomNumberGenerator.new()
var _look: Node3D
var _parts := {}
var _flash: StandardMaterial3D
var _flash_color := Color.WHITE
var _flash_amount := 0.0
var _hearts: Node3D
var _stars: Node3D
var _hazards: Array[Node3D] = []
var _heart_tween: Tween
var _marks: Marks


## Call before adding to the tree.
func setup(middle: Vector3, radius: float) -> void:
	center = middle
	arena_radius = radius
	position = middle


func _ready() -> void:
	collision_layer = Game.ENEMY
	collision_mask = 0
	_rng.seed = 5
	var shape := CylinderShape3D.new()
	shape.radius = 1.6
	shape.height = 2.0
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = 1.0
	add_child(node)
	_build_visual()
	BlobShadows.follow(self, _look, 2.3)
	_build_hearts()
	_build_stars()
	_marks = Marks.new()
	_marks.name = "Marks"
	_marks.setup(center, arena_radius)
	add_child(_marks)
	Game.respawn_requested.connect(_on_respawn)
	reset()


# --- Looks --------------------------------------------------------------------------------------

func _build_visual() -> void:
	_look = Node3D.new()
	_look.name = "Look"
	_look.scale = Vector3.ONE * SIZE
	add_child(_look)
	_flash = StandardMaterial3D.new()
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var nodes := PlayerModel.model_parts("forest_boss")
	for part_name: String in nodes:
		var part := MeshInstance3D.new()
		part.name = part_name
		part.mesh = nodes[part_name]
		_look.add_child(part)
		_parts[part_name] = part
	if nodes.is_empty():
		var ball := MeshInstance3D.new()
		ball.mesh = Parts.merge([[Parts.ball(1.5, 12), &"red", Parts.at(Vector3.UP * 1.4)]])
		_look.add_child(ball)
		_parts["Body"] = ball


func _part(part_name: String) -> Node3D:
	return _parts.get(part_name)


## Health display in the world: hearts above the head that face the camera.
func _build_hearts() -> void:
	_hearts = Node3D.new()
	_hearts.name = "Hearts"
	_hearts.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_hearts)
	var mesh := ForestParts.model_mesh("forest_heart")
	for i in HEALTH:
		var heart := MeshInstance3D.new()
		heart.mesh = mesh
		heart.position.x = (i - 1) * 0.95
		heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hearts.add_child(heart)


func _build_stars() -> void:
	_stars = Node3D.new()
	_stars.name = "Stars"
	add_child(_stars)
	var pieces: Array[Array] = []
	for i in 4:
		var angle := TAU * i / 4.0
		ForestParts.add_model([] as Array[Array], pieces, "forest_star",
			Parts.at(Vector3(sin(angle), 0, cos(angle)) * 1.25, Vector3.ONE * 1.5, Vector3(0, angle, 0)))
	var ring := MeshInstance3D.new()
	ring.mesh = ForestParts.join([] as Array[Array], pieces)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.add_child(ring)


func _process(delta: float) -> void:
	if not _hearts.visible:
		return
	_hearts.global_position = global_position + Vector3.UP * (3.6 if state != State.DIZZY else 3.3)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var to := camera.global_position - _hearts.global_position
		_hearts.global_rotation = Vector3(0, atan2(to.x, to.z), 0)
	_stars.rotation.y += delta * 3.0


func _show_eyes(dizzy: bool) -> void:
	if _part("EyesOpen"):
		_part("EyesOpen").visible = not dizzy
	if _part("EyesDizzy"):
		_part("EyesDizzy").visible = dizzy


func _set_flash(color: Color, amount: float) -> void:
	_flash_color = color
	_flash_amount = amount


## Poses follow from the state and its age alone, so a pose can never get stuck.
func _animate(delta: float) -> void:
	var goal_scale := Vector3.ONE
	var goal_pitch := 0.0
	var goal_height := 0.0
	var head_pitch := 0.0
	var step := 0.0
	_flash_amount = move_toward(_flash_amount, 0.0, delta * 3.0)
	match state:
		State.WAIT:
			goal_scale = Vector3(1, 1.0 + sin(_age * 2.0) * 0.03, 1)
			goal_height = -0.1
		State.INTRO:
			goal_pitch = 0.25
			head_pitch = sin(_age * 30.0) * 0.08
		State.CHASE:
			step = 11.0
		State.WARN_CHARGE:
			# Leans back, scrapes with its feet and blinks orange.
			goal_pitch = 0.32
			goal_scale = Vector3(1.05, 0.92, 0.92)
			head_pitch = -0.35
			step = 26.0
			_set_flash(WARN_COLOR, Calm.warn_amount(_age, 0.55))
		State.CHARGE:
			goal_pitch = -0.14
			head_pitch = -0.25
			step = 30.0
		State.DIZZY:
			goal_scale = Vector3(1.12, 0.70, 1.12)
			goal_height = -0.12
			goal_pitch = -0.05 + sin(_age * 5.0) * 0.05
			head_pitch = -0.1
		State.WARN_SLAM:
			goal_scale = Vector3(1.18, 0.68, 1.18)
			_set_flash(WARN_COLOR, Calm.warn_amount(_age, 0.55))
		State.SLAM:
			goal_scale = Vector3(0.9, 1.15, 0.9)
		State.WARN_PODS, State.PODS:
			goal_pitch = 0.2
			head_pitch = 0.4
			if state == State.WARN_PODS:
				_set_flash(Color(0.6, 0.9, 1.0), Calm.warn_amount(_age, 0.5))
		State.HURT:
			goal_scale = Vector3(1.0, 0.8 + 0.25 * sin(_age * 20.0), 1.0)
	var blend := 1.0 - exp(-12.0 * delta)
	_look.scale = _look.scale.lerp(goal_scale * SIZE, blend)
	_look.rotation.x = lerp_angle(_look.rotation.x, goal_pitch, blend)
	var shiver := sin(_age * 45.0) * 0.05 if state in [State.WARN_CHARGE, State.WARN_PODS, State.RECOVER] else 0.0
	_look.position = Vector3(shiver, lerpf(_look.position.y, goal_height, blend), 0)
	if _part("Head"):
		for part_name: String in ["Head", "EyesOpen", "EyesDizzy"]:
			_part(part_name).rotation.x = lerp_angle(_part(part_name).rotation.x, head_pitch * 0.35, blend)
	_walk += delta * step
	if _part("FeetA"):
		var lift := 0.22 if step > 0.0 else 0.0
		_part("FeetA").position = Vector3(0, maxf(sin(_walk), 0.0) * lift, cos(_walk) * lift)
		_part("FeetB").position = Vector3(0, maxf(-sin(_walk), 0.0) * lift, -cos(_walk) * lift)
	_look.rotation.z = sin(_walk) * 0.05 if step > 0.0 else 0.0
	_stars.position.y = 2.55
	_apply_flash()


func _apply_flash() -> void:
	var overlay: Material = null
	if _flash_amount > 0.02:
		_flash.albedo_color = Color(_flash_color, _flash_amount)
		overlay = _flash
	for part: MeshInstance3D in _parts.values():
		part.material_overlay = overlay


# --- Fight --------------------------------------------------------------------------------------

func is_vulnerable() -> bool:
	return state == State.DIZZY


func is_fighting() -> bool:
	return state != State.WAIT and state != State.BEATEN


## Back to the start: full health, asleep in the middle, no hazards.
func reset() -> void:
	if state == State.BEATEN:
		return
	hits = 0
	_turn = 0
	_clear_hazards()
	if _heart_tween:
		_heart_tween.kill()
	global_position = center
	rotation.y = PI  # looks at the entrance (+Z)
	reset_physics_interpolation()
	for heart: Node3D in _hearts.get_children():
		heart.show()
		heart.scale = Vector3.ONE
	_hearts.hide()
	_enter(State.WAIT)
	fight_reset.emit()


func _on_respawn(_xform: Transform3D) -> void:
	if is_fighting():
		reset()


func _enter(next: int) -> void:
	state = next
	_age = 0.0
	_show_eyes(next in [State.DIZZY, State.HURT, State.BEATEN])
	_stars.visible = next == State.DIZZY
	match next:
		State.INTRO:
			_hearts.show()
			Sfx.play(&"enemy", 0.45, 3.0)
			Game.shake.emit(0.35)
			Game.toast.emit("Homur uyandı! Başı dönünce üstüne zıpla!")
			fight_started.emit()
		State.WARN_CHARGE:
			Sfx.play(&"roll", 0.55, 3.0)
		State.CHARGE:
			Sfx.play(&"dive", 0.6, 2.0)
		State.DIZZY:
			Sfx.play(&"pound", 0.7, 3.0)
			Game.shake.emit(0.5)
			Parts.puff(get_parent(), global_position + _aim * 1.6 + Vector3.UP, Color(1.0, 0.9, 0.75), 14, 5.0)
		State.WARN_SLAM:
			Sfx.play(&"land", 0.5, 4.0)
		State.SLAM:
			Sfx.play(&"jump", 0.5, 2.0)
		State.WARN_PODS:
			Sfx.play(&"grab", 0.5, 4.0)


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	_age += delta
	var player := Game.player as CharacterBody3D
	if player == null or not is_instance_valid(player) or state == State.BEATEN:
		return
	if state == State.WAIT:
		if _flat_to(player).length() < arena_radius - 1.0 and absf(player.global_position.y - center.y) < 4.0:
			_enter(State.INTRO)
	else:
		_run(player, delta)
		_keep_inside(player)
		_check_touch(player)
	if state != State.BEATEN:
		_show_marks(delta)
		_animate(delta)


## From the middle of the arena to the player, flat.
func _flat_to(player: Node3D) -> Vector3:
	var out := player.global_position - center
	out.y = 0
	return out


func _run(player: Node3D, delta: float) -> void:
	var phase := mini(hits, HEALTH - 1)
	var to := player.global_position - global_position
	to.y = 0
	match state:
		State.INTRO:
			_face(to, 5.0, delta)
			if _age > 1.4:
				_enter(State.CHASE)
		State.CHASE:
			_face(to, 5.0, delta)
			if to.length() > 2.6:
				_move(-global_basis.z * WALK_SPEED[phase] * Game.danger_speed() * delta)
			if _age > CHASE_TIME[phase]:
				var pattern: Array = PATTERNS[phase]
				_enter(pattern[_turn % pattern.size()])
				_turn += 1
		State.WARN_CHARGE:
			if _age < CHARGE_WARN[phase] - AIM_LOCK:
				_face(to, 9.0, delta)
			if _age >= CHARGE_WARN[phase]:
				_aim = -global_basis.z
				_enter(State.CHARGE)
		State.CHARGE:
			if _move(_aim * CHARGE_SPEED[phase] * Game.danger_speed() * delta):
				_enter(State.DIZZY)
		State.DIZZY:
			if _age > DIZZY_TIME[phase]:
				_enter(State.RECOVER)
		State.RECOVER:
			if _age > RECOVER_TIME:
				_enter(State.CHASE)
		State.HURT:
			if _age > HURT_TIME:
				_turn = 0
				_enter(State.CHASE)
		State.WARN_SLAM:
			if _age >= SLAM_WARN[phase]:
				_enter(State.SLAM)
		State.SLAM:
			var share := minf(_age / SLAM_TIME, 1.0)
			global_position.y = center.y + SLAM_HEIGHT * 4.0 * share * (1.0 - share)
			if share >= 1.0:
				global_position.y = center.y
				_look.scale = Vector3(1.3, 0.6, 1.3) * SIZE
				Sfx.play(&"pound", 0.8, 3.0)
				Game.shake.emit(0.45)
				_add_hazard(RingScript.new())
				_enter(State.CHASE)
		State.WARN_PODS:
			_face(to, 5.0, delta)
			if _age >= PODS_WARN:
				_drop_pods(player)
				_enter(State.PODS)
		State.PODS:
			_face(to, 3.0, delta)
			if _age > PODS_TIME:
				_enter(State.CHASE)


## Marks on the floor what is about to be hit. Follows from the state, its age and the hazards
## alone, like the poses.
func _show_marks(delta: float) -> void:
	_marks.begin(delta)
	var phase := mini(hits, HEALTH - 1)
	var shown := smoothstep(0.0, 0.15, _age)
	match state:
		State.WARN_CHARGE:
			var ahead := -global_basis.z
			_marks.add_lane(global_position, ahead, _way_to_wall(ahead), TOUCH_RADIUS, _age / CHARGE_WARN[phase], shown)
		State.CHARGE:
			_marks.add_lane(global_position, _aim, _way_to_wall(_aim), TOUCH_RADIUS, 1.0)
		State.WARN_SLAM:
			_marks.add_wave(global_position, _far_wall(global_position), 0.0, _age / (SLAM_WARN[phase] + SLAM_TIME), shown)
		State.SLAM:
			_marks.add_wave(global_position, _far_wall(global_position), 0.0, (SLAM_WARN[phase] + _age) / (SLAM_WARN[phase] + SLAM_TIME))
	for hazard: Variant in _hazards:
		if not is_instance_valid(hazard) or hazard.is_queued_for_deletion():
			continue
		if hazard is PodScript:
			if hazard.progress() > 0.0:
				_marks.add_spot(hazard.global_position, PodScript.HIT_RADIUS, hazard.progress())
		elif hazard is RingScript and not hazard._hit:
			# What the ring has passed is safe again.
			var far := _far_wall(hazard.global_position)
			var passed: float = hazard.radius - RingScript.THICK
			if passed < far:
				_marks.add_wave(hazard.global_position, far, passed, 1.0)
	_marks.finish()


## Metres until the wall stops a charge in this direction.
func _way_to_wall(dir: Vector3) -> float:
	var from := global_position - center
	from.y = 0.0
	var along := from.dot(dir)
	var limit := arena_radius - WALL_GAP
	return maxf(sqrt(maxf(along * along - from.length_squared() + limit * limit, 0.0)) - along, 0.0)


## Metres from here to the farthest place of the floor.
func _far_wall(from: Vector3) -> float:
	return arena_radius + Vector2(from.x - center.x, from.z - center.z).length()


func _face(dir: Vector3, speed: float, delta: float) -> void:
	if dir.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-speed * delta))


## Moves over the floor; true when the wall stopped it.
func _move(step: Vector3) -> bool:
	var spot := global_position + step - center
	spot.y = 0
	var limit := arena_radius - WALL_GAP
	var stopped := spot.length() >= limit and spot.dot(step) > 0.0
	if spot.length() > limit:
		spot = spot.limit_length(limit)
	global_position = center + spot
	return stopped


func _add_hazard(hazard: Node3D) -> void:
	hazard.position = Vector3(global_position.x, center.y, global_position.z)
	# Rings and pods free themselves: do not keep their dead references for the whole fight.
	_hazards = _hazards.filter(func(h: Variant) -> bool: return is_instance_valid(h))
	_hazards.append(hazard)
	get_parent().add_child(hazard)


func _drop_pods(player: Node3D) -> void:
	var under := _flat_to(player).limit_length(arena_radius - 1.0)
	for i in POD_COUNT:
		var spot := under
		if i > 0:
			var angle := TAU * i / (POD_COUNT - 1) + _rng.randf_range(-0.3, 0.3)
			spot = (under + Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(3.5, 5.5)).limit_length(arena_radius - 1.0)
		var pod := PodScript.new()
		pod.wait = i * 0.12
		_add_hazard(pod)
		pod.global_position = center + spot


func _clear_hazards() -> void:
	for hazard in _hazards:
		if is_instance_valid(hazard):
			hazard.queue_free()
	_hazards.clear()
	_marks.clear()


## Nobody leaves the arena during the fight, not even over the low wall.
func _keep_inside(player: CharacterBody3D) -> void:
	var out := _flat_to(player)
	var limit := arena_radius + 0.1
	if out.length() <= limit or out.length() > limit + 6.0:
		return
	var away := out.normalized()
	player.global_position -= away * (out.length() - limit)
	var speed := player.velocity.dot(away)
	if speed > 0.0:
		player.velocity -= away * speed


func _check_touch(player: CharacterBody3D) -> void:
	var to := player.global_position - global_position
	var height := to.y
	to.y = 0
	var top := TOP_DIZZY if state == State.DIZZY else TOP
	if to.length() > TOUCH_RADIUS or height > top or height < -1.1:
		return
	var from_above: bool = player.velocity.y < -0.5 and height > top * 0.5
	if from_above or player.is_pounding():
		if is_vulnerable():
			Fx.hit_stop(self, 0.07)
			_take_hit()
		else:
			_shrug()
		var out := to.normalized() if to.length() > 0.2 else global_basis.z
		player.launch(out * 6.0 + Vector3.UP * 11.0)
	elif state not in [State.INTRO, State.DIZZY, State.RECOVER, State.HURT]:
		player.take_hit(global_position)


## The hit contract of CONTRACT.md.
func hit(from: Node3D, kind: StringName) -> void:
	if is_vulnerable():
		_take_hit(kind == &"attack" and is_instance_valid(from) and from.get(&"attack_hit") == 3)
	elif is_fighting() and state != State.HURT:
		_shrug()


## Hit at the wrong moment: a dull sound and a wobble, nothing else.
func _shrug() -> void:
	Sfx.play(&"land", 1.5, 2.0)
	_look.scale = Vector3(1.1, 0.85, 1.1) * SIZE
	if Time.get_ticks_msec() > _next_tip:
		_next_tip = Time.get_ticks_msec() + TIP_PAUSE_MSEC
		Game.toast.emit("Şimdi olmaz! Önce duvara çarpsın.")


func _take_hit(slam := false) -> void:
	hits += 1
	_set_flash(Color.WHITE, 1.0)
	Sfx.play(&"enemy", 0.7, 3.0)
	if not slam:
		Haptics.tap(&"stomp")
		if Calm.shake():
			Game.shake.emit(0.5)
	Parts.puff(get_parent(), global_position + Vector3.UP * 2.0, Color(1.0, 0.92, 0.5), 16, 6.0)
	var heart: Node3D = _hearts.get_child(HEALTH - hits)
	_heart_tween = create_tween()
	_heart_tween.tween_property(heart, "scale", Vector3.ONE * 1.8, 0.12)
	_heart_tween.tween_property(heart, "scale", Vector3.ONE * 0.05, 0.2)
	_heart_tween.tween_callback(heart.hide)
	if hits >= HEALTH:
		_lose()
	else:
		_enter(State.HURT)


## A slow hop with a somersault, a big pop, and a shower of coins.
func _lose() -> void:
	_clear_hazards()
	_enter(State.BEATEN)
	collision_layer = 0
	_flash_amount = 0.0
	_apply_flash()
	_stars.show()
	Sfx.play(&"hurt", 0.5, 3.0)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(_look, "position:y", 2.6, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_look, "scale", Vector3.ONE * SIZE, 0.2)
	tween.parallel().tween_property(_look, "rotation:x", -PI * 0.5, 0.55)
	tween.tween_property(_look, "position:y", 1.3, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_look, "rotation:x", -PI, 0.5)
	tween.tween_callback(_thud)
	tween.tween_property(_look, "scale", Vector3(1.15, 0.7, 1.15) * SIZE, 0.1)
	tween.tween_property(_look, "scale", Vector3.ONE * SIZE, 0.25)
	tween.tween_interval(0.5)
	tween.tween_property(_look, "scale", Vector3.ONE * SIZE * 1.25, 0.15)
	tween.tween_callback(_pop)


func _thud() -> void:
	Sfx.play(&"pound", 0.6, 4.0)
	Game.shake.emit(0.8)
	Parts.puff(get_parent(), global_position + Vector3.UP * 0.4, Color(1.0, 0.88, 0.75), 18, 6.0)


func _pop() -> void:
	_look.hide()
	_hearts.hide()
	_stars.hide()
	Sfx.play(&"friend", 0.8, 3.0)
	Game.shake.emit(0.6)
	for color: Color in [Color(1.0, 0.85, 0.3), Color(0.95, 0.35, 0.45), Color(0.65, 0.45, 0.95)]:
		Parts.puff(get_parent(), global_position + Vector3.UP * 1.4, color, 18, 8.0)
	CoinLoot.drop(get_parent(), global_position + Vector3.UP * 1.4, REWARD_COINS)
	Game.toast.emit("Homur pes etti! Yol açıldı!")
	beaten.emit()
