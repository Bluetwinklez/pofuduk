extends Node3D
## Third-person orbit camera with a title view that shows the player's face.
## Follows the interpolated player position in _process, so it is smooth at any frame rate.

const LOOK_SENSITIVITY := 0.005  ## radians per dragged pixel (1280x720 canvas)
const PITCH_MIN := deg_to_rad(-70.0)
const PITCH_MAX := deg_to_rad(12.0)
const PITCH_DEFAULT := deg_to_rad(-20.0)
const DISTANCE := 6.5
const FOCUS_HEIGHT := 1.15
const FOLLOW_RATE := 14.0
const HEIGHT_RATE_GROUND := 7.0
const HEIGHT_RATE_AIR := 1.8
const HEIGHT_LAG_UP := 2.2  ## the player may rise this far above the smoothed height
const HEIGHT_LAG_DOWN := 0.9

const AUTO_TURN_DELAY := 2.0
const AUTO_TURN_RATE := 1.1
const AUTO_PITCH_RATE := 0.7

const PROBE_RADIUS := 0.25
const PROBE_START_HEIGHT := 0.35
const MIN_DISTANCE := 0.6
const EASE_OUT_RATE := 4.0
const EASE_IN_RATE := 22.0  ## toward the player, as long as the camera itself stays in the open

## Something between camera and player: look over it from higher up when that shows more.
const LIFT := deg_to_rad(26.0)
const LIFT_GAIN := 1.2  ## metres of arm it must win
const LIFT_FROM := 0.75  ## only when less than this share of the arm is free
const LIFT_RATE := 3.5

## In the air the view goes back and tips down a little: the landing spot stays in sight.
const AIR_TILT := deg_to_rad(8.0)
const AIR_BACK := 0.9
const HIGH_TILT := deg_to_rad(16.0)  ## more, high above the ground
const HIGH_FROM := 3.0
const HIGH_TO := 6.5
const AIR_AFTER := 0.1  ## seconds in the air before it starts
const AIR_RATE := 4.0

const RECENTRE_RATE := 11.0
const RECENTRE_SECONDS := 0.7

## Places with a view of their own: nodes in this group with the meta "camera" =
## {radius, distance (added metres), pitch (radians, used while the camera helps)}.
const HINT_GROUP := &"camera_hint"
const HINT_RATE := 1.5
## The fight with a boss (level child "Boss"): farther, steeper, and the camera keeps to the boss.
const BOSS_HINT := {"distance": 2.4, "pitch": deg_to_rad(-29.0)}
const BOSS_TURN_RATE := 1.5

const FOV := 55.0
const MIN_HORIZONTAL_FOV := 58.0  ## keeps a portrait screen from becoming a slit
const MAX_FOV := 88.0

const TITLE_DISTANCE := 3.7
const TITLE_HEIGHT := 0.62
## On a wide, low screen (phones) the menu leaves less room: the animal stands higher and further away.
const TITLE_WIDE_DISTANCE := 4.7
const TITLE_WIDE_HEIGHT := 0.25
const TITLE_PITCH := deg_to_rad(-9.0)
const TITLE_SWING := 0.65
const TITLE_SWING_SPEED := 0.4
const TITLE_BLEND_SECONDS := 0.9

## In a long fall the view tips down so the landing spot comes into sight.
const FALL_TILT := deg_to_rad(13.0)
const FALL_TILT_SPEED := 14.0  ## m/s downward; an ordinary jump lands slower than this

const SHAKE_DECAY := 1.5
const SHAKE_OFFSET := 0.32
const SHAKE_ROLL := 0.05
const DIP := 0.11  ## metres the picture sinks after the hardest landing
const DIP_FROM := 0.35  ## landings lighter than this (an ordinary small hop) do not move it
const PULL_BACK := 0.6  ## metres farther away at roll and dive speed
const PULL_FROM := 6.0
const PULL_TO := 12.0

## The view goes ahead of a running player by this much.
const LOOK_AHEAD := 1.0
const LOOK_AHEAD_RATE := 2.2
const DRAG_HOLD := 0.4  ## seconds after a drag before the camera moves ahead again

## Pushed close to the player's back by a wall, the camera rises to look over the head.
const CLOSE_FROM := 1.4
const CLOSE_TO := 0.7
const CLOSE_LIFT := 0.9
const CLOSE_TILT := deg_to_rad(12.0)

