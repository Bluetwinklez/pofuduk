extends Node3D
## Speech bubble over one villager at a time, turned to the camera. Hidden it costs nothing.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const WIDTH := 3.1
const TEXT_HEIGHT := 0.25
const PAPER := Color(1.0, 0.99, 0.95)
const INK := Color(0.20, 0.17, 0.30)

var label: Label3D

var _paper: MeshInstance3D
var _paint: StandardMaterial3D
var _open := 0.0
var _wanted := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_paint = HubParts.unshaded(Color.WHITE, true)
	_paper = MeshInstance3D.new()
	_paper.name = "Paper"
	_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_paper)
	label = Label3D.new()
	label.name = "Line"
	label.font_size = 72
	label.outline_size = 0
	label.modulate = INK
	label.pixel_size = TEXT_HEIGHT / label.font_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.width = WIDTH / label.pixel_size
	label.position.z = 0.03
	add_child(label)
	visible = false


## Shows a line with the tip of the bubble at `tip`.
func say(text: String, tip: Vector3) -> void:
	global_position = tip
	if label.text != text:
		label.text = text
		var font := ThemeDB.fallback_font
		var box := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size) * label.pixel_size
		label.position.y = 0.34 + box.y * 0.5
		_paper.mesh = _sheet(box + Vector2(0.36, 0.22), label.position.y)
		_open = 0.0
	_wanted = true


func hush() -> void:
	_wanted = false


func _process(delta: float) -> void:
	_open = move_toward(_open, 1.0 if _wanted else 0.0, delta * 6.0)
	visible = _open > 0.0
	var eye := get_viewport().get_camera_3d()
	if not visible or eye == null:
		return
	global_basis = eye.global_basis.orthonormalized().scaled(Vector3.ONE * maxf(ease(_open, 0.4), 0.01))


## Rounded sheet with a tip that points down to the origin.
func _sheet(size: Vector2, middle: float) -> ArrayMesh:
	var points := PackedVector2Array()
	var round := 0.16
	for corner in 4:
		var side := Vector2(1 if corner in [0, 3] else -1, 1 if corner < 2 else -1)
		for k in 5:
			points.append(Vector2(0, middle) + side * (size * 0.5 - Vector2.ONE * round) + Vector2.RIGHT.rotated(PI * 0.5 * (corner + k / 4.0)) * round)
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(PAPER)
	var low := middle - size.y * 0.5 + 0.02
	var tip := PackedVector2Array([Vector2(0, 0), Vector2(0.16, low), Vector2(-0.16, low)])
	var pieces: Array[Array] = [[HubParts.face(points, colors, 0.0), &"", Transform3D.IDENTITY],
		[HubParts.face(tip, colors.slice(0, 3), 0.0), &"", Transform3D.IDENTITY]]
	var mesh := Parts.merge(pieces)
	mesh.surface_set_material(0, _paint)
	return mesh
