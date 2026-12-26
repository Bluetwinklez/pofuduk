extends StaticBody3D
## Body of one lantern of a lantern field (lantern_field.gd): any hit switches the whole field.
## One on a post stands in the way like a post; a floating one is flown through with a dive.

const POST_RADIUS := 0.34
const POST_HEIGHT := 2.1
const FLOAT_RADIUS := 0.85

## Set before adding to the tree.
var field: Node3D
var index := 0
var floating := false


func _ready() -> void:
	collision_layer = Game.HITTABLE if floating else Game.WORLD | Game.HITTABLE
	collision_mask = 0
	var node := CollisionShape3D.new()
	if floating:
		var ball := SphereShape3D.new()
		ball.radius = FLOAT_RADIUS
		node.shape = ball
	else:
		var post := CylinderShape3D.new()
		post.radius = POST_RADIUS
		post.height = POST_HEIGHT
		node.shape = post
		node.position.y = POST_HEIGHT * 0.5
	add_child(node)


func hit(_from: Node3D, _kind: StringName) -> void:
	field.switch(index)
