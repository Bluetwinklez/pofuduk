extends RefCounted
## Short effects: dust, sparkles, splinters, stars, confetti, and the hit-stop.
## Every effect is a static call: Fx.coin(self, position). The emitters are made once per scene,
## kept in one node and used again in turn, so playing an effect creates nothing.
## All of them use CPUParticles3D and two shared unshaded materials (one for the soft rings).

const Motion := preload("res://scripts/motion.gd")
const POOL_NAME := "FxPool"
const FREEZE := 0.05  ## time scale during a hit-stop; never 0, because physics divides by the step
const STOP_GAP_TICKS := 18  ## rolling through a row of enemies stops only once in this time
const GOLD := Color(1.0, 0.80, 0.22)
const CREAM := Color(1.0, 0.96, 0.86)

## How many emitters of each kind may run at the same time.
const COPIES := {
	&"dust": 3, &"ring": 3, &"step": 4, &"sparkle": 3, &"plus": 3, &"splinter": 2, &"poof": 2,
	&"stars": 3, &"fountain": 2, &"confetti": 2, &"splash": 2,
}

static var _root: Node3D
static var _emitters := {}  ## kind -> Array of CPUParticles3D
static var _next := {}
static var _low := false
static var _share := 1.0  ## share of the particles, as the pool was made
static var _steps := 0

static var _meshes := {}
static var _curves := {}
static var _solid: StandardMaterial3D
static var _soft: StandardMaterial3D

static var _frozen := false
static var _base_scale := 1.0
static var _stop_after := 0
static var water_y := -INF  ## Sea level for splashes; -INF outside levels with open water.
## Moves a splash point up or down to the sea surface there, which need not be at water_y.
static var surface := Callable()


## Highest water surface at (pos.x, pos.z) among nodes in group "pools" (meta "pool" = [Rect2, y]),
## or water_y when no pool covers pos.
static func water_at(from: Node, pos: Vector3) -> float:
	var best: float = water_y
	if from == null or not from.is_inside_tree():
		return best
	var flat := Vector2(pos.x, pos.z)
	for node: Node in from.get_tree().get_nodes_in_group(&"pools"):
		var pool: Variant = node.get_meta(&"pool", null)
		if pool is Array and pool.size() >= 2 and pool[0] is Rect2 and (pool[1] is float or pool[1] is int):
			if (pool[0] as Rect2).has_point(flat):
				best = maxf(best, float(pool[1]))
	return best


# --- Effects. `from` is any node in the tree, `pos` a point in the world. ---

## A flat ring of dust at the feet. `power`: about 0.5 for a jump, 1 for a landing, 2 for a pound.
static func dust(from: Node, pos: Vector3, power: float) -> void:
	var emitter := _take(from, &"dust")
	if emitter:
		emitter.initial_velocity_min = 1.4 + 1.5 * power
		emitter.initial_velocity_max = 2.0 + 2.3 * power
		emitter.scale_amount_min = 0.6 + 0.3 * power
		emitter.scale_amount_max = 1.1 + 0.55 * power
		_play(emitter, Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.08))


## A light ring that spreads over the ground.
static func ring(from: Node, pos: Vector3, radius := 1.4, color := Color(1, 1, 1, 0.7)) -> void:
	var emitter := _take(from, &"ring")
	if emitter:
		emitter.scale_amount_min = radius
		emitter.scale_amount_max = radius
		emitter.color = color
		_play(emitter, Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.06))


## A pinch of dust behind one foot.
static func step(from: Node, pos: Vector3) -> void:
	_steps += 1
	if _low and _steps % 2 == 0:
		return
	var emitter := _take(from, &"step")
	if emitter:
		_play(emitter, Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.06))


static func coin(from: Node, pos: Vector3) -> void:
	var emitter := _take(from, &"sparkle")
	if emitter:
		_play(emitter, _facing(from, pos))
	emitter = _take(from, &"plus")
	if emitter:
		_play(emitter, _facing(from, pos + Vector3.UP * 0.55))


