extends Node3D
## Barrier that opens when enough friends are free. The solid part is much wider than the gate so
## nobody can jump around it; as far as there is ground beside the posts it is drawn too: a low
## barrier in the look of the place and the curtain above it.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Motion := preload("res://scripts/motion.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const DOOR := Vector3(5.0, 3.6, 0.5)
const BLOCKER := Vector3(44, 26, 0.6)
const VEIL := Vector2(24, 7)
const VEIL_ALPHA := 0.55
## Wings: where the ground is looked for (metres beside the middle), and the barrier's measures.
const WING_FROM := 3.25
const WING_TO := 22.0
const WING_POST := 3.45  ## where the barrier begins, at the outer face of a post
const BARRIER_HIGH := 2.2
const BARRIER_THICK := 0.5
const BAY := 2.4  ## shortest length of one piece of the barrier
const BAYS_MOST := 14  ## over both wings, to stay under 400 triangles
const SINK_TIME := 0.5
## The part of the veil texture with no soft side edge: six of its rays, so it can be laid again.
const VEIL_FULL := Vector2(0.3125, 0.6875)
const VEIL_STRETCH := 9.0  ## metres that part covers

static var _veil_edge_texture: ImageTexture

var opened := false
## Metres from the middle to the end of the drawn wing, towards -x and +x.
var wings := Vector2.ZERO

var _blocker: StaticBody3D
var _posts: MeshInstance3D
var _posts_mesh: ArrayMesh
var _door: MeshInstance3D
var _barrier: MeshInstance3D
var _notice: CollisionShape3D
var _veil: MeshInstance3D
var _veil_material: StandardMaterial3D
var _shimmer: Tween
var _sign: Label3D
var _next_toast := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_blocker()
	_build_notice_zone()
	_build_visual()
	_build_sign()
	if Style.NEW_LOOK["gate"]:
		Game.settings_changed.connect(_refresh_veil_shimmer)
		_refresh_veil_shimmer()
	Game.friends_changed.connect(_on_friends_changed)
	_on_friends_changed(Game.friends_rescued, Game.friends_total)
	# The ground of the level answers rays only after it has been stepped once.
	for i in 2:
		await get_tree().physics_frame
	if not opened and is_inside_tree():
		_build_wings()


func _build_blocker() -> void:
	_blocker = StaticBody3D.new()
	_blocker.name = "Blocker"
	_blocker.collision_layer = Game.WORLD
	_blocker.collision_mask = 0
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BLOCKER
	node.shape = shape
	_blocker.add_child(node)
	add_child(_blocker)


func _build_notice_zone() -> void:
	var zone := Area3D.new()
	zone.name = "Notice"
	zone.collision_layer = Game.TRIGGER
	zone.collision_mask = Game.PLAYER
	zone.monitorable = false
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 4, 3)
	node.shape = shape
	node.position = Vector3(0, 2, 1.5)
	_notice = node
	zone.add_child(node)
	zone.body_entered.connect(_on_near)
	add_child(zone)


func _build_visual() -> void:
	var place := "hub" if Game.in_hub else Game.level_id()
	var row: Dictionary = Style.ROWS.get(place, Style.ROWS["meadow"])
	var post_tint: Color = row["gate_post"]
	var door_tint: Color = row["gate_door"]
	var post := _gate_model("gate_post", post_tint, 0.68)
	_posts = MeshInstance3D.new()
	var pieces: Array[Array] = []
	for x: float in [-1.0, 1.0]:
		if post:
			pieces.append([post, &"", Parts.at(Vector3(x * (DOOR.x * 0.5 + 0.5), 0, 0))])
			continue
		pieces.append([Parts.box(Vector3(1.0, 4.4, 1.0)), &"stone", Parts.at(Vector3(x * (DOOR.x * 0.5 + 0.5), 2.2, 0))])
		pieces.append([Parts.ball(0.6), &"gold", Parts.at(Vector3(x * (DOOR.x * 0.5 + 0.5), 4.7, 0))])
	_posts_mesh = Parts.merge(pieces)
	_posts.mesh = _posts_mesh
	add_child(_posts)
	# The posts have no collision for the player: only the camera has to stay out of them.
	Parts.camera_mesh(self, _posts_mesh, Transform3D.IDENTITY)
	_door = MeshInstance3D.new()
	_door.mesh = _door_mesh(door_tint)
	add_child(_door)
	if Style.NEW_LOOK["gate"]:
		pieces.append([_door.mesh, &"", Transform3D.IDENTITY])
		_posts.mesh = Parts.merge(pieces)
		_door.hide()
	_veil = _build_veil()
	add_child(_veil)


