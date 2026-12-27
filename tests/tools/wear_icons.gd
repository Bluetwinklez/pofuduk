extends Node
## Windowed scene. Rebuilds the wardrobe atlas in the stable catalog order.

const PlayerModel := preload("res://scripts/player_model.gd")
const TILE := 96
const COLUMNS := 9
const ROWS := 8
const OUTPUT := "res://textures/wear_icons.png"


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or Game.WEAR.size() != COLUMNS * ROWS:
		push_error("The wear atlas needs a rendering window and a complete 72-piece catalog.")
		get_tree().quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(TILE, TILE)
	view.own_world_3d = true
	# The camera jumps from piece to piece: in between places would cut the pictures.
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var piece := MeshInstance3D.new()
	view.add_child(piece)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 154, 0)
	light.light_energy = 0.70
	view.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.65
	view.add_child(world)
	var atlas: Image = Image.create_empty(TILE * COLUMNS, TILE * ROWS, false, Image.FORMAT_RGBA8)
	for index: int in Game.WEAR.size():
		var entry: Dictionary = Game.WEAR[index]
		var prefix: String = "hat_" if entry.slot == "head" else "acc_"
		piece.mesh = PlayerModel.model(prefix + String(entry.id))
		if piece.mesh == null:
			push_error("Missing wear mesh: %s" % entry.id)
			get_tree().quit(1)
			return
		var bounds: AABB = piece.get_aabb()
		var middle: Vector3 = bounds.get_center()
		var direction: Vector3 = Vector3(0.42, 0.18, 1.0) if entry.slot == "back" else Vector3(0.34, 0.22, -1.0)
		if entry.slot == "face":
			direction = Vector3(0.15, 0.10, -1.0)
		camera.position = middle + direction.normalized() * 2.0
		camera.look_at(middle)
		var screen: AABB = camera.transform.affine_inverse() * bounds
		camera.size = maxf(screen.size.x, screen.size.y) * 1.19
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var tile: Image = view.get_texture().get_image()
		tile.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(tile, Rect2i(0, 0, TILE, TILE), Vector2i(index % COLUMNS, index / COLUMNS) * TILE)
	var result: Error = atlas.save_png(OUTPUT)
	print("RESULT wear icons: %s" % error_string(result))
	get_tree().quit(0 if result == OK else 1)
