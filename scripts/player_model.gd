extends RefCounted
## The playable animals and their hats, loaded from models/ and cached.
##
## HOW TO REPLACE AN ANIMAL WITH YOUR OWN MODEL
## 1. Export it as models/animal_<id>.glb, then
##    let Godot import it. The current ones are written in art/animal_<id>.sculta and exported with
##    art/export_characters.sh, which also makes models/friend_<id>.glb (see friend()).
## 2. The file needs five separate meshes with exactly these names: Body, Head, Tail, FootL, FootR
##    (FootL is on the -X side). Optional: EarL, EarR, ArmL, ArmR. No skeleton: the player moves
##    the parts by itself.
## 3. Model it standing on y = 0, facing Godot -Z (in Blender: facing +Y), 0.9 to 1.35 m tall and
##    not much wider than 0.8 m. Keep it under about 2,500 triangles.
## 4. In PIVOTS below, set the points the parts turn around (neck, tail root, hips, ear roots,
##    shoulders), in metres in the finished animal. In HAT_SPOTS, set where a hat sits on the
##    head, in WEAR_SPOTS where the neck is, and in FACES where the eyes are (for blinking).
## Vertex colours, or else plain material colours, end up in one mesh per part (one draw call each);
## surfaces with a texture keep their own material. A hat is models/hat_<id>.glb: origin in the middle of
## its lower edge, front to -Z, opening about 0.5 m wide. A mesh called Blades in it turns about the
## middle of the hat (player.gd) and becomes a node "Blades" beside "Hat". A thing worn on the body is
## models/acc_<id>.glb: origin in the middle of a neck about 0.42 m wide (glasses: between the eyes).
## If a file is missing or a part has the wrong name, the simple built-in animal at the end of
## this script is used instead.

const Parts := preload("res://scripts/level_parts.gd")
const FIGURE_SHADER := preload("res://shaders/figure.gdshader")
const FaceScript := preload("res://scripts/model_face.gd")
const Silhouette := preload("res://scripts/silhouette.gd")
const RewardWear := preload("res://scripts/things/reward_wear.gd")
const WearFit := preload("res://scripts/wear_fit.gd")
const WearMotion := preload("res://scripts/wear_motion.gd")
const PARTS: Array[String] = ["Body", "Head", "Tail", "FootL", "FootR"]
const EXTRA_PARTS: Array[String] = ["EarL", "EarR", "ArmL", "ArmR"]

## Turning point of each part. Feet, ears and arms: the right one, the left one is mirrored.
const PIVOTS := {
	"chick": {"Body": Vector3(0, 0.34, 0), "Head": Vector3(0, 0.53, 0), "Tail": Vector3(0, 0.24, 0.18), "Foot": Vector3(0.14, 0.11, 0), "Arm": Vector3(0.225, 0.485, 0)},
	"cat": {"Body": Vector3(0, 0.35, 0), "Head": Vector3(0, 0.54, 0), "Tail": Vector3(0, 0.22, 0.16), "Foot": Vector3(0.12, 0.11, 0), "Ear": Vector3(0.285, 1.07, 0.03), "Arm": Vector3(0.19, 0.475, 0)},
	"rabbit": {"Body": Vector3(0, 0.32, 0), "Head": Vector3(0, 0.48, 0), "Tail": Vector3(0, 0.27, 0.22), "Foot": Vector3(0.125, 0.11, 0), "Ear": Vector3(0.155, 0.94, 0.02), "Arm": Vector3(0.185, 0.445, 0)},
	"frog": {"Body": Vector3(0, 0.38, 0), "Head": Vector3(0, 0.52, 0), "Tail": Vector3(0, 0.25, 0.24), "Foot": Vector3(0.165, 0.11, 0), "Arm": Vector3(0.25, 0.51, 0)},
	"fox": {"Body": Vector3(0, 0.35, 0), "Head": Vector3(0, 0.54, 0), "Tail": Vector3(0, 0.24, 0.15), "Foot": Vector3(0.12, 0.11, 0), "Ear": Vector3(0.265, 1.03, 0.04), "Arm": Vector3(0.18, 0.475, 0)},
	"penguin": {"Body": Vector3(0, 0.36, 0), "Head": Vector3(0, 0.56, 0), "Tail": Vector3(0, 0.17, 0.19), "Foot": Vector3(0.145, 0.11, 0), "Arm": Vector3(0.24, 0.55, 0)},
	"raccoon": {"Body": Vector3(0, 0.35, 0), "Head": Vector3(0, 0.53, 0), "Tail": Vector3(0, 0.21, 0.17), "Foot": Vector3(0.129, 0.11, 0), "Ear": Vector3(0.265, 1.066, 0.035), "Arm": Vector3(0.22, 0.49, 0)},
	"crocodile": {"Body": Vector3(0, 0.36, 0), "Head": Vector3(0, 0.53, 0), "Tail": Vector3(0, 0.23, 0.172), "Foot": Vector3(0.142, 0.11, 0), "Arm": Vector3(0.224, 0.51, 0)},
}

## The right eye in the finished animal: middle, size (width), turned outwards and up in degrees,
## colour of the lid. `far` is how far the eye stands out, as a part of its size.
const FACES := {
	"chick": {"at": Vector3(0.215, 0.8, -0.318), "size": 0.195, "yaw": 24.0, "pitch": 12.0, "far": 0.33, "lid": Color(1.0, 0.84, 0.16)},
	"cat": {"at": Vector3(0.2, 0.81, -0.309), "size": 0.235, "yaw": 23.0, "pitch": 8.0, "far": 0.33, "lid": Color(1.0, 0.57, 0.22)},
	"rabbit": {"at": Vector3(0.185, 0.715, -0.291), "size": 0.225, "yaw": 23.0, "pitch": 12.0, "far": 0.33, "lid": Color(0.99, 0.96, 0.985)},
	"frog": {"at": Vector3(0.235, 0.975, -0.145), "size": 0.28, "yaw": 16.0, "pitch": 2.0, "far": 0.46, "lid": Color(0.48, 0.82, 0.16)},
	"fox": {"at": Vector3(0.18, 0.815, -0.301), "size": 0.2, "yaw": 22.0, "pitch": 14.0, "far": 0.33, "lid": Color(1.0, 0.47, 0.13)},
	"penguin": {"at": Vector3(0.19, 0.855, -0.313), "size": 0.205, "yaw": 22.0, "pitch": 14.0, "far": 0.33, "lid": Color(1.0, 0.985, 0.95)},
	"raccoon": {"at": Vector3(0.178, 0.861, -0.321), "size": 0.157, "yaw": 20.0, "pitch": 10.0, "far": 0.33, "lid": Color(0.30, 0.24, 0.22)},
	"crocodile": {"at": Vector3(0.205, 0.895, -0.278), "size": 0.165, "yaw": 21.0, "pitch": 13.0, "far": 0.33, "lid": Color(0.56, 0.79, 0.24)},
}
const COAT_LIDS := {"chick": Color(1.0, 0.68, 0.49), "cat": Color(0.22, 0.22, 0.39),
	"rabbit": Color(0.99, 0.59, 0.72), "frog": Color(0.40, 0.66, 0.96), "fox": Color(0.95, 0.95, 0.99)}