func _door_mesh(tint: Color) -> ArrayMesh:
	var model := _gate_model("gate_door", tint, 0.56)
	if model:
		return model
	var pieces: Array[Array] = []
	for i in 6:
		var x := lerpf(-DOOR.x * 0.5 + 0.42, DOOR.x * 0.5 - 0.42, i / 5.0)
		pieces.append([Parts.box(Vector3(0.7, DOOR.y, 0.35)), &"wood", Parts.at(Vector3(x, DOOR.y * 0.5, 0))])
	for y: float in [0.7, 2.9]:
		pieces.append([Parts.box(Vector3(DOOR.x, 0.35, DOOR.z)), &"wood_dark", Parts.at(Vector3(0, y, 0))])
	return Parts.merge(pieces)


## White in the palette keeps the Meadow finish. Gold is baked separately from stone and timber
## in hue; only the neutral colours take the local tint and keep their original value variations.
static func _gate_model(model_name: String, tint: Color, midtone: float) -> ArrayMesh:
	if Style.NEW_LOOK["gate"]:
		var shared := Style.toy("shared_post" if model_name == "gate_post" else "shared_door")
		if shared:
			return shared
		var model := Parts.model(model_name + "_wa6")
		if model != null:
			if tint == Color.WHITE:
				return model
			var arrays := model.surface_get_arrays(0)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in colors.size():
				var color := colors[i]
				if color.b < color.g * 0.46 or color.g < 0.22:
					continue
				var shade := color.g / midtone
				# The bands are the redder timber; on pale places they need more weight.
				if color.g < color.r * 0.65:
					shade *= 0.66
				colors[i] = Color(minf(tint.r * shade, 1.0), minf(tint.g * shade, 1.0),
					minf(tint.b * shade, 1.0), color.a)
			arrays[Mesh.ARRAY_COLOR] = colors
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, Parts.vertex_material())
			return mesh
	return Parts.model(model_name)


## Faint curtain of light that shows the way around is closed too.
func _build_veil() -> MeshInstance3D:
	var veil := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = VEIL
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.92, 0.55, 0.22)
	if Style.NEW_LOOK["gate"]:
		mat.albedo_color = Color(1.0, 0.7, 0.14, VEIL_ALPHA)
		mat.albedo_texture = _veil_edges()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_veil_material = mat
	quad.material = mat
	veil.mesh = quad
	veil.position.y = VEIL.y * 0.5
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return veil


## Looks how far the ground goes beside the posts and draws the closed way up to there.
func _build_wings() -> void:
	var ground: Array[Dictionary] = [_wing_ground(-1.0), _wing_ground(1.0)]
	wings = Vector2(ground[0].end, ground[1].end)
	var left := maxf(wings.x, WING_POST)
	var right := maxf(wings.y, WING_POST)
	_veil.mesh = _veil_mesh(left, right)
	(_notice.shape as BoxShape3D).size.x = maxf(left + right, 8.0)
	_notice.position.x = (right - left) * 0.5 if left + right > 8.0 else 0.0
	var mesh := _barrier_mesh(ground)
	if mesh == null:
		return
	_barrier = MeshInstance3D.new()
	_barrier.name = "Barrier"
	_barrier.mesh = mesh
	_barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A level may draw the gate only from nearby: the barrier goes with the posts.
	_barrier.visibility_range_end = _posts.visibility_range_end
	add_child(_barrier)


## One wing: {"end": metres from the middle, 0 = no ground, "heights": Array of [metres, y]}.
func _wing_ground(side: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var last := 0.0
	var heights: Array[Vector2] = []
	var x := WING_FROM
	while x <= WING_TO + 0.001:
		var from := global_transform * Vector3(side * x, 3.0, 0.0)
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, Game.WORLD, [_blocker.get_rid()])
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and (hit.normal as Vector3).y >= 0.7:
			last = x
			heights.append(Vector2(x, to_local(hit.position).y))
		x += 1.0
	return {"end": last + 1.0 if last > 0.0 else 0.0, "heights": heights}


