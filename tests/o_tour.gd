extends "res://tests/d_tour.gd"
## Camera tour of "Fener Vadisi". See tests/d_tour.gd for how to run it.


func level_id() -> String:
	return "lantern"


func high_views() -> Array[Array]:
	return [
		["above_a", Vector3(-34, 34, 22), Vector3(12, 2, -38)],
		["above_b", Vector3(84, 42, -36), Vector3(26, 8, -76)],
		["above_c", Vector3(-34, 48, -84), Vector3(4, 14, -140)],
	]


func prepare() -> void:
	for i in 3:
		Game.rescue_friend()
	# With "out" after the folder the lanterns are out in every picture but the first.
	if "out" in OS.get_cmdline_user_args():
		level.field.switch(0)
