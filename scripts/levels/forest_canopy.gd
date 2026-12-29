extends RefCounted
## Trees stand outside the islands. Each row gives the trunk X/Z, the highest nearby
## landing, the crown scale, the roof family and its yaw in degrees.
const Batches := preload("res://scripts/levels/parts_forest.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")

const TREES := {
	"Start": [
		[-16, 4, 0, 2.16, "a", 22], [15, -4, 2, 2.42, "b", 9],
		[-16, -19, 2, 2.68, "a", -36], [15, -23, 6.8, 1.63, "a", 115],
		[-9, -37, 6.2, 2.12, "b", 155], [10, -50, 13.4, 2.16, "a", 65],
		[22, -24, 11.7, 1.86, "b", 91],
	],
	"Hollow": [
		[34, -25, 6.8, 2.38, "a", 30], [33, -52, 6.8, 2.7, "b", 178],
		[49, -25, 6.8, 1.76, "b", 120], [58, -51, 7.4, 1.99, "a", -24],
		[70, -48, 6.8, 1.7, "b", 62], [77, -34, 6.8, 1.85, "a", 20],
		[39, -60, 7.4, 2.03, "a", 70], [60, -67, 8, 2.1, "b", 0],
	],
	"Knoll": [
		[38, -92, 8, 2.18, "a", 48],
		[66, -94, 18, 2.12, "a", 0], [77, -73, 18, 2.27, "b", 20],
		[28, -70, 12.9, 2.19, "b", 91], [20, -89, 11.4, 1.85, "a", 52],
		[6, -70, 15.6, 2.13, "a", -32], [4, -96, 15.6, 2.24, "b", 0],
	],
	"Finale": [
		[-22, -76, 15.6, 2.4, "a", 50], [-17, -99, 15.6, 2.55, "b", 178],
		[2, -109, 19, 2.18, "a", 30], [-16, -117, 19, 1.9, "a", -42],
		[8, -126, 20.3, 1.85, "b", 12], [-22, -135, 20.3, 1.88, "a", 72],
		[14, -144, 19.4, 1.9, "a", 20], [-27, -154, 19.4, 2.2, "b", 175],
		[9, -165, 19.4, 2.11, "b", 20], [-17, -173, 20, 2.15, "a", 55],
		[4, -184, 20.4, 1.75, "b", 0], [-20, -190, 20.4, 1.84, "b", 145],
	],
}

## The same centres drive the painted pools and the translucent cards.
const POOLS: Array[Vector3] = [
	Vector3(-0.7, 0, 3), Vector3(1, 2, -21), Vector3(17, 6.8, -38),
	Vector3(46.8, 8, -79), Vector3(-7.6, 15.6, -86), Vector3(-6, 19, -129),
]

## Smaller warm spots of light on the ground only.
const DAPPLES: Array[Vector3] = [
	Vector3(3.6, 0, -2.5), Vector3(-3.4, 0, 6), Vector3(-2.8, 2, -18), Vector3(3.2, 6.8, -38), Vector3(20, 6.8, -41),
	Vector3(45, 6.8, -35), Vector3(50, 6.8, -41), Vector3(33, 4.9, -36), Vector3(49.5, 8, -81.5), Vector3(-10, 15.6, -79),
	Vector3(-4, 15.6, -86), Vector3(-9, 19, -131), Vector3(-7, 20.4, -185),
]

## Small groups sit beside an existing solid. The small silhouettes stay below 1 m.
const GROUPS := {
	"Start": [
		[Vector3(-5.3, 0, 5.3), "fern", 0.56], [Vector3(-6, 0, 2.6), "shelf", 0.54],
		[Vector3(6.4, 0, 6.2), "boulders", 0.72], [Vector3(7.6, 0, 5.1), "fern", 0.49],
		[Vector3(6.3, 0, -4.1), "shelf", 0.55], [Vector3(5.4, 0, -5.4), "fern", 0.48],
		[Vector3(-7, 0, -5.7), "fern", 0.55], [Vector3(-5.4, 0, -5.2), "boulders", 0.62],
		[Vector3(-4.8, 2, -16.1), "boulders", 0.84], [Vector3(-3.8, 2, -15.1), "fern", 0.47],
		[Vector3(5.7, 2, -23.1), "fern", 0.57], [Vector3(4.4, 2, -23.6), "shelf", 0.52],
		[Vector3(12.7, 6.8, -40.7), "fern", 0.54], [Vector3(14.1, 6.8, -41.5), "boulders", 0.65],
		[Vector3(22, 6.8, -33.8), "fern", 0.55], [Vector3(23, 6.8, -35.9), "sprout", 0.68],
	],
	"Hollow": [
		[Vector3(27.9, 4.9, -39.4), "sprout", 0.81], [Vector3(28.8, 4.9, -40.2), "fern", 0.5],
		[Vector3(31, 4.9, -41.8), "sprout", 0.64], [Vector3(30.2, 4.9, -42.6), "shelf", 0.55],
		[Vector3(36.2, 4.9, -40.8), "sprout", 0.87], [Vector3(37.2, 4.9, -41.5), "fern", 0.48],
		[Vector3(39.1, 4.9, -38.8), "sprout", 0.68], [Vector3(40.1, 4.9, -39.6), "boulders", 0.58],
		[Vector3(44.1, 6.8, -41), "sprout", 0.82], [Vector3(43.6, 6.8, -42.3), "fern", 0.5],
		[Vector3(50.6, 6.8, -43), "sprout", 0.66], [Vector3(51.3, 6.8, -43.4), "shelf", 0.48],
		[Vector3(48.5, 6.8, -33.6), "boulders", 0.8], [Vector3(49.2, 6.8, -32.4), "fern", 0.49],
		[Vector3(65.7, 6.8, -36.3), "sprout", 0.53], [Vector3(64.8, 6.8, -37.2), "fern", 0.36],
	],
	"Knoll": [
		[Vector3(45.6, 8, -83.8), "shelf", 0.55], [Vector3(44.7, 8, -82.4), "fern", 0.56],
		[Vector3(51, 8, -75.7), "boulders", 0.63], [Vector3(52.3, 8, -76.1), "fern", 0.53],
	],
	"Finale": [
		[Vector3(-1.5, 15.6, -83.2), "fern", 0.56], [Vector3(-0.2, 15.6, -83), "boulders", 0.78],
		[Vector3(-11.8, 15.6, -88.6), "sprout", 0.66], [Vector3(-10.8, 15.6, -89.8), "fern", 0.51],
		[Vector3(-12, 19, -129.1), "shelf", 0.52], [Vector3(-10.4, 19, -129.4), "fern", 0.55],
		[Vector3(-2.2, 19, -128.8), "boulders", 0.67], [Vector3(-3.7, 19, -130.3), "fern", 0.42],
		[Vector3(-10.8, 20.4, -190.1), "sprout", 0.76], [Vector3(-11.9, 20.4, -189.9), "fern", 0.54],
		[Vector3(-3.7, 20.4, -190.5), "shelf", 0.54], [Vector3(-2.5, 20.4, -189.9), "sprout", 0.71],
	],
}


