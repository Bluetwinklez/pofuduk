extends Area3D
## A ring on the village ground. Standing in it for HOLD seconds lights 24 lamps one after another
## around the ring, then `chosen` is emitted. Running across takes about 0.4 s and only lights a
## few; they go out again. After a choice the ring waits until the player has left it once.

signal chosen

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const RADIUS := 1.35
const HOLD := 0.8
const LIGHTS := 24
const RIM_SIDES := 20

static var _light: Mesh

var color := Color(1.0, 0.86, 0.40)
## 0 .. 1, how far the ring is lit.
var fill := 0.0

var _inside := false
var _armed := true
var _lamps: MultiMesh
var _lamps_node: MultiMeshInstance3D


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = 2.4
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = 1.2
	add_child(node)
	body_entered.connect(func(_body: Node3D) -> void: _inside = true)
	body_exited.connect(func(_body: Node3D) -> void:
		_inside = false
		_armed = true)
	_build_lamps()


## The ring as it lies on the ground, for the merged mesh of its owner.
static func add_ring(parts: HubParts, center: Vector3, tint: Color) -> void:
	if HubParts.VILLAGE_NEW["rings"]:
		# Low inlaid enamel, with a fine edge and the same activation studs.
		parts.paint(Parts.cylinder(RADIUS + 0.20, RADIUS + 0.20, 0.025, 16), Color("fff0d0"), Parts.at(center + Vector3.UP * 0.032))
		parts.paint(Parts.cylinder(RADIUS - 0.02, RADIUS - 0.02, 0.025, 16), tint.darkened(0.26), Parts.at(center + Vector3.UP * 0.048))
		parts.paint(Parts.cylinder(RADIUS - 0.24, RADIUS - 0.24, 0.025, 16), tint.lerp(Color("fff0d0"), 0.36), Parts.at(center + Vector3.UP * 0.065))
		return
	parts.paint(Parts.cylinder(RADIUS + 0.24, RADIUS + 0.24, 0.03, RIM_SIDES), Color(1.0, 0.97, 0.90), Parts.at(center + Vector3.UP * 0.035))
	parts.paint(Parts.cylinder(RADIUS + 0.08, RADIUS + 0.08, 0.03, RIM_SIDES), tint.darkened(0.45), Parts.at(center + Vector3.UP * 0.05))
	parts.paint(Parts.cylinder(RADIUS - 0.20, RADIUS - 0.20, 0.03, RIM_SIDES), tint, Parts.at(center + Vector3.UP * 0.065))


func _build_lamps() -> void:
	if _light == null:
		# Low studs, open below: a ball costs three times as much and looks the same from above.
		var stud: CylinderMesh = Parts.cylinder(0.08, 0.16, 0.13, 5)
		stud.cap_bottom = false
		stud.material = HubParts.unshaded(Color(1.0, 0.92, 0.30))
		_light = stud
	_lamps = MultiMesh.new()
	_lamps.transform_format = MultiMesh.TRANSFORM_3D
	_lamps.mesh = _light
	_lamps.instance_count = LIGHTS
	for i in LIGHTS:
		var angle := TAU * i / LIGHTS
		_lamps.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(sin(angle), 0, -cos(angle)) * (RADIUS - 0.06) + Vector3.UP * 0.13))
	_lamps_node = MultiMeshInstance3D.new()
	_lamps_node.name = "Lights"
	_lamps_node.multimesh = _lamps
	_lamps_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamps_node.custom_aabb = AABB(Vector3(-1.6, 0, -1.6), Vector3(3.2, 0.4, 3.2))
	add_child(_lamps_node)
	_show_fill()


func _physics_process(delta: float) -> void:
	var before := fill
	if _inside and _armed and Game.is_playing():
		fill = minf(fill + delta / HOLD, 1.0)
	elif fill > 0.0:
		fill = maxf(fill - delta * 2.5, 0.0)
	if fill == before:
		return
	_show_fill()
	if floori(fill * 4.0) > floori(before * 4.0) and fill < 1.0:
		Sfx.play(&"click", 0.9 + fill * 0.6)
	if fill >= 1.0:
		_armed = false
		chosen.emit()


func _show_fill() -> void:
	var count := ceili(fill * LIGHTS)
	_lamps.visible_instance_count = count
	_lamps_node.visible = count > 0
