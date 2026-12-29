extends StyleBox
## The two surfaces of the menus (ui_tokens.gd): the paper of a panel, with a soft shadow, and the
## token of a button, a flat face on a darker underside with a light along its upper half. A rim is
## only for what has to be marked. All of it is one draw call (see ui_atlas.gd).

const Atlas := preload("res://scripts/ui/ui_atlas.gd")

const Tokens := preload("res://scripts/ui/ui_tokens.gd")

const RIM := 4.0
const PAPER := Tokens.PAPER
const PAPER_EDGE := Color("e7a64c")
const PAPER_INK := Tokens.INK
const BLUE := Tokens.INK_BLUE
const GREEN := Color("24632e")
const YELLOW := Tokens.GOLD
const RED := Tokens.DANGER
const DISABLED := Tokens.DISABLED
const SHINE := Tokens.HIGHLIGHT

var face := Color.WHITE
var under := Color(0, 0, 0, 0)
var rim := Color(0, 0, 0, 0)
var shine := 0.0  ## strength of the light on top
var radius := Tokens.RADIUS_TOKEN
var depth := 0.0  ## height of the underside that is seen
var sink := 0.0  ## how far the face has gone down
var inset := 0.0  ## room left free around it
var rim_width := RIM
var shadow := false


func _draw(item: RID, rect: Rect2) -> void:
	if shadow:
		Atlas.shadow(item, rect.grow(-inset), radius)
	paint(item, rect.grow(-inset), face, under, rim, shine, radius, depth, sink, rim_width)


static func paint(item: RID, rect: Rect2, top: Color, below: Color, edge: Color, light: float,
		round_by: float, deep: float, sunk := 0.0, edge_width := RIM) -> void:
	rect = rect.grow_side(SIDE_TOP, -sunk)
	if edge.a > 0.0:
		Atlas.box(item, rect, round_by, edge)
		rect = rect.grow(-edge_width)
		round_by = maxf(round_by - edge_width, 4.0)
	if deep > 0.0:
		Atlas.box(item, rect, round_by, below)
		rect = rect.grow_side(SIDE_BOTTOM, -deep)
	Atlas.box(item, rect, round_by, top)
	if light > 0.0:
		var high := minf(rect.size.y * 0.46, 40.0)
		# Three layers: brightest at the top, without a hard lower edge.
		for share: float in [1.0, 0.8, 0.58]:
			Atlas.box(item, Rect2(rect.position + Vector2(5, 4), Vector2(rect.size.x - 10.0, high * share)),
					minf(maxf(round_by - 4.0, 1.0), high * share * 0.5), Color(1, 1, 1, light * 0.4))


static func card(round_by := Tokens.RADIUS_PAPER, margin := 22.0) -> StyleBox:
	var out: StyleBox = plate(PAPER, minf(round_by, Tokens.RADIUS_PAPER))
	out.shadow = true
	out.set_content_margin_all(margin)
	out.set_meta(&"cream_card", true)
	return out


## Link visible buttons in reading order and keep the directional navigation on the page.
static func link_focus(rows: Array) -> void:
	var active: Array[Array] = []
	var ordered: Array[Button] = []
	for row: Array in rows:
		var line := row.filter(func(button: Button) -> bool: return button.visible and not button.disabled)
		if not line.is_empty():
			active.append(line)
			ordered.append_array(line)
	for y in active.size():
		var row: Array = active[y]
		var above: Array = active[posmod(y - 1, active.size())]
		var below: Array = active[(y + 1) % active.size()]
		for x in row.size():
			var button: Button = row[x]
			var i := ordered.find(button)
			button.focus_previous = button.get_path_to(ordered[posmod(i - 1, ordered.size())])
			button.focus_next = button.get_path_to(ordered[(i + 1) % ordered.size()])
			button.focus_neighbor_left = button.get_path_to(row[posmod(x - 1, row.size())])
			button.focus_neighbor_right = button.get_path_to(row[(x + 1) % row.size()])
			button.focus_neighbor_top = button.get_path_to(above[mini(x, above.size() - 1)])
			button.focus_neighbor_bottom = button.get_path_to(below[mini(x, below.size() - 1)])


## A button face. The text sits in the middle of the face and goes down with it.
static func key(color: Color, deep: float, sunk := 0.0, side_margin := 18.0, edge := Color(0, 0, 0, 0)) -> StyleBox:
	var out: StyleBox = new()
	out.face = color
	out.under = color.darkened(0.3)
	out.rim = edge
	out.shine = SHINE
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
