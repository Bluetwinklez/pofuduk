extends "res://scripts/things/boss_base.gd"
## "Somurt", a sulky storm cloud. It floats over the far side of its court, out of reach, and lets lightning fall
## on marked spots; one of them is always where the player stands. From the second round on it also
## goes to one side, puffs up its cheeks and blows: arrows run over the floor, the wind pushes, and
## lightning waits along the far side, so the player runs against it. The wind is slower than a run.
## Then it is out of breath and hangs low beside a cloud pad (cloud_pad.gd): whoever is thrown up by
## the pad can jump on top of it. Only the lightning hurts; touching the cloud never does.

const SkyParts := preload("res://scripts/levels/parts_sky.gd")

enum State { WAIT, INTRO, FLOAT, WARN_BOLTS, BOLTS, WARN_WIND, WIND, TIRED, HURT, FRIEND }

const HALF := Vector3(1.75, 1.05, 1.35)  ## half the size of the body; the node is its middle
const HIGH := 4.5
const ASLEEP := 3.4
const LOW := 2.85
## This far beside the middle of the pad it hangs when it is tired.
const BESIDE := 2.9
const TOUCH_RADIUS := 2.1
const SPOT_RADIUS := 1.75
## Feet higher than this over the floor are over the lightning.
const SPOT_HEIGHT := 0.95
## One value for each round (number of hits taken).
const BOLTS_WARN: Array[float] = [1.4, 1.3, 1.2]
const SPOTS: Array[int] = [3, 4, 5]
const WIND_WARN: Array[float] = [1.4, 1.4, 1.3]
const WIND_TIME: Array[float] = [1.8, 1.8, 2.2]
const WIND_SPEED: Array[float] = [3.0, 3.0, 3.8]
const TIRED_TIME: Array[float] = [6.5, 6.0, 5.5]
## What it does in a round before it is tired.
const ROUNDS: Array[Array] = [
	[State.WARN_BOLTS, State.WARN_BOLTS],
	[State.WARN_BOLTS, State.WARN_WIND, State.WARN_BOLTS],
	[State.WARN_BOLTS, State.WARN_WIND, State.WARN_BOLTS, State.WARN_BOLTS],
]
const INTRO_TIME := 1.6
const FLOAT_TIME: Array[float] = [1.15, 1.0, 0.85]
const BOLTS_TIME := 0.4
const HURT_TIME := 1.3
const GREY := Color(0.60, 0.58, 0.78)
const GREY_LOW := Color(0.36, 0.34, 0.58)
const FRIEND_TOP := Color(1.0, 0.97, 0.98)
const FRIEND_LOW := Color(1.0, 0.82, 0.90)
const BROW := Color(0.20, 0.17, 0.40)
const YELLOW := Color(1.0, 0.88, 0.25)
const GUSTS := 9

## Middles of the tops of the cloud pads of the court; set by the arena.
var pads: Array[Vector3] = []
## Where lightning will fall next, on the floor.
var spots: Array[Vector3] = []
var wind_way := Vector3.RIGHT
## The pad beside which it hangs, index in `pads`.
var low_pad := 0

var _goal := Vector3.ZERO
var _body: MeshInstance3D
var _bolts: MultiMesh
var _gusts: MultiMesh


func _build() -> void:
	set_meta(&"boss_camera", {"distance": 3.2, "pitch": deg_to_rad(-23.0)})
	var shape := SphereShape3D.new()
	shape.radius = 1.4
	var node := CollisionShape3D.new()
	node.shape = shape
	add_child(node)
	_body = _add_look(_body_mesh(GREY, GREY_LOW), "Body", _look)
	_add_faces([&"grumpy", &"cross", &"tired", &"dizzy", &"happy"], HALF * Vector3(0.9, 1.0, 1.0), Vector3(0, 0.02, 0), 1.0, _look, BROW)
	BlobShadows.follow(self, _look, 2.1)
	_stars.position.y = 1.6
	_bolts = _many("Bolts", _bolt_mesh(), SPOTS[-1])
	_gusts = _many("Gusts", _gust_mesh(), GUSTS)