static func dress(section: String, batch: Batches) -> void:
	var forest: Array[Array] = []
	for row: Array in TREES[section]:
		var base := Vector3(float(row[0]), float(row[2]) - 1.4, float(row[1]))
		var width: float = row[3]
		var forked: bool = row[4] == "b"
		var height := maxf(width, 2.05 if forked else 1.32)
		# Overlapping crowns alternate in height, allowing light between their gills.
		if not forked and width > 2.0:
			height += 0.34
		var tilt := 0.045 * sin(base.x + base.z)
		var frame := Parts.at(base, Vector3(width, height, width), Vector3(tilt, deg_to_rad(float(row[5])), 0.053))
		var pair := Batches.model_pair("hollow_roof_" + String(row[4]))
		var crown: ArrayMesh = pair[0]
		if crown == null:
			# A short, broad crown keeps the passage open during a partial import.
			crown = Batches.giant(10.0, 4.3, 0.98, Color("405f43"), Batches.BARK, 10)
		forest.append([crown, &"", frame])
		var foot := Vector3(base.x, Batches.floor_height(base.x, base.z) - 1.0, base.z)
		var trunk := Batches.tube(PackedVector3Array([foot, foot.lerp(base, 0.55), base + Vector3.UP]),
			PackedFloat32Array([width * 1.7, width * 1.16, width * 0.94]), 8, Batches.BARK)
		forest.append([_banded(trunk, 8), &"", Transform3D.IDENTITY])
		batch._cast(Parts.cylinder(0.7, 0.8, 8.0, 6), Parts.at(base + Vector3.UP * 4.0, Vector3(width, 1, width)))
	if not forest.is_empty():
		var roof := Parts.merge(forest)
		batch._matt_pieces.append([roof, &"", Transform3D.IDENTITY])
		Parts.camera_mesh(batch._root, roof, Transform3D.IDENTITY)
	for row: Array in GROUPS[section]:
		var pos: Vector3 = row[0]
		var size: float = row[2]
		var angle := pos.x * 0.93 + pos.z * 0.41
		var place := Parts.at(pos, Vector3.ONE * size, Vector3(0, angle, 0))
		batch.prop("hollow_" + String(row[1]), place)
		batch._cast(Parts.cylinder(0.36, 0.52, 0.56, 5), place.translated_local(Vector3.UP * 0.28))


## Upright bands of tone, one for each side of the trunk.
static func _banded(mesh: ArrayMesh, sides: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var tone := colors[i].lerp(Color("85552f"), 0.3) * Batches.bark_band(TAU * (i % sides) / sides)
		colors[i] = Color(tone, Batches.MODEL_ALPHA_SMOOTH)
	return Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


## Crossing ribbons have transparent edges and fade out before the canopy.
static func shafts(level: Node3D) -> void:
	var rays := Kit.Facets.new()
	var clear := Color(1.0, 0.84, 0.47, 0.0)
	for pool in POOLS:
		var direction := Vector3(2.8, 20.0, 3.2)
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			for band in 3:
				var t := band / 3.0
				var u := (band + 1) / 3.0
				var a := pool + direction * t
				var b := pool + direction * u
				var left := side * (1.7 - 0.8 * t)
				var right := side * (1.7 - 0.8 * u)
				var ca := Color(clear, 0.061 * sin(PI * t))
				var cb := Color(clear, 0.061 * sin(PI * u))
				for sign_value: float in [-1.0, 1.0]:
					var edge_a := a + left * sign_value
					var edge_b := b + right * sign_value
					rays.triangle(a, edge_a, b, ca, clear, cb)
					rays.triangle(b, edge_a, edge_b, cb, clear, clear)
	var light := MeshInstance3D.new()
	light.name = "Sunshafts"
	light.mesh = rays.mesh()
	var mat := Batches.unshaded(Color.WHITE, true)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.mesh.surface_set_material(0, mat)
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(light)
