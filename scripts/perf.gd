extends Node
## Phone performance helper, added by main.gd after the world is built. Two jobs:
## 1. When the game stays below MIN_FPS during play, lower the picture quality one step
##    (never raise it; stop for the session once the player picks a quality by hand; the setting
##    "auto_quality" turns it off).
## 2. Warm-up: the Compatibility renderer compiles a shader the first time it is drawn, so
##    every kind of material of the built world, and those that only appear in the middle
##    of play, is drawn once, far too small to be seen, right in front of the camera.

signal warmed

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Hud := preload("res://scripts/hud.gd")

const MIN_FPS := 40.0
const WINDOW := 4.0  ## seconds of play averaged
const SETTLE := 3.0  ## seconds of play ignored after a load
const STEP_PAUSE := 10.0  ## at least this long between two steps down
const SPIKE := 0.1  ## a frame longer than this counts only when the one before was long too
const STALL := 1.0  ## longer than this is a hidden tab or a load, never a frame rate
const MESSAGE := "Akıcı olsun diye görüntü kalitesi düşürüldü"
## A screen held at 30 FPS (iPhone Low Power Mode, some browsers) gains nothing from a lower
## quality: nearly every frame then takes a thirtieth of a second.
const CAP_FRAME := 1.0 / 30.0
const CAP_MEDIAN := 0.0015  ## the median is this close to it
const CAP_NEAR := 0.003  ## and at least CAP_SHARE of the frames are this close
const CAP_SHARE := 0.85
const CAP_MIN_FPS := 26.0  ## below this average it is slow, capped or not
const WARM_FRAMES := 2
const TINY := 0.001

enum Kind { MESH, MULTIMESH, PARTICLES, LABEL }

## Session-wide: set when the player changes the quality by hand.
static var manual := false
## Materials that the game only makes later are stood in for by these. Kept for good, because a
## shader is thrown away (and compiled again) when its last material goes.
static var _stand_ins: Array[Material] = []

## False lets a test feed frame times itself.
var sample := true
## Give the opening picture its first frame before starting the warm-up pass.
var draw_title_first := false
## Numbers of the last warm-up: things drawn, milliseconds to set up, milliseconds of its frames.
var warm_count := 0
var warm_setup_ms := 0.0
var warm_frames_ms := 0.0

var _played := 0.0
var _sum := 0.0
var _times := PackedFloat32Array()  ## the frames of the window
var _pause_left := 0.0
var _long_before := false
var _last_usec := 0
var _quality := 1
var _auto := true
var _shadows := true
var _lowering := false
## The warm-up under way: its node follows the current camera without belonging to it.
var _holder: Node3D
var _warm_left := 0
var _warm_start := 0


func _ready() -> void:
	name = "Perf"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_quality = int(Game.setting("quality"))
	_auto = bool(Game.setting("auto_quality"))
	_shadows = bool(Game.setting("shadows"))
	Game.settings_changed.connect(_on_settings)
	if draw_title_first and DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_queue_initial_warm_up, CONNECT_ONE_SHOT)
	else:
		_queue_initial_warm_up()


func _queue_initial_warm_up() -> void:
	warm_up.call_deferred()


func _process(_delta: float) -> void:
	# Real time: the hit-stop slows the engine's delta down.
	var now := Time.get_ticks_usec()
	if sample and _last_usec > 0:
		feed((now - _last_usec) * 0.000001)
	_last_usec = now
	# Counted here and not awaited: a scene change may free this node in the middle.
	if _warm_left > 0:
		var camera := get_viewport().get_camera_3d()
		if is_instance_valid(_holder) and camera != null:
			_place_holder(_holder, camera)
		_warm_left -= 1
		if _warm_left == 0:
			_end_warm_up()


func _exit_tree() -> void:
	if RenderingServer.frame_post_draw.is_connected(_queue_initial_warm_up):
		RenderingServer.frame_post_draw.disconnect(_queue_initial_warm_up)
	_warm_left = 0
	if is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null


