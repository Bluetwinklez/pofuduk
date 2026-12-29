extends StaticBody3D
## A caged friend. Any hit() breaks the cage and frees the friend.

const Parts := preload("res://scripts/level_parts.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Motion := preload("res://scripts/motion.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const SIZE := 1.6
## Beyond this the friend (one mesh, about 1,100 triangles) is drawn as a few soft blobs.
const FRIEND_RANGE := 22.0
const RANGE_MARGIN := 1.5
const FRIEND_FLOOR := 0.16
const HOP_PERIOD := 6.0
const HOP_LENGTH := 0.45

static var _mesh: ArrayMesh

## Which of the animals not chosen by the player sits here (0..4).
var friend_index := 0
var broken := false

var _look: MeshInstance3D
var _friend: Node3D
var _friend_id := ""
var _idle_time := 0.0


func _ready() -> void:
	collision_layer = Game.WORLD | Game.HITTABLE
	collision_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE, SIZE, SIZE)
	node.shape = shape
	node.position.y = SIZE * 0.5
	add_child(node)
	_look = MeshInstance3D.new()
	_look.mesh = cage_mesh()
	add_child(_look)
	_idle_time = friend_index * 2.7
	_build_friend()
	Game.character_changed.connect(_on_character_changed)
	Game.register_friend()


func _process(delta: float) -> void:
	if broken:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or global_position.distance_squared_to(camera.global_position) > FRIEND_RANGE * FRIEND_RANGE:
		return
	_idle_time = fposmod(_idle_time + delta, HOP_PERIOD)
	var calm := Motion.reduced()
	var strength := 0.5 if calm else 1.0
	var hop := 0.0
	if not calm and _idle_time > HOP_PERIOD - HOP_LENGTH:
		hop = 0.18 * sin(PI * (_idle_time - (HOP_PERIOD - HOP_LENGTH)) / HOP_LENGTH)
	_friend.position.y = FRIEND_FLOOR + strength * 0.06 * sin(_idle_time * TAU * 2.0 / HOP_PERIOD) + hop
	_friend.rotation.y = PI + strength * 0.4 * sin(_idle_time * TAU * 1.0 / HOP_PERIOD)


static func cage_mesh() -> ArrayMesh:
	if Style.NEW_LOOK["cage"]:
		var painted := Style.toy("shared_cage")
		if painted:
			return painted
	if _mesh == null:
		_mesh = Parts.model("cage")
	if _mesh == null:
		var pieces: Array[Array] = []
		pieces.append([Parts.box(Vector3(SIZE, 0.16, SIZE)), &"wood_dark", Parts.at(Vector3.UP * 0.08)])
		pieces.append([Parts.box(Vector3(SIZE, 0.16, SIZE)), &"wood_dark", Parts.at(Vector3.UP * (SIZE - 0.08))])
		for pos in _bar_positions():
			pieces.append([Parts.cylinder(0.06, 0.06, SIZE - 0.3, 6), &"gold", Parts.at(pos)])
		_mesh = Parts.merge(pieces)
	return _mesh


static func _bar_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var edge := SIZE * 0.5 - 0.1
	for i in 4:
		for step in 3:
			var side := Vector3(lerpf(-edge, edge, step / 3.0), SIZE * 0.5, edge)
			out.append(side.rotated(Vector3.UP, i * PI / 2))
	return out


func hit(_from: Node3D, _kind: StringName) -> void:
	if broken:
		return
	broken = true
	set_process(false)
	_friend.position.y = FRIEND_FLOOR
	_friend.rotation.y = PI
	set_deferred("collision_layer", 0)
	# Before rescue_friend(), so that the gate's "open" message comes last.
	Game.toast.emit(tr("Arkadaşını kurtardın! %d/%d") % [Game.friends_rescued + 1, Game.friends_total])
	Game.rescue_friend()
	Sfx.play(&"cage")
	Haptics.tap(&"friend")
	Game.shake.emit(0.25)
	_burst()
	_celebrate()


func _burst() -> void:
	_look.visible = false
	Fx.rescue(self, global_position + Vector3.UP * 0.8)
	var bar := Parts.cylinder(0.06, 0.06, SIZE - 0.3, 6)
	var place := "hub" if Game.in_hub else Game.level_id()
	var painted: bool = Style.NEW_LOOK["cage"] and place != "cave" and Style.V2.get(place, true)
	bar.material = Parts.material(&"wood" if painted else &"gold")
	var tween := create_tween().set_parallel()
	for pos in _bar_positions():
		var piece := MeshInstance3D.new()
		piece.mesh = bar
		piece.position = pos
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		var out := Vector3(pos.x, 0, pos.z).normalized()
		tween.tween_property(piece, "position", pos + out * 2.6 + Vector3.UP * 0.8, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(piece, "rotation", Vector3(out.z, 0, -out.x) * 7.0, 0.5)
		tween.tween_property(piece, "scale", Vector3.ONE * 0.05, 0.2).set_delay(0.3)
		tween.tween_callback(piece.queue_free).set_delay(0.52)


## Happy hops with spins, then the friend floats off home.
func _celebrate() -> void:
	var smile := PlayerModel.make_lids()
	smile.mesh = PlayerModel.greeting_mesh(_friend_id)
	smile.visibility_range_end = FRIEND_RANGE
	smile.visibility_range_end_margin = RANGE_MARGIN
	smile.show()
	_friend.add_child(smile)
	var tween := create_tween()
	tween.tween_interval(0.2)
	tween.tween_callback(Sfx.play.bind(&"friend"))
	for i in 4:
		tween.tween_property(_friend, "position:y", 0.9, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(_friend, "rotation:y", PI * (i + 1), 0.4)
		tween.tween_property(_friend, "position:y", 0.0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_friend, "position:y", 5.0, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(_friend, "scale", Vector3.ONE * 0.05, 0.8).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _build_friend() -> void:
	var others: Array[String] = []
	for entry in Game.CHARACTERS:
		if entry.id != Game.character_id():
			others.append(entry.id)
	var id := others[friend_index % others.size()]
	if id == _friend_id:
		return
	_friend_id = id
	if _friend:
		_friend.queue_free()
	_friend = Node3D.new()
	_friend.scale = Vector3.ONE * 0.6
	_friend.position.y = FRIEND_FLOOR
	_friend.rotation.y = PI
	_dress_friend(id)
	add_child(_friend)


## Near and far mesh of the friend. Neither casts a shadow, the cage around them does.
func _dress_friend(id: String) -> void:
	var meshes := PlayerModel.friend(id)
	for k in 2:
		var look := MeshInstance3D.new()
		look.name = "Near" if k == 0 else "Far"
		look.mesh = meshes[k]
		look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k == 0:
			look.visibility_range_end = FRIEND_RANGE
			look.visibility_range_end_margin = RANGE_MARGIN
		else:
			look.visibility_range_begin = FRIEND_RANGE
			look.visibility_range_begin_margin = RANGE_MARGIN
		_friend.add_child(look)


func _on_character_changed(_id: String) -> void:
	if not broken:
		_build_friend()