static func _body_mesh(top: Color, low: Color) -> ArrayMesh:
	var pieces: Array[Array] = [[SkyParts.shaded(Parts.ball(1.0, 12), low, top), &"", Parts.at(Vector3.ZERO, HALF)]]
	for puff: Array in [[Vector3(-1.45, -0.15, 0.1), 0.88], [Vector3(1.45, -0.12, 0.1), 0.92], [Vector3(-0.75, 0.62, 0.15), 0.82], [Vector3(0.6, 0.75, 0.2), 0.95], [Vector3(0.0, 0.1, 0.8), 1.05]]:
		pieces.append([SkyParts.shaded(Parts.ball(1.0, 7), low.lerp(top, 0.2), top), &"", Parts.at(puff[0], Vector3(1.0, 0.86, 1.0) * float(puff[1]))])
	return Parts.merge(pieces)


## Zigzag of light, one metre high, with its tip on the floor.
static func _bolt_mesh() -> ArrayMesh:
	var pieces: Array[Array] = []
	var from := Vector2(0.10, 1.0)
	for to: Vector2 in [Vector2(-0.42, 0.62), Vector2(0.34, 0.52), Vector2(-0.24, 0.26), Vector2(0.2, 0.2), Vector2(0.0, 0.0)]:
		var middle := (from + to) * 0.5
		var along := to - from
		pieces.append([ForestParts.painted(Parts.box(Vector3.ONE), YELLOW), &"", Transform3D(Basis(Vector3(along.x, along.y, 0), Vector3(0.30, 0.0, 0), Vector3(0, 0, 0.2)), Vector3(middle.x, middle.y, 0))])
		from = to
	return ForestParts.join([] as Array[Array], pieces)


