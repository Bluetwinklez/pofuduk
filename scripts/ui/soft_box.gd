extends StyleBox
## A face without lines: rounded, with a soft shadow. All of it is pieces of the one picture of
## the menus (ui_atlas.gd), so that faces and icons can share a draw call.

const Atlas := preload("res://scripts/ui/ui_atlas.gd")

var bg_color := Color.WHITE
var radius := 24.0
var shrink := Vector2.ZERO  ## painted this much inside the place a finger may touch


func _draw(item: RID, rect: Rect2) -> void:
	var face := rect.grow_individual(-shrink.x, -shrink.y, -shrink.x, -shrink.y)
	var round_by := minf(radius, minf(face.size.x, face.size.y) * 0.5)
	for out: float in [7.0, 4.0, 1.5]:
		Atlas.box(item, Rect2(face.position + Vector2(0, 5), face.size).grow(out), round_by + out, Color(0.29, 0.2, 0.33, 0.075))
	Atlas.box(item, face, round_by, bg_color)