## Level intro: a look at the landmark, then down into the normal view.
const INTRO_HOLD := 0.7
const INTRO_EASE := 1.8
const INTRO_SKIP := 0.3  ## seconds the rest takes after a touch or a key
const INTRO_PITCH_MIN := deg_to_rad(4.0)
const INTRO_PITCH_MAX := deg_to_rad(40.0)
const INTRO_FOV := 0.72  ## share of the normal opening: the landmark is far away

enum Intro { AUTO, OFF, ON }

## AUTO: not without a window and not in a run of a scene in res://tests/. Tests set OFF or ON.
static var intro_mode: int = Intro.AUTO
static var _intro_shown := ""  ## the last world built: "again" in the same level shows no intro

const Fx := preload("res://scripts/fx.gd")
const Motion := preload("res://scripts/motion.gd")

var target: Node3D
var camera: Camera3D
var yaw := 0.0
var pitch := PITCH_DEFAULT

var _focus := Vector3.ZERO  ## smoothed feet position
var _arm := DISTANCE
var _since_look := 100.0
var _title_time := 0.0
var _title_yaw := 0.0
var _blend := 0.0  ## 0 title view, 1 gameplay view
var _trauma := 0.0
var _fall_tilt := 0.0  ## 0..1
var _shake_time := 0.0
var _dip := Vector2.ZERO  ## spring: height and its speed
var _pull := 0.0  ## 0..1
var _ahead := Vector3.ZERO
var _close := 0.0  ## 0..1
var _intro := 0.0  ## 1 on the landmark, 0 normal view
var _intro_wait := 0.0
var _intro_time := INTRO_EASE
var _landmark := Vector3.ZERO
var _probe := SphereShape3D.new()
var _lift := 0.0  ## 0..1
var _air := 0.0  ## 0..1
var _air_time := 0.0
var _high := 0.0  ## 0..1
var _recentre := 0.0  ## seconds left
var _far := 0.0  ## metres added by the hint of this place
var _hint_pitch := PITCH_DEFAULT
var _boss: Node3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = PROBE_RADIUS
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.near = 0.1
	camera.far = 400.0
	add_child(camera)
	camera.make_current()
	Game.look_input.connect(_on_look_input)
	Game.recentre_requested.connect(recentre)
	Game.shake.connect(_on_shake)
	Game.respawn_requested.connect(_on_respawn)
	Game.state_changed.connect(_on_state_changed)
	if Game.state != Game.State.TITLE:
		_blend = 1.0
	if is_instance_valid(target):
		if target.has_signal(&"impact"):
			target.connect(&"impact", _on_impact)
		yaw = target.global_rotation.y
		_focus = target.global_position
		_update_view(0.0)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	_since_look += delta
	if Game.state == Game.State.TITLE:
		_title_time += delta
		_blend = 0.0
		yaw = target.global_rotation.y
		pitch = PITCH_DEFAULT
	else:
		_blend = minf(_blend + delta / TITLE_BLEND_SECONDS, 1.0)
	if Game.is_playing():
		_use_hint(delta)
		_run_recentre(delta)
		_auto_turn(delta)
	elif Game.state == Game.State.WON:
		yaw += 0.25 * Motion.turn() * delta
	var body := target as CharacterBody3D
	var falling := Game.is_playing() and body != null and not body.is_on_floor() and body.velocity.y < -FALL_TILT_SPEED
	_fall_tilt = move_toward(_fall_tilt, 1.0 if falling else 0.0, delta * (2.5 if falling else 3.5))
	var pace := Vector2(body.velocity.x, body.velocity.z).length() if body and Game.is_playing() else 0.0
	_pull = lerpf(_pull, smoothstep(PULL_FROM, PULL_TO, pace), 1.0 - exp(-3.0 * delta))
	_air_time = _air_time + delta if Game.is_playing() and body and not body.is_on_floor() else 0.0
	_air = lerpf(_air, 1.0 if _air_time > AIR_AFTER else 0.0, 1.0 - exp(-AIR_RATE * delta))
	var ground: Dictionary = target.ground_below() if _air_time > AIR_AFTER and target.has_method(&"ground_below") else {}
	_high = lerpf(_high, smoothstep(HIGH_FROM, HIGH_TO, ground.get("height", 0.0)), 1.0 - exp(-AIR_RATE * delta))
	_look_ahead(delta, body)
	_run_intro(delta, pace)
	_follow(delta)
	_update_view(delta)


