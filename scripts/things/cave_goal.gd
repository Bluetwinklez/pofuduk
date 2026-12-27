extends "res://scripts/things/goal.gd"
## The cave uses the standard goal trigger with a still rosette of crystals.

const CaveParts := preload("res://scripts/levels/parts_cave.gd")


func _build_visual() -> void:
	var pieces: Array[Array] = []
	for i in 12:
		var angle := TAU * i / 12.0
		var way := Vector3(cos(angle), 0, sin(angle))
		var color: Color = [CaveParts.CYAN, CaveParts.VIOLET, CaveParts.AMBER][i % 3]
		pieces.append([CaveParts.crystal(way * 2.4, 0.28, 1.18 + 0.35 * (i % 3), color, way * 0.36), &"", Transform3D.IDENTITY])
	pieces.append([CaveParts.crystal(Vector3.ZERO, 0.64, 2.55, CaveParts.CYAN, Vector3.ZERO), &"", Transform3D.IDENTITY])
	var ring := MeshInstance3D.new()
	ring.name = "CrystalRing"
	ring.mesh = CaveParts.lit_mesh(pieces)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _process(_delta: float) -> void:
	pass


func _on_body_entered(_body: Node3D) -> void:
	if Game.is_playing() and Game.friends_rescued >= Game.friends_needed:
		Sfx.play(&"win")
		Haptics.tap(&"goal")
		Game.complete_level()
