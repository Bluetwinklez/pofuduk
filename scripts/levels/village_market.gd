extends RefCounted

const Parts := preload("res://scripts/level_parts.gd")
const Hub := preload("res://scripts/levels/parts_hub.gd")
const Land := preload("res://scripts/levels/land_kit.gd")
const Batches := preload("res://scripts/levels/parts_forest.gd")
const Portal := preload("res://scripts/things/level_portal.gd")
const Spot := preload("res://scripts/things/hub_spot.gd")
const TRIM := {"meadow": "905834", "snow": "6b3b2a", "forest": "6e5a4a", "desert": "b5633f",
	"sky": "2f56b8", "lantern": "c8372f", "cave": "5a4a3a", "palm": "8c5a3a"}
const PLATE_WIDTH := 3.56
const PLATE_HEIGHT := 1.02
const PLATE_FACE := 0.42
const PLATES := {"meadow": 3.86, "snow": 3.82, "forest": 3.85, "desert": 3.76,
	"sky": 3.84, "lantern": 3.84, "cave": 3.84, "palm": 3.82}
const DOOR_SCALE := Vector3(0.88, 1.0, 0.52)
const DOOR_OFFSET := Vector3(0, 0, -0.10)
const INK := Color("3c2921")
const BANK_HEIGHT := 1.35

var glow: Array[Array] = []


## Keep the original portal node, camera probe, solid and trigger. Only its two
## rendered meshes are exchanged. A missing import keeps the complete old gate.
func door(parts: Hub, gate: Node3D) -> bool:
	var id: String = gate.entry.id
	if not PLATES.has(id):
		return false
	var pair: Array = Batches.model_pair("village3_door_" + id)
	if pair[0] == null:
		return false
	var frame := Parts.at(DOOR_OFFSET, DOOR_SCALE)
	var pose := gate.transform * frame
	parts._look(pair[0], &"", pose)
	if pair[1] != null:
		glow.append([pair[1], &"", pose])
	var ring: Vector3 = gate.spot.position
	var theme: Dictionary = gate._theme()
	Spot.add_ring(parts, gate.transform * ring, theme.tint)
	var height: float = PLATES[id]
	var dark := id == "cave"
	var trim := Color(TRIM[id])
	var paper := Color("4a4063") if dark else Color("fff1d6")
	var plate := gate.transform * Parts.at(Vector3(0, height, PLATE_FACE))
	parts.paint(Parts.box(Vector3(PLATE_WIDTH, PLATE_HEIGHT, 0.14)), trim,
		plate.translated_local(Vector3.FORWARD * 0.09))
	var inset := Vector3(PLATE_WIDTH - 0.10, PLATE_HEIGHT - 0.10, 0.04)
	parts.paint(Parts.box(inset), paper, plate.translated_local(Vector3.FORWARD * 0.02))
	Parts.camera_box(gate, Vector3(0, height, PLATE_FACE - 0.06), Vector3(PLATE_WIDTH, PLATE_HEIGHT, 0.20))
	var label := gate.get_node("NameLabel") as Label3D
	label.position = Vector3(0, height + 0.19, PLATE_FACE + 0.018)
	label.outline_size = 0
	label.modulate = Color("fff1d6") if dark else INK
	fit_name(label)
	for i in 3:
		var earned: bool = (gate.stars & (1 << i)) != 0
		var tone := Color("eca530") if earned else Color("766657")
		if id == "cave":
			tone = Color("ffda71") if earned else Color("b1a9bd")
		var center := Vector3((i - 1) * 0.46, height - 0.265, PLATE_FACE + 0.014)
		if earned:
			glow.append([Hub.progress_mark(false, INK), &"", gate.transform * Parts.at(center, Vector3.ONE * 0.327)])
			center.z += 0.004
		glow.append([Hub.progress_mark(false, tone), &"", gate.transform * Parts.at(center, Vector3.ONE * 0.27)])
	if not gate._open:
		var lock: Array[Array] = []
		Portal._add_lock(lock, 0.0)
		for piece: Array in lock:
			glow.append([piece[0], piece[1], gate.transform * (piece[2] as Transform3D)])
	# The old sign ends at 4.88 m. Cover the crown and the front of the
	# lintel, including the snow and cloud overhang, on the camera layer.
	Parts.camera_box(gate, Vector3(0, 4.32, -0.08), Vector3(4.62, 1.86, 0.66))
	for side: float in [-1.0, 1.0]:
		Parts.camera_box(gate, Vector3(side * 1.82, 1.75, -0.06), Vector3(1.0, 3.5, 0.92))
		parts._cast(Parts.box(Vector3(0.55, 3.5, 0.42)), gate.transform * Parts.at(Vector3(side * 1.76, 1.75, -0.1)))
	parts._cast(Parts.box(Vector3(4.3, 0.92, 0.42)), gate.transform * Parts.at(Vector3(0, 3.91, -0.1)))
	return true


