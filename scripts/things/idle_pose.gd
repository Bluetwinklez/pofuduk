extends RefCounted
## What the player's animal does when nobody plays: after START seconds of standing still it looks
## around and stretches, after DOZE seconds it sits down and dozes. Made by model_face.gd, which is
## the root of the animal, and run right after player.gd has posed the parts: it only turns and
## moves the parts of the model a little further, so it can neither delay nor change a movement.
## Any input ends it: the pose is gone within OUT seconds, while the player already runs or jumps.
## With reduced motion there is no stretching and no nodding, and everything is slow.

const Calm := preload("res://scripts/motion.gd")
const START := 5.0
const DOZE := 20.0
const OUT := 0.1
## The eyes close this long after it began to sit down.
const EYES := 1.4
const ACTIONS: Array[StringName] = [&"jump", &"attack", &"roll", &"pause", &"move_left", &"move_right", &"move_forward", &"move_back"]
## Between START and DOZE: [from, to, what].
const ACTS: Array[Array] = [[5.0, 8.4, &"look"], [9.6, 12.2, &"stretch"], [13.6, 17.0, &"look_back"]]
## More than this in one tick (metres) means that something moves the player.
const STILL_STEP := 0.001
## How far each animal sinks when it sits. The feet go forward with the toes up; a tail stays
## above the ground (TAIL_CLEAR) and may sink less.
const SIT := {"chick": 0.085, "cat": 0.10, "rabbit": 0.085, "frog": 0.105, "fox": 0.10, "penguin": 0.055,
	"raccoon": 0.085, "crocodile": 0.082}
const TAIL_CLEAR := 0.012
const FOOT_SIT := Vector3(0, 0.035, -0.13)
const FOOT_TURN := 1.05
const PARTS: Array[String] = ["Body", "Head", "Tail", "FootL", "FootR", "ArmL", "ArmR", "EarL", "EarR"]

enum { YAW, NOD, TILT, LIFT, SPREAD, REACH, TALL, SITTING, HOLD, COUNT }

## Seconds since the last input or movement.
var still := 0.0
var dozing := false

var _model: Node3D
var _player: CharacterBody3D
var _nodes := {}
var _rest := {}  ## part -> its transform when the model was built
var _base := {}  ## part -> what the player made of it in this tick
var _written := {}
var _now := PackedFloat32Array()
var _active := false
var _last := Transform3D.IDENTITY
var _sink := 0.09
var _tail_sink := 0.09
var _arms := 1.15


func _init(model: Node3D, player: CharacterBody3D) -> void:
	_model = model
	_player = player
	_now.resize(COUNT)
	_now.fill(0.0)
	for part in PARTS:
		var node := model.get_node_or_null(part) as MeshInstance3D
		if node:
			_nodes[part] = node
			_rest[part] = node.transform
	_sink = SIT.get(String(model.name).trim_prefix("Model_"), 0.055)
	if _nodes.has("Tail"):
		var tail: MeshInstance3D = _nodes.Tail
		_tail_sink = clampf((tail.transform * tail.get_aabb()).position.y - TAIL_CLEAR, 0.0, _sink)


## An input or anything else that ends it. `at_once` for a cut, where nobody sees the way back.
func wake(at_once := false) -> void:
	still = 0.0
	if dozing:
		dozing = false
		_face(&"")
	if at_once and _active:
		_now.fill(0.0)
		_restore()


## Once in every physics tick, after the player.
func tick(delta: float) -> void:
	if _is_quiet():
		still += delta
	else:
		wake(not Game.is_playing() or int(_player.get(&"attack_hit")) > 0)
	_last = _player.global_transform
	if still < START and not _active:
		return
	var goal := _goal(Calm.reduced())
	var pace := 30.0 if still < START else (2.5 if Calm.reduced() else 5.0)
	var share := 1.0 - exp(-pace * delta)
	var most := 0.0
	for i in COUNT:
		_now[i] = lerpf(_now[i], goal[i], share)
		most = maxf(most, absf(_now[i]))
	if still < START and (most < 0.05 or still >= OUT):
		_now.fill(0.0)
		_restore()
		return
	_active = true
	_apply()


func _is_quiet() -> bool:
	if not Game.is_playing() or not _player.is_on_floor() or int(_player.get(&"move")) != 0:
		return false
	if _player.is_invulnerable() or _player.velocity.length_squared() > 0.0025:
		return false
	if _player.get_platform_velocity().length_squared() > 0.0001:
		return false
	if _player.global_position.distance_squared_to(_last.origin) > STILL_STEP * STILL_STEP:
		return false
	if _player.global_basis.z.distance_squared_to(_last.basis.z) > 0.00001:
		return false
	for action in ACTIONS:
		if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
			return false
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back", Native.move_dead_zone()) != Vector2.ZERO:
		return false
	return still < START - 0.1 or not _in_cutscene()


