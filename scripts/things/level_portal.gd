extends Node3D
## Village gate to one level: an arch in the look of the level with a picture of it, a sign with
## its name, stars, treasures and best medal from the save, and a ring to stand in that starts it.
## A level without an entry in THEMES gets the plain arch in a colour of its own.
## The front is +Z.

const Parts := preload("res://scripts/level_parts.gd")
const CaveParts := preload("res://scripts/levels/parts_cave.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const SpotScript := preload("res://scripts/things/hub_spot.gd")
const Challenges := preload("res://scripts/things/challenge_list.gd")

## arch: model; sky, glow: picture from top to bottom; far, near: its hills; prop: model standing in
## the picture with its size; tint: the ring on the ground.
const THEMES := {
	"meadow": {"arch": "hub_gate_meadow", "sky": Color(0.30, 0.64, 0.96), "glow": Color(0.84, 0.95, 1.0),
		"far": Color(0.56, 0.82, 0.44), "near": Color(0.36, 0.70, 0.30), "sun": Color(1.0, 0.92, 0.45),
		"prop": "tree_round", "size": 0.36, "tint": Color(0.52, 0.86, 0.40)},
	"snow": {"arch": "hub_gate_snow", "sky": Color(0.28, 0.50, 0.88), "glow": Color(0.84, 0.93, 1.0),
		"far": Color(0.72, 0.84, 0.97), "near": Color(0.97, 0.99, 1.0), "sun": Color(1.0, 0.99, 0.92),
		"prop": "tree_pine", "size": 0.36, "tint": Color(0.62, 0.86, 1.0)},
	"forest": {"arch": "hub_gate_forest", "sky": Color(0.40, 0.28, 0.70), "glow": Color(1.0, 0.68, 0.52),
		"far": Color(0.46, 0.34, 0.62), "near": Color(0.24, 0.42, 0.40), "sun": Color(1.0, 0.86, 0.58),
		"prop": "mushroom", "size": 1.9, "tint": Color(0.82, 0.58, 0.96)},
	"desert": {"arch": "hub_gate_desert", "sky": Color(0.22, 0.60, 0.88), "glow": Color(1.0, 0.88, 0.62),
		"far": Color(0.90, 0.60, 0.40), "near": Color(0.95, 0.76, 0.46), "sun": Color(1.0, 0.70, 0.22),
		"prop": "desert_palm", "size": 0.42, "tint": Color(1.0, 0.80, 0.44)},
	"sky": {"arch": "hub_gate_sky", "sky": Color(0.46, 0.68, 0.98), "glow": Color(1.0, 0.80, 0.72),
		"far": Color(0.98, 0.76, 0.80), "near": Color(1.0, 0.95, 0.94), "sun": Color(1.0, 0.86, 0.40),
		"prop": "sky_turret", "size": 0.36, "tint": Color(1.0, 0.74, 0.80)},
	"palm": {"arch": "hub_gate_plain", "sky": Color("fbb49a"), "glow": Color("ffdfa2"),
		"far": Color("a05758"), "near": Color("28bdaf"), "sun": Color("fff896"),
		"prop": "desert_palm", "size": 0.46, "tint": Color("49e7cc")},
	"cave": {"arch": "", "sky": Color("40376c"), "glow": Color("8275b7"),
		"far": Color("695b8d"), "near": Color("4f6491"), "sun": Color("86dbed"),
		"prop": "", "size": 1.0, "tint": Color("75e1e8")},
	"lantern": {"arch": "hub_gate_lantern", "sky": Color(0.20, 0.22, 0.56), "glow": Color(0.62, 0.52, 0.86),
		"far": Color(0.42, 0.42, 0.76), "near": Color(0.28, 0.50, 0.62), "sun": Color(1.0, 0.95, 0.76),
		"prop": "lantern_stone", "size": 0.80, "tint": Color(1.0, 0.76, 0.36)},
}
const PICTURE_WIDTH := 3.9
const PICTURE_HEIGHT := 3.4
const SIGN_HEIGHT := 4.62
## Blue board of hub_sign between its side planks (model metres), and the widest a name may get.
const BOARD_WIDTH := 5.48
const NAME_WIDTH := 4.9
## The signs of the two middle gates are the farthest from the arrival: they are larger.
const MIDDLE_SIGN := 1.15
## Size of the whole gate. The sign has to stay in the picture when the player stands before it.
const SIZE := 0.86
const SPOT := Vector3(0, 0, 1.9)
const EMPTY := Color(0.36, 0.44, 0.64)
const MEDAL_COLORS: Array[Color] = [Color(0, 0, 0, 0), Color("c57b43"), Color("d5dde6"), Color("ffc928")]

## Set before the gate enters the tree: a Game.LEVELS entry and its place in the list.
var entry := {}
var index := 0

## What the sign shows.
var stars := 0
var treasures := 0
var medal := 0
var spot: Area3D
## Size of this gate's sign, see MIDDLE_SIGN.
var sign_scale := 1.0
## Shadow stand-ins in the space of the gate: the village draws those of all gates together.
var shadows: Array[Array] = []

var _open := true
## The two solids of the old arch's sides, and the body they are on.
var _sides: Array[Node] = []
var _across: Node


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var record := Game.level_record(entry.id)
	stars = int(record.stars)
	treasures = int(record.treasures)
	medal = clampi(record.medal, 0, 3)
	_open = Game.level_unlocked(entry.id)
	if absf(index - 2.5) < 1.0:
		sign_scale = MIDDLE_SIGN
	var theme := _theme()
	var parts := HubParts.new(self, "Arch")
	var arch: ArrayMesh = Parts.model("village_gate_%s" % entry.id) if HubParts.VILLAGE_NEW["gates"] and THEMES.has(entry.id) else null
	var village_gate := arch != null
	if entry.id == "cave":
		arch = _cave_arch()
	elif arch == null:
		arch = Parts.model(theme.arch)
	if arch:
		parts._look(arch, &"", Transform3D.IDENTITY)
		Parts.camera_box(self, Vector3(0, 3.44, -0.1) * SIZE, Vector3(3.6, 0.18, 0.5) * SIZE)
	if not village_gate:
		parts.paint(Parts.box(Vector3(PICTURE_WIDTH + 0.2, PICTURE_HEIGHT + 0.1, 0.16)), Color(0.60, 0.42, 0.30), Parts.at(Vector3(0, PICTURE_HEIGHT * 0.5, -0.34)))
	var plate := Parts.model("hub_sign")
	if plate:
		parts.portal_board(plate, _on_sign() * Parts.at(Vector3(0, SIGN_HEIGHT, 0.1)))
	for side: float in [-2.2, 2.2]:
		# The village arches are too narrow to carry the sign: its posts reach the ground, outside the
		# arch and inside the solid at the side.
		var reach := SIGN_HEIGHT - 0.65
		var long := reach if village_gate else 0.7
		var post_x := signf(side) * 2.6 if village_gate else side
		parts.paint(Parts.box(Vector3(0.18, long, 0.18)), Color(0.60, 0.42, 0.30), Parts.at(Vector3(post_x, reach - long * 0.5, -0.1)))
		parts.solid_box(Vector3(side * 1.05, 1.9, 0) * SIZE, Vector3(1.4, 3.8, 1.3) * SIZE)
		_sides.append(parts._body.get_child(-1))
		parts._cast(Parts.box(Vector3(1.0, 3.4, 0.8)), Parts.at(Vector3(side * 1.05, 1.7, 0)))
	parts.solid_box(Vector3(0, 1.9, -0.35) * SIZE, Vector3(PICTURE_WIDTH, 3.8, 0.5) * SIZE)
	_across = parts._body.get_child(-1)
	# The sign too, so that the camera does not slip into it.
	parts.solid_box(Vector3(0, SIGN_HEIGHT, 0.1) * SIZE, Vector3(5.8, 2.1, 0.5) * SIZE)
	parts._cast(Parts.box(Vector3(4.4, 1.2, 0.5)), Parts.at(Vector3(0, 3.0, -0.1)))
	parts._cast(Parts.box(Vector3(5.4, 1.8, 0.12)), Parts.at(Vector3(0, SIGN_HEIGHT, 0.1)))
	for piece in parts._pieces + parts._shadows:
		piece[2] = Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO) * piece[2]
	SpotScript.add_ring(parts, SPOT, theme.tint)
	parts.give_shadows(shadows)
	parts.finish()
	_build_picture(theme, village_gate)
	var name_label := HubParts.label(entry.name, 0.82 * SIZE * sign_scale, NAME_WIDTH * SIZE * sign_scale)
	name_label.name = "NameLabel"
	name_label.position = _on_sign() * Vector3(0, SIGN_HEIGHT + 0.42, 0.24) * SIZE
	add_child(name_label)
	spot = SpotScript.new()
	spot.name = "Spot"
	spot.position = SPOT
	spot.chosen.connect(_enter)
	add_child(spot)


