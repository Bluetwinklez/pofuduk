extends Node3D
## Stone balls that roll along a straight lane, one after another. Each one first peeks out of its
## stone mouth and rocks, then rolls to the end, where it falls off the edge or bursts at a block.
## Touching a ball costs a heart and pushes the player sideways out of the lane.

const Parts := preload("res://scripts/level_parts.gd")
const RADIUS := 1.0
## Centre of the ball to the centre of the player: closer than this is a hit (ball looks 1.0 m).
const REACH := 1.2
const PEEK_TIME := 1.1
const PEEK_BACK := 0.9
const FALL_TIME := 0.9
const HEAR_RANGE := 17.0

## Lane on the ground.
var from := Vector3.ZERO
var to := Vector3.FORWARD
var speed := 5.5
var period := 5.0
var phase := 0.0
var bursts := false
## Hits so far (for the tests).
var hits := 0

var _clock := 0.0
var _count := 1
var _basis := Basis.IDENTITY
var _length := 1.0
var _balls: Array[MeshInstance3D] = []
var _was: Array[float] = []


## Call before adding to the tree.
func setup(start: Vector3, end: Vector3, ball_speed: float, seconds: float, offset := 0.0, burst_at_end := false) -> void:
	from = start
	to = end
	speed = ball_speed
	period = seconds
	phase = offset
	bursts = burst_at_end


func _ready() -> void:
	speed *= Game.danger_speed()
	_length = from.distance_to(to)
	var ahead := (to - from).normalized()
	var right := ahead.cross(Vector3.UP).normalized()
	_basis = Basis(right, right.cross(ahead), -ahead)
	_count = ceili(_life() / period)
	_clock = phase
	for i in _count:
		var ball := MeshInstance3D.new()
		ball.mesh = Parts.model("desert_ball")
		add_child(ball)
		var shadow := MeshInstance3D.new()
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.mesh = Parts.ball(0.95, 8)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		ball.add_child(shadow)
		_balls.append(ball)
		_was.append(_age(i))
		_place(i, _age(i))


func _life() -> float:
	return PEEK_TIME + _length / speed + (0.05 if bursts else FALL_TIME)


func _age(index: int, ahead := 0.0) -> float:
	return fposmod(_clock + ahead - index * period, _count * period)


## Way along the lane at this age, negative inside the mouth.
func _way(age: float) -> float:
	if age < PEEK_TIME:
		return -PEEK_BACK + (0.13 * sin((age - 0.5) * 21.0) if age > 0.5 else 0.0)
	return -PEEK_BACK + (age - PEEK_TIME) * speed * (_length + PEEK_BACK) / _length


func _center(age: float) -> Vector3:
	var way := _way(age)
	var spot := from - _basis.z * way + _basis.y * RADIUS
	if way > _length and not bursts:
		var past := (way - _length) / speed
		spot += Vector3.DOWN * 14.0 * past * past
	return spot


func _place(index: int, age: float) -> void:
	var ball := _balls[index]
	var alive := age < _life()
	if alive:
		# It grows inside the dark mouth, where nobody sees it.
		var grown := maxf(smoothstep(0.0, 0.4, age), 0.05)
		ball.global_transform = Transform3D(_basis * Basis(Vector3.RIGHT, -_way(age) / RADIUS) * Basis.from_scale(Vector3.ONE * grown), _center(age))
	if alive != ball.visible or age < _was[index]:
		ball.visible = alive
		ball.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_clock += delta
	for i in _count:
		var age := _age(i)
		_place(i, age)
		if _was[i] < PEEK_TIME and age >= PEEK_TIME and _heard(from):
			Sfx.play(&"roll", 0.55, -3.0)
		if bursts and _was[i] < _life() and age >= _life() and _heard(to):
			Parts.puff(self, to + Vector3.UP, Color(0.72, 0.52, 0.44), 14, 5.0)
			Sfx.play(&"land", 0.6, -3.0)
		_was[i] = age
		if _balls[i].visible:
			_touch(_center(age))


func _heard(place: Vector3) -> bool:
	return is_instance_valid(Game.player) and Game.player.global_position.distance_to(place) < HEAR_RANGE


func _touch(center: Vector3) -> void:
	var player := Game.player as CharacterBody3D
	if not is_instance_valid(player) or not Game.is_playing():
		return
	var chest := player.global_position + Vector3.UP * 0.55
	if center.distance_to(chest) > REACH or player.is_invulnerable():
		return
	hits += 1
	var side := signf((chest - center).dot(_basis.x))
	player.take_hit(player.global_position - _basis.x * (side if side != 0.0 else 1.0))


## Seconds until a ball can touch a player standing here (0 = now), at most `limit`. For the tests.
func time_to_hit(pos: Vector3, limit := 8.0) -> float:
	var ahead := 0.0
	while ahead < limit:
		for i in _count:
			var age := _age(i, ahead)
			if age < _life() and _center(age).distance_to(pos + Vector3.UP * 0.55) <= REACH:
				return ahead
		ahead += 1.0 / 60.0
	return limit


## True while the player is in the strip the balls use.
func in_lane(pos: Vector3) -> bool:
	var off := pos - from
	var way := off.dot(-_basis.z)
	return absf(off.dot(_basis.x)) < REACH and way > -1.5 and way < _length + 0.5 and absf(off.dot(_basis.y)) < 2.6
