extends Node3D
## The static ornaments join the existing plaza mesh. Switching them costs no extra draw calls.

const Extras := preload("res://scripts/extras.gd")
const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")
const BOX_PLACE := Vector3(-5.0, 0, 2.7)
const WOOD := Color("8c5a60")
const TRIM := Color("e3ab6d")

var plaza: MeshInstance3D
var _base: Mesh
var _ornaments: Dictionary[String, ArrayMesh] = {}
var _audio: AudioStreamPlayer3D
var _box_on := false


func _ready() -> void:
	_base = plaza.mesh
	_audio = AudioStreamPlayer3D.new()
	_audio.position = BOX_PLACE + Vector3.UP * 0.72
	_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(_audio)
	Game.village_treats_changed.connect(refresh)
	Game.state_changed.connect(func(_state: int) -> void: _update_audio())
	refresh()


func refresh() -> void:
	var pieces: Array[Array] = [[_base, &"", Transform3D.IDENTITY]]
	for id: String in Extras.TREATS:
		if not Extras.treat_on(id):
			continue
		if not _ornaments.has(id):
			_ornaments[id] = _build(id)
		pieces.append([_ornaments[id], &"", Transform3D.IDENTITY])
	if pieces.size() == 1:
		plaza.mesh = _base
	else:
		var mesh := Parts.merge(pieces)
		mesh.surface_set_material(0, _base.surface_get_material(0))
		plaza.mesh = mesh
	_box_on = Extras.treat_on("music_box")
	set_process(_box_on)
	_update_audio()


func _process(_delta: float) -> void:
	_update_audio()


func _update_audio() -> void:
	if _box_on and Game.is_playing() and not Sfx.muted and Sfx.music_volume > 0.0 and is_instance_valid(Game.player):
		var player: Node3D = Game.player
		var distance: float = INF
		if player.is_inside_tree() and not player.is_queued_for_deletion():
			distance = player.global_position.distance_to(_audio.global_position)
		if distance < 5.0:
			var gain: float = (1.0 - smoothstep(1.0, 5.0, distance)) * Sfx.music_volume
			_audio.volume_db = -13.0 + linear_to_db(maxf(gain, 0.0001))
			if not _audio.playing:
				if _audio.stream == null:
					_audio.stream = Sfx.village_music_box()
				_audio.play()
			return
	if _audio.playing:
		_audio.stop()


static func _build(id: String) -> ArrayMesh:
	var pieces: Array[Array] = []
	match id:
		"balloons":
			_balloons(pieces)
		"lanterns":
			_lanterns(pieces)
		"music_box":
			_music_box(pieces)
		"flowers":
			_flowers(pieces)
	return Parts.merge(pieces)


static func _balloons(pieces: Array[Array]) -> void:
	var colors: Array[Color] = [Color("ed79a4"), Color("78dac8"), Color("ffbd63")]
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(5.5 * side, 0, 1.4)
		_piece(pieces, Parts.box(Vector3(0.4, 0.18, 0.4)), WOOD, Parts.at(foot + Vector3.UP * 0.09))
		for i: int in colors.size():
			var end := foot + Vector3((i - 1) * 0.43, 1.78 + 0.33 * (i % 2), -0.12 * i)
			pieces.append([_balloon(colors[i]), &"", Parts.at(end)])
			_ribbon(pieces, foot + Vector3.UP * 0.18, end, 0.026, TRIM)


static func _balloon(color: Color) -> ArrayMesh:
	var faces := HubParts.Faces.new()
	for i: int in 6:
		var a := Vector3(0.25, 0, 0).rotated(Vector3.UP, TAU * i / 6.0) + Vector3.UP * 0.38
		var b := Vector3(0.25, 0, 0).rotated(Vector3.UP, TAU * (i + 1) / 6.0) + Vector3.UP * 0.38
		for tip: Vector3 in [Vector3.ZERO, Vector3.UP * 0.65]:
			var outward := ((a + b) * 0.5 - Vector3.UP * 0.38 + Vector3.UP * (tip.y - 0.38) * 0.4).normalized()
			faces.add(PackedVector3Array([a, b, tip]), outward, Color(color, Parts.MODEL_ALPHA))
	return Parts._colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices)


