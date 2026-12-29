extends "res://tests/z_close_save.gd"

func exercise() -> void:
	check(ProjectSettings.get_setting("pofuduk/ads_mode", "") == "off", "development copy starts with ads off")
	check(Ads.mode() == "off" and Ads.backend == null and not Ads.can_break(), "no available fullscreen at startup")
	check(ProjectSettings.get_setting("pofuduk/relay_address", "") == "", "development copy has no relay")
	var hud := preload("res://scripts/hud.gd").new()
	add_child(hud)
	check(hud.title_room_button == null and hud.pause_room_button == null, "room entries hidden without configured relay")
	hud.free()
