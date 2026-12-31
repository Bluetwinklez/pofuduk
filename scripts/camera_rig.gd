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
const PROBE_START_HEIGHT := 0.35
const MIN_DISTANCE := 0.6
const EASE_OUT_RATE := 4.0
const EASE_IN_RATE := 22.0  ## toward the player, as long as the camera itself stays in the open

## Less than NEED_SHARE of the arm free: the view rises by the first of RISE that frees it, never
## steeper than PITCH_CAP unless the player drags it there.
const PITCH_CAP := deg_to_rad(48.0)
const RISE: Array[float] = [12.0, 24.0, 28.0]
const NEED_SHARE := 0.75
const RISE_GAIN := 1.2  ## a rise that stays short of NEED_SHARE must win this many metres
## Boxed in (less than BOXED metres of arm and no other direction to turn to): the view goes up and
## looks down on the animal, so that the arm never gets shorter than NEAR_ARM where there is any
## room above.
const BOXED := 1.4
const OVERHEAD: Array[float] = [-60.0, -72.0, -84.0, -88.0]
const NEAR_ARM := 3.0
const STEEP_ARM := 3.2  ## a steep view is not longer than this: farther up the animal gets small
const STEEP_FULL := deg_to_rad(50.0)  ## this much extra counts as fully steep
const OVERHEAD_FROM := deg_to_rad(62.0)  ## from this steepness on the camera moves over the animal
const OVERHEAD_TO := deg_to_rad(80.0)
const STEEP_AIM := deg_to_rad(5.0)  ## then the animal stands this far under the middle of the picture
## A turning view also asks the directions it is about to reach: the camera moves before the wall comes.
const LEAD_SECONDS := 0.25
const LEAD_STEPS := 6
## The directions ahead are fixed ones, this far apart; an answer is kept while it is true enough and
## only LEAD_ASKS new ones are asked in one picture.
const LEAD_BIN := deg_to_rad(10.0)
const LEAD_ASKS := 1
const LEAD_MOVED := 0.35  ## metres
const LEAD_TILTED := deg_to_rad(4.0)
const LEAD_AGE := 0.5  ## seconds
const LEAD_FADE := 0.1  ## each step farther ahead counts this much less
const LEAD_MOST := deg_to_rad(62.0)
const TURN_RATE_EASE := 14.0
## Snow caps, ledges and crowns of scenery have no collision. When the view goes up next to a
## wall it looks for them in the drawn meshes of the level and stays underneath.
const SCENERY_STEEP := deg_to_rad(20.0)  ## only steeper than this, extra pitch
const SCENERY_FROM := 1.4  ## metres above the feet: lower things have collision
const SCENERY_GAP := 0.45
const SCENERY_LEAST := 1.3  ## arm
const SCENERY_LARGEST := 250.0  ## the sky and the far ground are left out
const RISE_RATE := 12.0
const FALL_RATE := 3.0
## Where there is no room at all (a low roof) the opening gets wider as the camera comes near.
const NEAR_FOV := 76.0
const NEAR_FOV_FROM := 3.8  ## metres to the middle of the body
const NEAR_FOV_TO := 1.8
const NEAR_FOV_RATE := 8.0

## Single things up to this big on the ground (posts, trunks, crates, a notice board) do not pull the
## camera in: it stands behind them.
const RUN_STEP := 0.345  ## most metres in one picture behind a running animal
const RUN_MOST := 1.2  ## a longer jump is left as it is: held back it only grows
const RUN_HOLD := 3  ## pictures in a row the camera is held back at most
const PASS_NARROW := 1.8
const PASS_LONG := 3.6
const PASS_HIGH := 2.7  ## a higher thing only up to PASS_POST across: the camera cannot see over it
const PASS_POST := 1.1
const PASS_WAIT := 0.2  ## seconds a passed thing may hide the animal from a camera that may not turn: then it comes before it,
const POLE := 0.56  ## if BOXED is left there; a thing no wider than this shows the animal on both sides
const PASS_OVER := 2.0  ## the arm may grow by this to get out behind such a thing
const THIN_STEP := 0.15
const TOUCH := 0.04  ## the probe is this much larger when it asks what it ran into
const THIN_MOST := 4  ## of them in one line
## Most the camera moves by itself, seen from the animal and apart from the turn of the view: a
## longer way takes several pictures.
const STEP_SPEED := 16.0  ## m/s
const STEP_MOST := 1.2  ## metres in one picture, however long it took

