extends Node3D
## Third-person orbit camera with a title view that shows the player's face.
## Follows the interpolated player position in _process, so it is smooth at any frame rate.

const LOOK_SENSITIVITY := 0.005  ## radians per dragged pixel (1280x720 canvas)
const PITCH_MIN := deg_to_rad(-70.0)
const PITCH_MAX := deg_to_rad(12.0)
const PITCH_DEFAULT := deg_to_rad(-20.0)
const DISTANCE := 6.5
const REACH: Array[float] = [0.9, 1.0, 1.15]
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
const ARM_FLOOR := 3.0
## A block whose top is higher above the animal's feet than this is a wall or a tower, not a terrace
## to look from: the lens stays inside it and it is opened like a house.
const TERRACE_MOST := 6.5  ## metres
const LIFT_RATE := 7.0  ## m/s; how fast the lens rises out of a terrace it would be inside
const MAX_RISE := deg_to_rad(12.0)
const PITCH_CAP := deg_to_rad(48.0)
const RISE_RATE := 5.0
const FALL_RATE := 3.0
## The opening stays this long after the last thing in the way: no flicker along posts and fences.
const CUT_HOLD := 0.6
## Once open it stays at least this long, so it turns on or off at most twice in a second.
const CUT_LEAST := 1.0
const THIN := 1.4  ## metres; a post, lamp or trunk no wider than this gets a small opening
const RUN_STEP := 0.345
const NEED_SHARE := 0.75

## Where there is no room at all (a low roof) the opening gets wider as the camera comes near.
const NEAR_FOV := 76.0
const NEAR_FOV_FROM := 3.8  ## metres to the middle of the body
const NEAR_FOV_TO := 1.8
const NEAR_FOV_RATE := 8.0

## If a standing player stays hidden, ease round to a clear view.
const SWING_AFTER := 0.3
const SWING_PACE := 2.0  ## m/s; from here on the player is running
const SWING_RATE := 4.5
const SWING_LEAST := 0.5  ## radians/s, so that the end does not creep
const SWING_GAIN := 1.2  ## metres it must win when no direction is really free
const SWING_MOST := 2.0  ## radians/s
const SWING_ANGLES: Array[float] = [12.0, 25.0, 40.0, 60.0, 80.0, 105.0, 130.0, 155.0, 180.0]
const SWING_RETRY := 2.0  ## seconds before trying again when no direction won
const SWING_MOVE := 0.5  ## metres moved to try again sooner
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

## Near the animal the view tips just so far that its feet stay in the picture, or its middle is in
## the middle when it does not fit.
const BODY_HEIGHT := 1.1
const BODY_RADIUS := 0.38
const BODY_EDGE := 0.94  ## of the half picture

## Level intro: a look at the landmark, then down into the normal view.
const INTRO_HOLD := 0.7
const INTRO_EASE := 1.8
const INTRO_SKIP := 0.3  ## seconds the rest takes after a touch or a key
const INTRO_LONG_FRAMES := 3  ## the first pictures of a level can be very long: they hardly count
const INTRO_PITCH_MIN := deg_to_rad(4.0)
const INTRO_PITCH_MAX := deg_to_rad(40.0)
const INTRO_FOV := 0.72  ## share of the normal opening: the landmark is far away

enum Intro { AUTO, OFF, ON }

## AUTO: not without a window and not in a run of a scene in res://tests/. Tests set OFF or ON.
static var intro_mode: int = Intro.AUTO
static var _intro_shown := ""  ## the last world built: "again" in the same level shows no intro

