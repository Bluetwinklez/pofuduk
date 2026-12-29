extends RefCounted
## Valley surroundings for Night of Lanterns: dark river with moon streak, two lit house
## groups, distant pine/rock islands, deep blue hills, low pale moon, and subtle sky lanterns.

const Parts := preload("res://scripts/level_parts.gd")
const LanternParts := preload("res://scripts/levels/parts_lantern.gd")
const Models := preload("res://scripts/levels/lantern_models.gd")

const MOON_POS := Vector3(50.0, 35.0, -345.0)
const HOUSE_GROUP_CENTERS := [Vector3(-23.0, 5.5, -34.0), Vector3(26.0, 14.5, -118.0)]


static func mist_height(x: float, z: float) -> float:
	var big := absf(sin(x * 0.043 + 0.7 * sin(z * 0.031))) + absf(sin(z * 0.047 + 0.6 * sin(x * 0.037) + 1.0))
	return -24.0 + big * 3.4 + smoothstep(-60.0, -200.0, z) * 12.0


static func build_river() -> ArrayMesh:
	var xs := PackedFloat32Array([-420, -260, -170])
	var zs := PackedFloat32Array([-560, -390, -300])
	for i in 14:
		xs.append(-110 + i * 20.2)
	for i in 16:
		zs.append(-245 + i * 20.8)
	xs.append_array([210, 290, 460])
	zs.append_array([120, 200, 380])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var deep := Color("101c42")
	var mid := Color("162756")
	var crest := Color("1f356e")
	var streak_tone := Color("4f73b2")
	for z in zs:
		for x in xs:
			var here := mist_height(x, z)
			verts.append(Vector3(x, here, z))
			normals.append(Vector3(mist_height(x - 3.0, z) - mist_height(x + 3.0, z), 6.0, mist_height(x, z - 3.0) - mist_height(x, z + 3.0)).normalized())
			var tone := clampf((here + 24.0 - smoothstep(-60.0, -200.0, z) * 12.0) / 6.2, 0.0, 1.0)
			var color := deep.lerp(mid, minf(tone * 2.0, 1.0)).lerp(crest, maxf(tone * 2.0 - 1.0, 0.0))
			var moon_x := lerpf(4.0, 48.0, smoothstep(10.0, -300.0, z))
			var band := 1.0 - smoothstep(4.0, 28.0, absf(x - moon_x))
			var ripple := 0.45 + 0.55 * sin(z * 0.24 + x * 0.08)
			var streak := band * ripple * smoothstep(20.0, -25.0, z)
			color = color.lerp(streak_tone, streak * 0.58)
			color = color.darkened(0.16 * smoothstep(140.0, 290.0, Vector2(x, z + 85.0).length()))
			colors.append(Color(color, Parts.MODEL_ALPHA))
	for k in zs.size() - 1:
		for i in xs.size() - 1:
			var a := k * xs.size() + i
			indices.append_array(PackedInt32Array([a, a + 1, a + xs.size() + 1, a, a + xs.size() + 1, a + xs.size()]))
	return Parts._colored_mesh(verts, normals, colors, indices)


