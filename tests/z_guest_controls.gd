extends "res://tests/z_close_save.gd"

const World := preload("res://scripts/net/room_world.gd")
const Client := preload("res://scripts/net/net.gd")
const Flow := preload("res://scripts/net/room_flow.gd")
const Remote := preload("res://scripts/things/remote_player.gd")

func exercise() -> void:
	var names: Dictionary = {}
	for i in 20:
		Game.set_setting("room_name", i)
		names[Game.room_display_name()] = true
	check(names.size() == 20 and not names.has(""), "twenty distinct displayed room names")
	var world := World.new()
	var level := Node3D.new()
	add_child(level)
	world.level = level
	add_child(world)
	var client := Client.new()
	var flow := Flow.new()
	world.client = client
	world.flow = flow
	client.state = Client.State.IN_ROOM
	flow.scene_place = "cave"
	client.room.place = "cave"
	flow.loaded_pc = client.room.pc
	client.room._accept_player({"slot":1,"seq":0,"cut":true,"place":Vector3.ZERO,"pose":0,"yaw":0.0})
	var view := Camera3D.new()
	add_child(view)
	view.position = Vector3(0, 1, 5)
	view.make_current()
	var guest := Remote.new()
	world.add_child(guest)
	world.guests[1] = guest
	world._prepared[1] = -1
	world._whole_headroom = 700
	for species in 14:
		check(guest.set_appearance(species), "appearance %d" % species)
		for enabled: bool in [true, false]:
			Game.set_setting("room_players", enabled)
			world._present(0.016)
			check(guest.is_visible_in_tree() == enabled, "guest visibility %d/%s" % [species, enabled])
	Game.set_setting("room_players", true)
	Game.set_setting("room_emotes", true)
	world._emote(1, 6)
	for enabled: bool in [true, false]:
		Game.set_setting("room_emotes", enabled)
		world._present(0.016)
		var material := guest.material_override as ShaderMaterial
		check(int(material.get_shader_parameter("face_emote")) == (6 if enabled else -1), "guest face emote %s" % enabled)
	world.free()
	view.free()
	level.free()
	flow.free()
	client.free()
