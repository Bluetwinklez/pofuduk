extends "res://tests/t_bot.gd"
## Treasures of "Kar Tepeleri": places, reach with real moves, ghosts on replay.

const LevelScript := preload("res://scripts/levels/level_snow.gd")


func _ready() -> void:
	run("snow", LevelScript, _routes)


func _routes() -> void:
	var places := LevelScript.TREASURES
	await _walk_to(0, Vector3(-51.5, 4.2, -77), [Vector3(-51, 4.2, -84), places[0]], "under the frozen waterfall into the cave")
	await _way_back(0, [Vector3(-51, 4.2, -84), Vector3(-50, 4.2, -77)])
	await _walk_to(1, Vector3(-42, 1.8, -40.6), [places[1]], "jump down into the snow bed")
	await _way_back(1, [Vector3(-39.6, -0.2, -45), Vector3(-44, 1.8, -45)])
	await _walk_to(2, Vector3(-17, 17, -97.5), [Vector3(-17.4, 12.2, -104.5), places[2]], "drop from the back of the high island to the ledge")
	await _ride_back()


func _ride_back() -> void:
	var wind: Array = LevelScript.WINDS[5]
	for i in 420:
		if _p.global_position.y > 17.8:
			break
		_steer(_flat(_p.global_position, wind[0]).limit_length(1.0))
		await _ticks(1)
	_check(await _go(Vector3(-15.6, 17, -98)), "the wind leads back up from the ledge: %s" % _p.global_position)
