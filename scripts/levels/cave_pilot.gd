extends Node
## Mine dressing. Each chamber gets a merged rock and glow batch; what is drawn solid is solid too.
const Batches := preload("res://scripts/levels/parts_forest.gd")
const CaveDecor := preload("res://scripts/levels/cave_decor.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Motion := preload("res://scripts/motion.gd")
const KIT := ["wall_a", "wall_b", "wall_c", "ledge", "ceiling", "shards", "shards_big",
	"frame", "lamp", "cart", "rail", "rubble"]
const LAMPS := [
	Vector3(-9, 0, -3), Vector3(9.5, 0, -10.5), Vector3(-8, 0, -18),
	Vector3(7, 0, -27), Vector3(-7, 0, -39), Vector3(7, 0, -51),
	Vector3(-7, 1, -66), Vector3(8, 1, -73), Vector3(30, 1.5, -85.5),
	Vector3(48, 1.5, -71), Vector3(55, 1.5, -87), Vector3(61, 2, -73),
	Vector3(70, 2, -87), Vector3(88, 2, -94), Vector3(73, 2.6, -112),
	Vector3(73, 2.6, -119), Vector3(57, 2.6, -134), Vector3(39, 2.6, -134),
	Vector3(21, 2.6, -135), Vector3(2, 2.6, -129), Vector3(17, 2.6, -137)]
const RADIUS := 3.8
const AMBER := Color("ffb84d")
## Measured from the middle of a room batch, which reaches about 19 m from there.
const BITS_RANGE := 58.0

## Wall piece as drawn, in its own space: height and the face that looks into the room.
const WALL_TALL := 8.6
const WALL_FRONT := 1.36
const WALL_BACK := -1.19

var _solids: StaticBody3D
## Floors of the level (x/z): a wall leaves no strip of them behind itself.
var _floors: Array[Rect2] = []
## The ways of the level, as point pairs: no wall is stood across one.
var _ways: Array[PackedVector3Array] = []
var _painted: Dictionary = {}
var _dust: CPUParticles3D
var _core: StandardMaterial3D
var _time := 0.0


func load_kit() -> bool:
	for id: String in KIT:
		if not ResourceLoader.exists("res://models/cave_%s.glb" % id):
			return false
	for id: String in KIT:
		var pair := Batches.model_pair("cave_" + id)
		if pair[0] == null and pair[1] == null:
			return false
	return true


func build(level: Node3D, kit: bool) -> void:
	_solids = StaticBody3D.new()
	_solids.name = "MineSolids"
	_solids.collision_layer = Game.WORLD
	_solids.collision_mask = 0
	level.add_child(_solids)
	for row: Array in level.get_script().get_script_constant_map()["SHELVES"]:
		var top: Vector3 = row[0]
		var size: Vector2 = row[1]
		_floors.append(Rect2(Vector2(top.x, top.z) - size * 0.5, size))
	var path: Array = level.main_path()
	for i in range(1, path.size()):
		_ways.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	if kit:
		# Centre, floor height and direction of travel (degrees about Y).
		var rooms: Array[Array] = [
			[Vector3.ZERO, 0.0], [Vector3(0, 0, -40), 0.0],
			[Vector3(0, 1, -80), 0.0], [Vector3(36, 1.5, -80), -90.0],
			[Vector3(80, 2, -80), 0.0], [Vector3(80, 2.6, -126), 0.0],
			[Vector3(13, 2.6, -127), 90.0]]
		for i in rooms.size():
			var center: Vector3 = rooms[i][0]
			var yaw: float = rooms[i][1]
			_room(level, center, yaw, i)
		_outcrops(level)
		_geode(level)
	_lamps(level, kit)
	level.add_child(self)


func _room(level: Node3D, center: Vector3, yaw: float, index: int) -> void:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	# Small dressing is a batch of its own: only this is left out far away, so walls never pop in.
	var bits: Array[Array] = []
	var bits_glow: Array[Array] = []
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), center)
	var width := 13.0 if index == 0 else 14.0
	for side: int in [-1, 1]:
		_place(matt, glow, "ceiling", frame, Vector3(5.5 * side, 11.6, -3.0 * side), 12.0 * side)
		# Leave the side passages and the waterfall open.
		if (index in [1, 2, 4, 5, 6] and side == 1) or (index == 3 and side == -1):
			continue
		for j in 3:
			var wall: String = ["wall_a", "wall_b", "wall_c"][(index + j + side + 1) % 3]
			var offset := Vector3(width * side, -0.65, 7.0 * (j - 1))
			var turn := -90.0 * side
			if index == 3:
				turn = -53.0 if j == 0 else -67.0
				offset.x += 1.2
			# The way in from a bridge stays open, as it looks.
			if not _crosses_way(frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), offset)):
				_place(matt, glow, wall, frame, offset, turn)
	var flank := 1.0 if index == 3 else -1.0
	var ledge := Vector3(flank * (width - 1.5), -1.6, 5)
	_place(matt, glow, "ledge", frame, ledge, -90.0 * flank)
	var perch := frame * (ledge + Vector3.UP * 3.0)
	_mushrooms(bits, perch, 0.85, index + 31)
	_place(bits, bits_glow, "shards", frame, ledge + Vector3(0, 3, -1.5), 20.0)
	if index == 0:
		_place(matt, glow, "frame", frame, Vector3(0, 0, -7.4), 0.0)
	if index == 3:
		_place(matt, glow, "frame", frame, Vector3(10, 0, -9), 0.0)
		var rail_nodes := Batches.model_nodes("cave_rail")
		for key: String in rail_nodes:
			var pair: Array = rail_nodes[key]
			var part: ArrayMesh = pair[0]
			if part == null and pair.size() > 2:
				part = pair[2]
			if part == null:
				continue
			var tint := Color("292e39") if key.begins_with("rails") else Color("68442e")
			var piece := Batches.painted(part, tint)
			for j in 3:
				var pos := Vector3(10, 0, 10 - j * 4)
				matt.append([piece, &"", frame * Transform3D(Basis.IDENTITY, pos)])
		_place(matt, glow, "cart", frame, Vector3(10, 0.058, 6), 0.0)
	var clusters: Array[Vector3] = [
		Vector3(9.7, 0, -4.6), Vector3(-11, 0, -50), Vector3(-13, 1, -90),
		Vector3(25, 1.5, -90), Vector3(92, 2, -92), Vector3(92, 2.6, -116),
		Vector3(1, 2.6, -124)]
	var foot: Vector3 = clusters[index]
	var cluster := Transform3D(Basis.IDENTITY, foot)
	_place(bits, bits_glow, "shards" if index == 0 else "shards_big", cluster, Vector3.ZERO, 22.0)
	_place(bits, bits_glow, "shards", cluster, Vector3(0, 0, 2.4), -17.0)
	_place(bits, bits_glow, "rubble", cluster, Vector3(0, 0, -2.1), 35.0)
	var sources: Array[Array] = [[foot, Color("1c8c9a"), 6.5, 0.68]]
	var gardens: Array[Array] = [
		[Vector3(-9.5, 0, 4), Vector3(9, 0, 4.5), Vector3(-8.5, 0, -10)],
		[Vector3(-10, 0, -28), Vector3(-13, 0, -40), Vector3(12, 0, -53.5)],
		[Vector3(-11, 1, -68), Vector3(7, 1, -69), Vector3(13, 1, -91)],
		[Vector3(24, 1.5, -91), Vector3(35, 1.5, -92), Vector3(47, 1.5, -91)],
		[Vector3(68, 2, -69), Vector3(69, 2, -93), Vector3(92, 2, -72)],
		[Vector3(68, 2.6, -114), Vector3(90, 2.6, -118), Vector3(68, 2.6, -137)],
		[Vector3(25, 2.6, -137), Vector3(23, 2.6, -118), Vector3(1, 2.6, -137)]]
	var edges: Array[Array] = [
		[Vector3(-9.5, 0, 10.5), Vector3(-9.5, 0, -4.5)],
		[Vector3(-6, 0, -34), Vector3(-6, 0, -44), Vector3(6, 0, -52), Vector3(14, 0, -44), Vector3(11, 0, -31)],
		[Vector3(-9, 1, -73), Vector3(-12, 1, -87), Vector3(0, 1, -93), Vector3(9, 1, -73), Vector3(3.5, 1, -73.5)],
		[Vector3(28, 1.5, -86), Vector3(32, 1.5, -67), Vector3(44, 1.5, -68), Vector3(49, 1.5, -85)],
		[Vector3(72, 2, -74), Vector3(80, 2, -73), Vector3(89, 2, -77), Vector3(91, 2, -91), Vector3(72, 2, -92), Vector3(74, 2, -85)],
		[Vector3(72, 2.6, -116), Vector3(87, 2.6, -124), Vector3(75, 2.6, -133), Vector3(65, 2.6, -121)],
		[Vector3(21, 2.6, -132), Vector3(12, 2.6, -138), Vector3(10, 2.6, -117)]]
	for edge: Vector3 in edges[index]:
		_mushrooms(bits, edge, 0.95, index + 17)
	var garden: Array = gardens[index]
	for j in garden.size():
		var spot: Vector3 = garden[j]
		_mushrooms(bits, spot, 1.15 + 0.34 * j, index * 3 + j)
		sources.append([spot, Color("238c87") if j != 1 else AMBER, 4.1, 0.28])
		if j == 1:
			var hue := Color("ae92ff") if index % 3 != 1 else Color("ffb566")
			var first := bits.size()
			CaveDecor.cluster_pieces(bits, sources, spot + Vector3(0, 0, -1.5), 2.3, hue, 400 + index, 4, 3.2, 0.3)
			_solid_crystals(bits, first)
	_batch(level, "Mine%d" % index, matt, glow)
	var small := _batch(level, "MineBits%d" % index, bits, bits_glow)
	# The existing pool painter also shades the shelf below each crystal.
	var shelf_ids: Array[int] = [0, 2, 3, 4, 7, 8, 10]
	var shelf := level.get_node("Shelf%d/Looks" % shelf_ids[index]) as MeshInstance3D
	for lamp: Vector3 in LAMPS:
		if absf(lamp.y - center.y) < 0.1 and lamp.distance_to(center) < 24.0:
			sources.append([lamp, AMBER, 5.2, 0.64])
	if index == 6:
		sources.append([Vector3(10, 2.6, -139), Color("35e9ef"), 12.0, 0.75])
	shelf.mesh = CaveDecor.paint_glow_pools(shelf.mesh as ArrayMesh, sources)
	small.visibility_range_end = BITS_RANGE