const Fx := preload("res://scripts/fx.gd")
const Motion := preload("res://scripts/motion.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Cutout := preload("res://scripts/cutout.gd")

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
var _intro_frames := 0
var _last_usec := 0
var _landmark := Vector3.ZERO
var _gate_card := false
var _card_tilt := 0.0
var _steep := 0.0  ## extra pitch over a wall, radians
var _cut := true  ## the next picture goes straight to its place
var _cut_hold := 0.0
var _lift := 0.0  ## metres the lens stands above its orbit, on a terrace
var _wide_hold := 0.0
var _open_time := 0.0  ## seconds since the opening last turned on
var _sweep := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var cam21_ahead := Vector3.ZERO  ## where the hole ends: the next landing spot
var _probe := SphereShape3D.new()
var _tight_time := 0.0  ## seconds with scenery across the view
var _swing := NAN  ## direction the camera turns to, NAN when it does not
var _swing_wait := 0.0  ## seconds blocked before looking for a better direction
var _search_angle := -1  ## next pair in SWING_ANGLES, -1 when not searching
var _search_position := Vector3.ZERO
var _search_yaw := 0.0
var _search_pitch := PITCH_DEFAULT
var _search_distance := DISTANCE
var _search_most := 0.0
var _search_best := NAN
var _search_retry := 0.0  ## seconds left after a search without a better direction
var _air := 0.0  ## 0..1
var _air_time := 0.0
var _high := 0.0  ## 0..1
var _recentre := 0.0  ## seconds left
var _far := 0.0  ## metres added by the hint of this place
var _hint_pitch := PITCH_DEFAULT
var _boss: Node3D
## Levels can set the horizontal opening and the framing used against a wall.
var _least_across := MIN_HORIZONTAL_FOV
var _close_fov := NEAR_FOV


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = PROBE_RADIUS
	if target is CollisionObject3D:
		_ray.exclude = [(target as CollisionObject3D).get_rid()]
	_sweep.exclude = _ray.exclude
	_sweep.shape = _probe
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.near = 0.1
	camera.far = 400.0
	add_child(camera)
	camera.make_current()
	var level := get_parent().get_node_or_null(^"Level")
	var view: Variant = level.get(&"camera_view") if level else null
	if view is Dictionary:
		_least_across = view.get("across", MIN_HORIZONTAL_FOV)
		_close_fov = view.get("close_fov", NEAR_FOV)
	Game.gate_near.connect(_on_gate_near)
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
		pitch = _pitch_at(_focus)
		_hint_pitch = pitch
		_update_view(0.0)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	_since_look += delta
	if Game.state == Game.State.TITLE:
		_title_time += delta
		_blend = 0.0
		yaw = target.global_rotation.y
		pitch = _pitch_at(target.global_position)
	else:
		_blend = minf(_blend + delta / TITLE_BLEND_SECONDS, 1.0)
	if Game.is_playing():
		_use_hint(delta)
		_run_recentre(delta)
		_auto_turn(delta)
		_run_swing(delta)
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
	var goal := _feet()
	var flat := 1.0 - exp(-FOLLOW_RATE * delta)
	_focus.x = lerpf(_focus.x, goal.x, flat)
	_focus.z = lerpf(_focus.z, goal.z, flat)
	var body := target as CharacterBody3D
	var grounded := body == null or body.is_on_floor()
	var rate := HEIGHT_RATE_GROUND if grounded else HEIGHT_RATE_AIR
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-rate * delta))
	_focus.y = clampf(_focus.y, goal.y - HEIGHT_LAG_UP, goal.y + HEIGHT_LAG_DOWN)


## Where the player is drawn. After a cut the interpolated position can still be the old place.
func _feet() -> Vector3:
	return target.global_position if _cut else target.get_global_transform_interpolated().origin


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
	if not is_nan(_swing):
		return  # one turn at a time
	var diff := angle_difference(yaw, atan2(-flat.x, -flat.y))
	yaw += sin(diff) * AUTO_TURN_RATE * Motion.turn() * minf(flat.length() / 7.0, 1.0) * delta
	pitch = lerpf(pitch, _hint_pitch, 1.0 - exp(-AUTO_PITCH_RATE * Motion.turn() * delta))


## Behind the player, quickly but without a cut.
func recentre() -> void:
	if Game.is_playing():
		_recentre = RECENTRE_SECONDS
		_search_retry = 0.0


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
		hint = boss.get_meta(&"boss_camera", BOSS_HINT)
	else:
		hint = _hint_at(target.global_position)
	_far = lerpf(_far, float(hint.get("distance", 0.0)), 1.0 - exp(-HINT_RATE * delta))
	_hint_pitch = float(hint.get("pitch", PITCH_DEFAULT))


