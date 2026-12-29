extends Node

const SAVE := "user://pofuduk_save_tour.json"
enum Phase { TITLE, WAITING, WALKING, POINT, VIEW }

static var said: Array[String] = []
static var _next := 0
static var _started := false
static var _end := -1
static var _count := 0

const Beat := preload("res://scripts/tour_beat.gd")

static var _beat: Beat

var _title_at := Time.get_ticks_msec()
## A slow simulator draws less than a frame a second and the game clock falls behind: a wait ends
## after its real or its game seconds, but never before a number of frames.
var _since := Time.get_ticks_msec()
var _frames := 0

var _phase := Phase.TITLE
var _elapsed := 0.0
var _id := ""
var _path: Array
var _step := 0
var _samples := 0


static func wanted() -> bool:
	return bool(ProjectSettings.get_setting("pofuduk/tour", false))


static func _say(line: String) -> void:
	said.append(line)
	print(line)


static func _place() -> String:
	return "hub" if Game.in_hub else Game.level_id()


## A step of a change of level, also named by the heartbeat until the next one.
static func stage(step: String) -> void:
	if not _started:
		return
	_say("tour: stage %s %s" % [_place(), step])
	if is_instance_valid(_beat):
		_beat.note("%s phase=load state=%d" % [_place(), Game.state], step)


func _after(seconds: float, frames: int) -> bool:
	return _frames >= frames and (_elapsed >= seconds or Time.get_ticks_msec() - _since >= seconds * 1000.0)


func _enter(phase: Phase) -> void:
	_phase = phase
	_elapsed = 0.0
	_since = Time.get_ticks_msec()
	_frames = 0


## Lowest quality of the game itself, in the tour's own save.
func _low_graphics() -> void:
	Game.save.quality = 0
	Game.save.shadows = false
	Game.save.auto_quality = false
	_beat = Beat.new()
	get_tree().root.add_child.call_deferred(_beat)


func _init() -> void:
	name = "Tour"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	# The check build loads this script before Game reads the save and Ads writes it.
	if not wanted():
		set_process(false)
		return
	Game.SAVE_PATH = SAVE
	if get_parent() == get_tree().root:
		set_process(false)
		return
	if not _started:
		_started = true
		if _end < 0:
			_end = Game.LEVELS.size()
		_say("tour: start")
		_low_graphics()
		return
	_id = _place()
	stage("main ready")
	_enter(Phase.WAITING)


func _process(delta: float) -> void:
	_elapsed += delta
	_frames += 1
	if is_instance_valid(_beat):
		_beat.note("%s phase=%s state=%d" % [_place(), Phase.keys()[_phase], Game.state])
	match _phase:
		Phase.TITLE:
			# Wall clock: the workflow that takes the title picture counts real seconds.
			var hold := float(ProjectSettings.get_setting("pofuduk/tour_title_s", 3.0))
			if _after(3.0, 3) and Time.get_ticks_msec() - _title_at >= hold * 1000.0:
				_say("tour: go")
				_open_next()
		Phase.WAITING:
			if Game.state == Game.State.PLAYING:
				stage("playing")
				if Game.in_hub:
					_view()
				else:
					_enter(Phase.WALKING)
					Input.action_press("move_forward")
					Input.action_press("jump")
			elif _after(120.0, 30):
				_say("tour: %s STUCK" % _id)
				_advance()
		Phase.WALKING:
			if _after(0.2, 2) and Input.is_action_pressed("jump"):
				Input.action_release("jump")
			if _after(2.0, 6):
				Input.action_release("move_forward")
				var level: Script = get_node("../Level").get_script()
				# Not the last point: it is the goal, whose win card would cover the level.
				_path = level.main_path().slice(0, -1).filter(_stands)
				_samples = mini(6, _path.size())
				_visit_point()
		Phase.POINT:
			if _after(1.5, 3):
				var player := get_node("../Player") as CharacterBody3D
				_say("tour: %s %d/%d y=%.2f fps=%d" % [
					_id, _step, _samples, player.global_position.y, Engine.get_frames_per_second()])
				_visit_point()
		Phase.VIEW:
			if _after(float(ProjectSettings.get_setting("pofuduk/tour_view_s", 15.0)), 3):
				_say("tour: %s ok" % _id)
				_count += 1
				_advance()


## Ground that stays where it is under a path point: no mover, lift or gap.
func _stands(entry: Array) -> bool:
	var point: Vector3 = entry[0]
	var player := get_node("../Player") as CharacterBody3D
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.5, point + Vector3.DOWN * 0.5, Game.WORLD)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D


## A level that ends by itself must not leave the keys held.
func _exit_tree() -> void:
	if _phase == Phase.WALKING:
		Input.action_release("move_forward")
		Input.action_release("jump")


func _visit_point() -> void:
	if _step == _samples:
		_view()
		return
	var index := roundi(float(_step) * (_path.size() - 1) / maxi(1, _samples - 1))
	var point: Vector3 = _path[index][0]
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.1))
	_step += 1
	_enter(Phase.POINT)


func _view() -> void:
	_say("tour: %s view" % _id)
	_enter(Phase.VIEW)


func _advance() -> void:
	if Game.in_hub:
		set_process(false)
		_say("tour: done %d" % _count)
		return
	_next += 1
	_open_next()


func _open_next() -> void:
	set_process(false)
	var id: String = "hub" if _next == _end else Game.LEVELS[_next].id
	_say("tour: stage %s set_level" % id)
	_beat.note("%s phase=load state=%d" % [id, Game.state], "set_level")
	if _next == _end:
		Game.enter_hub()
	else:
		Game.set_level(Game.LEVELS[_next].id, true)
