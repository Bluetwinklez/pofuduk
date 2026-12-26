extends MeshInstance3D
## A ring on the ground under the player while in the air: it shows where the jump comes down and
## closes around the feet just before the landing. Nothing below = no ring, so a hole shows too.
## The setting "landing_ring" turns it off. Child of the player, which tells it the ground (ground_below, is_airborne).

const FROM_HEIGHT := 0.35  ## metres above the ground from which it is seen
const FULL_HEIGHT := 1.0
const LIFT := 0.05
const SMALL := 0.95  ## scale at the feet and from high up
const LARGE := 1.5
const FAR := 8.0
const ALPHA := 0.8

var _material := StandardMaterial3D.new()


func _ready() -> void:
	name = "LandingRing"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	process_physics_priority = 1  # after the player has moved
	var ring := TorusMesh.new()
	ring.inner_radius = 0.40
	ring.outer_radius = 0.50
	ring.rings = 28
	ring.ring_segments = 3
	mesh = ring
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(1.0, 0.95, 0.6, 0.0)
	material_override = _material
	visible = false


func _physics_process(_delta: float) -> void:
	var player := get_parent()
	var ground: Dictionary = player.ground_below() if Game.is_playing() and Game.setting("landing_ring") and player.is_airborne() else {}
	var height: float = ground.get("height", 0.0)
	var shown := height > FROM_HEIGHT
	if shown:
		var up: Vector3 = ground.normal
		var side := up.cross(Vector3.FORWARD).normalized() if absf(up.z) < 0.99 else Vector3.RIGHT
		var wide := lerpf(SMALL, LARGE, clampf(height / FAR, 0.0, 1.0))
		global_transform = Transform3D(Basis(side, up, side.cross(up)) * Basis.from_scale(Vector3(wide, 0.35, wide)),
				ground.position + up * LIFT)
		_material.albedo_color.a = ALPHA * smoothstep(FROM_HEIGHT, FULL_HEIGHT, height)
		if not visible:
			reset_physics_interpolation()
	visible = shown
