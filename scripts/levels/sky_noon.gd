extends RefCounted
## Static scenery is baked into the section's single painted surface.
const Parts := preload("res://scripts/level_parts.gd")
const Batches := preload("res://scripts/levels/parts_forest.gd")
const MARBLE := Color("e9e4da")
const ROYAL := Color("2f56b8")
const SHADE := Color("a9bedc")

static var _models: Dictionary = {}


static func model(id: String) -> ArrayMesh:
	if not _models.has(id):
		var path := "res://models/noon_%s.glb" % id
		var mesh: ArrayMesh = null
		if ResourceLoader.exists(path):
			if id == "mill":
				# The original shaft is a landing. Leave out the cone and finial.
				mesh = _mill_body()
			else:
				mesh = Parts.model("noon_" + id)
		if mesh == null or mesh.get_surface_count() == 0:
			mesh = _fallback(id)
		_models[id] = mesh
	return _models[id]


static func _mill_body() -> ArrayMesh:
	var nodes := Batches.model_nodes("noon_mill")
	if not nodes.has("hub") or not nodes.has("shaft"):
		return null
	var pieces: Array[Array] = []
	for name: String in ["foot", "shaft", "door", "windows", "hub", "band"]:
		if not nodes.has(name):
			continue
		var pair: Array = nodes[name]
		for surface: Mesh in pair:
			if surface != null:
				pieces.append([surface, &"", Transform3D.IDENTITY])
	return Parts.merge(pieces)


static func _fallback(id: String) -> ArrayMesh:
	var pieces: Array[Array] = []
	match id:
		"gate":
			for side: float in [-1.0, 1.0]:
				pieces.append(_block(Vector3(2.2, 9, 1.4), Vector3(side * 3.8, 4.5, 0), MARBLE))
			pieces.append(_block(Vector3(10, 3, 1.4), Vector3.UP * 7.5, MARBLE))
		"mill", "tower":
			pieces.append([Batches.painted(Parts.cylinder(1.6, 2, 9, 10), Color(MARBLE, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 4.5)])
			if id == "mill":
				pieces.append(_block(Vector3(0.8, 0.8, 1.4), Vector3(0, 8.2, 1.75), Color("e8b53a")))
		"keep":
			pieces.append(_block(Vector3(15.6, 9, 11.2), Vector3.UP * 4.5, MARBLE))
			for i in 3:
				var height := 16.0 if i == 1 else 10.0 + i
				var foot := Vector3((i - 1) * 5, 0, 0)
				pieces.append(_block(Vector3(3.6, height, 3.6), foot + Vector3.UP * height * 0.5, MARBLE))
				pieces.append([model("roof_a"), &"", Parts.at(foot + Vector3.UP * height)])
		"roof_a", "roof_b", "roof_c":
			pieces.append([Batches.painted(Parts.cylinder(0.1, 2.2, 5, 10), Color(ROYAL, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 2.5)])
		"bridge":
			pieces.append(_block(Vector3(4, 0.9, 0.5), Vector3.UP * 0.45, MARBLE))
		"topiary":
			pieces.append(_block(Vector3(2.24, 0.5, 1.12), Vector3.UP * 0.25, MARBLE))
			pieces.append([Batches.painted(Parts.cylinder(0.18, 0.55, 2.1, 8), Color(Color("4fa06a"), Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 1.55)])
		"banner":
			pieces.append(_block(Vector3(1.6, 3.8, 0.14), Vector3.UP * 1.9, ROYAL))
		_:
			var size := Vector3(14, 4, 7.8) if id == "cloud_a" else Vector3(9, 3, 4.8)
			if id == "cloud_c":
				size = Vector3(5, 2, 3.8)
			pieces.append([Batches.painted(Parts.cylinder(1, 0.85, 1, 10), Color(SHADE, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 0.5, Vector3(size.x * 0.5, 1, size.z * 0.5))])
			pieces.append([Batches.painted(Parts.ball(1, 8), Color(Color.WHITE, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP, Vector3(size.x * 0.5, size.y - 1, size.z * 0.5))])
	return Parts.merge(pieces)


static func _block(size: Vector3, center: Vector3, color: Color) -> Array:
	return [Batches.painted(Parts.box(size), Color(color, Parts.MODEL_ALPHA)), &"", Parts.at(center)]