## The veil from end to end: the full part of the texture again and again, soft in the last metre.
func _veil_mesh(left: float, right: float) -> ArrayMesh:
	var strips: Array[Vector4] = []  # from x, to x, from u, to u
	var x := -left + 1.0
	var end := right - 1.0
	var u := VEIL_FULL.x
	while x < end - 0.001:
		var to := minf(x + VEIL_STRETCH, end)
		u = VEIL_FULL.x + (VEIL_FULL.y - VEIL_FULL.x) * (to - x) / VEIL_STRETCH
		strips.append(Vector4(x, to, VEIL_FULL.x, u))
		x = to
	strips.append(Vector4(-left, -left + 1.0, 0.0, VEIL_FULL.x))
	strips.append(Vector4(end, right, u, 1.0))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half := VEIL.y * 0.5
	for strip in strips:
		var first := verts.size()
		verts.append_array(PackedVector3Array([Vector3(strip.x, half, 0), Vector3(strip.y, half, 0),
			Vector3(strip.y, -half, 0), Vector3(strip.x, -half, 0)]))
		uvs.append_array(PackedVector2Array([Vector2(strip.z, 0), Vector2(strip.w, 0), Vector2(strip.w, 1), Vector2(strip.z, 1)]))
		indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _veil_material)
	return mesh


## Both wings as one mesh of boxes: hedge, planks and ice, timber and rock, bamboo or the gate's
## own colours. Each piece stands on the lowest ground under it.
func _barrier_mesh(ground: Array[Dictionary]) -> ArrayMesh:
	var total := 0.0
	for wing in ground:
		total += maxf(wing.end - WING_POST, 0.0)
	if total <= 0.0:
		return null
	var bay := maxf(total / BAYS_MOST, BAY)
	var place := "hub" if Game.in_hub else Game.level_id()
	var row: Dictionary = Style.ROWS.get(place, Style.ROWS["meadow"])
	var shape := {"verts": PackedVector3Array(), "normals": PackedVector3Array(),
		"colors": PackedColorArray(), "indices": PackedInt32Array()}
	for side in 2:
		var long := float(ground[side].end) - WING_POST
		if long <= 0.0:
			continue
		var count := maxi(1, ceili(long / bay - 0.3))
		var planks: Array[Vector4] = []  # from x, to x, low, top
		for i in count:
			var from := WING_POST + long * i / count
			var to := WING_POST + long * (i + 1) / count
			var low := INF
			var high := -INF
			for spot: Vector2 in ground[side].heights:
				if spot.x > from - 1.0 and spot.x < to + 1.0:
					low = minf(low, spot.y)
					high = maxf(high, spot.y)
			# Over a gap the piece stands level with the gate.
			if low == INF:
				low = 0.0
				high = 0.0
			var a := from if side == 1 else -to
			_bay(shape, place, row, a, a + to - from, low - 0.3, maxf(high, low) + BARRIER_HIGH, i)
			if place == "snow":
				planks.append(Vector4(a, a + to - from, low - 0.3, maxf(high, low) + BARRIER_HIGH))
		_planks(shape, planks)
	return Parts._colored_mesh(shape.verts, shape.normals, shape.colors, shape.indices)


