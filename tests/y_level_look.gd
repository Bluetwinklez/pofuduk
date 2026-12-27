extends "res://tests/q_budget.gd"
## The views of q_budget for chosen levels only, with pictures as the player sees them (look.gd):
## res://tests/y_level_look.tscn -- <folder> snow,forest [low] [scripts=<folder with other versions of the scripts>]
## Same limits as q_budget; "low" measures the lowest quality.

var _scripts := ""
var _styled := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var chosen := args[1].split(",")
	for arg in args:
		if arg.begins_with("scripts="):
			_scripts = arg.trim_prefix("scripts=")
	var saved := Game.save.duplicate(true)
	Game.save.quality = 0 if args.has("low") else 1
	Game.save.hat = ""
	Game.save.face = ""
	Game.save.neck = ""
	Game.save.back = ""
	Game.save.character = "chick"
	for entry in Game.LEVELS:
		if entry.id in chosen:
			var wanted: Dictionary = entry.duplicate()
			if _scripts != "":
				wanted.script = _scripts.path_join(String(entry.script).get_file())
			await _level(wanted, true)
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT level look: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _view(player: Node3D, view: Array, picture: String) -> Vector2i:
	var id := picture.get_slice("_", 0)
	if _styled != id:
		_styled = id
		for child in get_children():
			if child is Node3D and child.get_script() and child.get_script().has_method("main_path"):
				load(_scripts.path_join("look.gd") if _scripts != "" else "res://scripts/look.gd").apply(child, id)
	return await super(player, view, picture)
