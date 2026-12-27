extends CharacterBody3D
## What the bosses of the snow and the sky level share: three hearts over the head, the warning
## marks on the floor, the start of the fight, the start over after a fall or lost hearts,
## and the end: a beaten boss stays as a friend. The rules of a fight are in the script that extends this.
## A state that is 0 means asleep. Whoever loses gets a little more time in the next try (patience()).

signal fight_started
signal fight_reset
signal beaten

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const BlobShadows := preload("res://scripts/things/blob_shadows.gd")
const Marks := preload("res://scripts/things/boss_marks.gd")
const Faces := preload("res://scripts/things/boss_face.gd")
const Prize := preload("res://scripts/things/boss_prize.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Calm := preload("res://scripts/motion.gd")
const Flag := preload("res://scripts/things/checkpoint.gd")

const HEALTH := 3
const TIP_PAUSE_MSEC := 5000
## Somebody who stays this far outside the arena for GONE_TIME has left the fight.
const GONE := 1.5
const GONE_TIME := 1.5

var state := 0
## Hits taken so far.
var hits := 0
## Fights lost in this visit.
var losses := 0
var center := Vector3.ZERO
var arena_radius := 10.5
## Where it looks while it sleeps: towards the entrance.
var home_yaw := PI
## The level this boss belongs to, for the save.
var level_id := ""

var _over := false
var _age := 0.0
var _turn := 0
var _gone := 0.0
var _next_tip := 0
var _rng := RandomNumberGenerator.new()
var _look: Node3D
var _faces := {}  ## mood -> mesh
var _front: MeshInstance3D
var _hearts: MultiMeshInstance3D
var _stars: Node3D
var _checkpoint: Flag
var _marks: Marks


## Call before adding to the tree. `middle` is on the floor of the arena.
func setup(level: String, middle: Vector3, radius: float, checkpoint: Flag) -> void:
	level_id = level
	_checkpoint = checkpoint
	center = middle
	arena_radius = radius
	position = middle


func _ready() -> void:
	collision_layer = Game.ENEMY
	collision_mask = 0
	_look = Node3D.new()
	_look.name = "Look"
	add_child(_look)
	_build_hearts()
	_build_stars()
	_marks = Marks.new()
	_marks.name = "Marks"
	_marks.setup(center, arena_radius)
	add_child(_marks)
	_build()
	Game.respawn_requested.connect(func(_xform: Transform3D) -> void:
		if is_fighting():
			losses += 1
			reset())
	reset()


# --- For the script that extends this -----------------------------------------------------------

## Collision, body and faces.
func _build() -> void:
	pass


## Back to the place where it sleeps.
func _go_home() -> void:
	pass


func _run(_player: CharacterBody3D, _delta: float) -> void:
	pass


func _check_touch(_player: CharacterBody3D) -> void:
	pass


## Marks on the floor what is about to be hit, from the state and its age alone.
func _show_marks() -> void:
	pass


## The pose, from the state and its age alone, so that it can never get stuck.
func _animate(_delta: float) -> void:
	pass


## After the third hit: the friendly end.
func _make_up() -> void:
	pass


func _tip() -> String:
	return ""


# --- Looks --------------------------------------------------------------------------------------

func _add_look(mesh: Mesh, node_name: String, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	parent.add_child(node)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 46.0
	return node


func _add_faces(moods: Array[StringName], radii: Vector3, middle: Vector3, size: float, parent: Node3D, brow := Faces.INK) -> void:
	for mood in moods:
		_faces[mood] = Faces.build(mood, radii, middle, size, brow)
	_front = _add_look(_faces[moods[0]], "Face", parent)


func _show_face(mood: StringName) -> void:
	_front.mesh = _faces[mood]


## Health display in the world: hearts above the head that face the camera.
func _build_hearts() -> void:
	_hearts = MultiMeshInstance3D.new()
	_hearts.name = "Hearts"
	_hearts.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_hearts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hearts.visibility_range_end = 46.0
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = ForestParts.model_mesh("forest_heart")
	copies.instance_count = HEALTH
	for i in HEALTH:
		copies.set_instance_transform(i, Parts.at(Vector3((i - 1) * 0.95, 0, 0)))
	_hearts.multimesh = copies
	add_child(_hearts)


## Stars that turn over the head: now a hit counts.
func _build_stars() -> void:
	_stars = Node3D.new()
	_stars.name = "Stars"
	add_child(_stars)
	var pieces: Array[Array] = []
	for i in 4:
		var angle := TAU * i / 4.0
		ForestParts.add_model([] as Array[Array], pieces, "forest_star",
			Parts.at(Vector3(sin(angle), 0, cos(angle)) * 1.25, Vector3.ONE * 1.5, Vector3(0, angle, 0)))
	var ring := MeshInstance3D.new()
	ring.mesh = ForestParts.join([] as Array[Array], pieces)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.add_child(ring)


## Height of the hearts over the node.
func _heart_height() -> float:
	return 3.6


func _process(delta: float) -> void:
	if not Game.is_playing() or not _hearts.visible:
		return
	_hearts.global_position = global_position + Vector3.UP * _heart_height()
	var camera := get_viewport().get_camera_3d()
	if camera:
		var to := camera.global_position - _hearts.global_position
		_hearts.global_rotation = Vector3(0, atan2(to.x, to.z), 0)
	_stars.rotation.y = 0.0 if Calm.reduced() else fposmod(_stars.rotation.y + delta * 3.0, TAU)


# --- Fight --------------------------------------------------------------------------------------

func is_vulnerable() -> bool:
	return false


func is_fighting() -> bool:
	return state != 0 and not _over


func is_friend() -> bool:
	return _over


## Longer waits after lost fights: 1, 1.2, 1.4, at most 1.6.
func patience() -> float:
	return 1.0 + 0.2 * mini(losses, 3)


func _phase() -> int:
	return mini(hits, HEALTH - 1)


## Back to the start: full health, asleep, nothing in the air.
func reset() -> void:
	if _over:
		return
	hits = 0
	_turn = 0
	_gone = 0.0
	_next_tip = 0
	_rng.seed = 7
	_marks.clear()
	rotation = Vector3(0, home_yaw, 0)
	_go_home()
	reset_physics_interpolation()
	_hearts.multimesh.visible_instance_count = HEALTH
	_look.position = Vector3.ZERO
	_look.scale = Vector3.ONE
	_look.rotation = Vector3.ZERO
	_hearts.hide()
	_enter(0)
	fight_reset.emit()


func _enter(next: int) -> void:
	state = next
	_age = 0.0


func _begin(first: int, text: String) -> void:
	_enter(first)
	# Also catches players who jump past the flag at the entrance.
	if is_instance_valid(_checkpoint) and not _checkpoint.used:
		_checkpoint.body_entered.emit(Game.player)
	_hearts.show()
	Sfx.play(&"boss_roar", 1.35)
	Game.shake.emit(0.3)
	Game.toast.emit(text)
	fight_started.emit()


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	_age += delta
	var player := Game.player as CharacterBody3D
	if not is_instance_valid(player) or not player.has_method(&"take_hit"):
		return
	if not _over:
		_look_for(player, delta)
		_marks.begin(delta)
		_run(player, delta)
		if is_fighting():
			_check_touch(player)
		if not _over:
			_show_marks()
			_marks.finish()
	_animate(delta)


## True when the player has walked in and the fight may start.
func _walked_in(player: Node3D) -> bool:
	return Game.is_playing() and _flat_to(player).length() < arena_radius - 1.0 and absf(player.global_position.y - center.y) < 2.5


func _look_for(player: Node3D, delta: float) -> void:
	if not is_fighting():
		return
	var outside := _flat_to(player).length() > arena_radius + GONE or player.global_position.y < center.y - 2.5
	_gone = _gone + delta if outside else 0.0
	if _gone > GONE_TIME:
		reset()


## From the middle of the arena to the player, flat.
func _flat_to(player: Node3D) -> Vector3:
	var out := player.global_position - center
	out.y = 0
	return out


## Nobody leaves the arena during the fight, not even over the low wall.
func _keep_inside(player: CharacterBody3D) -> void:
	var out := _flat_to(player)
	var limit := arena_radius - 0.08
	if out.length() <= limit or out.length() > limit + 1.0 or player.global_position.y < center.y - 0.45:
		return
	var away := out.normalized()
	player.global_position -= away * (out.length() - limit)
	var speed := player.velocity.dot(away)
	if speed > 0.0:
		player.velocity -= away * speed


func _face(dir: Vector3, speed: float, delta: float) -> void:
	if Vector2(dir.x, dir.z).length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-speed * delta * Calm.turn()))