func _bay(shape: Dictionary, place: String, row: Dictionary, from: float, to: float, low: float, top: float, index: int) -> void:
	var long := to - from
	var mid := (from + to) * 0.5
	var tall := top - low
	var half := BARRIER_THICK * 0.5
	var odd := index % 2
	match place:
		"meadow":
			# A clipped hedge: a dark body and a lighter, uneven crown.
			_slab(shape, Vector3(mid, low + (tall - 0.35) * 0.5, 0), Vector3(long, tall - 0.35, BARRIER_THICK), Color("3f7d38"))
			for k in 2:
				var high := 0.45 - 0.14 * ((k + odd) % 2)
				_slab(shape, Vector3(from + long * (0.25 + 0.5 * k), top - 0.35 + high * 0.5, 0),
					Vector3(long * 0.46, high, BARRIER_THICK - 0.04), Color("5fa347") if (k + odd) % 2 == 0 else Color("4f9140"))
		"snow":
			_slab(shape, Vector3(from + 0.3, low + tall * 0.5, 0), Vector3(0.6, tall, BARRIER_THICK), Color("a9d8ef"))
		"cave":
			_slab(shape, Vector3(from + 0.2, low + tall * 0.5, 0), Vector3(0.4, tall, BARRIER_THICK), Color("7a4b2e"))
			_slab(shape, Vector3(mid + 0.2, low + 0.65, 0), Vector3(long - 0.4, 1.3, BARRIER_THICK - 0.04),
				Color("6f678c") if odd == 0 else Color("5c5578"))
			_slab(shape, Vector3(mid + 0.2, top - 0.35, 0), Vector3(long - 0.4, 0.3, 0.28), Color("8a5a34"))
		"palm":
			var canes := maxi(1, floori(long / 0.62))
			for k in canes:
				_cane(shape, Vector3(from + long * (k + 0.5) / canes, low + tall * 0.5, half), Vector2(0.3, tall - 0.12 * ((k + odd) % 2)),
					Color("d7b45a") if (k + odd) % 2 == 0 else Color("b98f3f"))
			for y: float in [top - 0.4, top - 1.35]:
				_slab(shape, Vector3(mid, y, 0), Vector3(long, 0.18, 0.3), Color("874528"))
		_:
			var post: Color = row["gate_post"]
			var door: Color = row["gate_door"]
			_slab(shape, Vector3(from + 0.22, low + tall * 0.5, 0), Vector3(0.44, tall, BARRIER_THICK), post)
			_slab(shape, Vector3(mid + 0.22, low + (tall - 0.3) * 0.5, 0), Vector3(long - 0.44, tall - 0.3, BARRIER_THICK - 0.1), door)
			_slab(shape, Vector3(mid + 0.22, top - 0.15, 0), Vector3(long - 0.44, 0.3, BARRIER_THICK), post.darkened(0.12))


## The planks of one snow wing, all the way down: beside a rock the bay is high, and the way under
## them closed. Bays of one height share their planks (they run through the deeper ice post), and
## only the faces that can be seen are drawn: no start inside the post, an end only where no next
## post covers it.
func _planks(shape: Dictionary, bays: Array[Vector4]) -> void:
	bays.sort_custom(func(one: Vector4, other: Vector4) -> bool: return one.x < other.x)
	var i := 0
	while i < bays.size():
		var bay := bays[i]
		var last := i
		while last + 1 < bays.size() and is_equal_approx(bays[last + 1].z, bay.z) and is_equal_approx(bays[last + 1].w, bay.w):
			last += 1
		var from := bay.x + 0.6
		var to := bays[last].y
		for k in maxi(3, ceili((bay.w - bay.z - 0.5) / 0.62)):
			var center := Vector3((from + to) * 0.5, bay.w - 0.25 - 0.62 * k, 0)
			var half := Vector3((to - from) * 0.5, 0.25, 0.13)
			var color := Color("9a6c48") if k % 2 == 0 else Color("835a3c")
			for face: float in [-1.0, 1.0]:
				_face(shape, center + Vector3(0, 0, half.z * face), Vector3(half.x * face, 0, 0), Vector3(0, half.y, 0), color)
			_face(shape, center + Vector3(0, half.y, 0), Vector3(half.x, 0, 0), Vector3(0, 0, -half.z), color.lightened(0.1))
			if last + 1 == bays.size() or center.y + half.y > bays[last + 1].w or center.y - half.y < bays[last + 1].z:
				_face(shape, center + Vector3(half.x, 0, 0), Vector3(0, 0, -half.z), Vector3(0, half.y, 0), color.darkened(0.12))
		i = last + 1


## Front and back of a bamboo cane.
func _cane(shape: Dictionary, center: Vector3, size: Vector2, color: Color) -> void:
	for face: float in [-1.0, 1.0]:
		var at := Vector3(center.x, center.y, center.z * face)
		_face(shape, at, Vector3(size.x * 0.5 * face, 0, 0), Vector3(0, size.y * 0.5, 0), color)


