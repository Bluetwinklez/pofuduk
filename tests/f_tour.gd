extends "res://tests/d_tour.gd"
## Camera tour of "Mantar Ormanı", see tests/d_tour.gd.


func level_id() -> String:
	return "forest"


func high_views() -> Array[Array]:
	return [
		["above_a", Vector3(-30, 36, 18), Vector3(18, 2, -40)],
		["above_b", Vector3(80, 44, -30), Vector3(26, 6, -80)],
		["above_c", Vector3(-46, 56, -100), Vector3(-4, 16, -152)],
	]


func prepare() -> void:
	for node in level.get_children():
		if node.name.begins_with("Grow"):
			node.grow(0.0)
	level.get_node("Exit").set_closed(false)
