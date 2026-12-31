extends Node
## Autoload "Sfx": every sound is synthesised in code, there are no recorded sounds.
## Effects are synthesised once by tools/bake_sfx.tscn into BAKED_PATH and loaded from there in
## _ready (synthesised then only if that file is missing or incomplete): run the tool after any
## change to them. Music loops are built in small time-budgeted steps per frame.

const RATE := 22050
const MUSIC_RATE := 11025
const POOL_SIZE := 8
const MUSIC_VOLUME_DB := -14.0
const BUILD_BUDGET_USEC := 8000
const PACK_CHUNK := 28000
const FADE_OUT_SEC := 0.3
const FADE_IN_SEC := 0.3
const MUSIC_TARGET_PEAK := 0.68
const BAKED_PATH := "res://sounds/effects.res"
const STEP_VARIANTS := 3
## Sounds with a method of their own that builds them on demand (method -> the variable that keeps
## the result). Each is baked and loaded too as soon as its method exists.
const BAKED_EXTRAS := {&"fountain_water": &"_fountain_water"}
const FOUNTAIN_RATE: int = 11025
const FOUNTAIN_LOOP_SECONDS: float = 2.0
const FOUNTAIN_CROSSFADE_SECONDS: float = 0.08

enum Wave { SINE, TRIANGLE, SQUARE, NOISE, PLUCK, BAND_NOISE }

## Melodic cues keep their exact pitch so harmonies never sound sour.
const _EXACT_PITCH := {
	&"friend": true, &"checkpoint": true, &"win": true, &"treasure": true,
	&"ui_open": true, &"ui_close": true, &"star": true, &"medal": true,
}
const _UI_SOUNDS := {&"click": true, &"ui_open": true, &"ui_close": true}
const _SOFT_JITTER := {
	&"coin": 0.015, &"sparkle": 0.02, &"switch_on": 0.015, &"switch_off": 0.015,
	&"gate": 0.015, &"door": 0.02, &"confetti": 0.025,
}

## Longer than one mix of the audio driver.
const QUIT_MSEC := 80

var muted := false
## Volume multipliers 0..1 from the settings.
var music_volume := 1.0
var sound_volume := 1.0
## Share of sound_volume that the sounds of the menus have.
var ui_volume := 1.0
## name -> AudioStreamWAV
var streams: Dictionary = {}
var _fountain_water: AudioStreamWAV
var _village_box: AudioStreamWAV
var music_stream: AudioStreamWAV
var music_player: AudioStreamPlayer
## True once the game has reached PLAYING (browsers need a user tap before audio).
var music_wanted := false
var generation_msec := 0.0
## True when the effects came from BAKED_PATH.
var baked := false

var _pool: Array[AudioStreamPlayer] = []
var _step_variants: Array[AudioStreamWAV] = []
var _next := 0
var _noise := RandomNumberGenerator.new()
var _play_rng := RandomNumberGenerator.new()
var _game_ready := false

# Music theme cache and incremental builder state.
var _themes: Dictionary = {}
var _music_cache: Dictionary = {}
var _active_theme: StringName = &""
var _target_theme: StringName = &""
var _building_theme: StringName = &""
var _build_buf := PackedFloat32Array()
var _build_bytes := PackedByteArray()
var _build_step := 0
var _build_bars := 8
var _build_gain := 1.0
var _build_pack_pos := 0
var _build_notes: Array[Callable] = []  ## of the bar under way, without buffer and rate
var _music_fade := 0.0
var _duck := 1.0
var _duck_until := 0
var _fading_out := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var began := Time.get_ticks_usec()
	_noise.seed = 1234
	_play_rng.seed = 5678
	baked = _load_effects(BAKED_PATH)
	if not baked:
		_build_effects()
	_init_themes()
	generation_msec = (Time.get_ticks_usec() - began) / 1000.0
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = MUSIC_VOLUME_DB
	add_child(music_player)
	_target_theme = &"hub"
	_connect_game.call_deferred()  # Game is added after this autoload.


## At quit: a sound still playing stays in the audio server and keeps its stream in use. Stop all of
## them and give the mixing thread one turn to let go. The scene has left the tree before this autoload.
func _exit_tree() -> void:
	for player in _pool:
		player.stop()
		player.stream = null
	music_player.stop()
	music_player.stream = null
	OS.delay_msec(QUIT_MSEC)


func _process(delta: float) -> void:
	_sync_theme()
	if _target_theme != &"" and not _music_cache.has(_target_theme):
		var start_usec := Time.get_ticks_usec()
		while not _music_cache.has(_target_theme):
			_build_music_step()
			if Time.get_ticks_usec() - start_usec >= BUILD_BUDGET_USEC:
				break
	_update_music_transition(delta)
	var target := 0.4 if Time.get_ticks_msec() < _duck_until else 1.0
	var next := move_toward(_duck, target, delta * (6.0 if target < _duck else 1.2))
	if next != _duck:
		_duck = next
		_apply_music_volume()


func play(sound: StringName, pitch := 1.0, volume_db := 0.0) -> void:
	var loud := sound_volume * (ui_volume if _UI_SOUNDS.has(sound) else 1.0)
	if muted or loud <= 0.0 or not streams.has(sound):
		return
	var stream: AudioStreamWAV
	if sound == &"step" and not _step_variants.is_empty():
		stream = _step_variants[_play_rng.randi_range(0, _step_variants.size() - 1)]
	else:
		stream = streams[sound]
	if sound in [&"treasure", &"win", &"medal"] or (sound == &"friend" and volume_db > -3.0):
		var length := stream.get_length() / maxf(pitch, 0.05)
		_duck_until = maxi(_duck_until, Time.get_ticks_msec() + ceili(length * 1000.0))
	var jitter := 0.04
	if _EXACT_PITCH.has(sound) or sound.begins_with("babble_"):
		jitter = 0.0
	elif _SOFT_JITTER.has(sound):
		jitter = float(_SOFT_JITTER[sound])
	elif sound == &"step":
		jitter = 0.07
	var scale := 1.0 if jitter == 0.0 else _play_rng.randf_range(1.0 - jitter, 1.0 + jitter)
	var player := _free_player()
	player.stream = stream
	player.pitch_scale = maxf(pitch * scale, 0.05)
	player.volume_db = volume_db + linear_to_db(maxf(loud, 0.001))
	player.play()


func babble(vowel: int, pitch: float) -> void:
	play(StringName("babble_%d" % vowel), pitch, -10.0)


## An ambient loop for a world-owned positional player. The effect pool plays one-shots.
func fountain_water() -> AudioStreamWAV:
	if _fountain_water == null:
		var length: int = roundi(FOUNTAIN_RATE * FOUNTAIN_LOOP_SECONDS)
		var overlap: int = roundi(FOUNTAIN_RATE * FOUNTAIN_CROSSFADE_SECONDS)
		var source := PackedFloat32Array()
		source.resize(length + overlap)
		var noise := RandomNumberGenerator.new()
		noise.seed = 2879
		var low: float = 0.0
		var high: float = 0.0
		var swell: float = 0.0
		for i: int in source.size():
			var sample: float = noise.randf_range(-1.0, 1.0)
			low = lerpf(low, sample, 0.065)
			high = lerpf(high, sample, 0.32)
			swell = lerpf(swell, absf(sample), 0.012)
			source[i] = (high - low) * (0.44 + 0.36 * swell) + low * 0.24
		var loop: PackedFloat32Array = source.slice(0, length)
		for i: int in overlap:
			loop[i] = lerpf(source[length + i], source[i], smoothstep(0.0, float(overlap - 1), float(i)))
		_fountain_water = _to_wav(loop, FOUNTAIN_RATE)
		_fountain_water.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_fountain_water.loop_begin = 0
		_fountain_water.loop_end = length
	return _fountain_water


## A quiet metal-comb phrase for the village's positional music box.
func village_music_box() -> AudioStreamWAV:
	if _village_box == null:
		var phrase := PackedFloat32Array()
		phrase.resize(roundi(3.6 * RATE))
		var notes: Array[int] = [69, 76, 74, 66, 73, 78, 76, 69]
		var starts: Array[float] = [0.0, 0.32, 0.65, 1.02, 1.37, 1.87, 2.32, 2.83]
		for i: int in notes.size():
			var freq: float = 440.0 * pow(2.0, (notes[i] - 69) / 12.0)
			_bell(phrase, starts[i], 0.62, freq, 0.26, 0.33, 4.1)
		_village_box = _to_wav(phrase, RATE)
		_village_box.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_village_box.loop_end = phrase.size()
	return _village_box


