extends Control
## The colour moods and frames of the photo mode, drawn over the picture with a few flat shapes:
## no shader reads the screen, so they cost next to nothing. The same code draws the small samples
## on the buttons.

const LIST: Array[Dictionary] = [
	{"id": ""},
	{"id": "sunny"},
	{"id": "dream"},
	{"id": "night"},
	{"id": "old"},
	{"id": "card"},
	{"id": "party"},
]
## What the picture is multiplied with, upper and lower edge.
const TINTS := {
	"sunny": [Color(1.0, 0.97, 0.84), Color(1.0, 0.89, 0.76)],
	"dream": [Color(0.96, 0.88, 1.0), Color(1.0, 0.86, 0.93)],
	"night": [Color(0.44, 0.50, 0.86), Color(0.56, 0.60, 0.92)],
	"old": [Color(0.96, 0.84, 0.64), Color(0.88, 0.74, 0.54)],
}
const PAPER := Color("fff6e2")
const PARTY: Array[Color] = [Color("ffc93c"), Color("ff7eb6"), Color("7ed0ff"), Color("8ee08a")]

var look := ""
var _tint: Tint


class Tint extends Control:
	func _draw() -> void:
		var tint: Array = TINTS.get(get_parent().look, [])
		if not tint.is_empty():
			var to := size
			draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(to.x, 0), to, Vector2(0, to.y)]),
				PackedColorArray([tint[0], tint[0], tint[1], tint[1]]))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_tint = Tint.new()
	_tint.name = "Tint"
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.show_behind_parent = true
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_tint.material = multiply
	add_child(_tint)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_look(id: String) -> void:
	look = id
	queue_redraw()
	_tint.queue_redraw()


func _draw() -> void:
	var u := minf(size.x, size.y) / 100.0
	match look:
		"sunny":
			var sun := Vector2(size.x, 0)
			for ring: Array in [[78.0, 0.10], [54.0, 0.13], [32.0, 0.20]]:
				draw_circle(sun, ring[0] * u, Color(1.0, 0.95, 0.6, ring[1]), true, -1.0, true)
		"dream":
			_vignette(Color(1, 0.97, 1, 0.75), 26.0 * u)
			for spot: Array in [[0.07, 0.16, 5.0], [0.15, 0.07, 3.0], [0.92, 0.82, 5.0], [0.85, 0.93, 3.0], [0.94, 0.12, 3.6], [0.05, 0.86, 3.6]]:
				_sparkle(Vector2(spot[0], spot[1]) * size, spot[2] * u, Color.WHITE)
		"night":
			_vignette(Color(0.03, 0.04, 0.2, 0.7), 34.0 * u)
			for spot: Array in [[0.06, 0.10, 2.6], [0.17, 0.20, 1.6], [0.28, 0.07, 2.0], [0.44, 0.13, 1.4], [0.61, 0.06, 2.2], [0.75, 0.17, 1.6], [0.95, 0.27, 2.0]]:
				_sparkle(Vector2(spot[0], spot[1]) * size, spot[2] * u, Color("fff2b8"))
			var moon := Vector2(size.x * 0.89, 14.0 * u)
			draw_circle(moon, 6.0 * u, Color("fff2b8"), true, -1.0, true)
		"old":
			_vignette(Color(0.25, 0.13, 0.04, 0.7), 30.0 * u)
			_border(3.2 * u, 3.2 * u, PAPER.darkened(0.08))
		"card":
			_border(4.5 * u, 13.0 * u, PAPER)
			var middle := Vector2(size.x * 0.5, size.y - 6.4 * u)
			for i in 3:
				_paw(middle + Vector2((i - 1) * 16.0 * u, 0), 4.2 * u, [Color("ff9f6b"), Color("6fb7ff"), Color("ffc93c")][i])
		"party":
			_border(4.0 * u, 4.0 * u, Color("5b7be0"))
			var step := 19.0 * u
			var across := maxi(roundi(size.x / step), 2)
			var down := maxi(roundi(size.y / step), 2)
			for i in across + 1:
				for y: float in [0.0, size.y]:
					_star(Vector2(size.x * i / across, y), 6.4 * u, PARTY[(i + int(y > 0.0)) % PARTY.size()])
			for i in range(1, down):
				for x: float in [0.0, size.x]:
					_star(Vector2(x, size.y * i / down), 6.4 * u, PARTY[(i + int(x > 0.0)) % PARTY.size()])


func _border(width: float, low: float, color: Color) -> void:
	draw_rect(Rect2(0, 0, size.x, width), color)
	draw_rect(Rect2(0, size.y - low, size.x, low), color)
	draw_rect(Rect2(0, width, width, size.y - width - low), color)
	draw_rect(Rect2(size.x - width, width, width, size.y - width - low), color)


## Four soft bands from the edges inwards.
func _vignette(color: Color, width: float) -> void:
	var clear := Color(color, 0.0)
	var outer := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var inner := [Vector2(width, width), Vector2(size.x - width, width), size - Vector2(width, width), Vector2(width, size.y - width)]
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), PackedColorArray([color, color, clear, clear]))


func _sparkle(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.UP.rotated(TAU * i / 8.0) * radius * (1.0 if i % 2 == 0 else 0.3))
	draw_colored_polygon(points, color)


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.UP.rotated(TAU * i / 10.0) * radius * (1.0 if i % 2 == 0 else 0.52))
	draw_colored_polygon(points, color)


func _paw(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at + Vector2(0, radius * 0.25), radius * 0.62, color, true, -1.0, true)
	for i in 3:
		draw_circle(at + Vector2((i - 1) * radius * 0.68, -radius * (0.62 if i == 1 else 0.40)), radius * 0.28, color, true, -1.0, true)