## What the place of this kind at `pos` asks for, {} where there is none.
func _hint_at(pos: Vector3) -> Dictionary:
	for place: Node3D in get_tree().get_nodes_in_group(HINT_GROUP):
		var wants: Dictionary = place.get_meta(&"camera", {})
		if place.global_position.distance_to(pos) < float(wants.get("radius", 0.0)):
			return wants
	return {}


func _pitch_at(pos: Vector3) -> float:
	return float(_hint_at(pos).get("pitch", PITCH_DEFAULT))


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
	_intro_frames = 0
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
	# Real time: a slow phone gives the engine less than that, and the landmark would hide the
	# animal for many seconds. A gap of over a second is a hidden page.
	var now := Time.get_ticks_usec()
	var real := (now - _last_usec) * 0.000001
	_last_usec = now
	_intro_frames += 1
	var step := minf(delta, 0.05)
	if _intro_frames > INTRO_LONG_FRAMES:
		step = maxf(delta, real if real < 1.0 else 0.0)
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
	var distance := lerpf(lerpf(TITLE_DISTANCE, TITLE_WIDE_DISTANCE, wide), _reach() + (PULL_BACK * _pull + AIR_BACK * _air) * moves + _far, t)

	# From the player's real position to the smoothed focus, then back along the arm.
	var feet := _feet()
	var pivot := _focus + Vector3.UP * lerpf(lerpf(TITLE_HEIGHT, TITLE_WIDE_HEIGHT, wide), FOCUS_HEIGHT, t) + _ahead * t
	var playing := t >= 1.0 and _intro <= 0.0
	var snap := delta <= 0.0 or t < 1.0 or _cut
	_cut = delta <= 0.0
	# Keep the orbit, even through a solid. Only rise if one small tilt clears the view.
	var rise := 0.0
	var back := Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0)).z
	if playing and view_pitch > -PITCH_CAP and _is_covered(pivot, pivot + back * distance):
		var higher := maxf(view_pitch - MAX_RISE + _card_tilt, -PITCH_CAP + _card_tilt)
		var high_back := Basis.from_euler(Vector3(higher, view_yaw, 0.0)).z
		if not _is_covered(pivot, pivot + high_back * distance):
			rise = maxf(0.0, view_pitch - higher)
	_steep = rise if snap else lerpf(_steep, rise, 1.0 - exp(-(RISE_RATE if rise > _steep else FALL_RATE) * delta))
	var arm_pitch := maxf(view_pitch - minf(_steep, MAX_RISE - _card_tilt), PITCH_MIN)
	var look := Basis.from_euler(Vector3(arm_pitch, view_yaw, 0.0))
	_arm = maxf(distance, ARM_FLOOR)
	var place := pivot + look.z * _arm
	if not snap and _may_turn():
		place = (global_position - Vector3.UP * _lift).move_toward(place, RUN_STEP * delta * 60.0)
	var ground := _ground_limit(feet, place)
	place.y = maxf(place.y, ground)
	var lift := maxf(0.0, _terrace(feet, place) - place.y)
	_lift = lift if snap else move_toward(_lift, lift, LIFT_RATE * delta)
	place.y += _lift
	var near := smoothstep(NEAR_FOV_FROM, NEAR_FOV_TO, place.distance_to(feet + Vector3.UP * BODY_HEIGHT * 0.5)) * t
	_close = near if snap else lerpf(_close, near, 1.0 - exp(-NEAR_FOV_RATE * delta))
	_update_fov()
	# The village card covers the bottom centre on a phone. Aim slightly lower
	# while it is up so the feet stay above it, without moving the orbit.
	var card := deg_to_rad(5.0) if _gate_card else 0.0
	_card_tilt = card if snap else lerpf(_card_tilt, card, 1.0 - exp(-14.0 * delta))
	var down := _keep_whole(feet, place, maxf(PITCH_MIN, arm_pitch - _card_tilt), t)
	look = Basis.from_euler(Vector3(down, view_yaw, 0.0))
	if _intro > 0.0:
		var to := _landmark - place
		var share := smoothstep(0.0, 1.0, _intro)
		var up_there := clampf(atan2(to.y, Vector2(to.x, to.z).length()), INTRO_PITCH_MIN, INTRO_PITCH_MAX)
		look = Basis.from_euler(Vector3(lerpf(view_pitch, up_there, share), lerp_angle(view_yaw, atan2(-to.x, -to.z), share), 0.0))
	global_transform = Transform3D(look, place)
	_update_shake(delta)
	if camera.global_position.y < ground:
		camera.global_position.y = ground
	# The pause screen keeps the opening as it is (in a room this rig runs on behind it).
	if Game.state != Game.State.PAUSED:
		_update_cut(feet, delta, playing and Game.is_playing())


