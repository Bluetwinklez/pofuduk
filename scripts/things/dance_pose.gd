extends "res://scripts/things/idle_pose.gd"
## The dances (dance_list.gd) of the player's animal. Like the idle poses it only turns and moves
## the parts of the model a little further after the player has posed them, and the whole model on
## its place: the player itself, its body and its physics never notice. Any movement, jump, hit or
## menu ends a dance in the same tick, with every part back where it was.
## With reduced motion the dances are slower and lower, and nothing spins fast.
## The photo mode shows single moments of them while the world stands still, see show_still().

const Dances := preload("res://scripts/things/dance_list.gd")
const FADE_IN := 0.18
const FADE_OUT := 0.28
## An arm that is raised moves out of the round body and gets longer, or the big head would hide it.
const ARM_OUT := 0.17
const ARM_LONG := 0.55
## Looking into the camera of the photo mode: how far the head turns, and how high the eyes are.
const LOOK_SIDE := 0.5
const LOOK_NOD := 0.5
const EYES_UP := 0.75

enum { D_YAW, D_NOD, D_TILT, ARM_L, ARM_R, REACH_L, REACH_R, D_TALL, HOP, TURN, LEAN, SWAY, STEP_L, STEP_R, SIT_DOWN, WAG, D_COUNT }

## Id of the dance that runs, "" = none.
var dance := ""
var time := 0.0
## Seconds since the player began to stand still on the ground.
var rest := 0.0

var _seconds := 0.0
var _mood := &""
var _facing := 0.0  ## the animal dances for whoever watches: turned towards the camera
var _held := false  ## a still of the photo mode is on show


func _init(model: Node3D, player: CharacterBody3D) -> void:
	super(model, player)
	_nodes.Root = model
	_rest.Root = model.transform


## Starts a dance. False when the player is not standing still or does not have it.
func start(id: String) -> bool:
	if not Dances.owned(id) or not _is_quiet():
		return false
	stop()
	var entry := Dances.entry(id)
	dance = id
	time = 0.0
	_seconds = entry.seconds
	var camera := _player.get_viewport().get_camera_3d()
	_facing = _way_to(camera.global_position).x if camera else 0.0
	_wear_mood(entry.mood)
	Game.set_dance(id)
	return true


## Everything is back in place at once.
func stop() -> void:
	if dance == "":
		return
	dance = ""
	_restore()
	_drop_mood()
	Game.set_dance("")


## Once in every physics tick, after the player. True while a dance runs.
func dance_tick(delta: float) -> bool:
	var quiet := _is_quiet()
	_last = _player.global_transform
	rest = rest + delta if quiet and not _in_cutscene() else 0.0
	if dance == "":
		return false
	time += delta
	if not quiet or time >= _seconds:
		stop()
		return false
	var p := pose(dance, time, _seconds, Calm.reduced())
	var round_in := 0.8 if Calm.reduced() else 0.4
	p[TURN] += _facing * smoothstep(0.0, round_in, time) * (1.0 - smoothstep(_seconds - round_in, _seconds, time))
	_put(p, 0.0)
	var winking := time >= _seconds * 0.44 and time < _seconds * 0.44 + 0.24
	var wanted: StringName = &"wink" if winking else Dances.entry(dance).mood
	if _mood != wanted:
		_drop_mood()
		_wear_mood(wanted)
	return true


# --- Photo mode ---

## One moment of a dance while the world stands still; "" is the pose the animal has anyway.
## `looks`: the head and, if that is not enough and `may_turn`, the whole animal turn to `at`.
func show_still(id: String, moment := 0, looks := false, at := Vector3.ZERO, may_turn := true) -> void:
	hide_still()
	var entry := Dances.entry(id)
	if entry.is_empty() and not looks:
		return
	_held = true
	var p := PackedFloat32Array()
	p.resize(D_COUNT)
	if not entry.is_empty():
		_wear_mood(entry.mood)
		p = pose(id, entry.stills[moment % entry.stills.size()], entry.seconds, false)
	if looks:
		var way := _way_to(at)
		p[D_YAW] = clampf(way.x, -LOOK_SIDE, LOOK_SIDE)
		p[D_NOD] = clampf(way.y, -LOOK_NOD, LOOK_NOD)
		if may_turn:
			p[TURN] = way.x - p[D_YAW]
	_put(p, 0.0 if entry.is_empty() else 1.0)