static func add_house_groups(pieces: Array[Array], lights: Array[Array]) -> void:
	var house_pair := Models.model_pair("night_house")
	var pine_a := Models.model_pair("night_pine_a")
	var pine_b := Models.model_pair("night_pine_b")
	var rocks := Models.model_pair("night_rocks")
	var post := Models.model_pair("night_post")
	# Group 1 (lower valley left) and Group 2 (upper valley right).
	var clusters: Array[Array] = [
		[
			Vector3(-23.0, 5.5, -34.0), 7.6,
			[
				[Vector3(-24.8, 5.5, -35.8), 1.05, 0.62],
				[Vector3(-19.8, 5.5, -31.8), 0.92, 1.02],
			],
			[
				[pine_a, Vector3(-28.0, 5.5, -32.2), 0.95, 0.4],
				[pine_b, Vector3(-21.2, 5.5, -38.6), 1.0, 1.8],
				[rocks, Vector3(-18.2, 5.5, -36.0), 0.9, -0.7],
			],
			[[Vector3(-21.5, 5.5, -34.2), 0.5]],
		],
		[
			Vector3(-27.5, 7.2, -42.5), 4.6,
			[
				[Vector3(-27.5, 7.2, -42.5), 1.0, 0.48],
			],
			[
				[pine_b, Vector3(-30.2, 7.2, -40.5), 0.9, 1.1],
				[rocks, Vector3(-25.2, 7.2, -44.8), 0.85, 0.3],
			],
			[],
		],
		[
			Vector3(26.0, 14.5, -118.0), 7.6,
			[
				[Vector3(24.5, 14.5, -117.0), 1.05, -0.65],
				[Vector3(28.8, 14.5, -120.8), 0.92, -0.35],
			],
			[
				[pine_a, Vector3(30.4, 14.5, -115.2), 0.95, 2.2],
				[pine_b, Vector3(21.4, 14.5, -120.2), 1.0, 0.9],
				[rocks, Vector3(22.2, 14.5, -114.2), 0.9, 0.8],
			],
			[[Vector3(25.2, 14.5, -119.5), -2.4]],
		],
		[
			Vector3(31.8, 16.0, -126.5), 4.6,
			[
				[Vector3(31.8, 16.0, -126.5), 1.0, -0.82],
			],
			[
				[pine_b, Vector3(34.2, 16.0, -124.2), 0.9, -1.2],
				[rocks, Vector3(29.4, 16.0, -128.6), 0.85, 2.0],
			],
			[],
		],
	]
	for cluster: Array in clusters:
		var top: Vector3 = cluster[0]
		var wide: float = cluster[1]
		var houses: Array = cluster[2]
		var props: Array = cluster[3]
		var post_entries: Array = cluster[4]
		var lamp_points := PackedVector3Array()
		for h: Array in houses:
			var hpos: Vector3 = h[0]
			var hyaw: float = h[2]
			var forward := Vector3(sin(hyaw), 0.0, cos(hyaw))
			lamp_points.append(hpos + forward * 1.4)
		for post_entry: Array in post_entries:
			var post_at: Vector3 = post_entry[0]
			lamp_points.append(post_at)
		_add_valley_island(pieces, top, wide, lamp_points)
		for h: Array in houses:
			var hpos: Vector3 = h[0]
			var hscale: float = h[1]
			var hyaw: float = h[2]
			var xform := Parts.at(hpos, Vector3.ONE * hscale, Vector3(0.0, hyaw, 0.0))
			if house_pair[0] != null:
				pieces.append([house_pair[0], &"", xform])
			if house_pair[1] != null:
				lights.append([house_pair[1], &"", xform])
		for pr: Array in props:
			var pair: Array = pr[0]
			var ppos: Vector3 = pr[1]
			var pscale: float = pr[2]
			var pyaw: float = pr[3]
			var pxform := Parts.at(ppos, Vector3.ONE * pscale, Vector3(0.0, pyaw, 0.0))
			if pair[0] != null:
				pieces.append([pair[0], &"", pxform])
		for post_entry: Array in post_entries:
			var post_at: Vector3 = post_entry[0]
			var post_yaw: float = post_entry[1]
			var post_xform := Parts.at(post_at, Vector3.ONE * 0.95, Vector3(0.0, post_yaw, 0.0))
			if post[0] != null:
				pieces.append([post[0], &"", post_xform])
			if post[1] != null:
				lights.append([post[1], &"", post_xform])


static func _add_valley_island(pieces: Array[Array], top: Vector3, wide: float, lamps: PackedVector3Array) -> void:
	var sides := 10
	var verts := PackedVector3Array([top])
	var normals := PackedVector3Array([Vector3.UP])
	var colors := PackedColorArray([_island_tone(top, lamps, 0.0)])
	var indices := PackedInt32Array()
	var rings := 3
	for r in range(1, rings + 1):
		var reach := float(r) / float(rings)
		for i in sides:
			var angle := TAU * i / float(sides)
			var p := top + Vector3(sin(angle) * wide * reach, 0.0, cos(angle) * wide * reach)
			verts.append(p)
			normals.append(Vector3.UP)
			colors.append(_island_tone(p, lamps, reach))
	for i in sides:
		var next := (i + 1) % sides
		indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for r in range(1, rings):
			var inner := 1 + (r - 1) * sides
			var outer := 1 + r * sides
			indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	pieces.append([Parts._colored_mesh(verts, normals, colors, indices), &"", Transform3D.IDENTITY])
	var rock := Color("3b4b70")
	pieces.append([_far_rock_skirt(wide, wide * 1.45, sides, rock, top.x), &"", Parts.at(top + Vector3.DOWN * 0.02)])