func _mushrooms(matt: Array[Array], foot: Vector3, size: float, seed: int) -> void:
	var tone := Color("38c8bd") if seed % 3 != 1 else Color("f6ad55")
	var unused: Array[Array] = []
	var first := matt.size()
	CaveDecor.mushroom_group(matt, unused, foot, size, tone, 850 + seed, 2 + seed % 2, false)
	# Stem and cap in turn: a stem that reaches to the chest stops the animal.
	for i in range(first, matt.size(), 2):
		var stem: Mesh = matt[i][0]
		var box := stem.get_aabb()
		if box.size.y >= 0.6:
			_solid_drawn(stem, matt[i][2])
			_solid_drawn(matt[i + 1][0], matt[i + 1][2])


func _outcrops(level: Node3D) -> void:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	var pillars := Kit.Facets.new()
	var points: Array[Vector3] = [
		Vector3(-8, 0, -18), Vector3(7, 0, -22), Vector3(-6, 0, -14), Vector3(-8, 0, -59),
		Vector3(8, 1, -62), Vector3(18, 1, -89), Vector3(55, 1.5, -87), Vector3(61, 2, -73),
		Vector3(72, 2, -102), Vector3(88, 2.6, -106), Vector3(57, 2.6, -134),
		Vector3(48, 2.6, -120), Vector3(39, 2.6, -134), Vector3(31, 2.6, -120)]
	for i in points.size():
		var foot: Vector3 = points[i]
		CaveDecor._add_column(pillars, Vector2(foot.x, foot.z), 1.75, -17.0, foot.y, i)
		# The flat top is drawn over 2 m round: a place to stand on, not a hole.
		_solid_prism(Transform3D(Basis.IDENTITY, Vector3(foot.x, foot.y - 4.0, foot.z)), 2.2, 4.0)
		var cap := Vector3(foot.x, foot.y + 0.01, foot.z)
		for j in 8:
			var a := TAU * j / 8.0
			var b := TAU * (j + 1) / 8.0
			var left := foot + Vector3(cos(a), 0, sin(a)) * 2.35
			var right := foot + Vector3(cos(b), 0, sin(b)) * 2.35
			pillars.triangle(cap, left, right, Color("625a76"), Color("453e57"), Color("453e57"))
		_mushrooms(matt, foot + Vector3(-0.8, 0, 0), 1.2, i + 50)
		if i % 2 == 0:
			_place(matt, glow, "shards", Transform3D.IDENTITY, foot + Vector3(0.8, 0, 0.3), 30.0 * i)
		if i in [4, 9] or i == points.size() - 1:
			matt.append([pillars.mesh(), &"", Transform3D.IDENTITY])
			_batch(level, "CrossingRocks%d" % i, matt, glow)
			pillars = Kit.Facets.new()
			matt.clear()
			glow.clear()


