extends Node
## Smoke test of the shared state: run with  godot --headless --path . res://tests/m_boot.tscn

func _ready() -> void:
	var ok := Game.CHARACTERS.size() == 6 and InputMap.has_action("roll")
	Game.reset_run()
	Game.start_level()
	Game.add_coins(3)
	Game.cycle_character(1)
	ok = ok and Game.coins == 3 and Game.is_playing() and Game.character_id() != ""
	Game.set_character("chick")
	print("boot ok" if ok else "boot FAILED")
	get_tree().quit(0 if ok else 1)
