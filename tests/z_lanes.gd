extends "res://tests/t_bot.gd"
## Nothing fixed may reach into the lane of a carrier: the body of a passenger, standing or jumping,
## at nine spots of the deck, along the whole travel. Palm rafts are also ridden at both edges.
## Usage: ... res://tests/z_lanes.tscn -- only=<level>   (default palm)

const Carrier := preload("res://scripts/things/moving_platform.gd")
const Raft := preload("res://scripts/things/palm_raft.gd")

const RIM := 0.3  ## the outer spots stand this far inside the rim of the deck
const JUMP := 1.2
const LIFT := 0.04  ## the body starts this far above the deck
const STEP := 0.2
const DOCK := 0.6  ## this near to a landing a low step off the deck is the way off
const STEP_OFF := 0.3


func _ready() -> void:
	var id := "palm"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			id = arg.trim_prefix("only=")
	var saved := Game.save.duplicate(true)
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = id
	Game.save.character = "chick"
	Game.in_hub = false
	Game.brave = false
	Game.reset_run()
	var entry: Dictionary = Game.HUB if id == "hub" else Game.level_entry(id)
	_level = load(entry.script).new()
	add_child(_level)
	await _ticks(5)
	var carriers: Array[Node] = _level.find_children("*", "AnimatableBody3D", true, false).filter(
		func(node: Node) -> bool: return node is Carrier)
	print("%s: %d carriers" % [id, carriers.size()])
	var moving: Array[RID] = []
	for carrier: Carrier in carriers:
		moving.append(carrier.get_rid())
	for carrier: Carrier in carriers:
		_sweep(carrier, moving)
	if carriers.any(func(node: Node) -> bool: return node is Raft):
		await _rides(carriers)
	_release()
	Game.save = saved
	print("RESULT z_lanes %s: " % id, "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _sweep(carrier: Carrier, moving: Array[RID]) -> void:
	var body := CapsuleShape3D.new()
	body.radius = PlayerScript.RADIUS
	body.height = PlayerScript.HEIGHT + JUMP
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = Game.WORLD
	query.exclude = moving
	var space := get_world_3d().direct_space_state
	var reach := Vector2(Carrier.SIZE.x, Carrier.SIZE.z) * 0.5 - Vector2(RIM, RIM)
	var a := carrier.point_a
	var b := carrier.point_b
	var count := ceili(a.distance_to(b) / STEP)
	var hits := {}  # solid -> [spots, first z, last z, first point]
	for i in count + 1:
		var deck := a.lerp(b, float(i) / count)
		var docked := minf(deck.distance_to(a), deck.distance_to(b)) <= DOCK
		for x: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				var feet := deck + Vector3(x * reach.x, 0.0, z * reach.y)
				query.transform.origin = feet + Vector3.UP * (LIFT + body.height * 0.5)
				for hit in space.intersect_shape(query, 8):
					if docked and (_steps_off(feet, moving) or _landing(hit, deck, moving)):
						continue
					var key := _name_of(hit.collider, hit.shape)
					if not hits.has(key):
						hits[key] = [{}, feet, feet]
					hits[key][0][Vector2i(x, z)] = true
					hits[key][1] = (hits[key][1] as Vector3).min(feet)
					hits[key][2] = (hits[key][2] as Vector3).max(feet)
	for key: String in hits:
		print("  hit %s spots %s feet %s .. %s" % [key, hits[key][0].keys(), hits[key][1], hits[key][2]])
	_check(hits.is_empty(), "%s %s -> %s: %d fixed solids in the lane" % [carrier.name, a, b, hits.size()])


func _steps_off(feet: Vector3, moving: Array[RID]) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * (LIFT + PlayerScript.HEIGHT + JUMP),
		feet + Vector3.DOWN * 0.3, Game.WORLD, moving)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.position.y - feet.y <= STEP_OFF


## A landing the deck moors against: it stays outside the outline of the deck.
func _landing(hit: Dictionary, deck: Vector3, moving: Array[RID]) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(Carrier.SIZE.x - 0.04, PlayerScript.HEIGHT + JUMP, Carrier.SIZE.z - 0.04)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = Game.WORLD
	query.exclude = moving
	query.transform.origin = deck + Vector3.UP * (LIFT + box.size.y * 0.5)
	return not get_world_3d().direct_space_state.intersect_shape(query, 16).any(
		func(other: Dictionary) -> bool: return other.rid == hit.rid and other.shape == hit.shape)


func _name_of(collider: CollisionObject3D, shape: int) -> String:
	var node := collider.shape_owner_get_owner(collider.shape_find_owner(shape)) as CollisionShape3D
	var box := node.shape.get_debug_mesh().get_aabb()
	box = node.global_transform * box
	return "%s #%d %s from %s to %s" % [_level.get_path_to(collider), shape, node.shape.get_class(),
		box.position.snappedf(0.01), box.end.snappedf(0.01)]


func _rides(carriers: Array[Node]) -> void:
	_p = PlayerScript.new()
	_p.position = (carriers[0] as Carrier).point_a + Vector3.BACK * 3.0
	add_child(_p)
	await _ticks(5)
	Game.start_level()
	var edge: float = Carrier.SIZE.x * 0.5 - RIM
	for carrier: Node in carriers:
		var raft := carrier as Raft
		if raft == null:
			continue
		for side: float in [1.0, -1.0]:
			var offset := Vector3.RIGHT * side * edge
			await _put(raft.point_a + offset)
			await _ride(raft, offset, true, "there")
			raft._left_deck = true
			await _ride(raft, offset, false, "back")
			# Off the deck, so the next boarding starts fresh.
			await _put(raft.point_a + Vector3.BACK * 3.0)


func _ride(raft: Raft, offset: Vector3, toward_b: bool, word: String) -> void:
	var goal := raft.point_b if toward_b else raft.point_a
	var aboard := true
	var worst := 0.0
	var started := false
	for tick in 700:
		await _ticks(1)
		if raft.state == Raft.State.RIDE:
			started = true
			var off := _p.global_position - raft.global_position - offset
			worst = maxf(worst, Vector2(off.x, off.z).length())
			if aboard and (absf(off.y) > 0.5 or Vector2(off.x, off.z).length() > 0.5):
				aboard = false
				print("  lost the passenger at %s" % _p.global_position)
		elif started:
			break
	_check(started and aboard and raft.position.is_equal_approx(goal) and _p.is_on_floor(),
		"%s %s side %+.1f %s: rides across (drift %.2f)" % [raft.name, raft.point_a, offset.x, word, worst])
