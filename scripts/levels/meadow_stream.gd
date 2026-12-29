extends RefCounted

const Parts := preload("res://scripts/levels/parts_meadow.gd")


static func raft(mover: Node3D) -> void:
	var mesh := Parts.model("stream_raft")
	if mesh == null:
		return
	for child in mover.get_children():
		if child is MeshInstance3D:
			var look := child as MeshInstance3D
			look.mesh = mesh
			look.scale = Vector3(4.0 / 3.0, 1.0, 4.0 / 3.0)
			look.position.y = -0.4


static func veil(material: StandardMaterial3D) -> void:
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var u := (x - 47.5) / 48.0
			var v := (y - 47.5) / 48.0
			var edge := 1.0 - pow(absf(u), 4.0) - pow(absf(v), 4.0)
			edge += 0.06 * sin(v * 12.0 + u * 5.0)
			image.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.07, 0.52, edge)))
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR


# The reaches follow the banks. In the gaps the water drops below the rafts
# and the rock span, then curls up to the next lip.
static func channel() -> ArrayMesh:
	var line: Array[Vector3] = [
		Vector3(40.4, 13.43, -182), Vector3(43, 13.43, -178),
		Vector3(43, 13.43, -174), Vector3(41, 13.43, -171),
		Vector3(41, 13.43, -168.5), Vector3(40.5, 12.63, -164), Vector3(40, 12.63, -162), Vector3(40.6, 12.63, -155),
		Vector3(40, 12.63, -148), Vector3(40, 12.63, -144),
		Vector3(40, 7.5, -143), Vector3(36, 7.5, -132), Vector3(35, 7.5, -125),
		Vector3(35, 10.03, -124), Vector3(34, 10.03, -121), Vector3(32, 10.03, -118),
		Vector3(29, 10.03, -116), Vector3(26, 10.03, -115),
		Vector3(25, 6.7, -115), Vector3(20, 6.7, -113), Vector3(18, 6.7, -111),
		Vector3(16, 8.43, -110), Vector3(13, 8.43, -106),
		Vector3(10, 8.43, -103), Vector3(9, 8.43, -99),
		Vector3(9, 8.42, -94.15), Vector3(9, 2.43, -93.35),
		Vector3(9, 2.43, -91), Vector3(6, 2.43, -86),
		Vector3(3.6, 2.43, -80.3), Vector3(3.6, -0.6, -79),
		Vector3(3, -0.6, -66), Vector3(-3, -0.6, -63), Vector3(-4.2, -0.6, -61.5),
		Vector3(-5, 2.43, -60), Vector3(-6, 2.43, -55),
		Vector3(-8.4, 2.43, -50.5), Vector3(-7.5, 2.43, -47),
		Vector3(-5.7, 2.43, -44), Vector3(-4, 2.43, -39),
		Vector3(-3, 2.43, -36), Vector3(-3, 2.43, -35.4), Vector3(-3, -3.37, -34),
		Vector3(-4, -3.37, -30), Vector3(-2, -3.37, -26), Vector3(2.6, -3.37, -24.5),
		Vector3(4.2, -3.37, -23), Vector3(5, 1.23, -22), Vector3(5.5, 1.23, -20),
		Vector3(7, 1.23, -18), Vector3(7.3, 1.23, -14),
		Vector3(5, 1.23, -10), Vector3(4.5, 1.23, -9),
		Vector3(4.5, 0.03, -7.8), Vector3(6, 0.03, -4),
		Vector3(8, 0.03, 0), Vector3(6, 0.03, 4),
		Vector3(5, 0.03, 9), Vector3(4, 0.03, 14),
		Vector3(4, 0.03, 14.6), Vector3(4, -5, 15.3)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size():
		var tangent := line[mini(i + 1, line.size() - 1)] - line[maxi(0, i - 1)]
		var side := tangent.cross(Vector3.UP).normalized()
		var width := 1.1 + 0.21 * sin(i * 1.6)
		if line[i].x == 9.0 and line[i].z < -90.0:
			width = 2.6
		elif line[i].z == 0.0:
			width = 2.2
		elif line[i].z == -50.5:
			width = 0.86
		for across: float in [-1.0, -0.78, 0.0, 0.78, 1.0]:
			tool.set_normal(Vector3.UP)
			tool.set_color(Color(absf(across) * 0.72, 1.0 - absf(across), 0))
			tool.add_vertex(line[i] + side * width * across)
		if i > 0:
			if line[i - 1].z == -94.15:
				continue
			for j in 4:
				var a := (i - 1) * 5 + j
				for index: int in [a, a + 1, a + 5, a + 5, a + 1, a + 6]:
					tool.add_index(index)
	return tool.commit()
