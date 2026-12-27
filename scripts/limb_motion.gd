extends RefCounted
## Follow-through of ears, tail, arms, cape and hat: each hangs on a damped spring fixed to a body
## that moves. No nodes and no clock in here, so tests can run it at any frame rate.
##
## Two things drive a spring. The goal is where the part wants to be at this speed. The push is the
## change of the body's own velocity (jump, landing, braking, turn), which the part does not follow:
## it adds speed directly, so a jolt gives the same swing however long the frame was.

const Fx := preload("res://scripts/fx.gd")

## hz, damp: the spring. up, ahead, side, turn: speed gained for each 1 m/s (turn: rad/s) that the
## body gains. low, high: limits of the bend. swing: limit of the swing; in: limit toward the head.
const KINDS := {
	&"Tail": {"hz": 3.0, "damp": 0.45, "up": 0.40, "ahead": 0.35, "side": 0.45, "turn": 0.45,
			"low": -0.55, "high": 0.45, "swing": 0.75, "in": 0.75},
	&"Ear": {"hz": 3.4, "damp": 0.45, "up": 0.50, "ahead": 0.40, "side": 0.30, "turn": 0.10,
			"low": -0.30, "high": 0.55, "swing": 0.42, "in": 0.16},
	&"Arm": {"hz": 3.2, "damp": 0.40, "up": 0.0, "ahead": 0.0, "side": 0.0, "turn": 0.0,
			"low": -1.0, "high": 1.0, "swing": 1.4, "in": 1.4},
	# bend: how far the hem flies back, swing: how far it goes sideways, both for each metre down.
	&"Cape": {"hz": 2.4, "damp": 0.55, "up": 0.25, "ahead": 0.35, "side": 0.25, "turn": 0.10,
			"low": 0.0, "high": 0.7, "swing": 0.22, "in": 0.22},
	# bend: metres above the head.
	&"Hat": {"hz": 4.0, "damp": 0.5, "up": 0.09, "ahead": 0.0, "side": 0.0, "turn": 0.0,
			"low": 0.0, "high": 0.06, "swing": 0.0, "in": 0.0},
}
const MAX_PLACE := 2.0
const MAX_SPEED := 40.0


## What the body does in one step. `gain` is the change of velocity in the body's own directions.
class Drive:
	var ahead := 0.0  ## speed forward
	var up := 0.0  ## speed upward, 0 on the ground
	var turn := 0.0  ## turning speed
	var gain := Vector3.ZERO
	var gain_turn := 0.0
	var landed := false
	var _velocity := Vector3.ZERO

	func read(basis: Basis, velocity: Vector3, turning: float, grounded: bool) -> void:
		var inside := basis.inverse()
		ahead = -(inside * velocity).z
		up = 0.0 if grounded else velocity.y
		gain = inside * (velocity - _velocity)
		gain_turn = turning - turn
		landed = _velocity.y < -3.0 and gain.y > 3.0
		turn = turning
		_velocity = velocity

	func forget() -> void:
		_velocity = Vector3.ZERO
		turn = 0.0


