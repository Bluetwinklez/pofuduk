extends Node3D
## Pictures of a lantern field (lantern_field.gd): one MultiMesh for each kind of thing. Amber and
## moonlight platforms differ in colour, outline and pattern; those that are away stay as a faint
## frame with the same outline.

const Parts := preload("res://scripts/level_parts.gd")
const DesertParts := preload("res://scripts/levels/parts_desert.gd")
const LanternParts := preload("res://scripts/levels/parts_lantern.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Calm := preload("res://scripts/motion.gd")
const AMBER := &"amber"
const GLOW_LIT := Color(1.0, 0.74, 0.30)
const GLOW_OUT := Color(0.58, 0.98, 0.90)
const PAPER := Color(1.0, 0.90, 0.48)
const GRID := Color(0.97, 0.58, 0.12)
const AMBER_SIDE := Color(0.78, 0.38, 0.10)
const DISC := Color(0.62, 1.0, 0.90)
const DISC_RING := Color(0.08, 0.62, 0.66)
const DISC_SIDE := Color(0.06, 0.42, 0.56)
const CRESCENT := Color(0.96, 0.99, 1.0)
## Middle of the light above the foot of a post, and the size of its glow.
const LIGHT_HEIGHT := 1.66
const HALO_SIZE := 2.6
const FLOAT_SCALE := 1.7
const GHOST := 0.80

static var _shared := {}

var _platforms: Array[Array] = []
var _lanterns: Array[Array] = []
var _slot := PackedInt32Array()  ## number of a platform within its own kind
var _solid := {}
var _ghost := {}
var _posts: MultiMesh
var _post_slots := PackedInt32Array()
var _post_places: Array[Transform3D] = []  ## by slot; a headless multimesh cannot be read back
var _lights: MultiMeshInstance3D
var _halos: MultiMeshInstance3D
var _swing: Tween


func build(platforms: Array[Array], lanterns: Array[Array], lit: bool) -> void:
	_platforms = platforms
	_lanterns = lanterns
	var counts := {}
	for entry in platforms:
		_slot.append(counts.get(entry[1], 0))
		counts[entry[1]] = _slot[-1] + 1
	for kind: StringName in counts:
		_solid[kind] = _multi("Solid_%s" % kind, solid_mesh(kind), counts[kind], true)
		_ghost[kind] = _multi("Ghost_%s" % kind, ghost_mesh(kind), counts[kind], false)
	for i in platforms.size():
		show_platform(i, 1.0 if (platforms[i][1] == AMBER) == lit else 0.0)
	var posts: Array[Transform3D] = []
	for i in lanterns.size():
		_post_slots.append(-1 if lanterns[i][1] else posts.size())
		if not lanterns[i][1]:
			posts.append(Parts.at(lanterns[i][0]))
	_posts = _multi("Posts", post_mesh(), posts.size(), true).multimesh
	_posts.visible_instance_count = posts.size()
	for i in posts.size():
		_place(_posts, i, posts[i])
	_post_places = posts
	_lights = _multi("Lights", light_mesh(true), lanterns.size(), false)
	_halos = _multi("Halos", halo_mesh(true), lanterns.size(), false)
	for i in lanterns.size():
		_place_light(i, 0.0)
	set_lit(lit)


func remove_post(index: int) -> void:
	var slot: int = _post_slots[index]
	if slot < 0:
		return
	var last := _posts.visible_instance_count - 1
	if slot != last:
		_post_places[slot] = _post_places[last]
		_place(_posts, slot, _post_places[slot])
		_post_slots[_post_slots.find(last)] = slot
	_post_slots[index] = -1
	_posts.visible_instance_count = last


func _multi(node_name: String, mesh: Mesh, count: int, shadow: bool) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	if DisplayServer.get_name() == "headless":
		var places: Array[Transform3D] = []
		places.resize(count)
		multi.set_meta(&"places", places)
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Keep the current instance poses for headless geometry checks, including swaps and swings.
static func _place(batch: MultiMesh, index: int, pose: Transform3D) -> void:
	batch.set_instance_transform(index, pose)
	if batch.has_meta(&"places"):
		var places: Array = batch.get_meta(&"places")
		places[index] = pose


## 0 = only the outline, up to 1 = fully there (it pops up a little on the way).
func show_platform(index: int, amount: float) -> void:
	var kind: StringName = _platforms[index][1]
	var top: Vector3 = _platforms[index][0]
	var size := 0.0
	if amount > 0.0:
		size = lerpf(0.86, 1.0, amount) + 0.10 * sin(PI * amount)
	_place(_solid[kind].multimesh, _slot[index], Parts.at(top, Vector3(size, 1.0 if size > 0.0 else 0.0, size)))
	var ghost := 0.0 if amount > 0.0 else 1.0
	_place(_ghost[kind].multimesh, _slot[index], Parts.at(top, Vector3.ONE * ghost))


func set_lit(lit: bool) -> void:
	_lights.multimesh.mesh = light_mesh(lit)
	_halos.multimesh.mesh = halo_mesh(lit)
	# Nothing of the other set is left: do not draw an empty batch.
	for kind: StringName in _solid:
		_solid[kind].visible = (kind == AMBER) == lit


## The lantern that was hit swings on its hook.
func swing(index: int) -> void:
	if Calm.reduced():
		return
	if _swing:
		_swing.kill()
		for i in _lanterns.size():
			_place_light(i, 0.0)
	_swing = create_tween()
	_swing.tween_method(func(t: float) -> void: _place_light(index, 0.5 * sin(t * 14.0) * (1.0 - t)), 0.0, 1.0, 0.9)


func _place_light(index: int, tilt: float) -> void:
	var floating: bool = _lanterns[index][1]
	var middle: Vector3 = _lanterns[index][0] + (Vector3.ZERO if floating else Vector3.UP * LIGHT_HEIGHT)
	if not floating and _authored_post():
		middle.x += 0.51
	var size := FLOAT_SCALE if floating else 1.0
	var hook := Vector3.UP * 0.5 * size
	var turn := Basis(Vector3.BACK, tilt)
	_place(_lights.multimesh, index, Transform3D(turn.scaled(Vector3.ONE * size), middle + hook - turn * hook))
	_place(_halos.multimesh, index, Parts.at(middle, Vector3.ONE * size))


# --- Meshes, the top of a platform at y = 0 -----------------------------------------------------

static func _keep(key: String, build_it: Callable) -> Mesh:
	if not _shared.has(key):
		_shared[key] = build_it.call()
	return _shared[key]


static func solid_mesh(kind: StringName) -> Mesh:
	if LanternParts.LANTERN_NEW["switch_pads"]:
		return _keep("tray_%s" % kind, _amber_tray if kind == AMBER else _moon_tray)
	return _keep("solid_%s" % kind, _amber_mesh if kind == AMBER else _moon_mesh)


static func ghost_mesh(kind: StringName) -> Mesh:
	if LanternParts.LANTERN_NEW["switch_pads"]:
		return _keep("trace_%s" % kind, _amber_trace if kind == AMBER else _moon_trace)
	return _keep("ghost_%s" % kind, _amber_ghost if kind == AMBER else _moon_ghost)


static func _glowing(pieces: Array[Array], alpha := 1.0) -> ArrayMesh:
	var mesh := Parts.merge(pieces)
	var paint := DesertParts.unshaded(Color(1, 1, 1, alpha), true)
	if alpha < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, paint)
	return mesh


