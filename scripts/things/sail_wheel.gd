extends Node3D
## Windmill whose four sails carry level baskets round like a big wheel. The baskets go up on the
## near side (+Z), over the top and down on the far side (-Z), so it is a lift and a ferry in one.
## The node stands at the hub, in the plane of the baskets. The tower behind it is static scenery.

const SkyParts := preload("res://scripts/levels/parts_sky.gd")
const REACH := 5.2
const FLOOR := Vector3(2.7, 0.3, 2.7)
## The sails turn this far beside the baskets, on the side of the tower.
const SAIL_X := -1.75

static var _basket_mesh: ArrayMesh
static var _sail_mesh: ArrayMesh

## Seconds for one turn.
var period := 14.0
var baskets: Array[AnimatableBody3D] = []

var _angle := 0.0
var _sails: Node3D


## Call before adding to the tree.
func setup(hub: Vector3, seconds: float) -> void:
	position = hub
	period = seconds


func _ready() -> void:
	if _basket_mesh == null:
		_basket_mesh = SkyParts.basket_mesh(FLOOR, SAIL_X)
		_sail_mesh = SkyParts.sail_mesh(REACH)
	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.position.x = SAIL_X
	var look := MeshInstance3D.new()
	look.mesh = _sail_mesh
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sails.add_child(look)
	add_child(_sails)
	for i in 4:
		var basket := AnimatableBody3D.new()
		basket.name = "Basket%d" % i
		basket.collision_layer = Game.WORLD
		basket.collision_mask = 0
		basket.sync_to_physics = true
		basket.position = offset(basket_angle(i))
		var shape := BoxShape3D.new()
		shape.size = FLOOR
		var node := CollisionShape3D.new()
		node.shape = shape
		node.position.y = -FLOOR.y * 0.5
		basket.add_child(node)
		var floor_look := MeshInstance3D.new()
		floor_look.mesh = _basket_mesh
		basket.add_child(floor_look)
		add_child(basket)
		baskets.append(basket)


## 0 = near side at the height of the hub, a quarter turn later at the top.
func basket_angle(index: int) -> float:
	return fposmod(_angle + index * TAU / 4.0, TAU)


## Middle of a basket's floor seen from the hub.
static func offset(angle: float) -> Vector3:
	return Vector3(0, sin(angle) * REACH, cos(angle) * REACH)


func _physics_process(delta: float) -> void:
	_angle = fposmod(_angle + TAU / period * delta, TAU)
	for i in baskets.size():
		baskets[i].position = offset(basket_angle(i))
	_sails.rotation.x = -_angle
