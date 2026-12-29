extends Node3D
## The challenge posts of a level and the one challenge that runs. A post stands beside the way;
## touching or hitting it starts its small game (things/challenge_list.gd). Child of the level.
##
## What a challenge changes and what not:
## - The level clock runs on, nothing is stopped for it: a run in which a challenge was played still
##   counts for the medals and the ghost, it only cost time. The pause menu stops both clocks.
## - A hit or a fall while it runs ends it and leads back to the post. No heart is lost, no fall is
##   counted, a shield is not used up. Nothing else in the level is touched: coins, friends,
##   treasures and checkpoints taken on the way are kept.
## - It also ends when the time is over, when the player goes far away, gives up, uses "Takıldım" or
##   the fall help, or finishes the level. If that happens in the air, a fall into the depth before
##   the next safe step is still free.
## Everything that is shown on the screen is in scripts/challenge_hud.gd.
## In a brave run the posts sleep: no challenge starts, by touch or by a hit. The card says why.

const List := preload("res://scripts/things/challenge_list.gd")
const Looks := preload("res://scripts/things/challenge_looks.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Calm := preload("res://scripts/motion.gd")

signal started(index: int)
## taken marks of all, after every change; `lost` = the ground brought them all back.
signal progressed(taken: int, all: int, lost: bool)
## result: "won", "time", "hit", "fall", "far", "caught", "quit" or "left".
signal ended(index: int, result: String, stats: Dictionary)

const GROUP := &"challenges"
const TOUCH := 0.95  ## the post is touched from this near
const ARM := 1.6  ## and only counts again when the player was this far away
const NEAR := 4.5  ## the card with the name shows from here
const POST_RANGE := 34.0  ## farther away the post is not drawn
const STAND := 2.0  ## the player comes back this far in front of the post
const FAR := 18.0  ## this far from all marks and the post is "gone away"
const REACH := 1.2  ## a mark is taken from this near, from the middle of the body
const RING_REACH := 1.45
const MIDDLE := 0.55  ## middle of the player's body above the feet
const FLOAT := 0.95  ## a mark hangs this far above its ground
const DRUM_HEIGHT := 0.33
const BALLOON_HEIGHT := 0.75
const BALLOON_BOUNCE := 11.5
const SAFE_SECONDS := 0.6  ## on the ground for so long: the free fall is over
const DROP_HEIGHT := 6.5
const DROP_SPEED := 3.0
const DROP_REST := 2.2
const PICK_COLORS: Array[Color] = [Color(1.0, 0.80, 0.18), Color(0.98, 0.93, 0.78)]
const ASLEEP := Color(0.42, 0.46, 0.66)  ## waits for the other light
const BALLOONS: Array[Color] = [Color(0.96, 0.42, 0.48), Color(0.36, 0.72, 0.95), Color(0.98, 0.76, 0.26), Color(0.55, 0.80, 0.42)]
const CloudPad := preload("res://scripts/things/cloud_pad.gd")
const BounceCap := preload("res://scripts/things/bounce_cap.gd")
const ICE := &"ice"

var level_id := ""
var list: Array = []
var posts: Array[Node3D] = []
## Which challenge runs, -1 = none.
var running := -1
var clock := 0.0
var count := 0
## The post the player stands near, -1 = none.
var near := -1

var _taken := PackedByteArray()
var _armed := PackedByteArray()
var _marks: MultiMeshInstance3D
var _drops: Array[Dictionary] = []  ## place, age of every star that falls now
var _next_drop := 0
var _free_fall := false  ## a fall costs nothing until the player stood safely
var _safe := 0.0
var _last := -1
var _field: Node3D
var _chaser: MeshInstance3D
var _chase_pts := PackedVector3Array()
var _chase_cum := PackedFloat32Array()
var _chase_length := 0.0


## A post: only a target for touching and hitting, never in the way.
class Post extends StaticBody3D:
	var owner_node: Node3D
	var index := 0
	var look: MeshInstance3D

	func hit(_from: Node3D, _kind: StringName) -> void:
		owner_node.start.call_deferred(index)


## Adds the posts of a level. Called by the levels when they are built.
static func add_to(level: Node3D, id: String) -> void:
	var node: Node3D = load("res://scripts/things/challenges.gd").new()
	node.name = "Challenges"
	node.level_id = id
	level.add_child(node)


func _ready() -> void:
	add_to_group(GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	list = List.of(level_id)
	_field = get_parent().get("field") as Node3D
	for i in list.size():
		var post := Post.new()
		post.name = "Post%d" % i
		post.owner_node = self
		post.index = i
		post.position = list[i].post
		var to: Vector3 = list[i].face - list[i].post
		post.rotation.y = atan2(to.x, to.z)
		post.collision_layer = Game.HITTABLE
		post.collision_mask = 0
		var node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.35
		shape.height = 1.8
		node.shape = shape
		node.position.y = 0.9
		post.add_child(node)
		post.look = MeshInstance3D.new()
		post.look.mesh = Looks.post(0 if Game.brave else List.medal(level_id, list[i]))
		post.look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.look.visibility_range_end = POST_RANGE
		post.add_child(post.look)
		add_child(post)
		posts.append(post)
	_armed.resize(list.size())
	_armed.fill(0)
	_marks = MultiMeshInstance3D.new()
	_marks.name = "Marks"
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks.multimesh = MultiMesh.new()
	_marks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_marks.multimesh.use_colors = true
	_marks.visible = false
	add_child(_marks)
	Game.respawn_requested.connect(_on_respawn)
	Game.state_changed.connect(_on_state_changed)
	Game.hit_taker = _take


# --- Asked by the screen --------------------------------------------------------------------------

func entry() -> Dictionary:
	return list[running] if running >= 0 else {}


func needed() -> int:
	return _need(entry()) if running >= 0 else 0


static func _need(one: Dictionary) -> int:
	return int(one.need) if one.has("need") else (one.marks as Array).size()


## Where to go now, INF when nothing runs.
func target() -> Vector3:
	if running < 0 or not is_instance_valid(Game.player):
		return Vector3.INF
	var one := entry()
	var here := Game.player.global_position
	var best := Vector3.INF
	for i in _shown():
		if not one.has("drops") and _taken[i]:
			continue
		var place := mark_place(i)
		if one.get("order", false):
			return place
		if best == Vector3.INF or place.distance_squared_to(here) < best.distance_squared_to(here):
			best = place
	return best


# --- Start and end --------------------------------------------------------------------------------

func start(index: int) -> void:
	if Game.brave or index < 0 or index >= list.size():
		return
	if running >= 0 or not Game.is_playing() or not is_instance_valid(Game.player):
		return
	running = index
	_last = index
	clock = 0.0
	count = 0
	_armed.fill(0)
	_taken.resize(0)
	_taken.resize(_shown())
	_drops.clear()
	_next_drop = 0
	if entry().has("drops"):
		for i in int(entry().at_once):
			_drops.append({"place": Vector3.ZERO, "age": 0.0})
			_new_drop(i)
			_drops[i].age = i * -0.7
	var mesh := _marks.multimesh
	mesh.instance_count = 0
	mesh.mesh = Looks.mark(entry().look)
	mesh.instance_count = _shown()
	_marks.visible = true
	_draw_marks()
	_start_chase()
	Sfx.play(&"ui_open")
	Haptics.tap(&"stomp")
	Fx.ring(self, posts[index].global_position, 1.2)
	started.emit(index)
	progressed.emit(0, needed(), false)


## The button on the screen.
func give_up() -> void:
	if running >= 0:
		_end("quit")


func _end(result: String, stats := {}) -> void:
	var index := running
	running = -1
	_marks.visible = false
	if is_instance_valid(_chaser):
		_chaser.free()
	_chaser = null
	_chase_pts = PackedVector3Array()
	_chase_cum = PackedFloat32Array()
	_chase_length = 0.0
	_free_fall = true
	_safe = 0.0
	ended.emit(index, result, stats)


func _win() -> void:
	var one := entry()
	var time := clock
	var before := List.best(level_id, one.id)
	var before_medal := List.medal_for(one, before)
	var first := List.note(level_id, one.id, time)
	var medal := List.medal_for(one, time)
	var coins := List.REWARD if first else maxi(0, medal - before_medal) * List.MEDAL_REWARD
	posts[running].look.mesh = Looks.post(List.medal(level_id, one))
	Fx.treasure(self, Game.player.global_position + Vector3.UP * 1.2)
	Sfx.play(&"medal" if medal == 3 else &"checkpoint")
	Haptics.tap(&"treasure")
	_end("won", {"time": time, "medal": medal, "first": first, "coins": coins,
		"record": before > 0.0 and time < before})
	if coins > 0:
		Game.reward_coins(coins)  # writes the save too
	elif time < before:
		Game._save()
	Game.goals._check("challenge")


## Ended by something bad: back to the post, ready for another try.
func _fail(result: String) -> void:
	_end(result)
	_back()


func _back() -> void:
	_free_fall = false
	Game.respawn_requested.emit(stand_place(_last))


## In front of the post, facing the first mark.
func stand_place(index: int) -> Transform3D:
	var post := posts[index]
	var pos := post.global_position + post.global_basis.z * STAND + Vector3.UP * 0.1
	var first: Vector3 = (list[index].drops if list[index].has("drops") else list[index].marks)[0]
	var way := Vector3(first.x - pos.x, 0, first.z - pos.z)
	return Transform3D(Basis.looking_at(way.normalized() if way.length() > 0.3 else -post.global_basis.z), pos)


## Asked by game.gd before a hit or a fall takes a heart. True = dealt with here.
func _take(fell: bool) -> bool:
	if running >= 0:
		_fail("fall" if fell else "hit")
		return true
	if fell and _free_fall:
		_back()
		return true
	return false


func _on_respawn(_xform: Transform3D) -> void:
	_free_fall = false
	if running >= 0:
		_end("left")
		_free_fall = false


func _on_state_changed(state: int) -> void:
	if running >= 0 and state != Game.State.PLAYING and state != Game.State.PAUSED:
		_end("left")


# --- Rules ----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not Game.is_playing() or not is_instance_valid(Game.player):
		near = -1
		return
	var player := Game.player as CharacterBody3D
	if _free_fall:
		_safe = _safe + delta if player.is_on_floor() else 0.0
		_free_fall = _safe < SAFE_SECONDS
	if running < 0:
		_watch_posts(player)
		return
	clock += delta
	for drop in _drops:
		drop.age += delta
	var before := count
	_take_marks(player)
	if count >= needed():
		progressed.emit(count, needed(), false)
		_win()
		return
	if count > before:
		progressed.emit(count, needed(), false)
	elif count > 0 and not _floor_fits(player):
		count = 0
		_taken.fill(0)
		Sfx.play(&"ui_close")
		progressed.emit(0, needed(), true)
	if clock >= float(entry().times[2]):
		_end("time")
		Sfx.play(&"ui_close")
	elif _way_off(player.global_position) > FAR:
		_end("far")
	elif _chaser != null and _advance_chaser(player):
		_fail("caught")


func _start_chase() -> void:
	if is_instance_valid(_chaser):
		_chaser.free()
	_chaser = null
	_chase_pts = PackedVector3Array()
	_chase_cum = PackedFloat32Array()
	_chase_length = 0.0
	var one := entry()
	if not one.has("chase"):
		return
	_chase_pts.append(one.chase.from)
	for mark: Vector3 in one.marks:
		_chase_pts.append(mark)
	_chase_cum.resize(_chase_pts.size())
	_chase_cum[0] = 0.0
	for i in range(1, _chase_pts.size()):
		_chase_cum[i] = _chase_cum[i - 1] + _chase_pts[i - 1].distance_to(_chase_pts[i])
	_chase_length = _chase_cum[_chase_cum.size() - 1]
	_chaser = MeshInstance3D.new()
	_chaser.name = "Chaser"
	_chaser.mesh = Looks.tide() if one.chase.look == "tide" else Looks.stone()
	_chaser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chaser)
	_place_chaser(0.0)


func _advance_chaser(player: CharacterBody3D) -> bool:
	var one := entry()
	var head := float(one.chase.head)
	# It reaches the last mark just when the bronze time is over.
	var speed := _chase_length / maxf(float(one.times[2]) - head, 0.001)
	var front := maxf(0.0, clock - head) * speed
	_place_chaser(front)
	var seg := mini(count, _chase_pts.size() - 2)
	var a := _chase_pts[seg]
	var b := _chase_pts[seg + 1]
	var nearest := Geometry3D.get_closest_point_to_segment(player.global_position, a, b)
	var progress := _chase_cum[seg] + a.distance_to(nearest)
	return front >= progress + 0.6


func _place_chaser(front: float) -> void:
	var dist := clampf(front, 0.0, _chase_length)
	var pos := _chase_point(dist)
	# It turns into a corner over a short way instead of snapping round.
	var flat := _chase_point(dist + 0.8) - _chase_point(dist - 0.8)
	flat.y = 0.0
	var basis := Basis.looking_at(flat.normalized()) if flat.length_squared() > 0.0001 else Basis.IDENTITY
	if entry().chase.look == "stone":
		_chaser.transform = Transform3D(basis * Basis(Vector3.RIGHT, -front / 0.45), pos + Vector3.UP * 0.41)
	else:
		_chaser.transform = Transform3D(basis, pos)


func _chase_point(dist: float) -> Vector3:
	var at := clampf(dist, 0.0, _chase_length)
	var seg := 0
	while seg < _chase_cum.size() - 2 and at > _chase_cum[seg + 1]:
		seg += 1
	var seg_len := _chase_cum[seg + 1] - _chase_cum[seg]
	return _chase_pts[seg].lerp(_chase_pts[seg + 1], (at - _chase_cum[seg]) / seg_len if seg_len > 0.0001 else 0.0)


func _watch_posts(player: Node3D) -> void:
	near = -1
	for i in posts.size():
		var to := player.global_position - posts[i].global_position
		var far := Vector2(to.x, to.z).length()
		if absf(to.y) > 1.8:
			far = maxf(far, NEAR + 1.0)
		if far < NEAR:
			near = i
		if far > ARM:
			_armed[i] = 1
		elif far < TOUCH and _armed[i]:
			start(i)
			return


func _take_marks(player: CharacterBody3D) -> void:
	var one := entry()
	var act: String = one.get("act", "")
	var middle := player.global_position + Vector3.UP * MIDDLE
	if one.has("drops"):
		for i in _drops.size():
			if _drops[i].age >= 0.0 and mark_place(i).distance_to(middle) < REACH:
				_took(mark_place(i))
				_new_drop(i)
			elif _drops[i].age > DROP_HEIGHT / DROP_SPEED + DROP_REST:
				_new_drop(i)
		return
	for i in _taken.size():
		if _taken[i]:
			continue
		var place := mark_place(i)
		var off := middle - place
		var flat := Vector2(off.x, off.z).length()
		var there := false
		match act:
			"roll":
				there = player.is_rolling() and flat < REACH and absf(off.y) < 1.0
			"stomp":
				var feet := player.global_position.y - place.y
				there = flat < 1.15 and feet > -0.35 and feet < 0.85 and player.velocity.y < 0.0 and not player.is_on_floor()
			_:
				there = off.length() < (RING_REACH if one.look == "ring" else REACH)
		if there and _awake(i):
			_taken[i] = 1
			_took(place)
			if act == "stomp":
				player.bounce(BALLOON_BOUNCE)
				Sfx.play(&"bounce")
				Haptics.tap(&"stomp")
		if one.get("order", false):
			return  # the next one has to wait for this one


func _took(place: Vector3) -> void:
	count += 1
	Fx.stars(self, place)
	# One note higher with every mark.
	Sfx.play(&"star", 1.0 + 0.09 * count)


## Lantern level: the star sleeps while the lanterns are the wrong way.
func _awake(index: int) -> bool:
	var one := entry()
	return not one.has("lit") or _field == null or bool(_field.lit) == bool(one.lit[index])


func _floor_fits(player: CharacterBody3D) -> bool:
	var rule: String = entry().get("floor", "")
	if rule == "" or not player.is_on_floor():
		return true
	var from := player.global_position + Vector3.UP * 0.4
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.2, Game.WORLD))
	if hit.is_empty():
		return true  # on the last edge of something: decided a step later
	var node: Node = hit.collider
	if rule == "ice":
		return node.is_in_group(ICE)
	while node != null and node != get_parent():
		if node.get_script() == CloudPad or node.get_script() == BounceCap:
			return true
		node = node.get_parent()
	return false


