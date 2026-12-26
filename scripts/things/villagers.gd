extends Node3D
## Freed friends that live in the village: idle hops, looks around and a jump of joy when the player
## comes close. They have no collision and cast no shadow. Each animal is one mesh (one draw call)
## and only a few soft blobs beyond FAR, like the friends in the cages.

const PlayerModel := preload("res://scripts/player_model.gd")
const FAR := 20.0
const FAR_MARGIN := 1.5
const MOST := 8
const GREET := 4.0

## Places on the ground, the first ones are used first. Set before entering the tree.
var places: Array[Vector3] = []
var count := 0

var _time := 0.0
var _animals: Array[Node3D] = []


## Friends rescued over all levels (the best run of each).
static func rescued() -> int:
	var total := 0
	for entry in Game.LEVELS:
		total += int(Game.level_record(entry.id).best_friends)
	return total


## One animal for every two friends, at least one after the first rescue.
static func wanted(friends: int) -> int:
	return mini(ceili(friends / 2.0), MOST)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	count = mini(wanted(rescued()), places.size())
	for i in count:
		var animal := Node3D.new()
		animal.name = "Friend%d" % i
		animal.position = places[i]
		animal.rotation.y = i * 2.1
		for k in 2:
			var look := MeshInstance3D.new()
			look.name = "Near" if k == 0 else "Far"
			look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if k == 0:
				look.visibility_range_end = FAR
				look.visibility_range_end_margin = FAR_MARGIN
			else:
				look.visibility_range_begin = FAR
				look.visibility_range_begin_margin = FAR_MARGIN
			animal.add_child(look)
		add_child(animal)
		_animals.append(animal)
	_dress()
	Game.character_changed.connect(func(_id: String) -> void: _dress())


## Every animal except the one the player is looking at.
func _dress() -> void:
	var others: Array[String] = []
	for entry in Game.CHARACTERS:
		if entry.id != Game.shown_character_id():
			others.append(entry.id)
	for i in _animals.size():
		var meshes := PlayerModel.friend(others[i % others.size()])
		for k in 2:
			(_animals[i].get_child(k) as MeshInstance3D).mesh = meshes[k]


func _process(delta: float) -> void:
	_time += delta
	var player := Game.player
	for i in _animals.size():
		var animal := _animals[i]
		var near := false
		if is_instance_valid(player):
			var way := player.global_position - animal.global_position
			near = way.length() < GREET
			if near and Vector2(way.x, way.z).length() > 0.3:
				animal.rotation.y = lerp_angle(animal.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-6.0 * delta))
		if not near:
			animal.rotation.y += delta * 0.7 * sin(_time * 0.5 + i * 2.3)
		# Two hops, then a rest; without a rest while greeting.
		var beat := fposmod(_time * (1.9 if near else 1.3) + i * 0.77, 2.0 if near else 5.0)
		var hop := sin(fposmod(beat, 1.0) * PI) if beat < 2.0 else 0.0
		var breath := 0.02 * sin(_time * 3.0 + i)
		animal.position.y = places[i].y + hop * (0.42 if near else 0.24)
		animal.scale = Vector3(1.0 - breath, 1.0 + breath + hop * 0.06, 1.0 - breath) * 0.92