func set_volumes(music: float, sound: float, ui := 1.0) -> void:
	music_volume = clampf(music, 0.0, 1.0)
	sound_volume = clampf(sound, 0.0, 1.0)
	ui_volume = clampf(ui, 0.0, 1.0)
	_apply_music_volume()


func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(0, value)
	if value:
		for player in _pool:
			player.stop()


## Builds whatever is left of the current music theme right now (normally spread over frames).
func finish_music() -> void:
	_sync_theme()
	if _target_theme == &"":
		return
	var guard := 0
	while not _music_cache.has(_target_theme) and guard < 2000:
		_build_music_step()
		guard += 1
	if _music_cache.has(_target_theme) and (_active_theme == &"" or not music_player.playing):
		_swap_to_theme(_target_theme)


func _free_player() -> AudioStreamPlayer:
	for i in POOL_SIZE:
		var candidate := _pool[(_next + i) % POOL_SIZE]
		if not candidate.playing:
			_next = (_next + i + 1) % POOL_SIZE
			return candidate
	var oldest := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	return oldest


func _connect_game() -> void:
	_game_ready = true
	Game.state_changed.connect(_on_state_changed)
	_on_state_changed(Game.state)


func _on_state_changed(state: int) -> void:
	music_player.stream_paused = state == Game.State.PAUSED and not Game.room_active
	if state == Game.State.PLAYING:
		music_wanted = true
	_sync_theme()
	if state == Game.State.PLAYING:
		_start_music()


func _desired_theme_id() -> StringName:
	if not _game_ready:
		return &"hub"
	if Game.in_hub or Game.state == Game.State.TITLE:
		return &"hub"
	var entry := Game.level_entry()
	var id: String = str(entry.get("id", "meadow"))
	var key := StringName(id)
	return key if _themes.has(key) else &"meadow"


func _sync_theme() -> void:
	var wanted := _desired_theme_id()
	if wanted == _target_theme:
		return
	_target_theme = wanted
	if _building_theme != wanted and not _music_cache.has(wanted):
		_building_theme = &""
		_build_buf = PackedFloat32Array()
		_build_bytes = PackedByteArray()
		_build_step = 0
		_build_pack_pos = 0
	if _active_theme != &"" and _active_theme != _target_theme and music_player.playing:
		_fading_out = true
	else:
		_fading_out = false


func _update_music_transition(delta: float) -> void:
	if music_player.stream_paused:
		return
	if _target_theme == &"":
		return
	var target_ready: bool = _music_cache.has(_target_theme)
	if _active_theme != _target_theme:
		if music_wanted and music_player.playing and _music_fade > 0.0:
			_fading_out = true
			_music_fade = maxf(_music_fade - delta / FADE_OUT_SEC, 0.0)
			_apply_music_volume()
			if _music_fade > 0.0:
				return
		if target_ready:
			_swap_to_theme(_target_theme)
		return
	if _fading_out:
		_fading_out = false
	if music_wanted and not music_player.playing and music_stream != null:
		_start_music()
	if music_player.playing and _music_fade < 1.0:
		_music_fade = minf(_music_fade + delta / FADE_IN_SEC, 1.0)
		_apply_music_volume()


func _swap_to_theme(theme_id: StringName) -> void:
	var wav: AudioStreamWAV = _music_cache[theme_id]
	music_player.stop()
	music_stream = wav
	_active_theme = theme_id
	_fading_out = false
	_music_fade = 0.0
	music_player.stream = wav
	_apply_music_volume()
	if music_wanted and not music_player.stream_paused:
		music_player.play()
		# A pause that came while the theme was still being made had nothing to hold.
		music_player.stream_paused = Game.state == Game.State.PAUSED and not Game.room_active


func _start_music() -> void:
	if music_stream == null or music_player.playing or music_player.stream_paused:
		return
	if _active_theme == &"" and _music_cache.has(_target_theme):
		_swap_to_theme(_target_theme)
		return
	music_player.stream = music_stream
	_apply_music_volume()
	music_player.play()


func _apply_music_volume() -> void:
	if music_player == null:
		return
	var gain := music_volume * _music_fade * _duck
	music_player.volume_db = MUSIC_VOLUME_DB + linear_to_db(maxf(gain, 0.0005))


# --- synthesis -------------------------------------------------------------

## Adds one enveloped tone (or filtered noise) into buf.
## When wrap is true (for seamless music loops), note tails wrap around buf.size().
## For NOISE / BAND_NOISE, f0 -> f1 is the low-pass cutoff coefficient (0..1).
func _tone(buf: PackedFloat32Array, rate: int, start: float, length: float, f0: float,
		f1: float, wave: Wave, volume: float, attack := 0.006, release := 0.03,
		exp_sweep := true, decay_rate := 0.0, vib_hz := 0.0, vib_depth := 0.0,
		wrap := false) -> void:
	var buf_len := buf.size()
	if buf_len <= 0 or length <= 0.0:
		return
	var first := int(round(start * rate))
	var count := int(round(length * rate))
	if not wrap:
		if first >= buf_len:
			return
		if first < 0:
			count += first
			first = 0
		count = mini(count, buf_len - first)
	if count <= 0:
		return
	var attack_n := maxf(attack * rate, 1.0)
	var release_n := maxf(release * rate, 1.0)
	var use_exp := exp_sweep and wave != Wave.NOISE and wave != Wave.BAND_NOISE and f0 > 0.0 and f1 > 0.0
	var ratio := (f1 / f0) if use_exp else 1.0
	var inv_count := 1.0 / float(count)
	var inv_rate := 1.0 / float(rate)
	var phase := 0.0
	var vib_phase := 0.0
	var low := 0.0
	var hp := 0.0
	for i in count:
		var t := float(i) * inv_count
		var f := f0 * pow(ratio, t) if use_exp else f0 + (f1 - f0) * t
		var v: float
		if wave == Wave.NOISE:
			var alpha := clampf(f, 0.005, 0.99)
			low += (_noise.randf_range(-1.0, 1.0) - low) * alpha
			v = low
		elif wave == Wave.BAND_NOISE:
			var alpha := clampf(f, 0.01, 0.98)
			low += (_noise.randf_range(-1.0, 1.0) - low) * alpha
			hp += (low - hp) * (alpha * 0.35)
			v = (low - hp) * 1.45
		else:
			if vib_hz > 0.0 and vib_depth > 0.0:
				vib_phase += vib_hz * inv_rate
				f *= 1.0 + sin(vib_phase * TAU) * vib_depth
			phase = fmod(phase + f * inv_rate, 1.0)
			if wave == Wave.SINE:
				v = sin(phase * TAU)
			elif wave == Wave.TRIANGLE:
				v = 4.0 * absf(phase - 0.5) - 1.0
			elif wave == Wave.PLUCK:
				var a := phase * TAU
				v = sin(a) * 0.78 + sin(2.0 * a) * 0.22
			else:
				# Soft rounded square: warm toy-like odd harmonics without harsh buzz.
				var a := phase * TAU
				v = (sin(a) + 0.33 * sin(3.0 * a) + 0.14 * sin(5.0 * a)) * 0.78
		var env := 1.0
		if i < attack_n:
			var r := float(i) / attack_n
			env = 0.5 - 0.5 * cos(PI * r)
		var rem := count - i
		if rem < release_n:
			var r := float(rem) / release_n
			env *= 0.5 - 0.5 * cos(PI * r)
		if decay_rate > 0.0:
			env *= exp(-t * decay_rate)
		var idx := posmod(first + i, buf_len) if wrap else (first + i)
		buf[idx] += v * env * volume


