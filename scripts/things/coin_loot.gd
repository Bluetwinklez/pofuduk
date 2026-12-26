extends Node3D
## A coin that pops out of a crate or an enemy, then flies to the player and is collected.

const CoinField := preload("res://scripts/things/coin_field.gd")
const POP_TIME := 0.45

var velocity := Vector3.ZERO
var _age := 0.0


static func drop(parent: Node, pos: Vector3, count: int) -> void:
	for i in count:
		var loot := new()
		var angle := TAU * i / count + 0.4
		loot.velocity = Vector3(sin(angle) * 2.5, 6.0, cos(angle) * 2.5)
		parent.add_child(loot)
		loot.global_position = pos


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := MeshInstance3D.new()
	look.mesh = CoinField.coin_mesh()
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)


func _process(delta: float) -> void:
	_age += delta
	if _age < POP_TIME or not is_instance_valid(Game.player):
		velocity.y -= 16.0 * delta
		global_position += velocity * delta
		if _age > 2.0:
			_collect()
		return
	var goal := Game.player.global_position + Vector3.UP * 0.6
	global_position = global_position.move_toward(goal, (10.0 + 30.0 * (_age - POP_TIME)) * delta)
	if global_position.distance_to(goal) < 0.4:
		_collect()


func _collect() -> void:
	set_process(false)
	Game.add_coins(1)
	Sfx.play(&"coin", 1.1)
	queue_free()