static func crate(from: Node, pos: Vector3) -> void:
	var emitter := _take(from, &"splinter")
	if emitter:
		_play(emitter, Transform3D(Basis.IDENTITY, pos))
	dust(from, pos + Vector3.DOWN * 0.45, 0.9)


## An enemy goes up in a cloud with stars around it.
static func defeat(from: Node, pos: Vector3) -> void:
	var emitter := _take(from, &"poof")
	if emitter:
		_play(emitter, Transform3D(Basis.IDENTITY, pos))
	stars(from, pos + Vector3.UP * 0.2, GOLD)


## Stars that fly apart in the plane of the screen.
static func stars(from: Node, pos: Vector3, color := GOLD) -> void:
	var emitter := _take(from, &"stars")
	if emitter:
		emitter.color = color
		_play(emitter, _facing(from, pos))


static func hurt(from: Node, pos: Vector3) -> void:
	stars(from, pos, Color(1.0, 0.42, 0.36))


static func bounce(from: Node, pos: Vector3) -> void:
	ring(from, pos, 1.5)
	dust(from, pos, 0.8)


static func splash(from: Node, pos: Vector3) -> void:
	if surface.is_valid() and is_equal_approx(pos.y, water_y):
		pos = surface.call(pos)
	var emitter := _take(from, &"splash")
	if emitter:
		emitter.scale_amount_min = 1.2
		emitter.scale_amount_max = 1.9
		_play(emitter, Transform3D(Basis.IDENTITY, pos))
	ring(from, pos, 1.2, Color(1, 1, 1, 0.6))


static func checkpoint(from: Node, pos: Vector3) -> void:
	var emitter := _take(from, &"fountain")
	if emitter:
		_play(emitter, _facing(from, pos))


static func rescue(from: Node, pos: Vector3) -> void:
	stars(from, pos, CREAM)
	ring(from, pos + Vector3.DOWN * 0.7, 2.2, Color(1.0, 0.92, 0.6, 0.75))


static func treasure(from: Node, pos: Vector3) -> void:
	checkpoint(from, pos)
	stars(from, pos, CREAM)
	ring(from, pos + Vector3.DOWN * 0.85, 2.4, Color(1.0, 0.85, 0.4, 0.8))


