extends Node
func _ready() -> void:
	for path in OS.get_cmdline_user_args():
		var script: Script = load(path)
		print(path, " -> ", "ok" if script != null and script.can_instantiate() else "BROKEN")
	get_tree().quit()
