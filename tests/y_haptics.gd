extends Node
## Vibration: every kind is short, the calls keep their distance, the setting works, and the things
## of a real level ask for the right kind. A stand-in records the calls.

const Haptics := preload("res://scripts/haptics.gd")

var _fails := 0
var _calls: Array[Array] = []
var _now := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	_check(not Haptics.supported() and not Haptics.tap(&"hurt"), "a desktop does not vibrate")
	Haptics.backend = func(msec: int, strength: float) -> void: _calls.append([msec, strength])
	Haptics.clock = func() -> int: return _now
	Game.save.haptics = true
	_test_module()
	await _test_level()
	Haptics.backend = Callable()
	Haptics.clock = Callable()
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game._save()
	print("RESULT y_haptics: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1


func _test_module() -> void:
	var fine := true
	for kind: StringName in Haptics.KINDS:
		_now += 1000
		fine = fine and Haptics.tap(kind)
		var call: Array = _calls.back()
		fine = fine and call == Haptics.KINDS[kind] and call[0] >= 8 and call[0] <= 40 and call[1] > 0.0 and call[1] <= 1.0
	_check(fine and _calls.size() == 8, "8 kinds, each 8 to 40 ms: %s" % [_calls])
	_calls.clear()
	_now += 1000
	for i in 100:  # one call every 10 ms for a second
		Haptics.tap(&"stomp")
		_now += 10
	_check(_calls.size() == 17, "a storm of 100 calls in 1 s gives %d, 60 ms apart" % _calls.size())
	_calls.clear()
	_now += 59 - 40
	_check(not Haptics.tap(&"unknown") and _calls.is_empty(), "an unknown kind does nothing")
	_now += 1000
	Game.set_setting("haptics", false)
	_check(not Haptics.tap(&"hurt") and _calls.is_empty(), "off in the settings: silent")
	Game.save.haptics = true
	Game._load()
	_check(Game.save.haptics == false, "the setting is saved")
	Game.set_setting("haptics", true)
	_check(Haptics.tap(&"hurt") and _calls.size() == 1, "on again")


func _test_level() -> void:
	Game.save.level = "meadow"
	Game.save.levels = {}
	Game.in_hub = false
	Game.skip_title = true
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await _ticks(30)
	var level: Node = main.get_node("Level")
	var player: Node3D = Game.player
	await _expect("checkpoint", get_tree().get_first_node_in_group("checkpoints").body_entered.emit.bind(player))
	await _expect("stomp", level.find_child("Enemy0", true, false)._defeat)
	await _expect("friend", _with_script(level, "cage.gd").hit.bind(player, &"attack"))
	var treasure := _with_script(level, "treasure.gd")
	await _expect("treasure", treasure.body_entered.emit.bind(player))
	await _expect("pound", player._land_pound)
	await _ticks(60)
	player._invulnerable = 0.0
	await _expect("hurt", player.take_hit.bind(player.global_position + Vector3.BACK))
	var coins := _with_script(level, "coin_field.gd")
	await _expect("coin_streak", func() -> void:
		for i in 12:
			_now += 100
			coins.pickup_effect(player.global_position))
	await _expect("goal", _with_script(level, "goal.gd").body_entered.emit.bind(player))
	main.queue_free()
	await _ticks(3)


func _expect(kind: String, action: Callable) -> void:
	await _ticks(10)
	_calls.clear()
	_now += 1000
	action.call()
	_check(_calls == [Haptics.KINDS[StringName(kind)]], "%s: %s" % [kind, _calls])


func _with_script(level: Node, file: String) -> Node:
	for node in level.find_children("*", "Node3D", true, false):
		if node.get_script() and node.get_script().resource_path.ends_with("things/" + file):
			return node
	return null


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