## Where the lower edge of a hat sits: point in the finished animal, tilt in degrees
## (x: positive leans back, z: positive leans to the animal's left), size.
## An entry "<animal>/<hat>" overrides the animal's general one.
const HAT_SPOTS := {
	"chick": {"at": Vector3(0, 1.03, 0.02), "tilt": Vector3(4, 0, 0), "size": 1.05},
	"cat": {"at": Vector3(0, 1.08, 0.0), "tilt": Vector3(0, 0, 0), "size": 0.78},
	"rabbit": {"at": Vector3(0, 0.96, -0.09), "tilt": Vector3(-8, 0, 0), "size": 0.66},
	# The frog's eyes stand above its head: its hats perch on top of the two eye bumps.
	"frog": {"at": Vector3(0, 1.075, -0.01), "tilt": Vector3(4, 0, 0), "size": 0.80},
	"fox": {"at": Vector3(0, 1.05, 0.0), "tilt": Vector3(0, 0, 0), "size": 0.76},
	"penguin": {"at": Vector3(0, 1.045, 0.02), "tilt": Vector3(4, 0, 0), "size": 1.0},
	"chick/party": {"at": Vector3(0, 1.045, 0.02), "tilt": Vector3(4, 0, 0), "size": 1.1},
	"chick/knight": {"at": Vector3(0, 1.045, 0.02), "tilt": Vector3(4, 0, 0), "size": 1.09},
	"chick/cap": {"at": Vector3(0, 1.05, 0.03), "tilt": Vector3(12, 0, 0), "size": 1.06},
	"penguin/cap": {"at": Vector3(0, 1.06, 0.03), "tilt": Vector3(12, 0, 0), "size": 1.0},
	"cat/cap": {"at": Vector3(0, 1.08, 0.0), "tilt": Vector3(8, 0, 0), "size": 0.78},
	"fox/cap": {"at": Vector3(0, 1.05, 0.0), "tilt": Vector3(8, 0, 0), "size": 0.76},
	"frog/tophat": {"at": Vector3(0, 1.095, -0.01), "tilt": Vector3(4, 0, 0), "size": 0.80},
	"frog/crown": {"at": Vector3(0, 1.085, -0.03), "tilt": Vector3(4, 0, 0), "size": 0.78},
	"frog/flowers": {"at": Vector3(0, 1.075, -0.02), "tilt": Vector3(4, 0, 0), "size": 1.0},
	"chick/headphones": {"at": Vector3(0, 1.05, 0.0), "tilt": Vector3(0, 0, 0), "size": 1.0},
	"cat/headphones": {"at": Vector3(0, 1.08, -0.08), "tilt": Vector3(0, 0, 0), "size": 1.05},
	"rabbit/headphones": {"at": Vector3(0, 0.96, -0.08), "tilt": Vector3(0, 0, 0), "size": 0.95},
	"frog/headphones": {"at": Vector3(0, 0.98, 0.10), "tilt": Vector3(0, 0, 0), "size": 1.0},
	"fox/headphones": {"at": Vector3(0, 1.06, -0.09), "tilt": Vector3(0, 0, 0), "size": 1.0},
	"penguin/headphones": {"at": Vector3(0, 1.08, 0.0), "tilt": Vector3(0, 0, 0), "size": 0.97},
	"raccoon": {"at": Vector3(0, 1.075, -0.02), "tilt": Vector3(4, 0, 0), "size": 0.86},
	"crocodile": {"at": Vector3(0, 1.085, -0.03), "tilt": Vector3(4, 0, 0), "size": 0.94},
	"raccoon/headphones": {"at": Vector3(0, 1.08, -0.03), "tilt": Vector3.ZERO, "size": 1.03},
	"crocodile/headphones": {"at": Vector3(0, 1.10, -0.02), "tilt": Vector3.ZERO, "size": 0.97},
	"raccoon/astronaut": {"at": Vector3(0, 0.43, -0.05), "tilt": Vector3.ZERO, "size": 1.06},
	"crocodile/astronaut": {"at": Vector3(0, 0.41, -0.085), "tilt": Vector3.ZERO, "size": 1.08},
}

## Where things on the body go: middle of the neck in the finished animal and size. Glasses use FACES.
const WEAR_SPOTS := {
	"chick": {"at": Vector3(0, 0.49, 0.0), "size": Vector3(1.12, 1.0, 1.05)},
	"cat": {"at": Vector3(0, 0.50, 0.0), "size": Vector3(0.95, 0.95, 0.95)},
	"rabbit": {"at": Vector3(0, 0.455, 0.0), "size": Vector3(0.95, 0.9, 0.95)},
	"frog": {"at": Vector3(0, 0.52, 0.0), "size": Vector3(1.15, 1.0, 1.05)},
	"fox": {"at": Vector3(0, 0.51, 0.0), "size": Vector3(0.92, 0.95, 0.95)},
	"penguin": {"at": Vector3(0, 0.55, 0.0), "size": Vector3(1.12, 1.05, 1.1)},
	"raccoon": {"at": Vector3(0, 0.51, 0.0), "size": Vector3(1.04, 0.98, 1.05)},
	"crocodile": {"at": Vector3(0, 0.52, 0.0), "size": Vector3(1.12, 1.0, 1.1)},
}

## How an animal makes room for what it wears. All of it is baked into copies of the meshes, because
## the player turns the tail and the ears on springs and would undo a turned node.
## TUFT_TOP: the head is pressed flat above this height (in the finished animal) under a hat.
const TUFT_TOP := {"chick": 1.14, "penguin": 1.155}
## Ears lean apart under a hat: degrees, and how far their roots move out.
const EAR_FITS := {
	"cat": {"spread": 9.0, "out": 0.02},
	"rabbit": {"spread": 15.0, "out": 0.035},
	"fox": {"spread": 9.0, "out": 0.02},
	"raccoon": {"spread": 18.0, "out": 0.035},
}
## Closed helmet: the ears fold down small inside it instead of leaning apart. Value: their size.
const HELMET_EARS := {"astronaut": {"cat": 0.6, "rabbit": 0.45, "fox": 0.6, "raccoon": 0.55}}
## Hats that leave the top of the head open: nothing makes way for them.
const OPEN_HATS: Array[String] = ["headphones", "flowers", "stars"]
const HIDES := {
	"face": ["astronaut", "knight"],
	"ears": {"guitar": 0.045, "balloons": 0.075, "kite": 0.055},
	"tail": ["cape", "starcape", "wings", "butterfly", "beewings", "kite", "shell", "jetpack", "basket"],
}
## "<animal>/<wearable>": the tail turned back and down (degrees), made smaller and moved, or hidden.
const TAIL_FITS := {
	"chick/cape": {"hide": true},
	"chick/backpack": {"hide": true},
	"chick/bandana": {"turn": 35.0, "move": Vector3(0, -0.04, 0)},
	"chick/scarf": {"turn": 35.0, "move": Vector3(0, -0.04, 0)},
	"cat/cape": {"turn": 48.0, "move": Vector3(0, 0.05, 0)},
	"cat/backpack": {"turn": 48.0, "move": Vector3(0, 0.05, 0)},
	"rabbit/cape": {"hide": true},
	"rabbit/bandana": {"move": Vector3(0, -0.06, 0.02)},
	"rabbit/scarf": {"move": Vector3(0, -0.06, 0.02)},
	"fox/cape": {"turn": 30.0, "size": 0.85, "move": Vector3(0, 0.07, 0)},
	"fox/backpack": {"turn": 28.0, "size": 0.85, "move": Vector3(0, 0.07, 0)},
}
## The cape of an animal with a big tail ends higher (drop) and flies further back (flare).
const CAPE_FITS := {"cat": {"drop": 0.8, "flare": 0.3}, "fox": {"drop": 0.62, "flare": 0.62}}
## Glasses that do not follow from FACES alone: size and shift.
const GLASSES_FITS := {"frog": {"size": Vector3(1.12, 1.24, 1.0), "move": Vector3(0, 0, -0.02)}}
const INK_LINE := Color(0.12, 0.09, 0.17)
const LOOKS: Array[StringName] = [&"blink", &"happy", &"hurt", &"sleepy", &"surprise", &"effort", &"wink", &"dizzy"]

