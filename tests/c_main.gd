extends Node
## Smoke test: the real scene with the HUD on top, driven by touch events.


func _tap(hud: CanvasLayer, control: Control) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = get_viewport().get_final_transform() * control.get_global_rect().get_center()
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		for i in 3:
			await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	for i in 30:
		await get_tree().physics_frame
	var hud: CanvasLayer = main.get_node("Hud")
	# Oyna leads to the village (tests/h_hub_flow.gd); this starts the level itself.
	Game.start_level()
	print("playing: ", Game.is_playing(), "  ", hud.friends_label.text)
	var start: Vector3 = Game.player.global_position
	var ok := Game.is_playing() and not Game.in_hub
	var tc: Control = hud.touch
	var down := InputEventScreenTouch.new()
	down.position = get_viewport().get_final_transform() * Vector2(220, 470)
	down.pressed = true
	Input.parse_input_event(down)
	var drag := InputEventScreenDrag.new()
	drag.position = get_viewport().get_final_transform() * Vector2(220, 380)
	Input.parse_input_event(drag)
	for i in 40:
		await get_tree().physics_frame
	var distance := start.distance_to(Game.player.global_position)
	ok = ok and distance > 0.1
	print("moved by stick: ", distance)
	var up: InputEventScreenTouch = down.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().physics_frame
	var released := not Input.is_action_pressed("move_forward")
	ok = ok and released
	print("stick released: ", released)
	await _tap(hud, hud.pause_button)
	ok = ok and get_tree().paused
	print("paused: ", get_tree().paused)
	await _tap(hud, hud.resume_button)
	ok = ok and not get_tree().paused and Game.is_playing()
	print("resumed: ", not get_tree().paused, "  music: ", Sfx.music_player.playing)
	print("RESULT main touch: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)