static func _lanterns(pieces: Array[Array]) -> void:
	var left := Vector3(-3.4, 3.04, -4.55)
	var right := Vector3(3.4, 3.04, -4.55)
	for end: Vector3 in [left, right]:
		_line(pieces, Vector3(end.x, 0, end.z), end, 0.12, WOOD)
	var last := left
	for i: int in range(1, 5):
		var along: float = i / 5.0
		var point := left.lerp(right, along) - Vector3.UP * (0.64 * sin(PI * along))
		_ribbon(pieces, last, point, 0.032, WOOD, Vector3.UP)
		_piece(pieces, Parts.box(Vector3(0.28, 0.32, 0.28)), Color("ffd685"), Parts.at(point - Vector3.UP * 0.19))
		_piece(pieces, Parts.cylinder(0.065, 0.24, 0.12, 4), WOOD, Parts.at(point - Vector3.UP * 0.02))
		last = point
	_ribbon(pieces, last, right, 0.032, WOOD, Vector3.UP)


static func _music_box(pieces: Array[Array]) -> void:
	_piece(pieces, Parts.box(Vector3(0.48, 0.52, 0.44)), WOOD, Parts.at(BOX_PLACE + Vector3.UP * 0.26))
	_piece(pieces, Parts.box(Vector3(0.77, 0.28, 0.56)), Color("608d93"), Parts.at(BOX_PLACE + Vector3.UP * 0.64))
	_piece(pieces, Parts.box(Vector3(0.77, 0.08, 0.55)), WOOD,
		Parts.at(BOX_PLACE + Vector3(0, 0.99, -0.17), Vector3.ONE, Vector3(-1.05, 0, 0)))
	for i: int in 4:
		var start := BOX_PLACE + Vector3((i - 1.5) * 0.105, 0.789, -0.14)
		_ribbon(pieces, start, start + Vector3.BACK * (0.33 - i * 0.04), 0.075, TRIM, Vector3.RIGHT)


static func _flowers(pieces: Array[Array]) -> void:
	var colors: Array[Color] = [Color("fc83a6"), Color("b9a1f1"), Color("ffe375")]
	for side: float in [-1.0, 1.0]:
		for i: int in 5:
			var foot := Vector3(side * (3.8 + 0.39 * i), 0, 4.6 + 0.3 * (i % 2))
			var top := foot + Vector3.UP * (0.28 + 0.09 * (i % 3))
			_ribbon(pieces, foot, top, 0.055, Color("5eae58"))
			var face := HubParts.flat_disc(Vector2.ZERO, 0.18, Color(colors[i % colors.size()], Parts.MODEL_ALPHA), 0.0, 6)
			pieces.append([face, &"", Parts.at(top, Vector3.ONE, Vector3(-0.85, 0, 0))])


static func _ribbon(pieces: Array[Array], a: Vector3, b: Vector3, width: float, color: Color, across := Vector3.RIGHT) -> void:
	var edge := across * width * 0.5
	var normal := across.cross(b - a).normalized()
	var corners := PackedVector3Array([a - edge, a + edge, b + edge, b - edge])
	var faces := HubParts.Faces.new()
	for side: float in [-1.0, 1.0]:
		faces.add(corners, normal * side, Color(color, Parts.MODEL_ALPHA))
	pieces.append([Parts._colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices), &"", Transform3D.IDENTITY])


static func _line(pieces: Array[Array], a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.BACK).normalized()
	var basis := Basis(side, axis, side.cross(axis))
	_piece(pieces, Parts.box(Vector3(width, a.distance_to(b), width)), color, Transform3D(basis, (a + b) * 0.5))


static func _piece(pieces: Array[Array], mesh: Mesh, color: Color, pose: Transform3D) -> void:
	pieces.append([HubParts.painted(mesh, Color(color, Parts.MODEL_ALPHA)), &"", pose])
