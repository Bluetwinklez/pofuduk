extends Node3D
## Root of an animal made by player_model.gd: it blinks by itself and can show a mood. Under the
## player it also gets bored and dozes off when nobody plays, see things/idle_pose.gd.
## The lids are one mesh lying over both eyes, a child of Head called "Lids"; hidden most of the time.

const IdlePose := preload("res://scripts/things/idle_pose.gd")
const DancePose := preload("res://scripts/things/dance_pose.gd")
const Motion := preload("res://scripts/motion.gd")
const BLINK_TIME := 0.11
const PAUSE_MIN := 1.8
const PAUSE_MAX := 4.6

## Meshes are shared by animals of the same kind and baked on first use.
var looks := {}
var look_names: Array[StringName]
var make_look: Callable
var lids: MeshInstance3D
var mood := &""
## Only under the player, else null.
var idle: IdlePose
var moves: DancePose  ## the dances, only under the player too

var _wait := 1.0
var _left := 0.0
var _effort := false
var _camera_wink := false
var _random := RandomNumberGenerator.new()
var _moving_wear: Array[MeshInstance3D] = []
var _preview_blades: Node3D
var _blade_rest := Transform3D.IDENTITY
var _wear_phase := 0.0


func _ready() -> void:
	# Its own generator, so that the game's random numbers are not disturbed.
	_wait = _random.randf_range(0.6, PAUSE_MAX)
	var above := get_parent()
	while above and not above is CharacterBody3D:
		above = above.get_parent()
	if above and above.has_method(&"is_invulnerable"):
		idle = IdlePose.new(self, above)
		moves = DancePose.new(self, above)
		tree_exiting.connect(moves.stop)
		process_physics_priority = 1  # after the player has posed the parts
		Game.look_input.connect(func(_turn: Vector2) -> void: idle.wake())
		Game.state_changed.connect(func(_state: int) -> void: _stand())
		Game.respawn_requested.connect(func(_place: Transform3D) -> void: _stand())
	set_physics_process(idle != null)
	set_process_input(idle != null)
	for path: String in ["Head/Hat", "Body/Acc"]:
		var piece := get_node_or_null(path) as MeshInstance3D
		if piece and piece.has_meta(&"wear_rate"):
			_moving_wear.append(piece)
	if idle == null:
		_preview_blades = get_node_or_null("Head/Blades") as Node3D
		if _preview_blades:
			_blade_rest = _preview_blades.transform


func _physics_process(delta: float) -> void:
	if moves.dance_tick(delta):
		idle.wake()
		return
	idle.tick(delta)


## A cut: no pose is left over.
func _stand() -> void:
	idle.wake(true)
	moves.stop()


## Starts a dance of things/dance_list.gd, see dance_pose.gd.
func perform(id: String) -> bool:
	idle.wake(true)
	return moves.start(id)


## A finger or a button anywhere, also one that no action uses.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag or (event.is_pressed() and not event is InputEventMouseMotion):
		idle.wake()


## A named look, or &"" to return to the current idle or effort face.
## With `seconds` the face goes back to normal by itself; 0 keeps it until the next call.
func set_mood(new_mood: StringName, seconds := 0.0) -> void:
	mood = new_mood if new_mood in look_names else &""
	_left = seconds
	_wait = _random.randf_range(PAUSE_MIN, PAUSE_MAX)
	_show_current()


## Bakes every look now: a few milliseconds each, which would stutter in the middle of play.
func bake_looks() -> void:
	for look in look_names:
		if not looks.has(look):
			looks[look] = make_look.call(look)


func set_effort(active: bool) -> void:
	if _effort == active:
		return
	_effort = active
	_show_current()


func set_camera_wink(active: bool) -> void:
	_camera_wink = active
	_show_current()


func _show_current() -> void:
	if _camera_wink:
		_show(&"wink")
	else:
		_show(&"effort" if _effort and mood != &"hurt" and mood != &"dizzy" else mood)


func _process(delta: float) -> void:
	if is_visible_in_tree() and (not _moving_wear.is_empty() or _preview_blades != null):
		var reduced: bool = Motion.reduced()
		var pace: float = 0.5 if reduced else 1.0
		_wear_phase += delta * pace
		for piece: MeshInstance3D in _moving_wear:
			var phase: float = _wear_phase * float(piece.get_meta(&"wear_rate"))
			var weight: float = 0.0 if reduced and piece.get_meta(&"wear_still_when_reduced", false) \
				else (0.5 + 0.5 * sin(phase)) * pace
			piece.set_blend_shape_value(0, weight)
		if _preview_blades:
			_preview_blades.basis = _blade_rest.basis * Basis(Vector3.UP, _wear_phase * 2.5)
	if mood != &"":
		if _left > 0.0:
			_left -= delta
			if _left <= 0.0:
				set_mood(&"")
		return
	if _effort or _camera_wink:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if lids and lids.visible:
		_show(&"")
		# Now and then a quick second blink.
		_wait = 0.12 if _random.randf() < 0.2 else _random.randf_range(PAUSE_MIN, PAUSE_MAX)
	else:
		_show(&"blink")
		_wait = BLINK_TIME


func _show(look: StringName) -> void:
	if not lids:
		return
	lids.visible = look in look_names
	if lids.visible:
		if not looks.has(look):
			looks[look] = make_look.call(look)
		lids.mesh = looks[look]