func _place(matt: Array[Array], glow: Array[Array], id: String, frame: Transform3D, offset: Vector3, yaw: float) -> void:
	var local := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), offset)
	if id == "frame" and offset.x == 0.0:
		local.basis = local.basis.scaled(Vector3(2.55, 1.48, 1.0))
	elif id == "lamp":
		local.basis = local.basis.scaled(Vector3(1.15, 1.32, 1.15))
	var pair := Batches.model_pair("cave_" + id)
	_solid_for(id, frame * local)
	# The ledge and the crystals are solid exactly as drawn: the lip overhangs, the spikes spread.
	if id == "ledge":
		_solid_drawn(pair[0], frame * local)
	elif id in ["shards", "shards_big"]:
		_solid_drawn(pair[1], frame * local)
	if pair[0] != null:
		if not _painted.has(id):
			_painted[id] = _paint_model(pair[0], id)
		matt.append([_painted[id], &"", frame * local])
	if pair[1] != null:
		var lit: ArrayMesh = pair[1]
		if id == "lamp":
			lit = Batches.painted(lit, Color("fff3ae"))
		glow.append([lit, &"", frame * local])


## Collision of one drawn rock. `place` is the transform of the drawing.
func _solid_for(id: String, place: Transform3D) -> void:
	match id:
		"wall_a", "wall_b", "wall_c":
			# Seen from above: the drawn rock falls back towards both of its ends.
			var back := _wall_back(place)
			var plan: Array[Vector2] = [Vector2(3.5, back), Vector2(3.6, -0.5), Vector2(3.6, 0.3),
				Vector2(2.9, 1.3), Vector2(2.1, WALL_FRONT)]
			var points := PackedVector3Array()
			for side: float in [-1.0, 1.0]:
				for spot in plan:
					points.append(Vector3(spot.x * side, 0, spot.y))
					points.append(Vector3(spot.x * side, WALL_TALL, spot.y))
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			_add_solid(shape, place, &"wall")
		"frame":
			# The two posts; a widened frame keeps the shape unscaled.
			var wide := place.basis.get_scale()
			for side: float in [-1.0, 1.0]:
				var post := BoxShape3D.new()
				post.size = Vector3(0.75 * wide.x, 4.0, 0.75)
				_add_solid(post, Transform3D(place.basis.orthonormalized(), place * Vector3(side * 3.65, 0, 0) + Vector3.UP * 2.0))
		"cart":
			var cart := BoxShape3D.new()
			cart.size = Vector3(1.1, 1.1, 1.5)
			_add_solid(cart, place.translated_local(Vector3.UP * 0.55))


