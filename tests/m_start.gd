extends Node
## Starts the saved level explicitly from the real title and checks its counters.

func _ready() -> void:
	var saved_level: String = Game.save.level
	Game.save.level = "meadow"
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 30:
		await get_tree().physics_frame
	print("title: coins ", Game.coins, " state ", Game.state, " player ", Game.player.global_position)
	Game.start_level()
	for i in 20:
		await get_tree().physics_frame
	print("after start: coins ", Game.coins, " hearts ", Game.hearts, " player ", Game.player.global_position)
	var ok := Game.is_playing() and not Game.in_hub and Game.friends_total == 5 \
			and Game.coins == 0 and Game.hearts == 3
	Game.save.level = saved_level
	print("RESULT start: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)
