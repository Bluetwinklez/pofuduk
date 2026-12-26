extends CharacterBody3D
## Player stand-in with the API from CONTRACT.md. Moves only when told to.

var hits := 0
var bounces := 0
var launched := Vector3.ZERO
var rolling := false
var pounding := false
var falling := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = Game.PLAYER
	collision_mask = Game.WORLD
	var node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.1
	node.shape = shape
	node.position.y = 0.55
	add_child(node)
	Game.player = self


func _physics_process(delta: float) -> void:
	if falling:
		velocity.y -= 30.0 * delta
	move_and_slide()


func take_hit(_from: Vector3, _amount := 1) -> void:
	hits += 1


func bounce(strength := 11.0) -> void:
	bounces += 1
	velocity.y = strength


func launch(vel: Vector3) -> void:
	launched = vel


func is_invulnerable() -> bool:
	return false


func is_pounding() -> bool:
	return pounding


func is_rolling() -> bool:
	return rolling
