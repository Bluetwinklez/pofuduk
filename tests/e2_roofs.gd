extends "res://tests/h_hub_flow.gd"
## The village flow with a calm climber: it stands on the crate, then makes one jump for the coin
## (and one more press when it hangs on the edge). Shows that the roofs are in reach, whatever the
## timing of the ordinary bot, which bounces around the crate at full speed.


func _climb(crate: Vector3, coin: Vector3) -> void:
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, crate + Vector3.UP * 0.3))
	await _ticks(20)
	for i in 100:
		if not _steer(coin, 0.35):
			break
		_jump(true)
		await get_tree().physics_frame
	_stop()
	_jump(false)
	await _ticks(20)
