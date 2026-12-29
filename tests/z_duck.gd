extends Node

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	Sfx.set_muted(false)
	Sfx.set_volumes(1.0, 1.0)
	Sfx.music_wanted = true
	Sfx.finish_music()
	var player := Sfx.music_player
	for i in 180:
		if Sfx._music_fade == 1.0:
			break
		await get_tree().process_frame
	_check(player.playing and Sfx._music_fade == 1.0, "music ready")
	var base := player.volume_db
	Sfx.play(&"coin")
	Sfx.play(&"friend", 1.0, -9.0)
	for i in 10:
		await get_tree().process_frame
	_check(player.volume_db == base and Sfx._duck_until == 0, "coin and dance leave music alone")
	Sfx.set_muted(true)
	Sfx.play(&"treasure")
	_check(AudioServer.is_bus_mute(0) and Sfx._duck_until == 0, "muted treasure")
	Sfx.set_muted(false)
	var start := Time.get_ticks_msec()
	Sfx.play(&"treasure")
	var wav: AudioStreamWAV = Sfx.streams[&"treasure"]
	var finish := start + ceili(wav.get_length() * 1000.0)
	while Time.get_ticks_msec() - start < 150 and base - player.volume_db < 7.5:
		await get_tree().process_frame
	var elapsed := Time.get_ticks_msec() - start
	var drop := base - player.volume_db
	_check(elapsed <= 150 and drop >= 7.5 and drop <= 8.5, "drop %.2f dB in %d ms" % [drop, elapsed])
	while Time.get_ticks_msec() < finish:
		await get_tree().process_frame
	_check(base - player.volume_db >= 7.5, "low through the jingle")
	while Time.get_ticks_msec() - finish < 600 and not is_equal_approx(player.volume_db, base):
		await get_tree().process_frame
	var recovery := Time.get_ticks_msec() - finish
	_check(recovery <= 600 and is_equal_approx(player.volume_db, base), "back in %d ms" % recovery)
	Sfx.play(&"friend")
	_check(Sfx._duck_until > Time.get_ticks_msec(), "friend lowers music")
	Sfx.play(&"win")
	var until := Sfx._duck_until
	Sfx.play(&"friend", 4.0)
	_check(Sfx._duck_until == until, "shorter sound keeps the deadline")
	Sfx.play(&"medal", 0.25)
	_check(Sfx._duck_until > until, "longer sound extends it")
	Sfx.set_process(false)
	Sfx._process(0.1)
	Sfx._target_theme = &"other"
	Sfx._update_music_transition(Sfx.FADE_OUT_SEC * 0.5)
	_check(is_equal_approx(player.volume_db, base + linear_to_db(0.4 * 0.5)), "theme fades under the duck")
	print("RESULT z_duck: ", "ok" if _fails == 0 else "FAIL")
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1
