extends "res://scripts/level_parts.gd"
## One painted surface per reach. Irregular natural shores, curved paths, calm water,
## lush tropical plants, waterfalls, and volcano landmark.

const Kit := preload("res://scripts/levels/land_kit.gd")
const Land := preload("res://scripts/levels/palm_land.gd")
const Plants := preload("res://scripts/levels/palm_plants.gd")
const FallShader := preload("res://shaders/fountain.gdshader")

const SAND := Land.SAND_MAIN
const GRASS_TOP := Land.GRASS_MAIN
const BASALT := Land.BASALT_TOP
const FOAM := Land.WATER_FOAM

var curtains: SurfaceTool
var foliage := preload("res://scripts/levels/palm_foliage.gd").new()
var scenery: Array[Array] = []
var _grounds: Array[Array] = []  ## [rim, height] of the flat land of this section

## Nothing further out than this under the sea is ever in the picture.
const SEA_BED := -1.45


func finish() -> void:
	foliage.flush(_root)
	if not scenery.is_empty():
		var large := MeshInstance3D.new()
		large.name = "Scenery"
		large.mesh = merge(scenery)
		large.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		large.visibility_range_end = 175.0
		_root.add_child(large)
		scenery.clear()
	super.finish()
	var looks := _root.get_node("Looks") as MeshInstance3D
	looks.mesh = unseen_left_out(looks.mesh, _grounds, SEA_BED)


static func tint(mesh: Mesh, color: Color) -> ArrayMesh:
	return Land.tint(mesh, color)


static func horizon_mesh() -> ArrayMesh:
	return Land.horizon_mesh()


func paint_block(center: Vector3, size: Vector3, color: Color) -> void:
	_look(tint(box(size), color), &"", at(center))


func terrace(top: Vector3, size: Vector2, color: Color) -> void:
	var extent := Vector3(size.x, 1, size.y)
	var depth := top.y + 3.0
	var base := top - Vector3.UP * depth * 0.5
	solid_box(base, extent * Vector3(1, depth, 1))
	paint_block(base - Vector3.UP * 0.2, extent * Vector3(0.99, depth - 0.4, 0.99), BASALT)
	paint_block(top - Vector3.UP * 0.2, extent * Vector3(1, 0.4, 1), color)
	_cast(box(extent * Vector3(1, 0.5, 1)), at(top - Vector3.UP * 0.25))


