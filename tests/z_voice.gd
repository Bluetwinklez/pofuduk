extends Node

const Bubble := preload("res://scripts/things/hub_bubble.gd")

var _fails := 0


func _ready() -> void:
	var bubble := Bubble.new()
	add_child(bubble)
	bubble.set_process(false)
	Sfx.set_muted(false)
	Sfx.set_volumes(1.0, 1.0)
	bubble.say("aeıioöuü", Vector3.ZERO)
	_check(bubble._clips == [0, 1, 2, 3, 4, 0, 1, 2], "eight vowels")
	bubble.say("aeıioöuüaeıioöu", Vector3.ZERO)
	_check(bubble._clips == [0, 2, 4, 1, 0, 2, 4, 1], "eight evenly spaced clips")
	bubble.hush()
	_check(bubble._clips.is_empty(), "hush clears the line")
	bubble.say("aa?", Vector3.ZERO, 0.9)
	bubble._process(0.0)
	var first := _last_player().pitch_scale
	bubble.say("aa?", Vector3.ZERO, 0.9)
	bubble._process(0.1)
	_check(bubble._clips.size() == 1 and first >= 0.9 * 0.97 and first <= 0.9 * 1.03,
			"one clip left before 0.13 s")
	bubble._process(0.04)
	var last := _last_player()
	_check(bubble._clips.is_empty() and last.stream == Sfx.streams[&"babble_0"]
			and is_equal_approx(last.volume_db, -10.0) and last.pitch_scale >= 0.9 * 1.25 * 0.97
			and last.pitch_scale <= 0.9 * 1.25 * 1.03, "question lifts the last note")
	Sfx.set_volumes(1.0, 0.0)
	var before := Sfx._next
	bubble.say("ö", Vector3.ZERO)
	_check(bubble._clips.size() == 1, "one vowel")
	bubble._process(0.0)
	_check(Sfx._next == before, "zero sound volume")
	Sfx.set_volumes(1.0, 1.0)
	Sfx.set_muted(true)
	bubble.say("ü", Vector3.ZERO)
	bubble._process(0.0)
	_check(Sfx._next == before, "muted")
	Sfx.set_muted(false)
	print("RESULT z_voice: ", "ok" if _fails == 0 else "FAIL")
	get_tree().quit(mini(_fails, 1))


func _last_player() -> AudioStreamPlayer:
	return Sfx._pool[posmod(Sfx._next - 1, Sfx.POOL_SIZE)]


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1
