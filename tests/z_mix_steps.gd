extends "res://tests/z_close_save.gd"

func exercise() -> void:
	for i in 11:
		var fraction := i / 10.0
		Game.set_setting("master", 1.0)
		Game.set_setting("sound", fraction)
		Game.set_setting("music", 1.0 - fraction)
		Game.set_setting("ui_sound", fraction)
		check(is_equal_approx(Sfx.sound_volume, fraction) and is_equal_approx(Sfx.music_volume, 1.0 - fraction) and is_equal_approx(Sfx.ui_volume, fraction), "independent gains at step %d" % i)
		Game.set_setting("master", fraction)
		check(is_equal_approx(Sfx.sound_volume, fraction * fraction) and is_equal_approx(Sfx.music_volume, fraction * (1.0 - fraction)), "master gain at step %d" % i)
	var sun := DirectionalLight3D.new()
	sun.add_to_group("sun")
	add_child(sun)
	var scales: Array[float] = []
	for quality in 3:
		Game.set_setting("quality", quality)
		scales.append(get_viewport().scaling_3d_scale)
		for enabled: bool in [true, false]:
			Game.set_setting("shadows", enabled)
			check(sun.shadow_enabled == (enabled and quality > 0), "sun at %d/%s" % [quality, enabled])
	check(scales[0] < scales[1] and scales[1] < scales[2], "three increasing render scales")
	sun.free()