static func _island_tone(point: Vector3, lamps: PackedVector3Array, reach: float) -> Color:
	var moss := Color("284e4d").lerp(Color("1b3844"), smoothstep(0.6, 1.0, reach))
	var weight := 0.0
	for lamp in lamps:
		weight = maxf(weight, 1.0 - smoothstep(0.4, 4.6, point.distance_to(lamp)))
	return Color(moss.lerp(Color("ff9e38"), weight * 0.62), Parts.MODEL_ALPHA)


static func _far_rock_skirt(radius: float, depth: float, sides: int, rock: Color, phase: float) -> ArrayMesh:
	var profile := PackedVector3Array([
		Vector3(0.0, 1.0, 0.0), Vector3(0.16, 0.96, 0.0), Vector3(0.35, 0.78, -0.09),
		Vector3(0.60, 0.56, -0.16), Vector3(0.84, 0.30, -0.22), Vector3(1.0, 0.06, -0.26),
	])
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for row in profile.size():
		var layer := profile[row]
		for i in sides:
			var angle := TAU * i / float(sides)
			var wobble := sin(angle * 2.0 + phase + row * 0.75)
			var inset := sin(PI * layer.x)
			var reach := radius * layer.y * (1.0 + 0.08 * wobble * inset)
			points.append(Vector3(sin(angle) * reach, -depth * (layer.x + 0.03 * wobble * inset), cos(angle) * reach))
			var tone := rock.darkened(-layer.z) if layer.z < 0.0 else rock
			colors.append(Color(tone.darkened(0.035 * (1.0 + wobble)), Parts.MODEL_ALPHA))
	for row in profile.size():
		for i in sides:
			var a := row * sides + i
			var b := row * sides + (i + 1) % sides
			var before := maxi(row - 1, 0) * sides + i
			var after := mini(row + 1, profile.size() - 1) * sides + i
			var around := points[b] - points[row * sides + (i + sides - 1) % sides]
			normals.append((points[after] - points[before]).cross(around).normalized())
			if row < profile.size() - 1:
				indices.append_array(PackedInt32Array([a, b, b + sides, a, b + sides, a + sides]))
	var bottom := (profile.size() - 1) * sides
	for i in range(1, sides - 1):
		indices.append_array(PackedInt32Array([bottom, bottom + i, bottom + i + 1]))
	return Parts._colored_mesh(points, normals, colors, indices)


static func add_distant_islands(pieces: Array[Array], distant: Array[Array]) -> void:
	var pine_a := Models.model_pair("night_pine_a")
	var pine_b := Models.model_pair("night_pine_b")
	var blossom := Models.model_pair("night_blossom")
	var rocks := Models.model_pair("night_rocks")
	for i in distant.size():
		var entry: Array = distant[i]
		var top: Vector3 = entry[0]
		var wide: float = entry[1]
		var near_group := false
		for center: Vector3 in HOUSE_GROUP_CENTERS:
			if Vector2(top.x - center.x, top.z - center.z).length() < 15.0:
				near_group = true
				break
		if near_group:
			continue
		var haze := smoothstep(55.0, 230.0, Vector2(top.x, top.z).length())
		var rock := Color("3b4b70").lerp(Color("2b3c66"), haze)
		var moss := Color("254a4a").lerp(Color("274568"), haze)
		var ground := Parts.cylinder(wide * 0.96, wide, 0.36, 9)
		ground.cap_bottom = false
		pieces.append([LanternParts.painted(ground, Color(moss, Parts.MODEL_ALPHA)), &"", Parts.at(top + Vector3.DOWN * 0.18)])
		pieces.append([_far_rock_skirt(wide, wide * 1.48, 9, rock, float(i)), &"", Parts.at(top + Vector3.DOWN * 0.34)])
		var s := clampf(wide / 4.4, 0.9, 1.85)
		var yaw := 0.55 * float(i)
		var tree_pair: Array = pine_a if i % 3 != 1 else (pine_b if i % 2 == 0 else blossom)
		if tree_pair[0] != null:
			pieces.append([tree_pair[0], &"", Parts.at(top, Vector3.ONE * s, Vector3(0.0, yaw, 0.0))])
		if rocks[0] != null and wide >= 5.0:
			var offset := Vector3(cos(yaw) * wide * 0.42, -0.08, sin(yaw) * wide * 0.42)
			pieces.append([rocks[0], &"", Parts.at(top + offset, Vector3.ONE * (s * 0.78), Vector3(0.0, yaw + 1.2, 0.0))])