## The view is blocked (less than TIGHT metres left) or something stands in front of the animal: the
## camera turns to the nearest direction that shows it well. A running player is only turned for
## a blocked view, a covered one waits until they stand.
const TIGHT := 3.4
const SWING_AFTER := 0.3
const SWING_PACE := 2.0  ## m/s; from here on the player is running
const SWING_RATE := 4.5
const SWING_LEAST := 0.5  ## radians/s, so that the end does not creep
const SWING_GAIN := 1.2  ## metres it must win when no direction is really free
const SWING_MOST := 2.0  ## radians/s
const WALK_TURN := 1.0  ## radians/s while running: movement follows the camera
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

## Pushed close to the player's back by a wall, the camera rises to look over the head.
const CLOSE_FROM := 1.8
const CLOSE_TO := 0.9
const CLOSE_LIFT := 1.5
const CLOSE_TILT := deg_to_rad(22.0)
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
var _steep := 0.0  ## extra pitch over a wall, radians
var _length := DISTANCE  ## most arm the walls around allow
var _near_wide := 0.0  ## 0..1, wider opening close to the animal
var _cut := true  ## the next picture goes straight to its place
var _drawn: Array[MeshInstance3D] = []  ## the level's scenery, collected when first needed
var _drawn_of := 0  ## instance id of that level: the saved level can replace it under this rig
var _solids := {}  ## Mesh -> TriangleMesh
var _under := DISTANCE * 2.0  ## most arm the scenery overhead allows
var cam21_held := 0
var cam21_ahead := Vector3.ZERO  ## where the hole ends: the next landing spot
var _probe := SphereShape3D.new()
var _feeler := SphereShape3D.new()
var _tight_time := 0.0  ## seconds with too little room behind the player
var _covered_time := 0.0  ## seconds with something right in front of the animal
var _hidden_time := 0.0  ## seconds a passed thing hides the animal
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
var _no_side := false  ## the last search found no direction
var _last_yaw := 0.0
var _turn := 0.0  ## radians/s of the view
var _ahead_views := {}  ## number of the direction -> [pivot, pitch, distance, seconds, answer]
var _view_time := 0.0
var _offset := Vector3.ZERO  ## camera from the feet, last picture
var _start := Vector3.ZERO  ## just above the feet
var _boxed := true  ## the camera may not turn: then it may look from overhead
var _thin := {}  ## collision shape -> bool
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
var _close_lift := CLOSE_LIFT
## Most the camera moves in one frame to get out of drawn scenery: no visible jump.
const SCENERY_STEP := 0.5
var _scenery_pull := Vector3.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = PROBE_RADIUS
	_feeler.radius = PROBE_RADIUS + TOUCH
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
		_close_lift = view.get("close_lift", CLOSE_LIFT)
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
	var start := feet + Vector3.UP * PROBE_START_HEIGHT
	_start = start
	var pivot := _focus + Vector3.UP * lerpf(lerpf(TITLE_HEIGHT, TITLE_WIDE_HEIGHT, wide), FOCUS_HEIGHT, t) + _ahead * t
	pivot = start + (pivot - start) * _free_fraction(start, pivot)
	var walker := target as CharacterBody3D
	var stands := walker == null or walker.velocity.length() < SWING_PACE
	# A view that is overhead already stays there while the camera turns away from the wall.
	_boxed = not _may_turn() or _no_side or (stands and -(view_pitch - _steep) > PITCH_CAP + 0.02)
	var cut := delta <= 0.0 or t < 1.0 or _cut
	_cut = delta <= 0.0
	_view_time += delta
	if cut:
		_ahead_views.clear()
	_turn = 0.0 if cut else lerpf(_turn, angle_difference(_last_yaw, view_yaw) / delta, 1.0 - exp(-TURN_RATE_EASE * delta))
	var wanted := _make_room(pivot, view_pitch, view_yaw, distance) if t >= 1.0 and _intro <= 0.0 else Vector2(0.0, distance)
	var tight := delta > 0.0 and t >= 1.0 and _intro <= 0.0 and wanted.y < minf(TIGHT, distance * NEED_SHARE)
	_tight_time = _tight_time + delta if tight else 0.0
	_steep = wanted.x if cut else lerpf(_steep, wanted.x, 1.0 - exp(-(RISE_RATE if wanted.x > _steep else FALL_RATE) * delta))
	_length = wanted.y if cut else lerpf(_length, wanted.y, 1.0 - exp(-(RISE_RATE if wanted.y < _length else EASE_OUT_RATE) * delta))
	var arm_pitch := view_pitch - _steep
	var back := Basis.from_euler(Vector3(arm_pitch, view_yaw, 0.0)).z
	# A steep view stands over the animal, not over the place ahead of it.
	var steepness := clampf(_steep / STEEP_FULL, 0.0, 1.0)
	if steepness > 0.001:
		var above := Vector3(feet.x, pivot.y, feet.z)
		# Nearly from above, the camera itself comes over the animal: a ledge that sticks out of
		# the wall behind then stays out of the line of sight.
		var overhead := smoothstep(OVERHEAD_FROM, OVERHEAD_TO, -arm_pitch)
		above -= Vector3(back.x, 0.0, back.z) * minf(distance, _length) * overhead
		pivot = pivot.lerp(start + (above - start) * _free_fraction(start, above), steepness)
	var look := Basis.from_euler(Vector3(arm_pitch + STEEP_AIM * steepness, view_yaw, 0.0))
	var posts: Array[Vector2] = []
	var room := _room(pivot, back, minf(distance, _length), posts)
	var hides := not _may_turn() and not posts.is_empty() and posts[0].x >= BOXED and _hides(feet, pivot + back * room, look.x)
	_hidden_time = 0.0 if not hides else PASS_WAIT if cut else _hidden_time + delta
	if _hidden_time >= PASS_WAIT:
		room = posts[0].x
		posts.clear()
	var has_camera_obstacles := get_tree().has_group(Parts.CAMERA_OBSTACLE_GROUP)
	var under := DISTANCE * 2.0
	if _steep > SCENERY_STEEP:
		under = _under_scenery(feet, pivot, back, room)
		if under < room:  # the shorter line is another line: ask once more
			under = minf(under, _under_scenery(feet, pivot, back, under))
	_under = under if cut else lerpf(_under, under, 1.0 - exp(-(RISE_RATE if under < _under else EASE_OUT_RATE) * delta))
	room = minf(room, _under)
	# Up to the far side of a thing the camera passes, drawn scenery (its crown, its roof) does not count.
	var passed := 0.0
	if has_camera_obstacles:
		var scenery_room := room * _free_fraction(pivot, pivot + back * room, Parts.CAMERA_OBSTACLE_LAYER)
		for post in posts:
			if scenery_room >= room:
				break
			passed = minf(post.y, room)
			scenery_room = passed + (room - passed) * _free_fraction(pivot + back * passed, pivot + back * room, Parts.CAMERA_OBSTACLE_LAYER)
		if scenery_room < room:
			_arm = minf(_arm, maxf(scenery_room, _arm - SCENERY_STEP))
			room = scenery_room
	var free := maxf(room, MIN_DISTANCE)
	if cut:
		_arm = free
	else:
		_arm = lerpf(_arm, free, 1.0 - exp(-(EASE_IN_RATE if free < _arm else EASE_OUT_RATE) * delta))
	# On its way in or out the camera does not stop inside a post.
	for post in posts:
		if _arm > post.x and _arm < post.y:
			_arm = post.y if free >= post.y else post.x
	if _arm > room and not _in_the_open(pivot, pivot + back * _arm):
		_arm = free
	var place := pivot + back * (_arm if _arm > free else minf(_arm, room))
	_covered_time = _covered_time + delta if not posts.is_empty() and _is_covered(pivot, place) else 0.0
	var cap := maxf(PITCH_CAP, -view_pitch)  # the steepest look the helping camera takes
	var close := smoothstep(CLOSE_FROM, CLOSE_TO, _arm) * t
	_close = close if cut or close > _close else lerpf(_close, close, 1.0 - exp(-8.0 * delta))  # up at once: the arm can collapse in one picture
	if _close > 0.001:
		var lift := lerpf(CLOSE_LIFT, _close_lift, moves) * _close
		var steepest := PITCH_MIN
		if not _boxed:  # no higher than the cap allows, seen from the animal
			var flat := Vector2(place.x - feet.x, place.z - feet.z).length()
			lift = clampf(flat * tan(cap) + BODY_HEIGHT - (place.y - feet.y), 0.0, lift)
			steepest = -cap
		var up := Vector3.UP * lift
		var high := place + up * _free_fraction(place, place + up)
		# The lift must not end in a thing the arm passed.
		if posts.is_empty() or _touches(high) == 0:
			place = high
		var aim := look.get_euler().x
		look = Basis.from_euler(Vector3(minf(aim, maxf(aim - CLOSE_TILT * _close, minf(aim, steepest))), view_yaw, 0.0))
	if has_camera_obstacles:
		# The lift can take the camera off the arm. Check from below the foliage as well,
		# since a sweep from a pivot already inside a shape cannot detect that shape.
		var from := start if passed == 0.0 else pivot + back * passed
		var fit := from.lerp(place, _free_fraction(from, place, Parts.CAMERA_OBSTACLE_LAYER))
		var eased := _scenery_pull.move_toward(fit - place, SCENERY_STEP)
		# Eased only while the lens stays clear of the drawn surface on the way.
		_scenery_pull = fit - place if cut or _touches(place + eased, _probe, Parts.CAMERA_OBSTACLE_LAYER) != 0 else eased
		place += _scenery_pull
	place = _out_of_solids(pivot, place)
	if not cut and delta > 0.0:
		_offset = _offset.rotated(Vector3.UP, angle_difference(_last_yaw, view_yaw))
		# The turn of the view is never held back, only how far in or out the camera goes.
		place = feet + _no_jump(feet, place - feet, STEP_MOST if _since_look < DRAG_HOLD else minf(STEP_SPEED * delta, STEP_MOST))
		# Behind a runner the camera that helps does not jump: a shorter step, when that is clear of everything.
		var held := cam21_held
		cam21_held = 0
		if held < RUN_HOLD and not stands and _may_turn() and global_position.distance_to(place) > RUN_STEP and global_position.distance_to(place) < RUN_MOST:
			var way := global_position.direction_to(place)
			var side := way.cross(Vector3.UP).normalized()
			for bend: Vector3 in [Vector3.ZERO, Vector3.UP, side, -side]:
				var short := global_position + (way + bend).normalized() * RUN_STEP
				if _touches(short, _probe) == 0 and _touches(short, _probe, Parts.CAMERA_OBSTACLE_LAYER) == 0:
					place = short
					cam21_held = held + 1
					break
	_offset = place - feet
	_last_yaw = view_yaw
	var near := smoothstep(NEAR_FOV_FROM, NEAR_FOV_TO, place.distance_to(feet + Vector3.UP * BODY_HEIGHT * 0.5)) * t
	_near_wide = near if cut else lerpf(_near_wide, near, 1.0 - exp(-NEAR_FOV_RATE * delta))
	_update_fov()
	var down := _keep_whole(feet, place, look.get_euler().x, t)
	if not _boxed:  # short of an overhead view the feet do not tip the picture past the cap
		down = maxf(down, -cap - deg_to_rad(1.0))
	look = Basis.from_euler(Vector3(down, view_yaw, 0.0))
	if _intro > 0.0:
		var to := _landmark - place
		var share := smoothstep(0.0, 1.0, _intro)
		var up_there := clampf(atan2(to.y, Vector2(to.x, to.z).length()), INTRO_PITCH_MIN, INTRO_PITCH_MAX)
		look = Basis.from_euler(Vector3(lerpf(view_pitch, up_there, share), lerp_angle(view_yaw, atan2(-to.x, -to.z), share), 0.0))
	global_transform = Transform3D(look, place)
	_update_shake(delta)
	if has_camera_obstacles and not camera.position.is_zero_approx():
		camera.position *= _free_fraction(place, camera.global_position, Parts.CAMERA_OBSTACLE_LAYER)
	cam21_cut(feet, not posts.is_empty() and posts[0].y <= (place - pivot).dot(back), delta, t >= 1.0 and _intro <= 0.0)