## Collision in the very shape of a drawn mesh.
func _solid_drawn(mesh: Mesh, place: Transform3D) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(mesh.get_faces())
	_add_solid(shape, place)


## The crystals of a cluster from `first` on that are taller than a knee.
func _solid_crystals(pieces: Array[Array], first: int) -> void:
	for i in range(first, pieces.size()):
		var crystal: Mesh = pieces[i][0]
		if crystal.get_aabb().size.y >= 0.6:
			_solid_drawn(crystal, pieces[i][2])


## How far behind its own middle a wall has to reach so that it ends 0.5 m past the floor.
func _wall_back(place: Transform3D) -> float:
	var back := WALL_BACK
	for x: float in [-3.6, 0.0, 3.6]:
		var z := WALL_FRONT
		while z > -6.0 and _on_floor(place * Vector3(x, 0, z)):
			z -= 0.05
		if z < WALL_FRONT:
			back = minf(back, z - 0.05)
	return back


func _crosses_way(place: Transform3D) -> bool:
	var inverse := place.affine_inverse()
	for way in _ways:
		var steps := ceili(way[0].distance_to(way[1]) * 2.0) + 1
		for i in steps + 1:
			var spot := inverse * way[0].lerp(way[1], float(i) / steps)
			if absf(spot.x) < 3.6 and spot.z > -1.2 and spot.z < 1.75 and spot.y > -2.0 and spot.y < 4.0:
				return true
	return false


