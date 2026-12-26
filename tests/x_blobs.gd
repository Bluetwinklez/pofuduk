extends Node3D
## The spots on the ground under enemies and the boss (scripts/things/blob_shadows.gd): place, size,
## fading with height, nothing over a void, moving platforms, one draw call, few rays.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 6000 res://tests/x_blobs.tscn

const EnemyScript := preload("res://scripts/things/enemy.gd")
const BossScript := preload("res://scripts/things/boss.gd")
const MoverScript := preload("res://scripts/things/moving_platform.gd")
const Blobs := preload("res://scripts/things/blob_shadows.gd")

var _fails := 0
var _camera: Camera3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.quality = 0
	Game.apply_settings()
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.global_position = Vector3(0, 4, 12)
	_box(Vector3.ZERO, Vector3(30, 1, 30))
	await _ticks(3)
	await _test_ground()
	await _test_height()
	await _test_slope()
	await _test_mover()
	await _test_boss()
	await _test_far()
	await _test_level("meadow")
	await _test_level("forest")
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT blobs: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
	await get_tree().process_frame


## A solid box; `top` is the middle of its upper side.
func _box(top: Vector3, size: Vector3, tilt := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	body.add_child(node)
	body.rotation.z = tilt
	add_child(body)
	body.global_position = top - body.global_basis.y * size.y * 0.5
	return body


func _enemy(a: Vector3, b: Vector3, parent: Node = self) -> CharacterBody3D:
	var enemy := EnemyScript.new()
	enemy.setup(a, b)
	parent.add_child(enemy)
	return enemy


func _node(level: Node = self) -> Node:
	return level.get_node_or_null(Blobs.NODE_NAME)


func _spots() -> Array[Array]:
	return _node().spots


func _test_ground() -> void:
	_check(_node() == null, "no node without enemies")
	var first := _enemy(Vector3(-4, 0, 0), Vector3(4, 0, 0))
	var second := _enemy(Vector3(-4, 0, 4), Vector3(4, 0, 4))
	await _ticks(60)
	_check(find_children("*", "MultiMeshInstance3D", false, false).size() == 1, "two enemies share one node")
	_check(_spots().size() == 2 and _node().visible, "one spot each")
	var spot: Transform3D = _spots()[0][0]
	# The spots are those of the last frame: up to one step of the walk behind.
	var off := spot.origin - first.get_global_transform_interpolated().origin
	_check(Vector2(off.x, off.z).length() < 0.05, "the spot is under the enemy (%.3f)" % Vector2(off.x, off.z).length())
	_check(absf(spot.origin.y - Blobs.LIFT) < 0.03, "and on the ground (%.3f)" % spot.origin.y)
	var strong: float = _spots()[0][1]
	_check(absf(strong - Blobs.STRENGTH) < 0.02, "full strength without sun shadows")
	var rays: int = _node().rays
	await _ticks(60)
	_check(_node().rays == rays, "no rays for enemies on the ground")
	Game.save.quality = 1
	Game.apply_settings()
	await _ticks(1)
	_check(absf(_spots()[0][1] - Blobs.STRENGTH_WITH_SUN) < 0.02, "fainter with sun shadows")
	Game.save.quality = 0
	Game.apply_settings()
	first.hit(null, &"spin")
	await _ticks(18)
	_check(_spots().size() == 2 and (_spots()[0][0] as Transform3D).basis.x.length() > 0.2, "the spot stays while the enemy is squashed")
	await _ticks(60)
	_check(not is_instance_valid(first) and _spots().size() == 1, "and goes with it")
	second.free()
	await _ticks(2)
	_check(_spots().is_empty() and not _node().visible, "nothing is drawn without enemies")


## Held in the air by hand: smaller and fainter with height, gone over a void.
func _test_height() -> void:
	var enemy := _enemy(Vector3.ZERO, Vector3.ZERO)
	enemy.set_physics_process(false)
	var last_size := INF
	var last_strength := INF
	var falling := true
	for height: float in [0.0, 1.0, 2.5, 4.0]:
		enemy.global_position = Vector3(0, height, 0)
		enemy.reset_physics_interpolation()
		await _ticks(3)
		if _spots().size() != 1:
			falling = false
			break
		var size := (_spots()[0][0] as Transform3D).basis.x.length()
		falling = falling and size < last_size and _spots()[0][1] < last_strength and absf((_spots()[0][0] as Transform3D).origin.y - Blobs.LIFT) < 0.01
		last_size = size
		last_strength = _spots()[0][1]
	_check(falling, "smaller and fainter with height, still on the ground")
	enemy.global_position = Vector3(0, 6.5, 0)
	enemy.reset_physics_interpolation()
	await _ticks(3)
	_check(_spots().is_empty(), "gone high up")
	enemy.global_position = Vector3(17, 0.2, 0)
	enemy.reset_physics_interpolation()
	await _ticks(3)
	_check(_spots().is_empty(), "nothing over a void")
	enemy.global_position = Vector3(2, 0.2, 0)
	enemy.reset_physics_interpolation()
	await _ticks(3)
	_check(_spots().size() == 1, "back over the ground")
	enemy._look.hide()
	await _ticks(3)
	_check(_spots().is_empty(), "nothing under a hidden enemy")
	enemy.free()


func _test_slope() -> void:
	var tilt := 0.3
	var slope := _box(Vector3(0, 10, 0), Vector3(12, 1, 6), tilt)
	_camera.global_position = Vector3(0, 14, 12)
	await _ticks(2)
	var enemy := _enemy(Vector3(-1, 10, 0), Vector3(1, 10, 0))
	enemy.position.y = 11.0
	await _ticks(90)
	var ok := _spots().size() == 1
	if ok:
		var spot: Transform3D = _spots()[0][0]
		var above := (spot.origin - Vector3(0, 10, 0)).dot(slope.global_basis.y)
		ok = absf(above - Blobs.LIFT) < 0.03 and spot.basis.y.normalized().dot(slope.global_basis.y) > 0.99
		print("     %.3f above the slope" % above)
	_check(ok, "lies on a slope")
	enemy.free()
	slope.free()


func _test_mover() -> void:
	var mover := MoverScript.new()
	mover.setup(Vector3(0, 20, 0), Vector3(0, 24, 0), 2.0)
	add_child(mover)
	_camera.global_position = Vector3(0, 26, 12)
	await _ticks(2)
	var rider := _enemy(Vector3(-0.8, 20, 0), Vector3(0.8, 20, 0))
	rider.position.y = mover.global_position.y + 0.3
	await _ticks(40)
	var worst := 0.0
	var seen := 0
	var low := INF
	var high := -INF
	for i in 260:
		await get_tree().process_frame
		if _spots().size() != 1:
			continue
		seen += 1
		var y: float = (_spots()[0][0] as Transform3D).origin.y
		low = minf(low, y)
		high = maxf(high, y)
		worst = maxf(worst, absf(y - Blobs.LIFT - rider.get_global_transform_interpolated().origin.y))
	print("     seen %d of 260 frames, %.2f m of travel, at most %.3f m off" % [seen, high - low, worst])
	_check(seen == 260 and high - low > 3.0 and worst < 0.1, "rides along on a moving platform")
	rider.free()
	mover.free()


func _test_boss() -> void:
	_camera.global_position = Vector3(0, 5, 14)
	var boss := BossScript.new()
	boss.setup(Vector3.ZERO, 11.0)
	add_child(boss)
	await _ticks(5)
	_check(_spots().size() == 1 and (_spots()[0][0] as Transform3D).basis.x.length() > 1.8, "a big spot under the boss")
	var size := (_spots()[0][0] as Transform3D).basis.x.length()
	boss.global_position.y = 2.4
	boss.reset_physics_interpolation()
	await _ticks(3)
	var hop: Transform3D = _spots()[0][0]
	_check(hop.basis.x.length() < size * 0.85 and absf(hop.origin.y - Blobs.LIFT) < 0.01, "smaller while it hops, and it stays on the floor")
	boss.free()


func _test_far() -> void:
	_camera.global_position = Vector3(0, 4, 60)
	var enemy := _enemy(Vector3(-4, 0, 0), Vector3(4, 0, 0))
	await _ticks(20)
	var rays: int = _node().rays
	await _ticks(30)
	_check(_spots().is_empty() and _node().rays == rays, "nothing drawn and no rays for a far enemy")
	enemy.free()


## In a real level: one node, a caster for every enemy, few rays along the way.
func _test_level(id: String) -> void:
	Game.save.level = id
	Game.reset_run()
	var level: Node3D = (load(Game.level_entry().script) as Script).new()
	add_child(level)
	await _ticks(3)
	var enemies := 0
	for child in level.get_children():
		if child.get_script() in [EnemyScript, BossScript]:
			enemies += 1
	var node := _node(level)
	_check(node != null and node._casters.size() == enemies and enemies > 5, "%s: a caster for each of %d enemies" % [id, enemies])
	# The beetles settle on the ground first.
	var most := 0
	var rays := 0
	var ticks := 0
	for child in level.get_children():
		if child.get_script() != EnemyScript:
			continue
		_camera.global_position = child.global_position + Vector3(0, 4, 8)
		await _ticks(30)
		most = maxi(most, node.spots.size())
		var before: int = node.rays
		await _ticks(30)
		rays += node.rays - before
		ticks += 30
		var grounded := false
		for spot: Array in node.spots:
			if Vector2(spot[0].origin.x - child.global_position.x, spot[0].origin.z - child.global_position.z).length() < 0.1:
				grounded = absf(spot[0].origin.y - child.global_position.y) < 0.15
		_check(grounded, "%s: spot under %s" % [id, child.name])
	print("     %s: at most %d spots at once, %d rays in %d ticks" % [id, most, rays, ticks])
	_check(rays <= ticks, "%s: at most one ray per tick" % id)
	level.free()
	await _ticks(2)
