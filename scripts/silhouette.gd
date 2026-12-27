extends MultiMeshInstance3D
## Shows the player as a soft shape in one colour where scenery hides it. Made by player_model.gd as
## a child of the animal. All parts, hat and wear are one mesh and one draw call; the vertices know
## their part and follow it through a list of matrices, see shaders/silhouette.gdshader.
## Not on the lowest quality. A MultiMesh with one copy, so that player.gd, which paints every
## MeshInstance3D of the model during a hit, leaves it alone.

const SHADER := preload("res://shaders/silhouette.gdshader")
const NODE_NAME := "Silhouette"
const MAX_PARTS := 14
const MAX_CACHED_LOOKS := 96
## Never drawn: too low to matter, or part of the face.
const LEFT_OUT: Array[StringName] = [&"FootL", &"FootR", &"Lids"]

static var _meshes := {}

var _nodes: Array[Node3D] = []
var _material: ShaderMaterial


## `key` stands for the look (animal, hat, wear): the joined mesh is kept for the next time.
static func attach(model: Node3D, key: String) -> void:
	var found: Array[Node3D] = []
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh and not node.name in LEFT_OUT and found.size() < MAX_PARTS:
			found.append(node)
	if found.is_empty():
		return
	if not _meshes.has(key):
		if _meshes.size() >= MAX_CACHED_LOOKS:
			_meshes.erase(_meshes.keys()[0])
		_meshes[key] = _join(found)
	var made: MultiMeshInstance3D = (load("res://scripts/silhouette.gd") as Script).new()
	made.name = NODE_NAME
	made._nodes = found
	made._material = ShaderMaterial.new()
	made._material.shader = SHADER
	made._material.render_priority = 5
	made.multimesh = MultiMesh.new()
	made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	made.multimesh.mesh = _meshes[key]
	made.multimesh.instance_count = 1
	made.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	made.material_override = made._material
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The matrices move the vertices: room for every pose.
	made.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 2.7, 2))
	model.add_child(made)


## Positions and triangles only; UV.x is the number of the part.
static func _join(nodes: Array[Node3D]) -> ArrayMesh:
	var points := PackedVector3Array()
	var numbers := PackedVector2Array()
	var order := PackedInt32Array()
	for i in nodes.size():
		var node := nodes[i] as MeshInstance3D
		if not node.visible:
			continue
		var mesh: Mesh = node.mesh
		var wear: bool = node.name in [&"Hat", &"Blades", &"Acc"]
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			if wear:
				_append_wear(arrays, node, i, points, numbers, order)
				continue
			var first := points.size()
			var own: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			points.append_array(own)
			for k in own.size():
				numbers.append(Vector2(i, 0))
			if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_INDEX].is_empty():
				for k in own.size():
					order.append(first + k)
			else:
				for index: int in arrays[Mesh.ARRAY_INDEX]:
					order.append(first + index)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_TEX_UV] = numbers
	out[Mesh.ARRAY_INDEX] = order
	var joined := ArrayMesh.new()
	joined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return joined


## Keeps the outline of wearables in the occluded silhouette without repeating their fine detail.
static func _append_wear(arrays: Array, node: MeshInstance3D, part: int, points: PackedVector3Array,
		numbers: PackedVector2Array, order: PackedInt32Array) -> void:
	var source: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mapped := PackedInt32Array()
	var cells: Dictionary = {}
	var used: Dictionary = {}
	for at: Vector3 in source:
		var key := Vector3i(((node.transform * at) / 0.065).round())
		if not cells.has(key):
			cells[key] = points.size()
			points.append(at)
			numbers.append(Vector2(part, 0))
		mapped.append(cells[key])
	for i: int in range(0, indices.size(), 3):
		var a: int = mapped[indices[i]]
		var b: int = mapped[indices[i + 1]]
		var c: int = mapped[indices[i + 2]]
		if a == b or b == c or c == a:
			continue
		var key := Vector3i(mini(a, mini(b, c)), maxi(a, maxi(b, c)), a + b + c)
		if not used.has(key):
			used[key] = true
			order.append(a)
			order.append(b)
			order.append(c)


func _ready() -> void:
	Game.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()
	_follow_parts()


func _on_settings_changed() -> void:
	visible = int(Game.setting("quality")) > 0
	set_process(visible)


func _process(_delta: float) -> void:
	_follow_parts()


## Where each part is, seen from the root of the model.
func part_matrices() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for node in _nodes:
		var place := node.transform
		var parent := node.get_parent() as Node3D
		while parent and parent != get_parent():
			place = parent.transform * place
			parent = parent.get_parent() as Node3D
		out.append(place)
	return out


func _follow_parts() -> void:
	var list: Array = part_matrices()
	while list.size() < MAX_PARTS:
		list.append(Transform3D.IDENTITY)
	_material.set_shader_parameter("parts", list)
