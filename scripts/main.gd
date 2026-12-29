extends Node3D
## Puts the level, the player, the camera and the HUD together. The first title of a run shows its
## picture and card at once and builds the village behind them afterwards, a step a frame.

# Only what the title needs is preloaded: every preload here delays the first frame. The rest is
# load()ed where it is used.
const HudScript := preload("res://scripts/hud.gd")
const Parts := preload("res://scripts/level_parts.gd")
const TitleScene := preload("res://scripts/title_scene.gd")
const I18n := preload("res://scripts/i18n.gd")
const Look := preload("res://scripts/look.gd")
const Tour := preload("res://scripts/tour.gd")

## What the village, its dances and the performance helper are compiled from, what another file
## needs first. Loading them one by one keeps each frame of the title short (no threads on the web).
## A name that is missing here only makes one of the steps longer.
const VILLAGE_SCRIPTS: Array[String] = [
	"fx", "haptics", "limb_motion", "landing_ring", "player", "camera_rig",
	"levels/parts_hub", "things/level_portal", "things/hub_spot", "things/hub_talk", "things/hub_bubble",
	"things/villagers", "things/village_coins", "things/hub_decor", "things/hub_goals",
	"things/hub_fireworks", "levels/level_hub",
]
const DANCE_SCRIPTS: Array[String] = ["dance_hud"]
const PERF_SCRIPTS: Array[String] = ["things/coin", "things/coin_field", "perf"]
## Only the levels need these. Loaded on the title so that entering one does not wait for them.
const LEVEL_SCRIPTS: Array[String] = [
	"levels/parts_meadow", "levels/parts_sky", "levels/parts_forest", "things/challenge_looks",
	"things/cloud_pad", "things/bounce_cap", "things/challenges", "pointer", "challenge_hud", "things/treasure", "things/cage", "things/gate", "things/coin_loot",
	"things/blob_shadows", "things/boss_ring", "things/boss_pod", "things/boss_marks", "things/boss",
	"compass",
]
## Compiled before a level can be entered from the title without the village (brave mode).
const PLAY_SCRIPTS: Array[String] = ["fx", "haptics", "limb_motion", "landing_ring", "player", "camera_rig"]
## Single steps of about a frame or more: each starts a frame of its own.
const HEAVY_SCRIPTS: Array[String] = ["player", "levels/level_hub", "things/boss", "perf"]
## Time the steps get in a frame. Small while the title is being touched, more while it is left
## alone, most while somebody is waiting for the world. In a browser the first step of a frame is
## not counted: it may wait for the frame before to be drawn, and then only one step a frame would
## be done.
const TOUCHED_BUDGET_MS := 8
const IDLE_BUDGET_MS := 24
const WAIT_BUDGET_MS := 100
const WARM_MOST_FRAMES := 60
## For this long after an input the title counts as being touched.
const TOUCHED_MS := 1500
## Frames the title gets before the first step, so that it is on screen before the work starts.
const QUIET_FRAMES := 3

## Tests only: build in steps without a screen too.
static var force_staged := false

var _level: Node3D
var _player: CharacterBody3D
var _rig: Node3D
var _picture: TitleScene
var _hud: HudScript
var _perf: Node
var _room_world: Node
## What is still to do, in order, and how many of these must be done before anything is played.
var _steps: Array[Callable] = []
var _needed := 0
var _quiet := QUIET_FRAMES
## Who waits for steps (a button of the title), how many are left for it and how many it were.
var _waiting := Callable()
var _left := 0
var _total := 0
var _wait_for_warmth := false
var _progress := 0.0
var _touched_ms := -TOUCHED_MS
## The script a thread is compiling while somebody plays, "" = none.
var _threaded := ""
## False while the performance helper still draws its warm-up: the village is not entered meanwhile,
## or the shaders of both would be compiled in the same frame.
var _warmed := true
var _warm_frames := 0
## True while the title goes on screen before the world.
var _staged := false