func _on_floor(spot: Vector3) -> bool:
	return _floors.any(func(rect: Rect2) -> bool: return rect.has_point(Vector2(spot.x, spot.z)))


## An upright prism standing on the foot of `place`.
func _solid_prism(place: Transform3D, radius: float, height: float) -> void:
	var points := PackedVector3Array()
	for i in 10:
		var angle := TAU * i / 10.0
		var rim := Vector3(sin(angle) * radius, 0, cos(angle) * radius)
		points.append(rim)
		points.append(rim + Vector3.UP * height)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_solid(shape, place)


func _add_solid(shape: Shape3D, place: Transform3D, kind := &"") -> void:
	var node := CollisionShape3D.new()
	if kind != &"":
		node.set_meta(&"kind", kind)
	node.shape = shape
	node.transform = place
	_solids.add_child(node)


func _paint_model(mesh: ArrayMesh, id: String) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var wood := id in ["frame", "lamp", "cart"]
	for i in colors.size():
		var original := colors[i]
		var color := original
		if wood and original.r > original.b:
			var grain := smoothstep(0.23, 0.51, original.r)
			color = Color("5e3a22").lerp(Color("8a5a34"), grain)
			color = color.lerp(Color("c88e56"), 0.65 * absf(normals[i].y))
		elif not wood and original.g <= original.r:
			color = original.lerp(Color("847d9d"), 0.4)
			color = color.lightened(0.13 * maxf(normals[i].y, 0.0))
		color.a = original.a
		colors[i] = color
	arrays[Mesh.ARRAY_COLOR] = colors
	var painted := ArrayMesh.new()
	painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return painted


