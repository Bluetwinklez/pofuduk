extends "res://tests/b_run.gd"
## The b_run bot with "Reduce motion" on: the run must be as possible as without it.


func _ready() -> void:
	Game.save.reduce_motion = true
	tree_exiting.connect(func() -> void:
		Game.save.reduce_motion = false
		Game._save())
	print("reduce_motion: ", Game.setting("reduce_motion"))
	super()
