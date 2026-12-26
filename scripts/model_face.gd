extends Node3D
## Root of an animal made by player_model.gd: it blinks by itself and can show a mood.
## The lids are one mesh lying over both eyes, a child of Head called "Lids"; hidden most of the time.

const BLINK_TIME := 0.11
const PAUSE_MIN := 1.8
const PAUSE_MAX := 4.6

## &"blink", &"happy" and &"hurt" -> Mesh.
var looks := {}
var lids: MeshInstance3D
var mood := &""

var _wait := 1.0
var _left := 0.0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	# Its own generator, so that the game's random numbers are not disturbed.
	_wait = _random.randf_range(0.6, PAUSE_MAX)


## &"happy" (laughing arches), &"hurt" (> <), &"sleepy" (eyes closed) or &"" (open eyes, blinking).
## With `seconds` the face goes back to normal by itself; 0 keeps it until the next call.
func set_mood(new_mood: StringName, seconds := 0.0) -> void:
	if new_mood == &"sleepy":
		new_mood = &"blink"
	mood = new_mood if looks.has(new_mood) else &""
	_left = seconds
	_wait = _random.randf_range(PAUSE_MIN, PAUSE_MAX)
	_show(mood)


func _process(delta: float) -> void:
	if mood != &"":
		if _left > 0.0:
			_left -= delta
			if _left <= 0.0:
				set_mood(&"")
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
	if lids:
		lids.visible = looks.has(look)
		if lids.visible:
			lids.mesh = looks[look]