## Another door is drawn in this arch's place (`frame` in the space of the gate): its own posts and
## what stands against them are the solid sides. The old, wider ones stopped the animal in the open.
## An open gate has nothing in its opening, so the animal walks through; the ring still enters the level.
func fit_sides(door: Mesh, frame: Transform3D) -> void:
	var body := _sides[0].get_parent()
	for node in _sides:
		node.free()
	_sides.clear()
	if _open:
		_across.free()
		_across = null
	# The snow door's posts are the slimmest against its crown: there the camera keeps to the old sides.
	if entry.id == "snow":
		for side: float in [-1.0, 1.0]:
			Parts.camera_box(self, Vector3(side * 2.31, 1.9, 0) * SIZE, Vector3(1.4, 3.8, 1.3) * SIZE)
	for part: PackedVector3Array in Parts.mesh_parts(door):
		var placed := frame * part
		var box := AABB(placed[0], Vector3.ZERO)
		for point in placed:
			box = box.expand(point)
		if box.size.y < 0.5 or box.position.y > 1.6:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = placed
		var node := CollisionShape3D.new()
		node.shape = shape
		body.add_child(node)


static func _cave_arch() -> ArrayMesh:
	var pieces: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 2.20, 0, 0)
		pieces.append([CaveParts.tint(Parts.box(Vector3(0.77, 3.66, 0.75)), Color("625b8d")), &"", Parts.at(base + Vector3.UP * 1.83)])
		pieces.append([CaveParts.crystal(base + Vector3(0, 0.13, 0.34), 0.33, 2.48, CaveParts.CYAN, Vector3(-side * 0.12, 0, 0)), &"", Transform3D.IDENTITY])
		pieces.append([CaveParts.crystal(base + Vector3(side * 0.38, 0, 0.27), 0.25, 1.56, CaveParts.VIOLET, Vector3(side * 0.32, 0, 0)), &"", Transform3D.IDENTITY])
	pieces.append([CaveParts.tint(Parts.box(Vector3(5.08, 0.45, 0.73)), Color("7e77a3")), &"", Parts.at(Vector3(0, 3.62, 0))])
	return Parts.merge(pieces)


