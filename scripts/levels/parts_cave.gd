extends "res://scripts/level_parts.gd"
## Cave meshes use the shared rock material and a separate batch for steady vertex-colour glow.

const CaveKit := preload("res://scripts/levels/land_kit.gd")
const CaveGlow := preload("res://shaders/night_lights.gdshader")
const WaterShader := preload("res://shaders/fountain.gdshader")
const CYAN := Color("67efef")
const VIOLET := Color("b29aff")
const AMBER := Color("ffd184")
const ROCK := Color("41466c")
const FLOOR := Color("8b9bc4")
const RIM := Color("c5daeb")

static var _cave_glow: ShaderMaterial
var _glowing: Array[Array] = []


static func glow() -> ShaderMaterial:
	if _cave_glow == null:
		_cave_glow = ShaderMaterial.new()
		_cave_glow.shader = CaveGlow
		_cave_glow.set_shader_parameter("lantern_travel", 0.0)
		_cave_glow.set_shader_parameter("star_twinkle", 0.0)
	return _cave_glow


static func tint(mesh: Mesh, color: Color) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var painted := ArrayMesh.new()
	painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return painted


static func lit_mesh(pieces: Array[Array]) -> ArrayMesh:
	var mesh := merge(pieces)
	mesh.surface_set_material(0, glow())
	return mesh


func cave_finish() -> void:
	finish()
	if not _glowing.is_empty():
		var lights := MeshInstance3D.new()
		lights.name = "MineralGlow"
		lights.mesh = lit_mesh(_glowing)
		lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(lights)


func shelf(top: Vector3, size: Vector2, depth: float, bridge: bool) -> void:
	var wide := Vector3(size.x, 0.36, size.y)
	solid_box(top - Vector3.UP * (depth * 0.5), Vector3(size.x, depth, size.y))
	_look(tint(box(wide), RIM), &"", at(top - Vector3.UP * 0.18))
	_look(tint(box(Vector3(size.x, depth - 0.32, size.y) * Vector3(0.97, 1, 0.97)), ROCK),
		&"", at(top - Vector3.UP * (depth * 0.5 + 0.16)))
	_look(tint(box(wide - Vector3(0.4, 0.35, 0.4)), FLOOR), &"", at(top + Vector3.UP * 0.008))
	# Inlaid edge studs read the depth of the bridge without fencing in the camera.
	var along_x := size.x > size.y
	var length_m := size.x if along_x else size.y
	var width_m := size.y if along_x else size.x
	var along := Vector3.RIGHT if along_x else Vector3.BACK
	var across := Vector3.BACK if along_x else Vector3.RIGHT
	for i in maxi(2, floori(length_m / 3.0)):
		var length_at := -length_m * 0.5 + 1.2 + float(i) * 2.9
		for side: float in [-1.0, 1.0]:
			var p := top + along * length_at + across * (width_m * 0.5 - 0.44) * side
			_glowing.append([tint(box(Vector3(0.25, 0.04, 0.25)), CYAN if bridge else VIOLET), &"", at(p)])
		if bridge:
			var seam_size := Vector3(0.08, 0.022, width_m - 0.8) if along_x else Vector3(width_m - 0.8, 0.022, 0.08)
			_look(tint(box(seam_size), ROCK.lightened(0.16)), &"", at(top + along * length_at + Vector3.UP * 0.012))


static func crystal(foot: Vector3, radius: float, height: float, color: Color, lean: Vector3) -> ArrayMesh:
	var faces := CaveKit.Facets.new()
	var shoulder := foot + Vector3.UP * height * 0.72 + lean * 0.66
	var tip := foot + Vector3.UP * height + lean
	for i in 6:
		var angle := TAU * i / 6.0
		var next := TAU * (i + 1) / 6.0
		var a := Vector3(cos(angle), 0, sin(angle)) * radius
		var b := Vector3(cos(next), 0, sin(next)) * radius
		var shade := color.darkened(0.12 * (i % 4))
		var low := shade.darkened(0.30)
		var pale := shade.lerp(Color.WHITE, 0.62)
		faces.triangle(foot + a * 0.62, foot + b * 0.62, shoulder + b, low, low, shade)
		faces.triangle(foot + a * 0.62, shoulder + b, shoulder + a, low, shade, shade)
		faces.triangle(shoulder + a, shoulder + b, tip, shade, shade, pale)
	return faces.mesh()


func cluster(foot: Vector3, size: float, color: Color) -> void:
	for i in 5:
		var direction := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var height_m := size * (1.0 if i == 0 else 0.30 + 0.12 * i)
		var base := foot if i == 0 else foot + direction * size * 0.22
		_glowing.append([crystal(base, height_m * 0.19, height_m, color, direction * height_m * 0.23), &"", Transform3D.IDENTITY])


func mushroom(foot: Vector3, size: float, color: Color) -> void:
	var stem := tint(cylinder(size * 0.14, size * 0.24, size * 0.88, 7), Color("8786ac"))
	_look(stem, &"", at(foot + Vector3.UP * size * 0.44))
	_glowing.append_array(cap_pieces(foot + Vector3.UP * size * 1.12, size * 0.59, size * 0.34, color))


