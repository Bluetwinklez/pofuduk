extends Node
## Startup flow and one warm-up from the title to the village.

const Hub := preload("res://scripts/levels/level_hub.gd")
const Hud := preload("res://scripts/hud.gd")
const MainScene := preload("res://main.tscn")
const Perf := preload("res://scripts/perf.gd")
const Rig := preload("res://scripts/camera_rig.gd")
const WARM_WAIT_FRAMES := 120

var _fails := 0
var _warmed := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var saved := Game.save.duplicate(true)
	Game.save.level = String(Game.LEVELS[1].id)
	Game.save.character = "chick"
	Game.save.auto_quality = false
	Game.save.hub_seen = true
	var main := MainScene.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	tree.root.add_child(main)
	tree.current_scene = main
	var level := main.get_node_or_null("Level") as Hub
	var hud := main.get_node_or_null("Hud") as Hud
	var perf := main.get_node_or_null("Perf") as Perf
	var rig := main.get_node_or_null("CameraRig") as Rig
	var player := Game.player as CharacterBody3D
	var setup := level != null and hud != null and perf != null and rig != null and player != null
	_check(setup, "opening world, player, camera, HUD and performance helper are ready")
	if not setup:
		_finish(saved)
		return
	var play_camera := rig.camera
	perf.warmed.connect(_on_warmed)

	_check(not level.visible and Game.title_village == level, "saved level opens on the title with the village hidden")
	_check(hud.play_button.is_visible_in_tree() and hud.title_hub_button.is_visible_in_tree()
			and get_viewport().get_camera_3d() != play_camera, "title uses its own camera")
	var expected: String = Game.LEVELS[2].id
	hud.level_next_button.pressed.emit()
	await tree.process_frame
	var same_scene := is_instance_valid(main) and tree.current_scene == main
	_check(same_scene, "selection keeps the title scene")
	if not same_scene:
		_finish(saved)
		return
	_check(Game.level_id() == expected and hud.level_label.text == Game.level_name(expected), "title arrow changes the saved selection and card")
	_check(Game.state == Game.State.TITLE and main.get_node_or_null("Level") == level, "selection keeps the prepared world")

	for i in WARM_WAIT_FRAMES:
		if _warmed > 0:
			break
		await tree.process_frame
	_check(_warmed == 1, "one title warm-up completes")
	# A real player looks at the title for a while.
	for i in 60:
		await tree.process_frame
	var spawn := Game.checkpoint
	if is_instance_valid(player):
		player.global_position += Vector3(2.0, 0.0, 0.0)
		player.velocity = Vector3.RIGHT
	hud.title_hub_button.pressed.emit()
	_check(is_instance_valid(player) and Game.player == player and player.global_transform.is_equal_approx(spawn)
			and player.velocity.is_zero_approx(), "Koy places the same player at the village spawn")
	_check(Game.in_hub and Game.is_playing() and is_instance_valid(level) and level.visible
			and main.get_node_or_null("Level") == level, "Koy reveals the prepared village")
	_check(get_viewport().get_camera_3d() == play_camera and not hud.title_screen.visible
			and hud.touch.visible and not hud.run_row.is_visible_in_tree(), "play camera and village controls take over")
	await tree.process_frame
	await tree.process_frame
	var seen := -play_camera.global_basis.z
	var ahead := -player.global_basis.z
	_check(Vector2(seen.x, seen.z).normalized().dot(Vector2(ahead.x, ahead.z).normalized()) > 0.9,
			"the play camera starts behind the animal, not at its front")
	for i in Perf.WARM_FRAMES + 3:
		await tree.process_frame
	same_scene = is_instance_valid(main) and tree.current_scene == main
	_check(same_scene, "Koy keeps the title scene")
	if not same_scene:
		_finish(saved)
		return
	_check(_warmed == 1 and main.get_node_or_null("Perf") == perf and main.get_node_or_null("TitleScene") == null,
			"Koy keeps the performance helper without warming again and releases the picture")
	_check(Game.level_id() == expected and is_zero_approx(Game.time), "the selected level is kept and the village has no clock")
	var elapsed := Game.boot_elapsed()
	_check(elapsed.x >= 0 and elapsed.y >= 0, "title and playable frame times are available")
	Game.set_paused(true)
	_check(hud.pause_menu_button.is_visible_in_tree() and not hud.restart_button.is_visible_in_tree(),
			"pause shows the village actions")
	Game.set_paused(false)
	_finish(saved)


func _finish(saved: Dictionary) -> void:
	Game.save = saved
	Game._save()
	print("RESULT boot time: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_warmed() -> void:
	_warmed += 1


func _check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ", label)
	if not ok:
		_fails += 1