## How far to turn (x) and to look up (y) from the eyes to a point, in radians.
func _way_to(at: Vector3) -> Vector2:
	var way := (_model.get_parent() as Node3D).global_transform.affine_inverse() * at - _model.position - Vector3.UP * EYES_UP
	return Vector2(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func hide_still() -> void:
	if _held:
		_held = false
		_restore()
		_drop_mood()


func _wear_mood(mood: StringName) -> void:
	_mood = mood
	if mood != &"":
		_model.call(&"set_mood", mood, 0.0)


func _drop_mood() -> void:
	if _mood != &"" and _model.get(&"mood") == _mood:
		_model.call(&"set_mood", &"")
	_mood = &""


# --- The dances ---

## The pose of a dance at a moment, one number for each way to move. Nothing here depends on
## earlier ticks, so nothing can get stuck.
static func pose(id: String, t: float, seconds: float, calm: bool) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(D_COUNT)
	p.fill(0.0)
	var on := smoothstep(0.0, FADE_IN, t) * (1.0 - smoothstep(seconds - FADE_OUT, seconds, t))
	var pace := 0.5 if calm else 1.0
	var wide := 0.45 if calm else 1.0
	match id:
		"wave":
			p[ARM_R] = (1.95 + 0.38 * wide * sin(t * 12.0 * pace)) * on
			p[D_TILT] = -0.13 * on
			p[LEAN] = (0.07 + 0.03 * wide * sin(t * 6.0 * pace)) * on
			p[HOP] = 0.05 * wide * absf(sin(t * 6.0 * pace)) * on
			p[ARM_L] = 0.35 * on
		"hop":
			var beat := t * 2.1 * pace
			var up := absf(sin(beat * PI))
			var side := 1.0 if fposmod(beat, 2.0) < 1.0 else -1.0
			p[HOP] = (0.06 if calm else 0.30) * up * on
			p[LEAN] = 0.16 * wide * side * up * on
			p[D_TILT] = -0.12 * wide * side * up * on
			p[ARM_L] = (0.5 + 1.1 * up) * on
			p[ARM_R] = p[ARM_L]
			p[STEP_L if side > 0.0 else STEP_R] = 0.10 * up * on
			p[D_TALL] = (0.07 * up - 0.06 * (1.0 - up)) * wide * on
		"twirl":
			var turns := 1.0 if calm else 2.0
			p[TURN] = -TAU * turns * smoothstep(0.15, seconds - 0.55, t)
			p[ARM_L] = 1.55 * on
			p[ARM_R] = 1.75 * on
			p[HOP] = 0.07 * wide * absf(sin(t * 5.0)) * on
			p[STEP_R] = 0.13 * on * (1.0 - smoothstep(seconds - 0.7, seconds - 0.4, t))
			p[LEAN] = 0.07 * wide * on
			# A small bow at the end.
			p[D_NOD] = -0.22 * smoothstep(seconds - 0.7, seconds - 0.4, t) * on
		"sit":
			p[SIT_DOWN] = smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(seconds - 0.4, seconds, t))
			p[REACH_L] = 0.5 * on
			p[REACH_R] = 0.5 * on
			p[D_TILT] = 0.10 * wide * sin(t * 1.4 * pace) * on
			p[D_YAW] = 0.24 * wide * sin(t * 0.7 * pace) * on
			p[D_NOD] = 0.06 * on
			# The feet play a little.
			p[STEP_L] = 0.035 * wide * maxf(sin(t * 5.0 * pace), 0.0) * on
			p[STEP_R] = 0.035 * wide * maxf(-sin(t * 5.0 * pace), 0.0) * on
			p[WAG] = 0.25 * wide * sin(t * 2.2 * pace) * on
		"wiggle":
			var swing := sin(t * 7.0 * pace)
			p[SWAY] = 0.085 * wide * swing * on
			p[LEAN] = 0.15 * wide * swing * on
			p[D_TILT] = -0.24 * wide * swing * on
			p[TURN] = 0.34 * wide * sin(t * 3.5 * pace) * on
			p[ARM_L] = (0.95 + 0.5 * wide * swing) * on
			p[ARM_R] = (0.95 - 0.5 * wide * swing) * on
			p[D_TALL] = -0.07 * absf(swing) * wide * on
			p[STEP_L] = 0.07 * wide * maxf(swing, 0.0) * on
			p[STEP_R] = 0.07 * wide * maxf(-swing, 0.0) * on
			p[WAG] = 0.5 * wide * swing * on
		"cheer":
			# Crouches first, then jumps with both arms up.
			var ready := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.25, 0.42, t))
			var beat := maxf(t - 0.4, 0.0) * 1.55 * pace
			var up := absf(sin(beat * PI)) if t > 0.4 else 0.0
			p[D_TALL] = (0.10 * up - 0.13 * ready) * wide * on
			p[HOP] = (0.07 if calm else 0.40) * up * on
			p[ARM_L] = 2.05 * smoothstep(0.25, 0.42, t) * on - 0.3 * wide * up * on
			p[ARM_R] = p[ARM_L]
			p[D_NOD] = (0.17 * up - 0.12 * ready) * on
			p[STEP_L] = 0.06 * up * on
			p[STEP_R] = 0.06 * up * on
	return p