static var _material: ShaderMaterial
## Animal id -> Array of { name, pivot, mesh }.
static var _cache := {}
## Hat id -> Mesh, or null when the file cannot be used.
static var _hats := {}
## Wearable id -> Mesh or null.
static var _wear := {}
## Animal id -> { look name: Mesh } for the lids.
static var _lids := {}
## Animal id -> [near mesh, far mesh], see friend().
static var _friends := {}
## Name of a fit -> the reshaped Mesh, see _reshaped().
static var _fitted := {}
## Model name -> { part name: Mesh }, see model_parts().
static var _models := {}


## Returns a Node3D with the animal standing on y = 0, facing -Z, about 1.1 m tall, with the
## children Body, Head, Tail, FootL and FootR placed at their pivots, and EarL, EarR, ArmL, ArmR
## for the animals that have them. The root blinks by itself and has set_mood() (model_face.gd).
## Accepts a four-slot outfit or the original hat/accessory pair.
static func build(id: String, wear: Variant = "", acc: String = "", silhouette: bool = true, join_wear: bool = true, alternate: bool = false) -> Node3D:
	var outfit: Dictionary = {}
	if wear is Dictionary:
		for slot: String in Game.WEAR_SLOTS:
			var piece: Variant = wear.get(slot, "")
			if piece is String and not piece.is_empty() and not Game.wear_entry(slot, piece).is_empty():
				outfit[slot] = piece
	else:
		if wear is String and not wear.is_empty():
			outfit["head"] = wear
		var slot: String = Game.wear_slot(acc)
		if slot in Game.BODY_WEAR_ORDER:
			outfit[slot] = acc

	if not PIVOTS.has(id):
		id = "chick"
	if not _cache.has(id):
		var parts := _load_parts(id)
		_cache[id] = parts if not parts.is_empty() else _bake(_parts_for(id))
	var coat_key := id + "/coat"
	if alternate and not Game.coat_name(id).is_empty():
		if not _cache.has(coat_key):
			_cache[coat_key] = _load_parts(id, true)
		alternate = not _cache[coat_key].is_empty()
	else:
		alternate = false
	var model_key := coat_key if alternate else id
	var root: Node3D = FaceScript.new()
	root.name = "Model_" + id
	root.set_meta(&"alternate", alternate)
	for entry: Dictionary in _cache[model_key]:
		var node := MeshInstance3D.new()
		node.name = entry.name
		node.mesh = entry.mesh
		node.position = entry.pivot
		root.add_child(node)
	var hat: String = outfit.get("head", "")
	var hat_piece: MeshInstance3D = _attach_hat(root, id, hat)
	var back: String = outfit.get("back", "")
	var neck: String = outfit.get("neck", "")
	var face: String = outfit.get("face", "")
	var back_piece: MeshInstance3D = _attach_wear(root, id, back, "back")
	var neck_piece: MeshInstance3D = _attach_wear(root, id, neck, "neck", "NeckWear" if back_piece else "Acc")
	var face_piece: MeshInstance3D = null
	if not hat_piece or not hat in HIDES.face:
		face_piece = _attach_wear(root, id, face, "face")
	_fit_tail(root, id, back if back_piece else neck)
	if back_piece and neck_piece and neck in ["scarf", "bandana"]:
		neck_piece.mesh = _reshaped("tucked/" + neck, neck_piece.mesh, func(at: Vector3) -> Vector3:
			return Vector3(at.x, at.y + maxf(at.z - 0.20, 0.0) * 0.26, minf(at.z, 0.20) + maxf(at.z - 0.20, 0.0) * 0.18))
	if join_wear:
		_join_wear(hat_piece, face_piece, hat)
		if back_piece:
			_join_wear(back_piece, neck_piece, back, neck)
		elif neck_piece:
			_join_wear(neck_piece, null, neck)
	_attach_lids(root, id, model_key)
	root.set_meta(&"outfit", outfit)
	if silhouette:
		var key: String = "%s/%s/%s/%s/%s/%s" % [model_key, hat, face, neck, back, join_wear]
		Silhouette.attach(root, key)
	return root


static func _join_wear(primary: MeshInstance3D, layer: MeshInstance3D, id: String, layer_id: String = "") -> void:
	if primary == null:
		return
	var layers: Array[Array] = [[primary.mesh, &"", Transform3D.IDENTITY]]
	var base_mesh := primary.mesh as ArrayMesh
	var base_count: int = base_mesh.surface_get_array_len(0)
	var layer_fit := Transform3D.IDENTITY
	if layer:
		layer_fit = primary.transform.affine_inverse() * layer.transform
		layers.append([layer.mesh, &"", layer_fit])
		layer.free()
		primary.set_meta(&"layered", true)
		primary.mesh = Parts.merge(layers)
		primary.mesh.surface_set_material(0, _shared_material())
	WearMotion.prepare(primary, id, base_count, layers.size() > 1, layer_id, layer_fit)


## Puts the hat on the animal's head, as a child of Head so that it follows every nod.
static func _attach_hat(root: Node3D, id: String, hat: String) -> MeshInstance3D:
	var head := root.get_node_or_null("Head") as Node3D
	if hat == "" or head == null:
		return null
	if not _hats.has(hat):
		_hats[hat] = _load_hat(hat)
	if _hats[hat] == null:
		return null
	var spot: Dictionary = WearFit.spot(id, hat)
	if spot.is_empty():
		spot = HAT_SPOTS.get(id + "/" + hat, HAT_SPOTS[id])
	var node := MeshInstance3D.new()
	node.name = "Hat"
	node.mesh = _hats[hat]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = spot.at - head.position
	node.rotation_degrees = spot.tilt
	node.scale = spot.size if spot.size is Vector3 else Vector3.ONE * float(spot.size)
	head.add_child(node)
	var parts := model_parts("hat_" + hat)
	# A crown with ear openings cut for this animal.
	if parts.has("Eared_" + id):
		node.mesh = parts["Eared_" + id]
	if parts.has("Blades"):
		node.mesh = parts.Hat
		# Beside the hat, not under it: whoever joins the head's children gets the whole hat.
		var blades := MeshInstance3D.new()
		blades.name = "Blades"
		blades.mesh = parts.Blades
		blades.transform = node.transform
		# No shadow of its own: the hat costs one draw call more, not two.
		blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(blades)
	if hat not in OPEN_HATS and hat not in WearFit.TRAVELLER_HEAD_PIECES:
		_make_room(root, id, head, hat)
	return node


## Presses a head tuft flat and leans the ears apart.
static func _make_room(root: Node3D, id: String, head: Node3D, hat: String = "") -> void:
	var coat: bool = root.get_meta(&"alternate")
	if TUFT_TOP.has(id):
		var top: float = TUFT_TOP[id] - head.position.y
		(head as MeshInstance3D).mesh = _reshaped("tuft/%s/%s" % [id, coat], (head as MeshInstance3D).mesh,
			func(at: Vector3) -> Vector3: return Vector3(at.x, minf(at.y, top), at.z))
	if not EAR_FITS.has(id):
		return
	var fit: Dictionary = EAR_FITS[id]
	for side: float in [-1.0, 1.0]:
		var ear := root.get_node_or_null("EarL" if side < 0.0 else "EarR") as MeshInstance3D
		if ear == null:
			continue
		if HELMET_EARS.has(hat):
			var small: float = HELMET_EARS[hat][id]
			ear.mesh = _reshaped("%s/%s/%s/%s" % [hat, id, ear.name, coat], ear.mesh,
				func(at: Vector3) -> Vector3: return at * small)
			ear.position.x -= side * 0.035
			continue
		var lean := Basis(Vector3.BACK, deg_to_rad(float(fit.spread)) * -side)
		ear.mesh = _reshaped("%s/%s/%s" % [id, ear.name, coat], ear.mesh,
			func(at: Vector3) -> Vector3: return lean * at, lean)
		ear.position.x += side * float(fit.out)


