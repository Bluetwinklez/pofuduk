extends Node3D
## The papers on the goal board: three goals (level, reward, task), and below them a stamp for every
## finished one, ten to a row; a full row starts again in the next colour. One mesh and one text.
## From afar only a large heading and a simple mark on every paper show (small text would be noise);
## the full text fades in close by.
## Changes by itself when a goal is finished in the village.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const Decor := preload("res://scripts/things/hub_decor.gd")

const HEADING := "Hedefler"
const FIRST_Y := 2.48
const STEP := 0.70
const STAMPS_Y := 0.56
const STAMPS := 10
const INK := Color(0.20, 0.17, 0.30)
const STAMP_COLORS: Array[Color] = [Color(0.93, 0.36, 0.36), Color(0.30, 0.62, 0.86), Color(0.56, 0.42, 0.86), Color(1.0, 0.76, 0.16)]
const NO_STAMP := Color(0.50, 0.33, 0.22)
## The text is whole within the first distance of the camera or of the player and gone past the
## second. The camera follows some 6 m behind the player, so both are asked.
const EYE_NEAR := Vector2(5.0, 6.0)
const PLAYER_NEAR := Vector2(2.4, 3.0)
## The bars that stand for the lines of a goal, from afar.
const BAR := Color(0.45, 0.42, 0.56)

var texts: Label3D
## The heading alone, large, for the view from afar.
var heading: Label3D
## Stamps shown in the row now.
var stamps := 0

var _papers: MeshInstance3D
var _paint: StandardMaterial3D
var _near_mesh: ArrayMesh
var _far_mesh: ArrayMesh
var _far := true


func _ready() -> void:
	_paint = HubParts.unshaded(Color.WHITE, true)
	_papers = MeshInstance3D.new()
	_papers.name = "Papers"
	_papers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_papers)
	texts = Label3D.new()
	texts.name = "Texts"
	texts.font_size = 72
	texts.outline_size = 0
	texts.modulate = INK
	texts.outline_modulate = INK
	texts.double_sided = false
	texts.position = Vector3(0, FIRST_Y - STEP * 0.75 - 0.02, 0.12)
	add_child(texts)
	heading = Label3D.new()
	heading.name = "Heading"
	heading.font_size = 96
	heading.outline_size = 0
	heading.modulate = INK
	heading.double_sided = false
	heading.position = Vector3(0, FIRST_Y + STEP * 0.75, 0.12)
	add_child(heading)
	Game.goals.fill()
	Game.goals.changed.connect(refresh)
	refresh()


## 1 where the full text is read, 0 where the marks stand for it. `far`: from the camera.
func closeness(far: float) -> float:
	var close := 1.0 - smoothstep(EYE_NEAR.x, EYE_NEAR.y, far)
	if is_instance_valid(Game.player):
		var way := to_local(Game.player.global_position) * scale
		# From behind there is nothing to read.
		if way.z > 0.0:
			close = maxf(close, 1.0 - smoothstep(PLAYER_NEAR.x, PLAYER_NEAR.y, Vector2(way.x, way.z).length()))
	return close


## `shown`: how much of the board's writing is seen at all; `close` as of closeness().
func show_far(shown: float, close: float) -> void:
	var alpha := snappedf(shown * (1.0 - close), 0.125)
	heading.visible = alpha > 0.0
	if heading.visible and heading.modulate.a != alpha:
		heading.modulate.a = alpha
	if _far != (close < 0.5):
		_far = close < 0.5
		_papers.mesh = _far_mesh if _far else _near_mesh


## Text of one paper, two lines.
static func paper_text(goal: Dictionary) -> String:
	var count: String = Game.goals.progress_text(goal)
	return Game.tr("%s  •  +%d altın") % [Game.goals.place_name(goal), Game.goals.reward(goal)] \
			+ "\n" + Game.goals.task_text(goal) + ("" if count == "" else "  %s" % count)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh()


func refresh() -> void:
	var lines := PackedStringArray([tr(HEADING)])
	for goal: Dictionary in Game.goals.active():
		lines.append(paper_text(goal))
	while lines.size() <= Game.goals.ACTIVE:
		lines.append("\n")
	texts.text = "\n".join(lines)
	heading.text = tr(HEADING)
	# The longest line gives the size, the paper the distance of the lines.
	var font := ThemeDB.fallback_font
	var widest := 1.0
	for line in texts.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, texts.font_size).x)
	texts.pixel_size = minf(3.0 / widest, 0.24 / texts.font_size)
	texts.line_spacing = STEP * 0.5 / texts.pixel_size - font.get_height(texts.font_size)
	var wide := font.get_string_size(heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, heading.font_size).x
	heading.pixel_size = minf(1.8 / wide, 0.46 / heading.font_size)
	_draw_papers()


