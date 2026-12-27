extends Control
## One sticker of the album (scripts/album.gd): a coloured shape with a white edge and a little
## picture on it, all drawn here. Not won yet: the same shape in blue-grey, or a question mark.

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Icons := preload("res://scripts/icons.gd")
const DanceIcon := preload("res://scripts/ui/dance_icon.gd")

const INK := Color("23305c")
const CREAM := Color("fff8df")
const GOLD := Color("ffc93c")
const SILVER := Color("cfd8e8")
const EMPTY := Color("31406f")
const EMPTY_EDGE := Color("5a6a9e")
const SHADE := Color(0.03, 0.05, 0.12, 0.3)

## Sticker id -> [shape, colour]. Shapes: round, burst, flower, badge.
const LOOKS := {
	"meadow": ["round", Color("8fd6ff")], "friend": ["flower", Color("ff9ebb")], "treasure": ["burst", Color("7ad3c0")],
	"photo": ["badge", Color("ffb35c")], "dance": ["flower", Color("b79bff")],
	"snow": ["round", Color("5f9fe8")], "forest": ["round", Color("6fae6a")], "desert": ["round", Color("ffb765")],
	"sky": ["round", Color("6cc5f5")], "lantern": ["round", Color("4a4a9c")],
	"palm": ["round", Color("18beba")],
	"cave": ["round", Color("554789")],
	"friends_1": ["badge", Color("7ec4ff")], "friends_3": ["flower", Color("ffb35c")], "friends_6": ["burst", Color("ff8aa8")],
	"animals": ["round", Color("8ed08a")], "party": ["burst", Color("6a5fd0")],
	"treasure_4": ["badge", Color("62c3b0")], "treasure_9": ["flower", Color("4aa7d8")], "treasure_18": ["burst", Color("9b7be8")],
	"village_10": ["badge", Color("f28f6b")], "village_20": ["burst", Color("4fb0a0")],
	"silver": ["round", Color("6f8fd8")], "gold": ["flower", Color("e8746b")], "gold_3": ["burst", Color("5b62c9")],
	"coins": ["badge", Color("58b36f")], "boss": ["burst", Color("8a6fd0")],
	"challenge": ["badge", Color("ff8a5c")], "challenge_6": ["round", Color("d86fb0")], "challenge_13": ["burst", Color("e8566a")],
	"challenge_gold": ["flower", Color("5a8fe0")], "goals": ["badge", Color("9ac25a")],
}

var id := ""
var won := false
var secret := false


func _init(the_id := "") -> void:
	id = the_id
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side := minf(size.x, size.y)
	var look: Array = LOOKS.get(id, ["round", GOLD])
	var centre := size * 0.5
	if won:
		draw_colored_polygon(_outline(look[0], centre + Vector2(0, side * 0.025), side * 0.48), SHADE)
		draw_colored_polygon(_outline(look[0], centre, side * 0.47), Color.WHITE)
		draw_colored_polygon(_outline(look[0], centre, side * 0.415), look[1])
		_picture(centre, side / 100.0)
		return
	draw_colored_polygon(_outline(look[0], centre, side * 0.47), EMPTY_EDGE)
	draw_colored_polygon(_outline(look[0], centre, side * 0.435), EMPTY)
	if secret:
		_question(centre, side / 100.0)
	else:
		_picture(centre, side / 100.0)
		draw_colored_polygon(_outline(look[0], centre, side * 0.435), Color(EMPTY, 0.72))