func _buffer(seconds: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(maxi(int(round(seconds * RATE)), 1))
	return buf


## Normalizes to target_peak and tapers both ends so no effect clicks or clips.
func _polish(buf: PackedFloat32Array, target_peak: float, fade_in := 0.006, fade_out := 0.014) -> PackedFloat32Array:
	var n := buf.size()
	if n <= 0:
		return buf
	var peak := 0.0
	for i in n:
		var a := absf(buf[i])
		if a > peak:
			peak = a
	if peak > 0.0001:
		var gain := minf(target_peak, 0.78) / peak
		for i in n:
			buf[i] *= gain
	var in_n := mini(int(round(fade_in * RATE)), n / 3)
	for i in in_n:
		var u := float(i) / float(maxi(in_n, 1))
		buf[i] *= u * u
	var out_n := mini(int(round(fade_out * RATE)), n / 2)
	for i in out_n:
		var u := float(i) / float(maxi(out_n, 1))
		buf[n - 1 - i] *= u * u
	buf[0] = 0.0
	buf[n - 1] = 0.0
	return buf


func _to_wav(buf: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -0.97, 0.97) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav


## Soft bell/marimba note helper for melodic SFX.
func _bell(buf: PackedFloat32Array, start: float, length: float, freq: float, volume: float,
		shimmer := 0.25, decay_rate := 3.2) -> void:
	_tone(buf, RATE, start, length, freq, freq, Wave.SINE, volume, 0.006, length * 0.4, false, decay_rate)
	_tone(buf, RATE, start, length * 0.75, freq * 2.0, freq * 2.0, Wave.SINE, volume * shimmer, 0.006, length * 0.35, false, decay_rate * 1.45)
	_tone(buf, RATE, start, length * 0.45, freq * 3.0, freq * 3.0, Wave.SINE, volume * shimmer * 0.28, 0.005, length * 0.25, false, decay_rate * 2.1)


func _marimba(buf: PackedFloat32Array, start: float, length: float, freq: float, volume: float) -> void:
	_tone(buf, RATE, start, length, freq, freq * 0.996, Wave.PLUCK, volume, 0.005, length * 0.45, true, 3.6)
	_tone(buf, RATE, start, length * 0.35, freq * 2.0, freq * 2.0, Wave.SINE, volume * 0.18, 0.004, length * 0.2, false, 6.0)


## Every effect and the function that synthesises it. The order matters: they share one noise
## generator, so all of them are built together and in this order.
func _effect_makers() -> Dictionary:
	return {
		&"jump": _sfx_jump,
		&"land": _sfx_land,
		&"attack": _sfx_attack,
		&"roll": _sfx_roll,
		&"dive": _sfx_dive,
		&"pound": _sfx_pound,
		&"walljump": _sfx_walljump,
		&"grab": _sfx_grab,
		&"hurt": _sfx_hurt,
		&"coin": _sfx_coin,
		&"cage": _sfx_cage,
		&"friend": _sfx_friend,
		&"enemy": _sfx_enemy,
		&"spring": _sfx_spring,
		&"checkpoint": _sfx_checkpoint,
		&"gate": _sfx_gate,
		&"win": _sfx_win,
		&"click": _sfx_click,
		&"sparkle": _sfx_sparkle,
		&"treasure": _sfx_treasure,
		&"poof": _sfx_poof,
		&"splinter": _sfx_splinter,
		&"confetti": _sfx_confetti,
		&"whoosh": _sfx_whoosh,
		&"bounce": _sfx_bounce,
		&"switch_on": _sfx_switch.bind(true),
		&"switch_off": _sfx_switch.bind(false),
		&"door": _sfx_door,
		&"rumble": _sfx_rumble,
		&"boss_hit": _sfx_boss_hit,
		&"boss_roar": _sfx_boss_roar,
		&"ui_open": _sfx_ui_toggle.bind(true),
		&"ui_close": _sfx_ui_toggle.bind(false),
		&"star": _sfx_star,
		&"medal": _sfx_medal,
		&"babble_0": _sfx_babble.bind(0),
		&"babble_1": _sfx_babble.bind(1),
		&"babble_2": _sfx_babble.bind(2),
		&"babble_3": _sfx_babble.bind(3),
		&"babble_4": _sfx_babble.bind(4),
	}


func _build_effects() -> void:
	var step_a := _sfx_step(195.0, 112.0, 0.26)
	var step_b := _sfx_step(245.0, 140.0, 0.34)
	var step_c := _sfx_step(170.0, 96.0, 0.20)
	_step_variants = [
		_to_wav(step_a, RATE),
		_to_wav(step_b, RATE),
		_to_wav(step_c, RATE),
	]
	var makers := _effect_makers()
	for sound: StringName in makers:
		var make: Callable = makers[sound]
		streams[sound] = _to_wav(make.call(), RATE)
	streams[&"step"] = _step_variants[0]


## Takes the effects from a file written by save_effects. False, with nothing changed, when the
## file is missing or does not hold every effect.
func _load_effects(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var file := load(path) as Resource
	if file == null:
		return false
	var sounds: Dictionary = file.get_meta(&"sounds", {})
	var steps: Array = file.get_meta(&"steps", [])
	var makers := _effect_makers()
	if steps.size() != STEP_VARIANTS or not file.has_meta(&"noise_state") or not sounds.has_all(makers.keys()):
		return false
	for sound: StringName in makers:
		streams[sound] = sounds[sound]
	_step_variants.assign(steps)
	streams[&"step"] = _step_variants[0]
	for method: StringName in BAKED_EXTRAS:
		if sounds.has(method) and has_method(method):
			set(BAKED_EXTRAS[method], sounds[method])
	# The music's noise goes on from where the effects left the generator.
	_noise.state = file.get_meta(&"noise_state")
	return true


## For tools/bake_sfx.gd: synthesises every effect afresh and writes the file. Call it on a new
## instance outside the tree, so that nothing already loaded or played gets in.
func save_effects(path: String) -> Error:
	_noise.seed = 1234
	_build_effects()
	var sounds := {}
	for sound: StringName in _effect_makers():
		sounds[sound] = streams[sound]
	var noise_state := _noise.state
	for method: StringName in BAKED_EXTRAS:
		if has_method(method):
			sounds[method] = call(method)
	var file := Resource.new()
	for sound: StringName in sounds:
		# Fixed ids: baking unchanged sounds again changes nothing in the file.
		(sounds[sound] as Resource).resource_scene_unique_id = String(sound)
	for i in _step_variants.size():
		_step_variants[i].resource_scene_unique_id = "step_%d" % i
	file.set_meta(&"sounds", sounds)
	file.set_meta(&"steps", Array(_step_variants))
	file.set_meta(&"noise_state", noise_state)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return ResourceSaver.save(file, path, ResourceSaver.FLAG_COMPRESS)


func _sfx_step(f0: float, f1: float, noise_cut: float) -> PackedFloat32Array:
	var buf := _buffer(0.056)
	_tone(buf, RATE, 0.0, 0.05, f0, f1, Wave.SINE, 0.45, 0.005, 0.03, true, 4.5)
	_tone(buf, RATE, 0.0, 0.044, noise_cut, noise_cut * 0.5, Wave.BAND_NOISE, 0.55, 0.004, 0.025, false, 4.8)
	return _polish(buf, 0.19, 0.006, 0.012)


func _sfx_jump() -> PackedFloat32Array:
	var buf := _buffer(0.19)
	_tone(buf, RATE, 0.0, 0.17, 255.0, 590.0, Wave.TRIANGLE, 0.52, 0.007, 0.07, true, 2.2)
	_tone(buf, RATE, 0.0, 0.16, 510.0, 1080.0, Wave.SINE, 0.24, 0.008, 0.07, true, 2.8)
	_tone(buf, RATE, 0.0, 0.06, 0.45, 0.18, Wave.BAND_NOISE, 0.18, 0.005, 0.035, false, 4.0)
	return _polish(buf, 0.44)


func _sfx_land() -> PackedFloat32Array:
	var buf := _buffer(0.13)
	_tone(buf, RATE, 0.0, 0.11, 165.0, 66.0, Wave.SINE, 0.65, 0.006, 0.055, true, 3.8)
	_tone(buf, RATE, 0.0, 0.09, 210.0, 90.0, Wave.TRIANGLE, 0.22, 0.006, 0.05, true, 4.2)
	_tone(buf, RATE, 0.0, 0.11, 0.24, 0.08, Wave.NOISE, 0.45, 0.006, 0.06, false, 4.5)
	return _polish(buf, 0.42)


func _sfx_attack() -> PackedFloat32Array:
	var buf := _buffer(0.14)
	_tone(buf, RATE, 0.0, 0.12, 420.0, 185.0, Wave.PLUCK, 0.36, 0.006, 0.06, true, 3.2)
	_tone(buf, RATE, 0.0, 0.13, 0.58, 0.20, Wave.BAND_NOISE, 0.68, 0.008, 0.065, false, 2.6)
	_tone(buf, RATE, 0.015, 0.07, 760.0, 320.0, Wave.SINE, 0.18, 0.005, 0.04, true, 3.5)
	return _polish(buf, 0.46)


func _sfx_roll() -> PackedFloat32Array:
	var buf := _buffer(0.28)
	_tone(buf, RATE, 0.0, 0.15, 0.26, 0.14, Wave.BAND_NOISE, 0.52, 0.015, 0.07, false, 1.5)
	_tone(buf, RATE, 0.11, 0.16, 0.32, 0.12, Wave.BAND_NOISE, 0.48, 0.015, 0.08, false, 1.8)
	_tone(buf, RATE, 0.0, 0.26, 195.0, 125.0, Wave.SINE, 0.34, 0.012, 0.10, true, 1.8, 12.0, 0.09)
	return _polish(buf, 0.36, 0.008, 0.02)


func _sfx_dive() -> PackedFloat32Array:
	var buf := _buffer(0.25)
	_tone(buf, RATE, 0.0, 0.22, 680.0, 240.0, Wave.SINE, 0.46, 0.008, 0.10, true, 1.8)
	_tone(buf, RATE, 0.0, 0.18, 520.0, 195.0, Wave.TRIANGLE, 0.24, 0.008, 0.09, true, 2.4)
	_tone(buf, RATE, 0.0, 0.23, 0.44, 0.12, Wave.BAND_NOISE, 0.42, 0.010, 0.10, false, 2.0)
	return _polish(buf, 0.42)


func _sfx_pound() -> PackedFloat32Array:
	var buf := _buffer(0.35)
	_tone(buf, RATE, 0.0, 0.30, 148.0, 38.0, Wave.SINE, 0.85, 0.006, 0.14, true, 2.6)
	_tone(buf, RATE, 0.0, 0.18, 225.0, 72.0, Wave.TRIANGLE, 0.42, 0.005, 0.09, true, 3.4)
	_tone(buf, RATE, 0.0, 0.28, 0.19, 0.05, Wave.NOISE, 0.68, 0.006, 0.14, false, 2.8)
	_tone(buf, RATE, 0.04, 0.12, 0.45, 0.18, Wave.BAND_NOISE, 0.26, 0.008, 0.06, false, 4.0)
	return _polish(buf, 0.72, 0.006, 0.025)


func _sfx_walljump() -> PackedFloat32Array:
	var buf := _buffer(0.17)
	_tone(buf, RATE, 0.0, 0.05, 0.42, 0.18, Wave.BAND_NOISE, 0.34, 0.005, 0.028, false, 4.5)
	_tone(buf, RATE, 0.0, 0.15, 360.0, 880.0, Wave.PLUCK, 0.44, 0.006, 0.065, true, 2.2)
	_tone(buf, RATE, 0.02, 0.13, 720.0, 1340.0, Wave.SINE, 0.24, 0.006, 0.06, true, 2.8)
	return _polish(buf, 0.44)


func _sfx_grab() -> PackedFloat32Array:
	var buf := _buffer(0.12)
	_tone(buf, RATE, 0.0, 0.055, 250.0, 310.0, Wave.PLUCK, 0.42, 0.005, 0.028, true, 3.8)
	_tone(buf, RATE, 0.042, 0.065, 330.0, 390.0, Wave.PLUCK, 0.48, 0.005, 0.032, true, 3.5)
	_tone(buf, RATE, 0.0, 0.08, 0.28, 0.12, Wave.BAND_NOISE, 0.28, 0.006, 0.04, false, 4.0)
	return _polish(buf, 0.38)


func _sfx_hurt() -> PackedFloat32Array:
	var buf := _buffer(0.30)
	_tone(buf, RATE, 0.0, 0.26, 295.0, 128.0, Wave.SQUARE, 0.34, 0.008, 0.12, true, 1.9, 14.0, 0.08)
	_tone(buf, RATE, 0.0, 0.24, 180.0, 92.0, Wave.SINE, 0.44, 0.008, 0.11, true, 2.2)
	_tone(buf, RATE, 0.0, 0.14, 0.22, 0.08, Wave.NOISE, 0.32, 0.007, 0.07, false, 3.2)
	return _polish(buf, 0.56)


func _sfx_coin() -> PackedFloat32Array:
	var buf := _buffer(0.26)
	_bell(buf, 0.0, 0.14, 987.77, 0.44, 0.22, 4.2)
	_bell(buf, 0.065, 0.19, 1318.51, 0.52, 0.26, 3.6)
	return _polish(buf, 0.28, 0.006, 0.025)


func _sfx_cage() -> PackedFloat32Array:
	var buf := _buffer(0.34)
	_tone(buf, RATE, 0.0, 0.14, 0.52, 0.18, Wave.BAND_NOISE, 0.62, 0.006, 0.07, false, 3.2)
	_tone(buf, RATE, 0.0, 0.16, 310.0, 118.0, Wave.PLUCK, 0.42, 0.006, 0.07, true, 3.2)
	_tone(buf, RATE, 0.055, 0.10, 440.0, 260.0, Wave.TRIANGLE, 0.24, 0.005, 0.05, true, 4.0)
	_bell(buf, 0.09, 0.22, 698.46, 0.24, 0.2, 3.5)
	_bell(buf, 0.14, 0.19, 880.0, 0.22, 0.2, 3.5)
	return _polish(buf, 0.52)


func _sfx_friend() -> PackedFloat32Array:
	var buf := _buffer(0.64)
	var notes: Array[float] = [659.25, 830.61, 987.77, 1318.51]
	for i in notes.size():
		var t := i * 0.075
		_marimba(buf, t, 0.26, notes[i], 0.46)
		_bell(buf, t + 0.01, 0.34, notes[i] * 2.0, 0.15, 0.15, 3.8)
	_bell(buf, 0.24, 0.39, 1318.51, 0.34, 0.25, 2.8)
	_bell(buf, 0.26, 0.37, 987.77, 0.22, 0.18, 3.0)
	return _polish(buf, 0.54, 0.006, 0.04)


func _sfx_enemy() -> PackedFloat32Array:
	var buf := _buffer(0.22)
	_tone(buf, RATE, 0.0, 0.11, 440.0, 145.0, Wave.PLUCK, 0.52, 0.005, 0.05, true, 3.4)
	_tone(buf, RATE, 0.06, 0.14, 290.0, 560.0, Wave.SINE, 0.36, 0.006, 0.07, true, 3.0)
	_tone(buf, RATE, 0.0, 0.10, 0.38, 0.14, Wave.BAND_NOISE, 0.36, 0.005, 0.05, false, 4.0)
	return _polish(buf, 0.48)


func _sfx_spring() -> PackedFloat32Array:
	var buf := _buffer(0.42)
	_tone(buf, RATE, 0.0, 0.38, 195.0, 790.0, Wave.SINE, 0.56, 0.007, 0.16, true, 1.4, 17.0, 0.11)
	_tone(buf, RATE, 0.0, 0.28, 280.0, 960.0, Wave.TRIANGLE, 0.24, 0.008, 0.12, true, 2.0, 17.0, 0.09)
	_tone(buf, RATE, 0.0, 0.06, 0.36, 0.14, Wave.BAND_NOISE, 0.16, 0.005, 0.03, false, 4.2)
	return _polish(buf, 0.56, 0.006, 0.03)


func _sfx_checkpoint() -> PackedFloat32Array:
	var buf := _buffer(0.66)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	for i in notes.size():
		_bell(buf, i * 0.095, 0.36, notes[i], 0.42, 0.22, 2.9)
		_marimba(buf, i * 0.095, 0.22, notes[i], 0.20)
	return _polish(buf, 0.48, 0.006, 0.045)


func _sfx_gate() -> PackedFloat32Array:
	var buf := _buffer(0.86)
	_tone(buf, RATE, 0.0, 0.72, 0.12, 0.05, Wave.NOISE, 0.62, 0.08, 0.28, false, 0.6)
	_tone(buf, RATE, 0.0, 0.70, 72.0, 118.0, Wave.TRIANGLE, 0.38, 0.07, 0.26, true, 0.5)
	_bell(buf, 0.50, 0.34, 392.0, 0.32, 0.18, 2.6)
	_bell(buf, 0.54, 0.30, 783.99, 0.22, 0.16, 3.0)
	return _polish(buf, 0.56, 0.015, 0.04)


func _sfx_win() -> PackedFloat32Array:
	var buf := _buffer(1.18)
	var melody := [
		[0.00, 523.25, 0.20],
		[0.10, 659.25, 0.20],
		[0.20, 783.99, 0.24],
		[0.32, 1046.50, 0.26],
		[0.44, 783.99, 0.18],
		[0.54, 1046.50, 0.62],
	]
	for item: Array in melody:
		var t: float = item[0]
		var f: float = item[1]
		var dur: float = item[2]
		_marimba(buf, t, dur, f, 0.42)
		_bell(buf, t, dur + 0.08 if t < 0.5 else dur, f, 0.26, 0.24, 2.5)
	# Warm final C-major shimmer chord.
	_bell(buf, 0.55, 0.61, 523.25, 0.22, 0.16, 2.4)
	_bell(buf, 0.57, 0.59, 659.25, 0.22, 0.18, 2.4)
	_bell(buf, 0.59, 0.57, 783.99, 0.22, 0.20, 2.4)
	_bell(buf, 0.66, 0.42, 1567.98, 0.14, 0.18, 3.2)
	return _polish(buf, 0.60, 0.008, 0.06)


func _sfx_click() -> PackedFloat32Array:
	var buf := _buffer(0.052)
	_tone(buf, RATE, 0.0, 0.046, 820.0, 560.0, Wave.SINE, 0.52, 0.005, 0.025, true, 4.2)
	_tone(buf, RATE, 0.0, 0.028, 1240.0, 880.0, Wave.PLUCK, 0.22, 0.004, 0.018, true, 5.0)
	return _polish(buf, 0.30, 0.006, 0.012)


func _sfx_sparkle() -> PackedFloat32Array:
	var buf := _buffer(0.40)
	var notes: Array[float] = [1046.50, 1318.51, 1567.98, 1975.53]
	for i in notes.size():
		_bell(buf, i * 0.055, 0.22, notes[i], 0.34 - i * 0.03, 0.28, 4.2)
	return _polish(buf, 0.32, 0.006, 0.035)


func _sfx_treasure() -> PackedFloat32Array:
	var buf := _buffer(0.94)
	var climb: Array[float] = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.50, 1318.51]
	for i in climb.size():
		var t := i * 0.062
		_marimba(buf, t, 0.22, climb[i], 0.34)
		_bell(buf, t, 0.28, climb[i] * 1.0, 0.20, 0.24, 3.3)
	_bell(buf, 0.42, 0.50, 1046.50, 0.34, 0.25, 2.3)
	_bell(buf, 0.44, 0.48, 1318.51, 0.30, 0.26, 2.3)
	_bell(buf, 0.46, 0.46, 1567.98, 0.26, 0.26, 2.4)
	_bell(buf, 0.54, 0.36, 2093.0, 0.14, 0.18, 3.5)
	return _polish(buf, 0.58, 0.006, 0.055)


func _sfx_poof() -> PackedFloat32Array:
	var buf := _buffer(0.24)
	_tone(buf, RATE, 0.0, 0.22, 0.48, 0.10, Wave.BAND_NOISE, 0.68, 0.012, 0.12, false, 2.5)
	_tone(buf, RATE, 0.0, 0.12, 220.0, 102.0, Wave.SINE, 0.36, 0.007, 0.06, true, 3.5)
	return _polish(buf, 0.38, 0.008, 0.025)


func _sfx_splinter() -> PackedFloat32Array:
	var buf := _buffer(0.26)
	_tone(buf, RATE, 0.0, 0.09, 0.62, 0.28, Wave.BAND_NOISE, 0.62, 0.004, 0.045, false, 4.5)
	_tone(buf, RATE, 0.0, 0.08, 430.0, 210.0, Wave.PLUCK, 0.42, 0.004, 0.04, true, 4.2)
	_tone(buf, RATE, 0.05, 0.10, 0.54, 0.22, Wave.BAND_NOISE, 0.48, 0.004, 0.05, false, 4.2)
	_tone(buf, RATE, 0.055, 0.09, 590.0, 280.0, Wave.PLUCK, 0.34, 0.004, 0.045, true, 4.5)
	_tone(buf, RATE, 0.11, 0.12, 0.42, 0.16, Wave.BAND_NOISE, 0.32, 0.005, 0.06, false, 3.8)
	_tone(buf, RATE, 0.115, 0.10, 320.0, 165.0, Wave.PLUCK, 0.26, 0.005, 0.05, true, 4.0)
	return _polish(buf, 0.44, 0.006, 0.02)


func _sfx_confetti() -> PackedFloat32Array:
	var buf := _buffer(0.54)
	_tone(buf, RATE, 0.0, 0.12, 240.0, 88.0, Wave.SINE, 0.56, 0.006, 0.06, true, 3.6)
	_tone(buf, RATE, 0.0, 0.10, 0.42, 0.18, Wave.BAND_NOISE, 0.42, 0.006, 0.05, false, 4.0)
	for i in 7:
		var t := 0.07 + i * 0.055
		_tone(buf, RATE, t, 0.08, 0.65 - i * 0.05, 0.26, Wave.BAND_NOISE, 0.24 - i * 0.02, 0.008, 0.04, false, 3.2)
	_bell(buf, 0.10, 0.28, 1318.51, 0.20, 0.22, 3.8)
	_bell(buf, 0.18, 0.30, 1567.98, 0.18, 0.24, 3.6)
	return _polish(buf, 0.42, 0.006, 0.035)


func _sfx_whoosh() -> PackedFloat32Array:
	var buf := _buffer(0.28)
	_tone(buf, RATE, 0.0, 0.14, 0.14, 0.56, Wave.BAND_NOISE, 0.52, 0.04, 0.05, false, 0.0)
	_tone(buf, RATE, 0.10, 0.17, 0.52, 0.12, Wave.BAND_NOISE, 0.54, 0.03, 0.10, false, 1.4)
	_tone(buf, RATE, 0.02, 0.23, 300.0, 520.0, Wave.SINE, 0.12, 0.05, 0.10, true, 1.0)
	return _polish(buf, 0.36, 0.012, 0.03)


func _sfx_bounce() -> PackedFloat32Array:
	var buf := _buffer(0.25)
	_tone(buf, RATE, 0.0, 0.22, 215.0, 580.0, Wave.SINE, 0.58, 0.006, 0.10, true, 2.0, 19.0, 0.08)
	_tone(buf, RATE, 0.0, 0.12, 330.0, 440.0, Wave.TRIANGLE, 0.24, 0.006, 0.06, true, 3.2)
	_tone(buf, RATE, 0.0, 0.06, 0.28, 0.12, Wave.NOISE, 0.20, 0.005, 0.03, false, 4.5)
	return _polish(buf, 0.46, 0.006, 0.022)


func _sfx_switch(on: bool) -> PackedFloat32Array:
	var buf := _buffer(0.16)
	var f0 := 480.0 if on else 680.0
	var f1 := 760.0 if on else 420.0
	_tone(buf, RATE, 0.0, 0.045, 0.52, 0.22, Wave.BAND_NOISE, 0.24, 0.004, 0.02, false, 4.5)
	_marimba(buf, 0.0, 0.085, f0, 0.44)
	_marimba(buf, 0.048, 0.105, f1, 0.48)
	return _polish(buf, 0.36 if on else 0.32, 0.006, 0.016)


func _sfx_door() -> PackedFloat32Array:
	var buf := _buffer(0.64)
	_tone(buf, RATE, 0.0, 0.50, 0.14, 0.06, Wave.NOISE, 0.48, 0.04, 0.18, false, 1.0)
	_tone(buf, RATE, 0.05, 0.34, 240.0, 345.0, Wave.TRIANGLE, 0.22, 0.05, 0.14, true, 0.8, 9.0, 0.03)
	_tone(buf, RATE, 0.42, 0.18, 130.0, 62.0, Wave.SINE, 0.52, 0.006, 0.09, true, 3.2)
	_tone(buf, RATE, 0.42, 0.12, 0.28, 0.10, Wave.BAND_NOISE, 0.30, 0.006, 0.06, false, 3.8)
	return _polish(buf, 0.48, 0.012, 0.03)


func _sfx_rumble() -> PackedFloat32Array:
	var buf := _buffer(0.95)
	_tone(buf, RATE, 0.0, 0.92, 0.11, 0.045, Wave.NOISE, 0.68, 0.14, 0.34, false, 0.4)
	_tone(buf, RATE, 0.0, 0.90, 52.0, 42.0, Wave.SINE, 0.42, 0.12, 0.32, true, 0.4, 11.0, 0.12)
	_tone(buf, RATE, 0.06, 0.78, 96.0, 68.0, Wave.TRIANGLE, 0.18, 0.12, 0.28, true, 0.6, 8.0, 0.08)
	return _polish(buf, 0.50, 0.025, 0.06)


func _sfx_boss_hit() -> PackedFloat32Array:
	var buf := _buffer(0.32)
	_tone(buf, RATE, 0.0, 0.28, 155.0, 44.0, Wave.SINE, 0.80, 0.006, 0.13, true, 2.5)
	_tone(buf, RATE, 0.0, 0.20, 420.0, 145.0, Wave.SQUARE, 0.34, 0.006, 0.09, true, 3.0)
	_tone(buf, RATE, 0.0, 0.20, 0.36, 0.10, Wave.BAND_NOISE, 0.58, 0.006, 0.10, false, 3.0)
	return _polish(buf, 0.66, 0.006, 0.025)


func _sfx_boss_roar() -> PackedFloat32Array:
	var buf := _buffer(0.88)
	_tone(buf, RATE, 0.0, 0.28, 148.0, 215.0, Wave.SQUARE, 0.34, 0.05, 0.10, true, 0.0, 14.0, 0.07)
	_tone(buf, RATE, 0.22, 0.62, 210.0, 112.0, Wave.SQUARE, 0.38, 0.04, 0.26, true, 0.8, 13.0, 0.09)
	_tone(buf, RATE, 0.02, 0.82, 110.0, 68.0, Wave.TRIANGLE, 0.32, 0.06, 0.30, true, 0.7, 11.0, 0.06)
	_tone(buf, RATE, 0.04, 0.78, 0.16, 0.07, Wave.NOISE, 0.44, 0.08, 0.28, false, 0.7)
	return _polish(buf, 0.58, 0.015, 0.045)


func _sfx_ui_toggle(opening: bool) -> PackedFloat32Array:
	var buf := _buffer(0.16 if opening else 0.14)
	var f0 := 659.25 if opening else 783.99
	var f1 := 880.0 if opening else 587.33
	_tone(buf, RATE, 0.0, 0.09, f0, f0 * 1.02, Wave.PLUCK, 0.42, 0.007, 0.045, true, 3.2)
	_tone(buf, RATE, 0.048, 0.10 if opening else 0.088, f1, f1, Wave.SINE, 0.48, 0.007, 0.05, false, 3.0)
	return _polish(buf, 0.30 if opening else 0.26, 0.006, 0.018)


func _sfx_star() -> PackedFloat32Array:
	var buf := _buffer(0.58)
	var notes: Array[float] = [783.99, 987.77, 1174.66, 1567.98]
	for i in notes.size():
		_bell(buf, i * 0.07, 0.34, notes[i], 0.38, 0.28, 3.0)
	_bell(buf, 0.25, 0.32, 2349.32, 0.12, 0.2, 4.0)
	return _polish(buf, 0.50, 0.006, 0.04)


func _sfx_medal() -> PackedFloat32Array:
	var buf := _buffer(0.86)
	var notes: Array[float] = [698.46, 880.0, 1046.50, 1396.91]
	for i in notes.size():
		var t := i * 0.085
		_marimba(buf, t, 0.30, notes[i], 0.40)
		_bell(buf, t, 0.40, notes[i], 0.22, 0.24, 2.7)
	_bell(buf, 0.28, 0.56, 698.46, 0.20, 0.16, 2.3)
	_bell(buf, 0.30, 0.54, 880.0, 0.22, 0.18, 2.3)
	_bell(buf, 0.32, 0.52, 1046.50, 0.22, 0.20, 2.3)
	_bell(buf, 0.36, 0.48, 1396.91, 0.28, 0.25, 2.3)
	return _polish(buf, 0.56, 0.006, 0.05)


# Adapted from bibibobo (MIT), Copyright (c) 2026 hakihakii (Lumoswitch)
func _sfx_babble(vowel: int) -> PackedFloat32Array:
	const DUR := 0.09
	const FORMANTS := [Vector2(800, 1200), Vector2(400, 2200), Vector2(350, 800),
			Vector2(600, 1700), Vector2(300, 2600)]
	var pair: Vector2 = FORMANTS[vowel] * 1.1
	var first := 2.0 * sin(PI * minf(pair.x, RATE / 6.0) / RATE)
	var second := 2.0 * sin(PI * minf(pair.y, RATE / 6.0) / RATE)
	var low := Vector2.ZERO
	var band := Vector2.ZERO
	var phase := 0.0
	var base := midi_hz(79)
	var buf := _buffer(DUR)
	for i in buf.size():
		var x := float(i) / RATE
		var chirp := pow(2.0, 1.5 * exp(-30.0 * x) / 12.0)
		var step := base * chirp * (1.0 + 0.012 * sin(TAU * 6.0 * x)) / RATE
		var saw := 2.0 * phase - 1.0
		# Smooth the jump on either side of the wrap.
		if phase < step:
			var t := phase / step
			saw += (1.0 - t) * (1.0 - t)
		elif phase > 1.0 - step:
			var t := (phase - 1.0) / step
			saw -= (1.0 + t) * (1.0 + t)
		phase = fposmod(phase + step, 1.0)
		low.x += first * band.x
		low.y += second * band.y
		band.x += first * (saw - low.x - band.x / 4.0)
		band.y += second * (saw - low.y - band.y / 5.0)
		buf[i] = (band.x + 0.7 * band.y) * minf(1.0, x * 200.0) * minf(1.0, (DUR - x) * 40.0)
	return _polish(buf, 0.55)


# --- music -----------------------------------------------------------------

static func midi_hz(note: int) -> float:
	return 440.0 * pow(2.0, float(note - 69) / 12.0)


func _init_themes() -> void:
	_themes = {
		&"hub": {
			"bpm": 100.0,
			"bars": 8,
			"style": &"village",
			"roots": [53, 50, 46, 48, 53, 50, 43, 48],
			"chords": [
				[65, 69, 72], [62, 65, 69], [58, 62, 65], [60, 64, 67],
				[65, 69, 72], [62, 65, 69], [62, 67, 70], [60, 64, 67],
			],
			"melody": [
				[69, 0, 72, 0, 74, 0, 72, 0], [69, 0, 67, 65, 69, 0, 0, 0],
				[70, 0, 74, 0, 72, 0, 70, 0], [67, 0, 69, 72, 67, 0, 0, 0],
				[77, 0, 74, 0, 72, 0, 69, 0], [74, 0, 72, 69, 65, 0, 0, 0],
				[67, 0, 70, 0, 74, 0, 70, 0], [72, 0, 69, 0, 67, 0, 64, 0],
			],
		},
		&"meadow": {
			"bpm": 126.0,
			"bars": 8,
			"style": &"meadow",
			"roots": [48, 43, 45, 41, 48, 41, 43, 48],
			"chords": [
				[60, 64, 67], [59, 62, 67], [60, 64, 69], [60, 65, 69],
				[60, 64, 67], [60, 65, 69], [59, 62, 67], [60, 64, 67],
			],
			"melody": [
				[76, 0, 79, 76, 72, 0, 74, 76], [79, 0, 81, 79, 74, 0, 71, 0],
				[76, 0, 79, 81, 76, 0, 72, 0], [77, 0, 81, 77, 74, 0, 76, 77],
				[76, 0, 79, 76, 72, 0, 76, 79], [81, 0, 84, 81, 77, 0, 79, 0],
				[79, 77, 74, 0, 79, 76, 74, 71], [72, 0, 76, 79, 84, 0, 79, 0],
			],
		},
		&"snow": {
			"bpm": 104.0,
			"bars": 8,
			"style": &"snow",
			"roots": [55, 47, 48, 55, 52, 48, 45, 50],
			"chords": [
				[67, 71, 74], [66, 71, 74], [67, 72, 76], [67, 71, 74],
				[64, 67, 71], [67, 72, 76], [64, 69, 72], [66, 69, 74],
			],
			"melody": [
				[79, 0, 78, 0, 74, 0, 71, 0], [78, 0, 74, 0, 71, 0, 74, 0],
				[76, 0, 79, 0, 81, 0, 79, 0], [74, 0, 79, 78, 74, 0, 0, 0],
				[79, 0, 83, 0, 81, 0, 79, 0], [76, 0, 79, 0, 84, 0, 83, 0],
				[81, 0, 79, 76, 72, 0, 76, 0], [74, 0, 78, 0, 81, 0, 78, 0],
			],
		},
		&"forest": {
			"bpm": 114.0,
			"bars": 8,
			"style": &"forest",
			"roots": [45, 41, 48, 43, 45, 50, 52, 45],
			"chords": [
				[60, 64, 69], [60, 65, 69], [60, 64, 67], [59, 62, 67],
				[60, 64, 69], [62, 65, 69], [59, 64, 68], [60, 64, 69],
			],
			"melody": [
				[69, 0, 72, 71, 69, 0, 76, 0], [77, 0, 76, 74, 72, 0, 69, 0],
				[72, 0, 76, 79, 76, 0, 72, 0], [74, 0, 71, 67, 71, 0, 74, 0],
				[76, 0, 72, 71, 69, 0, 76, 79], [81, 0, 77, 74, 77, 0, 76, 74],
				[76, 0, 71, 68, 71, 0, 76, 74], [72, 0, 71, 69, 69, 0, 0, 0],
			],
		},
		&"desert": {
			"bpm": 118.0,
			"bars": 8,
			"style": &"desert",
			"roots": [50, 51, 50, 48, 50, 51, 43, 50],
			"chords": [
				[62, 66, 69], [63, 67, 70], [62, 66, 69], [60, 63, 67],
				[62, 66, 69], [63, 67, 70], [62, 67, 70], [62, 66, 69],
			],
			"melody": [
				[74, 0, 75, 78, 74, 0, 69, 0], [75, 0, 74, 70, 72, 0, 75, 0],
				[74, 0, 78, 79, 78, 75, 74, 0], [72, 0, 75, 74, 72, 70, 67, 0],
				[74, 0, 75, 78, 79, 0, 81, 0], [79, 78, 75, 0, 74, 0, 70, 0],
				[70, 0, 74, 75, 74, 70, 69, 0], [66, 0, 69, 74, 75, 74, 69, 0],
			],
		},
		# Bright and floating, a slow fanfare over bells (F major).
		&"sky": {
			"bpm": 104.0,
			"bars": 8,
			"style": &"snow",
			"roots": [53, 50, 46, 48, 53, 45, 46, 48],
			"chords": [
				[65, 69, 72], [62, 65, 69], [58, 62, 65], [60, 64, 67],
				[65, 69, 72], [57, 60, 64], [58, 62, 65], [60, 64, 70],
			],
			"melody": [
				[72, 0, 77, 0, 81, 79, 77, 0], [74, 0, 77, 0, 81, 0, 77, 0],
				[74, 0, 70, 74, 77, 0, 74, 0], [72, 0, 76, 0, 79, 0, 0, 0],
				[81, 0, 84, 0, 81, 79, 77, 0], [76, 0, 79, 0, 76, 0, 72, 0],
				[74, 0, 77, 79, 81, 0, 77, 0], [79, 0, 76, 0, 72, 0, 0, 0],
			],
		},
		&"lantern": {
			"bpm": 88.0,
			"bars": 8,
			"style": &"snow",
			"roots": [50, 46, 53, 48, 50, 43, 46, 45],
			"chords": [
				[62, 65, 69], [58, 62, 65], [65, 69, 72], [60, 64, 67],
				[62, 65, 69], [55, 58, 62], [58, 62, 65], [57, 61, 64],
			],
			"melody": [
				[74, 0, 0, 77, 81, 0, 79, 77], [74, 0, 77, 0, 70, 0, 0, 0],
				[72, 0, 0, 77, 81, 0, 84, 0], [79, 0, 76, 0, 72, 0, 0, 0],
				[74, 0, 0, 77, 81, 0, 86, 84], [82, 0, 79, 0, 74, 0, 0, 0],
				[77, 0, 74, 77, 82, 0, 81, 0], [76, 0, 73, 0, 69, 0, 0, 0],
			],
		},
		&"cave": {
			"bpm": 72.0,
			"bars": 8,
			"style": &"snow",
			"roots": [45, 43, 41, 40, 45, 48, 43, 40],
			"chords": [
				[57, 60, 64], [55, 59, 62], [57, 60, 65], [55, 59, 64],
				[57, 60, 64], [60, 64, 67], [55, 59, 62], [55, 59, 64],
			],
			"melody": [
				[0, 69, 72, 0, 0, 76, 0, 0], [0, 74, 0, 71, 0, 79, 0, 0],
				[0, 77, 76, 0, 0, 72, 0, 0], [0, 71, 0, 76, 0, 74, 0, 0],
				[0, 81, 79, 0, 0, 76, 0, 0], [0, 72, 0, 76, 0, 79, 0, 0],
				[0, 74, 0, 0, 0, 79, 0, 71], [0, 69, 0, 71, 0, 0, 76, 0],
			],
		},
		&"palm": {
			"bpm": 112.0,
			"bars": 8,
			"style": &"desert",
			"roots": [48, 53, 55, 45, 48, 53, 45, 55],
			"chords": [
				[60, 64, 67], [60, 65, 69], [59, 62, 67], [60, 64, 69],
				[60, 64, 67], [60, 65, 69], [60, 64, 69], [59, 62, 67],
			],
			"melody": [
				[72, 76, 0, 79, 76, 0, 72, 79], [77, 0, 81, 77, 0, 84, 79, 81],
				[79, 83, 0, 79, 84, 0, 79, 74], [76, 81, 0, 79, 76, 0, 72, 76],
				[84, 79, 0, 76, 72, 0, 79, 76], [77, 81, 0, 84, 81, 0, 77, 72],
				[76, 0, 72, 76, 79, 0, 76, 72], [79, 74, 0, 79, 74, 0, 79, 84],
			],
		},
	}


## A note of the bar under way, rendered later: a whole bar in one frame is a visible hitch.
func _note(start: float, length: float, f0: float, f1: float, wave: Wave, volume: float,
		attack: float, release: float, exp_sweep: bool, decay_rate: float) -> void:
	_build_notes.append(_tone.bind(start, length, f0, f1, wave, volume, attack, release,
			exp_sweep, decay_rate, 0.0, 0.0, true))


func _music_bass(start: float, length: float, midi: int, volume: float, pluck := false) -> void:
	var f := midi_hz(midi)
	_note(start, length, f, f, Wave.SINE, volume, 0.012, length * 0.35, false, 2.2 if pluck else 0.9)
	# Subtle octave overtone helps the bass read warmly on small phone speakers.
	_note(start, length * 0.85, f * 2.0, f * 2.0, Wave.TRIANGLE, volume * 0.24, 0.010, length * 0.35, false, 2.8 if pluck else 1.4)


func _music_drum_kick(start: float, volume: float) -> void:
	_note(start, 0.14, 138.0, 56.0, Wave.SINE, volume, 0.005, 0.08, true, 3.6)


func _music_drum_hat(start: float, volume: float, cut := 0.55) -> void:
	_note(start, 0.06, cut, cut * 0.6, Wave.BAND_NOISE, volume, 0.004, 0.035, false, 4.5)


func _music_drum_wood(start: float, freq: float, volume: float) -> void:
	_note(start, 0.075, freq, freq * 0.92, Wave.PLUCK, volume, 0.004, 0.04, true, 5.0)


func _render_bar(theme: Dictionary, bar: int) -> void:
	var bpm: float = theme["bpm"]
	var beat := 60.0 / bpm
	var half := beat * 0.5
	var start := float(bar) * 4.0 * beat
	var style: StringName = theme["style"]
	var roots: Array = theme["roots"]
	var chords: Array = theme["chords"]
	var melody: Array = theme["melody"]
	var root: int = roots[bar]
	var chord: Array = chords[bar]
	var line: Array = melody[bar]

	if style == &"village":
		_music_bass(start, beat * 1.9, root, 0.30, false)
		_music_bass(start + 2.0 * beat, beat * 1.9, root + 7, 0.24, false)
		for i in 8:
			var cn: int = chord[i % 3]
			_note(start + i * half, half * 1.5, midi_hz(cn), midi_hz(cn),
					Wave.PLUCK, 0.11, 0.012, half * 0.8, false, 2.8)
			var note: int = line[i]
			if note > 0:
				var f := midi_hz(note)
				_note(start + i * half, beat * 0.95, f, f,
						Wave.SINE, 0.30, 0.018, beat * 0.45, false, 1.4)
				_note(start + i * half, beat * 0.7, f, f,
						Wave.TRIANGLE, 0.10, 0.018, beat * 0.35, false, 2.0)
		_music_drum_kick(start, 0.16)
		_music_drum_hat(start + beat, 0.07, 0.42)
		_music_drum_hat(start + 3.0 * beat, 0.07, 0.42)
	elif style == &"meadow":
		for b in 4:
			var bn := root + (7 if b % 2 == 1 else 0)
			_music_bass(start + b * beat, beat * 0.75, bn, 0.29, true)
			if b == 0 or b == 2:
				_music_drum_kick(start + b * beat, 0.22)
			else:
				_music_drum_hat(start + b * beat, 0.12, 0.56)
			_music_drum_hat(start + b * beat + half, 0.06, 0.68)
			# Sunny offbeat chord pluck.
			for j in 3:
				var cf := midi_hz(int(chord[j]))
				_note(start + b * beat + half, half * 0.85, cf, cf,
						Wave.PLUCK, 0.085, 0.008, half * 0.45, false, 3.6)
		for i in 8:
			var note: int = line[i]
			if note > 0:
				var f := midi_hz(note)
				_note(start + i * half, half * 1.12, f, f,
						Wave.TRIANGLE, 0.26, 0.010, half * 0.42, false, 2.0)
				_note(start + i * half, half * 0.9, f * 2.0, f * 2.0,
						Wave.SINE, 0.06, 0.010, half * 0.4, false, 3.4)
	elif style == &"snow":
		_music_bass(start, beat * 2.2, root, 0.24, false)
		_music_bass(start + 2.0 * beat, beat * 2.2, root + 7, 0.18, false)
		for i in 8:
			var cn: int = chord[i % 3] + (12 if i >= 4 else 0)
			var cf := midi_hz(cn)
			_note(start + i * half, half * 2.1, cf, cf,
					Wave.SINE, 0.10, 0.012, half * 1.1, false, 2.6)
			_note(start + i * half, half * 1.2, cf * 2.0, cf * 2.0,
					Wave.SINE, 0.04, 0.010, half * 0.7, false, 3.8)
			var note: int = line[i]
			if note > 0:
				var f := midi_hz(note)
				_note(start + i * half, beat * 1.15, f, f,
						Wave.SINE, 0.28, 0.010, beat * 0.65, false, 2.4)
				_note(start + i * half, beat * 0.85, f * 2.0, f * 2.0,
						Wave.SINE, 0.10, 0.010, beat * 0.45, false, 3.5)
				_note(start + i * half, half * 1.0, f, f,
						Wave.TRIANGLE, 0.07, 0.014, half * 0.5, false, 2.8)
			if i % 2 == 0:
				_music_drum_hat(start + i * half, 0.055, 0.78)
		_music_drum_kick(start, 0.12)
	elif style == &"forest":
		for b in 4:
			var bn := root + (12 if b == 3 else (7 if b == 1 else 0))
			_music_bass(start + b * beat, beat * 0.68, bn, 0.27, true)
			if b == 0 or b == 2:
				_music_drum_wood(start + b * beat, 340.0 if b == 0 else 280.0, 0.12)
			else:
				_music_drum_hat(start + b * beat, 0.08, 0.50)
			# Playful offbeat marimba chord.
			var c_note: int = chord[b % 3]
			var cf := midi_hz(c_note)
			_note(start + b * beat + half, half * 0.9, cf, cf,
					Wave.PLUCK, 0.14, 0.008, half * 0.5, false, 3.8)
			_note(start + b * beat + half, half * 0.8, midi_hz(int(chord[(b + 1) % 3])), midi_hz(int(chord[(b + 1) % 3])),
					Wave.SINE, 0.09, 0.008, half * 0.45, false, 3.6)
		for i in 8:
			var note: int = line[i]
			if note > 0:
				var f := midi_hz(note)
				_note(start + i * half, half * 0.92, f, f,
						Wave.PLUCK, 0.24, 0.009, half * 0.42, false, 2.8)
				_note(start + i * half, half * 0.86, f, f,
						Wave.SQUARE, 0.075, 0.012, half * 0.4, false, 2.8)
	elif style == &"desert":
		_music_bass(start, beat * 1.6, root, 0.28, true)
		_music_bass(start + 2.0 * beat, beat * 1.6, root + 7, 0.24, true)
		# Hand-drum groove: dum . tek . dum tek . tek
		_music_drum_kick(start, 0.28)
		_music_drum_wood(start + 2.0 * half, 430.0, 0.18)
		_music_drum_hat(start + 2.0 * half, 0.13, 0.62)
		_music_drum_kick(start + 4.0 * half, 0.26)
		_music_drum_wood(start + 5.0 * half, 480.0, 0.14)
		_music_drum_hat(start + 5.0 * half, 0.10, 0.68)
		_music_drum_wood(start + 7.0 * half, 410.0, 0.16)
		_music_drum_hat(start + 7.0 * half, 0.11, 0.60)
		for i in 8:
			var cn: int = chord[i % 3]
			var cf := midi_hz(cn)
			_note(start + i * half, half * 0.95, cf, cf,
					Wave.PLUCK, 0.10, 0.008, half * 0.5, false, 3.6)
			var note: int = line[i]
			if note > 0:
				var f := midi_hz(note)
				_note(start + i * half, half * 1.05, f, f,
						Wave.TRIANGLE, 0.25, 0.010, half * 0.45, false, 2.0)
				_note(start + i * half, half * 0.8, f, f,
						Wave.SQUARE, 0.06, 0.012, half * 0.4, false, 2.6)


## Builds one incremental slice of _target_theme (one bar's notes listed, one note, normalize, or one PCM pack chunk).
func _build_music_step() -> void:
	if _target_theme == &"" or _music_cache.has(_target_theme):
		return
	if _building_theme != _target_theme:
		var theme: Dictionary = _themes[_target_theme]
		var bpm: float = theme["bpm"]
		var bars: int = theme["bars"]
		var seconds := float(bars) * 4.0 * (60.0 / bpm)
		_building_theme = _target_theme
		_build_bars = bars
		_build_step = 0
		_build_pack_pos = 0
		_build_gain = 1.0
		_build_buf = PackedFloat32Array()
		_build_buf.resize(maxi(int(round(seconds * MUSIC_RATE)), 1))
		_build_bytes = PackedByteArray()
		_build_notes.clear()
		return
	if not _build_notes.is_empty():
		(_build_notes.pop_front() as Callable).call(_build_buf, MUSIC_RATE)
		return
	if _build_step < _build_bars:
		_render_bar(_themes[_building_theme], _build_step)
		_build_step += 1
		return
	if _build_step == _build_bars:
		var n := _build_buf.size()
		var peak := 0.0
		for i in n:
			var a := absf(_build_buf[i])
			if a > peak:
				peak = a
		_build_gain = (MUSIC_TARGET_PEAK / peak) if peak > 0.0001 else 1.0
		_build_bytes = PackedByteArray()
		_build_bytes.resize(n * 2)
		_build_pack_pos = 0
		_build_step += 1
		return
	var total := _build_buf.size()
	if _build_pack_pos < total:
		var end_pos := mini(_build_pack_pos + PACK_CHUNK, total)
		for i in range(_build_pack_pos, end_pos):
			_build_bytes.encode_s16(i * 2, int(clampf(_build_buf[i] * _build_gain, -0.97, 0.97) * 32767.0))
		_build_pack_pos = end_pos
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MUSIC_RATE
	wav.stereo = false
	wav.data = _build_bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	_music_cache[_building_theme] = wav
	_building_theme = &""
	_build_buf = PackedFloat32Array()
	_build_bytes = PackedByteArray()
	if _active_theme == &"" and _target_theme != &"" and _music_cache.has(_target_theme):
		_swap_to_theme(_target_theme)