static func _attach_wear(root: Node3D, id: String, acc: String, slot: String, node_name: String = "Acc") -> MeshInstance3D:
	if acc == "":
		return null
	if not _wear.has(acc):
		_wear[acc] = model("acc_" + acc)
	if _wear[acc] == null:
		return null
	var on_face: bool = slot == "face"
	var parent := root.get_node("Head" if on_face else "Body") as Node3D
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = _wear[acc]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spot: Dictionary = WearFit.spot(id, acc)
	if not spot.is_empty():
		node.position = spot.at - parent.position
		node.rotation_degrees = spot.tilt
		node.scale = spot.size
		if EAR_FITS.has(id) and HIDES.ears.has(acc):
			node.position.y -= float(HIDES.ears[acc])
	elif on_face:
		var face: Dictionary = FACES[id]
		var fit: Dictionary = GLASSES_FITS.get(id, {})
		node.position = Vector3(0, face.at.y, face.at.z - float(face.size) * 0.38) - parent.position
		node.position += fit.get("move", Vector3.ZERO)
		node.scale = fit.get("size", Vector3(face.at.x / 0.2, float(face.size) / 0.185, 1.0))
		if id in ["raccoon", "crocodile"]:
			if acc == "moustache":
				node.position = (Vector3(0, 0.672, -0.431) if id == "raccoon" else Vector3(0, 0.73, -0.494)) - parent.position
				node.scale = Vector3(0.92, 0.62, 0.88)
			elif id == "crocodile":
				# Leave room below the lenses for the broad snout.
				node.position.y += 0.015
				node.position.z -= 0.025
	else:
		node.position = WEAR_SPOTS[id].at - parent.position
		node.scale = WEAR_SPOTS[id].size
		if id in ["raccoon", "crocodile"] and slot == "back":
			var reference: Dictionary = WearFit.SPOTS.get("penguin/" + acc, {})
			if not reference.is_empty():
				node.position = reference.at - parent.position
				node.rotation_degrees = reference.tilt
			if acc in HIDES.ears:
				node.position.z += 0.10
		if acc == "cape" and CAPE_FITS.has(id):
			var drop: float = CAPE_FITS[id].drop
			var flare: float = CAPE_FITS[id].flare
			node.mesh = _reshaped("cape/" + id, node.mesh, func(at: Vector3) -> Vector3:
				var below := minf(at.y, 0.0)
				return Vector3(at.x, maxf(at.y, 0.0) + below * drop, at.z - (below * flare if at.z > 0.0 else 0.0)))
	parent.add_child(node)
	return node


## Moves the tail out of the way of a thing on the back.
static func _fit_tail(root: Node3D, id: String, acc: String) -> void:
	var tail := root.get_node_or_null("Tail") as MeshInstance3D
	var key: String = id + "/" + acc
	var fit: Dictionary = WearFit.TAILS.get(key, TAIL_FITS.get(key, {}))
	if acc in WearFit.TRAVELLER_BACK_PIECES:
		fit = WearFit.TRAVELLER_TAIL.get(id, {})
	if id in ["raccoon", "crocodile"] and Game.wear_slot(acc) == "back":
		# Tuck the tail at its root when a back piece occupies its usual space.
		fit = {"hide": true, "turn": 0.0, "size": 0.42, "move": Vector3(0, 0, -0.31)}
	if tail == null or fit.is_empty():
		return
	tail.visible = not fit.get("hide", false)
	tail.position += fit.get("move", Vector3.ZERO)
	if fit.has("turn"):
		var turn := Basis.from_euler(Vector3(deg_to_rad(float(fit.turn)), deg_to_rad(float(fit.get("yaw", 0.0))), 0.0))
		var size := float(fit.get("size", 1.0))
		tail.mesh = _reshaped("tail/%s/%s/%s/%s/%s" % [id, fit.turn, fit.get("yaw", 0.0), size, root.get_meta(&"alternate")], tail.mesh,
			func(at: Vector3) -> Vector3: return turn * at * size, turn)


## A copy of `mesh` with every vertex moved by `warp` (and the normals turned), made once per `key`.
static func _reshaped(key: String, mesh: Mesh, warp: Callable, turn := Basis.IDENTITY) -> Mesh:
	if not _fitted.has(key):
		var result := ArrayMesh.new()
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in vertices.size():
				vertices[i] = warp.call(vertices[i])
				normals[i] = turn * normals[i]
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			result.surface_set_material(surface, mesh.surface_get_material(surface))
		_fitted[key] = result
	return _fitted[key]


## Closed eyes for blinking and moods; one hidden mesh, so nothing is drawn while the eyes are open.
static func _attach_lids(root: Node3D, id: String, model_key: String) -> void:
	var head := root.get_node_or_null("Head") as Node3D
	if head == null:
		return
	var face: Dictionary = FACES[id] if _cache[id].size() > PARTS.size() else _simple_face(id)
	if model_key != id:
		face = face.duplicate()
		face.lid = COAT_LIDS.get(id, face.lid)
	if not _lids.has(model_key):
		_lids[model_key] = {}
	var node := make_lids()
	head.add_child(node)
	root.set("lids", node)
	root.set("looks", _lids[model_key])
	root.set("look_names", LOOKS)
	var pivot := head.position
	root.set("make_look", func(look: StringName) -> Mesh: return _lid_mesh(look, face, pivot))


static func make_lids() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Lids"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	return node


## Friends have a baked head, so their look uses the feet as its origin.
static func greeting_mesh(id: String) -> Mesh:
	var key := id + "/friend"
	if not _lids.has(key):
		_lids[key] = _lid_mesh(&"happy", FACES[id], Vector3.ZERO)
	return _lids[key]