## Grows what stands on the sign around its middle.
func _on_sign() -> Transform3D:
	var middle := Vector3(0, SIGN_HEIGHT, 0.1)
	return Transform3D(Basis.from_scale(Vector3.ONE * sign_scale), middle * (1.0 - sign_scale))


func _theme() -> Dictionary:
	if THEMES.has(entry.id):
		return THEMES[entry.id]
	var hue := fposmod(0.88 + index * 0.17, 1.0)
	return {"arch": "hub_gate_plain", "sky": Color.from_hsv(hue, 0.55, 0.85), "glow": Color.from_hsv(hue, 0.15, 1.0),
		"far": Color.from_hsv(hue, 0.45, 0.70), "near": Color.from_hsv(hue, 0.55, 0.55), "sun": Color(1.0, 0.95, 0.7),
		"prop": "", "size": 1.0, "tint": Color.from_hsv(hue, 0.4, 1.0)}


## The picture in the arch and the marks on the sign: one unshaded mesh.
func _build_picture(theme: Dictionary, village_gate: bool) -> void:
	var pieces: Array[Array] = []
	var half_width := 1.66 if village_gate else PICTURE_WIDTH * 0.5
	var z := -0.25
	var outline := PackedVector2Array([Vector2(-half_width, 0), Vector2(half_width, 0)])
	var colors := PackedColorArray([theme.glow, theme.glow])
	if village_gate:
		# A slight overlap into the jambs keeps the recessed picture flush with the reveal.
		var lower: Color = theme.glow
		var upper: Color = theme.sky
		for i in 9:
			var angle := PI * i / 8.0
			var rise := 1.31 * sin(angle)
			outline.append(Vector2(half_width * cos(angle), 1.62 + rise))
			colors.append(lower.lerp(upper, (1.62 + rise) / 2.93))
	else:
		outline.append(Vector2(half_width, PICTURE_HEIGHT))
		outline.append(Vector2(-half_width, PICTURE_HEIGHT))
		colors.append_array(PackedColorArray([theme.sky, theme.sky]))
	pieces.append([HubParts.face(outline, colors, z), &"", Transform3D.IDENTITY])
	if _open:
		_add_landscape(pieces, theme, village_gate, half_width, z)
	else:
		_add_lock(pieces, z)
	var marks: Array[Array] = []
	_add_marks(marks)
	for piece in marks:
		piece[2] = _on_sign() * piece[2]
		pieces.append(piece)
	var mesh := Parts.merge(pieces)
	mesh.surface_set_material(0, HubParts.unshaded(Color.WHITE, true))
	var node := MeshInstance3D.new()
	node.name = "Picture"
	node.mesh = mesh
	node.scale = Vector3.ONE * SIZE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _add_landscape(pieces: Array[Array], theme: Dictionary, village_gate: bool, half_width: float, z: float) -> void:
	var sun := Vector2(0.62, 2.14) if village_gate else Vector2(0.75, 2.25)
	pieces.append([HubParts.flat_disc(sun, 0.42, theme.sun, z + 0.01), &"", Transform3D.IDENTITY])
	pieces.append([_hills(half_width, 1.35, 0.28 if village_gate else 0.35, 0.6, theme.far, z + 0.02), &"", Transform3D.IDENTITY])
	pieces.append([_hills(half_width, 0.75, 0.22, 2.4, theme.near, z + 0.03), &"", Transform3D.IDENTITY])
	if entry.id == "cave":
		for i in 4:
			var x := -1.45 + i * 0.88
			var color: Color = [CaveParts.CYAN, CaveParts.VIOLET, CaveParts.AMBER][i % 3]
			var y := 0.60 + 0.16 * (i % 2)
			pieces.append([HubParts.face(PackedVector2Array([Vector2(x - 0.24, y), Vector2(x + 0.22, y),
				Vector2(x + 0.28, y + 0.88), Vector2(x, y + 1.25), Vector2(x - 0.24, y + 0.79)]),
				PackedColorArray([color.darkened(0.32), color, color, color.lightened(0.57), color]), z + 0.08),
				&"", Transform3D.IDENTITY])
	if theme.prop != "" and not village_gate:
		var prop := HubParts.front(Parts.model(theme.prop))
		if prop:
			var flat := Vector3(1, 1, 0.05) * float(theme.size)
			pieces.append([prop, &"", Parts.at(Vector3(-0.85, 0.62, z + 0.12), flat)])
			pieces.append([prop, &"", Parts.at(Vector3(0.75, 0.42, z + 0.14), flat * 1.25)])


