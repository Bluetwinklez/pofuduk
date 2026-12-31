extends MultiMeshInstance3D
## Draws every placed coin of the level in one draw call. The spin runs in the shader, so the
## coins cost no script time. Each coin has its own small Area3D (coin.gd) for collecting.
## Coins far from the camera are left out: the near ones are packed at the front of the MultiMesh.

const CoinScript := preload("res://scripts/things/coin.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
## Coins farther from the camera than this are not drawn (6 pixels wide or less on a phone).
const DRAW_RANGE := 46.0
## The list of drawn coins is made again when the camera has moved this far.
const REFRESH_STEP := 2.0
## On the title screen the camera looks at the animal from the front: coins this close to it
## would stand right before the lens.
const TITLE_CLEAR := 6.0
## A coin this close to the player's middle, with nothing solid between, flies to it.
const MAGNET_RANGE := 1.5
const MAGNET_SPEED := 4.0
const MAGNET_ACCEL := 40.0  ## faster and faster, so it also catches a dive
## Pickups within this time belong together: each sounds one note higher on a major scale.
const COMBO_TIME := 1.0
const COMBO_NOTES: Array[int] = [0, 2, 4, 5, 7, 9, 11, 12]
const SPIN_SHADER := "
shader_type spatial;
// A coin in front of the player is not something the player hides behind (silhouette.gdshader).
stencil_mode write, compare_always, 1;
instance uniform float coin_brightness = 1.0;
varying float glint;
varying float cam21_distance;
float cam21_bayer2(vec2 cell) {
	return 2.0 * abs(cell.x - cell.y) + cell.y;
}
void vertex() {
	cam21_distance = length(MODELVIEW_MATRIX[3].xyz);
	float a = TIME * 3.2 + COLOR.a;
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	VERTEX.y += sin(TIME * 2.0 + COLOR.a) * 0.06;
	// A glint that runs over rows of coins like a wave.
	vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(TIME * 2.4 - (spot.x + spot.z) * 0.55 + spot.y * 1.4);
	glint = max(wave - 0.86, 0.0) * 7.0;
}
void fragment() {
	vec2 cell = mod(floor(FRAGCOORD.xy), 4.0);
	float threshold = (4.0 * cam21_bayer2(mod(cell, 2.0)) + cam21_bayer2(floor(cell * 0.5))) / 16.0;
	if (smoothstep(0.9, 1.8, cam21_distance) <= threshold) {
		discard;
	}
	ALBEDO = vec3(1.0, 0.76, 0.14);
	EMISSION = vec3(0.16, 0.10, 0.0);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION += vec3(1.0, 0.86, 0.45) * (glint * 0.55 + edge * edge * 0.35);
	ALBEDO *= coin_brightness;
	EMISSION *= coin_brightness;
	ROUGHNESS = 0.45;
}"

## For the modelled coin: the same spin, colours from the vertices.
const MODEL_COLORS := "
	vec3 color = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		color = pow(color, vec3(2.2));
	}
	ALBEDO = color;
	EMISSION = color * 0.28;"

## The dark spot on the ground under a coin: it shows where the coin hangs. A second surface of the
## coin, moved down by the shader; how far (in SHADOW_REACH) is in the instance's custom data.
const SHADOW_REACH := 8.0
const SHADOW_SHADER := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
varying float seen;
void vertex() {
	VERTEX.y -= INSTANCE_CUSTOM.r * 8.0 - 0.05;
	seen = INSTANCE_CUSTOM.r > 0.99 ? 0.0 : 1.0 - INSTANCE_CUSTOM.r * 0.6;
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.07, 0.06, 0.16);
	ALPHA = (1.0 - smoothstep(0.35, 1.0, d)) * 0.42 * seen;
}"

static var _mesh: ArrayMesh
static var _placed_mesh: ArrayMesh

## Pitch of the last pickup sound.
var pitch := 1.0

var _clock := 0.0  ## game time, stands still during a pause
var _last_pickup := -10.0
var _streak := 0
var _areas: Array[Area3D] = []
var _slots := PackedInt32Array()  ## coin -> its instance in the MultiMesh, -1 when not drawn
var _pulled := {}  ## coin -> speed toward the player
var _places := PackedVector3Array()
var _taken := PackedByteArray()
var _seen_from := Vector3.INF
var _drops := PackedFloat32Array()  ## height above the ground, 1 = SHADOW_REACH or more


## The coin's look, shared by placed coins, loot and the pickup pop.
static func coin_mesh() -> ArrayMesh:
	if _mesh == null:
		var code := SPIN_SHADER
		var model := Parts.model("coin")
		if model:
			# A copy, because the spin material replaces the shared one.
			_mesh = model.duplicate()
			code = code.replace("""
	ALBEDO = vec3(1.0, 0.76, 0.14);
	EMISSION = vec3(0.16, 0.10, 0.0);""", MODEL_COLORS)
		else:
			var tool := SurfaceTool.new()
			tool.append_from(Parts.cylinder(0.34, 0.34, 0.1, 14), 0, Parts.at(Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)))
			_mesh = tool.commit()
		var shader := Shader.new()
		shader.code = code
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_mesh.surface_set_material(0, mat)
	return _mesh


## A coin with its spot, for the placed ones only: loot flies about.
static func _mesh_with_spot() -> ArrayMesh:
	if _placed_mesh == null:
		_placed_mesh = coin_mesh().duplicate()
		var spot := PlaneMesh.new()
		spot.size = Vector2(0.95, 0.95)
		_placed_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, spot.get_mesh_arrays())
		var shader := Shader.new()
		shader.code = SHADOW_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_placed_mesh.surface_set_material(_placed_mesh.get_surface_count() - 1, mat)
	return _placed_mesh