## Puts the parts in place. `clean` 1: from the standing pose instead of what the player made of it.
func _put(p: PackedFloat32Array, clean: float) -> void:
	_active = true
	var root := _from("Root", 0.0)
	var turn := Basis(Vector3.UP, p[TURN]) * Basis(Vector3.BACK, p[LEAN])
	_write("Root", Transform3D(turn * root.basis, root.origin + Vector3(p[SWAY], p[HOP], 0.0)))
	var sit := p[SIT_DOWN]
	var down := Vector3.DOWN * _sink * sit
	if _nodes.has("Body"):
		var own := _from("Body", clean)
		_write("Body", Transform3D(own.basis.scaled(Vector3(1.0, 1.0 + p[D_TALL], 1.0)), own.origin + down + Vector3.UP * 0.25 * p[D_TALL]))
	var rise := down + Vector3.UP * 0.45 * p[D_TALL]
	if _nodes.has("Head"):
		var own := _own("Head")
		var start_pose := _from("Head", clean)
		var head := Transform3D((start_pose.basis.orthonormalized() * Basis.from_euler(Vector3(p[D_NOD], p[D_YAW], p[D_TILT]))).orthonormalized(), start_pose.origin + rise)
		var follow := head * (start_pose if clean > 0.0 else own).affine_inverse()
		_write("Head", head)
		for part: String in ["EarL", "EarR"]:
			if _nodes.has(part):
				_write(part, follow * _from(part, clean))
	if _nodes.has("Tail"):
		var own := _from("Tail", clean)
		var calm_tail := own.basis.orthonormalized().slerp((_rest.Tail as Transform3D).basis, sit * 0.7)
		_write("Tail", Transform3D(Basis(Vector3.UP, p[WAG]) * calm_tail, own.origin + Vector3.DOWN * _tail_sink * sit))
	for side: float in [-1.0, 1.0]:
		var left := side < 0.0
		var foot := "FootL" if left else "FootR"
		if _nodes.has(foot):
			var own := _from(foot, clean)
			_write(foot, Transform3D(own.basis.orthonormalized() * Basis(Vector3.RIGHT, FOOT_TURN * sit),
				own.origin + FOOT_SIT * sit + Vector3.UP * p[STEP_L if left else STEP_R]))
		var arm := "ArmL" if left else "ArmR"
		if _nodes.has(arm):
			var own := _from(arm, clean)
			var spread := p[ARM_L if left else ARM_R]
			var raised := clampf(spread / 1.6, 0.0, 1.0)
			var swing := Basis.from_euler(Vector3(p[REACH_L if left else REACH_R], 0.0, side * spread))
			_write(arm, Transform3D(own.basis.orthonormalized() * swing * Basis.from_scale(Vector3(1.0, 1.0 + ARM_LONG * raised, 1.0)),
				own.origin + rise + Vector3(side * ARM_OUT, 0.02, -0.02) * raised))


func _from(part: String, clean: float) -> Transform3D:
	var own := _own(part)
	return _rest[part] if clean > 0.0 and part != "Root" else own