class Limb:
	var node: Node3D
	var part: String
	var at: Vector3
	var kind: StringName  ## a key of KINDS
	var side := 0.0  ## -1 left, 1 right
	var hz := 3.2
	var on_head := false  ## moves with the head although it is not its child
	var room := 1.0  ## share of the limits that is free: less for a tail under a cape
	var lean := 0.0  ## bend at rest
	var bend := Vector2.ZERO  ## angle around X and its speed
	var swing := Vector2.ZERO  ## around Y for a tail, around Z for the others
	# The numbers of KINDS, copied: looking them up every tick costs more than the spring.
	var _damp := 0.5
	var _up := 0.0
	var _ahead := 0.0
	var _side := 0.0
	var _turn := 0.0
	var _low := 0.0
	var _high := 0.0
	var _left := 0.0
	var _right := 0.0
	var _bend_goal := 0.0
	var _swing_goal := 0.0

	func setup(limb_kind: StringName) -> void:
		kind = limb_kind
		var spec: Dictionary = KINDS[kind]
		hz = float(spec.hz) + side * 0.25  # a pair never swings quite together
		_damp = spec.damp
		_up = spec.up
		_ahead = spec.ahead
		_side = spec.side
		_turn = spec.turn
		_low = spec.low
		_high = spec.high
		# Around Z a positive angle leans to the left: away from the head for a left ear.
		_left = spec.swing if side <= 0.0 else spec["in"]
		_right = spec.swing if side > 0.0 else spec["in"]

	## Narrower limits where something is in the way: how far up the tail may bend, or how far an
	## ear may lean toward the head.
	func keep_below(angle: float) -> void:
		_low = maxf(_low, -angle)

	func keep_out(angle: float) -> void:
		if side > 0.0:
			_left = minf(_left, angle)
		else:
			_right = minf(_right, angle)

	## `sway` and `lift` are added to the goals: wagging, stride.
	func advance(drive: Drive, lift: float, sway: float, delta: float) -> void:
		var bend_to := lift
		var swing_to := sway
		var bend_push := drive.gain.y * _up - drive.gain.z * _ahead
		var swing_push := drive.gain.x * _side
		match kind:
			&"Tail":  # left behind: down on the way up, up in a fall, out in a curve
				bend_to += clampf(drive.up * 0.045, -0.5, 0.4) - 0.12 * clampf(drive.ahead / 7.0, 0.0, 1.0)
				swing_to -= drive.turn * 0.055
				swing_push = -swing_push - drive.gain_turn * _turn
			&"Ear":  # blown back by speed, lifted and spread in a fall
				bend_to += clampf(drive.ahead * 0.03, -0.1, 0.3) + clampf(drive.up * 0.03, -0.25, 0.35)
				swing_to -= drive.turn * 0.02 + side * clampf(-drive.up * 0.022, 0.0, 0.3)
				swing_push -= drive.gain_turn * _turn
			&"Cape":
				bend_to += clampf(drive.ahead * 0.05, 0.0, 0.45) + clampf(-drive.up * 0.03, 0.0, 0.4)
				bend_push = -drive.gain.y * _up - drive.gain.z * _ahead
				swing_to -= drive.turn * 0.012
				swing_push = -swing_push - drive.gain_turn * _turn
			&"Hat":  # jumps off the head a little when the body stops falling
				bend_push = drive.gain.y * _up if drive.landed else 0.0
		bend = follow(bend, _bend_goal, bend_to, bend_push, hz, _damp, delta)
		swing = follow(swing, _swing_goal, swing_to, swing_push, hz, _damp, delta)
		_bend_goal = bend_to
		_swing_goal = swing_to

	func bend_angle() -> float:
		return lean + soften(bend.x, _low * room, _high * room)

	func swing_angle() -> float:
		return soften(swing.x, -_right * room, _left * room)

	func pose() -> Basis:
		var x := bend_angle()
		var other := swing_angle()
		match kind:
			&"Tail":
				return Basis.from_euler(Vector3(x, other, 0.0))
			&"Cape":  # leans, so the collar stays where it is and the hem moves
				return Basis(Vector3.RIGHT, Vector3(-other, 1.0 - x * x * 0.35, -x), Vector3.BACK)
			&"Hat":
				return Basis.IDENTITY
		return Basis.from_euler(Vector3(x, 0.0, other))

	## One step of a spring whose goal moves evenly from `from` to `to` meanwhile, with a push spread
	## over the step. Exact for the moving goal, whatever the frame time.
	static func follow(state: Vector2, from: float, to: float, push: float, hz: float, damp: float, delta: float) -> Vector2:
		if delta <= 0.0:
			return state
		var pace := (to - from) / delta
		var lag := 2.0 * damp * pace / (TAU * hz)
		var off := Fx.spring(Vector2(state.x - from + lag, state.y + push * 0.5 - pace), 0.0, hz, damp, delta)
		var next := Vector2(off.x + to - lag, off.y + pace + push * 0.5)
		next.y = clampf(next.y, -MAX_SPEED, MAX_SPEED)
		if absf(next.x) > MAX_PLACE:
			next = Vector2(clampf(next.x, -MAX_PLACE, MAX_PLACE), 0.0)
		return next

	## Follows x near 0 and approaches a limit without ever passing it or stopping hard.
	static func soften(x: float, low: float, high: float) -> float:
		var limit := high if x > 0.0 else -low
		return limit * tanh(x / limit) if limit > 0.0 else 0.0