func _way_off(here: Vector3) -> float:
	var one := entry()
	var nearest := here.distance_to(one.post)
	for place: Vector3 in one.get("marks", one.get("drops", [])):
		nearest = minf(nearest, here.distance_to(place))
	return nearest


# --- Marks ----------------------------------------------------------------------------------------

## How many are in the world at the same time.
func _shown() -> int:
	return int(entry().at_once) if entry().has("drops") else (entry().marks as Array).size()


## Middle of a mark now.
func mark_place(index: int) -> Vector3:
	var one := entry()
	if one.has("drops"):
		var drop := _drops[index]
		return drop.place + Vector3.UP * maxf(DROP_HEIGHT - maxf(drop.age, 0.0) * DROP_SPEED, FLOAT)
	var place: Vector3 = one.marks[index]
	if one.has("circle"):
		var centre: Vector3 = one.circle[0]
		place = centre + (place - centre).rotated(Vector3.UP, TAU * clock / float(one.circle[1]))
	match one.look:
		"drum":
			return place + Vector3.UP * DRUM_HEIGHT
		"balloon":
			return place + Vector3.UP * BALLOON_HEIGHT
	return place + Vector3.UP * (FLOAT + (float(one.lift[index]) if one.has("lift") else 0.0))


## The next place in the list where no other star falls. No luck in it: every try is the same.
func _new_drop(index: int) -> void:
	var places: Array = entry().drops
	while _drops.any(func(drop: Dictionary) -> bool: return drop.place == places[_next_drop % places.size()]):
		_next_drop += 1
	_drops[index].place = places[_next_drop % places.size()]
	_drops[index].age = 0.0
	_next_drop += 1