func _ready() -> void:
	if Tour.wanted(): Tour.stage("main start")
	var title := not Game.skip_title and not Game.in_hub
	Game.boot_main_start(title)
	Game.reset_run()
	Game.title_village = null
	var village := title or Game.in_hub
	var headless := DisplayServer.get_name() == "headless"
	# In a browser every step waits for the title to be drawn once more: measured, the village was
	# there five seconds later than when it is built in one go. There the title waits for it instead.
	_staged = title and (force_staged or not (headless or OS.has_feature("web")))
	set_process(false)
	set_process_input(_staged)
	Game.world_wanted.connect(finish_world)
	if title:
		Game.preparing_saved_level.connect(_prepare_saved_level)
	if not _staged:
		_build_world(village)
	if Tour.wanted(): Tour.stage("level built")

	_hud = HudScript.new()
	_hud.name = "Hud"
	if _staged:
		_hud.loader = self
	if title:
		_picture = TitleScene.new()
		_picture.name = "TitleScene"
		_picture.setup(_level, _rig.get(&"camera") if _rig else null)
		add_child(_picture)
		_hud.diorama = _picture
	add_child(_hud)
	if not village:
		_add_extras(_level, _hud)
	if not _staged:
		if title:
			for script: String in ["challenge_hud", "compass"]:
				_keep("res://scripts/%s.gd" % script)
		_add_dances()
		_puff()

	Sfx.set_muted(Game.save.muted)
	# Coming from the pause menu, the music is still held; nothing else tells it about the title.
	if title:
		Sfx.music_player.stream_paused = false
	Game.apply_settings()
	if _staged:
		_queue_world()
		var drawn := set_process.bind(true)
		if headless:
			get_tree().process_frame.connect(drawn, CONNECT_ONE_SHOT)
		else:
			RenderingServer.frame_post_draw.connect(drawn, CONNECT_ONE_SHOT)
	else:
		_add_perf(title)
	if not title:
		Game.start_level()
		_rig.call(&"play_intro", _level)
	_attach_room_world(Game.HUB.id if village else Game.level_id())
	Game.boot_main_end(title)
	if Tour.wanted(): add_child(Tour.new())


## Level, player and camera, always first among the children.
func _build_world(village: bool) -> void:
	_level = _build_level(village)
	move_child(_level, 0)
	_build_play(village)


func _build_play(village: bool) -> void:
	if not Game.skip_title and not Game.in_hub:
		Game.title_village = _level

	_player = load("res://scripts/player.gd").new()
	_player.name = "Player"
	# Placed before it enters the tree: entering at the origin would touch whatever is there.
	_player.transform = Game.checkpoint
	add_child(_player)
	move_child(_player, 1)
	_player.reset_physics_interpolation()

	_rig = load("res://scripts/camera_rig.gd").new()
	_rig.name = "CameraRig"
	_rig.set(&"target", _player)
	add_child(_rig)
	move_child(_rig, 2)
	if village:
		_hold_bubble(_level)


func _add_dances() -> void:
	var dances: CanvasLayer = load("res://scripts/dance_hud.gd").new()
	dances.call(&"setup", _hud)
	add_child(dances)


## The first particle burst would otherwise compile its shader in the middle of play.
## One speck inside the player's body makes that happen while the title is showing.
func _puff() -> void:
	Parts.puff(_level, Game.checkpoint.origin + Vector3(0.0, 0.45, 0.0), Color.WHITE, 1, 0.0)


func _add_perf(title: bool) -> void:
	_perf = load("res://scripts/perf.gd").new()
	_perf.set(&"draw_title_first", title and not _staged)
	if _staged:
		_warmed = false
		_perf.connect(&"warmed", func() -> void: _warmed = true)
	add_child(_perf)


## The village behind a title that is already on screen. It is made hidden and at rest; its own
## steps come next, and only when all of them are done is it finished.
func _begin_village() -> void:
	_level = _new_level(true)
	_level.set(&"staged", true)
	_level.visible = false
	_level.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_level)
	move_child(_level, 0)
	var parts: Array[Callable] = []
	parts.assign(_level.get(&"pending"))
	parts.append(_finish_village)
	_insert_needed(parts)


func _finish_village() -> void:
	_level.process_mode = Node.PROCESS_MODE_INHERIT
	_dress_level(_level, true)


## Player and camera, then everything that waited for them.
func _stage_world() -> void:
	_build_play(true)
	_picture.setup(_level, _rig.get(&"camera"))
	# Hides the village and takes the screen back from the new camera.
	_picture.set_shown(_picture.visible)
	_hud.world_ready()
	_attach_room_world(Game.HUB.id)
	_puff()
	Game.apply_settings()


