extends Node3D
## Barrier that opens when enough friends are free. The solid part is much wider than the visible
## gate so nobody can jump around it.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const DOOR := Vector3(5.0, 3.6, 0.5)
const BLOCKER := Vector3(44, 26, 0.6)
const VEIL := Vector2(24, 7)

var opened := false

var _blocker: StaticBody3D
var _door: MeshInstance3D
var _veil: MeshInstance3D
var _sign: Label3D
var _next_toast := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_blocker()
	_build_notice_zone()
	_build_visual()
	_build_sign()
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
	var posts := MeshInstance3D.new()
	var pieces: Array[Array] = []
	var post := Parts.model("gate_post")
	for x: float in [-1.0, 1.0]:
		if post:
			pieces.append([post, &"", Parts.at(Vector3(x * (DOOR.x * 0.5 + 0.5), 0, 0))])
			continue
		pieces.append([Parts.box(Vector3(1.0, 4.4, 1.0)), &"stone", Parts.at(Vector3(x * (DOOR.x * 0.5 + 0.5), 2.2, 0))])
		pieces.append([Parts.ball(0.6), &"gold", Parts.at(Vector3(x * (DOOR.x * 0.5 + 0.5), 4.7, 0))])
	posts.mesh = Parts.merge(pieces)
	add_child(posts)
	_door = MeshInstance3D.new()
	_door.mesh = _door_mesh()
	add_child(_door)
	_veil = _build_veil()
	add_child(_veil)


func _door_mesh() -> ArrayMesh:
	var model := Parts.model("gate_door")
	if model:
		return model
	var pieces: Array[Array] = []
	for i in 6:
		var x := lerpf(-DOOR.x * 0.5 + 0.42, DOOR.x * 0.5 - 0.42, i / 5.0)
		pieces.append([Parts.box(Vector3(0.7, DOOR.y, 0.35)), &"wood", Parts.at(Vector3(x, DOOR.y * 0.5, 0))])
	for y: float in [0.7, 2.9]:
		pieces.append([Parts.box(Vector3(DOOR.x, 0.35, DOOR.z)), &"wood_dark", Parts.at(Vector3(0, y, 0))])
	return Parts.merge(pieces)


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
	quad.material = mat
	veil.mesh = quad
	veil.position.y = VEIL.y * 0.5
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return veil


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
	_blocker.queue_free()
	_sign.text = "Açık!"
	Sfx.play(&"gate")
	for x: float in [-1.4, 1.4]:
		Fx.dust(self, global_position + global_basis * Vector3(x, 0.0, 0.3), 1.6)
	Game.toast.emit("Kapı açıldı!")
	var tween := create_tween().set_parallel()
	tween.tween_property(_door, "position:y", -DOOR.y - 0.2, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_veil, "scale:y", 0.01, 0.8)
	tween.tween_property(_veil, "position:y", 0.0, 0.8)
	tween.chain().tween_callback(_door.hide)
	tween.tween_callback(_veil.hide)


func _on_near(_body: Node3D) -> void:
	if opened or Time.get_ticks_msec() < _next_toast:
		return
	_next_toast = Time.get_ticks_msec() + 3000
	Game.toast.emit(tr("Kapı için %d arkadaş gerek") % Game.friends_needed)