func beach() -> void:
	var main_pieces: Array[PackedVector2Array] = [
		PackedVector2Array([
			Vector2(-3.5, -5.0), Vector2(3.5, -5.0), Vector2(6.8, -4.4),
			Vector2(8.0, -1.2), Vector2(8.0, 0.8), Vector2(8.0, 5.2),
			Vector2(7.8, 10.6), Vector2(6.8, 13.6), Vector2(2.5, 14.8),
			Vector2(-3.6, 14.2), Vector2(-7.2, 10.8), Vector2(-8.0, 4.5),
			Vector2(-7.4, -1.5), Vector2(-5.8, -4.2),
		]),
		PackedVector2Array([
			Vector2(-7.5, 5.5), Vector2(-4.0, 13.8), Vector2(-7.6, 12.2), Vector2(-9.0, 8.2),
		]),
	]
	var main_rim := Land.build_terrace(self, main_pieces, 0.0, 3.0, [], &"sand", false, 3.2, 1)
	_grounds.append([main_rim, 0.0])
	_look(Land.shore_foam(main_rim, -1.1), &"", Transform3D.IDENTITY)

	var east_pieces: Array[PackedVector2Array] = [
		PackedVector2Array([
			Vector2(13.0, 0.8), Vector2(13.0, 5.2), Vector2(14.2, 7.6),
			Vector2(17.6, 8.8), Vector2(21.4, 7.4), Vector2(23.0, 3.6),
			Vector2(22.4, -0.8), Vector2(19.4, -2.8), Vector2(15.4, -2.0),
		]),
	]
	var east_curve := Land.smooth_curve([Vector2(13.0, 3.0), Vector2(16.0, 2.7), Vector2(19.0, 3.0)], 10)
	var east_rim := Land.build_terrace(self, east_pieces, 0.0, 3.0, [east_curve], &"grass", true, 3.2, 2)
	_grounds.append([east_rim, 0.0])
	_look(Land.shore_foam(east_rim, -1.1), &"", Transform3D.IDENTITY)

	var upper_pieces: Array[PackedVector2Array] = [
		PackedVector2Array([
			Vector2(-3.5, -15.5), Vector2(3.5, -15.5), Vector2(6.4, -15.2),
			Vector2(7.2, -12.6), Vector2(5.8, -10.4), Vector2(3.5, -10.0),
			Vector2(-3.5, -10.0), Vector2(-6.2, -10.5), Vector2(-7.0, -13.2),
			Vector2(-5.8, -15.3),
		]),
	]
	var upper_curve := Land.smooth_curve([Vector2(0.0, -10.0), Vector2(0.2, -13.0), Vector2(0.0, -15.5)], 10)
	var upper_rim := Land.build_terrace(self, upper_pieces, 1.2, 4.2, [upper_curve], &"grass", true, 4.4, 3)
	_look(Land.shore_foam(upper_rim, -1.1), &"", Transform3D.IDENTITY)
	_grounds.append([upper_rim, 1.2])

	for i in 6:
		var h := (i + 1) * 0.2
		var center := Vector3(0, h * 0.5, -5.0 - (i + 0.5) * 5.0 / 6.0)
		var size := Vector3(6, h, 5.0 / 6.0)
		paint_block(center, size, Color("98633f"))
		paint_block(center + Vector3.UP * (h * 0.5 - 0.04), Vector3(6.1, 0.08, size.z), Color("ce995c"))
	var slope := atan2(1.2, 5.0)
	var turn := Basis(Vector3.RIGHT, slope)
	solid_box(Vector3(0, 0.6, -7.5) - turn.y * 0.25, Vector3(6, 0.5, Vector2(5.0, 1.2).length()))
	(_body.get_child(-1) as Node3D).basis = turn
	for side: float in [-1.0, 1.0]:
		_look(tint(box(Vector3(0.28, 1.6, 5.0)), Color("874528", MODEL_ALPHA)), &"", at(Vector3(side * 3.1, 0.8, -7.5)))
		_look(tint(cylinder(0.28, 0.34, 1.4, 6), Color("874528", MODEL_ALPHA)), &"", at(Vector3(side * 3.1, 0.7, -4.9)))
		solid_box(Vector3(side * 3.1, 0.8, -7.5), Vector3(0.28, 1.6, 5.0))
		solid_prism(Vector3(side * 3.1, 1.4, -4.9), 0.31, 0.31, 1.4)

	bridge()
	Plants.decorate_beach(self)

	# The sea round the beach and the first bank is one sheet, drawn by the first current().


func bridge() -> void:
	solid_box(Vector3(10.5, -0.15, 3), Vector3(5, 0.3, 3.6))
	for i in 10:
		paint_block(Vector3(8.25 + i * 0.5, -0.1, 3), Vector3(0.47, 0.2, 3.6), Color("b97e4a"))
	for side: float in [-1.0, 1.0]:
		var z := 3.0 + side * 1.7
		for x: float in [8.0, 13.0]:
			paint_block(Vector3(x, 0.4, z), Vector3(0.3, 1.4, 0.3), Color("874528"))
		for i in 10:
			var slope := (i - 4.5) * 0.052
			var p := Vector3(8.25 + i * 0.5, 1.02 - 0.32 * sin(PI * (i + 0.5) / 10.0), z)
			_look(tint(box(Vector3(0.55, 0.09, 0.09)), Color("ffe2a1")), &"", at(p, Vector3.ONE, Vector3(0, 0, slope)))