func _queue_world() -> void:
	_queue_loads(VILLAGE_SCRIPTS)
	_steps.append(_begin_village)
	_steps.append(_stage_world)
	_queue_loads(DANCE_SCRIPTS)
	_steps.append(_add_dances)
	_queue_loads(PERF_SCRIPTS)
	_steps.append(_add_perf.bind(true))
	_needed = _steps.size()
	_queue_loads(LEVEL_SCRIPTS)


func _queue_loads(names: Array[String]) -> void:
	for script in names:
		_steps.append(_load_step(script))


func _load_step(script: String) -> Callable:
	return _keep.bind("res://scripts/%s.gd" % script)


## Puts steps first, as part of what is needed.
func _insert_needed(steps: Array[Callable]) -> void:
	for i in range(steps.size() - 1, -1, -1):
		_steps.push_front(steps[i])
	_needed += steps.size()
	if _waiting.is_valid():
		_left += steps.size()
		_total += steps.size()


## Held by Game, so that a reload of this scene does not compile it again.
func _keep(path: String) -> void:
	var script: Resource = load(path)
	if not Game.kept_scripts.has(script):
		Game.kept_scripts.append(script)


func _process(_delta: float) -> void:
	if _quiet > 0:
		_quiet -= 1
		return
	if _load_aside():
		return
	var now := Time.get_ticks_msec()
	var budget := TOUCHED_BUDGET_MS if now - _touched_ms < TOUCHED_MS else IDLE_BUDGET_MS
	if _waiting.is_valid():
		budget = WAIT_BUDGET_MS
	var began := now
	var first := true
	# Once what is waited for is done, nothing else is run until it has been called.
	while not _steps.is_empty() and not (_waiting.is_valid() and _left <= 0) and (first or Time.get_ticks_msec() - began < budget):
		if not first and _heavy(_steps[0]):
			break
		var heavy := _heavy(_steps[0])
		_step()
		if heavy:
			break
		if first and OS.has_feature("web"):
			began = Time.get_ticks_msec()
		first = false
	if _waiting.is_valid() and _steps.is_empty() and not _warmed:
		# Never stuck behind it, should it not come.
		_warm_frames += 1
		_warmed = _warm_frames > WARM_MOST_FRAMES
	if _waiting.is_valid() and _left <= 0 and (_warmed or not _wait_for_warmth):
		var then := _waiting
		_waiting = Callable()
		# After this frame is drawn with the full bar.
		then.call_deferred()
	if _steps.is_empty() and not _waiting.is_valid():
		set_process(false)


## During play what is left is compiled by a thread, where there is one, so that no frame stands
## still for it. The web build has none and goes on a script a frame. True while busy with this.
func _load_aside() -> bool:
	if _threaded == "":
		if not (Game.is_playing() and _needed == 0 and OS.has_feature("threads") and not _waiting.is_valid()
				and not _steps.is_empty() and _steps[0].get_method() == &"_keep"):
			return false
		var path: String = _steps[0].get_bound_arguments()[0]
		if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_request(path) != OK:
			return false
		_threaded = path
	if ResourceLoader.load_threaded_get_status(_threaded) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return true
	# Loaded now: the step itself only has to keep it.
	_take_threaded()
	return false


func _take_threaded() -> void:
	if _threaded == "":
		return
	var script: Resource = ResourceLoader.load_threaded_get(_threaded)
	if script != null and not Game.kept_scripts.has(script):
		Game.kept_scripts.append(script)
	_threaded = ""


func _exit_tree() -> void:
	_take_threaded()


func _heavy(step: Callable) -> bool:
	return step.get_method() == &"_keep" and (step.get_bound_arguments()[0] as String).trim_prefix(
			"res://scripts/").trim_suffix(".gd") in HEAVY_SCRIPTS


func _step() -> void:
	# A step may need what the thread has in hand.
	_take_threaded()
	_needed = maxi(_needed - 1, 0)
	_left -= 1
	(_steps.pop_front() as Callable).call()


## Does at once whatever the world still lacks. Something starts play without waiting for it
## (Game.world_wanted), or opens a page that needs the player.
func finish_world() -> void:
	_waiting = Callable()
	while _needed > 0:
		_step()