func _batch(level: Node3D, name: String, matt: Array[Array], glow: Array[Array]) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = Batches.join(matt, glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(node)
	return node


func _geode(level: Node3D) -> void:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	var shell := Kit.Facets.new()
	var light := Kit.Facets.new()
	var center := Vector3(10, 9.2, -145)
	var rng := RandomNumberGenerator.new()
	rng.seed = 175
	# Two separate lips. The inner face curves back into a deep, turquoise bowl.
	for side: int in [-1, 1]:
		var previous := PackedVector3Array()
		for i in 15:
			var angle := deg_to_rad(8.0 + i * 11.8)
			var radial := Vector3(side * sin(angle), cos(angle), 0)
			var split := 0.4 * sin(angle * 4.0 + side)
			var r := 8.1 + rng.randf_range(-0.35, 0.35)
			var front := 3.3 + split + rng.randf_range(-0.35, 0.35)
			var ring := PackedVector3Array([
				center + radial * (r - 0.35) + Vector3.BACK * -3.4,
				center + radial * r + Vector3.BACK * 0.1,
				center + radial * (r - 0.7) + Vector3.BACK * front,
				center + radial * (r - 2.6) + Vector3.BACK * (front + 0.7),
				center + radial * 5.0 + Vector3.BACK * 1.4,
				center + radial * 3.9 + Vector3.BACK * -1.4,
				center + radial * 1.9 + Vector3.BACK * -2.8,
				center + Vector3.BACK * -3.2])
			if i > 0:
				_geode_strip(shell, light, previous, ring, side, i)
			previous = ring
			if i in [0, 14]:
				for j in range(1, 5):
					var cut := Color("77708f")
					shell.triangle(ring[0], ring[j], ring[j + 1], cut, cut, Color("244659"))
					shell.triangle(ring[0], ring[j + 1], ring[j], cut, Color("244659"), cut)
			if i > 0 and i < 14:
				var height := rng.randf_range(2.8, 4.35)
				var foot := ring[4] + radial * 0.32
				var axis := (-radial + Vector3.BACK * rng.randf_range(0.16, 0.52)).normalized()
				var basis := Basis(Quaternion(Vector3.UP, axis))
				var hue := Color("34c2cf") if i % 3 else Color("72f3fa")
				var shard := CaveDecor.crystal_mesh(Vector3.ZERO, rng.randf_range(0.65, 0.92), height, hue, Vector3.ZERO)
				glow.append([shard, &"", Transform3D(basis, foot)])
		var base := Vector3(10 + side * 5.7, 2.6, -139)
		var sources: Array[Array] = []
		var first := glow.size()
		CaveDecor.cluster_pieces(glow, sources, base, 3.1, Color("48ddd8"), 914 + side, 5, 0.0, 0.0)
		_solid_crystals(glow, first)
		_place(matt, glow, "rubble", Transform3D.IDENTITY, base + Vector3(0, 0, 0.9), 23.0 * side)
		_place(matt, glow, "rubble", Transform3D.IDENTITY, base + Vector3(-side * 2.2, 0, 0.6), -30.0 * side)
		_place(matt, glow, "wall_c", Transform3D.IDENTITY, Vector3(10 + side * 10, 1.4, -142), -28.0 * side)
		_place(matt, glow, "ceiling", Transform3D.IDENTITY, Vector3(10 + side * 8.6, 14.6, -141), 15.0 * side)
	matt.append([shell.mesh(), &"", Transform3D.IDENTITY])
	var core := center + Vector3.BACK * 2.0
	# Fill the split behind the mineral rim, with a low turquoise edge and a pale centre.
	for i in 32:
		var a := TAU * i / 32.0
		var b := TAU * (i + 1) / 32.0
		var da := Vector3(cos(a), sin(a), 0)
		var db := Vector3(cos(b), sin(b), 0)
		var inner := center - Vector3.BACK * 2.85
		var outer := center - Vector3.BACK * 1.8
		var tint := Color("19a7b8")
		var bright := Color("67f6f8")
		light.triangle(inner, inner + db * 2.2, inner + da * 2.2, Color("eeffff"), bright, bright)
		light.triangle(inner + da * 2.2, inner + db * 2.2, outer + da * 5.5, bright, bright, tint)
		light.triangle(outer + da * 5.5, inner + db * 2.2, outer + db * 5.5, tint, bright, tint)
	for side: int in [-1, 1]:
		var foot := core + Vector3(0.62 * side, -1.1, 0.35)
		var small := CaveDecor.crystal_mesh(foot, 0.46, 2.35, Color("f696ff"), Vector3(side * 0.75, 0, 0.2))
		glow.append([small, &"", Transform3D.IDENTITY])
	var upper := core + Vector3.UP * 1.6
	var lower := core - Vector3.UP * 1.6
	for i in 8:
		var a := core + Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * 0.92
		var b := core + Vector3(cos((i + 1) * PI / 4), 0, sin((i + 1) * PI / 4)) * 0.92
		var hue := Color("ef86fc") if i % 2 == 0 else Color("c64de2")
		light.triangle(upper, a, b, Color("fff0ff"), hue, hue)
		light.triangle(lower, b, a, Color("a735c9"), hue, hue)
	glow.append([light.mesh(), &"", Transform3D.IDENTITY])
	# The lips and the foot of the bowl stand in the room as they are drawn.
	_solid_drawn(shell.mesh(), Transform3D.IDENTITY)
	var node := _batch(level, "GreatGeode", matt, glow)
	_core = Batches.glow_material().duplicate() as StandardMaterial3D
	node.set_surface_override_material(node.mesh.get_surface_count() - 1, _core)


func _geode_strip(shell: Kit.Facets, light: Kit.Facets, a: PackedVector3Array, b: PackedVector3Array, side: int, index: int) -> void:
	var tones := PackedColorArray([Color("433c62"), Color("665c89"), Color("9385b7"),
		Color("a294c7"), Color("328798"), Color("199aa9"), Color("3ce4e5"), Color("caffff")])
	for j in 7:
		var surface := shell if j < 5 else light
		var first := tones[j]
		var next := tones[j + 1]
		var edge := b[j]
		var end := b[j + 1]
		if index % 4 == 0 and j < 4:
			# A recessed dark seam across the lip.
			var crease := Color("29223e")
			edge = b[j].lerp(a[j], 0.08)
			end = b[j + 1].lerp(a[j + 1], 0.08)
			_geode_quad(shell, edge, end, b[j], b[j + 1], crease, crease, side)
		_geode_quad(surface, a[j], a[j + 1], edge, end, first, next, side)


func _geode_quad(faces: Kit.Facets, a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: Color, next: Color, side: int) -> void:
	if side > 0:
		faces.triangle(a, c, b, first, first, next)
		faces.triangle(c, d, b, first, next, next)
	else:
		faces.triangle(a, b, c, first, next, first)
		faces.triangle(c, b, d, first, next, next)


func _lamps(level: Node3D, kit: bool) -> void:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := PackedVector3Array()
	var lamp_index := 0
	for foot: Vector3 in LAMPS:
		var frame := Transform3D(Basis.IDENTITY, foot)
		if kit:
			_place(matt, glow, "lamp", frame, Vector3.ZERO, 0.0)
		else:
			var post := BoxMesh.new()
			post.size = Vector3(0.16, 2.8, 0.16)
			matt.append([Batches.painted(post, Color("8e7b5e")), &"", frame.translated(Vector3.UP * 1.4)])
			var bulb := SphereMesh.new()
			bulb.radius = 0.23
			bulb.height = 0.46
			bulb.radial_segments = 8
			bulb.rings = 4
			glow.append([Batches.painted(bulb, AMBER), &"", frame.translated(Vector3.UP * 2.8)])
		# A thin post: the player stops at it, the camera takes no notice of a mesh of its own.
		var post_shape := CylinderShape3D.new()
		post_shape.radius = 0.22
		post_shape.height = 3.9
		_add_solid(post_shape, Transform3D(Basis.IDENTITY, foot + Vector3.UP * 1.95))
		var center := foot + Vector3.UP * 0.032
		for i in 16:
			surface.set_color(Color(AMBER, 0.55))
			surface.add_vertex(center)
			surface.set_color(Color(AMBER, 0.0))
			for j: int in [i, i + 1]:
				var angle := TAU * float(j) / 16.0
				surface.add_vertex(center + Vector3(cos(angle), 0, sin(angle)) * RADIUS)
		for i in 6:
			var angle := TAU * float(i) / 6.0
			points.append(foot + Vector3(cos(angle), 0.3 + i * 0.24, sin(angle)) * 1.4)
		lamp_index += 1
		if lamp_index in [6, 14] or lamp_index == LAMPS.size():
			_batch(level, "MineLamps%d" % lamp_index, matt, glow)
			matt.clear()
			glow.clear()
	var pools := MeshInstance3D.new()
	pools.name = "AmberPools"
	pools.mesh = surface.commit()
	var paint := Batches.unshaded(Color.WHITE, true)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	pools.material_override = paint
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(pools)
	var grain := QuadMesh.new()
	grain.size = Vector2(0.045, 0.045)
	var dust_paint := Batches.unshaded(AMBER)
	dust_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	grain.material = dust_paint
	_dust = CPUParticles3D.new()
	_dust.name = "LampDust"
	_dust.mesh = grain
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_dust.emission_points = points
	_dust.gravity = Vector3.ZERO
	_dust.direction = Vector3.UP
	_dust.spread = 12.0
	_dust.initial_velocity_min = 0.08
	_dust.initial_velocity_max = 0.2
	_dust.lifetime = 4.0
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_dust()
	level.add_child(_dust)
	Game.settings_changed.connect(_update_dust)


func _update_dust() -> void:
	var active := int(Game.setting("quality")) > 0
	var count := Motion.count(36) if not Motion.reduced() else 18
	if _dust.amount != count:
		_dust.amount = count
	_dust.visible = active
	_dust.emitting = active
	_dust.speed_scale = 0.5 if Motion.reduced() else 1.0


func _process(delta: float) -> void:
	if _core:
		var value := 1.0
		if _dust.visible:
			_time += delta * _dust.speed_scale
			value = 0.92 + 0.08 * cos(TAU * _time / 3.5)
		_core.albedo_color = Color(value, value, value)
