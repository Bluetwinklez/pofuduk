extends StaticBody3D
## Cracked snow plate: trembles when the player steps on it, drops away a moment later and
## grows back. Only the player sets it off.

const SnowParts := preload("res://scripts/levels/parts_snow.gd")
const Parts := preload("res://scripts/level_parts.gd")
const SIZE := 3.0
const THICKNESS := 0.45
const SHAKE_TIME := 0.8
const FALL_TIME := 0.7
const AWAY_TIME := 2.2
const GROW_TIME := 0.35
## The plate waits with growing back while the player is this close.
const CLEAR_DISTANCE := 2.6

enum Phase { IDLE, SHAKING, FALLING, AWAY, GROWING }

## One mesh for each size and kind.
static var _meshes := {}

## Set before adding to the tree: cracked sandstone instead of snow, width of the square.
var sand := false
var size := SIZE

var phase: int = Phase.IDLE

var _time := 0.0
var _look: MeshInstance3D
var _shape: CollisionShape3D
var _zone: Area3D


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, THICKNESS, size)
	_shape.shape = box
	_shape.position.y = -THICKNESS * 0.5
	add_child(_shape)
	_look = _build_visual()
	add_child(_look)
	_build_zone()
	set_physics_process(false)


func _build_visual() -> MeshInstance3D:
	var look := MeshInstance3D.new()
	var key := Vector2(size, 1.0 if sand else 0.0)
	if not _meshes.has(key):
		_meshes[key] = load("res://scripts/levels/parts_desert.gd").cracked_mesh(size) if sand else SnowParts.plate_mesh(size)
	look.mesh = _meshes[key]
	return look


func _build_zone() -> void:
	_zone = Area3D.new()
	_zone.name = "Step"
	_zone.collision_layer = Game.TRIGGER
	_zone.collision_mask = Game.PLAYER
	_zone.monitorable = false
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, 0.2, size)
	node.shape = box
	node.position.y = 0.1
	_zone.add_child(node)
	add_child(_zone)
	_zone.body_entered.connect(_on_step)


func _on_step(_body: Node3D) -> void:
	if phase != Phase.IDLE:
		return
	_enter(Phase.SHAKING)
	set_physics_process(true)
	Sfx.play(&"land", 0.7, -4.0)


func _enter(next: int) -> void:
	phase = next
	_time = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	match phase:
		Phase.SHAKING:
			var power := 0.4 + _time / SHAKE_TIME
			_look.rotation = Vector3(sin(_time * 55.0), 0, cos(_time * 47.0)) * 0.018 * power
			_look.position.y = -0.08 * power
			if _time >= SHAKE_TIME:
				_drop()
		Phase.FALLING:
			_look.position.y = -0.1 - 14.0 * _time * _time
			_look.rotation = Vector3(_time * 0.9, 0, _time * 0.5)
			_look.scale = Vector3.ONE * maxf(1.0 - _time / FALL_TIME * 0.6, 0.05)
			if _time >= FALL_TIME:
				_look.visible = false
				_enter(Phase.AWAY)
		Phase.AWAY:
			if _time >= AWAY_TIME and not _player_close():
				_grow()
		Phase.GROWING:
			_look.scale = Vector3.ONE * smoothstep(0.0, 1.0, minf(_time / GROW_TIME, 1.0))
			if _time >= GROW_TIME:
				_look.scale = Vector3.ONE
				_enter(Phase.IDLE)
				set_physics_process(false)
				# The player may have landed on it while it was still growing.
				for body in _zone.get_overlapping_bodies():
					_on_step(body)


func _drop() -> void:
	_enter(Phase.FALLING)
	_shape.disabled = true
	Sfx.play(&"cage", 0.6, -6.0)
	Parts.puff(get_parent(), global_position, Color(0.98, 0.84, 0.60) if sand else Color(0.93, 0.97, 1.0), 10, 3.0)


func _grow() -> void:
	_enter(Phase.GROWING)
	_shape.disabled = false
	_look.visible = true
	_look.position = Vector3.ZERO
	_look.rotation = Vector3.ZERO
	_look.scale = Vector3.ONE * 0.05


## False while the plate has dropped away. The player lets go of a ledge that is not solid.
func is_solid() -> bool:
	return not _shape.disabled


## True while the player is over or under the plate's footprint, so it never grows into them.
## Standing beside it on the next platform does not count.
func _player_close() -> bool:
	if not is_instance_valid(Game.player):
		return false
	var offset := to_local(Game.player.global_position)
	var reach := size * 0.5 + 0.5
	return absf(offset.x) < reach and absf(offset.z) < reach and absf(offset.y) < CLEAR_DISTANCE
