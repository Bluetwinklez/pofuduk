extends RefCounted
## When the lens may be inside something solid (the play camera is not pulled in any more): only
## while the opening is open and animal, feet and way ahead are visible through it, the animal no
## larger than 45 % of the picture; never under the ground seen from above or under water.
## Call `allows` once for every measured frame, with `inside` false where the lens is free.

const Cutout := preload("res://scripts/cutout.gd")
const Fx := preload("res://scripts/fx.gd")
const OPEN := 0.9
const EASING := 12  ## frames (0.2 s) the opening may still be under way
const RISING := 24  ## frames (0.4 s) the lens may take to rise out of a terrace
const LARGE := 0.45
const WIDE := 7.0  ## metres; a level slab or block at least this wide both ways is ground
## A block whose top is higher above the animal's feet than this is a wall or a tower (the rig's
## TERRACE_MOST): being inside it is judged like being inside a house.
const HIGHEST := 6.5

## Off where the test counts the pictures without a way ahead itself, in the open and in solids alike.
var judge_way := true
var why := ""  ## what was wrong the last time
var _closed := 0
var _buried := 0


func allows(rig: Node3D, p: CharacterBody3D, inside: bool) -> bool:
	why = ""
	var camera: Camera3D = rig.camera
	var eye := camera.global_position
	var water := Fx.water_y
	if Fx.surface.is_valid():
		water = (Fx.surface.call(eye) as Vector3).y
	if eye.y < water:
		why = "under water"
	_buried = _buried + 1 if _in_ground(p, eye) else 0
	if _buried > RISING:
		why = "inside the ground"
	if not inside:
		_closed = 0
		return why == ""
	var feet := p.global_position
	if eye.y < feet.y + 0.25:
		why = "under the animal's ground"
	_closed = _closed + 1 if Cutout._amount < OPEN else 0
	if _closed > EASING:
		why = "solid round the lens and no opening (%.2f)" % Cutout._amount
	elif _closed == 0:
		for pair: Array in [["head", feet + Vector3.UP * 1.0], ["chest", feet + Vector3.UP * 0.55], ["feet", feet + Vector3.UP * 0.02], ["way ahead", (rig.cam21_ahead as Vector3) + Vector3.UP * 0.05]]:
			if pair[0] == "way ahead" and not judge_way:
				continue
			if not _visible(camera, p, pair[1]):
				why = "%s not visible" % pair[0]
	var size := camera.get_viewport().get_visible_rect().size
	if not camera.is_position_behind(feet) and absf(camera.unproject_position(feet).y - camera.unproject_position(feet + Vector3.UP * 1.1).y) > size.y * LARGE:
		why = "animal over 45 %"
	return why == ""


func _in_ground(p: CharacterBody3D, eye: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = eye
	query.collision_mask = Game.WORLD
	for hit: Dictionary in p.get_world_3d().direct_space_state.intersect_point(query, 8):
		var body := hit.collider as CollisionObject3D
		var node := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if node == null or not (node.shape is ConvexPolygonShape3D or node.shape is BoxShape3D):
			continue
		var box: AABB = node.global_transform * (rig_bounds(node.shape))
		if minf(box.size.x, box.size.z) >= WIDE and box.end.y <= p.global_position.y + HIGHEST:
			return true
	return false


static func rig_bounds(shape: Shape3D) -> AABB:
	return preload("res://scripts/camera_rig.gd")._bounds(shape)


## Nothing that the lens looks through is left in the picture between it and `point`. What stands
## no nearer than the animal (the cut's depth) hides the ground for any camera and is not looked
## "through": the ways ahead in sight have their own share limits.
func _visible(camera: Camera3D, p: CharacterBody3D, point: Vector3) -> bool:
	if camera.is_position_behind(point) or not camera.get_viewport().get_visible_rect().has_point(camera.unproject_position(point)):
		return false
	var eye := camera.global_position
	var on := (eye - point).normalized() * 0.05
	var from := point
	for i in 8:
		var ray := PhysicsRayQueryParameters3D.create(from, eye, Game.WORLD, [p.get_rid()])
		var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return true
		if (hit.normal as Vector3).y > 0.7 and (hit.position as Vector3).y <= p.global_position.y + 0.01:
			return false
		var view := camera.get_camera_transform()
		if view.basis.z.dot(view.origin - (hit.position as Vector3)) >= Cutout.cam21_depth:
			return true
		if not Cutout.opens(camera, hit.position):
			return false
		from = (hit.position as Vector3) + on
		if from.distance_squared_to(eye) < 0.01:
			return true
	return true