## For a button that needs the world: false if it is there. Otherwise the remaining steps get the
## larger budget and `then` is called when they are done.
func wait_for_world(then: Callable) -> bool:
	if _needed == 0 and _warmed:
		return false
	_wait(then, _needed)
	_wait_for_warmth = true
	return true


## The same for a level entered without the village: only the scripts it is made of.
func wait_for_levels(then: Callable) -> bool:
	if _steps.is_empty():
		return false
	_waiting = Callable()
	var loads: Array[Callable] = []
	for script in PLAY_SCRIPTS + LEVEL_SCRIPTS + DANCE_SCRIPTS:
		var step := _load_step(script)
		var at := _steps.find(step)
		if at >= 0:
			_steps.remove_at(at)
			if at < _needed:
				_needed -= 1
			loads.append(step)
	if loads.is_empty():
		return false
	var before := _needed
	_insert_needed(loads)
	# While the world is not there, these count as part of it; afterwards they are only loads.
	if before == 0:
		_needed = 0
	_wait(then, loads.size())
	return true


func cancel_wait() -> void:
	_waiting = Callable()


## Done share of what is waited for, 0 to 1. It never goes back.
func wait_progress() -> float:
	if _total > 0:
		_progress = maxf(_progress, 1.0 - float(maxi(_left, 0)) / float(_total))
	return _progress


func _wait(then: Callable, steps: int) -> void:
	_wait_for_warmth = false
	_waiting = then
	_left = steps
	_total = steps
	_progress = 0.0
	# One frame shows the button's new text before the first large step.
	_quiet = 1
	set_process(true)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse \
			or event is InputEventKey or event is InputEventJoypadButton:
		_touched_ms = Time.get_ticks_msec()


func _build_level(village: bool) -> Node3D:
	var level := _new_level(village)
	add_child(level)
	_dress_level(level, village)
	return level


func _new_level(village: bool) -> Node3D:
	var level_script: Script = load(Game.HUB.script if village else Game.level_entry().script)
	if level_script == null:
		level_script = load(Game.LEVELS[0].script)
	var level: Node3D = level_script.new()
	level.name = "Level"
	return level


func _dress_level(level: Node3D, village: bool) -> void:
	Look.apply(level, "hub" if village else "")
	I18n.fit_signs(level)


## Explicit starts of the saved level can still use the current player, camera and HUD.
## The title Play button enters the prepared village instead.
func _prepare_saved_level() -> void:
	if not is_instance_valid(_level) or Game.title_village != _level:
		return
	Game.title_village = null
	_level.free()
	_level = _build_level(false)
	move_child(_level, 0)
	Game.respawn_requested.emit(Game.checkpoint)
	_add_extras(_level, _hud)
	Game.apply_settings()
	_perf.refresh_world_warm_up()
	_attach_room_world(Game.level_id())


func _attach_room_world(place: String) -> void:
	if Game.room_flow == null or not is_instance_valid(_player):
		return
	if is_instance_valid(_room_world):
		_room_world.free()
	Game.room_flow.world_ready(place)
	_room_world = load("res://scripts/net/room_world.gd").new()
	_room_world.level = _level
	_room_world.player = _player
	add_child(_room_world)


## The screen parts of the challenges and the compass. After the HUD, so they see a touch first.
func _add_extras(level: Node3D, hud: CanvasLayer) -> void:
	for script: Script in [load("res://scripts/challenge_hud.gd"), load("res://scripts/compass.gd")]:
		var extra: CanvasLayer = script.new()
		extra.setup(hud)
		add_child(extra)
		extra.follow(level.get_node("Challenges") if extra.name == &"ChallengeHud" else level)


## The speech bubble of the village gives way to a toast by moving down, onto the face of whoever
## speaks. The HUD shows its toasts above the bubbles there, so the bubble stays where it is.
func _hold_bubble(level: Node3D) -> void:
	var villagers: Node3D = level.get("villagers")
	if villagers == null:
		return
	for link: Dictionary in Game.toast.get_connections():
		if link.callable.get_object() == villagers.bubble:
			Game.toast.disconnect(link.callable)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and has_node("Level"):
		I18n.fit_signs(get_node("Level"))
