extends "res://scripts/things/moving_platform.gd"
## A passenger starts a crossing. An empty deck answers the nearer landing.

const Motion := preload("res://scripts/motion.gd")
const RETURN_TIME := 4.0
const DOCK_RADIUS := 12.0

enum State { WAIT, RIDE, DOCKED }

var vent: Area3D
var state := State.WAIT
var _toward_b := true
var _duration := 0.0
var _boarding := 0.0
var _left_deck := true  ## a passenger who has just arrived must step off before the next trip
var _carrying := false
var _marks: MeshInstance3D
var _pulse := 0.0


func _ready() -> void:
	pause_time = 0.5
	super()


func _physics_process(delta: float) -> void:
	if not Game.world_playing() or Game.in_hub or not running:
		return
	if state == State.RIDE:
		_clock = minf(_clock + delta, _duration)
		# Accumulating 1/60 can leave the final tick a fraction short.
		if _duration - _clock < 0.000001:
			_clock = _duration
		position = point_a.lerp(point_b, progress(_clock))
		if _clock >= _duration:
			state = State.DOCKED if _toward_b else State.WAIT
			_left_deck = not _carrying
		return

	if not is_instance_valid(Game.player) or not Game.player is CharacterBody3D or not Game.player.is_inside_tree():
		_boarding = 0.0
		return
	var player := Game.player as CharacterBody3D
	var feet := player.global_position - global_position
	var over := absf(feet.x) <= SIZE.x * 0.5 and absf(feet.z) <= SIZE.z * 0.5
	if over and absf(feet.y) <= 0.35 and player.is_on_floor():
		if _left_deck:
			_boarding += delta
			if _boarding + 0.000001 >= pause_time:
				_depart(travel_time)
		return

	_boarding = 0.0
	# A jump in place is still part of the same visit.
	if over and feet.y >= -0.35:
		return
	_left_deck = true
	var other := point_b if state == State.WAIT else point_a
	if feet.length() > DOCK_RADIUS and player.global_position.distance_to(other) < feet.length():
		_depart(RETURN_TIME)


func _depart(duration: float) -> void:
	_toward_b = state == State.WAIT
	_carrying = duration == travel_time
	state = State.RIDE
	_duration = duration
	_clock = 0.0
	_boarding = 0.0


## Elapsed time within the current crossing, measured from its departure.
func progress(clock: float) -> float:
	var amount := smoothstep(0.0, 1.0, clock / _duration) if _duration > 0.0 else 0.0
	return amount if _toward_b else 1.0 - amount


func docked() -> bool:
	return state == State.DOCKED


func _process(delta: float) -> void:
	if not Game.world_playing() or Game.in_hub or not running:
		return
	if state == State.WAIT and not Motion.reduced():
		_pulse = fposmod(_pulse + delta * 3.0, TAU)
		_marks.scale.y = 1.0 + 0.35 * sin(_pulse)
	else:
		_marks.scale.y = 1.0


func _build_visual() -> Node3D:
	var pieces: Array[Array] = []
	var marks: Array[Array] = []
	for i in 7:
		var plank := Parts.box(Vector3(0.54, 0.2, 4.0))
		pieces.append([plank, &"wood", Parts.at(Vector3((i - 3) * 0.57, -0.1, 0))])
	for side: float in [-1.0, 1.0]:
		pieces.append([Parts.box(Vector3(0.36, 0.3, 4.0)), &"wood_dark", Parts.at(Vector3(side * 1.8, -0.34, 0))])
		for z: float in [-1.6, 1.6]:
			marks.append([Parts.box(Vector3(0.36, 0.06, 0.25)), &"gold", Parts.at(Vector3(side * 1.77, 0, z))])
	_marks = MeshInstance3D.new()
	_marks.mesh = Parts.merge(marks)
	add_child(_marks)
	var look := MeshInstance3D.new()
	look.name = "Deck"
	look.mesh = Parts.merge(pieces)
	return look
