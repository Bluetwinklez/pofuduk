extends Area3D
## Flag that saves the respawn point. The node's -Z is the way forward.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const Calm := preload("res://scripts/motion.gd")
const GROUP := &"checkpoints"
const FLAG_SIDE := Vector3(2.2, 0, 0)
## Until it is taken the new cloth hangs beside the pole, tail down; then it swings out on top.
const HANGING := Vector3(0.3, 0.98, 0)
const HANGING_SCALE := Vector3(0.85, 0.72, 1)

## Later checkpoints have a higher order; walking back to an earlier one changes nothing.
var order := 0
var used := false

static var _cloth: StandardMaterial3D

var _flag: MeshInstance3D
var _new_cloth := false


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(9, 4, 2.5)
	node.shape = shape
	node.position.y = 2.0
	add_child(node)
	_build_visual()
	body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	var pole := MeshInstance3D.new()
	var painted := false
	if Style.NEW_LOOK["checkpoint"]:
		pole.mesh = Style.toy("shared_pole")
		painted = pole.mesh != null
	if pole.mesh == null:
		pole.mesh = Parts.model("flag_pole")
		if Style.NEW_LOOK["checkpoint"]:
			_tint_foot(pole)
	if pole.mesh == null:
		pole.mesh = Parts.merge([
			[Parts.cylinder(0.07, 0.07, 2.6, 6), &"white", Parts.at(Vector3.UP * 1.3)],
			[Parts.cylinder(0.45, 0.6, 0.2, 10), &"stone", Parts.at(Vector3.UP * 0.1)],
		])
	pole.position = FLAG_SIDE
	if painted:
		# Centre the post's pivot so the meadow's foot-mounted replacement skips it.
		pole.position.y = 1.5
		pole.mesh = Parts.merge([[pole.mesh, &"", Parts.at(Vector3.DOWN * 1.5)]])
	add_child(pole)
	_flag = MeshInstance3D.new()
	if Style.NEW_LOOK["checkpoint"]:
		_flag.mesh = Style.toy("flag_wa6")
		if _flag.mesh == null:
			_flag.mesh = Parts.model("flag_wa6")
		_new_cloth = _flag.mesh != null
	if _flag.mesh == null:
		_flag.mesh = Parts.model("flag")
	if _flag.mesh == null:
		_flag.mesh = Parts.box(Vector3(1.1, 0.65, 0.06))
	_flag.material_override = Parts.material(&"stone_dark" if _new_cloth else &"stone")
	_flag.position = FLAG_SIDE + Vector3(0.6, 0.6, 0)
	if _new_cloth:
		if painted:
			_flag.position = FLAG_SIDE + Vector3(0.6, 2.25, 0)
			if _cloth == null:
				_cloth = Parts.material(&"stone_dark").duplicate() as StandardMaterial3D
				_cloth.vertex_color_use_as_albedo = true
				_cloth.vertex_color_is_srgb = true
				_cloth.albedo_color = Color("dfdfdf")
			_flag.material_override = _cloth
			add_child(_flag)
			return
		_flag.position = FLAG_SIDE + HANGING
		_flag.rotation.z = -PI / 2.0
		_flag.scale = HANGING_SCALE
	add_child(_flag)


## The lilac stone foot takes the colour of the place's gate posts. Same single surface.
func _tint_foot(pole: MeshInstance3D) -> void:
	var place := "hub" if Game.in_hub else Game.level_id()
	var tint: Color = Style.ROWS.get(place, Style.ROWS["meadow"])["gate_post"]
	var source := pole.mesh as ArrayMesh
	if source == null or tint == Color.WHITE:
		return
	var arrays := source.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_COLOR] == null:
		return
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var color: Color = colors[i]
		if color.b <= color.g * 1.15:
			continue
		var shade := color.g / 0.62
		colors[i] = Color(minf(tint.r * shade, 1.0), minf(tint.g * shade, 1.0),
			minf(tint.b * shade, 1.0), color.a)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, source.surface_get_material(0))
	pole.mesh = mesh


## The cloth waves a little around its middle.
func _process(_delta: float) -> void:
	_flag.rotation.y = 0.0 if Calm.reduced() else sin(Time.get_ticks_msec() / 260.0 + order) * 0.12


func _on_body_entered(_body: Node3D) -> void:
	if used:
		return
	used = true
	_raise_flag()
	for other in get_tree().get_nodes_in_group(GROUP):
		if other.used and other.order > order:
			return
	Game.set_checkpoint(Transform3D(global_basis.orthonormalized(), global_position + Vector3.UP * 0.1))
	Game.toast.emit("Kayıt noktası")
	Sfx.play(&"checkpoint")
	Haptics.tap(&"checkpoint")


func _raise_flag() -> void:
	_flag.material_override = null if _new_cloth else Parts.material(&"gold")
	if Calm.reduced():
		_flag.position.y = 2.25
		if _new_cloth:
			_flag.position.x = FLAG_SIDE.x + 0.6
			_flag.rotation.z = 0.0
			_flag.scale = Vector3.ONE
		return
	Fx.checkpoint(self, global_position + global_basis * (FLAG_SIDE + Vector3.UP * 2.2))
	var tween := create_tween()
	tween.tween_property(_flag, "position:y", 2.25, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _new_cloth:
		tween.parallel().tween_property(_flag, "position:x", FLAG_SIDE.x + 0.6, 0.5)
		tween.parallel().tween_property(_flag, "rotation:z", 0.0, 0.5)
		tween.parallel().tween_property(_flag, "scale", Vector3.ONE, 0.5)
