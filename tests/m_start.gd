extends Node
## Starts the real game and reports the counters right after the level begins.

func _ready() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 30:
		await get_tree().physics_frame
	print("title: coins ", Game.coins, " state ", Game.state, " player ", Game.player.global_position)
	Game.start_level()
	for i in 20:
		await get_tree().physics_frame
	print("after start: coins ", Game.coins, " hearts ", Game.hearts, " player ", Game.player.global_position)
	get_tree().quit()
