extends Control
## Small, static island portraits drawn in the map's shared art space.

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Art := preload("res://scripts/ui/menu_art.gd")

var level_id := ""
var portrait_only := false
var stars := 0
var locked := false


func _draw() -> void:
	var sprite: Texture2D = Art.ISLANDS.get(level_id)
	if sprite:
		var area := size if portrait_only else Vector2(size.x - 20, 111)
		var ratio := minf(area.x / sprite.get_width(), area.y / sprite.get_height())
		var extent := sprite.get_size() * ratio
		var centre := size * 0.5 if portrait_only else Vector2(size.x * 0.5, 65)
		draw_texture_rect(sprite, Rect2(centre - extent * 0.5, extent), false)
	else:
		_draw_land()
	if portrait_only:
		return
	var x := size.x * 0.5
	if locked:
		Atlas.icon(self, &"lock", Vector2(x, size.y - 25), 28.0)
	else:
		for i in 3:
			Atlas.icon(self, &"star" if stars & (1 << i) != 0 else &"star_off", Vector2(x + (i - 1) * 31, size.y - 25), 26.0)


func _draw_land() -> void:
	var ground := Color("9bbb56")
	var cliff := Color("735667")
	match level_id:
		"snow":
			ground = Color("e9f8ff")
			cliff = Color("58698a")
		"desert":
			ground = Color("ebbd73")
			cliff = Color("a76749")
		"sky":
			ground = Color("d9ecff")
			cliff = Color("857cab")
		"lantern":
			ground = Color("75b78c")
			cliff = Color("4b6879")
	if level_id.contains("cave") or level_id.contains("crystal"):
		ground = Color("9184bb")
	if level_id.contains("volcano") or level_id.contains("palm"):
		ground = Color("f3ca83")

	var scale_by := minf(size.x / 204.0, size.y / 100.0) if portrait_only else 1.0
	var centre := size * 0.5 + Vector2(0, 11 * scale_by) if portrait_only else Vector2(size.x * 0.5, 84)
	draw_set_transform(centre, 0, Vector2.ONE * scale_by)
	var item := get_canvas_item()
	Atlas.box(item, Rect2(-102, -61, 204, 99), 18.0, Color("a6d7e4"))
	Atlas.box(item, Rect2(-90, -48, 42, 10), 5.0, Color("d7eef1"))
	Atlas.box(item, Rect2(56, -40, 32, 10), 5.0, Color("d7eef1"))
	_poly([-79, 1, -38, -20, 45, -18, 80, 3, 57, 25, 9, 35, -37, 30], cliff)
	_poly([-79, 1, -25, 9, 9, 35, -37, 30], cliff.darkened(0.18))
	_poly([9, 35, 29, 10, 80, 3, 57, 25], cliff.lightened(0.14))
	_poly([-79, 1, -38, -20, 45, -18, 80, 3, 29, 14, -25, 13], ground)
	_poly([-25, 13, -4, 3, 53, -7, 80, 3, 29, 14], ground.lightened(0.16))
	match level_id:
		"meadow":
			_tree(Vector2(-48, -7), 0.76, false)
			_poly([-25, -7, -25, -37, 9, -37, 9, -6], Color("f9d294"))
			_poly([-33, -34, -9, -55, 17, -35, -7, -29], Color("ae5144"))
			_poly([-13, -7, -13, -22, -4, -25, 2, -20, 2, -7], Color("815b52"))
			_poly([21, 10, 2, 4, -8, -5, 2, -6, 14, 1, 41, 6], Color("fae3a8"))
			_tree(Vector2(48, -6), 0.53, false)
		"snow":
			_tree(Vector2(-44, -3), 0.82, true)
			_tree(Vector2(6, -10), 1.15, true)
			_tree(Vector2(51, -3), 0.67, true)
		"forest":
			_mushroom(Vector2(-33, -2), 0.75)
			_mushroom(Vector2(11, -7), 1.18)
			_mushroom(Vector2(54, 1), 0.55)
		"desert":
			_poly([-38, 0, -36, -33, -28, -48, 16, -49, 35, -31, 35, 0, 20, 2, 18, -24,
					8, -35, -20, -34, -23, -23, -23, 2], Color("b67a4e"))
			_poly([-36, -33, -28, -48, 16, -49, 35, -31, 18, -24, 8, -35, -20, -34, -23, -23], Color("ffda91"))
			_poly([35, 2, 51, -10, 66, -5, 65, 0, 48, 6], Color("b8855c"))
		"sky":
			_poly([-32, -7, -32, -39, -7, -39, -7, -24, 6, -24, 6, -42, 35, -42, 35, -8, 18, 2], Color("fde2a7"))
			_poly([-36, -39, -19, -56, -3, -38], Color("8965ad"))
			_poly([2, -41, 17, -59, 39, -42], Color("9973bf"))
			Atlas.box(item, Rect2(10, -17, 12, 17), 6.0, Color("9f735c"))
			Atlas.box(item, Rect2(-66, -11, 39, 14), 7.0, Color("f3f7ff"))
			Atlas.box(item, Rect2(37, -6, 36, 15), 7.0, Color("f3f7ff"))
		"lantern":
			_tree(Vector2(-43, -7), 0.94, false)
			_lantern(Vector2(-13, 0), 0.85)
			_lantern(Vector2(35, 0), 1.05)
		_:
			_frontier()
	draw_set_transform(Vector2.ZERO)


