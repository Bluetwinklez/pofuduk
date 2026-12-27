extends "res://scripts/things/boss_base.gd"
## "Tostop", a grumpy ball of snow with a tuft of ice. It curls up, blinks orange and rolls in a
## straight line; the whole way is marked on the floor before. Rolling into one of the pillars of ice
## (ice_pillars.gd) makes it dizzy, and only then a stomp or a hit counts. Without a pillar in the way
## it only bumps into the wall. Jump or roll to dodge, or shelter behind a pillar.
## Each round is a little livelier: faster, and it bounces off the wall once, then twice; the way after
## a bounce is marked too. Only rolling hurts.

const Pillars := preload("res://scripts/things/ice_pillars.gd")

enum State { WAIT, INTRO, WADDLE, WARN_ROLL, ROLL, DIZZY, BUMP, HURT, FRIEND }

const SIZE := 1.35  ## radius of the ball
const TOUCH_RADIUS := 1.75
const TOP := 2.7
const TOP_DIZZY := 2.0
const ROLL_CLEARANCE := 0.95
## The middle of the boss stays this far from the wall, and from a pillar it rolls into.
const WALL_GAP := 1.4
const PILLAR_GAP := SIZE + Pillars.RADIUS
## One value for each round (number of hits taken).
const WALK_SPEED: Array[float] = [1.8, 2.2, 2.6]
const WADDLE_TIME: Array[float] = [1.9, 1.6, 1.3]
const ROLL_WARN: Array[float] = [1.3, 1.2, 1.1]
const ROLL_SPEED: Array[float] = [9.0, 10.5, 12.0]
const BOUNCES: Array[int] = [0, 1, 2]
const DIZZY_TIME: Array[float] = [4.6, 4.2, 3.8]
## The way is fixed this long before it rolls.
const AIM_LOCK := 0.85
const INTRO_TIME := 1.5
const BUMP_TIME := 1.0
const HURT_TIME := 1.2
const FUR := Color(0.93, 0.95, 1.0)
const FUR_LOW := Color(0.68, 0.76, 0.93)
const ICE := Color(0.36, 0.78, 0.95)
const MITT := Color(0.90, 0.32, 0.38)
const BROW := Color(0.22, 0.30, 0.62)

var pillars: Pillars
## The way of the next roll: [from, direction, length] for every straight piece.
var way: Array[Array] = []
var target := -1  ## pillar at the end of the way, -1 for the wall

var _leg := 0
var _rolled := 0.0
var _ball: Node3D
var _walk := 0.0


func _build() -> void:
	var shape := SphereShape3D.new()
	shape.radius = SIZE
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = SIZE
	add_child(node)
	_ball = Node3D.new()
	_ball.name = "Ball"
	_ball.position.y = SIZE
	_look.add_child(_ball)
	_add_look(_body_mesh(), "Body", _ball)
	_add_faces([&"grumpy", &"cross", &"dizzy", &"happy"], Vector3.ONE * SIZE, Vector3.ZERO, 1.0, _ball, BROW)
	BlobShadows.follow(self, _look, 1.9)
	_stars.position.y = 2.7


static func _body_mesh() -> ArrayMesh:
	var pieces: Array[Array] = []
	var add := func(mesh: Mesh, color: Color, xform: Transform3D) -> void:
		pieces.append([ForestParts.painted(mesh, Color(color, Parts.MODEL_ALPHA)), &"", xform])
	var lump := Parts.ball(1.0, 6)
	add.call(Parts.ball(SIZE, 12), FUR, Transform3D.IDENTITY)
	# Patches of packed snow: they show that it turns.
	for spot: Vector3 in [Vector3(0.8, 0.1, 0.6), Vector3(-0.7, 0.3, 0.7), Vector3(0.1, -0.7, 0.7), Vector3(0.3, 0.8, 0.5), Vector3(-0.8, -0.6, 0.1)]:
		var out := spot.normalized()
		add.call(lump, FUR_LOW, Transform3D(Basis.looking_at(out, Vector3.RIGHT) * Basis.from_scale(Vector3(0.42, 0.36, 0.09)), out * SIZE * 0.98))
	# A crest of ice, mittens and flat boots.
	for i in 5:
		var lean := (i - 2) * 0.32
		var long := 0.85 - 0.16 * absf(i - 2)
		add.call(Parts.cylinder(0.0, 0.17, long, 6), ICE, Parts.at(Vector3(sin(lean) * 1.45, cos(lean) * 1.45 + long * 0.12, 0.1), Vector3.ONE, Vector3(0.12 * (i % 2), 0, -lean)))
	for side: float in [-1.0, 1.0]:
		add.call(lump, MITT, Parts.at(Vector3(side * 1.38, -0.22, -0.30), Vector3(0.30, 0.38, 0.32)))
		add.call(lump, BROW, Parts.at(Vector3(side * 0.55, -1.18, -0.28), Vector3(0.40, 0.22, 0.55)))
	return Parts.merge(pieces)


func _go_home() -> void:
	global_position = center
	target = -1
	way.clear()
	_ball.rotation = Vector3.ZERO
	if pillars:
		pillars.restore()


