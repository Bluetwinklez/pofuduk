extends "res://tests/z_close_save.gd"

func exercise() -> void:
	Game.skip_title = false
	Game.in_hub = false
	var main: Node = preload("res://main.tscn").instantiate()
	add_child(main)
	var hud: CanvasLayer = main.get_node("Hud")
	hud.play_button.pressed.emit()
	var waited := 0
	while not Game.is_playing() and waited < 1200:
		await get_tree().process_frame
		waited += 1
	check(Game.is_playing() and Game.in_hub, "Play enters village")
	var worst := 0
	var previous := Time.get_ticks_usec()
	for frame in 600:
		if frame == 10:
			Input.action_press("move_forward")
		if frame == 70:
			Input.action_release("move_forward")
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - previous)
		previous = now
	check(worst <= 100000, "longest of first 600 frames %.1f ms" % (worst / 1000.0))
	print("First 600 frames, worst %.1f ms" % (worst / 1000.0))
	main.free()
