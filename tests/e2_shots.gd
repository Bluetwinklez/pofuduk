extends Node
## Pictures for the eye: level intro in snow and forest, camera with the back to a wall.
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/e2_shots.tscn

const RigScript := preload("res://scripts/camera_rig.gd")
const OUT := "res://build/feel2/"
## What the level owners are asked to add as `landmark_position`.
const LANDMARKS := {"snow": Vector3(21, 43, -143), "forest": Vector3(-7, 36.4, -202)}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var saved := Game.save.duplicate(true)
	for id: String in ["snow", "forest"]:
		for own: bool in [false, true]:
			Game.save.level = id
			Game.skip_title = true
			Game.in_hub = false
			RigScript.intro_mode = RigScript.Intro.ON
			RigScript._intro_shown = ""
			var main: Node = load("res://main.tscn").instantiate()
			add_child(main)
			var rig: Node3D = main.get_node("CameraRig")
			if own:
				rig._landmark = LANDMARKS[id]
			var label := "%s_%s" % [id, "landmark" if own else "goal"]
			await _frames(12)
			await _shot(label + "_0")
			while rig._intro > 0.5:
				await _frames(1)
			await _shot(label + "_1")
			while rig.is_intro_running():
				await _frames(1)
			await _frames(5)
			await _shot(label + "_2")
			if own and id == "snow":
				var wall := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(10, 6, 1)
				wall.mesh = box
				var body := StaticBody3D.new()
				var node := CollisionShape3D.new()
				node.shape = BoxShape3D.new()
				node.shape.size = box.size
				body.add_child(node)
				body.add_child(wall)
				main.add_child(body)
				body.global_position = Game.player.global_position + Vector3(0, 3, 0.95)
				await _frames(90)
				await _shot("wall")
				print("wall: arm %.2f" % rig._arm)
			main.queue_free()
			await _frames(3)
	Game.save = saved
	Game._save()
	print("RESULT shots: ok")
	get_tree().quit()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + label + ".png")