func _hit(from: Vector3, to: Vector3, mask := Game.WORLD) -> Dictionary:
	_ray.from = from
	_ray.to = to
	_ray.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_ray(_ray)


## The lowest the lens may be: over the water, and over the ground about as high as the animal's.
func _ground_limit(feet: Vector3, place: Vector3) -> float:
	var water := Fx.water_y
	if Fx.surface.is_valid():
		var surface: Vector3 = Fx.surface.call(place)
		water = surface.y
		for pool: Node in get_tree().get_nodes_in_group(&"pools"):
			var sheet: Array = pool.get_meta(&"pool")
			if (sheet[0] as Rect2).has_point(Vector2(place.x, place.z)):
				water = maxf(water, sheet[1])
	var low := maxf(feet.y + 0.3, water + 0.35)
	var top := Vector3(place.x, maxf(place.y, low) + 2.0, place.z)
	var hit := _hit(top, Vector3(place.x, low - 0.3, place.z))
	if hit.is_empty() or hit.normal.y <= 0.7:
		return low
	return low if hit.position.y > feet.y + 1.2 else maxf(low, hit.position.y + 0.3)


## The height that brings the lens out of a higher terrace or island it is inside, else its own.
## Probes down from well above. Wide terrain hulls count; roofs, crowns and arches do not. Slabs may
## lie on one another: the lens is lifted until it is in none.
func _terrace(feet: Vector3, place: Vector3) -> float:
	var from := Vector3(place.x, feet.y + TERRACE_MOST + 1.0, place.z)
	var to := Vector3(place.x, feet.y + 1.2, place.z)
	var slabs: Array[Vector2] = []  # bottom, top
	for i in 6:
		if from.y <= to.y:
			break
		var hit := _hit(from, to)
		if hit.is_empty():
			break
		from.y = hit.position.y - 0.05
		var body: CollisionObject3D = hit.collider
		var node := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if hit.normal.y <= 0.7 or node == null or not (node.shape is ConvexPolygonShape3D or node.shape is BoxShape3D):
			continue
		var box: AABB = node.global_transform * _bounds(node.shape)
		if minf(box.size.x, box.size.z) >= 7.0 and hit.position.y <= feet.y + TERRACE_MOST:
			slabs.append(Vector2(box.position.y, hit.position.y))
	var out := place.y
	for i in slabs.size():
		for slab in slabs:
			if out < slab.y + 0.3 and out > slab.x - 0.5:
				out = slab.y + 0.3
	return out


## Local bounds of the primitive shapes used for level collision.
static func _bounds(shape: Shape3D) -> AABB:
	var size := Vector3.ONE * 1000.0
	if shape is BoxShape3D:
		size = shape.size
	elif shape is CylinderShape3D or shape is CapsuleShape3D:
		size = Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0)
	elif shape is SphereShape3D:
		size = Vector3.ONE * shape.radius * 2.0
	elif shape is ConvexPolygonShape3D and not shape.points.is_empty():
		var out := AABB(shape.points[0], Vector3.ZERO)
		for point: Vector3 in shape.points:
			out = out.expand(point)
		return out
	return AABB(size * -0.5, size)


