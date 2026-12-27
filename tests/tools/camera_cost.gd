extends "res://tests/r_camera_wall.gd"
## What one camera picture costs in script time with the back to things and the view turning.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 60000 res://tests/tools/camera_cost.tscn -- only=meadow

var _times: Array[float] = []
var _still: Array[float] = []


func _pose(pose: Dictionary) -> Dictionary:
	_put(pose.feet, pose.face)
	var first := 0.0
	for i in 60:
		_rig._since_look = 0.0
		await get_tree().process_frame
		var spent := _time()
		first = maxf(first, spent)
		if i >= 30:
			_still.append(spent)
	for i in 90:
		Game.look_input.emit(Vector2(deg_to_rad(TURN) / _rig.LOOK_SENSITIVITY, 0))
		await get_tree().process_frame
		_times.append(_time())
	print("   %s first most %.2f ms" % [pose.kind, first])
	return _blank()


func _time() -> float:
	var began := Time.get_ticks_usec()
	_rig._update_view(1.0 / 60.0)
	return (Time.get_ticks_usec() - began) / 1000.0


func _print(where: String, _m: Dictionary) -> void:
	for entry: Array in [["still", _still], ["turning", _times]]:
		var list: Array[float] = entry[1]
		if list.is_empty():
			continue
		list.sort()
		print("== %s %s: median %.2f ms, 95%% %.2f ms, most %.2f ms" % [where, entry[0], list[list.size() / 2], list[int(list.size() * 0.95)], list[-1]])
		list.clear()