## A lid over each eye with a dark line on it: a closed eye, a laughing arch, a squeezed > <, or
## the low, wide curve of an eye asleep.
static func _lid_mesh(look: StringName, face: Dictionary, pivot: Vector3) -> ArrayMesh:
	var part := Part.new("Lids", pivot)
	var size: float = face.size
	for side: float in [-1.0, 1.0]:
		if look == &"wink" and side < 0.0:
			continue
		var at := Vector3(face.at.x * side, face.at.y, face.at.z)
		var turn := Basis.from_euler(Vector3(deg_to_rad(face.pitch), -deg_to_rad(face.yaw) * side, 0))
		var depth: float = float(face.far) * size
		var white := look == &"surprise"
		part.ball(at, Vector3(size * 1.12, size * 1.34, depth * 2.0), Color.WHITE if white else face.lid, turn.get_euler(), 14)
		if white:
			# A dark ring, so wide eyes also show on the white and pale animals.
			part.ball(at + turn * Vector3(0, 0, depth * 0.25), Vector3(size * 1.36, size * 1.6, depth * 1.4),
					INK_LINE, turn.get_euler(), 10)
			part.ball(at + turn * Vector3(0, size * 0.02, -depth), Vector3(size * 0.42, size * 0.48, size * 0.15),
					INK_LINE, turn.get_euler(), 8)
			continue
		var line: Array[Vector2] = []
		match look:
			&"effort":
				line = [Vector2(-0.37 * side, -0.23), Vector2(0, 0.02), Vector2(0.40 * side, 0.28)]
			&"dizzy":
				var width := size * 0.22
				for tilt: float in [-0.73, 0.73]:
					part.ball(at + turn * Vector3(0, 0, -depth * 0.93),
							Vector3(width, size * 0.94, size * 0.23), INK_LINE,
							(turn * Basis(Vector3.BACK, tilt)).get_euler(), 8)
				continue
			&"happy": line = [Vector2(-0.40, -0.14), Vector2(-0.22, 0.10), Vector2(0, 0.18), Vector2(0.22, 0.10), Vector2(0.40, -0.14)]
			&"hurt": line = [Vector2(0.34 * side, 0.32), Vector2(-0.30 * side, 0.0), Vector2(0.34 * side, -0.32)]
			&"sleepy": line = [Vector2(-0.44, -0.12), Vector2(-0.24, -0.27), Vector2(0, -0.32), Vector2(0.24, -0.27), Vector2(0.44, -0.12)]
			_: line = [Vector2(-0.40, 0.04), Vector2(-0.22, -0.13), Vector2(0, -0.19), Vector2(0.22, -0.13), Vector2(0.40, 0.04)]
		if look == &"hurt":  # more points, to follow the round lid
			line = [line[0], line[0].lerp(line[1], 0.5), line[1], line[1].lerp(line[2], 0.5), line[2]]
		var out := size * (0.04 if look in [&"hurt", &"effort", &"wink"] else 0.0)
		# Thick enough to read on a phone, where an eye is a few pixels across.
		var ink := size * (0.24 if look in [&"effort", &"wink"] else 0.18)
		for i in line.size() - 1:
			var ends: Array[Vector3] = []
			for point: Vector2 in [line[i], line[i + 1]]:
				# On the front of the lid's ellipsoid.
				var bulge := sqrt(maxf(0.0, 1.0 - pow(point.x / 0.56, 2) - pow(point.y / 0.67, 2)))
				ends.append(at + turn * Vector3(point.x * size, point.y * size, -depth * bulge - out))
			var way := ends[1] - ends[0]
			var flat := atan2(-(turn.inverse() * way).x, (turn.inverse() * way).y)
			part.ball((ends[0] + ends[1]) * 0.5, Vector3(ink, way.length() + size * 0.09, ink), INK_LINE,
				(turn * Basis(Vector3.BACK, flat)).get_euler(), 6)
	return part.to_mesh(_shared_material())


## Eyes of the built-in animals, with the numbers given to _eyes() below.
static func _simple_face(id: String) -> Dictionary:
	var eyes: Dictionary = {
		"cat": [Vector3(0.16, 0.8, -0.27), 0.15, Color(0.56, 0.6, 0.72)],
		"rabbit": [Vector3(0.15, 0.77, -0.24), 0.15, Color(0.97, 0.9, 0.88)],
		"frog": [Vector3(0.23, 0.93, -0.14), 0.21, Color(0.36, 0.76, 0.32)],
		"fox": [Vector3(0.14, 0.82, -0.22), 0.13, Color(0.95, 0.42, 0.13)],
		"penguin": [Vector3(0.12, 0.91, -0.23), 0.12, WHITE],
	}
	var eye: Array = eyes.get(id, [Vector3(0.15, 0.86, -0.25), 0.15, Color(1.0, 0.84, 0.22)])
	return {"at": eye[0], "size": eye[1], "yaw": 0.0, "pitch": 0.0, "far": 0.55, "lid": eye[2]}


# --- Loading the model files ---

## The five parts of models/animal_<id>.glb, or an empty array if the file cannot be used.
static func _load_parts(id: String, alternate := false) -> Array:
	var prefix := "coat" if alternate else "animal"
	var scene := _open("res://models/%s_%s.glb" % [prefix, id])
	if scene == null:
		return []
	var parts := []
	for part: String in PARTS + EXTRA_PARTS:
		var source := scene.find_child(part, true, false) as MeshInstance3D
		if (source == null or source.mesh == null) and part in EXTRA_PARTS:
			continue
		if source == null or source.mesh == null:
			push_warning("animal_%s.glb has no mesh called %s; using the built-in animal" % [id, part])
			parts.clear()
			break
		var pair := part.ends_with("L") or part.ends_with("R")
		var pivot: Vector3 = PIVOTS[id].get(part.left(-1) if pair else part, Vector3.ZERO)
		if pair and part.ends_with("L"):
			pivot.x = -pivot.x
		parts.append({"name": part, "pivot": pivot, "mesh": _merge([source], scene, pivot, alternate or id in ["raccoon", "crocodile"])})
	scene.free()
	return parts


static func _load_hat(hat: String) -> Mesh:
	return model("hat_" + hat)


## A whole model file as one mesh in the characters' material, or null when it is missing.
static func model(model_name: String) -> ArrayMesh:
	var parts := model_parts(model_name)
	if parts.has("Hat"):
		# The openings are alternatives to the closed crown, not parts of it.
		for part: String in parts.keys():
			if part.begins_with("Eared_"):
				parts = parts.duplicate()
				parts.erase(part)
	if parts.size() == 1:
		return parts.values()[0]
	if parts.is_empty():
		return null
	var whole: Array[Array] = []
	for mesh: Mesh in parts.values():
		whole.append([mesh, Vector3.ZERO])
	return _join(whole)


## The meshes of a model file by node name, each around the file's origin; empty when it is missing.
static func model_parts(model_name: String) -> Dictionary:
	if not _models.has(model_name):
		var parts := {}
		if model_name in RewardWear.NAMES:
			var made := Part.new(model_name, Vector3.ZERO)
			RewardWear.build(model_name, made)
			_models[model_name] = {model_name: made.to_mesh(_shared_material())}
			return _models[model_name]
		var scene := _open("res://models/%s.glb" % model_name)
		if scene:
			var sources := scene.find_children("*", "MeshInstance3D", true, false)
			if scene is MeshInstance3D:
				sources.append(scene)
			var linear_colors: bool = model_name.begins_with("hat_") or model_name.begins_with("acc_") \
				or model_name in ["friend_raccoon", "friend_crocodile"]
			for source: MeshInstance3D in sources:
				parts[String(source.name)] = _merge([source], scene, Vector3.ZERO, linear_colors)
			scene.free()
		_models[model_name] = parts
	return _models[model_name]


## An animal that stands still, as [near mesh, far mesh]: one draw call, about 1,100 triangles near
## and about 500 far. From models/friend_<id>.glb, or put together from the animal itself.
static func friend(id: String) -> Array:
	if not _friends.has(id):
		var parts := model_parts("friend_" + id)
		if parts.has("Near") and parts.has("Far"):
			_friends[id] = [parts.Near, _join([[_softened(parts.Far), Vector3.ZERO], [_far_eyes(FACES[id], id == "penguin"), Vector3.ZERO]])]
		else:
			var root := build(id)
			var whole: Array[Array] = []
			var blobs := Part.new("Far", Vector3.ZERO)
			for node in root.get_children():
				if node is MeshInstance3D:
					whole.append([node.mesh, node.position])
					var bounds: AABB = node.mesh.get_aabb()
					var colors: PackedColorArray = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
					blobs.ball(node.position + bounds.get_center(), bounds.size * 0.92, colors[0], Vector3.ZERO, 8)
			root.free()
			_friends[id] = [_join(whole), blobs.to_mesh(_shared_material())]
	return _friends[id]


