extends AnimatableBody3D
## Mushroom caps on branches that turn slowly around a post and carry whoever stands on them.
## The node stands at the height of the caps' tops, in the middle of the post.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const POST_RADIUS := 0.42
const POST_HEIGHT := 1.7

var arm := 4.0
var count := 3
var cap_radius := 1.8
## Seconds for a full turn. Negative turns the other way.
var turn_time := 12.0
## Angle of the first cap at the start; 0 points to +Z.
var phase := 0.0

var _angle := 0.0


## Call before adding to the tree.
func setup(center: Vector3, reach: float, caps: int, wide: float, seconds: float, start := 0.0) -> void:
	position = center
	arm = reach
	count = caps
	cap_radius = wide
	turn_time = seconds
	phase = start


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	sync_to_physics = true
	_angle = phase
	rotation.y = _angle
	for i in count:
		_add_solid(i)
	var post := CylinderShape3D.new()
	post.radius = POST_RADIUS
	post.height = POST_HEIGHT + 1.0
	_add_shape(post, Transform3D(Basis.IDENTITY, Vector3.UP * (POST_HEIGHT - post.height * 0.5)))
	var shadows: Array[Array] = []
	var look := _build_visual(shadows)
	add_child(look)
	Parts.use_shadow_proxy(self, look, shadows)


## Direction of a cap in the body's own space.
func _spoke(index: int) -> Vector3:
	return Basis(Vector3.UP, TAU * index / count) * Vector3.BACK


func _add_solid(index: int) -> void:
	var points := PackedVector3Array()
	for i in 14:
		var rim := Vector3(sin(TAU * i / 14.0), 0, cos(TAU * i / 14.0)) * cap_radius * ForestParts.CAP_SOLID
		points.append(rim)
		points.append(rim + Vector3.DOWN * 0.55)
	var cap := ConvexPolygonShape3D.new()
	cap.points = points
	_add_shape(cap, Transform3D(Basis.IDENTITY, _spoke(index) * arm))
	var branch := BoxShape3D.new()
	branch.size = Vector3(0.6, 0.3, arm - cap_radius)
	_add_shape(branch, Transform3D(Basis(Vector3.UP, TAU * index / count), _spoke(index) * branch.size.z * 0.5 + Vector3.DOWN * 0.25))


func _add_shape(shape: Shape3D, xform: Transform3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = xform
	add_child(node)


## `shadows` receives a few plain solids that cast instead of the detailed mesh.
func _build_visual(shadows: Array[Array]) -> MeshInstance3D:
	var matt: Array[Array] = []
	var glow: Array[Array] = []
	matt.append_array(ForestParts.stem_pieces(Vector3.UP * 0.2, POST_RADIUS, maxf(ForestParts.STEM_LENGTH, position.y - ForestParts.floor_height(position.x, position.z))))
	matt.append([ForestParts.painted(Parts.cylinder(POST_RADIUS * 0.8, POST_RADIUS, POST_HEIGHT, 9), ForestParts.COLORS[&"wood"]), &"", Parts.at(Vector3.UP * POST_HEIGHT * 0.5)])
	glow.append([ForestParts.painted(Parts.ball(0.42, 10), ForestParts.COLORS[&"lamp"]), &"", Parts.at(Vector3.UP * (POST_HEIGHT + 0.2))])
	shadows.append([Parts.cylinder(POST_RADIUS * 0.8, POST_RADIUS, POST_HEIGHT, 6), &"", Parts.at(Vector3.UP * POST_HEIGHT * 0.5)])
	var thick := ForestParts.cap_scale(cap_radius).y * 0.16
	var side := 1.0 if turn_time > 0.0 else -1.0
	for i in count:
		var turn := TAU * i / count
		var spot := _spoke(i) * arm
		ForestParts.add_model(matt, glow, "forest_cap", Parts.at(spot, Vector3(cap_radius, 1.7, cap_radius), Vector3(0, turn, 0)), ForestParts.BLUE)
		matt.append([ForestParts.painted(Parts.cylinder(0.2, 0.3, arm, 7), ForestParts.COLORS[&"wood"]), &"", Parts.at(_spoke(i) * arm * 0.5 + Vector3.DOWN * 0.42, Vector3.ONE, Vector3(-PI / 2, turn, 0))])
		shadows.append([Parts.cylinder(cap_radius * 0.92, cap_radius * 0.85, thick, 12), &"", Parts.at(spot + Vector3.DOWN * (0.05 + thick * 0.5))])
		shadows.append([Parts.box(Vector3(0.36, 0.36, arm)), &"", Parts.at(_spoke(i) * arm * 0.5 + Vector3.DOWN * 0.42, Vector3.ONE, Vector3(0, turn, 0))])
		# Two glowing arrow heads show which way it turns.
		var ahead := Basis(Vector3.UP, turn) * Vector3.RIGHT * side
		for k in 2:
			var tip := Parts.cylinder(0.0, 0.42, 0.05, 3)
			glow.append([ForestParts.painted(tip, ForestParts.COLORS[&"lamp"]), &"",
				Transform3D(_arrow_basis(ahead), spot + ahead * (k * 0.62 - 0.3) + Vector3.UP * 0.035)])
	var look := MeshInstance3D.new()
	look.mesh = ForestParts.join(matt, glow)
	return look


## Flat triangle whose corner (at +Z of the three-sided cylinder) points along `ahead`.
func _arrow_basis(ahead: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(ahead.x, ahead.z))


func _physics_process(delta: float) -> void:
	_angle = wrapf(_angle + TAU / turn_time * delta, -PI, PI)
	rotation.y = _angle


## World position of a cap's top, `ahead` seconds from now.
func cap_position(index: int, ahead := 0.0) -> Vector3:
	var angle := _angle + TAU * index / count + TAU / turn_time * ahead
	return global_position + Vector3(sin(angle), 0, cos(angle)) * arm