static func goal(from: Node, pos: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var emitter := _take(from, &"confetti")
		if emitter:
			_play(emitter, Transform3D(Basis.IDENTITY, pos + Vector3(side * 0.7, 0.3, 0)))
	stars(from, pos, GOLD)
	ring(from, pos + Vector3.DOWN * 1.2, 3.4, Color(1.0, 0.9, 0.55, 0.8))


## Makes every emitter and shows one of each very small inside the player, so that shaders are
## compiled while the title is on the screen and the first effect does not stutter.
static func warm_up(from: Node3D) -> void:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return
	for kind: StringName in COPIES:
		var emitter := _take(from, kind)
		if emitter == null:
			return
		if kind in [&"dust", &"ring", &"splinter", &"plus", &"splash"]:
			emitter.scale_amount_min = 0.02
			emitter.scale_amount_max = 0.02
			_play(emitter, Transform3D(Basis.IDENTITY, from.global_position + Vector3.UP * 0.5))
	# These keep their size between uses.
	for kind: StringName in [&"splinter", &"plus", &"splash"]:
		var emitter: CPUParticles3D = _emitters[kind][0]
		emitter.finished.connect(func() -> void:
			emitter.scale_amount_min = 0.6 if kind == &"splinter" else 1.0
			emitter.scale_amount_max = 1.0, CONNECT_ONE_SHOT)


## Dust that follows the player while rolling, sliding or diving. The caller owns the node.
static func trail() -> CPUParticles3D:
	var emitter := _emitter(8, 0.4)
	emitter.one_shot = false
	emitter.explosiveness = 0.0
	emitter.mesh = _ball()
	emitter.color = CREAM
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = 0.2
	emitter.direction = Vector3.UP
	emitter.spread = 85.0
	emitter.initial_velocity_min = 0.6
	emitter.initial_velocity_max = 1.4
	emitter.gravity = Vector3(0, 0.6, 0)
	emitter.scale_amount_min = 0.5
	emitter.scale_amount_max = 0.95
	emitter.scale_amount_curve = _curve(&"shrink")
	return emitter


# --- Hit-stop ---

## Almost stops the game for a moment. The end is counted by a timer of the scene tree in real
## frames, so it also comes when the game is paused or the scene is changed in between.
static func hit_stop(from: Node, seconds: float) -> void:
	if _frozen or not Motion.freeze() or not Game.is_playing() or not from.is_inside_tree():
		return
	if Engine.get_physics_frames() < _stop_after:
		return
	_frozen = true
	_base_scale = Engine.time_scale
	Engine.time_scale = _base_scale * FREEZE
	_stop_after = Engine.get_physics_frames() + STOP_GAP_TICKS
	from.get_tree().create_timer(minf(seconds, 0.1), true, false, true).timeout.connect(_end_stop)


static func _end_stop() -> void:
	_frozen = false
	# Somebody else may have set the time scale in the meantime: then it is theirs.
	if is_equal_approx(Engine.time_scale, _base_scale * FREEZE):
		Engine.time_scale = _base_scale


# --- Spring ---

## One exact step of a damped spring: x is the place, y the speed. It cannot blow up, whatever
## the frame time. hz: swings per second. damp: 0.3 wobbly, 0.5 lively, 1 no overshoot.
static func spring(state: Vector2, goal: float, hz: float, damp: float, delta: float) -> Vector2:
	var w := TAU * hz
	var z := minf(damp, 0.9995)
	var wd := w * sqrt(1.0 - z * z)
	var off := state.x - goal
	var fade := exp(-z * w * delta)
	var c := cos(wd * delta)
	var s := sin(wd * delta)
	return Vector2(
		goal + fade * (off * (c + z * w / wd * s) + state.y / wd * s),
		fade * (state.y * (c - z * w / wd * s) - off * w * w / wd * s))


# --- Pool ---

static func _take(from: Node, kind: StringName) -> CPUParticles3D:
	if not from.is_inside_tree():
		return null
	var low := int(Game.setting("quality")) == 0
	if not is_instance_valid(_root) or not _root.is_inside_tree() or low != _low \
			or Motion.particle_share() != _share:
		var scene := from.get_tree().current_scene
		if scene == null or scene.is_queued_for_deletion():
			return null
		if is_instance_valid(_root):
			_root.queue_free()
		_low = low
		_share = Motion.particle_share()
		_emitters.clear()
		_next.clear()
		_root = Node3D.new()
		_root.name = POOL_NAME
		_root.top_level = true
		_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		scene.add_child(_root, true)
	if not _emitters.has(kind):
		var list: Array[CPUParticles3D] = []
		for i: int in COPIES[kind]:
			var made := _make(kind)
			made.amount = Motion.count(made.amount)
			made.visible = false
			made.finished.connect(made.hide)
			_root.add_child(made)
			list.append(made)
		_emitters[kind] = list
		_next[kind] = 0
	var index: int = _next[kind]
	_next[kind] = (index + 1) % int(COPIES[kind])
	return _emitters[kind][index]


static func _play(emitter: CPUParticles3D, xform: Transform3D) -> void:
	emitter.global_transform = xform
	emitter.show()
	emitter.restart()


## Local Y points to the camera, X to the right and Z down the screen: flat shapes lie in the
## XZ plane and are seen from the front.
static func _facing(from: Node, pos: Vector3) -> Transform3D:
	var camera := from.get_viewport().get_camera_3d()
	if camera == null:
		return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos)
	var view := camera.global_basis.orthonormalized()
	return Transform3D(Basis(view.x, view.z, -view.y), pos)


static func _emitter(amount: int, lifetime: float) -> CPUParticles3D:
	var out := CPUParticles3D.new()
	out.emitting = false
	out.one_shot = true
	out.explosiveness = 1.0
	out.amount = maxi(ceili(amount * 0.5), 1) if _low else amount
	out.lifetime = lifetime
	out.local_coords = false
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.gravity = Vector3.ZERO
	return out