static func _bar(size: Vector3, color: Color, pos: Vector3, yaw := 0.0) -> Array:
	return [DesertParts.painted(Parts.box(size), color), &"", Parts.at(pos, Vector3.ONE, Vector3(0, yaw, 0))]


static func _amber_tray() -> ArrayMesh:
	var corners := PackedVector2Array([
		Vector2(-1.42, -1.5), Vector2(1.42, -1.5), Vector2(1.5, -1.42), Vector2(1.5, 1.42),
		Vector2(1.42, 1.5), Vector2(-1.42, 1.5), Vector2(-1.5, 1.42), Vector2(-1.5, -1.42),
	])
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var count := corners.size()
	var heights := PackedFloat32Array([-0.40, -0.11, 0.0])
	var widths := PackedFloat32Array([0.95, 1.0, 0.975])
	var tones: Array[Color] = [AMBER_SIDE, GRID, Color("ffbd5c")]
	for row in heights.size():
		for spot in corners:
			points.append(Vector3(spot.x * widths[row], heights[row], spot.y * widths[row]))
			colors.append(tones[row])
	for i in count:
		var next := (i + 1) % count
		for row in 2:
			var a := row * count + i
			var b := row * count + next
			order.append_array(PackedInt32Array([a, b, b + count, a, b + count, a + count]))
	for i in range(1, count - 1):
		var crown := count * 2
		order.append_array(PackedInt32Array([0, i + 1, i, crown, crown + i, crown + i + 1]))
	var tray := Kit.Facets.new()
	tray.patch(points, colors, order)
	return _glowing([
		[tray.mesh(), &"", Transform3D.IDENTITY],
		_ring(0.84, 0.68, 0.006, Color("ffe094"), 0.0, 12),
	] as Array[Array])


