extends MultiMeshInstance3D
## Soft contact spots on the ground under enemies and bosses, all of one level in one draw call.
## The player and the coins have their own. On the lowest quality, where the sun casts no shadows,
## the spots are the only thing that ties a beetle to the ground; with sun shadows they stay faint.
##
## An enemy calls BlobShadows.follow(self, look, radius) once; the first one creates the node, as a
## child of the level. Only bodies near the camera are looked at. A body that stands on something
## (CharacterBody3D.is_on_floor) needs no ray, so a ray is only cast for those in the air and for
## bosses, which are moved without physics.

const SHADER := preload("res://shaders/blob_shadow.gdshader")
const NODE_NAME := "BlobShadows"
## Spots fade out up to this distance from the camera; farther bodies cost one distance check.
const DRAW_RANGE := 30.0
const FADE_RANGE := 7.0
## A body this high above the ground has no spot any more.
const REACH := 6.0
const LIFT := 0.04
## Strength of the middle of a spot on the ground, without and with sun shadows.
const STRENGTH := 0.5
const STRENGTH_WITH_SUN := 0.3
## The small hops of a walk do not change the spot.
const STEP := 0.12


class Caster:
	var body: Node3D
	var look: Node3D
	var radius := 0.6
	## Radius of the round bottom of the body: on a slope it touches the ground beside its middle.
	var sole := 0.0
	var full_scale := 1.0
	var near := false
	var over_ground := false
	## Height of the ground at this and at the last physics tick, for frames in between.
	var ground := 0.0
	var last_ground := 0.0
	var normal := Vector3.UP


## The spots of the last frame, as [transform, strength]. Used by the test.
var spots: Array[Array] = []
## Rays cast since the start. Used by the test.
var rays := 0

var _casters: Array[Caster] = []
var _strength := STRENGTH


## `look` is the visible part: the spot follows its scale and is gone when it is hidden. `sole` is
## the radius of a round collision shape that stands on the ground, 0 for a flat one.
static func follow(body: Node3D, look: Node3D, radius: float, sole := 0.0) -> void:
	# Later, because the level is still being built. By id: until then the body may be gone.
	_follow.call_deferred(body.get_instance_id(), look.get_instance_id(), radius, sole)


static func _follow(body_id: int, look_id: int, radius: float, sole: float) -> void:
	var body := instance_from_id(body_id) as Node3D
	var look := instance_from_id(look_id) as Node3D
	if body == null or look == null or not body.is_inside_tree() or body.is_queued_for_deletion():
		return
	var level := body.get_parent()
	var node := level.get_node_or_null(NODE_NAME)
	if node == null:
		node = (load("res://scripts/things/blob_shadows.gd") as Script).new()
		node.name = NODE_NAME
		level.add_child(node)
	var caster := Caster.new()
	caster.body = body
	caster.look = look
	caster.radius = radius
	caster.sole = sole
	caster.full_scale = maxf(look.scale.x, 0.01)
	node._casters.append(caster)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the bodies have moved.
	process_physics_priority = 50
	process_priority = 50
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	# Under the coins, hearts and effects.
	mat.render_priority = -1
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	visible = false
	Game.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _on_settings_changed() -> void:
	_strength = STRENGTH_WITH_SUN if int(Game.setting("quality")) > 0 and Game.setting("shadows") else STRENGTH


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	for i in range(_casters.size() - 1, -1, -1):
		var caster := _casters[i]
		if not is_instance_valid(caster.body) or not is_instance_valid(caster.look):
			_casters.remove_at(i)
			continue
		var was_near := caster.near
		caster.near = caster.body.global_position.distance_squared_to(eye) < DRAW_RANGE * DRAW_RANGE and caster.look.is_visible_in_tree()
		if caster.near:
			_find_ground(caster, was_near)


func _find_ground(caster: Caster, known: bool) -> void:
	var pos := caster.body.global_position
	var before := caster.ground
	var had_ground := known and caster.over_ground
	var walker := caster.body as CharacterBody3D
	if walker and walker.is_on_floor():
		caster.normal = walker.get_floor_normal()
		caster.ground = pos.y + caster.sole * (1.0 - 1.0 / maxf(caster.normal.y, 0.5))
		caster.over_ground = true
	else:
		var from := pos + Vector3.UP * 0.6
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (REACH + 0.6), Game.WORLD)
		if walker:
			query.exclude = [walker.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		rays += 1
		caster.over_ground = not hit.is_empty()
		if caster.over_ground:
			caster.ground = hit.position.y
			caster.normal = hit.normal
	caster.last_ground = before if had_ground else caster.ground


func _process(_delta: float) -> void:
	spots.clear()
	var camera := get_viewport().get_camera_3d()
	if camera:
		var eye := camera.global_position
		var share := Engine.get_physics_interpolation_fraction()
		for caster in _casters:
			if caster.near and caster.over_ground and is_instance_valid(caster.body) and is_instance_valid(caster.look) and caster.look.is_visible_in_tree():
				_add_spot(caster, eye, share)
	visible = not spots.is_empty()
	if not visible:
		return
	if multimesh.instance_count < spots.size():
		multimesh.instance_count = spots.size() + 3
	multimesh.visible_instance_count = spots.size()
	var bounds := AABB(spots[0][0].origin, Vector3.ZERO)
	for i in spots.size():
		var xform: Transform3D = spots[i][0]
		multimesh.set_instance_transform(i, xform)
		multimesh.set_instance_color(i, Color(1, 1, 1, spots[i][1]))
		bounds = bounds.expand(xform.origin)
	custom_aabb = bounds.grow(2.5)


func _add_spot(caster: Caster, eye: Vector3, share: float) -> void:
	var pos := caster.body.get_global_transform_interpolated().origin
	var ground := lerpf(caster.last_ground, caster.ground, share)
	var height := maxf(pos.y + caster.look.position.y - ground - STEP, 0.0) / REACH
	var fade := 1.0 - smoothstep(DRAW_RANGE - FADE_RANGE, DRAW_RANGE, pos.distance_to(eye))
	if height >= 1.0 or fade <= 0.0:
		return
	var size := caster.radius * lerpf(1.0, 0.45, height) * caster.look.scale.x / caster.full_scale
	var up := caster.normal
	var side := up.cross(Vector3.BACK).normalized()
	var turn := Basis(side, up, side.cross(up)).scaled_local(Vector3(size, 1.0, size))
	spots.append([Transform3D(turn, Vector3(pos.x, ground, pos.z) + up * LIFT), _strength * (1.0 - height) * fade])
