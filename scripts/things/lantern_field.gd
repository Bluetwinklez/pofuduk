extends Node3D
## All lanterns of a level and the platforms they switch. While the lanterns are lit the amber
## platforms are solid; while they are out the moonlight
## platforms (round, a crescent in a ring) are. The other set stays visible as a thin outline.
##
## A platform never becomes solid around the player: it waits until he is out of its space.
## Everything alike is one MultiMesh, so the whole field costs only a few draw calls.

const Parts := preload("res://scripts/level_parts.gd")
const SwitchScript := preload("res://scripts/things/lantern_switch.gd")
const LooksScript := preload("res://scripts/things/lantern_looks.gd")
const Calm := preload("res://scripts/motion.gd")
const Haptics := preload("res://scripts/haptics.gd")
const AMBER := &"amber"
const MOON := &"moon"
## Width of the fallback square, radius of the disc.
const AMBER_SIZE := 3.0
const MOON_RADIUS := 1.7
const THICKNESS := 0.4
## A second hit this soon after the first is the same swing.
const REST := 0.3
const POST_RELEASE_HIT := 10
const POP_TIME := 0.2
## The body of the player (player.gd) with a little air around it.
const BODY_RADIUS := 0.46
const BODY_HEIGHT := 1.14

signal switched(lit: bool)

var lit := true
var switches := 0
## [centre of the top, AMBER or MOON]
var platforms: Array[Array] = []
## [foot of the post or middle of a floating one, floating]
var lanterns: Array[Array] = []

var _amber_outline := PackedVector2Array()
var _bodies: Array[StaticBody3D] = []
var _pops := PackedFloat32Array()  ## 0 = outline, 1 = fully there
var _looks: Node3D
var _rest := 0.0


## Call before adding to the tree.
func setup(places: Array[Array], posts: Array[Array], rim := PackedVector2Array()) -> void:
	platforms = places
	lanterns = posts
	if not rim.is_empty():
		var outline := Geometry2D.convex_hull(rim)
		outline.remove_at(outline.size() - 1) # The hull repeats its first point.
		_amber_outline = Geometry2D.offset_polygon(outline, 0.12, Geometry2D.JOIN_MITER)[0]


## Share one flat-topped prism across the amber platforms. The old square look keeps its box.
func _make_amber_shape() -> Shape3D:
	if _amber_outline.is_empty():
		var box := BoxShape3D.new()
		box.size = Vector3(AMBER_SIZE, THICKNESS, AMBER_SIZE)
		return box
	var points := PackedVector3Array()
	for point in _amber_outline:
		points.append(Vector3(point.x, THICKNESS * 0.5, point.y))
		points.append(Vector3(point.x, -THICKNESS * 0.5, point.y))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	return hull


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var amber_shape := _make_amber_shape()
	for i in platforms.size():
		var body := PlatformBody.new()
		body.name = "Platform%d" % i
		body.position = platforms[i][0]
		body.collision_layer = Game.WORLD
		body.collision_mask = 0
		var node := CollisionShape3D.new()
		if platforms[i][1] == AMBER:
			node.shape = amber_shape
		else:
			var disc := CylinderShape3D.new()
			disc.radius = MOON_RADIUS
			disc.height = THICKNESS
			node.shape = disc
		node.position.y = -THICKNESS * 0.5
		node.disabled = not wanted(i)
		body.shape = node
		body.add_child(node)
		add_child(body)
		_bodies.append(body)
		_pops.append(1.0 if wanted(i) else 0.0)
	for i in lanterns.size():
		var lantern := SwitchScript.new()
		lantern.name = "Lantern%d" % i
		lantern.field = self
		lantern.index = i
		lantern.floating = lanterns[i][1]
		lantern.position = lanterns[i][0]
		add_child(lantern)
	_looks = LooksScript.new()
	_looks.name = "Looks"
	add_child(_looks)
	_looks.build(platforms, lanterns, lit)
	set_physics_process(false)


## True when this platform belongs to the set that the lanterns call for now.
func wanted(index: int) -> bool:
	return (platforms[index][1] == AMBER) == lit


func is_solid(index: int) -> bool:
	return _bodies[index].is_solid()


func switch(index: int) -> void:
	if _rest > 0.0:
		return
	_rest = REST
	lit = not lit
	switches += 1
	Sfx.play(&"switch_on" if lit else &"switch_off")
	Haptics.tap(&"stomp")
	for i in platforms.size():
		if not wanted(i):
			_bodies[i].shape.disabled = true
			_pops[i] = 0.0
			_looks.show_platform(i, 0.0)
	_looks.set_lit(lit)
	_looks.swing(index)
	if switches == POST_RELEASE_HIT and not lanterns[index][1]:
		# The light stays here as a switch, so the field can still be crossed in either state.
		var lantern := get_node("Lantern%d" % index) as StaticBody3D
		lantern.set_deferred(&"collision_layer", Game.HITTABLE)
		_looks.remove_post(index)
	var place: Vector3 = lanterns[index][0] + (Vector3.ZERO if lanterns[index][1] else Vector3.UP * 1.7)
	Parts.puff(self, place, LooksScript.GLOW_LIT if lit else LooksScript.GLOW_OUT, 8, 3.0)
	_fill()
	set_physics_process(true)
	switched.emit(lit)


func _physics_process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	var waiting := _fill()
	for i in _pops.size():
		if _bodies[i].is_solid() and _pops[i] < 1.0:
			_pops[i] = 1.0 if Calm.reduced() else minf(_pops[i] + delta / POP_TIME, 1.0)
			_looks.show_platform(i, _pops[i])
			waiting = true
	if not waiting and _rest <= 0.0:
		set_physics_process(false)


## Makes the wanted platforms solid as soon as nobody is inside. True while one still waits.
func _fill() -> bool:
	var waiting := false
	for i in platforms.size():
		if not wanted(i) or _bodies[i].is_solid():
			continue
		if _player_inside(i):
			waiting = true
		else:
			_bodies[i].shape.disabled = false
	return waiting


func _player_inside(index: int) -> bool:
	if not is_instance_valid(Game.player):
		return false
	var offset: Vector3 = Game.player.global_position - global_transform * (platforms[index][0] as Vector3)
	if offset.y >= -0.02 or offset.y <= -THICKNESS - BODY_HEIGHT:
		return false
	if platforms[index][1] == AMBER:
		if not _amber_outline.is_empty():
			var point := Vector2(offset.x, offset.z)
			if Geometry2D.is_point_in_polygon(point, _amber_outline):
				return true
			for i in _amber_outline.size():
				var nearest := Geometry2D.get_closest_point_to_segment(point, _amber_outline[i - 1], _amber_outline[i])
				if point.distance_to(nearest) < BODY_RADIUS:
					return true
			return false
		var reach := AMBER_SIZE * 0.5 + BODY_RADIUS
		return absf(offset.x) < reach and absf(offset.z) < reach
	return Vector2(offset.x, offset.z).length() < MOON_RADIUS + BODY_RADIUS


## The player lets go of a ledge that is not solid any more.
class PlatformBody extends StaticBody3D:
	var shape: CollisionShape3D

	func is_solid() -> bool:
		return not shape.disabled