static func _make(kind: StringName) -> CPUParticles3D:
	var out: CPUParticles3D
	match kind:
		&"dust":
			out = _emitter(14, 0.5)
			out.mesh = _ball()
			out.color = CREAM
			_around(out, 0.25)
			out.damping_min = 7.0
			out.damping_max = 9.0
			out.gravity = Vector3(0, 0.9, 0)
			out.scale_amount_curve = _curve(&"puff")
		&"ring":
			out = _emitter(1, 0.38)
			out.mesh = _ring_mesh()
			out.scale_amount_curve = _curve(&"grow")
			var fade := Gradient.new()
			fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
			out.color_ramp = fade
			out.initial_velocity_min = 0.0
			out.initial_velocity_max = 0.0
		&"step":
			out = _emitter(3, 0.34)
			out.mesh = _ball()
			out.color = CREAM
			out.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			out.emission_sphere_radius = 0.08
			out.direction = Vector3.UP
			out.spread = 70.0
			out.initial_velocity_min = 0.5
			out.initial_velocity_max = 1.1
			out.scale_amount_min = 0.35
			out.scale_amount_max = 0.7
			out.scale_amount_curve = _curve(&"puff")
		&"sparkle":
			out = _emitter(6, 0.4)
			out.mesh = _star()
			out.color = Color(1.0, 0.92, 0.5)
			_around(out, 0.15)
			_speed(out, 3.0, 4.6, 6.0)
			out.scale_amount_min = 0.6
			out.scale_amount_max = 1.05
			out.scale_amount_curve = _curve(&"hold")
		&"plus":
			out = _emitter(1, 0.55)
			out.mesh = _plus_one()
			out.direction = Vector3(0, 0, -1)
			out.spread = 0.0
			_speed(out, 2.6, 2.6, 4.5)
			out.scale_amount_curve = _curve(&"pop")
		&"splinter":
			out = _emitter(14, 0.65)
			out.mesh = _plank()
			out.color_initial_ramp = _colors([Color(0.80, 0.56, 0.32), Color(0.66, 0.43, 0.23), Color(0.90, 0.68, 0.42)])
			out.particle_flag_align_y = true
			out.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			out.emission_box_extents = Vector3.ONE * 0.35
			out.direction = Vector3.UP
			out.spread = 75.0
			_speed(out, 3.5, 7.5, 0.0)
			out.gravity = Vector3(0, -17, 0)
			out.scale_amount_min = 0.6
			out.scale_amount_max = 1.0
			out.scale_amount_curve = _curve(&"hold")
		&"poof":
			out = _emitter(12, 0.5)
			out.mesh = _ball()
			out.color = Color.WHITE
			out.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			out.emission_sphere_radius = 0.25
			out.direction = Vector3.UP
			out.spread = 180.0
			_speed(out, 1.8, 3.6, 7.0)
			out.gravity = Vector3(0, 1.5, 0)
			out.scale_amount_min = 1.2
			out.scale_amount_max = 2.2
			out.scale_amount_curve = _curve(&"puff")
		&"stars":
			out = _emitter(7, 0.55)
			out.mesh = _star()
			_around(out, 0.2)
			_speed(out, 5.0, 7.0, 9.0)
			out.gravity = Vector3(0, -3, 0)
			out.scale_amount_min = 0.8
			out.scale_amount_max = 1.4
			out.scale_amount_curve = _curve(&"hold")
		&"fountain":
			out = _emitter(16, 0.95)
			out.mesh = _star()
			out.color_initial_ramp = _colors([GOLD, CREAM, Color(1.0, 0.62, 0.25)])
			out.explosiveness = 0.8
			out.direction = Vector3(0, 0, -1)
			out.spread = 45.0
			out.flatness = 0.6
			_speed(out, 3.5, 6.5, 1.0)
			out.gravity = Vector3(0, -9, 0)
			out.scale_amount_min = 0.6
			out.scale_amount_max = 1.2
			out.scale_amount_curve = _curve(&"hold")
		&"confetti":
			out = _emitter(16, 2.2)
			out.mesh = _flake()
			out.color_initial_ramp = _colors([GOLD, Color(0.95, 0.36, 0.40), Color(0.25, 0.76, 0.72), Color(0.45, 0.55, 0.98), CREAM])
			out.particle_flag_rotate_y = true
			out.angle_min = 0.0
			out.angle_max = 360.0
			out.angular_velocity_min = -540.0
			out.angular_velocity_max = 540.0
			out.direction = Vector3.UP
			out.spread = 38.0
			_speed(out, 6.0, 11.0, 6.5)
			out.gravity = Vector3(0, -3.2, 0)
			out.scale_amount_min = 0.7
			out.scale_amount_max = 1.2
			out.scale_amount_curve = _curve(&"hold")
		&"splash":
			out = _emitter(14, 0.6)
			out.mesh = _ball()
			out.direction = Vector3.UP
			out.spread = 60.0
			_speed(out, 3.0, 5.0, 0.0)
			out.gravity = Vector3(0, -14, 0)
			out.color = Color(0.86, 0.95, 1.0)
			out.scale_amount_curve = _curve(&"puff")
	return out


