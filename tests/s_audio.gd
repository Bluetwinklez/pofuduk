extends Node
## Audio verification test: run with  godot --headless --path . res://tests/s_audio.tscn

const REQUIRED_KEYS: Array[StringName] = [
	&"jump", &"land", &"attack", &"roll", &"dive", &"pound", &"walljump", &"grab",
	&"hurt", &"coin", &"cage", &"friend", &"enemy", &"spring", &"checkpoint", &"gate",
	&"win", &"click",
	&"step", &"sparkle", &"treasure", &"poof", &"splinter", &"confetti", &"whoosh",
	&"bounce", &"switch_on", &"switch_off", &"door", &"rumble", &"boss_hit", &"boss_roar",
	&"ui_open", &"ui_close", &"star", &"medal",
]

const MAX_SFX_SEC := 1.6
const MIN_SFX_PEAK := 0.05
const MAX_SFX_PEAK := 0.85
const EDGE_MS := 0.002
const EDGE_MAX := 0.06
const MUSIC_WAIT_MSEC := 20000
const MIN_MUSIC_SEC := 8.0
const MAX_MUSIC_SEC := 40.0
const MAX_MUSIC_PEAK := 0.9

var _fails := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		print("ok   %s" % label)
	else:
		_fails += 1
		print("FAIL %s" % label)


func _wav_peak(wav: AudioStreamWAV) -> float:
	var data := wav.data
	var count := data.size() / 2
	var peak := 0.0
	for i in count:
		var s := absf(float(data.decode_s16(i * 2)) / 32768.0)
		if s > peak:
			peak = s
	return peak


func _wav_edge_max(wav: AudioStreamWAV) -> Vector2:
	var data := wav.data
	var count := data.size() / 2
	var edge_n := mini(int(round(EDGE_MS * float(wav.mix_rate))), count / 2)
	var first_max := 0.0
	var last_max := 0.0
	for i in edge_n:
		first_max = maxf(first_max, absf(float(data.decode_s16(i * 2)) / 32768.0))
		last_max = maxf(last_max, absf(float(data.decode_s16((count - 1 - i) * 2)) / 32768.0))
	return Vector2(first_max, last_max)


func _wav_duration(wav: AudioStreamWAV) -> float:
	return float(wav.data.size() / 2) / float(maxi(wav.mix_rate, 1))


func _playing_music_players() -> int:
	var count := 0
	for child in Sfx.get_children():
		if child is AudioStreamPlayer:
			var p := child as AudioStreamPlayer
			if p.playing and p.stream is AudioStreamWAV:
				var wav := p.stream as AudioStreamWAV
				if wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
					count += 1
	return count


func _wait_for_new_music(prev_stream: AudioStreamWAV, expect_change: bool) -> bool:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < MUSIC_WAIT_MSEC:
		await get_tree().process_frame
		if Sfx.music_stream != null and (not expect_change or Sfx.music_stream != prev_stream):
			return true
	return false


func _ready() -> void:
	await get_tree().process_frame
	var saved_hub: bool = Game.in_hub
	var saved_level: String = str(Game.save.level)

	# 1. Sound effect keys, buffers, durations, peaks, and click-free edges.
	for key in REQUIRED_KEYS:
		var has_key := Sfx.streams.has(key)
		_check(has_key, "sfx key exists: %s" % String(key))
		if not has_key:
			continue
		var wav := Sfx.streams[key] as AudioStreamWAV
		var non_empty := wav != null and wav.data.size() >= 2
		_check(non_empty, "sfx non-empty: %s" % String(key))
		if not non_empty:
			continue
		var dur := _wav_duration(wav)
		_check(dur <= MAX_SFX_SEC, "sfx duration %.3fs <= %.1fs: %s" % [dur, MAX_SFX_SEC, String(key)])
		var peak := _wav_peak(wav)
		_check(peak >= MIN_SFX_PEAK and peak <= MAX_SFX_PEAK,
				"sfx peak %.3f in [%.2f, %.2f]: %s" % [peak, MIN_SFX_PEAK, MAX_SFX_PEAK, String(key)])
		var edges := _wav_edge_max(wav)
		_check(edges.x <= EDGE_MAX and edges.y <= EDGE_MAX,
				"sfx edges (%.3f, %.3f) <= %.2f: %s" % [edges.x, edges.y, EDGE_MAX, String(key)])

	# 2. Unknown sound key does nothing.
	var playing_before := 0
	for child in Sfx.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).playing:
			playing_before += 1
	Sfx.play(&"no_such_sound")
	var playing_after := 0
	for child in Sfx.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).playing:
			playing_after += 1
	_check(playing_after == playing_before, "play(&\"no_such_sound\") does nothing")

	# 3. Music themes build incrementally within 20s and have valid length and peak.
	Sfx.set_muted(false)
	Sfx.set_volumes(1.0, 1.0)
	Game.state = Game.State.PLAYING
	Game.state_changed.emit(Game.State.PLAYING)

	var places: Array[Dictionary] = [
		{"name": "hub", "hub": true, "level": "meadow"},
		{"name": "meadow", "hub": false, "level": "meadow"},
		{"name": "snow", "hub": false, "level": "snow"},
		{"name": "forest", "hub": false, "level": "forest"},
		{"name": "desert", "hub": false, "level": "desert"},
		{"name": "sky", "hub": false, "level": "sky"},
		{"name": "lantern", "hub": false, "level": "lantern"},
	]
	var prev_stream: AudioStreamWAV = null
	var seen_streams: Array[AudioStreamWAV] = []
	for place in places:
		var pname: String = place["name"]
		var expect_change := prev_stream != null
		Game.in_hub = bool(place["hub"])
		Game.save.level = str(place["level"])
		var ready := await _wait_for_new_music(prev_stream, expect_change)
		_check(ready, "music built within 20s: %s" % pname)
		if ready and Sfx.music_stream != null:
			var wav := Sfx.music_stream
			var dur := _wav_duration(wav)
			var peak := _wav_peak(wav)
			_check(dur >= MIN_MUSIC_SEC and dur <= MAX_MUSIC_SEC,
					"music length %.2fs in [%.0f, %.0f]: %s" % [dur, MIN_MUSIC_SEC, MAX_MUSIC_SEC, pname])
			_check(peak < MAX_MUSIC_PEAK,
					"music peak %.3f < %.2f: %s" % [peak, MAX_MUSIC_PEAK, pname])
			_check(not seen_streams.has(wav), "music stream distinct: %s" % pname)
			seen_streams.append(wav)
			prev_stream = wav

	Game.save.level = "cave"
	await get_tree().process_frame
	_check(Sfx._desired_theme_id() == &"lantern" and Sfx.music_stream == prev_stream,
		"the cave keeps the quiet theme already playing")

	# 4. Switching place twice in a row leaves at most one music player playing.
	Game.in_hub = false
	Game.save.level = "snow"
	await get_tree().process_frame
	Game.save.level = "meadow"
	await get_tree().process_frame
	var music_count_mid := _playing_music_players()
	_check(music_count_mid <= 1, "double switch mid-transition music players <= 1 (got %d)" % music_count_mid)
	for i in 60:
		await get_tree().process_frame
	var music_count_after := _playing_music_players()
	_check(music_count_after <= 1, "double switch settled music players <= 1 (got %d)" % music_count_after)

	# Restore in-memory state.
	Game.in_hub = saved_hub
	Game.save.level = saved_level

	if _fails == 0:
		print("RESULT audio: ok")
	else:
		print("RESULT audio: FAIL (%d failed)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