## Refit after the shared translation pass. A long line can narrow its
## lettering, but its height never drops below the phone minimum.
static func fit_name(label: Label3D) -> void:
	var shown := label.atr(label.text)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	var line_height := font.get_height(label.font_size)
	var size := clampf(3.34 / maxf(width, 1.0), 0.42 / line_height, 0.52 / line_height)
	label.pixel_size = size
	label.scale.x = minf(1.0, 3.34 / maxf(width * size, 0.01))
	label.set_meta(&"market_name", shown)


func finish_light(level: Node3D) -> void:
	if glow.is_empty():
		return
	var node := MeshInstance3D.new()
	node.name = "MarketLight"
	node.mesh = Parts.merge(glow)
	node.material_override = Hub.unshaded(Color.WHITE, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(node)
	glow.clear()


## Eight bowls, four pairs shared by neighbouring approaches. Stay clear
## of the ring and the memorial at the far end of each lane.
static func planters(parts: Hub, level: Node3D, angles: Array[float]) -> void:
	var mesh := Parts.model("village3_planter")
	if mesh == null:
		return
	for i in range(0, angles.size() - 1, 2):
		var yaw := -deg_to_rad((angles[i] + angles[i + 1]) * 0.5)
		var frame := Basis(Vector3.UP, yaw)
		for side: float in [-1.0, 1.0]:
			var foot := frame * Vector3(side * 0.72, 0, -10.65)
			parts._look(mesh, &"", Parts.at(foot, Vector3.ONE * 0.83, Vector3(0, yaw + side * 0.44, 0)))
			parts._cast(Parts.cylinder(0.48, 0.54, 0.55, 8), Parts.at(foot + Vector3.UP * 0.275))
			Parts.camera_box(level, foot + Vector3.UP * 0.47, Vector3(1.24, 0.94, 1.24), yaw)


## Two terraces outside the island. The centre stays open behind the mill.
static func skyline(parts: Hub, level: Node3D) -> void:
	var bank := Hub.Faces.new()
	var course := Land.Facets.new()
	var grass: Color = Hub.PALETTE.ground
	var shade: Color = Hub.PALETTE.ground_shade
	for side: float in [-1.0, 1.0]:
		var previous := PackedVector3Array()
		var start := Vector3.ZERO
		for i in 14:
			var angle := deg_to_rad(side * (8.0 + i * 3.6))
			var ray := Vector3(sin(angle), 0, -cos(angle))
			var row := PackedVector3Array([ray * 19.7 - Vector3.UP * 0.65, ray * 20.4 + Vector3.UP * 0.55,
				ray * 21.5 + Vector3.UP * 0.55, ray * 22.0 + Vector3.UP * BANK_HEIGHT,
				ray * 31.0 + Vector3.UP * BANK_HEIGHT, ray * 31.6 - Vector3.UP * 2.0])
			if i > 0:
				for j in row.size() - 1:
					var points := PackedVector3Array([previous[j], row[j], row[j + 1], previous[j + 1]])
					var normal: Vector3 = (points[1] - points[0]).cross(points[3] - points[0]).normalized() * side
					bank.add(points, normal, grass if j in [1, 3] else shade)
				# Keep the camera above the low outside bank on a view back
				# towards the square from the last few metres of lawn.
				var mid := (previous[2] + row[2]) * 0.5
				var yaw := -angle + side * deg_to_rad(1.8)
				Parts.camera_box(level, mid - Vector3.UP * 0.12, Vector3(1.44, 1.34, 2.3), yaw)
				if i in [4, 8, 12]:
					Land.edge_course(course, start, row[3], Hub.PALETTE)
			if i in [2, 6, 10]:
				start = row[3]
			previous = row
		for i in 3:
			var id: String = ["house_c", "house_b", "house_a"][i]
			var mesh := Parts.model("village3_" + id)
			if mesh == null:
				continue
			var angle := side * (15.0 + i * 15.0)
			var turn: float = [7.0, -9.0, 12.0][i]
			var yaw := -deg_to_rad(angle + side * turn)
			var foot := Basis(Vector3.UP, -deg_to_rad(angle)) * Vector3(0, BANK_HEIGHT, -25.4)
			parts._look(mesh, &"", Parts.at(foot, Vector3.ONE, Vector3(0, yaw, 0)))
			var height: float = [8.0, 6.5, 5.0][i]
			Parts.camera_box(level, foot + Vector3.UP * (height * 0.5), Vector3(5.5, height, 5.5), yaw)
			parts._cast(Parts.box(Vector3(4.0, height * 0.75, 3.4)), Parts.at(foot + Vector3.UP * height * 0.375, Vector3.ONE, Vector3(0, yaw, 0)))
		var tree := Parts.model("village3_tree")
		if tree:
			for angle: float in [21.0, 28.0, 36.0]:
				var tree_foot := Basis(Vector3.UP, -deg_to_rad(side * angle)) * Vector3(0, BANK_HEIGHT, -29.0)
				var tree_yaw := deg_to_rad(side * angle * 3.0)
				parts._look(tree, &"", Parts.at(tree_foot, Vector3.ONE, Vector3(0, tree_yaw, 0)))
	parts._look_faces(bank)
	if not course.points.is_empty():
		parts._look(course.mesh(), &"", Transform3D.IDENTITY)


## Flowering lattice on the former notice?s solid.
static func trellis(parts: Hub, frame: Transform3D) -> void:
	var timber := Color("905834")
	for side: float in [-1.0, 1.0]:
		parts.paint(Parts.box(Vector3(0.16, 3.4, 0.34)), timber,
			frame.translated_local(Vector3(side * 1.62, 1.7, 0)))
	for i in 5:
		parts.paint(Parts.box(Vector3(3.24, 0.13, 0.18)), timber,
			frame.translated_local(Vector3(0, 0.35 + i * 0.73, 0)))
	parts.paint(Parts.box(Vector3(3.4, 0.56, 0.66)), timber, frame.translated_local(Vector3.UP * 0.28))
	parts.paint(Parts.box(Vector3(3.46, 0.12, 0.72)), INK, frame.translated_local(Vector3.UP * 0.55))
	var leaves := Hub.Faces.new()
	for i in 7:
		var x := -1.32 + i * 0.44
		var count := 7 if i in [0, 3, 6] else 9
		for j in count:
			var y := 0.69 + j * 0.29
			var center := Vector3(x + 0.09 * sin(i * 2.3 + j * 1.6), y, 0.19)
			var green := Color("367844") if (i + j) % 2 == 0 else Color("79a943")
			var tip := Vector3(0.28, 0.13 * cos(i + j), 0)
			var cross := Vector3(0, 0.19, 0)
			for side: float in [-1.0, 1.0]:
				var base := center + Vector3.BACK * side * 0.025
				var points := PackedVector3Array([base - tip, base + cross, base + tip, base - cross])
				leaves.add(points, Vector3.BACK * side, green)
	parts._look(Hub._colored_mesh(leaves.verts, leaves.normals, leaves.colors, leaves.indices), &"", frame)
	for i in 12:
		var x := -1.26 + (i % 4) * 0.84 + 0.09 * sin(i * 3.4)
		var y := 0.91 + floori(i / 4.0) * 0.83 + 0.16 * cos(i * 1.7)
		var petal := Color("eb6b55") if i % 3 != 1 else Color("fff7e5")
		var center := Vector2(x, y)
		for j in 5:
			var offset := Vector2.RIGHT.rotated(TAU * j / 5.0) * 0.115
			parts._look(Hub.flat_disc(center + offset, 0.11, petal, 0.24, 6), &"", frame)
		parts._look(Hub.flat_disc(center, 0.081, Color("efb157"), 0.25, 7), &"", frame)
	Parts.camera_box(parts._root, frame * Vector3(0, 0.31, 0), Vector3(3.46, 0.62, 0.72) * frame.basis.get_scale(), frame.basis.get_euler().y)
	parts._cast(Parts.box(Vector3(3.4, 3.4, 0.16)), frame.translated_local(Vector3.UP * 1.7))


## Retired poles and two lamps still have their original player solids.
## Put trunks on those footprints and protect their crowns from the camera.
static func kiosk_back(parts: Hub, frame: Transform3D) -> void:
	for i in 7:
		var timber := Color("905834") if i % 2 == 0 else Color("9b633d")
		var center := Vector3(0, 1.14 + i * 0.225, -0.15)
		parts.paint(Parts.box(Vector3(3.48, 0.222, 0.08)), timber, frame.translated_local(center))
	var paint := Color("fff1d6")
	var back := frame * Parts.at(Vector3(0, 1.81, -0.20), Vector3.ONE, Vector3(0, PI, 0))
	parts._look(Hub.flat_disc(Vector2(0, -0.12), 0.26, paint, 0.0), &"", back)
	for i in 4:
		var toe := Vector2((i - 1.5) * 0.22, 0.22 if i in [0, 3] else 0.36)
		parts._look(Hub.flat_disc(toe, 0.10, paint, 0.0, 10), &"", back)


static func tree_on_post(parts: Hub, level: Node3D, foot: Vector3, height: float, angle: float) -> void:
	var tree := Parts.model("village3_tree")
	var yaw := -deg_to_rad(angle)
	if tree == null:
		parts.paint(Parts.cylinder(0.16, 0.24, height, 7), Color("905834"), Parts.at(foot + Vector3.UP * height * 0.5))
		return
	var width := 0.52 if height > 4.0 else 0.43
	if absf(angle) > 130.0:
		height *= 0.75
	var pose := Parts.at(foot, Vector3(width, height / 5.0, width), Vector3(0, yaw, 0))
	parts._look(tree, &"", pose)
	parts._cast(Parts.cylinder(0.18, 0.22, height * 0.6, 6), Parts.at(foot + Vector3.UP * height * 0.3))
	Parts.camera_box(level, foot + Vector3.UP * height * 0.65, Vector3(width * 4.3, height * 0.7, width * 3.2), yaw)