## Sends the particles out evenly to all sides of the local XZ plane.
static func _around(out: CPUParticles3D, radius: float) -> void:
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	out.emission_ring_axis = Vector3.UP
	out.emission_ring_radius = radius
	out.emission_ring_inner_radius = radius * 0.5
	out.emission_ring_height = 0.0
	out.direction = Vector3.RIGHT
	out.spread = 180.0
	out.flatness = 1.0


static func _speed(out: CPUParticles3D, low: float, high: float, damping: float) -> void:
	out.initial_velocity_min = low
	out.initial_velocity_max = high
	out.damping_min = damping
	out.damping_max = damping


# --- Shared shapes, curves and materials ---

static func _curve(kind: StringName) -> Curve:
	if not _curves.has(kind):
		var points: Array[Vector2] = []
		match kind:
			&"shrink": points = [Vector2(0, 1), Vector2(1, 0)]
			&"puff": points = [Vector2(0, 0.35), Vector2(0.22, 1), Vector2(1, 0)]
			&"hold": points = [Vector2(0, 0.5), Vector2(0.12, 1), Vector2(0.6, 0.9), Vector2(1, 0)]
			&"pop": points = [Vector2(0, 0.2), Vector2(0.2, 1), Vector2(0.75, 0.9), Vector2(1, 0)]
			&"grow": points = [Vector2(0, 0.25), Vector2(0.4, 0.8), Vector2(1, 1)]
		var curve := Curve.new()
		for point in points:
			curve.add_point(point)
		_curves[kind] = curve
	return _curves[kind]


## A gradient of plain steps: each particle gets one of the colours.
static func _colors(list: Array[Color]) -> Gradient:
	var out := Gradient.new()
	out.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	for i in list.size():
		offsets.append(i / float(list.size()))
	out.offsets = offsets
	out.colors = PackedColorArray(list)
	return out


## Same features as the puff material of level_parts.gd, so both use one compiled shader.
static func _solid_material() -> StandardMaterial3D:
	if _solid == null:
		_solid = StandardMaterial3D.new()
		_solid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_solid.vertex_color_use_as_albedo = true
	return _solid


static func _soft_material() -> StandardMaterial3D:
	if _soft == null:
		_soft = StandardMaterial3D.new()
		_soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_soft.vertex_color_use_as_albedo = true
		_soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _soft


## A ball with light and shade painted on, so that a cloud has volume without any lighting.
static func _ball() -> Mesh:
	if not _meshes.has(&"ball"):
		var sphere := SphereMesh.new()
		sphere.radius = 0.13
		sphere.height = 0.26
		sphere.radial_segments = 8
		sphere.rings = 4
		var arrays := sphere.get_mesh_arrays()
		var colors := PackedColorArray()
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			colors.append(Color(0.74, 0.76, 0.84).lerp(Color.WHITE, smoothstep(-0.7, 0.5, normal.y)))
		_meshes[&"ball"] = _mesh(arrays[Mesh.ARRAY_VERTEX], colors, arrays[Mesh.ARRAY_INDEX])
	return _meshes[&"ball"]