## The camera flies somewhere by itself.
func _in_cutscene() -> bool:
	var node: Node = _player.get_viewport().get_camera_3d()
	while node:
		if node.has_method(&"is_intro_running"):
			return node.is_intro_running()
		node = node.get_parent()
	return false


## The pose at this moment. Nothing here depends on earlier ticks, so nothing can get stuck.
func _goal(calm: bool) -> PackedFloat32Array:
	var goal := PackedFloat32Array()
	goal.resize(COUNT)
	goal.fill(0.0)
	if still < START:
		return goal
	if still >= DOZE:
		var slept := still - DOZE
		goal[SITTING] = 1.0
		goal[HOLD] = 1.0
		goal[REACH] = 0.45
		if slept > EYES:
			goal[NOD] = -0.10
			goal[TILT] = 0.09
			if not calm:  # breathing: the head sinks and the body rises
				goal[NOD] -= 0.035 * sin(slept * 1.6)
				goal[TALL] = 0.018 * sin(slept * 1.6 + 1.2)
			if not dozing or _model.get(&"mood") == &"":
				dozing = true
				_face(&"sleepy")
		return goal
	for act in ACTS:
		if still < act[0] or still > act[1]:
			continue
		var t: float = (still - act[0]) / (act[1] - act[0])
		var on := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.88, 1.0, t))
		goal[HOLD] = on
		if act[2] == &"stretch":
			if calm:
				goal[HOLD] = 0.0
				continue
			goal[SPREAD] = _arms * on
			goal[TALL] = 0.07 * on
			goal[NOD] = 0.10 * on
			goal[LIFT] = 0.012 * on
			if t > 0.2 and t < 0.75 and _model.get(&"mood") == &"":
				_face(&"sleepy", 0.8)
		else:
			# One side, then the other.
			var side := 1.0 if act[2] == &"look" else -1.0
			goal[YAW] = side * (0.28 if calm else 0.5) * on * cos(PI * smoothstep(0.32, 0.66, t))
			goal[NOD] = 0.0 if calm else 0.05 * on
	return goal


func _face(mood: StringName, seconds := 0.0) -> void:
	if mood != &"" or _model.get(&"mood") == &"sleepy":
		_model.call(&"set_mood", mood, seconds)


## What the player made of the part in this tick, also when the player did not pose it.
func _own(part: String) -> Transform3D:
	var node: Node3D = _nodes[part]
	if not _written.has(part) or node.transform != _written[part]:
		_base[part] = node.transform
	return _base[part]


func _write(part: String, to: Transform3D) -> void:
	var node: Node3D = _nodes[part]
	node.transform = to
	_written[part] = node.transform


func _restore() -> void:
	for part: String in _written:
		var node: Node3D = _nodes[part]
		if node.transform == _written[part]:
			node.transform = _base[part]
	_written.clear()
	_base.clear()
	_active = false


func _apply() -> void:
	var sit := _now[SITTING]
	var down := Vector3.DOWN * _sink * sit
	var tall := 1.0 + _now[TALL]
	if _nodes.has("Body"):
		var own := _own("Body")
		# Grows upwards from its lower end, a third of a metre below the middle.
		_write("Body", Transform3D(own.basis.scaled(Vector3(1.0, tall, 1.0)), own.origin + down + Vector3.UP * 0.25 * _now[TALL]))
	var rise := down + Vector3.UP * (0.45 * _now[TALL] + _now[LIFT])
	if _nodes.has("Head"):
		var own := _own("Head")
		var calm_head := own.basis.orthonormalized().slerp(Basis.IDENTITY, clampf(_now[HOLD], 0.0, 1.0))
		var head := Transform3D((calm_head * Basis.from_euler(Vector3(_now[NOD], _now[YAW], _now[TILT]))).orthonormalized(), own.origin + rise)
		var follow := head * own.affine_inverse()
		_write("Head", head)
		for part: String in ["EarL", "EarR"]:
			if _nodes.has(part):
				_write(part, follow * _own(part))
	if _nodes.has("Tail"):
		var own := _own("Tail")
		var rest: Transform3D = _rest.Tail
		_write("Tail", Transform3D(own.basis.orthonormalized().slerp(rest.basis, sit * 0.7), own.origin + Vector3.DOWN * _tail_sink * sit))
	for side: float in [-1.0, 1.0]:
		var foot := "FootL" if side < 0.0 else "FootR"
		if _nodes.has(foot):
			var own := _own(foot)
			_write(foot, Transform3D(own.basis.orthonormalized() * Basis(Vector3.RIGHT, FOOT_TURN * sit), own.origin + FOOT_SIT * sit))
		var arm := "ArmL" if side < 0.0 else "ArmR"
		if _nodes.has(arm):
			var own := _own(arm)
			_write(arm, Transform3D(own.basis.orthonormalized() * Basis.from_euler(Vector3(_now[REACH], 0.0, side * _now[SPREAD])), own.origin + rise))