static func _outline(shape: String, centre: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 72:
		var angle := TAU * i / 72.0
		var far := 1.0
		match shape:
			"burst": far = 0.95 + 0.05 * cos(angle * 12.0)
			"flower": far = 0.93 + 0.07 * cos(angle * 6.0)
			"badge": far = minf(1.0, 0.87 / pow(pow(absf(cos(angle)), 5.0) + pow(absf(sin(angle)), 5.0), 0.2))
		points.append(centre + Vector2.from_angle(angle) * radius * far)
	return points


func _question(at: Vector2, u: float) -> void:
	draw_arc(at + Vector2(0, -10) * u, 12.0 * u, -PI, PI * 0.42, 16, EMPTY_EDGE.lightened(0.25), 7.0 * u, true)
	draw_line(at + Vector2(3, 0) * u, at + Vector2(0, 12) * u, EMPTY_EDGE.lightened(0.25), 7.0 * u, true)
	_dot(at + Vector2(0, 23) * u, 4.5 * u, EMPTY_EDGE.lightened(0.25))


func _dot(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at, radius, color, true, -1.0, true)


func _oval(at: Vector2, half: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		points.append(at + Vector2.from_angle(TAU * i / 28.0) * half)
	draw_colored_polygon(points, color)


func _shape(at: Vector2, u: float, coords: Array[Vector2], color: Color) -> void:
	var points := PackedVector2Array()
	for point in coords:
		points.append(at + point * u)
	draw_colored_polygon(points, color)


func _icon(icon: StringName, at: Vector2, side: float) -> void:
	Atlas.icon(self, icon, at, side)


## Several of the same, as "x3" in pictures.
func _three(icon: StringName, at: Vector2, u: float, side := 34.0) -> void:
	_icon(icon, at + Vector2(-17, 11) * u, side * u)
	_icon(icon, at + Vector2(17, 11) * u, side * u)
	_icon(icon, at + Vector2(0, -13) * u, side * 1.12 * u)


## `u` is a hundredth of the sticker's side.
func _picture(at: Vector2, u: float) -> void:
	match id:
		"meadow":
			_dot(at + Vector2(15, -17) * u, 8.0 * u, GOLD)
			_ground(at, u, Color("6cbf55"))
			_shape(at, u, [Vector2(-18, 14), Vector2(-14, 14), Vector2(-14, -4), Vector2(-18, -4)], Color("8a5a35"))
			_dot(at + Vector2(-16, -12) * u, 12.0 * u, Color("3f9c4d"))
			_dot(at + Vector2(-19, -15) * u, 5.0 * u, Color("62bb63"))
			_flower(at + Vector2(10, 15) * u, u)
		"snow":
			_ground(at, u, Color("eaf5ff"))
			_dot(at + Vector2(0, 11) * u, 14.0 * u, Color.WHITE)
			_dot(at + Vector2(0, -9) * u, 10.0 * u, Color.WHITE)
			_shape(at, u, [Vector2(-9, -2), Vector2(9, -2), Vector2(9, 3), Vector2(-9, 3)], Color("e8505a"))
			_shape(at, u, [Vector2(0, -10), Vector2(13, -7), Vector2(0, -6)], Color("ff9a3c"))
			for side_of: float in [-1.0, 1.0]:
				_dot(at + Vector2(side_of * 4.0, -12) * u, 1.8 * u, INK)
				_dot(at + Vector2(side_of * 24.0, -16 + side_of * 6.0) * u, 2.6 * u, Color.WHITE)
		"forest":
			_ground(at, u, Color("3f7f4c"))
			_mushroom(at + Vector2(0, 6) * u, u, Color("e8505a"))
		"desert":
			_dot(at + Vector2(17, -17) * u, 9.0 * u, Color("fff0a8"))
			_shape(at, u, [Vector2(-32, 14), Vector2(-7, -22), Vector2(18, 14)], Color("e6a24c"))
			_shape(at, u, [Vector2(-7, -22), Vector2(18, 14), Vector2(2, 14)], Color("bd7a35"))
			_ground(at, u, Color("ffdc94"))
		"sky":
			for tower: float in [-15.0, 0.0, 15.0]:
				var top := -20.0 if tower == 0.0 else -8.0
				_shape(at, u, [Vector2(tower - 7, 14), Vector2(tower - 7, top), Vector2(tower + 7, top), Vector2(tower + 7, 14)], Color("fff3df"))
				_shape(at, u, [Vector2(tower - 9, top), Vector2(tower, top - 13), Vector2(tower + 9, top)], Color("ff8aa8"))
			_cloud(at + Vector2(0, 17) * u, u * 1.15)
		"lantern":
			_dot(at + Vector2(0, 3) * u, 25.0 * u, Color(1.0, 0.8, 0.35, 0.28))
			_shape(at, u, [Vector2(-13, -10), Vector2(13, -10), Vector2(10, 18), Vector2(-10, 18)], Color("ffd76a"))
			_dot(at + Vector2(0, 5) * u, 7.0 * u, Color("fffbe0"))
			_shape(at, u, [Vector2(-16, -9), Vector2(-8, -19), Vector2(8, -19), Vector2(16, -9)], INK)
			_shape(at, u, [Vector2(-13, 17), Vector2(13, 17), Vector2(13, 22), Vector2(-13, 22)], INK)
			draw_arc(at + Vector2(0, -19) * u, 7.0 * u, PI, TAU, 10, INK, 3.0 * u, true)
		"palm":
			_shape(at, u, [Vector2(-23, 17), Vector2(-8, -6), Vector2(7, -6), Vector2(23, 17)], Color("95585a"))
			_oval(at + Vector2(0, -6) * u, Vector2(8, 3) * u, GOLD)
			_shape(at, u, [Vector2(-7, 18), Vector2(-2, -16), Vector2(2, -16), Vector2(1, 18)], Color("774234"))
			for side: float in [-1.0, 1.0]:
				_shape(at, u, [Vector2(0, -16), Vector2(14 * side, -24), Vector2(23 * side, -10), Vector2(8 * side, -14)], Color("8fdb38"))
		"cave":
			_shape(at, u, [Vector2(-20, 16), Vector2(-12, -8), Vector2(0, 2), Vector2(7, 16)], Color("bc9fff"))
			_shape(at, u, [Vector2(-6, 17), Vector2(-9, -9), Vector2(5, -29), Vector2(18, -10), Vector2(14, 17)], Color("68e3ec"))
			_shape(at, u, [Vector2(5, -29), Vector2(5, 11), Vector2(18, -10)], CREAM)
			_shape(at, u, [Vector2(13, 17), Vector2(21, -1), Vector2(27, 8), Vector2(24, 17)], GOLD)
		"friend":
			_icon(&"paw", at + Vector2(-3, 4) * u, 48.0 * u)
			_icon(&"heart", at + Vector2(19, -17) * u, 26.0 * u)
		"friends_1":
			_dot(at + Vector2(0, 7) * u, 15.0 * u, CREAM)
			for side_of: float in [-1.0, 1.0]:
				_oval(at + Vector2(side_of * 7.0, -13) * u, Vector2(4, 11) * u, CREAM)
				_dot(at + Vector2(side_of * 6.0, 4) * u, 2.4 * u, INK)
			draw_arc(at + Vector2(0, 8) * u, 4.0 * u, 0.3, PI - 0.3, 8, INK, 2.0 * u, true)
			for bar: float in [-24.0, 24.0]:
				draw_line(at + Vector2(bar, -20) * u, at + Vector2(bar, 24) * u, GOLD, 4.0 * u, true)
			draw_line(at + Vector2(-27, 25) * u, at + Vector2(27, 25) * u, GOLD, 4.0 * u, true)
		"friends_3":
			_three(&"paw", at, u)
		"friends_6":
			_icon(&"heart", at + Vector2(0, 1) * u, 62.0 * u)
			_icon(&"paw", at + Vector2(0, 0) * u, 28.0 * u)
		"animals":
			var fur: Array[Color] = [Color("ffd638"), Color("ff9138"), Color("fdf5fb"), Color("7ad129"), Color("f56a28"), Color("4a5fa8")]
			for i in 6:
				_face(at + Vector2(-20 + 20 * (i % 3), -10 + 21 * int(i > 2)) * u, 8.8 * u, fur[i])
		"party":
			for burst: Array in [[Vector2(-10, -9), GOLD, 17.0], [Vector2(15, 1), Color("ff8aa8"), 13.0], [Vector2(-6, 18), Color("7fe0d0"), 10.0]]:
				for i in 8:
					var way := Vector2.from_angle(TAU * i / 8.0)
					draw_line(at + (burst[0] + way * float(burst[2]) * 0.4) * u, at + (burst[0] + way * float(burst[2])) * u, burst[1], 3.2 * u, true)
				_dot(at + burst[0] * u, 2.6 * u, Color.WHITE)
		"treasure":
			_icon(&"acorn", at, 60.0 * u)
		"treasure_4":
			_icon(&"acorn", at + Vector2(-9, 7) * u, 40.0 * u)
			_glass(at + Vector2(9, -7) * u, u)
		"treasure_9":
			_three(&"acorn", at, u, 36.0)
		"treasure_18":
			_shape(at, u, [Vector2(-24, 0), Vector2(24, 0), Vector2(21, 24), Vector2(-21, 24)], Color("a8683a"))
			_shape(at, u, [Vector2(-24, 0), Vector2(24, 0), Vector2(24, 6), Vector2(-24, 6)], GOLD)
			_shape(at, u, [Vector2(-5, 3), Vector2(5, 3), Vector2(5, 14), Vector2(-5, 14)], GOLD)
			for spot: float in [-15.0, 15.0, 0.0]:
				_icon(&"acorn", at + Vector2(spot, -10 if spot != 0.0 else -15) * u, 27.0 * u)
		"village_10":
			_shape(at, u, [Vector2(-20, 24), Vector2(-20, 0), Vector2(20, 0), Vector2(20, 24)], CREAM)
			_shape(at, u, [Vector2(-26, 1), Vector2(0, -23), Vector2(26, 1)], Color("d8484f"))
			_icon(&"coin", at + Vector2(0, 11) * u, 24.0 * u)
		"village_20":
			_oval(at, Vector2(29, 18) * u, Color.WHITE)
			_dot(at, 15.0 * u, INK)
			_icon(&"coin", at, 25.0 * u)
		"coins":
			_three(&"coin", at, u, 35.0)
		"silver":
			Icons.medal(self, at, 56.0 * u, SILVER)
		"gold":
			Icons.medal(self, at, 56.0 * u, GOLD)
		"gold_3":
			_shape(at, u, [Vector2(6, -29), Vector2(-17, 5), Vector2(-2, 5), Vector2(-7, 29), Vector2(17, -7), Vector2(2, -7)], GOLD)
		"boss":
			_oval(at + Vector2(0, 11) * u, Vector2(20, 15) * u, Color("4c3a63"))
			_mushroom_cap(at + Vector2(0, -2) * u, u * 1.05, Color("d8484f"))
			for side_of: float in [-1.0, 1.0]:
				_dot(at + Vector2(side_of * 8.0, 10) * u, 5.0 * u, Color.WHITE)
				_dot(at + Vector2(side_of * 7.0, 11) * u, 2.4 * u, INK)
				draw_line(at + Vector2(side_of * 14.0, 3) * u, at + Vector2(side_of * 4.0, 7) * u, INK, 3.0 * u, true)
			draw_arc(at + Vector2(0, 24) * u, 6.0 * u, PI + 0.5, TAU - 0.5, 8, Color.WHITE, 2.4 * u, true)
		"challenge":
			draw_line(at + Vector2(-15, 27) * u, at + Vector2(-15, -26) * u, CREAM, 4.5 * u, true)
			_shape(at, u, [Vector2(-13, -25), Vector2(24, -13), Vector2(-13, 0)], Color("d8364a"))
			_icon(&"star", at + Vector2(-2, -12) * u, 16.0 * u)
		"challenge_6":
			_icon(&"clock", at, 56.0 * u)
		"challenge_13", "challenge_gold":
			_cup(at, u, GOLD)
			if id == "challenge_13":
				_icon(&"star", at + Vector2(0, -8) * u, 22.0 * u)
			else:
				_icon(&"sparkle", at + Vector2(19, -20) * u, 24.0 * u)
		"goals":
			_shape(at, u, [Vector2(-25, -23), Vector2(25, -23), Vector2(25, 12), Vector2(-25, 12)], Color("9b6438"))
			_shape(at, u, [Vector2(-21, -19), Vector2(21, -19), Vector2(21, 8), Vector2(-21, 8)], CREAM)
			for leg: float in [-16.0, 16.0]:
				draw_line(at + Vector2(leg, 12) * u, at + Vector2(leg, 28) * u, Color("9b6438"), 5.0 * u, true)
			draw_polyline(PackedVector2Array([at + Vector2(-11, -6) * u, at + Vector2(-3, 2) * u, at + Vector2(12, -13) * u]), Color("3f9c4d"), 6.0 * u, true)
		"photo":
			_icon(&"camera", at, 58.0 * u)
		"dance":
			DanceIcon.paint(self, "hop", at + Vector2(-11, 2) * u, 50.0 * u, CREAM)
			DanceIcon.paint(self, "cheer", at + Vector2(14, 5) * u, 44.0 * u, Color("ffd9e6"))


## The lower part of a round sticker.
func _ground(at: Vector2, u: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 25:
		var angle := 0.32 + (PI - 0.64) * i / 24.0
		points.append(at + Vector2.from_angle(angle) * 41.0 * u)
	draw_colored_polygon(points, color)


func _cloud(at: Vector2, u: float) -> void:
	for puff: Vector3 in [Vector3(-17, 1, 8), Vector3(-6, -3, 10), Vector3(7, -2, 10), Vector3(18, 2, 7), Vector3(0, 4, 9)]:
		_dot(at + Vector2(puff.x, puff.y) * u, puff.z * u, Color.WHITE)


func _flower(at: Vector2, u: float) -> void:
	for i in 5:
		_dot(at + Vector2.from_angle(TAU * i / 5.0) * 5.0 * u, 3.8 * u, Color("ff8aa8"))
	_dot(at, 3.2 * u, GOLD)


func _mushroom(at: Vector2, u: float, cap: Color) -> void:
	_shape(at, u, [Vector2(-7, -6), Vector2(7, -6), Vector2(9, 17), Vector2(-9, 17)], CREAM)
	_mushroom_cap(at + Vector2(0, -5) * u, u, cap)


func _mushroom_cap(at: Vector2, u: float, cap: Color) -> void:
	var points := PackedVector2Array()
	for i in 21:
		points.append(at + Vector2.from_angle(PI + PI * i / 20.0) * Vector2(25, 23) * u)
	draw_colored_polygon(points, cap)
	for spot: Vector3 in [Vector3(0, -14, 5), Vector3(-14, -6, 3.6), Vector3(14, -7, 4)]:
		_dot(at + Vector2(spot.x, spot.y) * u, spot.z * u, Color.WHITE)


func _face(at: Vector2, radius: float, color: Color) -> void:
	for side_of: float in [-1.0, 1.0]:
		_dot(at + Vector2(side_of * 0.65, -0.8) * radius, radius * 0.38, color.darkened(0.12))
	_dot(at, radius, color)
	for side_of: float in [-1.0, 1.0]:
		_dot(at + Vector2(side_of * 0.4, -0.05) * radius, radius * 0.17, INK)
	draw_arc(at + Vector2(0, 0.2) * radius, radius * 0.25, 0.3, PI - 0.3, 6, INK, radius * 0.13, true)


func _glass(at: Vector2, u: float) -> void:
	draw_line(at + Vector2(9, 9) * u, at + Vector2(20, 20) * u, Color("8a5a35"), 7.0 * u, true)
	_dot(at, 14.0 * u, Color(0.8, 0.95, 1.0, 0.55))
	draw_arc(at, 14.0 * u, 0, TAU, 28, CREAM, 4.0 * u, true)


func _cup(at: Vector2, u: float, color: Color) -> void:
	for side_of: float in [-1.0, 1.0]:
		draw_arc(at + Vector2(side_of * 17.0, -10) * u, 8.0 * u, 0, TAU, 16, color.darkened(0.15), 4.0 * u, true)
	_shape(at, u, [Vector2(-18, -23), Vector2(18, -23), Vector2(14, 0), Vector2(5, 8), Vector2(5, 17), Vector2(-5, 17), Vector2(-5, 8), Vector2(-14, 0)], color)
	_shape(at, u, [Vector2(-14, 17), Vector2(14, 17), Vector2(14, 24), Vector2(-14, 24)], Color("8a5a35"))