static func _amber_trace() -> ArrayMesh:
	var pieces: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		pieces.append(_bar(Vector3(3.0, 0.05, 0.12), GLOW_LIT, Vector3(0, -0.055, side * 1.44)))
		pieces.append(_bar(Vector3(0.12, 0.05, 2.76), GLOW_LIT, Vector3(side * 1.44, -0.055, 0)))
	return _glowing(pieces, 0.38)


static func _moon_tray() -> ArrayMesh:
	return _glowing([
		_disc(1.70, 1.54, 0.14, DISC_RING, -0.07),
		_disc(1.54, 1.34, 0.26, DISC_SIDE, -0.27, 18, true, false, true),
		_ring(1.70, 1.51, 0.0, DISC_RING),
		_disc(1.535, 1.535, 0.028, DISC, -0.013, 18, true, true, false),
		_ring(0.91, 0.73, 0.009, CRESCENT, 0.17, 14),
	] as Array[Array])


static func _moon_trace() -> ArrayMesh:
	return _glowing([
		_ring(1.70, 1.55, -0.04, GLOW_OUT),
		_ring(0.91, 0.68, -0.04, GLOW_OUT, 0.22, 14),
	] as Array[Array], 0.42)


static func _amber_mesh() -> ArrayMesh:
	var pieces: Array[Array] = [
		_bar(Vector3(2.96, 0.34, 2.96), AMBER_SIDE, Vector3.DOWN * 0.23),
		_bar(Vector3(2.8, 0.06, 2.8), PAPER, Vector3.DOWN * 0.035),
		# The feet stand out below, so the slab reads as a tray from the side.
		_bar(Vector3(2.2, 0.16, 2.2), GRID, Vector3.DOWN * 0.45),
	]
	for side: float in [-1.0, 1.0]:
		pieces.append(_bar(Vector3(3.0, 0.16, 0.24), GRID, Vector3(0, -0.075, side * 1.38)))
		pieces.append(_bar(Vector3(0.24, 0.16, 2.52), GRID, Vector3(side * 1.38, -0.075, 0)))
		pieces.append(_bar(Vector3(2.6, 0.05, 0.10), GRID, Vector3(0, -0.018, side * 0.42)))
		pieces.append(_bar(Vector3(0.10, 0.05, 2.6), GRID, Vector3(side * 0.42, -0.018, 0)))
	return _glowing(pieces)


static func _amber_ghost() -> ArrayMesh:
	var pieces: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		pieces.append(_bar(Vector3(3.0, 0.07, 0.16), GLOW_LIT, Vector3(0, -0.05, side * 1.45)))
		pieces.append(_bar(Vector3(0.16, 0.07, 2.8), GLOW_LIT, Vector3(side * 1.45, -0.05, 0)))
		pieces.append(_bar(Vector3(0.08, 0.04, 2.8), GLOW_LIT, Vector3(side * 0.42, -0.05, 0)))
		pieces.append(_bar(Vector3(2.8, 0.04, 0.08), GLOW_LIT, Vector3(0, -0.05, side * 0.42)))
	return _glowing(pieces, GHOST)


## Flat ring or, with `bite`, a crescent: the hole is moved sideways and touches the edge.
static func _ring(outer: float, inner: float, height: float, color: Color, bite := 0.0, sides := 18) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in sides:
		var angle := TAU * i / sides
		var dir := Vector3(cos(angle), 0, sin(angle))
		verts.append(dir * outer + Vector3.UP * height)
		verts.append(dir * inner + Vector3(bite, height, 0))
		for k in 2:
			normals.append(Vector3.UP)
			colors.append(color)
	for i in sides:
		var a := i * 2
		var b := (i + 1) % sides * 2
		indices.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))
	return [DesertParts._colored_mesh(verts, normals, colors, indices), &"", Transform3D.IDENTITY]