## The hole of cutout.gd: round the animal and on to the landing spot, when scenery is before either.
func cam21_cut(feet: Vector3, passed: bool, delta: float, playing: bool) -> void:
	var ring := target.get_node_or_null(^"LandingRing") as Node3D
	cam21_ahead = ring.global_position if ring and ring.visible else feet - target.global_basis.z * 2.0
	var wanted := playing and passed
	if playing:
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, feet, Game.WORLD)
		if target is CollisionObject3D:
			ray.exclude = [(target as CollisionObject3D).get_rid()]
		var space := get_world_3d().direct_space_state
		if not ring or not ring.visible:
			ray.from = cam21_ahead + Vector3.UP * 0.55
			ray.to = cam21_ahead + Vector3.DOWN * 0.55
			var floor_hit := space.intersect_ray(ray)
			if not floor_hit.is_empty() and (floor_hit.normal as Vector3).y > 0.7:
				cam21_ahead = floor_hit.position
		ray.from = camera.global_position
		for point: Vector3 in [feet + Vector3.UP * BODY_HEIGHT, feet, cam21_ahead]:
			if wanted:
				break
			ray.to = point
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and ((hit.normal as Vector3).y <= 0.7 or (hit.position as Vector3).y > feet.y + 0.01):
				wanted = true
				break
	Cutout.update(camera, feet + Vector3.UP * (BODY_HEIGHT * 0.5), wanted, delta, feet.y, cam21_ahead)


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


