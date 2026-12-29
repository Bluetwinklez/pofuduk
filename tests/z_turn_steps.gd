extends "res://tests/z_close_save.gd"

func exercise() -> void:
	var rig := preload("res://scripts/camera_rig.gd").new()
	add_child(rig)
	Game.state = Game.State.PLAYING
	rig.pitch = -0.4
	var neutral := rig.pitch
	Game.look_input.emit(Vector2(10, 10))
	var horizontal := rig.yaw
	var vertical := rig.pitch - neutral
	check(absf(horizontal) > 0.001 and absf(vertical) > 0.001, "baseline drag turns both axes")
	for x in range(2, 11):
		Game.set_setting("sensitivity", x / 5.0)
		for y in range(5, 16):
			Game.set_setting("sensitivity_y", y / 10.0)
			rig.yaw = 0
			rig.pitch = neutral
			Game.look_input.emit(Vector2(10, 10))
			check(is_equal_approx(rig.yaw, horizontal * x / 5.0) and is_equal_approx(rig.pitch - neutral, vertical * x * y / 50.0), "turn at %d/%d" % [x, y])
	Game.set_setting("sensitivity_y", 1.0)
	Game.set_setting("sensitivity", 1.0)
	for flip_x: bool in [false, true]:
		for flip_y: bool in [false, true]:
			Game.set_setting("invert_x", flip_x)
			Game.set_setting("invert_y", flip_y)
			rig.yaw = 0
			rig.pitch = neutral
			Game.look_input.emit(Vector2(10, 10))
			check(is_equal_approx(rig.yaw, -horizontal if flip_x else horizontal) and is_equal_approx(rig.pitch - neutral, -vertical if flip_y else vertical), "independent look directions")
	Game.set_setting("invert_x", false)
	Game.set_setting("invert_y", false)
	for step in range(2, 11):
		Game.set_setting("pad_sensitivity", step / 5.0)
		rig.yaw = 0
		Game.look_input.emit(Vector2.RIGHT * 10 * Native.stick_pace(1.0))
		check(is_equal_approx(rig.yaw, horizontal * step / 5.0), "stick gain step %d" % step)
	rig.free()