static func add_hills(pieces: Array[Array], rng: RandomNumberGenerator) -> void:
	for row in 2:
		var count := 14 if row == 0 else 11
		var tone := Color("162246") if row == 0 else Color("1d2e5c")
		var dome := Parts.ball(1.0, 8)
		dome.rings = 2
		var hill := LanternParts.shaded(dome, tone.darkened(0.14), tone.lightened(0.08))
		for i in count:
			var angle := TAU * (i + 0.5 * row) / count + rng.randf_range(-0.12, 0.12)
			var out := Vector3(sin(angle), 0, cos(angle)) * (185.0 if row == 0 else 250.0)
			var size := rng.randf_range(20, 34) + row * 10.0
			pieces.append([hill, &"", Parts.at(Vector3(18, -22, -85) + out, Vector3(1.25, rng.randf_range(0.9, 1.35), 1.0) * size)])


static func add_moon_and_stars(lights: Array[Array], rng: RandomNumberGenerator, plate_fn: Callable) -> void:
	var place := MOON_POS
	var turn := Basis.looking_at(Vector3(0.0, 14.0, -80.0) - place, Vector3.UP, true)
	var rings: Array[Array] = [
		[44.0, Color("243d78"), 0.0],
		[35.0, Color("5a7fb8"), 0.6],
		[28.0, Color("fff3d4"), 1.2],
	]
	var crater := Color("ebd6ad")
	for ring in rings:
		var radius: float = ring[0]
		var color: Color = ring[1]
		var push: float = ring[2]
		lights.append([plate_fn.call(radius, color, 28), &"", Transform3D(turn, place + turn.z * push)])
	for spot: Vector3 in [Vector3(-9, 7, 4.5), Vector3(7, 12, 3.0), Vector3(10, -7, 5.2), Vector3(-5, -11, 3.5), Vector3(1, 1, 2.5)]:
		lights.append([plate_fn.call(spot.z, crater, 12), &"", Transform3D(turn, place + turn * Vector3(spot.x, spot.y, 1.8))])
	for i in 80:
		var angle := rng.randf() * TAU
		var high := rng.randf_range(0.20, 1.08)
		var out := Vector3(sin(angle) * cos(high), sin(high), cos(angle) * cos(high))
		var star := Vector3(20, 10, -90) + out * 285.0
		if (star - place).normalized().dot(Vector3.FORWARD) > 0.2 or Vector2(star.x - place.x, star.y - place.y).length() < 56.0 and star.z < -200.0:
			continue
		var size := rng.randf_range(0.45, 1.1)
		var color := Color("e4eeff") if i % 4 else Color("ffe4b5")
		color.a = lerpf(0.02, 0.28, i / 79.0)
		lights.append([plate_fn.call(size, color, 4), &"", Transform3D(Basis.looking_at(out, Vector3.UP), star)])


static func add_sky_lanterns(lights: Array[Array], rng: RandomNumberGenerator, way_dist_fn: Callable, paper_fn: Callable) -> void:
	var placed := 0
	for attempt in 400:
		if placed >= 22:
			break
		var pos := Vector3(rng.randf_range(-90, 130), 0, rng.randf_range(-260, 40))
		var away: float = way_dist_fn.call(pos)
		if away < 22.0:
			continue
		placed += 1
		pos.y = rng.randf_range(-8, 32) + smoothstep(-30.0, -160.0, pos.z) * 16.0
		var alpha := lerpf(0.30, 0.69, float(placed - 1) / 22.0)
		lights.append([paper_fn.call(alpha), &"", Parts.at(pos, Vector3.ONE * rng.randf_range(0.85, 1.45), Vector3(0.1, rng.randf() * TAU, 0.06))])