func _tip() -> String:
	return "Şimdi olmaz! Önce buz direğine çarpsın."


func _name() -> String:
	return "Tostop"


func is_vulnerable() -> bool:
	return state == State.DIZZY and not _over


# --- Fight --------------------------------------------------------------------------------------

func _enter(next: int) -> void:
	super(next)
	_show_face({State.WARN_ROLL: &"cross", State.ROLL: &"cross", State.DIZZY: &"dizzy", State.HURT: &"dizzy"}.get(next, &"grumpy"))
	_stars.visible = next == State.DIZZY
	if pillars:
		pillars.hold = next in [State.WARN_ROLL, State.ROLL]
	match next:
		State.WARN_ROLL:
			Sfx.play(&"roll", 0.5, 4.0)
			Sfx.play(&"switch_on", 0.55, 2.0)
		State.ROLL:
			Sfx.play(&"dive", 0.55, 2.0)
			_leg = 0
			_rolled = 0.0
		State.DIZZY:
			Sfx.play(&"pound", 0.8, 3.0)
			Game.shake.emit(0.45)
		State.BUMP:
			Sfx.play(&"land", 0.6, 3.0)
			Game.shake.emit(0.25)


func _run(player: CharacterBody3D, delta: float) -> void:
	var phase := _phase()
	var to := player.global_position - global_position
	to.y = 0
	if state != State.WAIT:
		_keep_inside(player)
	match state:
		State.WAIT:
			if _walked_in(player):
				_begin(State.INTRO, "Tostop yuvarlanacak! Zıpla ya da bir buz direğinin arkasına geç.")
		State.INTRO:
			_face(to, 5.0, delta)
			if _age > INTRO_TIME:
				_enter(State.WADDLE)
		State.WADDLE:
			_face(to, 5.0, delta)
			if to.length() > 5.0:
				_step(-global_basis.z * WALK_SPEED[phase] * Game.danger_speed() * delta)
			if _age > WADDLE_TIME[phase] * patience():
				_enter(State.WARN_ROLL)
		State.WARN_ROLL:
			if _age < ROLL_WARN[phase] * patience() - AIM_LOCK or way.is_empty():
				_face(to, 9.0, delta)
				_plan(-global_basis.z, BOUNCES[phase])
			elif _age >= ROLL_WARN[phase] * patience():
				_enter(State.ROLL)
		State.ROLL:
			_roll(ROLL_SPEED[phase] * Game.danger_speed() * delta)
		State.DIZZY:
			_face(to, 3.0, delta)
			if _age > DIZZY_TIME[phase] * patience():
				_enter(State.WADDLE)
		State.BUMP:
			if _age > BUMP_TIME:
				_enter(State.WADDLE)
		State.HURT:
			_face(to, 3.0, delta)
			if _age > HURT_TIME:
				_enter(State.WADDLE)


## The way from here: straight to the first pillar or the wall, and on from the wall while there are
## bounces left. Everything of it is marked on the floor.
func _plan(dir: Vector3, bounces: int) -> void:
	way.clear()
	target = -1
	var from := Vector3(global_position.x, center.y, global_position.z)
	dir = Vector3(dir.x, 0, dir.z).normalized()
	for i in bounces + 1:
		var long := _way_to_wall(from, dir)
		for k in pillars.count():
			if not pillars.stands(k):
				continue
			var off := pillars.place(k) - from
			off.y = 0
			var along := off.dot(dir)
			var aside := (off - dir * along).length()
			if along <= 0.0 or aside >= PILLAR_GAP:
				continue
			var hit := maxf(along - sqrt(PILLAR_GAP * PILLAR_GAP - aside * aside), 0.0)
			if hit < long:
				long = hit
				target = k
		way.append([from, dir, long])
		if target >= 0:
			return
		from += dir * long
		dir = dir.bounce((center - from).normalized())


## Metres until the wall stops it in this direction.
func _way_to_wall(from: Vector3, dir: Vector3) -> float:
	var off := from - center
	off.y = 0.0
	var along := off.dot(dir)
	var limit := arena_radius - WALL_GAP
	return maxf(sqrt(maxf(along * along - off.length_squared() + limit * limit, 0.0)) - along, 0.0)


func _roll(step: float) -> void:
	_rolled += step
	while _rolled >= float(way[_leg][2]):
		_rolled -= float(way[_leg][2])
		if _leg == way.size() - 1:
			global_position = way[_leg][0] + way[_leg][1] * way[_leg][2]
			_ball.rotation.x = 0.0
			if target >= 0:
				pillars.shatter(target)
				_enter(State.DIZZY)
			else:
				_enter(State.BUMP)
			way.clear()
			return
		_leg += 1
		Sfx.play(&"bounce", 0.6, 2.0)
		if not Calm.reduced():
			var bounce_at: Vector3 = way[_leg][0]
			Parts.puff(get_parent(), bounce_at + Vector3.UP * 0.8, FUR, 6, 4.0)
	global_position = way[_leg][0] + way[_leg][1] * _rolled
	var ahead: Vector3 = way[_leg][1]
	rotation.y = atan2(-ahead.x, -ahead.z)