## A plump five-pointed star in the XZ plane, seen from +Y, with one point up the screen (-Z).
static func _star() -> Mesh:
	if not _meshes.has(&"star"):
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		for i in 10:
			for side: float in [1.0, -1.0]:
				var a := _star_point(i)
				var b := _star_point(i + 1)
				points.append_array([Vector3(0, 0.07 * side, 0), a if side > 0.0 else b, b if side > 0.0 else a])
				# Every second face a little darker: the star reads as cut, not flat.
				var edge := Color(0.86, 0.80, 0.80) if i % 2 == 0 else Color.WHITE
				colors.append_array([Color.WHITE, edge, edge])
		_meshes[&"star"] = _mesh(points, colors)
	return _meshes[&"star"]


static func _star_point(i: int) -> Vector3:
	var reach := 0.17 if i % 2 == 0 else 0.085
	var angle := TAU * i / 10.0
	return Vector3(sin(angle) * reach, 0, -cos(angle) * reach)


## A flat ring of radius 1, seen from above.
static func _ring_mesh() -> Mesh:
	if not _meshes.has(&"ring"):
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		var clear := Color(1, 1, 1, 0)
		for i in 28:
			var a := Vector3(sin(TAU * i / 28.0), 0, -cos(TAU * i / 28.0))
			var b := Vector3(sin(TAU * (i + 1) / 28.0), 0, -cos(TAU * (i + 1) / 28.0))
			points.append_array([a * 0.74, a, b, a * 0.74, b, b * 0.74])
			colors.append_array([clear, Color.WHITE, Color.WHITE, clear, Color.WHITE, clear])
		var mesh := _mesh(points, colors)
		mesh.surface_set_material(0, _soft_material())
		_meshes[&"ring"] = mesh
	return _meshes[&"ring"]


## "+1" from flat bars in the XZ plane, seen from +Y, with a dark rim behind.
static func _plus_one() -> Mesh:
	if not _meshes.has(&"plus"):
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		# Middle and half size of each bar on the screen: x to the right, y down.
		var bars: Array[Rect2] = [
			Rect2(-0.16, 0.0, 0.11, 0.032), Rect2(-0.16, 0.0, 0.032, 0.11),
			Rect2(0.12, 0.0, 0.038, 0.17), Rect2(0.075, -0.115, 0.05, 0.034),
		]
		for layer in 2:
			var rim := 0.028 if layer == 0 else 0.0
			var color := Color(0.42, 0.24, 0.08) if layer == 0 else Color(1.0, 0.88, 0.32)
			for bar in bars:
				var half := bar.size + Vector2.ONE * rim
				var y := layer * 0.03
				var a := Vector3(bar.position.x - half.x, y, bar.position.y - half.y)
				var b := Vector3(bar.position.x + half.x, y, bar.position.y - half.y)
				var c := Vector3(bar.position.x + half.x, y, bar.position.y + half.y)
				var d := Vector3(bar.position.x - half.x, y, bar.position.y + half.y)
				points.append_array([a, b, c, a, c, d])
				for i in 6:
					colors.append(color)
		_meshes[&"plus"] = _mesh(points, colors)
	return _meshes[&"plus"]


static func _plank() -> Mesh:
	return _box(&"plank", Vector3(0.1, 0.36, 0.045))


static func _flake() -> Mesh:
	return _box(&"flake", Vector3(0.13, 0.17, 0.02))


static func _box(kind: StringName, size: Vector3) -> Mesh:
	if not _meshes.has(kind):
		var box := BoxMesh.new()
		box.size = size
		var arrays := box.get_mesh_arrays()
		var colors := PackedColorArray()
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			colors.append(Color.WHITE if absf(normal.z) > 0.5 else Color(0.8, 0.78, 0.8))
		_meshes[kind] = _mesh(arrays[Mesh.ARRAY_VERTEX], colors, arrays[Mesh.ARRAY_INDEX])
	return _meshes[kind]


static func _mesh(points: PackedVector3Array, colors: PackedColorArray, index := PackedInt32Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	if not index.is_empty():
		arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _solid_material())
	return mesh