## Extra pitch (x) and most arm (y) that the walls in and ahead of the view ask for.
func _make_room(pivot: Vector3, view_pitch: float, view_yaw: float, distance: float) -> Vector2:
	var out := _from_above(pivot, view_pitch, view_yaw, distance)
	var lead := clampf(_turn * LEAD_SECONDS, -LEAD_MOST, LEAD_MOST)
	if not _boxed or absf(lead) < deg_to_rad(2.0):  # a camera that turns by itself is slow enough
		return out
	var side := signf(lead)
	var first := floori(view_yaw * side / LEAD_BIN) + 1
	var last := maxi(floori((view_yaw * side + absf(lead)) / LEAD_BIN), first)
	var asks := LEAD_ASKS
	for i in range(first, last + 1):
		var ahead := i * LEAD_BIN - view_yaw * side
		var share := clampf(1.0 - LEAD_FADE * (ahead / absf(lead) * LEAD_STEPS - 1.0), 0.0, 1.0)
		var id := posmod(i * int(side), roundi(TAU / LEAD_BIN))
		var known: Array = _ahead_views.get(id, [])
		var good: bool = not known.is_empty() and pivot.distance_to(known[0]) < LEAD_MOVED and absf(view_pitch - known[1]) < LEAD_TILTED and absf(distance - known[2]) < LEAD_MOVED and _view_time - known[3] < LEAD_AGE
		if not good:
			if asks == 0:
				continue
			asks -= 1
			known = [pivot, view_pitch, distance, _view_time, _from_above(pivot, view_pitch, i * LEAD_BIN * side, distance)]
			_ahead_views[id] = known
		var got: Vector2 = known[4]
		out.x = maxf(out.x, got.x * share)
		out.y = minf(out.y, lerpf(distance, got.y, share))
	return out


