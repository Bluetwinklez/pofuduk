extends Camera3D
## The free camera of the photo mode. It circles round the player's animal while the world stands
## still: never far away, never through a wall and never below the ground the animal stands on.

const NEAR_MOST := 1.5
const FAR_MOST := 7.0
const PITCH_UP := deg_to_rad(28.0)  ## from below
const PITCH_DOWN := deg_to_rad(-72.0)
const HEIGHT := 0.62  ## the point it looks at, above the feet
const LOWEST := -0.35
const HIGHEST := 1.3
const FLOOR_ROOM := 0.16  ## stays this far above the feet of the animal
const PROBE := 0.2
const START := 3.1
## With nothing solid around, things this near are left out: a coin or a flower before the lens.
const NEAR_FREE := 0.7
const NEAR_TIGHT := 0.06

var yaw := 0.0
var pitch := deg_to_rad(-9.0)
var distance := START
var lift := 0.0

var _player: CollisionObject3D
var _probe := SphereShape3D.new()
var _around := SphereShape3D.new()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 46.0
	_probe.radius = PROBE
	_around.radius = NEAR_FREE + 0.1


## A high and narrow screen needs a wider view.
func fit(upright: bool) -> void:
	fov = 66.0 if upright else 46.0


## Before the face of the animal, on the side where there is the most room.
func begin(player: Node3D, view: Camera3D) -> void:
	_player = player as CollisionObject3D
	if view:
		far = view.far
		cull_mask = view.cull_mask
		environment = view.environment
		attributes = view.attributes
	pitch = deg_to_rad(-9.0)
	distance = START
	lift = 0.0
	var front := player.global_basis.get_euler().y + PI
	var best := -1.0
	var best_yaw := front
	for side: float in [0.35, -0.35, 0.9, -0.9, 1.6, -1.6, 2.5, -2.5]:
		yaw = front + side
		var room := _place().distance_to(_pivot())
		if room > best + 0.3:
			best = room
			best_yaw = yaw
	yaw = best_yaw
	update()


func turn(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y, PITCH_DOWN, PITCH_UP)
	update()


func zoom(share: float) -> void:
	distance = clampf(distance * share, NEAR_MOST, FAR_MOST)
	update()


func raise(by: float) -> void:
	lift = clampf(lift + by, LOWEST, HIGHEST)
	update()


func update() -> void:
	var to := _pivot()
	var from := _place()
	if from.distance_squared_to(to) < 0.0001:
		return
	global_transform = Transform3D(Basis.IDENTITY, from).looking_at(to)
	var query := _query(_around, from)
	near = NEAR_FREE if _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() else NEAR_TIGHT


## The point it looks at; a low ceiling keeps it down.
func _pivot() -> Vector3:
	var feet := _player.global_position
	var middle := feet + Vector3.UP * 0.5
	return middle.lerp(feet + Vector3.UP * (HEIGHT + lift), _free(middle, feet + Vector3.UP * (HEIGHT + lift)))


func _place() -> Vector3:
	var pivot := _pivot()
	var back := Basis.from_euler(Vector3(pitch, yaw, 0.0)).z
	var goal := pivot + back * distance
	var lowest := _player.global_position.y + FLOOR_ROOM
	if goal.y < lowest:
		# Slides along the ground instead of going into it.
		goal.y = lowest
	return pivot.lerp(goal, _free(pivot, goal))


## Share of the way that is free of walls.
func _free(from: Vector3, to: Vector3) -> float:
	if from.is_equal_approx(to):
		return 1.0
	var query := _query(_probe, from)
	query.motion = to - from
	var result := _player.get_world_3d().direct_space_state.cast_motion(query)
	return result[0] if result.size() > 0 else 1.0


func _query(shape: Shape3D, at: Vector3) -> PhysicsShapeQueryParameters3D:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = Game.WORLD
	query.exclude = [_player.get_rid()]
	return query
