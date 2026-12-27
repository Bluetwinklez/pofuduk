extends Node3D
## Freed friends that live in the village, up to three for every level: the first stands and waves,
## the second walks a short way, the third sits by the fire. One more animal, the host, is always
## there. Near the player they turn, wave and say something (hub_talk.gd). No collision, no shadow.
##
## All animals of a level are one MultiMesh (one draw call), with the hat of their level; only
## transforms move. While all of them are far from the camera they are the soft blobs of the cages.

const PlayerModel := preload("res://scripts/player_model.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Calm := preload("res://scripts/motion.gd")
const Talk := preload("res://scripts/things/hub_talk.gd")
const BubbleScript := preload("res://scripts/things/hub_bubble.gd")

## Beyond this a group is drawn with the far mesh.
const FAR := 9.4
const MOST_OF_LEVEL := 3
const GREET := 3.6
## While the player dances everybody this near joins in: some raise both paws, some clap.
const JOIN := 6.5
const JOIN_SECONDS := 0.8
## A line stays this long; when all were said the villager is quiet until the player went away.
const LINE_SECONDS := 4.5
const SIZE := 0.92
const WALK_SPEED := 0.75
const WALK_REST := 2.6
enum Habit { STAND, WALK, SIT }

## Level -> [animal, hat]. Friends of a level without a row look like the host and are drawn with
## him, which saves a draw call. HOST and SPARE step in where the player is that animal.
const LOOKS := {
	"meadow": ["rabbit", "flowers"], "snow": ["penguin", "pompom"], "forest": ["frog", "mushroom"],
	"desert": ["cat", "straw"], "sky": ["chick", "party"],
}
const HOST := ["fox", "cap"]
const SPARE := "fox"
const HOST_SPARE := "cat"
const PAWS := {"chick": Color(1.0, 0.78, 0.16), "cat": Color(1.0, 0.66, 0.30), "rabbit": Color(0.98, 0.95, 0.96),
	"frog": Color(0.42, 0.78, 0.30), "fox": Color(0.96, 0.48, 0.16), "penguin": Color(0.20, 0.28, 0.52)}

## For every level [stand, walk from, walk to]. Set before entering the tree, like the others.
var places: Array[Array] = []
## Seats at the fire, one per level, and the fire itself.
var seats: Array[Vector3] = []
var fire := Vector3.ZERO
var host_place := Vector3.ZERO
## Freed friends that live here, without the host.
var count := 0
## How many sit at the fire.
var sitting := 0
var bubble: Node3D
## Who speaks now, -1 = nobody.
var speaker := -1

## Each {habit, home, goal, level, number, group, slot, pos, yaw, lines, line}.
var _folk: Array[Dictionary] = []
## Each {level, node, multi, size, meshes}.
var _groups: Array[Dictionary] = []
var _paws: MultiMesh
var _smile: MeshInstance3D
var _smile_animal := ""
var _time := 0.0
var _line_time := 0.0
var _joined := 0.0  ## how long somebody has danced along
static var _meshes := {}


## Friends rescued over all levels (the best run of each).
static func rescued() -> int:
	var total := 0
	for entry in Game.LEVELS:
		total += int(Game.level_record(entry.id).best_friends)
	return total


## Villagers of a level with this many freed friends: one for every two, at least one after the first.
static func wanted(friends: int) -> int:
	return mini(ceili(friends / 2.0), MOST_OF_LEVEL)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add(Habit.STAND, "", 0, host_place, host_place, _add_group("Host", ""))
	for i in mini(Game.LEVELS.size(), places.size()):
		var id: String = Game.LEVELS[i].id
		var here := wanted(int(Game.level_record(id).best_friends))
		if here == 0:
			continue
		var group := _add_group("Friends_" + id, id) if LOOKS.has(id) else 0
		_add(Habit.STAND, id, 0, places[i][0], places[i][0], group)
		if here > 1:
			_add(Habit.WALK, id, 1, places[i][1], places[i][2], group)
		if here > 2 and i < seats.size():
			_add(Habit.SIT, id, 2, seats[i], seats[i], group)
			sitting += 1
	count = _folk.size() - 1
	for group in _groups:
		group.multi.instance_count = group.size
	_paws = MultiMesh.new()
	_paws.transform_format = MultiMesh.TRANSFORM_3D
	_paws.use_colors = true
	_paws.mesh = _paw_mesh()
	_paws.instance_count = _folk.size() * 2
	_paws.visible_instance_count = 0
	_node("Paws", _paws)
	_smile = PlayerModel.make_lids()
	add_child(_smile)
	_dress()
	bubble = BubbleScript.new()
	bubble.name = "Bubble"
	add_child(bubble)
	Game.character_changed.connect(func(_id: String) -> void: _dress())
	_process(0.0)


func _add_group(node_name: String, level: String) -> int:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	_groups.append({"level": level, "multi": multi, "node": _node(node_name, multi), "size": 0, "meshes": [], "animal": ""})
	return _groups.size() - 1


func _node(node_name: String, multi: MultiMesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _add(habit: Habit, level: String, number: int, home: Vector3, goal: Vector3, group: int) -> void:
	var look := fire - home if habit == Habit.SIT else (Vector3(0, 0, 12.0) - home if level == "" else -home)
	_folk.append({"habit": habit, "level": level, "number": number, "home": home, "goal": goal, "group": group, "slot": _groups[group].size,
		"pos": home, "yaw": atan2(-look.x, -look.z), "wave": 0.0, "line": 0})
	_groups[group].size += 1


## Every animal except the one the player is looking at.
func _dress() -> void:
	var taken := Game.shown_character_id()
	for group in _groups:
		var look: Array = HOST if group.level == "" else LOOKS.get(group.level, HOST)
		var animal: String = look[0]
		if animal == taken:
			animal = HOST_SPARE if group.level == "" else SPARE
		elif group.level == "" and taken != "fox" and _groups.any(func(other: Dictionary) -> bool: return other.level != "" and LOOKS.get(other.level, HOST)[0] == taken):
			# The spare animal of a level is a fox already.
			animal = HOST_SPARE
		group.animal = animal
		group.meshes = _meshes_of(animal, look[1])
		group.multi.mesh = group.meshes[1]


## [near, far] with the hat on, made once.
static func _meshes_of(animal: String, hat: String) -> Array:
	var key := animal + "/" + hat
	if not _meshes.has(key):
		var spot: Dictionary = PlayerModel.HAT_SPOTS.get(key, PlayerModel.HAT_SPOTS[animal])
		var tilt: Vector3 = spot.tilt
		var place := Parts.at(spot.at, Vector3.ONE * float(spot.size), Vector3(deg_to_rad(tilt.x), deg_to_rad(tilt.y), deg_to_rad(tilt.z)))
		var pair := []
		for body: Mesh in PlayerModel.friend(animal):
			var pieces: Array[Array] = [[body, &"", Transform3D.IDENTITY]]
			var top := PlayerModel.model("hat_" + hat)
			if top:
				pieces.append([top, &"", place])
			var mesh := Parts.merge(pieces)
			mesh.surface_set_material(0, body.surface_get_material(0))
			pair.append(mesh)
		_meshes[key] = pair
	return _meshes[key]


static func _paw_mesh() -> Mesh:
	if not _meshes.has("paw"):
		var mesh := Parts.ball(0.1, 7)
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.roughness = 0.85
		mesh.material = look
		_meshes["paw"] = mesh
	return _meshes["paw"]


func _process(delta: float) -> void:
	_time += delta
	var here := Game.player.global_position if is_instance_valid(Game.player) else Vector3.INF
	var nearest := _nearest(here)
	_speak(nearest, delta)
	_smile.hide()
	var waving := 0
	var together := false
	for i in _folk.size():
		var one := _folk[i]
		var joins: bool = Game.dance != "" and here.distance_to(one.pos) < JOIN
		together = together or joins
		var greets := i == nearest or joins
		var place := _sit(one, i) if one.habit == Habit.SIT else _stand(one, i, greets, here, delta)
		_groups[one.group].multi.set_instance_transform(one.slot, place)
		if i == nearest and Game.is_playing():
			_greeting_face(one.group, place)
		if joins:
			waving = _dance_along(one, i, place, waving, delta)
			continue
		# Waves to the player, and now and then just so.
		var wants: bool = greets or (one.habit != Habit.WALK and fposmod(_time * 0.13 + i * 0.37, 1.0) < 0.2)
		one.wave = move_toward(one.wave, 1.0 if wants else 0.0, delta * 4.0)
		if one.wave > 0.0:
			var swing := 0.55 * sin(_time * 9.0 + i)
			var arm := Basis(Vector3.BACK, -0.5 + swing) * Basis.from_scale(Vector3(0.85, 2.1, 0.85) * one.wave)
			_paws.set_instance_transform(waving, place * Transform3D(arm, Vector3(0.40, 0.66, -0.06) + Vector3(sin(0.5 - swing), cos(0.5 - swing), 0) * 0.13))
			_paws.set_instance_color(waving, PAWS.get(_groups[one.group].animal, Color.WHITE))
			waving += 1
	_paws.visible_instance_count = waving
	_count_dance(together, delta)
	_choose_meshes()


## Only the villager greeting the player needs a face mesh.
func _greeting_face(group_index: int, place: Transform3D) -> void:
	var group: Dictionary = _groups[group_index]
	var eye := get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_squared_to(to_global(place.origin)) > FAR * FAR:
		return
	if _smile_animal != group.animal:
		_smile_animal = group.animal
		_smile.mesh = PlayerModel.greeting_mesh(_smile_animal)
	_smile.transform = place
	_smile.show()


## Both paws up and swinging, or clapping before the chest. Returns the number of paws so far.
func _dance_along(one: Dictionary, i: int, place: Transform3D, paws: int, delta: float) -> int:
	one.wave = move_toward(one.wave, 1.0, delta * 5.0)
	var beat := _time * (5.0 if Calm.reduced() else 9.0) + i
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (0.09 + 0.17 * absf(sin(beat))), 0.52, -0.40)
		var size := Vector3(0.8, 1.3, 0.8)
		var turn := Basis(Vector3.BACK, side * 0.4)
		if i % 2 == 1 or one.habit == Habit.WALK:
			var swing := 0.4 * sin(beat)
			turn = Basis(Vector3.BACK, -side * 0.6 + swing)
			at = Vector3(side * 0.42, 0.68, -0.06) + turn.y * 0.13
			size = Vector3(0.85, 2.1, 0.85)
		_paws.set_instance_transform(paws, place * Transform3D(turn * Basis.from_scale(size * maxf(one.wave, 0.01)), at))
		_paws.set_instance_color(paws, PAWS.get(_groups[one.group].animal, Color.WHITE))
		paws += 1
	return paws


func _count_dance(together: bool, delta: float) -> void:
	var before := _joined
	_joined = _joined + delta if together else 0.0
	if before < JOIN_SECONDS and _joined >= JOIN_SECONDS:
		Game.villagers_danced.emit()


func _choose_meshes() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	for k in _groups.size():
		var close := INF
		for one in _folk:
			if one.group == k:
				close = minf(close, eye.global_position.distance_to(one.pos))
		var group := _groups[k]
		var far: bool = close > FAR + (0.7 if group.multi.mesh == group.meshes[0] else 0.0)
		if group.multi.mesh != group.meshes[int(far)]:
			group.multi.mesh = group.meshes[int(far)]


func _nearest(here: Vector3) -> int:
	var found := -1
	var best := GREET
	var eye := get_viewport().get_camera_3d()
	var depth := eye.global_position.distance_to(here) - 0.7 if eye else 0.0
	for i in _folk.size():
		# Not from between the camera and the player: the bubble would hide the player.
		if eye and eye.global_position.distance_to(_folk[i].pos) < depth:
			continue
		# The one who speaks keeps the word a little longer.
		var far: float = here.distance_to(_folk[i].pos) - (0.6 if i == speaker else 0.0)
		if far < best:
			best = far
			found = i
	return found


func _speak(nearest: int, delta: float) -> void:
	if not Game.is_playing():
		bubble.hush()
		return
	if nearest != speaker:
		speaker = nearest
		_line_time = 0.0
		if speaker >= 0:
			_folk[speaker].line = 0
	if speaker < 0:
		bubble.hush()
		return
	var one := _folk[speaker]
	var lines := lines_of(speaker)
	_line_time += delta
	if _line_time > LINE_SECONDS:
		_line_time = 0.0
		one.line += 1
	if one.line < lines.size():
		bubble.say(lines[one.line], one.pos + Vector3.UP * 1.62)
	else:
		bubble.hush()


## Everything this villager has to say now.
func lines_of(index: int) -> Array[String]:
	var one := _folk[index]
	return Talk.hints() if one.level == "" else Talk.lines_of(one.level, one.number + _groups[one.group].node.get_index())


## Stands, hops and looks around, or walks to and fro. Close to the player it stops and turns.
func _stand(one: Dictionary, i: int, greets: bool, here: Vector3, delta: float) -> Transform3D:
	var walking := false
	if greets:
		var way: Vector3 = here - one.pos
		if Vector2(way.x, way.z).length() > 0.3:
			one.yaw = lerp_angle(one.yaw, atan2(-way.x, -way.z), 1.0 - exp(-6.0 * delta))
	elif one.habit == Habit.WALK:
		var way: Vector3 = one.goal - one.pos
		if one.get("rest", 0.0) > 0.0:
			one.rest -= delta
		elif way.length() < 0.06:
			one.rest = WALK_REST + 0.7 * (i % 3)
			var back: Vector3 = one.home
			one.home = one.goal
			one.goal = back
		else:
			walking = true
			one.pos += way.limit_length(WALK_SPEED * delta)
			one.yaw = lerp_angle(one.yaw, atan2(-way.x, -way.z), 1.0 - exp(-5.0 * delta))
	else:
		one.yaw += delta * 0.6 * sin(_time * 0.5 + i * 2.3)
	# Two hops, then a rest; without a rest while greeting.
	var beat := fposmod(_time * (1.9 if greets else 1.3) + i * 0.77, 2.0 if greets else 5.0)
	var hop := 0.0 if walking or beat >= 2.0 else sin(fposmod(beat, 1.0) * PI)
	var step := _time * 7.0 + i
	var breath := 0.02 * sin(_time * 3.0 + i)
	var lean := 0.13 * sin(step) if walking else 0.0
	var lift := 0.07 * absf(sin(step)) if walking else hop * (0.30 if greets else 0.20)
	return Transform3D(Basis(Vector3.UP, one.yaw) * Basis(Vector3.BACK, lean)
		* Basis.from_scale(Vector3(1.0 - breath, 1.0 + breath + hop * 0.06, 1.0 - breath) * SIZE), one.pos + Vector3.UP * lift)


## Rocks gently on the log, a little lower and leaning back.
func _sit(one: Dictionary, i: int) -> Transform3D:
	var sway := 0.05 * sin(_time * 1.6 + i * 1.3)
	var breath := 0.02 * sin(_time * 2.4 + i)
	return Transform3D(Basis(Vector3.UP, one.yaw) * Basis(Vector3.BACK, sway) * Basis(Vector3.RIGHT, 0.12)
		* Basis.from_scale(Vector3(1.03 - breath, 0.92 + breath, 1.03 - breath) * SIZE), one.pos + Vector3.DOWN * 0.05)