func _follow(delta: float) -> void:
	var goal := target.get_global_transform_interpolated().origin
	var flat := 1.0 - exp(-FOLLOW_RATE * delta)
	_focus.x = lerpf(_focus.x, goal.x, flat)
	_focus.z = lerpf(_focus.z, goal.z, flat)
	var body := target as CharacterBody3D
	var grounded := body == null or body.is_on_floor()
	var rate := HEIGHT_RATE_GROUND if grounded else HEIGHT_RATE_AIR
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-rate * delta))
	_focus.y = clampf(_focus.y, goal.y - HEIGHT_LAG_UP, goal.y + HEIGHT_LAG_DOWN)


## Turns gently behind the player. The sine keeps the camera still when the player runs
## straight toward it, so it never flips around.
func _auto_turn(delta: float) -> void:
	if not Game.setting("cam_assist"):
		return
	var body := target as CharacterBody3D
	if body == null or _since_look < AUTO_TURN_DELAY:
		return
	var flat := Vector2(body.velocity.x, body.velocity.z)
	if _boss:
		var to := _boss.global_position - target.global_position
		if Vector2(to.x, to.z).length() > 2.0:
			yaw += sin(angle_difference(yaw, atan2(-to.x, -to.z)) * 0.5) * 2.0 * BOSS_TURN_RATE * Motion.turn() * delta
		pitch = lerpf(pitch, _hint_pitch, 1.0 - exp(-AUTO_PITCH_RATE * Motion.turn() * 2.0 * delta))
		return
	if flat.length() < 2.0:
		return
	var diff := angle_difference(yaw, atan2(-flat.x, -flat.y))
	yaw += sin(diff) * AUTO_TURN_RATE * Motion.turn() * minf(flat.length() / 7.0, 1.0) * delta
	pitch = lerpf(pitch, _hint_pitch, 1.0 - exp(-AUTO_PITCH_RATE * Motion.turn() * delta))


## Behind the player, quickly but without a cut.
func recentre() -> void:
	if Game.is_playing():
		_recentre = RECENTRE_SECONDS


func _run_recentre(delta: float) -> void:
	if _recentre <= 0.0:
		return
	_recentre -= delta
	var share := 1.0 - exp(-RECENTRE_RATE * delta)
	yaw = wrapf(lerp_angle(yaw, target.global_rotation.y, share), -PI, PI)
	pitch = lerpf(pitch, _hint_pitch, share)


## Reads what the place asks for: the boss that is fought, else a node in HINT_GROUP in reach.
func _use_hint(delta: float) -> void:
	var hint := {}
	_boss = null
	var level := get_parent().get_node_or_null(^"Level")
	var boss: Node3D = level.get_node_or_null(^"Boss") if level else null
	if boss and boss.has_method(&"is_fighting") and boss.is_fighting():
		_boss = boss
		hint = BOSS_HINT
	else:
		for place: Node3D in get_tree().get_nodes_in_group(HINT_GROUP):
			var wants: Dictionary = place.get_meta(&"camera", {})
			if place.global_position.distance_to(target.global_position) < float(wants.get("radius", 0.0)):
				hint = wants
				break
	_far = lerpf(_far, float(hint.get("distance", 0.0)), 1.0 - exp(-HINT_RATE * delta))
	_hint_pitch = float(hint.get("pitch", PITCH_DEFAULT))


## Shows more of the way in front of a running player.
func _look_ahead(delta: float, body: CharacterBody3D) -> void:
	var goal := Vector3.ZERO
	if Game.is_playing() and body and _since_look > DRAG_HOLD and Game.setting("cam_assist"):
		goal = (Vector3(body.velocity.x, 0.0, body.velocity.z) / 7.0).limit_length(1.0) * LOOK_AHEAD
	_ahead = _ahead.lerp(goal, 1.0 - exp(-LOOK_AHEAD_RATE * delta))


# --- Level intro ---

## Called by main.gd when a level starts without the title. The landmark is the level's optional
## `landmark_position`, else the goal.
func play_intro(level: Node3D) -> void:
	var id: String = "hub" if Game.in_hub else Game.level_id()
	var again := id == _intro_shown
	_intro_shown = id
	if again or Game.in_hub or intro_mode == Intro.OFF or (intro_mode == Intro.AUTO and _is_test_run()):
		return
	var place: Variant = level.get(&"landmark_position")
	if not place is Vector3:
		var goal := level.get_node_or_null("Goal") as Node3D
		if goal == null:
			return
		place = goal.global_position + Vector3.UP * 2.0
	_landmark = place
	_intro = 1.0
	_intro_wait = INTRO_HOLD
	_intro_time = INTRO_EASE


func is_intro_running() -> bool:
	return _intro > 0.0


func skip_intro() -> void:
	_intro_wait = 0.0
	_intro_time = INTRO_SKIP


