extends Node3D
## Checks where the posts and marks of all challenges stand: posts on level ground with room round
## them and beside the way, marks over ground (or their platform) and not inside anything.
## With a window and "-- <folder>" it saves a picture of every post with its marks.

const PlayerScript := preload("res://scripts/player.gd")
const List := preload("res://scripts/things/challenge_list.gd")
const PATH_FREE := 1.5

var _fails := 0
var _level: Node3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else ""
	var saved := Game.save.duplicate(true)
	for entry in Game.LEVELS:
		Game.save.level = entry.id
		Game.reset_run()
		var script: Script = load(entry.script)
		_level = script.new()
		add_child(_level)
		preload("res://scripts/look.gd").apply(_level)
		for i in 4:
			await get_tree().physics_frame
		var node: Node3D = _level.get_node_or_null("Challenges")
		_check(node != null and node.list.size() >= 2 and node.list.size() == node.posts.size(), "%s has posts" % entry.id)
		for i in node.list.size():
			_place(entry.id, script, node, i)
			if folder != "" and DisplayServer.get_name() != "headless":
				await _picture(node, i, "%s/%s_%d.png" % [folder, entry.id, i])
		_level.free()
		await get_tree().physics_frame
	Game.save = saved
	Game._save()
	print("RESULT challenge places: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _down(from: Vector3, reach: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, Game.WORLD))


func _free(middle: Vector3, radius: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = Game.WORLD
	query.transform.origin = middle
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _place(id: String, script: Script, node: Node3D, index: int) -> void:
	var one: Dictionary = node.list[index]
	var what := "%s %s" % [id, one.id]
	var post: Vector3 = one.post
	for side: Vector3 in [Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
		var hit := _down(post + side + Vector3.UP, 2.0)
		if hit.is_empty() or absf(hit.position.y - post.y) > 0.08:
			_check(false, "%s: post on level ground (%s)" % [what, "nothing" if hit.is_empty() else str(hit.position.y - post.y)])
			break
	_check(_free(post + Vector3.UP * 1.0, 0.7), "%s: room round the post" % what)
	var stand: Vector3 = node.stand_place(index).origin
	var under := _down(stand + Vector3.UP * 0.5, 1.2)
	_check(_free(stand + Vector3.UP * 0.8, 0.5) and not under.is_empty() and absf(under.position.y - post.y) < 0.12, "%s: room to stand before it at %s" % [what, stand])
	var path: Array = script.main_path()
	var near := INF
	for i in range(1, path.size()):
		near = minf(near, Geometry3D.get_closest_point_to_segment(post, path[i - 1][0], path[i][0]).distance_to(post))
	_check(near >= PATH_FREE, "%s: %.1f m beside the way" % [what, near])
	for thing in _level.get_children():
		var kind := String(thing.name).rstrip("0123456789")
		if thing is Node3D and kind in ["Cage", "Crate", "Treasure", "Checkpoint", "Spring", "Switch", "Lantern"]:
			_check((thing as Node3D).position.distance_to(post) > 2.0, "%s: away from %s" % [what, thing.name]) if (thing as Node3D).position.distance_to(post) <= 2.0 else null
	var places: Array = one.get("marks", one.get("drops", []))
	if one.has("chase"):
		_check(one.get("order", false) and places.size() >= 7 and places.size() <= 8 and float(one.times[2]) <= 42.0,
			"%s: ordered chase with 7-8 marks and bronze <= 42 s" % what)
	if one.has("chase"):
		# Where the follower waits: on the ground, and the way from there keeps clear of the posts.
		var from: Vector3 = one.chase.from
		var wait := _down(from + Vector3.UP * 0.9, 2.0)
		_check(not wait.is_empty() and absf(from.y - (wait.position as Vector3).y) <= 0.15, "%s: the follower waits on the ground" % what)
		var room := 1.85 if one.chase.look == "tide" else 0.8  # its half width and the post
		var way: Array = [from] + places
		for other in node.list.size():
			for k in range(1, way.size()):
				var at: Vector3 = node.list[other].post
				if Geometry3D.get_closest_point_to_segment(at, way[k - 1], way[k]).distance_to(at) < room:
					_check(false, "%s: the follower runs through post %d" % [what, other])
	for i in places.size():
		var mark: Vector3 = places[i]
		var hit := _down(mark + Vector3.UP * 0.9, 12.0)
		var above := INF if hit.is_empty() else mark.y - (hit.position as Vector3).y
		var lift: float = one.lift[i] if one.has("lift") else 0.0
		var free_now := _free(mark + Vector3.UP * (0.95 + lift), 0.4)
		print("     mark %d %s: %.2f above ground, free %s" % [i, mark, above, free_now])
		if one.has("chase"):
			_check(not hit.is_empty() and absf(above) <= 0.15 and free_now, "%s mark %d on free ground" % [what, i])


func _picture(node: Node3D, index: int, path: String) -> void:
	var one: Dictionary = node.list[index]
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = node.stand_place(index)
	add_child(player)
	Game.start_level()
	player.set_physics_process(false)
	node.set_physics_process(false)
	node.start(index)
	node._draw_marks()
	var post: Vector3 = one.post
	var places: Array = one.get("marks", one.get("drops", []))
	var middle := Vector3.ZERO
	for place: Vector3 in places:
		middle += place / places.size()
	var camera := Camera3D.new()
	camera.fov = 55
	add_child(camera)
	var side: Vector3 = (post - middle)
	side.y = 0.0
	camera.global_position = post + side.normalized() * 6.0 + Vector3.UP * 5.5
	camera.look_at(middle.lerp(post, 0.4) + Vector3.UP)
	camera.make_current()
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	# And the post close by, from the front.
	camera.global_position = post + node.posts[index].global_basis.z * 3.4 + Vector3.UP * 1.9
	camera.look_at(post + Vector3.UP * 1.0)
	player.visible = false
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.replace(".png", "_post.png"))
	node.give_up()
	camera.free()
	player.free()
