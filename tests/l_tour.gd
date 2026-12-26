extends "res://tests/b_tour.gd"
## Picture tour of "Kar Tepeleri" (see tests/b_tour.gd).

const SNOW_VIEWS: Array[Array] = [
	[Vector3(50, 50, 30), Vector3(-10, 8, -70)],
	[Vector3(-80, 30, -20), Vector3(-30, 5, -60)],
	[Vector3(-17, 7.5, -37), Vector3(-23, 2.4, -52)],
	[Vector3(-30, 6, -34), Vector3(-37, 0, -44)],
	[Vector3(-62, 12, -30), Vector3(-50, 5, -42)],
	[Vector3(-53, 7.5, -73), Vector3(-51, 5.6, -86)],
	[Vector3(-28, 20, -112), Vector3(-17, 13, -103)],
	[Vector3(-14, 7, -20), Vector3(-10, 1.5, -34)],
	[Vector3(40, 34, -160), Vector3(30, 28, -149)],
	[Vector3(44, 50, -120), Vector3(21, 36, -143)],
	[Vector3(-16, 9, 14), Vector3(-2, 1, -4)],
]


func level_id() -> String:
	return "snow"


func side_views() -> Array[Array]:
	return SNOW_VIEWS
