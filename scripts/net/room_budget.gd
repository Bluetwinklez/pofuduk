extends RefCounted
## Mirrors the whole-level and per-view limits in q_budget.

const LIMITS := {
	"meadow": [135000, 110000, 72],
	"snow": [96500, 78500, 83],
	"forest": [150500, 102500, 97],
	"desert": [102000, 56000, 76],
	"sky": [100000, 60000, 80],
	"lantern": [100000, 60000, 80],
	"cave": [100000, 60000, 80],
	"palm": [100000, 60000, 80],
	"hub": [90000, 80000, 80],
}


static func headroom(view: Viewport, place: String, guest_triangles: int, guest_draws: int) -> Vector2i:
	if not LIMITS.has(place):
		return Vector2i.ZERO
	var limits: Array = LIMITS[place]
	if DisplayServer.get_name() == "headless":
		return Vector2i(limits[1], limits[2])
	var triangles := view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) \
		+ view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var draws := view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) \
		+ view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var base_triangles := maxi(triangles - guest_triangles, 0)
	var base_draws := maxi(draws - guest_draws, 0)
	return Vector2i(int(limits[1]) - base_triangles, int(limits[2]) - base_draws)


static func level_triangles(level: Node3D) -> int:
	var total := 0
	var counted: Dictionary[Mesh, int] = {}
	for item: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		var copies := 1
		if item is MeshInstance3D:
			mesh = item.mesh
		elif item is MultiMeshInstance3D and item.multimesh != null:
			mesh = item.multimesh.mesh
			copies = item.multimesh.instance_count
		if mesh == null:
			continue
		if not counted.has(mesh):
			counted[mesh] = _mesh_triangles(mesh)
		total += counted[mesh] * copies
	return total


static func _mesh_triangles(mesh: Mesh) -> int:
	if not mesh is ArrayMesh:
		return floori(mesh.get_faces().size() / 3.0)
	var total := 0
	for surface: int in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES:
			var indices: int = mesh.surface_get_array_index_len(surface)
			total += indices if indices > 0 else int(mesh.surface_get_array_len(surface))
	return floori(total / 3.0)
