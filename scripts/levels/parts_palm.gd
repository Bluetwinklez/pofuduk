extends "res://scripts/level_parts.gd"
## One painted surface per reach. The shore and dock edges stay square for footing.

const Kit := preload("res://scripts/levels/land_kit.gd")
const FallShader := preload("res://shaders/fountain.gdshader")

const SAND := Color("ffcf72")
const GRASS_TOP := Color("a6d438")
const BASALT := Color("835962")
const FOAM := Color("c5fffa")

var curtains: SurfaceTool


static func tint(mesh: Mesh, color: Color) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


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
	terrace(Vector3(0, 0, 5), Vector2(16, 20), SAND)
	terrace(Vector3(18, 0, 3), Vector2(10, 12), GRASS_TOP)
	terrace(Vector3(0, 1.2, -13), Vector2(14, 6), GRASS_TOP)
	for i in 6:
		var h := (i + 1) * 0.2
		var center := Vector3(0, h * 0.5, -5.0 - (i + 0.5) * 5.0 / 6.0)
		var size := Vector3(6, h, 5.0 / 6.0)
		paint_block(center, size, Color("d78240"))
		paint_block(center + Vector3.UP * (h * 0.5 - 0.04), Vector3(6.1, 0.08, size.z), Color("ffad59"))
	# The player cannot climb a step: the way up is a slope under the painted treads.
	var slope := atan2(1.2, 5.0)
	var turn := Basis(Vector3.RIGHT, slope)
	solid_box(Vector3(0, 0.6, -7.5) - turn.y * 0.25, Vector3(6, 0.5, Vector2(5.0, 1.2).length()))
	(_body.get_child(-1) as Node3D).basis = turn
	for side: float in [-1.0, 1.0]:
		palm(Vector3(side * 6.6, 0, 8), 1.15)
		palm(Vector3(side * 5.8, 1.2, -12), 0.82)
		paint_block(Vector3(side * 3.1, 0.8, -7.5), Vector3(0.28, 1.6, 5.0), Color("994d29"))
	palm(Vector3(21, 0, -1), 0.92)
	bridge()
	paint_block(Vector3(0, -1.3, 1), Vector3(140, 0.1, 34), Color("16bebe"))


func bridge() -> void:
	solid_box(Vector3(10.5, -0.15, 3), Vector3(5, 0.3, 3.6))
	for i in 10:
		paint_block(Vector3(8.25 + i * 0.5, -0.1, 3), Vector3(0.47, 0.2, 3.6), Color("e38e46"))
	for side: float in [-1.0, 1.0]:
		var z := 3.0 + side * 1.7
		for x: float in [8.0, 13.0]:
			paint_block(Vector3(x, 0.4, z), Vector3(0.3, 1.4, 0.3), Color("874528"))
		for i in 10:
			var slope := (i - 4.5) * 0.052
			var p := Vector3(8.25 + i * 0.5, 1.02 - 0.32 * sin(PI * (i + 0.5) / 10.0), z)
			_look(tint(box(Vector3(0.55, 0.09, 0.09)), Color("ffe2a1")), &"", at(p, Vector3.ONE, Vector3(0, 0, slope)))


func bank(top: Vector3, depth: float, index: int) -> void:
	terrace(top, Vector2(48, depth), GRASS_TOP)
	for side: float in [-1.0, 1.0]:
		for j in 2:
			var foot := top + Vector3(side * 21.2, 0, (j - 0.5) * depth * 0.7)
			palm(foot, 0.85 + 0.15 * ((j + index) % 3))
			_look(tint(cylinder(0.45, 1.1, 1.1, 6), Color("9c7771")), &"", at(foot + Vector3(0, 0.45, 2)))
	# The sandy track crosses the terrace from the last mooring to the next one.
	var start := top + Vector3(0, 0.018, depth * 0.5 - 1.0)
	var finish_at := top + Vector3(0, 0.018, 1.0 - depth * 0.5)
	if index > 1:
		start.x = -16.0 if index % 2 == 0 else 16.0
	if index > 0 and index < 5:
		finish_at.x = -16.0 if index % 2 == 1 else 16.0
	var bend := top + Vector3(0, 0.018, 0)
	for leg: Array in [[start, bend], [bend, finish_at]]:
		var a: Vector3 = leg[0]
		var b: Vector3 = leg[1]
		var offset := (b - a).normalized().cross(Vector3.UP) * 3.0
		var strip := Kit.Facets.new()
		strip.triangle(a - offset, b + offset, a + offset, SAND, SAND, SAND)
		strip.triangle(a - offset, b - offset, b + offset, SAND, SAND, SAND)
		_look(strip.mesh(), &"", Transform3D.IDENTITY)
	paint_block(top + Vector3(0, -0.72 if index > 0 else -1.1, 0), Vector3(140, 0.08, depth), Color("16bebe"))