func gangway(deck: Vector3) -> void:
	var start := deck + Vector3.FORWARD * 2.2
	var finish := Vector3(start.x, 0.0, start.z - 3.0)
	var length := start.distance_to(finish)
	var slope := -atan2(deck.y, 3.0)
	var center := start.lerp(finish, 0.5) - Basis(Vector3.RIGHT, slope).y * 0.1
	var size := Vector3(3.96, 0.2, length)
	solid_box(center, size)
	_body.get_child(-1).rotation.x = slope
	for i in 7:
		var plank := box(Vector3(0.54, 0.2, length))
		_look(plank, &"wood", at(center + Vector3.RIGHT * (i - 3) * 0.57, Vector3.ONE, Vector3.RIGHT * slope))


func bank(top: Vector3, depth: float, index: int) -> void:
	var pieces := Land.bank_shore_pieces(top, depth, index)
	var curve := Land.bank_curve(top, depth, index)
	var curves: Array[PackedVector2Array] = [curve]
	if index == 6:
		curves.append(Land.smooth_curve([Vector2(-1.5, -474.0), Vector2(-9.5, -482.0), Vector2(-18.0, -486.0)], 10))
	var mode := &"lava" if index == 5 else &"grass"
	var cliff_limit := 4.4 if index == 0 else 7.4
	var arrival_x := curve[0].x if index > 0 else INF
	var rim := Land.build_terrace(self, pieces, top.y, depth + 3.0, curves, mode,
		index != 5, cliff_limit, 10 + index * 7, arrival_x)
	_grounds.append([rim, top.y])

	if index == 0:
		_look(Land.shore_foam(rim, -1.1), &"", Transform3D.IDENTITY)
	else:
		var prev_water := -1.1 if index == 1 else (4.0 * (index - 1) - 0.72)
		_look(Land.shore_foam(rim, prev_water, top.z - 1.5, INF, Land.TALL_FOOT), &"", Transform3D.IDENTITY)
		if index < 6:
			var next_water := 4.0 * index - 0.72
			_look(Land.shore_foam(rim, next_water, -INF, top.z + 1.5), &"", Transform3D.IDENTITY)
		else:
			_look(Land.shore_foam(rim, -1.1, -INF, top.z - 2.0, Land.TALL_FOOT), &"", Transform3D.IDENTITY)

	Plants.decorate_bank(self, top, index)
	Plants.cliff_foot(self, rim, top, index)
	if index == 6:
		Plants.landmark(self, Vector3(0, -1.5, -534), 1.6)
		Plants.final_frame(self)


func palm(foot: Vector3, size: float) -> void:
	Plants.palm_group(self, [[foot, size, foot.z * 0.3, Vector2(0.06, 0.08)]], true)
	if size >= 1.0:
		Plants.hibiscus_cluster(self, foot + Vector3(0.45, 0.0, 0.3), 0.9, foot.x)