static func _add_lock(pieces: Array[Array], z: float) -> void:
	var panel := Color("252d40")
	var metal := Color("f5e5ad")
	pieces.append([HubParts.flat_disc(Vector2(0, 1.47), 1.16, panel, z + 0.02, 12), &"", Transform3D.IDENTITY])
	pieces.append([HubParts.flat_disc(Vector2(0, 1.79), 0.52, metal, z + 0.03, 12), &"", Transform3D.IDENTITY])
	pieces.append([HubParts.flat_disc(Vector2(0, 1.79), 0.32, panel, z + 0.04, 12), &"", Transform3D.IDENTITY])
	var plate := PackedVector2Array([Vector2(-0.7, 0.81), Vector2(0.7, 0.81), Vector2(0.7, 1.66), Vector2(-0.7, 1.66)])
	pieces.append([HubParts.face(plate, PackedColorArray([metal, metal, metal, metal]), z + 0.05), &"", Transform3D.IDENTITY])
	pieces.append([HubParts.flat_disc(Vector2(0, 1.25), 0.13, panel, z + 0.06, 8), &"", Transform3D.IDENTITY])


func _hills(half_width: float, height: float, wave: float, start: float, color: Color, z: float) -> ArrayMesh:
	var points := PackedVector2Array([Vector2(0, 0), Vector2(half_width, 0)])
	for i in 13:
		var t := 1.0 - i / 12.0
		points.append(Vector2((2.0 * t - 1.0) * half_width, height + wave * sin(start + t * 6.5)))
	points.append(Vector2(-half_width, 0))
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	return HubParts.face(points, colors, z)


