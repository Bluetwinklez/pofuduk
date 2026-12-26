extends Control
## A little chick in the middle of a dance (things/dance_list.gd), for buttons and stickers.

const CREAM := Color("fff8df")
const INK := Color("23305c")
const BEAK := Color("ff9a2e")

var id := ""
var locked := false
var tint := CREAM


func _init(the_id := "") -> void:
	id = the_id
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	paint(self, id, size * 0.5, minf(size.x, size.y), Color(tint, 0.45) if locked else tint)


## `side` is the edge of the square it is drawn into.
static func paint(on: CanvasItem, dance: String, centre: Vector2, side: float, color: Color) -> void:
	var u := side / 100.0
	var at := func(x: float, y: float) -> Vector2: return centre + Vector2(x, y) * u
	var tilt := 0.0
	var lift := 0.0
	var hand_l := Vector2(-26, 20)
	var hand_r := Vector2(26, 20)
	var foot_l := Vector2(-11, 42)
	var foot_r := Vector2(11, 42)
	var marks: Array[Array] = []  # arcs: centre, radius, from, to
	match dance:
		"wave":
			hand_r = Vector2(33, -10)
			marks = [[Vector2(33, -10), 13.0, -1.5, 0.2], [Vector2(33, -10), 13.0, 1.7, 3.2]]
		"hop":
			lift = -11.0
			hand_l = Vector2(-31, 4)
			hand_r = Vector2(31, 4)
			foot_l = Vector2(-13, 31)
			foot_r = Vector2(13, 31)
		"twirl":
			hand_l = Vector2(-31, 6)
			hand_r = Vector2(31, 6)
			marks = [[Vector2(0, 24), 40.0, 0.25, 1.3], [Vector2(0, 24), 40.0, 1.85, 2.9]]
		"sit":
			lift = 9.0
			foot_l = Vector2(-28, 41)
			foot_r = Vector2(28, 41)
			hand_l = Vector2(-20, 36)
			hand_r = Vector2(20, 36)
		"wiggle":
			tilt = 0.24
			hand_l = Vector2(-27, 14)
			hand_r = Vector2(29, 10)
			marks = [[Vector2(-6, 20), 32.0, 2.5, 3.6], [Vector2(6, 20), 32.0, -0.5, 0.6]]
		"cheer":
			lift = -2.0
			hand_l = Vector2(-34, -20)
			hand_r = Vector2(34, -18)
		"":
			pass
	var body: Vector2 = at.call(0.0, 18.0 + lift)
	var head: Vector2 = at.call(28.0 * tilt, -14.0 + lift)
	var limb := 9.0 * u
	for pair: Array in [[Vector2(-9, 12 + lift), hand_l], [Vector2(9, 12 + lift), hand_r], [Vector2(-8, 28 + lift), foot_l], [Vector2(8, 28 + lift), foot_r]]:
		var from: Vector2 = at.call(pair[0].x, pair[0].y)
		var to: Vector2 = at.call(pair[1].x, pair[1].y)
		on.draw_line(from, to, color, limb, true)
		on.draw_circle(to, limb * 0.62, color, true, -1.0, true)
	on.draw_circle(body, 17.0 * u, color, true, -1.0, true)
	# A tuft of three feathers and no ears.
	for tip: Vector2 in [Vector2(-9, -30), Vector2(0, -34), Vector2(9, -30)]:
		on.draw_line(head + Vector2(0, -18) * u, head + tip * u, color, 5.0 * u, true)
		on.draw_circle(head + tip * u, 2.5 * u, color, true, -1.0, true)
	on.draw_circle(head, 22.0 * u, color, true, -1.0, true)
	var ink := Color(INK, color.a)
	for eye: float in [-1.0, 1.0]:
		on.draw_circle(head + Vector2(eye * 8.0, -1.0) * u, 3.0 * u, ink, true, -1.0, true)
	var beak := PackedVector2Array([head + Vector2(-7, 4) * u, head + Vector2(7, 4) * u, head + Vector2(0, 13) * u])
	on.draw_colored_polygon(beak, Color(BEAK, color.a))
	for mark in marks:
		on.draw_arc(at.call(mark[0].x, mark[0].y), float(mark[1]) * u, mark[2], mark[3], 10, color, 4.5 * u, true)
	if dance == "cheer":
		# A music note above the raised wing: on the button it says "dance" at a glance.
		on.draw_circle(at.call(33.0, -33.0), 6.0 * u, color, true, -1.0, true)
		on.draw_line(at.call(37.5, -33.0), at.call(37.5, -50.0), color, 3.5 * u, true)
		on.draw_line(at.call(37.5, -49.0), at.call(47.0, -43.0), color, 4.5 * u, true)