func current(a: Vector3, b: Vector3) -> void:
	var water_y := a.y - 0.72 if a.y > 2.0 else -1.1
	var z_min := minf(a.z, b.z) - 4.0
	var z_max := maxf(a.z, b.z) + 4.0
	var mid_z := (a.z + b.z) * 0.5
	if a.y <= 2.0:
		var ch0_rocks: Array[Array] = [
			[Vector3(-19.5, water_y, mid_z + 6.0), 1.45, 1.6, 0.7],
			[Vector3(19.0, water_y, mid_z - 5.0), 1.5, 1.7, 2.1],
			[Vector3(-7.0, water_y, mid_z + 11.5), 0.95, 1.0, 1.3],
			[Vector3(7.2, water_y, mid_z - 10.5), 0.95, 1.0, 2.8],
		]
		for wb: Array in ch0_rocks:
			Plants.water_boulder(self, wb[0] as Vector3, wb[1] as float, wb[2] as float, wb[3] as float)
	else:
		var half_w := 30.0 if absf(a.x) < 1.0 else 28.0
		var x_left := minf(a.x - half_w, -25.0)
		var x_right := maxf(a.x + half_w, 25.0)
		var bounds := Rect2(x_left, z_min - 6.0, x_right - x_left, z_max - z_min + 8.0)
		var reef_center := (x_left + x_right) * 0.5
		var reef_half := (x_right - x_left) * 0.5
		var shallow_ch: Array[Rect2] = [Rect2(a.x - 12.0, z_min, 24.0, z_max - z_min)]
		_look(Land.water_sheet(bounds, water_y, shallow_ch, a.x, Vector2(z_min + 2.0, z_max - 2.0), 8.0), &"", Transform3D.IDENTITY)
		_root.add_to_group(&"pools")
		_root.set_meta(&"pool", [bounds, water_y])
		_look(Land.lagoon_reef(self, reef_center, z_min + 2.0, z_max - 2.0, reef_half, water_y, roundi(absf(mid_z)) + 17), &"", Transform3D.IDENTITY)
		Plants.water_boulder(self, Vector3(a.x + (11.5 if a.x <= 0.0 else -11.5), water_y, mid_z + 4.5), 1.3, 1.4, 0.9)
		Plants.water_boulder(self, Vector3(a.x + (-10.0 if a.x <= 0.0 else 10.0), water_y, mid_z - 6.0), 1.15, 1.25, 2.4)


	for i in 3:
		var side := -1.0 if i % 2 == 0 else 1.0
		if a.x < 0.0:
			side *= -1.0
		var anchor := Vector3(a.x + side * 7.6, water_y, a.z - 6.0 - i * 11.0)
		if a.z == -408.0 and i == 0:
			continue
		Plants.water_boulder(self, anchor, 0.95, 1.2, i * 1.4)


func cascade(top: Vector3, width := 5.8, drop := 7.1, yaw := 0.0) -> void:
	if curtains == null:
		curtains = SurfaceTool.new()
		curtains.begin(Mesh.PRIMITIVE_TRIANGLES)
	Land.waterfall_curtain(curtains, top, width, drop, yaw)
	Land.waterfall_framing(self, top, width, drop, yaw, roundi(absf(top.x * 7.0 + top.z * 3.0)))
	if width > 4.0:
		# The broad falls stay solid, as the old cliffs there were.
		solid_prism(top + Vector3(0.0, 0.0, -0.8), 5.0, 1.8, 8.0)
		var side_sign := -1.0 if top.x < 0.0 else 1.0
		Plants.palm_group(self, [
			[top + Vector3(side_sign * 2.2, 0.2, -1.2), 0.92, 0.9 if side_sign < 0.0 else 2.6, Vector2(0.06, side_sign * 0.10)],
		], false)
		Plants.bush(self, top + Vector3(-side_sign * 1.6, 0.2, -1.0), 0.95, 1.1)
		Plants.hibiscus_cluster(self, top + Vector3(side_sign * 1.2, 0.25, -0.7), 0.95, 0.5)


func finish_cascades(shared_paint: ShaderMaterial = null) -> ShaderMaterial:
	var paint := shared_paint
	if paint == null:
		paint = ShaderMaterial.new()
		paint.shader = FallShader
		paint.set_shader_parameter("wavelength", 0.62)
	if curtains != null:
		var falls := MeshInstance3D.new()
		falls.name = "Falls"
		falls.mesh = curtains.commit()
		falls.material_override = paint
		falls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(falls)
		curtains = null
	return paint


func volcano(foot: Vector3) -> void:
	solid_prism(foot + Vector3.UP * 12.0, 6.8, 6.8, 14.0)
	# The existing prism is wholly inside the cone, including its top at y = 15.
	Plants.landmark(self, foot + Vector3(3.0, -0.3, 0.0), 1.22, 13.5)
	Plants.volcano_foot(self, foot)