## Without a lid where something else covers it.
static func _disc(top: float, bottom: float, high: float, color: Color, y: float, sides := 18, lids := false, top_lid := true, bottom_lid := true) -> Array:
	var shape := Parts.cylinder(top, bottom, high, sides)
	shape.cap_top = lids and top_lid
	shape.cap_bottom = lids and bottom_lid
	return [DesertParts.painted(shape, color), &"", Parts.at(Vector3.UP * y)]


static func _moon_mesh() -> ArrayMesh:
	return _glowing([
		_disc(1.7, 1.62, 0.16, DISC_RING, -0.08),
		_disc(1.62, 0.9, 0.36, DISC_SIDE, -0.34),
		_disc(0.0, 0.92, 0.02, DISC_SIDE, -0.52),
		_ring(1.7, 1.44, 0.0, DISC_RING),
		_ring(1.46, 0.0, 0.006, DISC),
		_ring(1.0, 0.82, 0.024, CRESCENT, 0.17),
		_ring(1.62, 1.54, 0.012, CRESCENT),
	] as Array[Array])


static func _moon_ghost() -> ArrayMesh:
	return _glowing([
		_ring(1.7, 1.48, -0.04, GLOW_OUT.lightened(0.35)),
		_ring(1.0, 0.76, -0.04, GLOW_OUT.lightened(0.35), 0.23),
	] as Array[Array], GHOST)


static func post_mesh() -> Mesh:
	return _keep("post", func() -> Mesh:
		var authored: ArrayMesh = _authored_post()
		if authored:
			return authored
		var old := Parts.model("lantern_post")
		if old:
			return old
		return Parts.merge([[Parts.box(Vector3(0.24, 2.4, 0.24)), &"wood_dark", Parts.at(Vector3(0, 1.2, 0))]]))


static func _authored_post() -> ArrayMesh:
	return Parts.model("lantern_post_v2") if LanternParts.LANTERN_NEW["switch_posts"] else null


static func light_mesh(lit: bool) -> Mesh:
	return _keep("light_%s" % lit, func() -> Mesh:
		var authored: ArrayMesh = Parts.model("lantern_switch_paper") if LanternParts.LANTERN_NEW["switch_paper"] else null
		if authored:
			var arrays: Array = authored.surface_get_arrays(0)
			if not lit:
				var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				for i in colors.size():
					var tone := smoothstep(0.40, 0.96, colors[i].r * 0.34 + colors[i].g * 0.66)
					colors[i] = Color("273650").lerp(Color("78c5e4"), tone)
				arrays[Mesh.ARRAY_COLOR] = colors
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, DesertParts.unshaded(Color.WHITE, true))
			return mesh
		var body := PAPER if lit else Color(0.26, 0.66, 0.78)
		var band := GRID if lit else Color(0.10, 0.34, 0.56)
		var pieces: Array[Array] = [
			_disc(0.24, 0.40, 0.22, body, 0.24, 10), _disc(0.40, 0.40, 0.26, body.lightened(0.25), 0.0, 10), _disc(0.40, 0.24, 0.22, body, -0.24, 10),
			_disc(0.26, 0.26, 0.10, band, 0.39, 10, true), _disc(0.26, 0.26, 0.10, band, -0.39, 10, true), _disc(0.42, 0.42, 0.05, band, 0.13, 10), _disc(0.42, 0.42, 0.05, band, -0.13, 10),
		]
		return _glowing(pieces))


## Soft round glow that turns to the camera.
static func halo_mesh(lit: bool) -> Mesh:
	return _keep("halo_%s" % lit, func() -> Mesh:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * HALO_SIZE
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.0)])
		fade.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
		var soft := GradientTexture2D.new()
		soft.gradient = fade
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		soft.width = 64
		soft.height = 64
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.billboard_keep_scale = true
		paint.disable_receive_shadows = true
		paint.albedo_texture = soft
		var strength := 0.55 if lit else 0.35
		if LanternParts.LANTERN_NEW["switch_paper"]:
			strength = 0.42 if lit else 0.25
		paint.albedo_color = (GLOW_LIT if lit else GLOW_OUT) * Color(1, 1, 1, strength)
		quad.material = paint
		return quad)