## Most arm that keeps the camera under drawn scenery between it and the animal.
func _under_scenery(feet: Vector3, pivot: Vector3, back: Vector3, arm: float) -> float:
	var head := feet + Vector3.UP * BODY_HEIGHT
	var eye := pivot + back * arm
	var floor_y := feet.y + SCENERY_FROM
	if eye.y <= floor_y or back.y <= 0.1:
		return DISTANCE * 2.0
	var from := head.lerp(eye, clampf((floor_y - head.y) / (eye.y - head.y), 0.0, 1.0))
	var level := get_parent().get_node_or_null(^"Level")
	if level == null:
		return DISTANCE * 2.0
	if level.get_instance_id() != _drawn_of:
		_drawn_of = level.get_instance_id()
		_drawn.clear()
		_solids.clear()
		for node: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
			if node.mesh and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				_drawn.append(node)
	var lowest := INF
	for node in _drawn:
		if not is_instance_valid(node) or not node.is_visible_in_tree() or node.mesh == null:
			continue
		var box := node.global_transform * node.mesh.get_aabb()
		if box.size.x > SCENERY_LARGEST or box.end.y < floor_y or box.intersects_segment(from, eye) == null:
			continue
		if not _solids.has(node.mesh):
			_solids[node.mesh] = node.mesh.generate_triangle_mesh()
		var solid: TriangleMesh = _solids[node.mesh]
		if solid == null:
			continue
		var into := node.global_transform.affine_inverse()
		var hit := solid.intersect_segment(into * from, into * eye)
		if not hit.is_empty():
			lowest = minf(lowest, (node.global_transform * (hit.position as Vector3)).y)
	if lowest == INF:
		return DISTANCE * 2.0
	return maxf((lowest - SCENERY_GAP - pivot.y) / back.y, SCENERY_LEAST)