## Once, when the ground is there to be hit: how high each coin hangs.
func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	var space := get_world_3d().direct_space_state
	for i in _places.size():
		var from := to_global(_places[i])
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * SHADOW_REACH, Game.WORLD)
		var hit := space.intersect_ray(query)
		# Only level ground: on a slope the flat spot would cut into it.
		if hit and (hit.normal as Vector3).y > 0.97:
			_drops[i] = from.distance_to(hit.position) / SHADOW_REACH
	_show_near(_seen_from)


## Call once, after the node is in the tree.
func place(positions: PackedVector3Array) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	# The instance colour is white; its alpha carries the start of the turn.
	multimesh.use_colors = true
	multimesh.use_custom_data = true  # red: height above the ground
	multimesh.mesh = _mesh_with_spot()
	multimesh.instance_count = positions.size()
	_places = positions.duplicate()
	_taken.resize(positions.size())
	_drops.resize(positions.size())
	_drops.fill(1.0)
	_slots.resize(positions.size())
	var shape := SphereShape3D.new()
	shape.radius = 0.65
	for i in positions.size():
		var coin: Area3D = CoinScript.new()
		coin.setup(self, i, shape)
		coin.position = positions[i]
		add_child(coin)
		_areas.append(coin)
	# Fixed bounds: the packing must not change what the camera culls.
	var bounds := AABB(positions[0] if not positions.is_empty() else Vector3.ZERO, Vector3.ZERO)
	for pos in positions:
		bounds = bounds.expand(pos)
	custom_aabb = bounds.grow(0.6 + MAGNET_RANGE)
	_show_near(Vector3.INF)
	Game.state_changed.connect(func(_state: int) -> void: _seen_from = Vector3.INF)


func _process(delta: float) -> void:
	_clock += delta
	if Game.is_playing() and is_instance_valid(Game.player):
		_pull_coins(delta)
	var camera := get_viewport().get_camera_3d()
	if camera and not camera.global_position.distance_to(_seen_from) < REFRESH_STEP:
		_show_near(camera.global_position)


## Moves the coins near the player toward it. The pickup zone moves along and collects as usual;
## the picture stays the same instance of the MultiMesh.
func _pull_coins(delta: float) -> void:
	var middle := Game.player.get_global_transform_interpolated().origin + Vector3.UP * 0.55
	var goal := to_local(middle)
	for i in _places.size():
		if _taken[i]:
			continue
		if not _pulled.has(i):
			if _places[i].distance_squared_to(goal) > MAGNET_RANGE * MAGNET_RANGE or not _in_sight(to_global(_places[i]), middle):
				continue
			_pulled[i] = MAGNET_SPEED
			if _slots[i] >= 0:
				multimesh.set_instance_custom_data(_slots[i], Color(1, 0, 0))
		_pulled[i] += MAGNET_ACCEL * delta
		_places[i] = _places[i].move_toward(goal, _pulled[i] * delta)
		if is_instance_valid(_areas[i]):
			_areas[i].position = _places[i]
		if _slots[i] >= 0:
			multimesh.set_instance_transform(_slots[i], Transform3D(Basis.IDENTITY, _places[i]))


func _in_sight(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, Game.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Packs the coins that are left and near `from` into the first instances. INF shows all.
func _show_near(from: Vector3) -> void:
	_seen_from = from
	var count := 0
	var on_title: bool = Game.state == Game.State.TITLE and is_instance_valid(Game.player)
	for i in _places.size():
		var pos := _places[i]
		_slots[i] = -1
		if on_title and to_global(pos).distance_to(Game.player.global_position) < TITLE_CLEAR:
			continue
		if _taken[i] or (from != Vector3.INF and to_global(pos).distance_squared_to(from) > DRAW_RANGE * DRAW_RANGE):
			continue
		multimesh.set_instance_transform(count, Transform3D(Basis.IDENTITY, pos))
		# The turn belongs to the coin, not to the instance it happens to use.
		multimesh.set_instance_color(count, Color(1, 1, 1, i * 0.35))
		multimesh.set_instance_custom_data(count, Color(1.0 if _pulled.has(i) else _drops[i], 0, 0))
		_slots[i] = count
		count += 1
	multimesh.visible_instance_count = count


func on_collected(index: int, pos: Vector3) -> void:
	_taken[index] = 1
	_pulled.erase(index)
	_show_near(_seen_from)
	pickup_effect(pos)


## Sound with a rising pitch for quick pickups, and a small pop.
func pickup_effect(pos: Vector3) -> void:
	var before := _streak
	_streak = mini(_streak + 1, COMBO_NOTES.size() - 1) if _clock - _last_pickup <= COMBO_TIME else 0
	if _streak > before and _streak == COMBO_NOTES.size() - 1:
		Haptics.tap(&"coin_streak")
	_last_pickup = _clock
	pitch = pow(2.0, COMBO_NOTES[_streak] / 12.0)
	Sfx.play(&"coin", pitch)
	Fx.coin(self, pos)
	var pop := MeshInstance3D.new()
	pop.mesh = coin_mesh()
	pop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pop)
	pop.global_position = pos
	var tween := pop.create_tween().set_parallel()
	tween.tween_property(pop, "position", pos + Vector3.UP * 1.1, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(pop, "scale", Vector3.ONE * 0.05, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.chain().tween_callback(pop.queue_free)


static func cam21_fade(distance: float) -> float:
	return smoothstep(0.9, 1.8, distance)