func _run_intro(delta: float, pace: float) -> void:
	if _intro <= 0.0:
		return
	if pace > 0.5 or Game.state != Game.State.PLAYING:
		skip_intro()
	# The first frames of a level can be very long.
	var step := minf(delta, 0.05)
	if _intro_wait > 0.0:
		_intro_wait -= step
	elif Motion.reduced():
		_intro = 0.0  # no flight back: a cut after the look at the landmark
	else:
		_intro = maxf(_intro - step / _intro_time, 0.0)


func _input(event: InputEvent) -> void:
	if _intro > 0.0 and event.is_pressed() and not event.is_echo():
		skip_intro()


static func _is_test_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for argument in OS.get_cmdline_args():
		if argument.contains("tests/"):
			return true
	return false


func _update_view(delta: float) -> void:
	if Game.state == Game.State.TITLE:
		_title_yaw = target.global_rotation.y + PI + sin(_title_time * TITLE_SWING_SPEED * Motion.turn()) * TITLE_SWING
	var t := smoothstep(0.0, 1.0, _blend)
	var view_yaw := lerp_angle(_title_yaw, yaw, t)
	var view_pitch := lerpf(TITLE_PITCH, pitch, t)
	var tilt := maxf(FALL_TILT * smoothstep(0.0, 1.0, _fall_tilt), AIR_TILT * _air + HIGH_TILT * _high)
	var moves := Motion.camera_move()  # no airborne tilt or pull-back with reduced motion
	view_pitch = maxf(view_pitch - tilt * moves * t, PITCH_MIN)
	var wide := smoothstep(1.4, 1.75, get_viewport().get_visible_rect().size.aspect())
	var distance := lerpf(lerpf(TITLE_DISTANCE, TITLE_WIDE_DISTANCE, wide), DISTANCE + (PULL_BACK * _pull + AIR_BACK * _air) * moves + _far, t)

	# From the player's real position to the smoothed focus, then back along the arm.
	var feet := target.get_global_transform_interpolated().origin
	var start := feet + Vector3.UP * PROBE_START_HEIGHT
	var pivot := _focus + Vector3.UP * lerpf(lerpf(TITLE_HEIGHT, TITLE_WIDE_HEIGHT, wide), FOCUS_HEIGHT, t) + _ahead * t
	pivot = start + (pivot - start) * _free_fraction(start, pivot)
	view_pitch = _look_over(pivot, view_pitch, view_yaw, distance, delta, t)
	var look := Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0))
	var room := distance * _free_fraction(pivot, pivot + look.z * distance)
	var free := maxf(room, MIN_DISTANCE)
	if delta <= 0.0 or t < 1.0:
		_arm = free
	else:
		_arm = lerpf(_arm, free, 1.0 - exp(-(EASE_IN_RATE if free < _arm else EASE_OUT_RATE) * delta))
	if _arm > room and not _in_the_open(pivot, pivot + look.z * _arm):
		_arm = free
	var place := pivot + look.z * (_arm if _arm > free else minf(_arm, room))
	var close := smoothstep(CLOSE_FROM, CLOSE_TO, _arm) * t
	_close = close if delta <= 0.0 else lerpf(_close, close, 1.0 - exp(-8.0 * delta))
	if _close > 0.001:
		var up := Vector3.UP * CLOSE_LIFT * _close
		place += up * _free_fraction(place, place + up)
		look = Basis.from_euler(Vector3(maxf(view_pitch - CLOSE_TILT * _close, PITCH_MIN), view_yaw, 0.0))
	if _intro > 0.0:
		var to := _landmark - place
		var share := smoothstep(0.0, 1.0, _intro)
		var up_there := clampf(atan2(to.y, Vector2(to.x, to.z).length()), INTRO_PITCH_MIN, INTRO_PITCH_MAX)
		look = Basis.from_euler(Vector3(lerpf(view_pitch, up_there, share), lerp_angle(view_yaw, atan2(-to.x, -to.z), share), 0.0))
	global_transform = Transform3D(look, place)
	_update_fov()
	_update_shake(delta)