func _process(delta: float) -> void:
	if running >= 0:
		_draw_marks()
	for i in posts.size():
		# The post nods when somebody comes near.
		var look: MeshInstance3D = posts[i].look
		var want := sin(Time.get_ticks_msec() / 160.0) * 0.09 if near == i and not Game.brave and not Calm.reduced() else 0.0
		look.rotation.z = lerpf(look.rotation.z, want, minf(delta * 10.0, 1.0))


func _draw_marks() -> void:
	var one := entry()
	var mesh := _marks.multimesh
	var ordered: bool = one.get("order", false)
	var next := -1
	var bounds := AABB(one.post, Vector3.ZERO)
	var turn := 0.0 if Calm.reduced() else clock * 2.2
	for i in mesh.instance_count:
		var place := mark_place(i)
		bounds = bounds.expand(place)
		var size := 1.0
		var color := PICK_COLORS[0]
		if one.has("drops"):
			size = 0.0 if _drops[i].age < 0.0 else 1.0
		elif _taken[i]:
			size = 0.0
		elif ordered:
			if next < 0:
				next = i
				size = 1.15
			else:
				color = PICK_COLORS[1]
				size = 0.72
		if one.look == "drum":
			color = Color.WHITE
		elif one.look == "balloon":
			color = BALLOONS[i % BALLOONS.size()]
		if not one.has("drops") and not _awake(i):
			color = ASLEEP
		var basis := Basis.IDENTITY
		if one.look == "ring":
			# Rings turn their opening to the way that leads through them.
			var from: Vector3 = mark_place(i - 1) if i > 0 else one.post
			var way := place - from
			if Vector2(way.x, way.z).length() > 0.8:
				basis = Basis.looking_at(Vector3(way.x, 0, way.z).normalized())
			elif way.y > 0.8:
				basis = Basis(Vector3.RIGHT, PI / 2)
		elif one.look != "drum" and one.look != "balloon":
			basis = Basis(Vector3.UP, turn + i)
		mesh.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * maxf(size, 0.001)), place))
		mesh.set_instance_color(i, color)
	_marks.custom_aabb = bounds.grow(8.0)
