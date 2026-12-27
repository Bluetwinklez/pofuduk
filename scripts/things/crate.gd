extends StaticBody3D
## Breakable box with a few coins inside.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const CoinLoot := preload("res://scripts/things/coin_loot.gd")
const Style := preload("res://scripts/levels/world_style.gd")

static var _mesh: ArrayMesh

var coins := 3
var broken := false


func _ready() -> void:
	collision_layer = Game.WORLD | Game.HITTABLE
	collision_mask = 0
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	node.shape = shape
	node.position.y = 0.5
	add_child(node)
	var look := MeshInstance3D.new()
	look.mesh = crate_mesh()
	add_child(look)


static func crate_mesh() -> ArrayMesh:
	if _mesh == null and Style.NEW_LOOK["crate"]:
		_mesh = Parts.model("crate_wa6")
	if _mesh == null:
		_mesh = Parts.model("crate")
	if _mesh == null:
		var pieces: Array[Array] = [[Parts.box(Vector3.ONE * 0.92), &"wood", Parts.at(Vector3.UP * 0.5)]]
		for x: float in [-0.44, 0.44]:
			for z: float in [-0.44, 0.44]:
				pieces.append([Parts.box(Vector3(0.12, 1.0, 0.12)), &"wood_dark", Parts.at(Vector3(x, 0.5, z))])
		for y: float in [0.06, 0.94]:
			pieces.append([Parts.box(Vector3(1.0, 0.12, 0.12)), &"wood_dark", Parts.at(Vector3(0, y, 0.44))])
			pieces.append([Parts.box(Vector3(1.0, 0.12, 0.12)), &"wood_dark", Parts.at(Vector3(0, y, -0.44))])
		_mesh = Parts.merge(pieces)
	return _mesh


func hit(_from: Node3D, _kind: StringName) -> void:
	if broken:
		return
	broken = true
	Sfx.play(&"cage", 1.4, -4.0)
	var middle := global_position + Vector3.UP * 0.5
	Fx.crate(self, middle)
	CoinLoot.drop(get_parent(), middle, coins)
	queue_free()