## One frame that took `seconds`.
func feed(seconds: float) -> void:
	if not Game.is_playing() or get_tree().paused:
		_clear_window()
		return
	if seconds > STALL:
		_long_before = false
		return
	var long := seconds > SPIKE
	var spike := long and not _long_before
	_long_before = long
	_pause_left = maxf(_pause_left - seconds, 0.0)
	if _played < SETTLE:
		_played += seconds
		return
	# The window that leads to the next step ends when the pause does.
	if spike or manual or not _auto or _quality <= 0 or _pause_left > WINDOW:
		return
	_sum += seconds
	_times.append(seconds)
	if _sum < WINDOW or _pause_left > 0.001:
		return
	var fps := _times.size() / _sum
	# With the frame limit of 30 only what is under that limit is slow.
	var slow := fps < (CAP_MIN_FPS if Engine.max_fps == 30 else MIN_FPS) and not (fps >= CAP_MIN_FPS and _is_capped())
	_clear_window()
	if slow:
		_lower()


func _clear_window() -> void:
	_sum = 0.0
	_times.clear()


func _is_capped() -> bool:
	var sorted := _times.duplicate()
	sorted.sort()
	if absf(sorted[sorted.size() / 2] - CAP_FRAME) > CAP_MEDIAN:
		return false
	var near := 0
	for time in sorted:
		if absf(time - CAP_FRAME) <= CAP_NEAR:
			near += 1
	return near >= sorted.size() * CAP_SHARE


func _lower() -> void:
	_lowering = true
	Game.set_setting("quality", _quality - 1)
	_lowering = false
	_pause_left = STEP_PAUSE
	Game.toast.emit(MESSAGE)


func _on_settings() -> void:
	var auto := bool(Game.setting("auto_quality"))
	if auto and not _auto:
		manual = false  # asked for again
	_auto = auto
	var now := int(Game.setting("quality"))
	var shadows := bool(Game.setting("shadows"))
	if now == _quality and shadows == _shadows:
		return
	if now != _quality and not _lowering:
		manual = true
	_quality = now
	_shadows = shadows
	_clear_window()
	# Shadows on or off means other shader versions: compile them now, not one by one later.
	warm_up.call_deferred()


# --- Warm-up -------------------------------------------------------------------------------------

## Draws one of each for WARM_FRAMES frames and frees everything again (then `warmed`).
func warm_up() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if _warm_left > 0 or camera == null:
		return
	var start := Time.get_ticks_usec()
	var holder := Node3D.new()
	holder.name = "WarmUp"
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(holder)
	_holder = holder
	_place_holder(holder, camera)
	warm_count = 0
	var seen := {}
	var quad := QuadMesh.new()
	for node: Node in get_parent().find_children("*", "GeometryInstance3D", true, false):
		_copy(holder, quad, node as GeometryInstance3D, seen)
	_runtime(holder, quad, seen)
	warm_setup_ms = (Time.get_ticks_usec() - start) * 0.001
	_warm_start = Time.get_ticks_usec()
	# _process runs before the frame is drawn: one more than the frames wanted.
	_warm_left = WARM_FRAMES + 1


func _place_holder(holder: Node3D, camera: Camera3D) -> void:
	holder.global_transform = camera.get_camera_transform().translated_local(Vector3(0, 0, -1))


## Explicit level starts replace the world, so they need their own pass.
func refresh_world_warm_up() -> void:
	_warm_left = 0
	if is_instance_valid(_holder):
		_holder.free()
	_holder = null
	warm_up.call_deferred()


func _end_warm_up() -> void:
	warm_frames_ms = (Time.get_ticks_usec() - _warm_start) * 0.001
	if is_instance_valid(_holder):
		_holder.free()
	_holder = null
	Game.boot_warmed()
	warmed.emit()


