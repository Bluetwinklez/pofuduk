extends RefCounted
## A room snapshot and the presentation clock. Writes only in-memory remote state.

const Codec := preload("res://scripts/net/net_codec.gd")
const BUFFER_MS := 150
const EXTRAPOLATE_MS := 250
const FADE_MS := 400
const MAX_SAMPLES := 16
const MAX_SPEED := 36.0
## Senders never send more often than this; samples that arrive bunched up are not faster moves.
const SEND_MS := 100

var code := ""
var place := ""
var pc := -1
var you := -1
var host := -1
var clock_ms := 0
var _roster: Dictionary[int, PackedInt32Array] = {}
var _tracks: Dictionary[int, Track] = {}
var _beetles: Dictionary[int, Dictionary] = {}


class Track:
	var samples: Array[Dictionary] = []
	var seq := -1
	var arrival := 0
	var cut_at := -1


func advance(now_ms: int) -> void:
	clock_ms = maxi(clock_ms, now_ms)


func roster() -> Dictionary[int, PackedInt32Array]:
	var copy: Dictionary[int, PackedInt32Array] = {}
	for slot: int in _roster:
		copy[slot] = _roster[slot].duplicate()
	return copy


func beetles() -> Dictionary[int, Dictionary]:
	return _beetles.duplicate(true)


func remote_online(slot: int) -> bool:
	return slot != you and _roster.has(slot) and _roster[slot][8] == 1


func clear_players() -> void:
	_tracks.clear()


func clear() -> void:
	code = ""
	place = ""
	pc = -1
	you = -1
	host = -1
	_roster.clear()
	clear_players()
	_beetles.clear()


static func supports_place(name: String) -> bool:
	return Codec.valid_place(name) and (name == Game.HUB.id or Game._level_exists(name))


## Control dictionaries entering this class have been checked by the codec.
func accept_roster(msg: Dictionary, slot: int, new_seat: bool) -> bool:
	var next: Dictionary[int, PackedInt32Array] = msg.p
	if not supports_place(msg.place) or not next.has(slot) or next[slot][8] != 1:
		return false
	if not new_seat and (msg.code != code or msg.pc != pc or msg.place != place or slot != you):
		return false
	for old_slot: int in _tracks.keys():
		var returned := _roster[old_slot][8] == 0 and next.has(old_slot) and next[old_slot][8] == 1
		if not next.has(old_slot) or returned:
			_tracks.erase(old_slot)
	if msg.pc != pc or msg.place != place or msg.code != code:
		clear_players()
		_beetles.clear()
	code = msg.code
	place = msg.place
	pc = msg.pc
	you = slot
	host = msg.host
	_roster = next
	return true


func next_place(msg: Dictionary) -> bool:
	return msg["from"] == host and _roster.has(host) and _roster[host][8] == 1 \
		and msg.pc == ((pc + 1) & 255)


func accept_place(msg: Dictionary) -> bool:
	if not next_place(msg) or not supports_place(msg.place):
		return false
	place = msg.place
	pc = msg.pc
	clear_players()
	_beetles.clear()
	return true


func accept_binary(bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	match bytes[0]:
		Codec.PLAYER:
			var sample := Codec.decode_player(bytes)
			if not sample.is_empty() and sample.pc == pc and remote_online(sample.slot):
				_accept_player(sample)
		Codec.BEETLES:
			var batch := Codec.decode_beetles(bytes)
			# This message has no sender field. The relay forwards host batches only.
			if host != you and remote_online(host) and not batch.is_empty() and batch.pc == pc:
				_beetles.merge(batch.records, true)


func _accept_player(sample: Dictionary) -> void:
	var slot: int = sample.slot
	var track: Track = _tracks.get(slot)
	if track == null:
		track = Track.new()
		_tracks[slot] = track
	if track.seq >= 0:
		var step := (int(sample.seq) - track.seq) & 65535
		if step == 0 or step >= 32768:
			return
	track.seq = sample.seq
	if track.samples.is_empty() or sample.cut or clock_ms - track.arrival > BUFFER_MS + EXTRAPOLATE_MS:
		track.samples.clear()
		track.cut_at = clock_ms
		sample["at"] = clock_ms
	else:
		var last: Dictionary = track.samples[-1]
		sample["at"] = maxi(clock_ms, int(last.at) + 1)
	track.arrival = clock_ms
	track.samples.append(sample)
	if track.samples.size() > MAX_SAMPLES:
		track.samples.pop_front()


## Use the newest raw contact, ahead of the rendering buffer. Never infer a fall across a cut.
func contact_sample(slot: int) -> Dictionary:
	var track: Track = _tracks.get(slot)
	if not remote_online(slot) or track == null or track.samples.is_empty() or clock_ms - track.arrival > 250:
		return {}
	var last: Dictionary = track.samples[-1]
	var previous: Dictionary = last
	if track.samples.size() > 1:
		previous = track.samples[-2]
	return _view(previous, last, 1.0, 1.0, track.cut_at)


## A new dictionary each call: place, yaw, pose, speed, rise, opacity and a snap marker.
func sample_player(slot: int) -> Dictionary:
	var track: Track = _tracks.get(slot)
	if track == null or track.samples.is_empty():
		return {}
	var target := clock_ms - BUFFER_MS
	var earlier: Dictionary = track.samples[0]
	if target <= earlier.at:
		return _view(earlier, earlier, 0.0, 1.0, track.cut_at)
	for i: int in range(1, track.samples.size()):
		var later: Dictionary = track.samples[i]
		if target < later.at:
			var weight := float(target - earlier.at) / float(later.at - earlier.at)
			return _view(earlier, later, weight, 1.0, track.cut_at)
		earlier = later
	var age := target - int(earlier.at)
	var opacity := 1.0 - clampf(float(age - EXTRAPOLATE_MS) / FADE_MS, 0.0, 1.0)
	var previous: Dictionary = track.samples[-2] if track.samples.size() > 1 else earlier
	var view := _view(previous, earlier, 1.0, opacity, track.cut_at)
	var velocity: Vector3 = view.velocity
	var point: Vector3 = view.place + velocity * (minf(age, EXTRAPOLATE_MS) * 0.001)
	view.place = point.clamp(Vector3.ONE * Codec.MIN_COORD, Vector3.ONE * Codec.MAX_COORD)
	if age >= EXTRAPOLATE_MS:
		view.speed = 0.0
		view.rise = 0.0
	return view


func _view(a: Dictionary, b: Dictionary, weight: float, opacity: float, snap_ms: int) -> Dictionary:
	var start: Vector3 = a.place
	var end: Vector3 = b.place
	var seconds := float(maxi(int(b.at) - int(a.at), SEND_MS)) * 0.001
	var velocity := ((end - start) / seconds).limit_length(MAX_SPEED)
	return {"place": start.lerp(end, weight), "yaw": lerp_angle(a.yaw, b.yaw, weight),
		"pose": a.pose if weight < 1.0 else b.pose, "speed": Vector2(velocity.x, velocity.z).length(),
		"rise": velocity.y, "opacity": opacity, "snap_ms": snap_ms, "velocity": velocity}
