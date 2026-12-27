extends Node
## The baked sound effects are complete and equal what the code synthesises.
## If this fails: godot --headless --path . res://tools/bake_sfx.tscn

const SfxScript := preload("res://scripts/sfx.gd")

var _fails := 0


func _ready() -> void:
	var fresh := SfxScript.new()
	fresh._noise.seed = 1234
	fresh._build_effects()
	var after_effects: int = fresh._noise.state
	var file := load(SfxScript.BAKED_PATH) as Resource if ResourceLoader.exists(SfxScript.BAKED_PATH) else null
	_check(file != null, "the baked file is there")
	_check(Sfx.baked, "the game loads it and synthesises no effects")
	if file != null:
		var sounds: Dictionary = file.get_meta(&"sounds", {})
		var expected: Array = fresh._effect_makers().keys()
		for method: StringName in SfxScript.BAKED_EXTRAS:
			if fresh.has_method(method):
				expected.append(method)
				_check(_same(sounds.get(method), fresh.call(method)), "baked %s equals the code" % method)
				_check(Sfx.get(SfxScript.BAKED_EXTRAS[method]) == sounds.get(method), "%s is loaded, not built" % method)
		expected.sort()
		var held: Array = sounds.keys()
		held.sort()
		_check(held == expected, "the file holds exactly the sounds of the code (%d)" % expected.size())
		_check(file.get_meta(&"noise_state", 0) == after_effects, "the music gets the same noise")
	_check(Sfx.streams.size() == fresh.streams.size(), "as many streams as synthesis makes")
	for sound: StringName in fresh.streams:
		_check(_same(Sfx.streams.get(sound), fresh.streams[sound]), "%s is bit for bit the same" % sound)
	_check(Sfx._step_variants.size() == fresh._step_variants.size(), "every step variant is there")
	for i in mini(Sfx._step_variants.size(), fresh._step_variants.size()):
		_check(_same(Sfx._step_variants[i], fresh._step_variants[i]), "step variant %d is the same" % i)
	_check(Sfx.streams[&"step"] == Sfx._step_variants[0], "step is its first variant")
	var missing := SfxScript.new()
	_check(not missing._load_effects("res://sounds/none.res") and missing.streams.is_empty(),
			"without the file nothing is taken, so _ready synthesises")
	missing.free()
	_check_incomplete()
	fresh.free()
	print("RESULT baked sounds: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check_incomplete() -> void:
	var path := "user://s_baked_incomplete.res"
	var file := Resource.new()
	file.set_meta(&"sounds", {})
	file.set_meta(&"steps", [])
	file.set_meta(&"noise_state", 1)
	ResourceSaver.save(file, path)
	var other := SfxScript.new()
	_check(not other._load_effects(path) and other.streams.is_empty(), "an incomplete file is not used")
	other.free()
	DirAccess.remove_absolute(path)


func _same(a: Variant, b: Variant) -> bool:
	var x := a as AudioStreamWAV
	var y := b as AudioStreamWAV
	return x != null and y != null and x.data == y.data and x.format == y.format \
			and x.mix_rate == y.mix_rate and x.stereo == y.stereo and x.loop_mode == y.loop_mode \
			and x.loop_begin == y.loop_begin and x.loop_end == y.loop_end


func _check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ", label)
	if not ok:
		_fails += 1