## A grounded target ends at the first wall. Never aim through it at unreachable ground.
func _landing(feet: Vector3) -> Vector3:
	var ring := target.get_node_or_null(^"LandingRing") as Node3D
	if ring and ring.visible:
		return ring.global_position
	var step := -target.global_basis.z * 2.0
	var start := feet + Vector3.UP * 0.55
	var wall := _hit(start, start + step)
	if not wall.is_empty():
		step = step.limit_length(maxf(0.0, start.distance_to(wall.position) - BODY_RADIUS))
	var ground := _hit(start + step, feet + step - Vector3.UP * 0.55)
	if not ground.is_empty() and (ground.normal as Vector3).y > 0.7:
		return ground.position
	return feet + step


## Probe from the animal outwards: a ray starting inside a closed house can miss it.
## A large thing gets the wide opening; a thin one a small opening, and only when it really
## crosses a line to the animal or to the landing, not when it merely passes close by.
func _update_cut(feet: Vector3, delta: float, playing: bool) -> void:
	var chest := feet + Vector3.UP * (BODY_HEIGHT * 0.5)
	var eye := camera.global_position
	cam21_ahead = _landing(feet)
	var mask := Game.WORLD | Parts.CAMERA_OBSTACLE_LAYER
	var blocked := false
	var wide := false
	if playing:
		var swept := _free_fraction(chest, eye, mask) < 1.0
		_tight_time = _tight_time + delta if swept else 0.0
		for point: Vector3 in [chest, feet + Vector3.UP * BODY_HEIGHT, feet + Vector3.UP * 0.05, cam21_ahead + Vector3.UP * 0.05]:
			var found := _in_way(point, eye, feet.y, mask)
			blocked = blocked or found > 0
			wide = wide or found > 1
			if wide:
				break
		# Something large beside the line: an edge of a wall or roof still covers the animal.
		if swept and not wide:
			_sweep.transform.origin = chest.lerp(eye, _free_fraction(chest, eye, mask)) + (eye - chest).normalized() * 0.1
			_sweep.motion = Vector3.ZERO
			_sweep.collision_mask = mask
			for found: Dictionary in get_world_3d().direct_space_state.intersect_shape(_sweep, 4):
				wide = wide or not _is_thin(found)
			blocked = blocked or wide
	else:
		_tight_time = 0.0
	_cut_hold = CUT_HOLD if blocked else maxf(0.0, _cut_hold - delta)
	_open_time = _open_time + delta if _cut_hold > 0.0 else 0.0
	if _cut_hold > 0.0 and _open_time < CUT_LEAST:
		_cut_hold = maxf(_cut_hold, delta * 2.0)
	_wide_hold = CUT_HOLD if wide else maxf(0.0, _wide_hold - delta)
	Cutout.update(camera, chest, playing and _cut_hold > 0.0, delta, feet.y, cam21_ahead, _wide_hold > 0.0)


## What crosses the line from `from` to the lens: 0 nothing, 1 only thin things, 2 something large.
## The floor under the feet does not count.
func _in_way(from: Vector3, eye: Vector3, floor_y: float, mask: int) -> int:
	var out := 0
	var on := (eye - from).normalized() * 0.05
	for i in 4:
		var hit := _hit(from, eye, mask)
		if hit.is_empty():
			return out
		if (hit.normal as Vector3).y <= 0.7 or (hit.position as Vector3).y > floor_y + 0.01:
			if not _is_thin(hit):
				return 2
			out = 1
		from = hit.position + on
		if from.distance_squared_to(eye) < 0.04:
			return out
	return out


## A ray hit or shape hit on a shape with a small footprint.
func _is_thin(hit: Dictionary) -> bool:
	var body := hit.collider as CollisionObject3D
	if body == null:
		return false
	var node := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
	if node == null or node.shape == null:
		return false
	var box: AABB = node.global_transform * _bounds(node.shape)
	return maxf(box.size.x, box.size.z) <= THIN


