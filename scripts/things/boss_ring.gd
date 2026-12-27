extends Node3D
## Shockwave on the ground that grows outwards. Jumping over it is safe.

const SPEED := 6.5
const START := 1.6
const REACH := 23.0
const HEIGHT := 0.45
const THICK := 0.35

var radius := START

var _mesh: TorusMesh
var _hit := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mesh = TorusMesh.new()
	_mesh.rings = 40
	_mesh.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.30)
	_mesh.material = mat
	_resize()
	var look := MeshInstance3D.new()
	look.mesh = _mesh
	look.scale.y = 1.2
	look.position.y = 0.1
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)


func _resize() -> void:
	_mesh.outer_radius = radius + THICK * 0.5
	_mesh.inner_radius = radius - THICK * 0.5


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	radius += SPEED * Game.danger_speed() * delta
	if radius > REACH:
		queue_free()
		return
	_resize()
	var player := Game.player
	if _hit or not is_instance_valid(player):
		return
	var to := player.global_position - global_position
	if to.y > -0.5 and to.y < HEIGHT and absf(Vector2(to.x, to.z).length() - radius) < THICK:
		_hit = true
		player.take_hit(global_position)