func _frontier() -> void:
	if level_id.contains("volcano") or level_id.contains("palm"):
		_poly([-58, 5, -26, -47, -5, -53, 13, -43, 41, 3, 8, 9], Color("a26c6a"))
		_poly([-26, -47, -5, -53, 13, -43, 5, -35, -15, -36], Color("ee7e43"))
		_poly([5, -35, 13, -43, 41, 3, 8, 9], Color("8d575d"))
		_poly([34, 5, 43, -26, 49, -27, 43, 5], Color("885b50"))
		_poly([43, -28, 22, -37, 32, -43, 47, -37, 60, -43, 70, -38, 53, -26, 66, -20, 57, -16, 47, -25], Color("4e926e"))
	else:
		_poly([-58, 2, -47, -32, -19, -53, 20, -51, 43, -32, 56, 1], Color("59627f"))
		_poly([-36, 2, -29, -26, -9, -39, 13, -35, 29, -24, 34, 4], Color("284658"))
		_poly([-22, 4, -23, -11, -11, -23, -5, -9, -9, 5], Color("6cdade"))
		_poly([-11, -23, -5, -9, -9, 5, -16, 5, -16, -9], Color("3baecc"))
		_poly([14, 4, 16, -14, 26, -24, 32, -10, 28, 5], Color("b89adf"))


func _tree(at: Vector2, scale_by: float, snowy: bool) -> void:
	_poly([-4, -15, 3, -15, 4, 2, -4, 3], Color("8b675a"), at, scale_by)
	var leaf := Color("4d9064") if not snowy else Color("699c9a")
	_poly([-21, -11, -15, -34, 0, -47, 17, -35, 22, -13, 5, -8], leaf, at, scale_by)
	_poly([-15, -34, 0, -47, 17, -35, 11, -28, -6, -26], Color("e6f8ff") if snowy else leaf.lightened(0.22), at, scale_by)


func _mushroom(at: Vector2, scale_by: float) -> void:
	_poly([-9, -26, 10, -25, 8, 0, -8, 2], Color("f7d5a0"), at, scale_by)
	_poly([-25, -23, -17, -40, -2, -47, 15, -42, 27, -24, 5, -17], Color("c95558"), at, scale_by)
	draw_circle(at + Vector2(0, -37) * scale_by, 4.8 * scale_by, Color("ffdeb2"), true, -1.0, true)
	draw_circle(at + Vector2(13, -30) * scale_by, 3.2 * scale_by, Color("ffdeb2"), true, -1.0, true)


func _lantern(at: Vector2, scale_by: float) -> void:
	_poly([-17, 1, -13, -32, 13, -32, 17, 1], Color("97594d"), at, scale_by)
	_poly([-9, -4, -8, -27, 8, -27, 9, -4], Color("ffe68e"), at, scale_by)
	_poly([-20, -30, 0, -45, 20, -30, 12, -27, -12, -27], Color("684658"), at, scale_by)


func _poly(coords: Array, color: Color, at := Vector2.ZERO, scale_by := 1.0) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(at + Vector2(float(coords[i]), float(coords[i + 1])) * scale_by)
	draw_colored_polygon(points, color)
