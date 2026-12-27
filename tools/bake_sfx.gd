extends Node
## Regenerates the baked sound effects from the synthesis code in scripts/sfx.gd. Run after any
## change to an effect:  godot --headless --path . res://tools/bake_sfx.tscn

const SfxScript := preload("res://scripts/sfx.gd")


func _ready() -> void:
	var maker := SfxScript.new()
	var error := maker.save_effects(SfxScript.BAKED_PATH)
	print("bake_sfx: ", SfxScript.BAKED_PATH, " ", error_string(error))
	maker.free()
	get_tree().quit(0 if error == OK else 1)