## The few big facets of a far mesh shaded as one soft surface.
static func _softened(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	arrays[Mesh.ARRAY_NORMAL] = load("res://scripts/level_parts.gd").soft_normals(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 75.0)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## Two dark eyes with a light in them for the far mesh, 20 triangles: a face still reads from afar.
## `patch` adds the pale fur around them (8 triangles each).
static func _far_eyes(face: Dictionary, patch: bool) -> ArrayMesh:
	const RIM := 8
	var arrays := _empty_arrays()
	var size: float = face.size
	var depth: float = float(face.far) * size
	for side: float in [-1.0, 1.0]:
		var at := Vector3(face.at.x * side, face.at.y, face.at.z)
		var turn := Basis.from_euler(Vector3(deg_to_rad(face.pitch), -deg_to_rad(face.yaw) * side, 0))
		var base: int = arrays[Mesh.ARRAY_VERTEX].size()
		var points: Array[Vector3] = [Vector3(0, 0, -depth)]
		for i in RIM:
			var angle := TAU * i / RIM
			points.append(Vector3(cos(angle) * size * 0.5, sin(angle) * size * 0.6, -depth * 0.35))
			arrays[Mesh.ARRAY_INDEX].append_array(PackedInt32Array([base, base + 1 + i, base + 1 + (i + 1) % RIM]))
		if patch:
			var around: int = base + points.size()
			points.append(Vector3(0, -size * 0.15, -depth * 0.5))
			for i in RIM:
				var angle := TAU * i / RIM
				points.append(Vector3(cos(angle) * size * 0.95, sin(angle) * size * 1.15 - size * 0.15, depth * 0.1))
				arrays[Mesh.ARRAY_INDEX].append_array(PackedInt32Array([around, around + 1 + i, around + 1 + (i + 1) % RIM]))
		# The light, up and to the same side in both eyes.
		var light := base + points.size()
		for corner: Vector2 in [Vector2(-0.02, 0.18), Vector2(0.11, 0.05), Vector2(0.24, 0.18), Vector2(0.11, 0.31)]:
			points.append(Vector3(corner.x * size, corner.y * size, -depth * 1.06))
		arrays[Mesh.ARRAY_INDEX].append_array(PackedInt32Array([light, light + 1, light + 2, light, light + 2, light + 3]))
		for i in points.size():
			arrays[Mesh.ARRAY_VERTEX].append(at + turn * points[i])
			arrays[Mesh.ARRAY_NORMAL].append(turn * Vector3.FORWARD)
			arrays[Mesh.ARRAY_COLOR].append(Color(0.13, 0.09, 0.14) if i <= RIM else (face.lid if i < light - base else Color.WHITE))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Joins [mesh, place] pairs that already have vertex colours.
static func _join(pieces: Array[Array]) -> ArrayMesh:
	var all := _empty_arrays()
	for piece in pieces:
		var arrays := (piece[0] as Mesh).surface_get_arrays(0)
		var base: int = all[Mesh.ARRAY_VERTEX].size()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			all[Mesh.ARRAY_VERTEX].append(vertex + piece[1])
		all[Mesh.ARRAY_NORMAL].append_array(arrays[Mesh.ARRAY_NORMAL])
		all[Mesh.ARRAY_COLOR].append_array(arrays[Mesh.ARRAY_COLOR])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			all[Mesh.ARRAY_INDEX].append(base + index)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	mesh.surface_set_material(0, _shared_material())
	return mesh


static func _open(path: String) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	return packed.instantiate() if packed else null


## Copies meshes into one, moved so that `pivot` becomes the origin. Vertex colours are kept, plain
## material colours become vertex colours, all in a single surface; a surface with a texture stays separate and keeps its material.
static func _merge(sources: Array, scene: Node, pivot: Vector3, linear_colors: bool = false) -> ArrayMesh:
	var plain := _empty_arrays()
	var result := ArrayMesh.new()
	for source: MeshInstance3D in sources:
		var xform := Transform3D(Basis.IDENTITY, -pivot) * _transform_in(source, scene)
		var turn := xform.basis.inverse().transposed()
		for surface in source.mesh.get_surface_count():
			var arrays := source.mesh.surface_get_arrays(surface)
			var material := source.get_active_material(surface) as BaseMaterial3D
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in vertices.size():
				vertices[i] = xform * vertices[i]
				normals[i] = (turn * normals[i]).normalized()
			if material and material.albedo_texture:
				arrays[Mesh.ARRAY_VERTEX] = vertices
				arrays[Mesh.ARRAY_NORMAL] = normals
				result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				result.surface_set_material(result.get_surface_count() - 1, material)
				continue
			var colors := PackedColorArray()
			if arrays[Mesh.ARRAY_COLOR] != null:
				colors = arrays[Mesh.ARRAY_COLOR]
				if linear_colors:
					for i: int in colors.size():
						colors[i] = colors[i].linear_to_srgb()
			else:
				colors.resize(vertices.size())
				colors.fill(material.albedo_color if material else Color.WHITE)
			var base: int = plain[Mesh.ARRAY_VERTEX].size()
			var indices := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] == null:
				indices.append_array(range(base, base + vertices.size()))
			else:
				for index: int in arrays[Mesh.ARRAY_INDEX]:
					indices.append(base + index)
			plain[Mesh.ARRAY_VERTEX].append_array(vertices)
			plain[Mesh.ARRAY_NORMAL].append_array(normals)
			plain[Mesh.ARRAY_COLOR].append_array(colors)
			plain[Mesh.ARRAY_INDEX].append_array(indices)
	if not plain[Mesh.ARRAY_VERTEX].is_empty():
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain)
		result.surface_set_material(result.get_surface_count() - 1, _shared_material())
	return result


static func _empty_arrays() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray()
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return arrays


## Transform of `node` inside `scene`; the nodes are not in the tree, so it is added up by hand.
static func _transform_in(node: Node3D, scene: Node) -> Transform3D:
	var xform := node.transform
	var parent := node.get_parent()
	while node != scene and parent and parent != scene:
		if parent is Node3D:
			xform = (parent as Node3D).transform * xform
		parent = parent.get_parent()
	return xform


## One material for every animal and hat: the colours are in the vertices. scripts/look.gd gives it
## the light edge of the place, and the plain shader on the lowest quality.
static func _shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = FIGURE_SHADER
	return _material


# --- Built-in animals, used only when a model file cannot be loaded ---

const WHITE := Color(0.98, 0.97, 0.94)
const INK := Color(0.09, 0.08, 0.13)
const ORANGE := Color(1.0, 0.55, 0.12)
const PINK := Color(1.0, 0.62, 0.68)

static func _parts_for(id: String) -> Array[Part]:
	match id:
		"cat": return _cat()
		"rabbit": return _rabbit()
		"frog": return _frog()
		"fox": return _fox()
		"penguin": return _penguin()
	return _chick()


# All coordinates are in model space: feet at y = 0, front is -Z.

static func _chick() -> Array[Part]:
	var yellow := Color(1.0, 0.84, 0.22)
	var deep := Color(0.97, 0.7, 0.12)
	var body := Part.new("Body", Vector3(0, 0.4, 0))
	body.ball(Vector3(0, 0.42, 0.02), Vector3(0.76, 0.68, 0.74), yellow)
	body.ball(Vector3(0, 0.38, -0.12), Vector3(0.56, 0.5, 0.54), Color(1.0, 0.93, 0.6))
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(side * 0.38, 0.45, 0.04), Vector3(0.14, 0.32, 0.38), deep, Vector3(0.3, 0, side * 0.35))
	var head := Part.new("Head", Vector3(0, 0.7, 0))
	head.ball(Vector3(0, 0.8, -0.03), Vector3(0.6, 0.54, 0.56), yellow)
	head.cone(Vector3(0, 0.76, -0.36), 0.1, 0.18, ORANGE, Vector3(-PI / 2.0, 0, 0))
	for tilt: float in [-0.5, 0.0, 0.5]:
		head.ball(Vector3(-tilt * 0.16, 1.1, 0.0), Vector3(0.07, 0.2, 0.07), deep, Vector3(0, 0, tilt))
	_eyes(head, Vector3(0.15, 0.86, -0.25), 0.15)
	_cheeks(head, Vector3(0.22, 0.75, -0.22))
	var tail := Part.new("Tail", Vector3(0, 0.45, 0.34))
	tail.cone(Vector3(0, 0.5, 0.42), 0.11, 0.24, deep, Vector3(0.9, 0, 0))
	return [body, head, tail, _foot(-1, 0.15, ORANGE, 0.2), _foot(1, 0.15, ORANGE, 0.2)]


