extends Node
## Room presentation for one loaded world.

const Remote := preload("res://scripts/things/remote_player.gd")
const Client := preload("res://scripts/net/net.gd")
const Codec := preload("res://scripts/net/net_codec.gd")
const Flow := preload("res://scripts/net/room_flow.gd")
const Motion := preload("res://scripts/motion.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Budgets := preload("res://scripts/net/room_budget.gd")

var client: Client
var flow: Flow
var level: Node3D
var player: Node3D
var guests: Dictionary[int, Remote] = {}
var beetles: Dictionary[int, Enemy] = {}
var _profiles: Dictionary[int, PackedInt32Array] = {}
var _warming: Array[int] = []
var _making: Remote
var _prepared: Dictionary[int, int] = {}
var _cut := true
var _last_point := Vector3.INF
var _batch_offset := 0
var _next_batch := 0
var _was_loaded := false
var _was_host := false
var _beetles_bound := false
var _owned_defeats: Dictionary[int, bool] = {}
var _unsent_stomps: Dictionary[int, bool] = {}
var _last_drawn := 0
var _last_triangles := 0
var _whole_headroom := -1


func _ready() -> void:
	name = "RoomWorld"
	process_physics_priority = -10
	client = Game.net
	flow = Game.room_flow
	for child: Node in level.get_children():
		if child is Enemy:
			var id := String(child.name).trim_prefix("Enemy")
			if id.is_valid_int() and int(id) in range(256):
				beetles[int(id)] = child
	client.roster_changed.connect(_roster)
	client.state_changed.connect(_state)
	client.place_changed.connect(_place)
	client.stomp_received.connect(_stomp)
	client.emote_received.connect(_emote)
	Game.respawn_requested.connect(_respawn)
	_state(client.state)


func _loaded() -> bool:
	return client.state == Client.State.IN_ROOM and flow.loaded_pc == client.room.pc \
		and client.room.place == flow.scene_place


func _state(_next: int) -> void:
	set_process(_loaded())
	set_physics_process(_loaded())
	if _loaded():
		if _whole_headroom < 0:
			var limits: Array = Budgets.LIMITS.get(flow.scene_place, [0, 0, 0])
			_whole_headroom = maxi(int(limits[0]) - Budgets.level_triangles(level), 0)
		_roster()
	else:
		_clear_guests()
		if _beetles_bound:
			_restore_beetles()
		_was_loaded = false
		_was_host = false
		_cut = true


func _place(_where: String, _pc: int, _from: int) -> void:
	_state(client.state)


func _roster() -> void:
	if not _loaded():
		return
	var roster := client.room.roster()
	for slot: int in _profiles.keys():
		if not roster.has(slot) or _profiles[slot].slice(0, 8) != roster[slot].slice(0, 8) \
				or (_profiles[slot][8] == 0 and roster[slot][8] == 1):
			_drop_guest(slot)
	for slot: int in roster:
		if slot == client.room.you:
			continue
		var row: PackedInt32Array = roster[slot]
		if not _profiles.has(slot):
			_warming.append(slot)
		_profiles[slot] = row


func _drop_guest(slot: int) -> void:
	if guests.has(slot):
		guests[slot].hide()
		guests[slot].queue_free()
		guests.erase(slot)
	_profiles.erase(slot)
	if not _warming.is_empty() and _warming[0] == slot:
		_drop_making()
	_warming.erase(slot)
	_prepared.erase(slot)


func _drop_making() -> void:
	if _making != null:
		_making.free()
		_making = null


func _exit_tree() -> void:
	_drop_making()


func _clear_guests() -> void:
	for slot: int in _profiles.keys():
		_drop_guest(slot)
	_last_drawn = 0
	_last_triangles = 0


## One slice per frame, see remote_player.gd. A guest joins the others only when its mesh is whole.
func _prewarm() -> void:
	if _warming.is_empty():
		return
	var slot: int = _warming[0]
	var row: PackedInt32Array = _profiles[slot]
	var outfit := {}
	for i: int in Game.WEAR_SLOTS.size():
		var key: String = Game.WEAR_SLOTS[i]
		outfit[key] = Game.wear_from_number(key, row[3 + i])
	if _making == null:
		_making = Remote.new()
	if not _making.prepare_step(row[2], outfit):
		return
	_warming.pop_front()
	add_child(_making)
	guests[slot] = _making
	_prepared[slot] = Engine.get_process_frames()
	_making = null


func _process(delta: float) -> void:
	if not _loaded():
		return
	_prewarm()
	_present(delta)


func _present(delta: float) -> void:
	var capacity := Budgets.headroom(get_viewport(), flow.scene_place, _last_triangles, _last_drawn)
	capacity.x = mini(capacity.x, _whole_headroom)
	var calm := Motion.reduced()
	var show: bool = Game.setting("room_players")
	var view := get_viewport().get_camera_3d()
	_last_drawn = 0
	_last_triangles = 0
	for slot: int in range(4):
		if not guests.has(slot):
			continue
		var remote: Remote = guests[slot]
		var sample := client.room.sample_player(slot)
		var cost := remote.triangle_cost()
		var ready := Engine.get_process_frames() > _prepared[slot]
		var point: Vector3 = sample.get("place", Vector3.ZERO)
		var on_screen := view != null and not sample.is_empty() and view.is_position_in_frustum(point + Vector3.UP * 0.55)
		var allowed := show and ready and on_screen and cost > 0 and cost <= Remote.MAX_TRIANGLES \
			and capacity.x >= cost and capacity.y > 0
		# A friend between the lens and the animal fades as the ghost does; one beside or behind stays.
		if view != null and not sample.is_empty() and is_instance_valid(player) and player.is_inside_tree():
			var eye := view.global_position
			var at := player.global_position
			var before := smoothstep(0.0, 0.6, eye.distance_to(at) - eye.distance_to(point))
			sample.opacity *= lerpf(1.0, Client.Ghost.clearness(point, at, eye), before)
		remote.present(sample, delta, calm, allowed)
		if remote.visible:
			capacity -= Vector2i(cost, 1)
			_last_drawn += 1
			_last_triangles += cost


func _respawn(_where: Transform3D) -> void:
	_cut = true


func _physics_process(_delta: float) -> void:
	if not _loaded():
		return
	if is_instance_valid(player) and player.is_inside_tree() and not player.is_queued_for_deletion():
		var feet := player.global_transform
		var cut := _cut or feet.origin.distance_to(_last_point) > 5.0
		if client.submit_player(flow.loaded_pc, feet.origin, feet.basis.get_euler().y, Client.pose_of(player), cut):
			_cut = false
			_last_point = feet.origin
	_sync_beetles()


func _sync_beetles() -> void:
	var host := client.is_host()
	var records: Dictionary = client.room.beetles() if not host or not _was_host else {}
	for id: int in beetles:
		var enemy: Enemy = beetles[id]
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if not enemy.room_stomp.is_valid():
			enemy.room_stomp = _local_stomp.bind(id)
		if not host:
			enemy.apply_room_record(records.get(id, {}))
		elif not _was_loaded or not _was_host:
			enemy.take_room_authority(records.get(id, {}))
	if host and Time.get_ticks_msec() >= _next_batch:
		_send_beetles()
	if not host:
		_unsent_stomps.clear()
	for id: int in _unsent_stomps.keys():
		if client.send_stomp(id, flow.loaded_pc):
			_unsent_stomps.erase(id)
	_beetles_bound = true
	_was_loaded = true
	_was_host = host


func _send_beetles() -> void:
	_next_batch = Time.get_ticks_msec() + Client.BEETLES_MS
	var ids := beetles.keys()
	var batch: Array[Dictionary] = []
	for i: int in mini(ids.size(), Codec.MAX_BEETLES):
		var id: int = ids[(_batch_offset + i) % ids.size()]
		var enemy: Enemy = beetles[id]
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			batch.append(enemy.room_record(id))
		else:
			batch.append({"id": id, "state": Enemy.ROOM_DEFEATED, "xz": Vector2.ZERO})
	if not ids.is_empty():
		_batch_offset = (_batch_offset + Codec.MAX_BEETLES) % ids.size()
	client.submit_beetles(flow.loaded_pc, batch)


func _restore_beetles() -> void:
	for id: int in beetles:
		var enemy: Enemy = beetles[id]
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			if Game.room_active and client.state != Client.State.IN_ROOM:
				enemy.suspend_room_beetle()
			else:
				enemy.leave_room_beetle(_owned_defeats.has(id))
	if not Game.room_active or client.state == Client.State.IN_ROOM:
		_beetles_bound = false
		_unsent_stomps.clear()


func _local_stomp(id: int) -> bool:
	if not Game.room_active or client.state != Client.State.IN_ROOM or flow.loaded_pc != client.room.pc:
		return false
	if client.is_host():
		_owned_defeats[id] = true
	elif is_instance_valid(player):
		var feet := player.global_transform
		client.submit_player(flow.loaded_pc, feet.origin, feet.basis.get_euler().y, Client.pose_of(player))
	if not client.send_stomp(id, flow.loaded_pc) and client.is_host():
		_unsent_stomps[id] = true
	return true


func _stomp(slot: int, id: int, pc: int) -> void:
	if not _loaded() or pc != flow.loaded_pc or not beetles.has(id):
		return
	var enemy: Enemy = beetles[id]
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return
	if client.is_host():
		if enemy.defeated or not can_hit(client.room.contact_sample(slot), enemy):
			return
		if not client.send_stomp(id, pc, slot):
			return
	var reward := slot == client.room.you
	enemy.confirm_room_defeat(reward)
	if reward:
		_owned_defeats[id] = true


## Allow for one delayed beetle update and the guest's interpolation of its walk.
static func can_hit(sample: Dictionary, enemy: Enemy) -> bool:
	if sample.is_empty():
		return false
	var offset: Vector3 = sample.place - enemy.global_position
	var distance := Vector2(offset.x, offset.z).length()
	match int(sample.pose):
		Client.Ghost.Pose.AIR:
			return not enemy.spiky and sample.rise < -0.5 and offset.y > Enemy.HEIGHT * 0.5 \
				and offset.y <= 1.4 and distance <= 1.7
		Client.Ghost.Pose.ROLL, Client.Ghost.Pose.FLAT:
			return absf(offset.y) <= 1.2 and distance <= 2.4
		Client.Ghost.Pose.STRIKE:
			return absf(offset.y) <= 1.5 and distance <= 2.8
		Client.Ghost.Pose.POUND:
			return absf(offset.y) <= 1.8 and distance <= 3.0
	return false


func _emote(slot: int, id: int) -> void:
	if _loaded() and bool(Game.setting("room_emotes")) and guests.has(slot):
		guests[slot].emote(id)
