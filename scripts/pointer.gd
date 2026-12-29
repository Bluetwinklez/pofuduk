extends Control
## Small arrow that goes round the animal and points to a place in the world, with a picture of what
## is there, the rough way and whether it is higher or lower. Used by compass.gd and challenge_hud.gd.

const Icons := preload("res://scripts/icons.gd")
const Motion := preload("res://scripts/motion.gd")
const RADIUS := Vector2(150.0, 96.0)  ## of the ring the arrow runs on; flat like the ground
const HERE := 2.6  ## nearer than this the thing itself can be seen
const HIGHER := 1.8  ## more than this up or down gets a hint
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

## INF = nothing to show.
var target := Vector3.INF
## "treasure", "friend", "coin" or "" for no picture and no number.
var icon := ""
var tint := Color("ffc93c")

var _angle := 0.0
var _shown := false
var _font: Font


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = get_theme_font("font", "Button")


func is_shown() -> bool:
	return _shown


## Rough steps, so the number does not flicker: 1, 2 ... 10, 15, 20 ...
static func rough(metres: float) -> int:
	return maxi(roundi(metres), 1) if metres < 10.0 else roundi(metres / 5.0) * 5


## Angle on the screen, 0 = right, -90 degrees = up, for a way in the world.
static func screen_angle(way: Vector3, camera: Basis) -> float:
	var right := Vector3(camera.x.x, 0, camera.x.z).normalized()
	var ahead := Vector3.UP.cross(right)
	return Vector2(way.dot(right), -way.dot(ahead)).angle()


func _process(delta: float) -> void:
	var before := _shown
	var camera := get_viewport().get_camera_3d()
	var player := Game.player
	_shown = target.is_finite() and camera != null and is_instance_valid(player) and Game.is_playing()
	if _shown:
		var way := target - player.global_position
		var flat := Vector2(way.x, way.z).length()
		_shown = way.length() > HERE and not camera.is_position_behind(player.global_position)
		if _shown:
			var middle := camera.unproject_position(player.global_position + Vector3.UP * 0.5)
			position = (get_parent() as Control).get_global_transform().affine_inverse() * middle
			if flat > 0.6:
				var want := screen_angle(way, camera.global_basis)
				_angle = want if not before else lerp_angle(_angle, want, 1.0 - exp(-delta * 14.0))
	if _shown or before:
		queue_redraw()


func _draw() -> void:
	if not _shown:
		return
	var way := target - Game.player.global_position
	var out := Vector2.from_angle(_angle)
	var beat := 0.0 if Motion.reduced() else sin(Time.get_ticks_msec() / 190.0) * 5.0
	var spot := out * RADIUS + out * beat
	# The arrow turns with the way over the ground, not with the flat ring.
	var side := out.orthogonal()
	var tip := spot + out * 26.0
	var points := PackedVector2Array([tip, spot + side * 22.0 - out * 13.0, spot - out * 3.0, spot - side * 22.0 - out * 13.0])
	# A soft shadow instead of a line round it.
	draw_colored_polygon(Transform2D(0.0, Vector2(0, 5)) * points, Color(Tokens.INK, 0.3))
	draw_colored_polygon(points, tint)
	if icon == "":
		return
	# Picture and way beside the arrow, on the outer side.
	var text := "%d m" % rough(way.length())
	var hint := 0 if absf(way.y) < HIGHER else int(signf(way.y))
	var wide := 74.0 + _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + (26.0 if hint != 0 else 0.0)
	var middle := spot + Vector2(out.x * (wide * 0.5 + 34.0), out.y * 58.0)
	var rect := Rect2(middle - Vector2(wide, 46.0) * 0.5, Vector2(wide, 46.0))
	draw_style_box(_plate(), rect)
	var at := rect.position + Vector2(30.0, 23.0)
	match icon:
		"treasure": Icons.acorn(self, at, 34.0)
		"friend": Icons.paw(self, at, 34.0)
		_: Icons.coin(self, at, 34.0)
	draw_string(_font, rect.position + Vector2(54.0, 32.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Tokens.INK)
	if hint != 0:
		var spike := Vector2(rect.end.x - 24.0, middle.y)
		var up := Vector2(0, -hint)
		draw_colored_polygon(PackedVector2Array([spike + up * 12.0, spike - up * 8.0 + Vector2(11, 0), spike - up * 8.0 - Vector2(11, 0)]), tint)


static var _box: StyleBoxFlat


static func _plate() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.bg_color = Tokens.PAPER
		_box.shadow_color = Color(Tokens.INK, 0.2)
		_box.shadow_size = 6
		_box.set_corner_radius_all(23)
	return _box
