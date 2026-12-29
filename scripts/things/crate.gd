extends StaticBody3D
## Breakable box with a few coins inside.

const Kit := preload("res://scripts/levels/land_kit.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const CoinLoot := preload("res://scripts/things/coin_loot.gd")
const Style := preload("res://scripts/levels/world_style.gd")

static var _mesh: ArrayMesh
static var _wooden: ArrayMesh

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
	if Style.NEW_LOOK["crate"]:
		var place := "hub" if Game.in_hub else Game.level_id()
		if place != "cave" and Style.V2.get(place, true):
			if _wooden == null:
				_wooden = _wooden_crate()
			return _wooden
		if _mesh == null:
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


## A single painted surface. The crossed boards sit just proud of the planks.
static func _wooden_crate() -> ArrayMesh:
	var surface := Kit.Facets.new()
	var frame := Color("b87236", Parts.MODEL_ALPHA)
	var brace := Color("985125", Parts.MODEL_ALPHA)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for plank in 3:
			var left := -0.39 + plank * 0.26
			var tone := Color("efb46c" if plank == 1 else "e5a15a", Parts.MODEL_ALPHA)
			_board(surface, turn, left, left + 0.26, 0.12, 0.88, 0.46, tone)
		_board(surface, turn, -0.5, 0.5, 0.0, 0.12, 0.5, frame)
		_board(surface, turn, -0.5, 0.5, 0.88, 1.0, 0.5, frame)
		_board(surface, turn, -0.5, -0.39, 0.12, 0.88, 0.5, frame)
		_board(surface, turn, 0.39, 0.5, 0.12, 0.88, 0.5, frame)
		for direction: float in [-1.0, 1.0]:
			var x := direction * 0.32
			var depth := 0.49 + direction * 0.01
			var a := turn * Vector3(-x - 0.07, 0.12, depth)
			var b := turn * Vector3(x - 0.07, 0.88, depth)
			var width := turn * Vector3.RIGHT * 0.14
			surface.triangle(a, b, b + width, brace, brace, brace)
			surface.triangle(a, b + width, a + width, brace, brace, brace)
		var outer := turn * Vector3(-0.5, 1.0, 0.5)
		var inner := turn * Vector3(-0.38, 0.96, 0.38)
		var next := turn * Vector3(0.5, 1.0, 0.5)
		var inset := turn * Vector3(0.38, 0.96, 0.38)
		surface.triangle(outer, inner, inset, frame, frame, frame)
		surface.triangle(outer, inset, next, frame, frame, frame)
	_board(surface, Basis(Vector3.RIGHT, -PI * 0.5), -0.38, 0.38, -0.38, 0.38, 0.96, Color("e4a15c", Parts.MODEL_ALPHA))
	_board(surface, Basis(Vector3.RIGHT, PI * 0.5), -0.5, 0.5, -0.5, 0.5, 0.0, frame)
	return surface.mesh()


static func _board(surface: Kit.Facets, turn: Basis, left: float, right: float,
		low: float, high: float, depth: float, tone: Color) -> void:
	var a := turn * Vector3(left, low, depth)
	var b := turn * Vector3(left, high, depth)
	var c := turn * Vector3(right, high, depth)
	var d := turn * Vector3(right, low, depth)
	surface.triangle(a, b, c, tone, tone, tone)
	surface.triangle(a, c, d, tone, tone, tone)


func hit(_from: Node3D, _kind: StringName) -> void:
	if broken:
		return
	broken = true
	Sfx.play(&"cage", 1.4, -4.0)
	var middle := global_position + Vector3.UP * 0.5
	Fx.crate(self, middle)
	CoinLoot.drop(get_parent(), middle, coins)
	queue_free()