## Hit at the wrong moment: a dull sound and a reminder.
func _shrug() -> void:
	Sfx.play(&"land", 1.5, 2.0)
	if Time.get_ticks_msec() > _next_tip:
		_next_tip = Time.get_ticks_msec() + TIP_PAUSE_MSEC
		Game.toast.emit(_tip())


func _take_hit() -> void:
	if not is_vulnerable():
		return
	hits += 1
	_hearts.multimesh.visible_instance_count = HEALTH - hits
	Sfx.play(&"boss_hit", 1.2)
	Haptics.tap(&"stomp")
	Game.shake.emit(0.5)
	if not Calm.reduced():
		Parts.puff(get_parent(), global_position + Vector3.UP * 1.6, Color(1.0, 0.92, 0.5), 10, 5.0)
	if hits < HEALTH:
		_be_hurt()
		return
	_over = true
	_age = 0.0
	collision_layer = 0
	_marks.clear()
	_stars.hide()
	_hearts.hide()
	_make_up()
	Sfx.play(&"friend", 0.9, 3.0)
	var text := tr("%s artık arkadaşın!") % tr(_name())
	if Prize.win(level_id):
		text += " " + tr("+%d altın ★") % Prize.COINS
	Game.toast.emit(text)
	beaten.emit()


func _name() -> String:
	return ""


func _be_hurt() -> void:
	pass