## A step over the floor, around the pillars.
func _step(step: Vector3) -> void:
	var spot := global_position + step - center
	spot.y = 0
	spot = spot.limit_length(arena_radius - WALL_GAP)
	for i in pillars.count():
		var off := spot - (pillars.place(i) - center)
		off.y = 0
		if pillars.stands(i) and off.length() < PILLAR_GAP + 0.3 and off.length() > 0.01:
			spot = pillars.place(i) - center + off.normalized() * (PILLAR_GAP + 0.3)
	global_position = center + Vector3(spot.x, 0, spot.z)


func _show_marks() -> void:
	if state != State.WARN_ROLL and state != State.ROLL:
		return
	var shown := smoothstep(0.0, 0.15, _age) if state == State.WARN_ROLL else 1.0
	var fill := clampf(_age / (ROLL_WARN[_phase()] * patience()), 0.0, 1.0) if state == State.WARN_ROLL else 1.0
	for i in way.size():
		var long := maxf(way[i][2], 0.01)
		if state == State.WARN_ROLL or i > _leg:
			_marks.add_lane(way[i][0], way[i][1], long, TOUCH_RADIUS, fill, shown)
		elif i == _leg:
			# What it has passed is safe again.
			_marks.add_lane(global_position, way[i][1], maxf(long - _rolled, 0.01), TOUCH_RADIUS, 1.0)


func _check_touch(player: CharacterBody3D) -> void:
	var to := player.global_position - global_position
	var height := to.y
	to.y = 0
	var top := TOP_DIZZY if state == State.DIZZY else TOP
	if to.length() > TOUCH_RADIUS or height > top or height < -1.1:
		return
	var out := to.normalized() if to.length() > 0.2 else global_basis.z
	var from_above: bool = player.velocity.y < -0.5 and height > top * 0.5
	if state == State.ROLL:
		if height <= ROLL_CLEARANCE and not player.is_rolling():
			player.take_hit(global_position)
	elif is_vulnerable() and (from_above or player.is_pounding()):
		Fx.hit_stop(self, 0.07)
		_take_hit()
		player.launch(out * 4.0 + Vector3.UP * 10.0)


## The hit contract of CONTRACT.md.
func hit(_from: Node3D, _kind: StringName) -> void:
	if is_vulnerable():
		_take_hit()
	elif is_fighting() and state != State.HURT:
		_shrug()


func _be_hurt() -> void:
	_enter(State.HURT)


## It sits up, smiles, and stays where it is.
func _make_up() -> void:
	state = State.FRIEND
	way.clear()
	_ball.rotation = Vector3.ZERO
	_show_face(&"happy")


# --- Poses --------------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var size := Vector3.ONE
	var pitch := 0.0
	var lift := 0.0
	var sway := 0.0
	match state:
		State.WAIT:
			size = Vector3(1.04, 0.93 + sin(_age * 2.0) * 0.03, 1.04)
			pitch = -0.22
		State.INTRO:
			lift = maxf(sin(_age * 9.0), 0.0) * 0.35 * Calm.camera_move()
			size.y = 1.0 + 0.06 * sin(_age * 18.0)
		State.WADDLE:
			_walk += delta * (7.0 + 1.5 * hits)
			sway = sin(_walk) * 0.16
			lift = absf(cos(_walk)) * 0.12
		State.WARN_ROLL:
			# Curls up low and swings back, ready to go.
			size = Vector3(1.10, 0.84, 1.06)
			pitch = 0.38 + sin(_age * 26.0) * 0.04
		State.ROLL:
			size = Vector3(1.08, 0.46, 1.08)
			if not Calm.reduced():
				_ball.rotation.x -= ROLL_SPEED[_phase()] / SIZE * delta
		State.DIZZY:
			size = Vector3(1.14, 0.76, 1.14)
			sway = sin(_age * 4.0) * 0.12
		State.BUMP:
			sway = sin(_age * 22.0) * 0.12 * (1.0 - _age / BUMP_TIME)
		State.HURT:
			size = Vector3(1.0, 0.85 + 0.2 * sin(_age * 18.0), 1.0)
		State.FRIEND:
			# A few happy hops, then it rocks from side to side and looks at the player.
			lift = absf(sin(_age * 6.0)) * 0.5 * clampf(2.6 - _age, 0.0, 1.0)
			sway = sin(_age * 2.6) * 0.09
			if is_instance_valid(Game.player):
				_face(Game.player.global_position - global_position, 3.0, delta)
	if Calm.reduced():
		if state not in [State.WARN_ROLL, State.ROLL]:
			size = Vector3.ONE
		pitch = 0.0
		lift = 0.0
		sway = 0.0
		_ball.rotation.x = 0.0
	var blend := 1.0 if Calm.reduced() else 1.0 - exp(-12.0 * delta)
	_look.scale = _look.scale.lerp(size, blend)
	_look.position.y = lerpf(_look.position.y, lift, blend)
	if state != State.ROLL:
		_ball.rotation.x = lerp_angle(_ball.rotation.x, pitch, blend)
	_ball.rotation.z = lerp_angle(_ball.rotation.z, sway, blend)
