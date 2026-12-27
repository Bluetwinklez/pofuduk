extends "res://scripts/things/goal.gd"
## A fixed sun over a ring of green leaves.

const Paint := preload("res://scripts/levels/parts_palm.gd")


func _build_visual() -> void:
	var pieces: Array[Array] = []
	for i in 12:
		var angle := TAU * i / 12
		var dir := Vector3(cos(angle), 0, sin(angle))
		var leaf := Parts.cylinder(0.05, 0.38, 1.5, 5)
		pieces.append([leaf, &"leaf", Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, -0.72), dir * 2.3 + Vector3.UP * 0.6)])
	pieces.append([Parts.ball(1, 10), &"gold", Parts.at(Vector3.UP * 1.9)])
	pieces.append([Paint.tint(Parts.cylinder(1.4, 1.6, 0.36, 12), Color("ea7843")), &"", Parts.at(Vector3.UP * 0.18)])
	var sun := MeshInstance3D.new()
	sun.mesh = Parts.merge(pieces)
	add_child(sun)


func _process(_delta: float) -> void:
	pass


func _on_body_entered(_body: Node3D) -> void:
	if Game.is_playing() and Game.friends_rescued >= Game.friends_needed:
		Sfx.play(&"win")
		Haptics.tap(&"goal")
		Game.complete_level()