## Raises the view over something that takes most of the arm, if there is more room up there.
func _look_over(pivot: Vector3, view_pitch: float, view_yaw: float, distance: float, delta: float, t: float) -> float:
	var goal := 0.0
	if t >= 1.0 and delta > 0.0 and _intro <= 0.0:
		var level_look := Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0))
		var room := distance * _free_fraction(pivot, pivot + level_look.z * distance)
		if room < distance * LIFT_FROM:
			var high := Basis.from_euler(Vector3(maxf(view_pitch - LIFT, PITCH_MIN), view_yaw, 0.0))
			if distance * _free_fraction(pivot, pivot + high.z * distance) > room + LIFT_GAIN:
				goal = 1.0
	_lift = lerpf(_lift, goal, 1.0 - exp(-LIFT_RATE * delta))
	return maxf(view_pitch - LIFT * _lift, minf(view_pitch, PITCH_MIN))


## True when a camera beyond an obstacle is neither inside it nor touching it: then it may take a
## moment to come in. Seen from inside, walls have no front side.
func _in_the_open(pivot: Vector3, place: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(place, pivot, Game.WORLD)
	ray.hit_back_faces = false
	var back := PhysicsRayQueryParameters3D.create(pivot, place, Game.WORLD)
	if target is CollisionObject3D:
		ray.exclude = [(target as CollisionObject3D).get_rid()]
		back.exclude = ray.exclude
	if space.intersect_ray(ray).is_empty() and not space.intersect_ray(back).is_empty():
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, place)
	query.collision_mask = Game.WORLD
	return space.intersect_shape(query, 1).is_empty()


## How much of the way from `from` to `to` is free of world geometry, 0..1.
func _free_fraction(from: Vector3, to: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = Game.WORLD
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var result := get_world_3d().direct_space_state.cast_motion(query)
	return result[0] if result.size() > 0 else 1.0


func _update_fov() -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var needed := rad_to_deg(2.0 * atan(tan(deg_to_rad(MIN_HORIZONTAL_FOV) * 0.5) / aspect))
	camera.fov = clampf(needed, FOV, MAX_FOV) * lerpf(1.0, INTRO_FOV if Motion.camera_move() > 0.0 else 1.0, smoothstep(0.0, 1.0, _intro))


func _update_shake(delta: float) -> void:
	_trauma = maxf(_trauma - SHAKE_DECAY * delta, 0.0)
	var amount := _trauma * _trauma
	_shake_time += delta * 30.0
	_dip = Fx.spring(_dip, 0.0, 3.6, 0.6, delta)
	if absf(_dip.x) < 0.0005 and absf(_dip.y) < 0.02:
		_dip = Vector2.ZERO
	if Motion.reduced():
		_trauma = 0.0  # also what was running when the setting was switched
		_dip = Vector2.ZERO
		amount = 0.0
	camera.position = Vector3(sin(_shake_time * 1.7), sin(_shake_time * 2.3), 0.0) * SHAKE_OFFSET * amount \
			+ Vector3(0.0, _dip.x, 0.0)
	camera.rotation = Vector3(0.0, 0.0, sin(_shake_time * 1.1) * SHAKE_ROLL * amount)


func _on_look_input(delta: Vector2) -> void:
	if not Game.is_playing():
		return
	_since_look = 0.0
	var turn: float = LOOK_SENSITIVITY * float(Game.setting("sensitivity"))
	_recentre = 0.0
	yaw = wrapf(yaw - delta.x * turn * (-1.0 if Game.setting("invert_x") else 1.0), -PI, PI)
	pitch = clampf(pitch - delta.y * turn * (-1.0 if Game.setting("invert_y") else 1.0), PITCH_MIN, PITCH_MAX)


func _on_shake(amount: float) -> void:
	if not Motion.shake():
		return
	_trauma = minf(_trauma + amount, 1.0)


## A landing pushes the picture down once; the spring brings it back.
func _on_impact(power: float) -> void:
	if not Motion.shake():
		return
	# Half of the start speed is lost to the damping before the lowest point.
	_dip.y -= maxf(power - DIP_FROM, 0.0) / (1.0 - DIP_FROM) * DIP * TAU * 3.6 * 2.0


## Cut to the checkpoint instead of sweeping across the level.
func _on_respawn(xform: Transform3D) -> void:
	yaw = xform.basis.get_euler().y
	pitch = PITCH_DEFAULT
	_focus = xform.origin
	_arm = DISTANCE
	_since_look = 0.0
	_fall_tilt = 0.0
	_dip = Vector2.ZERO
	_pull = 0.0
	_ahead = Vector3.ZERO
	_close = 0.0
	_lift = 0.0
	_air = 0.0
	_air_time = 0.0
	_high = 0.0
	_recentre = 0.0


func _on_state_changed(state: int) -> void:
	# "Play again" starts at once: no blend from a title view that was never shown.
	if state == Game.State.PLAYING and _title_time < 0.1:
		_blend = 1.0