func palm(foot: Vector3, size: float) -> void:
	solid_prism(foot + Vector3.UP * 3.7 * size, 0.36, 0.36, 3.7 * size)
	var tree := model("desert_palm")
	if tree:
		var scale_factor := 5.4 * size / tree.get_aabb().size.y
		_look(tree, &"", at(foot, Vector3.ONE * scale_factor, Vector3(0, foot.z * 0.3, 0)))
	else:
		_look(cylinder(0.22, 0.4, 4, 6), &"wood", at(foot + Vector3.UP * 2))
		_look(ball(1.5, 7), &"leaf", at(foot + Vector3.UP * 4))
	if size < 1.0:
		return
	for i in 5:
		var angle := i * TAU / 5.0
		var petal := foot + Vector3(cos(angle) * 0.28, 0.18, sin(angle) * 0.28)
		_look(ball(0.21, 5), &"red", at(petal, Vector3(1, 0.55, 1)))
	_look(ball(0.18, 5), &"gold", at(foot + Vector3.UP * 0.23))


func current(a: Vector3, b: Vector3) -> void:
	var middle := (a + b) * 0.5
	middle.y = a.y - 0.72 if a.y > 2.0 else -1.1
	var length_m := a.distance_to(b) + 4.0
	paint_block(middle, Vector3(140, 0.1, length_m), Color("12b6bf"))
	middle.y += 0.08
	paint_block(middle, Vector3(7.4, 0.05, length_m), Color("24dacf"))
	for i in 9:
		var p := middle + Vector3(0, 0.045, (i - 4) * 4)
		for side: float in [-1.0, 1.0]:
			var bar := box(Vector3(1.4, 0.02, 0.12))
			_look(tint(bar, FOAM), &"", at(p + Vector3(side * 2.65, 0, 0), Vector3(1, 1, 1), Vector3(0, -side * 0.52, 0)))


func cascade(top: Vector3) -> void:
	if curtains == null:
		curtains = SurfaceTool.new()
		curtains.begin(Mesh.PRIMITIVE_TRIANGLES)
	solid_prism(top, 4.0, 4.0, 8.0)
	var base := top - Vector3.UP * 4
	_look(tint(cylinder(4, 6, 8, 9), BASALT), &"", at(base))
	_look(tint(cylinder(4.05, 4.2, 0.4, 9), GRASS_TOP), &"", at(top))
	palm(top + Vector3(1.5, 0, 0), 0.86)
	for i in 6:
		var x := (i - 2.5) * 0.58
		var height_m := 7.2 + 0.1 * (i % 3)
		var p := top + Vector3(x, -height_m * 0.5, 4.5)
		var left := p + Vector3(-0.34, height_m * 0.5, 0)
		var right := left + Vector3.RIGHT * 0.68
		var low := Vector3(0, -height_m, 0.48)
		var vertices: Array[Vector3] = [left, right, right + low, left, right + low, left + low]
		var uv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1.3),
			Vector2(0, 0), Vector2(1, 1.3), Vector2(0, 1.3)]
		for j in vertices.size():
			curtains.set_color(Color.RED)
			curtains.set_uv(uv[j] + Vector2(0, 0.07 * i))
			curtains.add_vertex(vertices[j])
		_look(tint(ball(0.7, 6), FOAM), &"", at(p + Vector3(0, -height_m * 0.5, 0.6)))


func finish_cascades() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = FallShader
	paint.set_shader_parameter("wavelength", 0.36)
	var falls := MeshInstance3D.new()
	falls.name = "Falls"
	falls.mesh = curtains.commit()
	falls.material_override = paint
	falls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(falls)
	return paint


func volcano(foot: Vector3) -> void:
	solid_prism(foot + Vector3.UP * 10, 6.0, 6.0, 10.0)
	_look(tint(cylinder(4, 13, 12, 12), BASALT), &"", at(foot + Vector3.UP * 6))
	_look(tint(cylinder(4.2, 5, 1.5, 12), Color("cf6750")), &"", at(foot + Vector3.UP * 11.7))
	_look(tint(cylinder(3.7, 3.7, 0.25, 12), Color("ffae38")), &"", at(foot + Vector3.UP * 12.5))
	for i in 3:
		_look(tint(ball(1.4, 7), Color("fff0de")), &"", at(foot + Vector3(i * 0.85, 13.8 + i * 1.5, 0)))