## Extra pitch (x) and most arm (y) for this direction: none if most of the arm is free, else the
## least rise up to PITCH_CAP that frees it, else the most room. Only a camera that cannot turn away
## goes on to look from overhead: under the thumb or with the help off until NEAR_ARM is free, with
## no side to turn to when less than BOXED is left.
func _from_above(pivot: Vector3, view_pitch: float, view_yaw: float, distance: float) -> Vector2:
	var need := distance * NEED_SHARE
	var room := _room(pivot, Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0)).z, distance)
	if room >= need:
		return Vector2(0.0, distance)
	var best := Vector2(0.0, room)
	var last := view_pitch
	for degrees: float in RISE:
		var steeper := maxf(view_pitch - deg_to_rad(degrees), minf(view_pitch, -PITCH_CAP))
		if steeper > last - 0.001:
			break
		last = steeper
		room = _room(pivot, Basis.from_euler(Vector3(steeper, view_yaw, 0.0)).z, distance)
		if room >= need:
			return Vector2(view_pitch - steeper, room)
		if room > best.y + RISE_GAIN:
			best = Vector2(view_pitch - steeper, room)
	if not _boxed or best.y >= (BOXED if _may_turn() else minf(NEAR_ARM, distance)):
		return best
	for degrees: float in OVERHEAD:
		var steeper := deg_to_rad(degrees)
		if steeper >= view_pitch:
			continue
		room = _room(pivot, Basis.from_euler(Vector3(steeper, view_yaw, 0.0)).z, distance)
		if room >= minf(NEAR_ARM, distance):
			return Vector2(view_pitch - steeper, minf(room, STEEP_ARM))
		if room > best.y + 0.15:
			best = Vector2(view_pitch - steeper, room)
	return best


## Turns a view that stays blocked to a better direction. Not while the player looks around or runs.
func _run_swing(delta: float) -> void:
	_search_retry = maxf(_search_retry - delta, 0.0)
	if target.global_position.distance_to(_search_position) >= SWING_MOVE:
		_search_retry = 0.0
		_no_side = false
	var blocked := maxf(_tight_time, _covered_time) > 0.0
	_swing_wait = _swing_wait + delta if blocked else 0.0
	var body := target as CharacterBody3D
	var runs := body != null and Vector2(body.velocity.x, body.velocity.z).length() >= SWING_PACE
	if not blocked:
		_search_angle = -1
		if runs:
			_swing = NAN  # the view is free again: _auto_turn follows the runner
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
		_covered_time = 0.0
		_no_side = is_nan(_swing)
		if is_nan(_swing):
			_search_retry = SWING_RETRY
			_search_position = target.global_position
			return
	var left := angle_difference(yaw, _swing)
	var step := maxf(absf(left) * (1.0 - exp(-SWING_RATE * Motion.turn() * delta)), SWING_LEAST * Motion.turn() * delta)
	step = minf(step, (WALK_TURN if runs else SWING_MOST) * Motion.turn() * delta)
	yaw = wrapf(yaw + signf(left) * minf(step, absf(left)), -PI, PI)
	if absf(angle_difference(yaw, _swing)) < 0.001:
		_swing = NAN


## The helping camera may turn the view: not under the thumb, nor when it is switched off.
func _may_turn() -> bool:
	return Game.is_playing() and not _boss and _recentre <= 0.0 and _intro <= 0.0 and _since_look >= AUTO_TURN_DELAY and Game.setting("cam_assist")


func _can_swing() -> bool:
	var body := target as CharacterBody3D
	var still := body == null or _tight_time > 0.0 or Vector2(body.velocity.x, body.velocity.z).length() < SWING_PACE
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


