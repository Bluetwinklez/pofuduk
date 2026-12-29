extends Node
## Renders the game's own chick model, the base of the app icon and launch pictures (ios/make_icon.py).
## Needs a window: bash build/g.sh --rendering-driver opengl3_angle --quit-after 600 res://tools/render_icon.tscn

const PlayerModel := preload("res://scripts/player_model.gd")


func _ready() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(2048, 2048)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 212, 0)
	sun.light_energy = 0.75
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.82, 0.83, 0.92)
	env.environment.ambient_light_energy = 0.62
	view.add_child(env)
	view.add_child(PlayerModel.build("chick", ""))
	var camera := Camera3D.new()
	camera.fov = 20.0
	view.add_child(camera)
	camera.position = Vector3(0.7, 1.15, -4.6)
	camera.look_at(Vector3(0, 0.62, 0))
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://art/icon_chick.png"))
	print("RESULT render_icon: ok")
	get_tree().quit()
