extends StyleBox
## The face of buttons, panels and plates: a coloured top on a darker underside, a soft light along
## the upper half and, if wanted, a rim. All of it is one draw call (see ui_atlas.gd).

const Atlas := preload("res://scripts/ui/ui_atlas.gd")

const RIM := 4.0

var face := Color.WHITE
var under := Color(0, 0, 0, 0)
var rim := Color(0, 0, 0, 0)
var shine := 0.0  ## strength of the light on top
var radius := 28.0
var depth := 0.0  ## height of the underside that is seen
var sink := 0.0  ## how far the face has gone down
var inset := 0.0  ## room left free around it


func _draw(item: RID, rect: Rect2) -> void:
	paint(item, rect.grow(-inset), face, under, rim, shine, radius, depth, sink)


static func paint(item: RID, rect: Rect2, top: Color, below: Color, edge: Color, light: float,
		round_by: float, deep: float, sunk := 0.0) -> void:
	rect = rect.grow_side(SIDE_TOP, -sunk)
	if edge.a > 0.0:
		Atlas.box(item, rect, round_by, edge)
		rect = rect.grow(-RIM)
		round_by = maxf(round_by - RIM, 4.0)
	if deep > 0.0:
		Atlas.box(item, rect, round_by, below)
		rect = rect.grow_side(SIDE_BOTTOM, -deep)
	Atlas.box(item, rect, round_by, top)
	if light > 0.0:
		var high := minf(rect.size.y * 0.46, 40.0)
		# Three layers: brightest at the top, without a hard lower edge.
		for share: float in [1.0, 0.8, 0.58]:
			Atlas.box(item, Rect2(rect.position + Vector2(5, 4), Vector2(rect.size.x - 10.0, high * share)),
					minf(round_by - 4.0, high * share * 0.5), Color(1, 1, 1, light * 0.4))


## A button face. The text sits in the middle of the face and goes down with it.
static func key(color: Color, deep: float, sunk := 0.0, side_margin := 18.0, edge := Color(0, 0, 0, 0)) -> StyleBox:
	var out: StyleBox = new()
	out.face = color
	out.under = color.darkened(0.42)
	out.rim = edge
	out.shine = 0.2
	out.depth = deep
	out.sink = sunk
	out.content_margin_left = side_margin
	out.content_margin_right = side_margin
	out.content_margin_top = 6.0 + sunk
	out.content_margin_bottom = 14.0 - sunk
	return out


static func plate(color: Color, round_by: float, edge := Color(0, 0, 0, 0)) -> StyleBox:
	var out: StyleBox = new()
	out.face = color
	out.rim = edge
	out.radius = round_by
	out.content_margin_left = 18.0
	out.content_margin_right = 18.0
	out.content_margin_top = 8.0
	out.content_margin_bottom = 8.0
	return out