## The pitch at which the whole animal is in the picture, `now` if it is.
func _keep_whole(feet: Vector3, place: Vector3, now: float, t: float) -> float:
	var flat := Vector2(place.x - feet.x, place.z - feet.z).length()
	if t < 1.0:
		return now
	var near := maxf(flat - BODY_RADIUS, 0.1)
	var half := deg_to_rad(camera.fov) * 0.5 * BODY_EDGE
	var up := place.y - feet.y
	# The lowest edge is the near one from above; the top is the near one from below, else the far one.
	var low := -atan2(up, near)
	var high := -atan2(up - BODY_HEIGHT, flat + BODY_RADIUS if up > BODY_HEIGHT else near)
	if high - low > half * 2.0:
		return clampf((high + low) * 0.5, -PI * 0.49, PI * 0.49)
	return clampf(now, high - half, low + half)


## Turns a view that stays blocked to a better direction. Not while the player looks around or runs.
func _run_swing(delta: float) -> void:
	_search_retry = maxf(_search_retry - delta, 0.0)
	if target.global_position.distance_to(_search_position) >= SWING_MOVE:
		_search_retry = 0.0
	var blocked := _tight_time > 0.0
	_swing_wait = _swing_wait + delta if blocked else 0.0
	if not blocked:
		_search_angle = -1
	if not _can_swing():
		_swing = NAN
		_search_angle = -1
		return
	if is_nan(_swing):
		if _swing_wait < SWING_AFTER or _search_retry > 0.0:
			return
		_swing = _better_yaw()
		if _search_angle >= 0:
			return
		_swing_wait = 0.0
		if is_nan(_swing):
			_search_retry = SWING_RETRY
			_search_position = target.global_position
			return
	var left := angle_difference(yaw, _swing)
	var step := maxf(absf(left) * (1.0 - exp(-SWING_RATE * Motion.turn() * delta)), SWING_LEAST * Motion.turn() * delta)
	step = minf(step, SWING_MOST * Motion.turn() * delta)
	yaw = wrapf(yaw + signf(left) * minf(step, absf(left)), -PI, PI)
	if absf(angle_difference(yaw, _swing)) < 0.001:
		_swing = NAN


## The helping camera may turn the view: not under the thumb, nor when it is switched off.
func _may_turn() -> bool:
	return Game.is_playing() and not _boss and _recentre <= 0.0 and _intro <= 0.0 and _since_look >= AUTO_TURN_DELAY and Game.setting("cam_assist")


func _can_swing() -> bool:
	var body := target as CharacterBody3D
	var still := body == null or Vector2(body.velocity.x, body.velocity.z).length() < SWING_PACE
	return still and _may_turn()


## The direction closest to the present one with most of the arm free and nothing before the
## animal, else the one with the most room if it wins enough. One left/right pair per frame;
## NAN until done, with _search_angle back at -1 when the result is ready.
func _better_yaw() -> float:
	if _search_angle < 0:
		_search_position = target.global_position
		_search_yaw = yaw
		_search_pitch = pitch
		_search_distance = _reach() + _far
		_search_most = _view_room(_search_position + Vector3.UP * FOCUS_HEIGHT, _search_yaw, _search_distance, _search_pitch) + SWING_GAIN
		_search_best = NAN
		_search_angle = 0
		return NAN  # the present direction takes a frame of its own
	var pivot := _search_position + Vector3.UP * FOCUS_HEIGHT
	var angle := SWING_ANGLES[_search_angle]
	var found := 0.0
	for side: float in [-1.0, 1.0]:
		var turned := wrapf(_search_yaw + deg_to_rad(angle) * side, -PI, PI)
		var room := _view_room(pivot, turned, _search_distance, _search_pitch)
		if room >= _search_distance * NEED_SHARE and room > found:
			found = room
			_search_best = turned
		elif found == 0.0 and room > _search_most:
			_search_most = room
			_search_best = turned
	_search_angle += 1
	if found > 0.0 or _search_angle >= SWING_ANGLES.size():
		_search_angle = -1
		return _search_best
	return NAN