static func cap_pieces(top: Vector3, radius: float, height_m: float, color: Color) -> Array[Array]:
	var lower := tint(cylinder(radius, radius * 0.46, height_m * 0.38, 12), color.darkened(0.26))
	var crown := tint(cylinder(radius * 0.44, radius, height_m * 0.62, 12), color)
	var pieces: Array[Array] = [
		[lower, &"", at(top - Vector3.UP * height_m * 0.81)],
		[crown, &"", at(top - Vector3.UP * height_m * 0.31)],
	]
	for i in 6:
		var a := TAU * i / 6.0
		var p := top + Vector3(cos(a) * radius * 0.29, 0.012, sin(a) * radius * 0.29)
		pieces.append([tint(cylinder(radius * 0.062, radius * 0.062, 0.02, 5), color.lerp(Color.WHITE, 0.78)), &"", at(p)])
	return pieces


func cavern_shell() -> void:
	# The angled walls stand beyond the walkable shelves. Ceiling tips stop at y = 15.
	var rim := PackedVector2Array([Vector2(-26, 24), Vector2(22, 26), Vector2(68, 25),
		Vector2(104, 15), Vector2(108, -35), Vector2(108, -86), Vector2(109, -133),
		Vector2(91, -157), Vector2(44, -158), Vector2(-4, -158), Vector2(-24, -132),
		Vector2(-26, -82), Vector2(-27, -32)])
	var faces := CaveKit.Facets.new()
	var roof := Vector3(41, 32, -63)
	var base := Color("373753")
	for i in rim.size():
		var j := (i + 1) % rim.size()
		var a := Vector3(rim[i].x, -17, rim[i].y)
		var b := Vector3(rim[j].x, -17, rim[j].y)
		var c := Vector3(rim[j].x, 15.0 + 2.5 * (j % 3), rim[j].y)
		var d := Vector3(rim[i].x, 15.0 + 2.5 * (i % 3), rim[i].y)
		var middle := (a + b + c + d) * 0.25 + Vector3(-2, 0, 0)
		var shade := Color("565280").darkened(0.07 * (i % 4))
		faces.triangle(a, b, middle, base, base, shade)
		faces.triangle(b, c, middle, base, base, shade)
		faces.triangle(c, d, middle, base, base, shade)
		faces.triangle(d, a, middle, base, base, shade)
		faces.triangle(d, c, roof, base, base, Color("4c4d74"))
	_look(faces.mesh(), &"", Transform3D.IDENTITY)
	# Deep ground is only scenery. Falling still uses the normal checkpoint rules.
	_look(tint(box(Vector3(133, 0.5, 177)), Color("46446d")), &"", at(Vector3(41, -15, -66)))


func waterfall() -> ShaderMaterial:
	var pool := tint(cylinder(13.0, 13.0, 0.22, 24), Color("416d9d"))
	_glowing.append([pool, &"", at(Vector3(19.0, -7.2, -86), Vector3(1.0, 1, 1.08))])
	# The fountain shader already has a falling-water section. The basin below stays vertex-painted.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var x := 12.0 + i * 0.73
		var a := Vector3(x, 11.0 + (i % 3) * 0.3, -96.5)
		var b := a + Vector3.RIGHT * 0.85
		var d := Vector3(x, -7.0, -94.2)
		var c := d + Vector3.RIGHT * 0.92
		var vertices: Array[Vector3] = [a, b, c, a, c, d]
		var phase := float(i % 3) * 0.11
		var uv: Array[Vector2] = [Vector2(0.07, phase), Vector2(0.93, phase), Vector2(0.93, 1.34),
			Vector2(0.07, phase), Vector2(0.93, 1.34), Vector2(0.07, 1.34)]
		for j in vertices.size():
			surface.set_color(Color.RED)
			surface.set_uv(uv[j])
			surface.add_vertex(vertices[j])
	surface.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = WaterShader
	paint.set_shader_parameter("wavelength", 0.32)
	var curtain := MeshInstance3D.new()
	curtain.name = "WaterCurtain"
	curtain.mesh = surface.commit()
	curtain.material_override = paint
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(curtain)
	for i in 4:
		var r := 1.0 + i * 1.28
		var ripple := CaveKit.Facets.new()
		for side in 16:
			var a := Vector3(cos(TAU * side / 16.0), 0, sin(TAU * side / 16.0))
			var b := Vector3(cos(TAU * (side + 1) / 16.0), 0, sin(TAU * (side + 1) / 16.0))
			var p := Vector3(15.1, -7.07, -93.6)
			var c := CYAN.darkened(0.18 + i * 0.09)
			ripple.triangle(p + a * r, p + b * r, p + b * (r - 0.10), c, c, c)
			ripple.triangle(p + a * r, p + b * (r - 0.10), p + a * (r - 0.10), c, c, c)
		_glowing.append([ripple.mesh(), &"", Transform3D.IDENTITY])
	return paint
