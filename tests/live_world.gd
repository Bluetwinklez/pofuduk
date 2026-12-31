extends Node
## Checks the live scenery's mesh data, setting changes and scripted motion. Shader motion
## is checked through its inputs and source here; how it looks needs a window.

const Parts := preload("res://scripts/level_parts.gd")
const Hub := preload("res://scripts/levels/level_hub.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const Portal := preload("res://scripts/things/level_portal.gd")
const Cage := preload("res://scripts/things/cage.gd")
const Look := preload("res://scripts/look.gd")
const Meadow := preload("res://scripts/level.gd")
const Snow := preload("res://scripts/levels/level_snow.gd")
const Desert := preload("res://scripts/levels/level_desert.gd")
const SkyLevel := preload("res://scripts/levels/level_sky.gd")
const Lantern := preload("res://scripts/levels/level_lantern.gd")
const DesertParts := preload("res://scripts/levels/parts_desert.gd")
const Perf := preload("res://scripts/perf.gd")

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var saved := Game.save.duplicate(true)
	var friends_total := Game.friends_total
	Game.save.quality = 1
	_calm(false)
	_bunting()
	_friend()
	_clouds()
	_night_lights()
	_windows()
	_water()
	_ground()
	Game.friends_total = friends_total
	Game.save = saved
	Game.settings_changed.emit()
	print("RESULT live world: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(label: String, good: bool) -> void:
	if not good:
		_fails += 1
	print("ok   " if good else "FAIL ", label)


func _calm(reduced: bool) -> void:
	Game.save.reduce_motion = reduced
	Game.settings_changed.emit()


func _colors(mesh: Mesh) -> PackedColorArray:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]


func _bunting() -> void:
	var holder := Node3D.new()
	var parts := HubParts.new(holder, "Bunting")
	# The village hangs one string over its entrance, with more flags once all levels are finished.
	for spacing: float in [1.35, 0.86]:
		parts.bunting(Hub._pole_top(0), Hub._pole_top(Hub.POLES.size() - 1), 0.88, spacing)
	var pieces: Array[Array] = []
	parts.give_looks(pieces)
	var valid := not pieces.is_empty()
	for i in range(0, pieces.size(), 2):
		var cord := _colors(pieces[i][0])
		var cloth := _colors(pieces[i + 1][0])
		valid = valid and cord.size() == 8 and cloth.size() == 6
		for color in cord:
			valid = valid and color.a == 1.0
		for j in cloth.size():
			var alpha := cloth[j].a
			valid = valid and (absf(alpha - 0.62) < 0.005 if j % 3 == 2 else alpha >= 0.97 and alpha < 0.975)
	_check("village and feast pennants have pinned tops and moving tips; cords are still", valid)
	var world := Parts.vertex_material()
	_check("bunting wind is on", float(world.get_shader_parameter("wind_amount")) > 0.0)
	_calm(true)
	_check("reduced motion turns the bunting wind off", world.get_shader_parameter("wind_amount") == 0.0)
	_calm(false)
	holder.free()


func _friend() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var cage := Cage.new()
	add_child(cage)
	var friend := cage._friend
	var box := cage.get_child(0) as CollisionShape3D
	var box_transform := box.transform
	var cage_transform := cage._look.transform
	cage._process(0.75)
	var bob := friend.position.y - Cage.FRIEND_FLOOR
	var yaw := friend.rotation.y - PI
	_check("nearby friend bobs and looks around", absf(bob) > 0.02 and absf(yaw) > 0.05)
	_calm(true)
	cage._process(0.0)
	_check("reduced motion halves friend bob and yaw",
		is_equal_approx(friend.position.y, Cage.FRIEND_FLOOR + bob * 0.5) and is_equal_approx(friend.rotation.y, PI + yaw * 0.5))
	cage._idle_time = Cage.HOP_PERIOD - Cage.HOP_LENGTH * 0.5
	cage._process(0.0)
	_check("reduced motion skips the hop", absf(friend.position.y - Cage.FRIEND_FLOOR) <= 0.02)
	_calm(false)
	cage._process(0.0)
	_check("normal motion has a brief hop", friend.position.y > Cage.FRIEND_FLOOR + 0.04)
	_stays_inside(cage)
	friend = cage._friend
	var pose := friend.transform
	camera.position.x = Cage.FRIEND_RANGE + 1.0
	cage._process(1.0)
	_check("far friend stops idling", friend.transform == pose)
	camera.position.x = 0.0
	cage.broken = true
	cage._process(1.0)
	_check("broken cage stops idling", friend.transform == pose)
	_check("only the friend moves", cage._look.transform == cage_transform and box.transform == box_transform)
	cage.free()
	camera.free()


## Every vertex of every friend, over a whole idle cycle: between the floor, the roof and the bars.
func _stays_inside(cage: Cage) -> void:
	var out := Vector3.ZERO
	var low := 10.0
	for entry in Game.CHARACTERS:
		cage._friend_id = ""
		cage._friend.free()
		cage._friend = Node3D.new()
		cage._friend.scale = Vector3.ONE * 0.6
		cage._friend.rotation.y = PI
		cage._dress_friend(entry.id)
		cage.add_child(cage._friend)
		var points := PackedVector3Array()
		for child in cage._friend.get_children():
			var node := child as MeshInstance3D
			for i in node.mesh.get_surface_count():
				for point: Vector3 in node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					points.append(node.transform * point)
		for step in 120:
			cage._idle_time = Cage.HOP_PERIOD * step / 120.0
			cage._process(0.0)
			for point in points:
				var at := cage._friend.transform * point
				out = out.max(at.abs())
				low = minf(low, at.y)
	print("     friends reach x %.2f, y %.2f to %.2f, z %.2f" % [out.x, low, out.y, out.z])
	var bars := Cage.SIZE * 0.5 - 0.16
	_check("no idle pose puts a friend through the bars, the floor or the roof",
		out.x < bars and out.z < bars and out.y < Cage.SIZE - 0.16 and low > 0.08)


func _clouds() -> void:
	var builders := {"meadow": Meadow, "snow": Snow, "desert": Desert, "sky": SkyLevel, "hub": Hub}
	for place: String in builders:
		var level: Node3D = builders[place].new()
		var clouds: GeometryInstance3D
		if place == "hub":
			for entry in Game.LEVELS:
				var portal := Portal.new()
				portal.entry = entry
				level.portals.append(portal)
				level.add_child(portal)
			level._build_far()
			var far := level.get_node("FarIslands") as MeshInstance3D
			var marked := 0
			var solid := 0
			for color in _colors(far.mesh):
				marked += int(absf(color.a - 0.5) < 0.005)
				solid += int(color.a == 1.0)
			_check("village far mesh contains both cloud markers and still islands", marked > 0 and solid > 0)
			clouds = far
		else:
			level._build_clouds()
			clouds = level.get_node("Clouds")
		var holder := Node3D.new()
		add_child(holder)
		level.remove_child(clouds)
		holder.add_child(clouds)
		Look.apply(holder, place)
		var paint := clouds.material_override as ShaderMaterial
		var travel := float(paint.get_shader_parameter("drift_amount"))
		_check("%s cloud drift is on, with greater travel in sky" % place,
			is_equal_approx(travel, 18.0 if place == "sky" else 10.0)
			and (paint.get_shader_parameter("drift_marked_only") == true) == (place == "hub"))
		_calm(true)
		_check("%s cloud travel halves on the existing material" % place,
			clouds.material_override == paint and is_equal_approx(float(paint.get_shader_parameter("drift_amount")), travel * 0.5))
		_calm(false)
		holder.free()
		level.free()
	var code := FileAccess.get_file_as_string("res://shaders/distance.gdshader")
	_check("cloud shader moves opaque, phase-shifted copies over time",
		"MODEL_MATRIX[3].xz" in code and "sin(TIME" in code and "VERTEX +=" in code and "COLOR.a < 0.75" in code and "ALPHA =" not in code)


func _night_lights() -> void:
	var level := Lantern.new()
	level._rng.seed = 20261226
	level._build_world()
	var lights := level.get_node("NightLights") as MeshInstance3D
	var lanterns := {}
	var stars := 0
	var steady := 0
	for color in _colors(lights.mesh):
		if color.a > 0.29 and color.a < 0.70:
			lanterns[roundi(color.a * 255.0)] = true
		elif color.a < 0.29:
			stars += 1
		elif color.a == 1.0:
			steady += 1
	_check("one night surface holds 22 lantern phases, stars and steady lights",
		lights.mesh.get_surface_count() == 1 and lanterns.size() == 22 and stars > 0 and steady > 0)
	var glow := lights.mesh.surface_get_material(0) as ShaderMaterial
	var travel := float(glow.get_shader_parameter("lantern_travel"))
	_check("lantern travel and star twinkle are on", travel > 0.0 and float(glow.get_shader_parameter("star_twinkle")) > 0.0)
	_calm(true)
	_check("lantern travel halves and stars hold steady",
		is_equal_approx(float(glow.get_shader_parameter("lantern_travel")), travel * 0.5) and glow.get_shader_parameter("star_twinkle") == 0.0)
	_calm(false)
	var perf := Perf.new()
	var holder := Node3D.new()
	perf._copy(holder, QuadMesh.new(), lights, {})
	_check("warm-up picks up the night shader", holder.get_child_count() == 1 and holder.get_child(0).material_override == glow)
	holder.free()
	perf.free()
	level.free()
	var code := FileAccess.get_file_as_string("res://shaders/night_lights_body.gdshaderinc")
	for file: String in ["night_lights", "night_lights_cut"]:
		_check(file + " draws with the shared night code", "night_lights_body.gdshaderinc" in FileAccess.get_file_as_string("res://shaders/%s.gdshader" % file))
	_check("night shader animates lantern height and star colour", "VERTEX.y += lantern_travel * sin(TIME" in code
		and "TIME * 1.8" in code and "COLOR.rgb *= 1.0 - star_twinkle" in code)


func _windows() -> void:
	var snow := Snow.new()
	snow._build_window_light()
	var glow := snow._window_paint
	snow._flicker_windows(0.1)
	var first := glow.albedo_color.a
	snow._flicker_windows(0.7)
	var next := glow.albedo_color.a
	_check("snow cabin glow changes within 0.65 to 1.0", first != next and first >= 0.65 and first <= 1.0 and next >= 0.65 and next <= 1.0)
	_calm(true)
	snow._flicker_windows(0.7)
	var still := glow.albedo_color.a
	snow._flicker_windows(0.7)
	_check("reduced motion holds the cabin glow steady", still == 1.0 and glow.albedo_color.a == still)
	_calm(false)
	snow.free()


func _water() -> void:
	var holder := Node3D.new()
	var parts := DesertParts.new(holder, "Oasis")
	var pond: Vector3 = Desert.POND[0]
	parts.pond(pond, Desert.POND[1], Desert.POND[2])
	parts.waterfall(pond + Vector3.BACK * 2.3, Vector3(39.6, 6, -33.8), Vector3(39.6, 2.6, -33.7), 1.8)
	parts.finish()
	var mesh: Mesh = holder.get_node("Oasis/Looks").mesh
	var pond_count := 0
	var fall_count := 0
	var rock_count := 0
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		if absf(colors[i].a - 251.0 / 255.0) < 0.002:
			pond_count += int(points[i].z < -36.0)
			fall_count += int(points[i].y < 5.8)
		elif colors[i].a == 1.0:
			rock_count += 1
	_check("pond and fall carry water markers in the existing opaque surface", pond_count > 0 and fall_count > 0 and rock_count > 0)
	var code := _shader_code("res://shaders/world_grass.gdshader")
	var fragment := code.get_slice("void fragment()", 1).get_slice("void light()", 0)
	_check("water band scrolls in the fragment and follows wind",
		"oasis_water > 0.5 && wind_amount > 0.0" in fragment and "+ TIME" in fragment and "band * 0.24 * wind_amount" in fragment)
	for name: String in ["world_grass", "world_plain"]:
		_check(name + " never discards", "world_cut" not in _shader_code("res://shaders/%s.gdshader" % name))
	_calm(true)
	_check("reduced motion stills the water bands", Parts.vertex_material().get_shader_parameter("wind_amount") == 0.0)
	_calm(false)
	holder.free()


func _ground() -> void:
	var holder := Node3D.new()
	add_child(holder)
	Look.apply(holder, "desert")
	var world := Parts.vertex_material()
	for quality in [1, 0, 1]:
		Game.save.quality = quality
		Game.settings_changed.emit()
		var code := _shader_code(world.shader.resource_path)
		_check("quality %d keeps the default ground picture" % quality,
			world.get_shader_parameter("detail_strength") == 1.0 and "detail_strength : hint_range(0.0, 1.0) = 1.0" in code
			and ("texture(" not in code if quality == 0 else "ground *= detail_strength;" in code))
	holder.free()


## The code a world shader really runs: its shared body with the branches it leaves out removed.
func _shader_code(path: String) -> String:
	var head := FileAccess.get_file_as_string(path)
	var code := head
	var keep: Array[bool] = []
	for line in FileAccess.get_file_as_string("res://shaders/world_body.gdshaderinc").split("\n"):
		if line.begins_with("#ifdef "):
			keep.append(("#define " + line.trim_prefix("#ifdef ").strip_edges()) in head)
		elif line.begins_with("#else"):
			keep[-1] = not keep[-1]
		elif line.begins_with("#endif"):
			keep.pop_back()
		elif not keep.has(false):
			code += line + "\n"
	return code
