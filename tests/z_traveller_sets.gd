extends "res://tests/z_close_save.gd"

const Extras := preload("res://scripts/extras.gd")
const SETS := [
	["forest_hood", "", "trail_wrap", "forest_pack"],
	["explorer", "", "survey_tie", "survey_satchel"],
	["work_helmet", "", "signal_collar", "tool_pack"],
	["beanie", "aviator", "ridge_collar", "ridge_pack"],
	["rune_hood", "", "star_pendant", "scroll_pack"]
]

func exercise() -> void:
	var development := Game.everything_open
	Game.everything_open = true
	for pieces: Array in SETS:
		check(pieces in Extras.LOOKS, "surprise offers set with " + str(pieces[2]))
		var outfit: Dictionary = {}
		for i in Game.WEAR_SLOTS.size():
			outfit[Game.WEAR_SLOTS[i]] = pieces[i]
		for entry: Dictionary in Game.CHARACTERS:
			Game.apply_outfit(entry.id, outfit)
			check(Game.worn() == outfit and Game.character_id() == entry.id, "%s wears %s" % [entry.id, pieces[2]])
		Extras.save_preset(0)
		Game.clear_wear()
		check(Extras.wear_preset(0) and Game.worn() == outfit, "preset restores " + str(pieces[2]))
	Game.everything_open = development
