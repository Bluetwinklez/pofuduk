extends StyleBox
## A face without lines: rounded, with a soft shadow. All of it is pieces of the one picture of
## the menus (ui_atlas.gd), so that faces and icons can share a draw call.

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

var bg_color := Color.WHITE
var radius := Tokens.RADIUS_PAPER
var shrink := Vector2.ZERO  ## painted this much inside the place a finger may touch


func _draw(item: RID, rect: Rect2) -> void:
	var face := rect.grow_individual(-shrink.x, -shrink.y, -shrink.x, -shrink.y)
	var round_by := minf(radius, minf(face.size.x, face.size.y) * 0.5)
	Atlas.shadow(item, face, round_by)
	Atlas.box(item, face, round_by, bg_color)
