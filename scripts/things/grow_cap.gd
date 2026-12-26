extends AnimatableBody3D
## Mushroom that waits far below and grows up to its place when grow() is called.
## The node stands at the centre of the cap's top.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const DEPTH := 14.0
const GROW_TIME := 1.3

var radius := 3.0
var top := Vector3.ZERO
var tint := ForestParts.ORANGE
var grown := false


## Call before adding to the tree.
func setup(place: Vector3, wide: float, color: Color) -> void:
	top = place
	radius = wide
	tint = color
	position = place + Vector3.DOWN * DEPTH


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	sync_to_physics = true
	var points := PackedVector3Array()
	for i in 14:
		var rim := Vector3(sin(TAU * i / 14.0), 0, cos(TAU * i / 14.0)) * radius * ForestParts.CAP_SOLID
		points.append(rim)
		points.append(rim + Vector3.DOWN * 0.8)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var node := CollisionShape3D.new()
	node.shape = shape
	add_child(node)
	var matt := ForestParts.stem_pieces(Vector3.DOWN * 0.8, clampf(radius * 0.22, 0.45, 1.2), maxf(ForestParts.STEM_LENGTH, top.y - ForestParts.floor_height(top.x, top.z)))
	var glow: Array[Array] = []
	ForestParts.add_model(matt, glow, "forest_cap", Parts.at(Vector3.ZERO, ForestParts.cap_scale(radius)), tint)
	var look := MeshInstance3D.new()
	look.mesh = ForestParts.join(matt, glow)
	add_child(look)
	hide()


func grow(delay := 0.0) -> void:
	if grown:
		return
	grown = true
	show()
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(delay)
	tween.tween_property(self, "position", top, GROW_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_arrive)


func _arrive() -> void:
	Sfx.play(&"spring", 0.8)
	Parts.puff(get_parent(), top + Vector3.UP * 0.3, Color(1.0, 0.86, 0.45), 14, 5.0)