static func _cat() -> Array[Part]:
	var fur := Color(0.56, 0.6, 0.72)
	var dark := Color(0.36, 0.39, 0.52)
	var body := Part.new("Body", Vector3(0, 0.35, 0))
	body.pill(Vector3(0, 0.36, 0.02), Vector3(0.46, 0.54, 0.44), fur)
	body.ball(Vector3(0, 0.34, -0.1), Vector3(0.32, 0.4, 0.32), WHITE)
	for side: float in [-1.0, 1.0]:
		body.pill(Vector3(side * 0.25, 0.4, -0.06), Vector3(0.13, 0.32, 0.14), fur, Vector3(0.35, 0, side * 0.4))
	var head := Part.new("Head", Vector3(0, 0.6, 0))
	head.ball(Vector3(0, 0.76, -0.04), Vector3(0.68, 0.54, 0.56), fur)
	head.ball(Vector3(0, 0.67, -0.27), Vector3(0.28, 0.18, 0.16), WHITE)
	head.ball(Vector3(0, 0.72, -0.35), Vector3(0.07, 0.05, 0.05), PINK)
	for side: float in [-1.0, 1.0]:
		head.cone(Vector3(side * 0.21, 1.04, 0.0), 0.13, 0.25, fur, Vector3(0, 0, -side * 0.2))
		head.cone(Vector3(side * 0.205, 1.02, -0.045), 0.085, 0.18, PINK, Vector3(0, 0, -side * 0.2))
		for row: float in [-0.12, 0.12]:
			head.pill(Vector3(side * 0.32, 0.67 + row * 0.3, -0.25), Vector3(0.016, 0.26, 0.016), WHITE, Vector3(0, 0, PI / 2.0 + side * row))
	for stripe: float in [-0.1, 0.0, 0.1]:
		head.ball(Vector3(stripe, 1.0, -0.12), Vector3(0.05, 0.08, 0.24), dark, Vector3(0.35, 0, 0))
	_eyes(head, Vector3(0.16, 0.8, -0.27), 0.15)
	var tail := Part.new("Tail", Vector3(0, 0.28, 0.2))
	tail.pill(Vector3(0, 0.34, 0.33), Vector3(0.11, 0.32, 0.11), fur, Vector3(1.0, 0, 0))
	tail.pill(Vector3(0, 0.56, 0.44), Vector3(0.11, 0.38, 0.11), fur, Vector3(0.1, 0, 0))
	tail.ball(Vector3(0, 0.75, 0.43), Vector3(0.14, 0.16, 0.14), dark)
	return [body, head, tail, _foot(-1, 0.13, WHITE, 0.17), _foot(1, 0.13, WHITE, 0.17)]


static func _rabbit() -> Array[Part]:
	var fur := Color(0.97, 0.9, 0.88)
	var shade := Color(0.88, 0.76, 0.76)
	var body := Part.new("Body", Vector3(0, 0.35, 0))
	body.ball(Vector3(0, 0.35, 0.03), Vector3(0.52, 0.56, 0.5), fur)
	body.ball(Vector3(0, 0.33, -0.12), Vector3(0.34, 0.38, 0.28), WHITE)
	for side: float in [-1.0, 1.0]:
		body.pill(Vector3(side * 0.23, 0.42, -0.12), Vector3(0.13, 0.27, 0.13), fur, Vector3(0.8, 0, side * 0.3))
	var head := Part.new("Head", Vector3(0, 0.56, 0))
	head.ball(Vector3(0, 0.72, -0.04), Vector3(0.56, 0.5, 0.52), fur)
	for side: float in [-1.0, 1.0]:
		head.pill(Vector3(side * 0.13, 1.14, 0.03), Vector3(0.16, 0.54, 0.1), fur, Vector3(0.12, 0, -side * 0.16))
		head.pill(Vector3(side * 0.13, 1.13, -0.018), Vector3(0.09, 0.4, 0.05), PINK, Vector3(0.12, 0, -side * 0.16))
		head.ball(Vector3(side * 0.06, 0.64, -0.27), Vector3(0.15, 0.12, 0.12), WHITE)
	head.ball(Vector3(0, 0.7, -0.32), Vector3(0.08, 0.06, 0.05), PINK)
	head.box(Vector3(0, 0.57, -0.29), Vector3(0.08, 0.08, 0.03), WHITE)
	_eyes(head, Vector3(0.15, 0.77, -0.24), 0.15)
	_cheeks(head, Vector3(0.2, 0.66, -0.21))
	var tail := Part.new("Tail", Vector3(0, 0.28, 0.24))
	tail.ball(Vector3(0, 0.3, 0.32), Vector3(0.22, 0.22, 0.22), WHITE)
	return [body, head, tail, _foot(-1, 0.14, shade, 0.17, 0.42), _foot(1, 0.14, shade, 0.17, 0.42)]


static func _frog() -> Array[Part]:
	var green := Color(0.36, 0.76, 0.32)
	var dark := Color(0.2, 0.55, 0.26)
	var belly := Color(0.86, 0.95, 0.62)
	var body := Part.new("Body", Vector3(0, 0.3, 0))
	body.ball(Vector3(0, 0.32, 0.04), Vector3(0.66, 0.5, 0.62), green)
	body.ball(Vector3(0, 0.3, -0.12), Vector3(0.5, 0.4, 0.4), belly)
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(side * 0.33, 0.2, 0.12), Vector3(0.24, 0.32, 0.42), dark, Vector3(-0.3, 0, 0))
		body.pill(Vector3(side * 0.29, 0.3, -0.2), Vector3(0.12, 0.34, 0.12), green, Vector3(0.3, 0, side * 0.3))
	for spot: Vector3 in [Vector3(0.12, 0.52, 0.18), Vector3(-0.14, 0.48, 0.24), Vector3(0.02, 0.4, 0.33)]:
		body.ball(spot, Vector3(0.13, 0.08, 0.13), dark)
	var head := Part.new("Head", Vector3(0, 0.5, 0))
	head.ball(Vector3(0, 0.66, -0.05), Vector3(0.84, 0.44, 0.62), green)
	head.ball(Vector3(0, 0.58, -0.1), Vector3(0.74, 0.28, 0.56), belly)
	head.ball(Vector3(0, 0.605, -0.13), Vector3(0.7, 0.03, 0.56), Color(0.6, 0.24, 0.3))
	for side: float in [-1.0, 1.0]:
		head.ball(Vector3(side * 0.23, 0.9, -0.06), Vector3(0.3, 0.32, 0.3), green)
		head.ball(Vector3(side * 0.05, 0.72, -0.35), Vector3(0.03, 0.02, 0.03), dark)
	_eyes(head, Vector3(0.23, 0.93, -0.14), 0.21)
	_cheeks(head, Vector3(0.31, 0.68, -0.23))
	return [body, head, _foot(-1, 0.24, dark, 0.3, 0.4), _foot(1, 0.24, dark, 0.3, 0.4)]


