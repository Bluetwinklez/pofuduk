extends "res://tests/d_tour.gd"
## Camera tour of "Bulut Şatosu". See tests/d_tour.gd for how to run it.


func level_id() -> String:
	return "sky"


func high_views() -> Array[Array]:
	return [
		["above_a", Vector3(-34, 34, 22), Vector3(12, 2, -38)],
		["above_b", Vector3(84, 42, -36), Vector3(26, 8, -76)],
		["above_c", Vector3(-34, 48, -84), Vector3(4, 14, -140)],
	]


func prepare() -> void:
	for i in 3:
		Game.rescue_friend()