## Free arm in this direction, level or from higher up; 0 with something before the animal.
func _view_room(pivot: Vector3, view_yaw: float, distance: float, view_pitch: float) -> float:
	var best := 0.0
	for rise: float in [0.0, deg_to_rad(RISE[1])]:
		var steeper := maxf(view_pitch - rise, minf(view_pitch, -PITCH_CAP))
		var back := Basis.from_euler(Vector3(steeper, view_yaw, 0.0)).z
		var posts: Array[Vector2] = []
		var room := _room(pivot, back, distance, posts)
		if get_tree().has_group(Parts.CAMERA_OBSTACLE_GROUP):  # drawn arches, and in sight of the feet
			room *= _free_fraction(pivot, pivot + back * room, Parts.CAMERA_OBSTACLE_LAYER)
			room *= _free_fraction(_start, pivot + back * room, Parts.CAMERA_OBSTACLE_LAYER)
		if room > best and (posts.is_empty() or not _is_covered(pivot, pivot + back * room)):
			best = room
	return best


func _is_covered(pivot: Vector3, place: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(pivot, place, Game.WORLD)
	if target is CollisionObject3D:
		ray.exclude = [(target as CollisionObject3D).get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Metres free for the camera from `pivot` along `back`, at most `distance`. Single things do not count,
## but the camera never ends inside one: `posts` gets where each begins and ends along the way.
func _room(pivot: Vector3, back: Vector3, distance: float, posts: Array[Vector2] = []) -> float:
	var start := 0.0
	for i in THIN_MOST + 1:
		var free := start + (distance - start) * _free_fraction(pivot + back * start, pivot + back * distance)
		if free >= distance - 0.001:
			return distance
		var end := free + 0.02
		var thin := _touches(pivot + back * end)
		if thin != 1 or i == THIN_MOST:
			return free
		while thin == 1 and end < distance:
			end += THIN_STEP
			thin = _touches(pivot + back * end)
		# The arm would end in the thing: a little longer is better than stopping close before it.
		if thin == 1 and free < distance * NEED_SHARE:
			while thin == 1 and end < distance + PASS_OVER:
				end += THIN_STEP
				thin = _touches(pivot + back * end)
			if thin == 0 and _free_fraction(pivot + back * end, pivot + back * (end + 0.01)) >= 1.0:
				posts.append(Vector2(free, end))
				return end
		if thin != 0:
			return free
		posts.append(Vector2(free, end))
		start = end
	return start


## What the camera touches at this place: 0 nothing, 1 only things it passes, 2 something else.
func _touches(place: Vector3, shape: Shape3D = _feeler, mask := Game.WORLD) -> int:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, place)
	query.collision_mask = mask
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var hits := get_world_3d().direct_space_state.intersect_shape(query, 8)
	for hit in hits:
		if not _is_thin(hit.collider as CollisionObject3D, hit.shape):
			return 2
	return mini(hits.size(), 1)


## A box, round or convex shape that is small along the ground: the camera passes it.
func _is_thin(body: CollisionObject3D, index: int) -> bool:
	if body == null:
		return false
	var node := body.shape_owner_get_owner(body.shape_find_owner(index)) as CollisionShape3D
	if node == null or node.shape == null:
		return false
	if not _thin.has(node):
		var size := _bounds(node.shape).size * node.global_basis.get_scale()
		if absf(node.global_basis.y.normalized().y) < 0.99:  # tipped over: its box in the world
			size = (node.global_transform * _bounds(node.shape)).size
		var long := maxf(size.x, size.z)
		_thin[node] = long <= PASS_POST or (minf(size.x, size.z) <= PASS_NARROW and long <= PASS_LONG and size.y <= PASS_HIGH)
	return _thin[node]


## Box around the shapes the camera may pass; a huge one for all others.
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


## Scenery covers the chest, the head and both sides of the body.
func _hides(feet: Vector3, eye: Vector3, side: Vector3) -> bool:
	for part: Vector3 in [Vector3.UP * 0.8, Vector3.UP * BODY_HEIGHT, Vector3.UP * 0.8 + side * 0.3, Vector3.UP * 0.8 - side * 0.3]:
		if not _is_covered(feet + part, eye):
			return false
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.8, eye, Game.WORLD)
	if target is CollisionObject3D:
		ray.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var body := hit.get("collider") as CollisionObject3D
	var node := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D if body != null else null
	if node == null or node.shape == null:
		return true
	var size := _bounds(node.shape).size * node.global_basis.get_scale()
	return maxf(size.x, size.z) > POLE


