extends Area3D
## Column of rising air. It carries the player up and holds them near the top, where they steer
## out. Ground pound, dive and ledge grab keep working inside. The node stands at the bottom.

const Parts := preload("res://scripts/level_parts.gd")
const RISE_SPEED := 9.0
## Must be clearly more than the player's gravity (36).
const PUSH := 85.0
const SHADER := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float height = 10.0;
varying float up;
void vertex() {
	up = VERTEX.y / height;
}
void fragment() {
	// Slanted streaks that climb the wall of the column. The seam of the cylinder fits because
	// every pattern repeats a whole number of times around it.
	float y = up * height;
	float a = UV.x * 6.2831853;
	float slow = sin(a * 3.0 + y * 0.9 - TIME * 5.0);
	float fast = sin(a * 5.0 - y * 1.4 + TIME * 8.0);
	float streak = smoothstep(0.55, 1.0, slow) * 0.55 + smoothstep(0.75, 1.0, fast) * 0.45;
	float ends = smoothstep(0.0, 0.12, up) * (1.0 - smoothstep(0.7, 1.0, up));
	ALBEDO = vec3(1.0);
	ALPHA = (0.18 + streak * 0.6) * ends;
}"

static var _shader: Shader

var radius := 2.0
## Height of the column above the node; the player floats a little below the top.
var height := 10.0

var _rider: CharacterBody3D
var _quiet_until := 0


## Call before adding to the tree. `bottom` is the foot, `hover` the height the feet reach.
func setup(bottom: Vector3, hover: float, wide := 2.0) -> void:
	position = bottom
	height = hover - bottom.y
	radius = wide


func hover_height() -> float:
	return global_position.y + height


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	# The body counts as inside as soon as it touches, so the zone is a bit thinner than the look.
	shape.radius = radius - 0.3
	shape.height = height + 1.0
	node.shape = shape
	node.position.y = (height + 1.0) * 0.5
	add_child(node)
	_build_visual()
	body_entered.connect(_on_entered)
	body_exited.connect(_on_exited)
	set_physics_process(false)


func _build_visual() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var look_height := height + 1.6
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius * 0.85
	tube.height = look_height
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	# Moved up so that the shader can use the height above the foot.
	var tool := SurfaceTool.new()
	tool.append_from(tube, 0, Parts.at(Vector3.UP * look_height * 0.5))
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("height", look_height)
	var mesh := tool.commit()
	mesh.surface_set_material(0, mat)
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_rider):
		set_physics_process(false)
		return
	if _rider.is_pounding():
		return
	var goal := clampf((hover_height() - _rider.global_position.y) * 4.0, -2.0, RISE_SPEED)
	if _rider.velocity.y < goal:
		_rider.velocity.y = move_toward(_rider.velocity.y, goal, PUSH * delta)


func _on_entered(body: Node3D) -> void:
	if not (body is CharacterBody3D and body.has_method("is_pounding")):
		return
	_rider = body
	set_physics_process(true)
	if Time.get_ticks_msec() >= _quiet_until:
		_quiet_until = Time.get_ticks_msec() + 800
		Sfx.play(&"dive", 0.6, -3.0)


func _on_exited(body: Node3D) -> void:
	if body == _rider:
		_rider = null
		set_physics_process(false)
