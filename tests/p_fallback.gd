extends Node3D
## The level still builds and runs when no Sculta model can be loaded.

const Parts := preload("res://scripts/level_parts.gd")
const LevelScript := preload("res://scripts/level.gd")


func _ready() -> void:
	for file in DirAccess.get_files_at("res://art"):
		Parts._models[file.get_basename()] = null
	Game.reset_run()
	var level: Node3D = LevelScript.new()
	add_child(level)
	level.get_node("Gate")._open()
	level.get_node("Checkpoint1")._raise_flag()
	for i in 30:
		await get_tree().physics_frame
	var ok: bool = Parts.model("crate") == null and level.get_node("IslandStart/Looks").mesh.get_surface_count() == 1
	print("RESULT fallback: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)
