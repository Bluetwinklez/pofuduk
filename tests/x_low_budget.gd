extends "res://tests/q_budget.gd"
## The views of q_budget on the lowest quality, where the sun casts no shadows. Same limits; the
## numbers are for comparing two versions of the game. Needs a window, see q_budget.gd.


func _level(entry: Dictionary, windowed: bool) -> void:
	Game.save.quality = 0
	await super(entry, windowed)
