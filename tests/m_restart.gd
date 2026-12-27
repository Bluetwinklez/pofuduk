extends Node
## Runs main.tscn as the current scene, then checks that "restart" reloads into a clean run.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	# The test collects coins: put the player's own save back at the end.
	var saved: Dictionary = Game.save.duplicate(true)
	Game.save.level = "meadow"
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.change_scene_to_file("res://main.tscn")
	for i in 30:
		await tree.physics_frame
	Game.start_level()
	Game.add_coins(5)
	Game.damage(1)
	for i in 10:
		await tree.physics_frame
	print("before: coins ", Game.coins, " hearts ", Game.hearts, " friends_total ", Game.friends_total)
	Game.set_paused(true)
	Game.restart_level()
	for i in 40:
		await tree.physics_frame
	var ok: bool = Game.coins == 0 and Game.hearts == 3 and Game.friends_total == 5 \
			and Game.state == Game.State.PLAYING and not tree.paused and is_instance_valid(Game.player) \
			and tree.get_nodes_in_group("player").size() == 1
	print("after: coins ", Game.coins, " hearts ", Game.hearts, " friends_total ", Game.friends_total,
			" state ", Game.state, " paused ", tree.paused, " players ", tree.get_nodes_in_group("player").size())
	print("RESULT restart: ", "ok" if ok else "FAIL")
	Game.save = saved
	Game._save()
	tree.quit()
