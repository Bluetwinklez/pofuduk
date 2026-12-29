extends Node3D
## Speech bubble over one villager at a time, turned to the camera. Hidden it costs nothing.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const BABBLE := true
const WIDTH := 3.1
const TEXT_HEIGHT := 0.25
const PAPER := Color(1.0, 0.99, 0.95)
const INK := Color(0.20, 0.17, 0.30)
## Within this distance in front of the goal board the player is reading it.
const BOARD_RANGE := 4.5
## The board in its own space, post to post.
const BOARD_LOW := Vector2(-1.8, 0.4)
const BOARD_HIGH := Vector2(1.8, 3.4)
## Toasts of the HUD end this far down the screen, and stay this long.
const TOAST_BOTTOM := 0.28
const TOAST_SECONDS := 2.5
## How far a bubble gives way downwards to a toast, metres.
const MOST_SHIFT := 1.2

var label: Label3D
## The goal board of the village; a bubble never lies over it while it is read.
var board: Node3D

var _tip := Vector3.ZERO
var _size := Vector2.ZERO
var _toast_left := 0.0

var _paper: MeshInstance3D
var _paint: StandardMaterial3D
var _faded := false
var _open := 0.0
var _wanted := false
var _clips: Array[int] = []
var _voice := 1.0
var _question := false
var _wait := 0.0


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
	Game.toast.connect(func(_text: String) -> void: _toast_left += TOAST_SECONDS)


## Shows a line with the tip of the bubble at `tip`.
func say(text: String, tip: Vector3, voice := 1.0) -> void:
	_tip = tip
	if label.text != text:
		_clips.clear()
		_voice = voice
		_question = text.ends_with("?")
		_wait = 0.0
		if BABBLE:
			var vowels: Array[int] = []
			for letter: String in text.to_lower():
				var index := "aeıioöuü".find(letter)
				if index >= 0:
					vowels.append(index % 5)
			var count := mini(8, vowels.size())
			for i in count:
				var at := roundi(float(i) * (vowels.size() - 1) / maxi(1, count - 1))
				_clips.append(vowels[at])
		label.text = text
		var font := ThemeDB.fallback_font
		var box := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size) * label.pixel_size
		label.position.y = 0.34 + box.y * 0.5
		_size = box + Vector2(0.36, 0.22)
		_paper.mesh = _sheet(_size, label.position.y)
		_open = 0.0
	_wanted = true


func hush() -> void:
	_wanted = false
	_clips.clear()


func _process(delta: float) -> void:
	if not _clips.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			var vowel: int = _clips.pop_front()
			var pitch := _voice * randf_range(0.97, 1.03)
			if _question and _clips.is_empty():
				pitch *= 1.25
			Sfx.babble(vowel, pitch)
			_wait += 0.13
	_toast_left = maxf(_toast_left - delta, 0.0)
	var eye := get_viewport().get_camera_3d()
	var shown := _wanted and not (eye != null and _covers_board(eye))
	_open = move_toward(_open, 1.0 if shown else 0.0, delta * 6.0)
	visible = _open > 0.0
	if not visible or eye == null:
		global_position = _tip
		return
	global_position = _tip - eye.global_basis.y * (_shift(eye) if _toast_left > 0.0 else 0.0)
	global_basis = eye.global_basis.orthonormalized().scaled(Vector3.ONE * maxf(ease(_open, 0.4), 0.01))
	_fade_instead()


## With reduced motion the bubble does not grow into place: it fades in.
func _fade_instead() -> void:
	var calm := preload("res://scripts/motion.gd").reduced()
	if not calm and not _faded:
		return
	_faded = calm
	if calm:
		global_basis = global_basis.orthonormalized()
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if calm else BaseMaterial3D.TRANSPARENCY_DISABLED
	_paint.albedo_color.a = _open if calm else 1.0
	label.modulate.a = _open if calm else 1.0


## True when the player stands before the board and the bubble would lie over it on the screen.
func _covers_board(eye: Camera3D) -> bool:
	if board == null or _size == Vector2.ZERO or not is_instance_valid(Game.player):
		return false
	var here := board.to_local(Game.player.global_position)
	if here.z <= 0.0 or Vector2(here.x, here.z).length() > BOARD_RANGE:
		return false
	var top := label.position.y + _size.y * 0.5
	var mine := _on_screen(eye, Transform3D(eye.global_basis.orthonormalized(), _tip), Vector2(-_size.x * 0.5, 0), Vector2(_size.x * 0.5, top))
	var theirs := _on_screen(eye, board.global_transform, BOARD_LOW, BOARD_HIGH)
	return mine.has_area() and theirs.has_area() and mine.intersects(theirs)


## Screen rectangle of a flat rectangle in the XY plane of `space`; empty when behind the camera.
func _on_screen(eye: Camera3D, space: Transform3D, low: Vector2, high: Vector2) -> Rect2:
	var out := Rect2()
	var first := true
	for corner: Vector2 in [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]:
		var point := space * Vector3(corner.x, corner.y, 0)
		if eye.is_position_behind(point):
			return Rect2()
		var on := eye.unproject_position(point)
		out = Rect2(on, Vector2.ZERO) if first else out.expand(on)
		first = false
	return out


## Metres the bubble moves down so that its top stays under a toast.
func _shift(eye: Camera3D) -> float:
	var up := eye.global_basis.y.normalized()
	var top := _tip + up * (label.position.y + _size.y * 0.5)
	if eye.is_position_behind(top) or eye.is_position_behind(_tip):
		return 0.0
	var at := eye.unproject_position(top).y
	var over := get_viewport().get_visible_rect().size.y * TOAST_BOTTOM - at
	var per_metre := (eye.unproject_position(_tip).y - at) / maxf(_tip.distance_to(top), 0.01)
	return 0.0 if over <= 0.0 or per_metre <= 0.0 else minf(over / per_metre, MOST_SHIFT)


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