## `place` if the camera is clear of everything there, else the nearest clear spot on the line from
## `pivot` through it: it never sits inside a solid.
func _out_of_solids(pivot: Vector3, place: Vector3) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.collision_mask = Game.WORLD
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var space := get_world_3d().direct_space_state
	query.transform = Transform3D(Basis.IDENTITY, place)
	if space.intersect_shape(query, 1).is_empty():
		return place
	var length := pivot.distance_to(place)
	var way := (place - pivot) / maxf(length, 0.001)
	for i in range(1, 21):
		for step: float in [-THIN_STEP * i, THIN_STEP * i]:
			if length + step < MIN_DISTANCE:
				continue
			var spot := pivot + way * (length + step)
			query.transform = Transform3D(Basis.IDENTITY, spot)
			# Farther out only past a single thing, never through a wall.
			if space.intersect_shape(query, 1).is_empty() and (step < 0.0 or _room(pivot, way, length + step) >= length + step - 0.01):
				return spot
	for i in range(1, 9):  # nothing on the line: straight up out of it
		query.transform = Transform3D(Basis.IDENTITY, place + Vector3.UP * 0.25 * i)
		if space.intersect_shape(query, 1).is_empty():
			return place + Vector3.UP * 0.25 * i
	return place


## `offset` from the feet, or a place part of the way there when that is more than `most` away, bent
## up or to a side to get round what stands between.
func _no_jump(feet: Vector3, offset: Vector3, most: float) -> Vector3:
	var far := offset.distance_to(_offset)
	if far <= most:
		return offset
	var way := (offset - _offset) / far
	var side := way.cross(Vector3.UP).normalized()
	# Straight in along its own line of sight the camera only passes what hid the animal anyway; not
	# in a jump, when the line itself rises through an arch.
	var inward := _air_time <= 0.0 and offset.length() < _offset.length() and offset.normalized().dot(_offset.normalized()) > 0.98
	# Not into a solid, and not into or through a drawn arch: there the way is swept, not only the place.
	for length: float in [most, minf(most * 2.0, far - 0.01), minf(STEP_MOST, far - 0.01)]:
		for bend: Vector3 in [Vector3.ZERO, Vector3.UP * 0.6, side * 0.8, side * -0.8, Vector3.UP * 1.5, side * 2.0, side * -2.0, Vector3.UP * 4.0]:
			var part := _offset + (way + bend).normalized() * length
			if part.distance_to(offset) > far - length * 0.1:
				continue  # no nearer: it would go to and fro
			if _touches(feet + part, _probe) == 0 and (inward or _free_fraction(global_position, feet + part, Parts.CAMERA_OBSTACLE_LAYER) >= 1.0):
				return part
	return offset  # no way round: better a jump than the inside of a wall


## How much of the way from `from` to `to` is free of the requested geometry, 0..1.
func _free_fraction(from: Vector3, to: Vector3, mask := Game.WORLD) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = mask
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var result := get_world_3d().direct_space_state.cast_motion(query)
	return result[0] if result.size() > 0 else 1.0


func _update_fov() -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var needed := rad_to_deg(2.0 * atan(tan(deg_to_rad(lerpf(MIN_HORIZONTAL_FOV, _least_across, smoothstep(0.0, 1.0, _blend))) * 0.5) / aspect))
	var open := clampf(needed, FOV, MAX_FOV)
	var moves := Motion.camera_move()
	var close_fov := lerpf(NEAR_FOV, _close_fov, moves)
	camera.fov = lerpf(open, maxf(open, close_fov), _near_wide) * lerpf(1.0, INTRO_FOV if moves > 0.0 else 1.0, smoothstep(0.0, 1.0, _intro))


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


func _on_look_input(delta: Vector2) -> void:
	if not Game.is_playing():
		return
	_since_look = 0.0
	_search_retry = 0.0
	_no_side = false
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
	_length = _reach()
	_near_wide = 0.0
	_under = DISTANCE * 2.0
	_cut = true
	_tight_time = 0.0
	_covered_time = 0.0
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
	_no_side = false
	_boxed = true
	_air = 0.0
	_air_time = 0.0
	_high = 0.0
	_recentre = 0.0


func _on_state_changed(state: int) -> void:
	# "Play again" starts at once: no blend from a title view that was never shown.
	# The opening picture has its own camera, so this one's title view was not shown either.
	if state == Game.State.PLAYING and (_title_time < 0.1 or not camera.is_current()):
		_blend = 1.0