static func _fox() -> Array[Part]:
	var fur := Color(0.95, 0.42, 0.13)
	var sock := Color(0.24, 0.14, 0.14)
	var body := Part.new("Body", Vector3(0, 0.35, 0))
	body.pill(Vector3(0, 0.37, 0.02), Vector3(0.42, 0.54, 0.4), fur)
	body.ball(Vector3(0, 0.42, -0.12), Vector3(0.3, 0.38, 0.24), WHITE)
	for side: float in [-1.0, 1.0]:
		body.pill(Vector3(side * 0.22, 0.42, -0.06), Vector3(0.12, 0.28, 0.12), fur, Vector3(0.4, 0, side * 0.4))
		body.ball(Vector3(side * 0.28, 0.29, -0.11), Vector3(0.13, 0.13, 0.13), sock)
	var head := Part.new("Head", Vector3(0, 0.58, 0))
	head.ball(Vector3(0, 0.76, -0.02), Vector3(0.6, 0.46, 0.5), fur)
	head.cone(Vector3(0, 0.7, -0.33), 0.15, 0.32, WHITE, Vector3(-PI / 2.0, 0, 0))
	head.ball(Vector3(0, 0.71, -0.49), Vector3(0.09, 0.08, 0.08), INK)
	for side: float in [-1.0, 1.0]:
		head.ball(Vector3(side * 0.22, 0.68, -0.13), Vector3(0.24, 0.24, 0.28), WHITE)
		head.cone(Vector3(side * 0.2, 1.05, 0.02), 0.14, 0.34, fur, Vector3(0, 0, -side * 0.22))
		head.cone(Vector3(side * 0.232, 1.18, 0.02), 0.065, 0.12, sock, Vector3(0, 0, -side * 0.22))
		head.cone(Vector3(side * 0.195, 1.0, -0.055), 0.08, 0.2, sock, Vector3(0, 0, -side * 0.22))
	_eyes(head, Vector3(0.14, 0.82, -0.22), 0.13)
	var tail := Part.new("Tail", Vector3(0, 0.26, 0.18))
	tail.ball(Vector3(0, 0.38, 0.42), Vector3(0.3, 0.3, 0.56), fur, Vector3(-0.6, 0, 0))
	tail.ball(Vector3(0, 0.55, 0.64), Vector3(0.24, 0.24, 0.34), WHITE, Vector3(-0.8, 0, 0))
	return [body, head, tail, _foot(-1, 0.12, sock, 0.16), _foot(1, 0.12, sock, 0.16)]


static func _penguin() -> Array[Part]:
	var navy := Color(0.15, 0.2, 0.36)
	var scarf := Color(0.9, 0.24, 0.27)
	var body := Part.new("Body", Vector3(0, 0.4, 0))
	body.pill(Vector3(0, 0.44, 0.02), Vector3(0.64, 0.8, 0.58), navy)
	body.ball(Vector3(0, 0.4, -0.12), Vector3(0.5, 0.66, 0.44), WHITE)
	body.ball(Vector3(0, 0.68, -0.01), Vector3(0.62, 0.14, 0.58), scarf)
	body.pill(Vector3(0.16, 0.55, -0.31), Vector3(0.12, 0.28, 0.06), scarf, Vector3(0.1, 0, 0.15))
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(side * 0.37, 0.43, 0.02), Vector3(0.1, 0.48, 0.24), navy, Vector3(0, 0, side * 0.35))
	var head := Part.new("Head", Vector3(0, 0.72, 0))
	head.ball(Vector3(0, 0.88, 0.0), Vector3(0.54, 0.46, 0.52), navy)
	for side: float in [-1.0, 1.0]:
		head.ball(Vector3(side * 0.11, 0.87, -0.12), Vector3(0.24, 0.28, 0.3), WHITE)
	head.cone(Vector3(0, 0.81, -0.33), 0.08, 0.17, ORANGE, Vector3(-PI / 2.0, 0, 0))
	_eyes(head, Vector3(0.12, 0.91, -0.23), 0.12)
	var tail := Part.new("Tail", Vector3(0, 0.16, 0.26))
	tail.cone(Vector3(0, 0.15, 0.34), 0.11, 0.2, navy, Vector3(1.2, 0, 0))
	return [body, head, tail, _foot(-1, 0.16, ORANGE, 0.22), _foot(1, 0.16, ORANGE, 0.22)]


# --- Shared details ---

static func _foot(side: int, x: float, color: Color, width: float, length := 0.28) -> Part:
	var foot := Part.new("FootL" if side < 0 else "FootR", Vector3(side * x, 0.06, 0))
	foot.ball(Vector3(side * x, 0.065, 0.04 - length * 0.3), Vector3(width, 0.13, length), color)
	return foot


## A pair of big eyes; `at` is the right eye.
static func _eyes(part: Part, at: Vector3, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		var pos := Vector3(at.x * side, at.y, at.z)
		part.ball(pos, Vector3(size, size * 1.15, size * 0.7), WHITE)
		part.ball(pos + Vector3(-side * size * 0.06, 0, -size * 0.2), Vector3(size * 0.7, size * 0.86, size * 0.42), INK)
		part.ball(pos + Vector3(size * 0.12, size * 0.2, -size * 0.38), Vector3.ONE * size * 0.22, WHITE)


static func _cheeks(part: Part, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		part.ball(Vector3(at.x * side, at.y, at.z), Vector3(0.12, 0.07, 0.07), PINK)


static func _bake(parts: Array[Part]) -> Array:
	var baked := []
	for part in parts:
		baked.append({"name": part.name, "pivot": part.pivot, "mesh": part.to_mesh(_shared_material())})
	return baked


## Collects primitive shapes and merges them into one mesh around a pivot.
class Part:
	var name: String
	var pivot: Vector3
	var _vertices := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _colors := PackedColorArray()
	var _indices := PackedInt32Array()

	func _init(part_name: String, part_pivot: Vector3) -> void:
		name = part_name
		pivot = part_pivot

	func ball(pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, segments := 0) -> void:
		var mesh := SphereMesh.new()
		if segments == 0:
			segments = 10 if maxf(size.x, maxf(size.y, size.z)) < 0.2 else 20
		mesh.radial_segments = segments
		mesh.rings = segments / 2
		_add(mesh, pos, size, color, rot)

	## Upright capsule stretched to `size`.
	func pill(pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
		var mesh := CapsuleMesh.new()
		mesh.radius = size.x * 0.5
		mesh.height = maxf(size.y, size.x)
		mesh.radial_segments = 8 if size.x < 0.2 else 18
		mesh.rings = 3 if size.x < 0.2 else 5
		_add(mesh, pos, Vector3(1, 1, size.z / size.x), color, rot)

	## Cone with a blunt tip, pointing up before rotation.
	func cone(pos: Vector3, radius: float, height: float, color: Color, rot := Vector3.ZERO) -> void:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = radius
		mesh.top_radius = radius * 0.18
		mesh.height = height
		mesh.radial_segments = 12
		mesh.rings = 1
		_add(mesh, pos, Vector3.ONE, color, rot)

	func box(pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
		_add(BoxMesh.new(), pos, size, color, rot)

	func to_mesh(material: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = _indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		return mesh

	func _add(mesh: PrimitiveMesh, pos: Vector3, size: Vector3, color: Color, rot: Vector3) -> void:
		var arrays := mesh.get_mesh_arrays()
		var turn := Basis.from_euler(rot)
		var xform := Transform3D(turn * Basis.from_scale(size), pos - pivot)
		var normal_basis := turn * Basis.from_scale(Vector3.ONE / size)
		var base := _vertices.size()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			_vertices.append(xform * vertex)
			_colors.append(color)
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			_normals.append((normal_basis * normal).normalized())
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			_indices.append(base + index)
