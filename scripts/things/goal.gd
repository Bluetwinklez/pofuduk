extends Area3D
## The finish: a big nest with a golden egg.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Style := preload("res://scripts/levels/world_style.gd")

var _egg: MeshInstance3D
var _paused_entry := false


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.2
	shape.height = 3.0
	node.shape = shape
	node.position.y = 1.5
	add_child(node)
	_build_visual()
	body_entered.connect(_on_body_entered)
	Game.state_changed.connect(_on_state_changed)


func _build_visual() -> void:
	var nest := MeshInstance3D.new()
	if Style.NEW_LOOK["goal"]:
		nest.mesh = Parts.model("nest_wa6")
	if nest.mesh == null:
		nest.mesh = Parts.model("nest")
	if nest.mesh == null:
		var ring := TorusMesh.new()
		ring.inner_radius = 1.3
		ring.outer_radius = 2.1
		ring.rings = 18
		ring.ring_segments = 7
		nest.mesh = Parts.merge([
			[ring, &"wood", Parts.at(Vector3.UP * 0.25)],
			[Parts.cylinder(1.5, 1.5, 0.2, 14), &"wood_dark", Parts.at(Vector3.UP * 0.1)],
		])
	add_child(nest)
	_egg = MeshInstance3D.new()
	_egg.mesh = Parts.model("egg")
	if _egg.mesh == null:
		_egg.mesh = Parts.merge([[Parts.ball(0.7, 14), &"gold", Parts.at(Vector3.ZERO, Vector3(1, 1.3, 1))]])
	_egg.position.y = 1.5
	add_child(_egg)


func _process(delta: float) -> void:
	_egg.rotation.y += delta
	_egg.position.y = 1.5 + sin(Time.get_ticks_msec() / 400.0) * 0.12


func _on_state_changed(state: int) -> void:
	if not _paused_entry or state == Game.State.PAUSED:
		return
	_paused_entry = false
	if state == Game.State.PLAYING and is_instance_valid(Game.player) and overlaps_body(Game.player):
		# Finish after the other resume listeners have seen PLAYING.
		_on_body_entered.call_deferred(Game.player)


func _on_body_entered(body: Node3D) -> void:
	if not Game.is_playing():
		_paused_entry = Game.room_active and Game.state == Game.State.PAUSED and body == Game.player
		return
	_finish()


func _finish() -> void:
	Sfx.play(&"win")
	Haptics.tap(&"goal")
	Fx.goal(self, global_position + Vector3.UP * 1.5)
	var tween := create_tween()
	tween.tween_property(_egg, "scale", Vector3.ONE * 1.5, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_egg, "scale", Vector3.ONE, 0.4)
	Game.complete_level()
