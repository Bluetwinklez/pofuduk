extends Node3D
## Barrier that opens when enough friends are free. The solid part is much wider than the visible
## gate so nobody can jump around it.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Motion := preload("res://scripts/motion.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const DOOR := Vector3(5.0, 3.6, 0.5)
const BLOCKER := Vector3(44, 26, 0.6)
const VEIL := Vector2(24, 7)
const VEIL_ALPHA := 0.55

static var _veil_edge_texture: ImageTexture

var opened := false

var _blocker: StaticBody3D
var _posts: MeshInstance3D
var _posts_mesh: ArrayMesh
var _door: MeshInstance3D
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


func _on_near(_body: Node3D) -> void:
	if opened or Time.get_ticks_msec() < _next_toast:
		return
	_next_toast = Time.get_ticks_msec() + 3000
	Game.toast.emit(tr("Kapı için %d arkadaş gerek") % Game.friends_needed)