## Three stars, three acorns and the medal, side by side in the lower half of the sign.
func _add_marks(pieces: Array[Array]) -> void:
	var y := SIGN_HEIGHT - 0.44
	var x := -2.2 if medal > 0 else -1.75
	for i in 3:
		_mark(pieces, "hub_star", Vector3(x, y, 0.28), 0.68, stars & (1 << i) != 0)
		x += 0.66
	x += 0.24
	for i in Game.TREASURES_PER_LEVEL:
		_mark(pieces, "hub_nut", Vector3(x, y, 0.30), 0.62, treasures & (1 << i) != 0)
		x += 0.58
	if medal > 0:
		x += 0.12
		pieces.append([HubParts.flat_disc(Vector2(x, y), 0.34, MEDAL_COLORS[medal].darkened(0.35), 0.24), &"", Transform3D.IDENTITY])
		pieces.append([HubParts.flat_disc(Vector2(x, y), 0.28, MEDAL_COLORS[medal], 0.25), &"", Transform3D.IDENTITY])
		pieces.append([HubParts.flat_disc(Vector2(x, y), 0.13, MEDAL_COLORS[medal].lightened(0.5), 0.26), &"", Transform3D.IDENTITY])
	# One small disc for every challenge of the level that was won, in the colour of its medal: pins
	# on the upper edge of the sign.
	var won: Array[int] = Challenges.medals(entry.id).filter(func(one: int) -> bool: return one > 0)
	for i in won.size():
		var at := Vector2((i - (won.size() - 1) * 0.5) * 0.52, y + 1.30)
		pieces.append([HubParts.flat_disc(at, 0.21, MEDAL_COLORS[won[i]].darkened(0.35), 0.50, 8), &"", Transform3D.IDENTITY])
		pieces.append([HubParts.flat_disc(at, 0.15, MEDAL_COLORS[won[i]], 0.51, 8), &"", Transform3D.IDENTITY])


func _mark(pieces: Array[Array], model_name: String, pos: Vector3, size: float, held: bool) -> void:
	var acorn := model_name == "hub_nut"
	var tone := (Color("f0b45e") if acorn else Color("ffd453")) if held else EMPTY
	pieces.append([HubParts.progress_mark(acorn, tone), &"", Parts.at(pos, Vector3.ONE * size)])


func _enter() -> void:
	# A card choice may already have queued the next scene before this ring's last tick.
	if not Game.in_hub:
		return
	if not _open:
		Game.toast.emit(tr("Önce: %s") % Game.level_name(entry.needs))
		return
	Sfx.play(&"gate")
	Game.set_level(entry.id, true)
