extends Node
## Check builds only, added under the root by tour.gd: a line every few real seconds, from a thread
## of its own so that it also comes while one frame takes minutes. A frame number that stands still
## means the game hangs, one that rises means it is only slow. Also keeps the picture small.

const SCALE_3D := 0.3

var beats := 0

var _thread := Thread.new()
var _lock := Mutex.new()
var _info := "? phase=? state=? "
var _stage := "boot"
var _quit := false


func _ready() -> void:
	name = "TourBeat"
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After every change of the settings, which sets the scale of the low quality again.
	Game.settings_changed.connect(_shrink)
	Game.apply_settings()
	_thread.start(_run.bind(float(ProjectSettings.get_setting("pofuduk/tour_beat_s", 10.0))))


func note(info: String, stage := "") -> void:
	_lock.lock()
	_info = info
	if not stage.is_empty():
		_stage = stage
	_lock.unlock()


func _shrink() -> void:
	get_tree().root.scaling_3d_scale = SCALE_3D


func _run(every: float) -> void:
	var next := Time.get_ticks_msec()
	while not _quit:
		if Time.get_ticks_msec() >= next:
			next += int(every * 1000.0)
			_lock.lock()
			var line := "tour: beat %s frames=%d loading=%s" % [_info, Engine.get_process_frames(), _stage]
			beats += 1
			_lock.unlock()
			print(line)
		OS.delay_msec(100)


func _exit_tree() -> void:
	_quit = true
	_thread.wait_to_finish()
