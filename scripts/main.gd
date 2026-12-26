extends Node3D
## Puts the level, the player, the camera and the HUD together.

const PlayerScript := preload("res://scripts/player.gd")
const CameraRigScript := preload("res://scripts/camera_rig.gd")
const HudScript := preload("res://scripts/hud.gd")
const Parts := preload("res://scripts/level_parts.gd")
const TitleScene := preload("res://scripts/title_scene.gd")
const I18n := preload("res://scripts/i18n.gd")


func _ready() -> void:
	Game.reset_run()

	var level_script: Script = load(Game.HUB.script if Game.in_hub else Game.level_entry().script)
	if level_script == null:
		level_script = load(Game.LEVELS[0].script)
	var level: Node3D = level_script.new()
	level.name = "Level"
	add_child(level)
	preload("res://scripts/look.gd").apply(level)
	I18n.fit_signs(level)

	var player: CharacterBody3D = PlayerScript.new()
	player.name = "Player"
	# Placed before it enters the tree: entering at the origin would touch whatever is there.
	player.transform = Game.checkpoint
	add_child(player)
	player.reset_physics_interpolation()

	var rig: Node3D = CameraRigScript.new()
	rig.name = "CameraRig"
	rig.target = player
	add_child(rig)

	var hud: CanvasLayer = HudScript.new()
	hud.name = "Hud"
	if not Game.skip_title and not Game.in_hub:
		var picture: Node3D = TitleScene.new()
		picture.name = "TitleScene"
		picture.setup(level, rig.camera)
		add_child(picture)
		hud.diorama = picture
	if Game.in_hub:
		_hold_bubble(level)
	add_child(hud)
	if not Game.in_hub:
		_add_extras(level, hud)
	var dances: CanvasLayer = preload("res://scripts/dance_hud.gd").new()
	dances.setup(hud)
	add_child(dances)

	# The first particle burst would otherwise compile its shader in the middle of play.
	# One speck inside the player's body makes that happen while the title is showing.
	Parts.puff(level, Game.checkpoint.origin + Vector3(0.0, 0.45, 0.0), Color.WHITE, 1, 0.0)

	Sfx.set_muted(Game.save.muted)
	Game.apply_settings()
	add_child(preload("res://scripts/perf.gd").new())  # auto quality drop and shader warm-up
	if Game.skip_title or Game.in_hub:
		Game.start_level()
		rig.play_intro(level)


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