## Flat arrow that runs over the floor along +X.
static func _gust_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color(0.16, 0.50, 0.95))
	tool.set_normal(Vector3.UP)
	for point: Vector2 in [Vector2(-1.5, -0.16), Vector2(0.4, 0.16), Vector2(-1.5, 0.16), Vector2(-1.5, -0.16), Vector2(0.4, -0.16), Vector2(0.4, 0.16), Vector2(0.3, -0.62), Vector2(1.4, 0.0), Vector2(0.3, 0.62)]:
		tool.add_vertex(Vector3(point.x, 0, point.y))
	var mesh := tool.commit()
	mesh.surface_set_material(0, SkyParts.unshaded(Color.WHITE, true))
	(mesh.surface_get_material(0) as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return mesh


func _many(node_name: String, mesh: Mesh, count: int) -> MultiMesh:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	copies.instance_count = count
	copies.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = copies
	node.top_level = true
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(center - Vector3(arena_radius, 1, arena_radius), Vector3(arena_radius * 2, HIGH + 3.0, arena_radius * 2))
	node.visible = false
	add_child(node)
	return copies


func _show_many(node_name: NodePath, copies: MultiMesh, count: int) -> void:
	copies.visible_instance_count = count
	(get_node(node_name) as Node3D).visible = count > 0


func _go_home() -> void:
	_show_many(^"Bolts", _bolts, 0)
	_show_many(^"Gusts", _gusts, 0)
	_goal = center + Vector3.UP * ASLEEP
	global_position = _goal
	spots.clear()


func _heart_height() -> float:
	return 2.5


func _tip() -> String:
	return "Yorulup alçalınca buluta çık, oradan üstüne zıpla!"


func _name() -> String:
	return "Somurt"


func is_vulnerable() -> bool:
	return state == State.TIRED and not _over


# --- Fight --------------------------------------------------------------------------------------

func _enter(next: int) -> void:
	super(next)
	_show_face({State.WARN_BOLTS: &"cross", State.BOLTS: &"cross", State.WARN_WIND: &"cross", State.WIND: &"tired", State.TIRED: &"tired", State.HURT: &"dizzy"}.get(next, &"grumpy"))
	_stars.visible = next == State.TIRED
	match next:
		State.WAIT:
			spots.clear()
		State.FLOAT:
			# Over the half where the player is not, so that he sees it.
			var away := -_flat_to(Game.player).limit_length(1.0) if is_instance_valid(Game.player) else Vector3.ZERO
			_goal = _over_floor(away.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * 4.5 + Vector3.UP * HIGH)
		State.WARN_BOLTS:
			Sfx.play(&"rumble", 1.5, 2.0)
			Sfx.play(&"switch_on", 0.7, 2.0)
		State.BOLTS:
			Sfx.play(&"splinter", 0.55, 4.0)
			Sfx.play(&"pound", 1.3)
			Game.shake.emit(0.3)
		State.WARN_WIND:
			Sfx.play(&"grab", 0.5, 4.0)
			Sfx.play(&"whoosh", 0.5, 3.0)
			Game.toast.emit("Rüzgâr geliyor! Ters yöne koş ya da yuvarlan.")
		State.WIND:
			Sfx.play(&"whoosh", 0.8, 5.0)
		State.TIRED:
			Sfx.play(&"boss_roar", 1.8, -6.0)
			Game.toast.emit(_tip())


func _run(player: CharacterBody3D, delta: float) -> void:
	var phase := _phase()
	var to := player.global_position - global_position
	if state != State.WAIT:
		_keep_inside(player)
	match state:
		State.WAIT:
			if _walked_in(player):
				_goal = _over_floor(Vector3(0, HIGH, 0))
				_begin(State.INTRO, "Somurt uyandı! Şimşek işaretinden çık ya da zıpla.")
		State.INTRO:
			_face(to, 4.0, delta)
			if _age > INTRO_TIME:
				_enter(State.FLOAT)
		State.FLOAT:
			_face(to, 4.0, delta)
			if _age > FLOAT_TIME[phase]:
				_next_attack(player)
		State.WARN_BOLTS:
			_face(to, 4.0, delta)
			if _age >= BOLTS_WARN[phase] * patience():
				_enter(State.BOLTS)
				_strike(player)
		State.BOLTS:
			if _age > BOLTS_TIME:
				_after_attack(player)
		State.WARN_WIND:
			_face(wind_way, 6.0, delta)
			if _age >= WIND_WARN[phase] * patience():
				_enter(State.WIND)
		State.WIND:
			# Its strength comes and goes softly.
			var share := minf(minf(_age, WIND_TIME[phase] - _age) * 4.0, 1.0)
			if not player.is_rolling() and player.global_position.y - center.y < SPOT_HEIGHT:
				player.move_and_collide(wind_way * WIND_SPEED[phase] * Game.danger_speed() * maxf(share, 0.0) * delta)
			if _age >= WIND_TIME[phase]:
				_enter(State.BOLTS)
				_strike(player)
		State.TIRED:
			_face(to, 2.0, delta)
			if _age > TIRED_TIME[phase] * patience():
				_turn = 0
				_enter(State.FLOAT)
		State.HURT:
			if _age > HURT_TIME:
				_turn = 0
				_enter(State.FLOAT)
	global_position = global_position.lerp(_goal, 1.0 - exp(-4.5 * delta))


func _over_floor(offset: Vector3) -> Vector3:
	return center + offset


func _next_attack(player: Node3D) -> void:
	var attack: int = ROUNDS[_phase()][_turn]
	_turn += 1
	if attack == State.WARN_WIND:
		# From one of the sides, so that the player is on the near half and has room.
		var out := _flat_to(player)
		wind_way = Vector3.RIGHT if out.x < 0.0 else Vector3.LEFT
		if absf(out.z) > absf(out.x):
			wind_way = Vector3.BACK if out.z < 0.0 else Vector3.FORWARD
		_goal = center - wind_way * (arena_radius + 0.5) + Vector3.UP * (LOW + 0.4)
		spots.clear()
		var side := wind_way.cross(Vector3.UP)
		for i in 3:
			spots.append(_clear_spot(center + wind_way * (arena_radius - SPOT_RADIUS - (0.2 if i == 1 else 1.7)) + side * (i - 1) * 4.6))
	else:
		_choose_spots(player)
	_enter(attack)


func _after_attack(player: Node3D) -> void:
	spots.clear()
	if _turn < ROUNDS[_phase()].size():
		_enter(State.FLOAT)
		return
	# Down to the pad nearest to the player.
	low_pad = 0
	for i in pads.size():
		if pads[i].distance_to(player.global_position) < pads[low_pad].distance_to(player.global_position):
			low_pad = i
	var pad := pads[low_pad]
	var inward := Vector3(center.x - pad.x, 0, center.z - pad.z).normalized()
	_goal = Vector3(pad.x, center.y + LOW, pad.z) + inward * BESIDE
	_enter(State.TIRED)


## The first spot is under the player, the others are spread out so that ways stay free between them.
## None lies under a pad, where nobody would see it.
func _choose_spots(player: Node3D) -> void:
	spots.clear()
	spots.append(_clear_spot(player.global_position))
	for attempt in 64:
		if spots.size() >= SPOTS[_phase()]:
			break
		var angle := _rng.randf() * TAU
		var spot := center + Vector3(sin(angle), 0, cos(angle)) * sqrt(_rng.randf()) * (arena_radius - 1.4)
		if _open_floor(spot) and spots.all(func(other: Vector3) -> bool: return other.distance_to(spot) > SPOT_RADIUS * 2.0 + 0.9):
			spots.append(spot)


## Keep the entire spot visible. If the target stands on a pad, place the nearest spot to its side.
func _clear_spot(spot: Vector3) -> Vector3:
	var offset := (spot - center).slide(Vector3.UP).limit_length(arena_radius - 1.1)
	spot = center + offset
	if _open_floor(spot):
		return spot
	for step in range(1, 9):
		for i in 16:
			var angle := TAU * i / 16.0
			var candidate := spot + Vector3(sin(angle), 0, cos(angle)) * step * 0.55
			if candidate.distance_to(center) <= arena_radius - 0.9 and _open_floor(candidate):
				return candidate
	return center


func _open_floor(spot: Vector3) -> bool:
	for pad in pads:
		if (spot - pad).slide(Vector3.UP).length() < SPOT_RADIUS + 1.55:
			return false
	return true


func _strike(player: CharacterBody3D) -> void:
	var under := player.global_position.y - center.y
	if under < -0.5 or player.is_rolling():
		return
	for spot in spots:
		var off := player.global_position - spot
		if under < SPOT_HEIGHT and Vector2(off.x, off.z).length() < SPOT_RADIUS:
			player.take_hit(spot)  # with the last heart this puts everything back to the start
			return


func _show_marks() -> void:
	var fill := 0.0
	match state:
		State.WARN_BOLTS:
			fill = _age / (BOLTS_WARN[_phase()] * patience())
		State.WARN_WIND:
			fill = _age / (WIND_WARN[_phase()] * patience() + WIND_TIME[_phase()])
		State.WIND:
			fill = (_age + WIND_WARN[_phase()] * patience()) / (WIND_WARN[_phase()] * patience() + WIND_TIME[_phase()])
		_:
			return
	var shown := 1.0 if state == State.WIND else smoothstep(0.0, 0.15, _age)
	for spot in spots:
		_marks.add_spot(spot, SPOT_RADIUS, fill, shown)


func _check_touch(player: CharacterBody3D) -> void:
	var to := player.global_position - global_position
	var height := to.y
	to.y = 0
	if to.length() > TOUCH_RADIUS or height < 0.0 or height > HALF.y + 0.25 or player.velocity.y >= -0.5 and not player.is_pounding():
		return
	# Off its back towards the middle of the court.
	var out := (center - player.global_position).slide(Vector3.UP).limit_length(1.0)
	if is_vulnerable():
		Fx.hit_stop(self, 0.07)
		_take_hit()
		player.launch(out * 4.0 + Vector3.UP * 9.0)


## The hit contract of CONTRACT.md. From below nothing reaches its head.
func hit(from: Node3D, _kind: StringName) -> void:
	if is_vulnerable() and from != null and from.global_position.y >= global_position.y:
		_take_hit()
	elif is_fighting() and state != State.HURT:
		_shrug()


func _be_hurt() -> void:
	spots.clear()
	_enter(State.HURT)
	_goal = _over_floor(Vector3(0, HIGH, 0))


## White and pink again, it stays over the court and smiles.
func _make_up() -> void:
	state = State.FRIEND
	spots.clear()
	_goal = _over_floor(Vector3(0, 3.3, 0))
	_body.mesh = _body_mesh(FRIEND_TOP, FRIEND_LOW)
	_show_face(&"happy")


# --- Poses --------------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var size := Vector3.ONE
	var lift := sin(_age * 2.2) * 0.12
	var pitch := 0.0
	var roll := 0.0
	match state:
		State.WAIT:
			size.y = 0.96 + sin(_age * 1.6) * 0.04
		State.INTRO:
			roll = sin(_age * 14.0) * 0.08
		State.WARN_BOLTS:
			# Pulls itself together, darker and lower.
			size = Vector3(0.92, 1.08, 0.92) * (1.0 + 0.03 * sin(_age * 24.0))
			pitch = -0.30
		State.BOLTS:
			size = Vector3(1.12, 0.86, 1.12)
			pitch = -0.30
		State.WARN_WIND:
			# Takes a deep breath: rounder and rounder.
			var breath := minf(_age / WIND_WARN[_phase()], 1.0)
			size = Vector3.ONE * (1.0 + 0.32 * breath)
			pitch = 0.18 * breath
		State.WIND:
			size = Vector3(0.88, 0.88, 1.2)
			pitch = -0.1
		State.TIRED:
			size = Vector3(1.10, 0.84 + sin(_age * 7.0) * 0.05, 1.10)
			lift = 0.0
			roll = sin(_age * 2.5) * 0.07
		State.HURT:
			size = Vector3(1.0, 0.8 + 0.2 * sin(_age * 18.0), 1.0)
		State.FRIEND:
			if not Calm.reduced():
				global_position = global_position.lerp(_goal, 1.0 - exp(-2.0 * delta))
			roll = sin(_age * 2.0) * 0.10
			if is_instance_valid(Game.player):
				_face(Game.player.global_position - global_position, 3.0, delta)
	if Calm.reduced():
		size = Vector3(0.92, 1.08, 0.92) if state in [State.WARN_WIND, State.WARN_BOLTS] else Vector3.ONE
		lift = 0.0
		pitch = 0.0
		roll = 0.0
	var blend := 1.0 if Calm.reduced() else 1.0 - exp(-10.0 * delta)
	_look.scale = _look.scale.lerp(size, blend)
	_look.position.y = lerpf(_look.position.y, lift, blend)
	_look.rotation.x = lerp_angle(_look.rotation.x, pitch, blend)
	_look.rotation.z = lerp_angle(_look.rotation.z, roll, blend)
	_draw_bolts()
	_draw_gusts()


func _draw_bolts() -> void:
	var count := spots.size() if state == State.BOLTS else 0
	var camera := get_viewport().get_camera_3d()
	for i in count:
		var tall := maxf(global_position.y - center.y, 3.0)
		# Its flat side to the camera, or the zigzag looks like a pole.
		var to := camera.global_position - spots[i] if camera else Vector3.BACK
		_bolts.set_instance_transform(i, Parts.at(spots[i], Vector3(2.0, tall, 2.0), Vector3(0, atan2(to.x, to.z) + PI * (i % 2), 0)))
	_show_many(^"Bolts", _bolts, count)


## Arrows over the floor that show where the wind goes: slow while it takes breath, fast when it blows.
func _draw_gusts() -> void:
	var count := GUSTS if state in [State.WARN_WIND, State.WIND] else 0
	var pace := 0.0 if Calm.reduced() else (2.0 if state == State.WARN_WIND else 9.0)
	var turn := atan2(-wind_way.z, wind_way.x)
	var side := wind_way.cross(Vector3.UP)
	for i in count:
		var row := floorf(i / 3.0)
		var aside := (i % 3 - 1) * 5.0 + (row - 1.0) * 1.3
		var long := sqrt(maxf(pow(arena_radius - 1.4, 2.0) - aside * aside, 1.0))
		var along := fposmod((row + 0.5) / 3.0 * long * 2.0 + _age * pace, long * 2.0) - long
		var grown := clampf(minf(along + long, long - along) * 0.8, 0.05, 1.0)
		_gusts.set_instance_transform(i, Parts.at(center + wind_way * along + side * aside + Vector3.UP * 0.16, Vector3.ONE * grown, Vector3(0, turn, 0)))
	_show_many(^"Gusts", _gusts, count)
