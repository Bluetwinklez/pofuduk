extends Node3D
## Puts the level, the player, the camera and the HUD together.

const PlayerScript := preload("res://scripts/player.gd")
const CameraRigScript := preload("res://scripts/camera_rig.gd")
const HudScript := preload("res://scripts/hud.gd")
const Parts := preload("res://scripts/level_parts.gd")
const TitleScene := preload("res://scripts/title_scene.gd")
const I18n := preload("res://scripts/i18n.gd")
const Look := preload("res://scripts/look.gd")
const PerfScript := preload("res://scripts/perf.gd")

var _level: Node3D
var _player: CharacterBody3D
var _hud: HudScript
var _perf: PerfScript


func _ready() -> void:
	var title := not Game.skip_title and not Game.in_hub
	Game.boot_main_start(title)
	Game.reset_run()
	Game.title_village = null
	var village := title or Game.in_hub
	_level = _build_level(village)
	if title:
		Game.title_village = _level
		Game.preparing_saved_level.connect(_prepare_saved_level)

	_player = PlayerScript.new()
	_player.name = "Player"
	# Placed before it enters the tree: entering at the origin would touch whatever is there.
	_player.transform = Game.checkpoint
	add_child(_player)
	_player.reset_physics_interpolation()

	var rig: CameraRigScript = CameraRigScript.new()
	rig.name = "CameraRig"
	rig.target = _player
	add_child(rig)

	_hud = HudScript.new()
	_hud.name = "Hud"
	if title:
		var picture: TitleScene = TitleScene.new()
		picture.name = "TitleScene"
		picture.setup(_level, rig.camera)
		add_child(picture)
		_hud.diorama = picture
	if village:
		_hold_bubble(_level)
	add_child(_hud)
	if not village:
		_add_extras(_level, _hud)
	var dances: CanvasLayer = preload("res://scripts/dance_hud.gd").new()
	dances.setup(_hud)
	add_child(dances)

	# The first particle burst would otherwise compile its shader in the middle of play.
	# One speck inside the player's body makes that happen while the title is showing.
	Parts.puff(_level, Game.checkpoint.origin + Vector3(0.0, 0.45, 0.0), Color.WHITE, 1, 0.0)

	Sfx.set_muted(Game.save.muted)
	# Coming from the pause menu, the music is still held; nothing else tells it about the title.
	if title:
		Sfx.music_player.stream_paused = false
	Game.apply_settings()
	_perf = PerfScript.new()
	_perf.draw_title_first = title
	add_child(_perf)
	if not title:
		Game.start_level()
		rig.play_intro(_level)
	Game.boot_main_end(title)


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
	for script: Script in [preload("res://scripts/challenge_hud.gd"), preload("res://scripts/compass.gd")]:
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