## The search scores directions without moving the camera to the collision point.
func _view_room(pivot: Vector3, view_yaw: float, distance: float, view_pitch: float) -> float:
	var back := Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0)).z
	var chest := pivot - Vector3.UP * (FOCUS_HEIGHT - BODY_HEIGHT * 0.5)
	return distance * _free_fraction(chest, pivot + back * distance, Game.WORLD | Parts.CAMERA_OBSTACLE_LAYER)


func _is_covered(pivot: Vector3, place: Vector3) -> bool:
	return not _hit(pivot, place).is_empty()


func _touches(place: Vector3, shape: Shape3D = _probe, mask := Game.WORLD) -> int:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = place
	query.collision_mask = mask
	query.exclude = _ray.exclude
	return get_world_3d().direct_space_state.intersect_shape(query, 1).size()


## How much of the way from `from` to `to` is free of the requested geometry, 0..1.
func _free_fraction(from: Vector3, to: Vector3, mask := Game.WORLD) -> float:
	_sweep.transform.origin = from
	_sweep.motion = to - from
	_sweep.collision_mask = mask
	var result := get_world_3d().direct_space_state.cast_motion(_sweep)
	return result[0] if result.size() > 0 else 1.0


func _update_fov() -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var needed := rad_to_deg(2.0 * atan(tan(deg_to_rad(lerpf(MIN_HORIZONTAL_FOV, _least_across, smoothstep(0.0, 1.0, _blend))) * 0.5) / aspect))
	var open := clampf(needed, FOV, MAX_FOV)
	var moves := Motion.camera_move()
	var close_fov := lerpf(NEAR_FOV, _close_fov, moves)
	camera.fov = lerpf(open, maxf(open, close_fov), _close) * lerpf(1.0, INTRO_FOV if moves > 0.0 else 1.0, smoothstep(0.0, 1.0, _intro))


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


## Length of the arm: the setting "cam_distance".
func _reach() -> float:
	return DISTANCE * REACH[clampi(int(Game.setting("cam_distance")), 0, REACH.size() - 1)]


func _on_gate_near(id: String) -> void:
	_gate_card = not id.is_empty()


func _on_look_input(delta: Vector2) -> void:
	if not Game.is_playing():
		return
	_since_look = 0.0
	_search_retry = 0.0
	var turn: float = LOOK_SENSITIVITY * float(Game.setting("sensitivity"))
	_recentre = 0.0
	yaw = wrapf(yaw - delta.x * turn * (-1.0 if Game.setting("invert_x") else 1.0), -PI, PI)
	pitch = clampf(pitch - delta.y * turn * float(Game.setting("sensitivity_y")) * (-1.0 if Game.setting("invert_y") else 1.0), PITCH_MIN, PITCH_MAX)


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
	pitch = _pitch_at(xform.origin)
	_focus = xform.origin
	_arm = _reach()
	_since_look = 0.0
	_fall_tilt = 0.0
	_dip = Vector2.ZERO
	_pull = 0.0
	_ahead = Vector3.ZERO
	_close = 0.0
	_steep = 0.0
	_cut_hold = 0.0
	_lift = 0.0
	_wide_hold = 0.0
	_open_time = 0.0
	_cut = true
	_tight_time = 0.0
	_swing = NAN
	_swing_wait = 0.0
	_search_angle = -1
	_search_position = Vector3.ZERO
	_search_yaw = 0.0
	_search_pitch = pitch
	_search_distance = _reach()
	_search_most = 0.0
	_search_best = NAN
	_search_retry = 0.0
	_air = 0.0
	_air_time = 0.0
	_high = 0.0
	_recentre = 0.0


func _on_state_changed(state: int) -> void:
	# "Play again" starts at once: no blend from a title view that was never shown.
	# The opening picture has its own camera, so this one's title view was not shown either.
	if state == Game.State.PLAYING and (_title_time < 0.1 or not camera.is_current()):
		_blend = 1.0