## Every material a node of the world draws with, hidden and off-screen ones too.
func _copy(holder: Node3D, quad: Mesh, node: GeometryInstance3D, seen: Dictionary) -> void:
	var shadow := node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is Label3D:
		var key := [Kind.LABEL, node.billboard, node.shaded, node.no_depth_test, node.alpha_cut]
		if not seen.has(key):
			seen[key] = true
			var copy: Label3D = node.duplicate(0)
			copy.visible = true
			copy.visibility_range_begin = 0.0
			copy.visibility_range_end = 0.0
			copy.transform = Transform3D(Basis.from_scale(Vector3.ONE * TINY), Vector3.ZERO)
			holder.add_child(copy)
			warm_count += 1
		return
	var kind := Kind.MESH
	var mesh: Mesh = null
	var colors := false
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh:
		kind = Kind.MULTIMESH
		mesh = node.multimesh.mesh
		colors = node.multimesh.use_colors
	elif node is CPUParticles3D:
		kind = Kind.PARTICLES
		mesh = node.mesh
	if mesh == null:
		return
	var list: Array[Material] = []
	if node.material_override:
		list.append(node.material_override)
	else:
		for i in mesh.get_surface_count():
			var own: Material = node.get_surface_override_material(i) if node is MeshInstance3D else null
			list.append(own if own else mesh.surface_get_material(i))
	list.append(node.material_overlay)
	for material in list:
		_draw(holder, quad, material, kind, shadow, seen, colors)


## What is first drawn in the middle of play and so is not in the built world yet.
func _runtime(holder: Node3D, quad: Mesh, seen: Dictionary) -> void:
	if _stand_ins.is_empty():
		# Like the hurt flash and the boss's shock ring, and like the boss's own flash.
		for see_through: bool in [false, true]:
			var flat := StandardMaterial3D.new()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if see_through:
				flat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_stand_ins.append(flat)
		# The scenery of the lowest quality.
		var plain := ShaderMaterial.new()
		plain.shader = Parts.PLAIN_SHADER
		_stand_ins.append(plain)
	for material in _stand_ins:
		_draw(holder, quad, material, Kind.MESH, false, seen)
	if Game.room_flow != null:
		var guest := ShaderMaterial.new()
		guest.shader = load("res://shaders/room_guest.gdshader")
		_draw(holder, quad, guest, Kind.MESH, false, seen)
	# Effects: dust, stars, confetti, +1 (one material), rings (another), the defeat puff.
	_draw(holder, quad, Fx._solid_material(), Kind.PARTICLES, false, seen)
	_draw(holder, quad, Fx._soft_material(), Kind.PARTICLES, false, seen)
	_draw(holder, quad, Parts._puff_mesh().surface_get_material(0), Kind.PARTICLES, false, seen)
	# A collected or dropped coin is a single mesh, not a copy in the MultiMesh.
	_draw(holder, quad, load("res://scripts/things/coin_field.gd").coin_mesh().surface_get_material(0), Kind.MESH, false, seen)
	# When no title was shown, the menus' light on the animal has not been drawn yet.
	if Game.state != Game.State.TITLE and is_instance_valid(Game.player):
		var light := DirectionalLight3D.new()
		light.light_cull_mask = Hud.PREVIEW_LAYER
		light.light_specular = 0.0
		light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		holder.add_child(light)
		for part: MeshInstance3D in Game.player.find_children("*", "MeshInstance3D", true, false):
			if part.mesh and part.mesh.get_surface_count() > 0 and part.name != &"Shadow":
				var copy := _draw(holder, quad, part.mesh.surface_get_material(0), Kind.MESH, false, {})
				if copy:
					copy.layers |= Hud.PREVIEW_LAYER
				break


func _draw(holder: Node3D, quad: Mesh, material: Material, kind: Kind, shadow: bool, seen: Dictionary, colors := false) -> GeometryInstance3D:
	var key := [material, kind, shadow]
	if material == null or seen.has(key):
		return null
	seen[key] = true
	var out: GeometryInstance3D
	match kind:
		Kind.MULTIMESH:
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_colors = colors
			multi.mesh = quad
			multi.instance_count = 1
			multi.set_instance_transform(0, Transform3D.IDENTITY)
			var many := MultiMeshInstance3D.new()
			many.multimesh = multi
			out = many
		Kind.PARTICLES:
			var burst := CPUParticles3D.new()
			burst.mesh = quad
			burst.amount = 1
			burst.gravity = Vector3.ZERO
			burst.local_coords = true
			burst.preprocess = 0.1
			out = burst
		_:
			var single := MeshInstance3D.new()
			single.mesh = quad
			out = single
	out.material_override = material
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.scale = Vector3.ONE * TINY
	holder.add_child(out)
	warm_count += 1
	return out
