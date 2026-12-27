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
const STEP_BUDGET_MS := 8
## Frames the title gets before the first step: the menu icons are drawn over the first two.
const QUIET_FRAMES := 3

## Tests only: build in steps without a screen too.
static var force_staged := false

var _level: Node3D
var _player: CharacterBody3D
var _rig: Node3D
var _picture: TitleScene
var _hud: HudScript
var _perf: Node
## What is still to do, in order, and how many of these must be done before anything is played.
var _steps: Array[Callable] = []
var _needed := 0
var _quiet := QUIET_FRAMES
## True while the title goes on screen before the world.
var _staged := false


func _ready() -> void:
	var title := not Game.skip_title and not Game.in_hub
	Game.boot_main_start(title)
	Game.reset_run()
	Game.title_village = null
	var village := title or Game.in_hub
	var headless := DisplayServer.get_name() == "headless"
	_staged = title and (force_staged or not headless)
	set_process(false)
	set_process_input(_staged)
	Game.world_wanted.connect(finish_world)
	if title:
		Game.preparing_saved_level.connect(_prepare_saved_level)
	if not _staged:
		_build_world(village)

	_hud = HudScript.new()
	_hud.name = "Hud"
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
	Game.boot_main_end(title)


## Level, player and camera, always first among the children.
func _build_world(village: bool) -> void:
	_level = _build_level(village)
	move_child(_level, 0)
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
	add_child(_perf)


## The village behind a title that is already on screen.
func _stage_world() -> void:
	_build_world(true)
	_picture.setup(_level, _rig.get(&"camera"))
	# Hides the village and takes the screen back from the new camera.
	_picture.set_shown(_picture.visible)
	_hud.world_ready()
	_puff()
	Game.apply_settings()


func _queue_world() -> void:
	_queue_loads(VILLAGE_SCRIPTS)
	_steps.append(_stage_world)
	_queue_loads(DANCE_SCRIPTS)
	_steps.append(_add_dances)
	_queue_loads(PERF_SCRIPTS)
	_steps.append(_add_perf.bind(true))
	_needed = _steps.size()
	_queue_loads(LEVEL_SCRIPTS)


func _queue_loads(names: Array[String]) -> void:
	for script in names:
		_steps.append(_keep.bind("res://scripts/%s.gd" % script))


## Held by Game, so that a reload of this scene does not compile it again.
func _keep(path: String) -> void:
	var script: Resource = load(path)
	if not Game.kept_scripts.has(script):
		Game.kept_scripts.append(script)


func _process(_delta: float) -> void:
	if _quiet > 0:
		_quiet -= 1
		return
	var began := Time.get_ticks_msec()
	while not _steps.is_empty() and Time.get_ticks_msec() - began < STEP_BUDGET_MS:
		_step()
	if _steps.is_empty():
		set_process(false)


func _step() -> void:
	_needed -= 1
	(_steps.pop_front() as Callable).call()


## Does at once whatever the world still lacks: a touch, a key or Play came before it was ready.
func finish_world() -> void:
	while _needed > 0:
		_step()


## Before the HUD sees the press: its menus and buttons expect the whole world.
func _input(event: InputEvent) -> void:
	if _needed > 0 and event.is_pressed() and (event is InputEventScreenTouch or event is InputEventMouseButton
			or event is InputEventKey or event is InputEventJoypadButton):
		finish_world()


func _build_level(village: bool) -> Node3D:
	var level_script: Script = load(Game.HUB.script if village else Game.level_entry().script)
	if level_script == null:
		level_script = load(Game.LEVELS[0].script)
	var level: Node3D = level_script.new()
	level.name = "Level"
	add_child(level)
	Look.apply(level, "hub" if village else "")
	I18n.fit_signs(level)
	return level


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