func _draw_papers() -> void:
	var done: int = Game.goals.done_count()
	stamps = 0 if done == 0 else (done - 1) % STAMPS + 1
	var row := maxi(done - 1, 0) / STAMPS
	var fresh: Color = STAMP_COLORS[mini(row, STAMP_COLORS.size() - 1)]
	var under: Color = NO_STAMP if row == 0 else STAMP_COLORS[mini(row - 1, STAMP_COLORS.size() - 1)]
	var pieces: Array[Array] = []
	pieces.append([_card(1.9, STEP * 0.5 - 0.04, Decor.GOLD), &"", Parts.at(Vector3(0, FIRST_Y + STEP * 0.75, 0.09))])
	var shown: int = Game.goals.active().size()
	for i in shown:
		var y := FIRST_Y - STEP * i
		var lean := 0.012 * (1 - 2 * (i % 2))
		pieces.append([_card(3.16, STEP - 0.05, Decor.PAPER if i % 2 == 0 else Color(0.93, 0.97, 1.0)), &"", Parts.at(Vector3(0, y, 0.09), Vector3.ONE, Vector3(0, 0, lean))])
		pieces.append([HubParts.flat_disc(Vector2(-1.47, y + STEP * 0.5 - 0.12), 0.05, STAMP_COLORS[i], 0.115, 8), &"", Transform3D.IDENTITY])
	for i in STAMPS:
		var spot := Vector2((i - (STAMPS - 1) * 0.5) * 0.31, STAMPS_Y)
		pieces.append([HubParts.flat_disc(spot, 0.135, Decor.PAPER if i < stamps else NO_STAMP.lightened(0.12), 0.09, 12), &"", Transform3D.IDENTITY])
		pieces.append([HubParts.painted(Parts.model("hub_star"), fresh if i < stamps else under), &"", Parts.at(Vector3(spot.x, spot.y, 0.10), Vector3(0.22, 0.22, 0.1))])
	_near_mesh = Parts.merge(pieces)
	_near_mesh.surface_set_material(0, _paint)
	for i in shown:
		_add_marks(pieces, FIRST_Y - STEP * i, i)
	_far_mesh = Parts.merge(pieces)
	_far_mesh.surface_set_material(0, _paint)
	_papers.mesh = _far_mesh if _far else _near_mesh


## A star in the goal's colour, two bars for the two lines and a coin for the reward.
func _add_marks(pieces: Array[Array], y: float, i: int) -> void:
	var star := Vector2(-1.14, y - 0.02)
	var color: Color = STAMP_COLORS[i]
	pieces.append([HubParts.flat_disc(star, 0.25, color, 0.10, 12), &"", Transform3D.IDENTITY])
	var points := PackedVector2Array([star])
	for k in 11:
		points.append(star + Vector2.UP.rotated(TAU * k / 10.0) * (0.19 if k % 2 == 0 else 0.085) * Vector2(1, -1))
	var white := PackedColorArray()
	white.resize(points.size())
	white.fill(Color.WHITE)
	pieces.append([HubParts.face(points, white, 0.11), &"", Transform3D.IDENTITY])
	for row in 2:
		var long := [1.45, 1.05, 1.25][(i + row) % 3] as float
		pieces.append([_card(long, 0.13, BAR if row == 0 else BAR.lightened(0.35)), &"", Parts.at(Vector3(-0.76 + long * 0.5, y + 0.11 - 0.24 * row, 0.10))])
	pieces.append([HubParts.flat_disc(Vector2(1.18, y), 0.20, Decor.GOLD.darkened(0.3), 0.10, 12), &"", Transform3D.IDENTITY])
	pieces.append([HubParts.flat_disc(Vector2(1.18, y), 0.13, Decor.GOLD, 0.11, 12), &"", Transform3D.IDENTITY])


static func _card(width: float, height: float, color: Color) -> ArrayMesh:
	var w := width * 0.5
	var h := height * 0.5
	var colors := PackedColorArray()
	colors.resize(4)
	colors.fill(color)
	return HubParts.face(PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]), colors, 0.0)