## A box without its underside: ten triangles.
func _slab(shape: Dictionary, center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for face: float in [-1.0, 1.0]:
		_face(shape, center + Vector3(0, 0, half.z * face), Vector3(half.x * face, 0, 0), Vector3(0, half.y, 0), color)
		_face(shape, center + Vector3(half.x * face, 0, 0), Vector3(0, 0, -half.z * face), Vector3(0, half.y, 0), color.darkened(0.12))
	_face(shape, center + Vector3(0, half.y, 0), Vector3(half.x, 0, 0), Vector3(0, 0, -half.z), color.lightened(0.1))


## A rectangle seen from the side `right` x `up` points to.
func _face(shape: Dictionary, center: Vector3, right: Vector3, up: Vector3, color: Color) -> void:
	var first: int = shape.verts.size()
	var normal := right.cross(up).normalized()
	for corner: Vector3 in [-right + up, right + up, right - up, -right - up]:
		shape.verts.append(center + corner)
		shape.normals.append(normal)
		shape.colors.append(Color(color, Parts.MODEL_ALPHA))
	for index: int in [0, 1, 2, 0, 2, 3]:
		shape.indices.append(first + index)


static func _veil_edges() -> ImageTexture:
	if _veil_edge_texture == null:
		var image := Image.create_empty(192, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			var height := 1.0 - y / 31.0
			var vertical := smoothstep(0.0, 0.08, height) * (1.0 - smoothstep(0.42, 0.96, height))
			for x in 192:
				var edge := 1.0 - absf(x / 191.0 * 2.0 - 1.0)
				# Soft upright rays, so it reads as a curtain that bars the way and not as haze.
				var ray := 0.4 + 0.6 * smoothstep(-0.3, 0.9, cos(x / 191.0 * TAU * 16.0))
				var alpha := vertical * ray * smoothstep(0.0, 0.55, edge)
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
		_veil_edge_texture = ImageTexture.create_from_image(image)
	return _veil_edge_texture


func _refresh_veil_shimmer() -> void:
	if opened:
		return
	_stop_shimmer()
	_veil_material.albedo_color.a = VEIL_ALPHA
	if Motion.reduced():
		return
	_shimmer = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shimmer.tween_property(_veil_material, "albedo_color:a", VEIL_ALPHA + 0.1, 0.75)
	_shimmer.tween_property(_veil_material, "albedo_color:a", VEIL_ALPHA - 0.1, 1.5)
	_shimmer.tween_property(_veil_material, "albedo_color:a", VEIL_ALPHA, 0.75)


func _stop_shimmer() -> void:
	if _shimmer != null:
		_shimmer.kill()
		_shimmer = null


func _build_sign() -> void:
	_sign = Label3D.new()
	_sign.font_size = 96
	_sign.outline_size = 24
	_sign.pixel_size = 0.008
	_sign.position = Vector3(0, 4.9, 0.3)
	add_child(_sign)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_on_friends_changed(Game.friends_rescued, Game.friends_total)


func _on_friends_changed(rescued: int, _total: int) -> void:
	if opened:
		return
	_sign.text = tr("Arkadaş %d/%d") % [mini(rescued, Game.friends_needed), Game.friends_needed]
	if rescued >= Game.friends_needed:
		_open()


func _open() -> void:
	opened = true
	if Style.NEW_LOOK["gate"]:
		_stop_shimmer()
		_posts.mesh = _posts_mesh
		_door.show()
	_blocker.queue_free()
	_sign.text = "Açık!"
	Sfx.play(&"gate")
	for x: float in [-1.4, 1.4]:
		Fx.dust(self, global_position + global_basis * Vector3(x, 0.0, 0.3), 1.6)
	Game.toast.emit("Kapı açıldı!")
	var tween := create_tween().set_parallel()
	tween.tween_property(_door, "position:y", -DOOR.y - 0.2, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if Style.NEW_LOOK["gate"]:
		tween.tween_property(_veil_material, "albedo_color:a", 0.0, 0.8)
		if not Motion.reduced():
			tween.tween_property(_veil, "scale:y", 0.84, 0.8)
			tween.tween_property(_veil, "position:y", VEIL.y * 0.42, 0.8)
	else:
		tween.tween_property(_veil, "scale:y", 0.01, 0.8)
		tween.tween_property(_veil, "position:y", 0.0, 0.8)
	tween.chain().tween_callback(_door.hide)
	tween.tween_callback(_veil.hide)
	_sink_barrier()


## The barrier goes into the ground with the wall behind it gone already, and is freed.
func _sink_barrier() -> void:
	if _barrier == null:
		return
	var barrier := _barrier
	_barrier = null
	var tween := create_tween()
	if not Motion.reduced():
		tween.tween_property(barrier, "position:y", -(BARRIER_HIGH + 0.8), SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		tween.tween_interval(SINK_TIME)
	tween.tween_callback(barrier.queue_free)


func _on_near(_body: Node3D) -> void:
	if opened or Time.get_ticks_msec() < _next_toast:
		return
	_next_toast = Time.get_ticks_msec() + 3000
	Game.toast.emit(tr("Kapı için %d dost gerek") % Game.friends_needed)
