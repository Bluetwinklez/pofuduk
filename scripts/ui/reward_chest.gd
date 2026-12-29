extends RefCounted
## A visual reveal of the rewards already recorded when the run ended.

const Anim := preload("res://scripts/ui/ui_anim.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Motion := preload("res://scripts/motion.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")
const MODEL := "res://models/reward_chest.glb"
const PREVIEW := Vector2i(294, 206)
const LID_OPEN := 108.0

var card: PanelContainer
var opened := false
var _lid: Node3D
var _viewport: SubViewport
var _preview: Control
var _rows: VBoxContainer
var _coins_text: Label
var _stars_text: Label
var _empty: Label
var _coins := 0
var _stars := 0
var _angle := 0.0
var _opening: Tween
var _tokens: Node3D


func build(hud: CanvasLayer, parent: Node) -> void:
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var face := ToyBox.plate(ToyBox.Tokens.CREAM, 28)
	face.set_meta(&"cream_card", true)
	card.add_theme_stylebox_override("panel", face)
	parent.add_child(card)
	var column: VBoxContainer = hud._column(card, 2)
	hud._label(column, "Ödül sandığı", 29, Color.WHITE, true)
	_preview = hud._icon(column, Control.new(), Vector2(PREVIEW))
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_preview.draw.connect(_draw_fallback)
	_rows = hud._column(column, 1)
	_rows.custom_minimum_size.y = 64.0
	_coins_text = hud._label(_rows, "", 25)
	_stars_text = hud._label(_rows, "", 25)
	_empty = hud._label(_rows, "Bu turda yeni ödül yok", 25)


func prepare(coins: int, fresh: int) -> void:
	_coins = coins
	_stars = int(fresh & 1 != 0) + int(fresh & 2 != 0) + int(fresh & 4 != 0)
	opened = false
	_rows.modulate.a = 0.0
	_build_preview()
	if is_instance_valid(_tokens):
		_tokens.visible = _coins > 0
	_stop_opening()
	_set_angle(0.0)
	retranslate()


func retranslate() -> void:
	_coins_text.text = Game.tr("Toplanan altın: %d") % _coins
	_stars_text.text = Game.tr("Yeni yıldız: %d") % _stars
	_coins_text.visible = _coins > 0
	_stars_text.visible = _stars > 0
	_empty.visible = _coins == 0 and _stars == 0


func reveal(animate: bool) -> void:
	if opened and animate:
		return
	opened = true
	_stop_opening()
	if not animate or Motion.reduced():
		_set_angle(LID_OPEN)
		_rows.modulate.a = 1.0
		return
	_opening = Anim.tween(card)
	_opening.tween_method(_set_angle, _angle, LID_OPEN, 0.37).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_opening.parallel().tween_property(_rows, "modulate:a", 1.0, 0.24).set_delay(0.13)
	_opening.tween_callback(func() -> void: _opening = null)


func is_opening() -> bool:
	return _opening != null


func cancel_animation() -> void:
	_stop_opening()


func _stop_opening() -> void:
	if _opening:
		_opening.kill()
		_opening = null


func _build_preview() -> void:
	if is_instance_valid(_viewport) or DisplayServer.get_name() == "headless" or not ResourceLoader.exists(MODEL, "PackedScene"):
		return
	var scene := load(MODEL) as PackedScene
	if scene == null:
		return
	_viewport = SubViewport.new()
	_viewport.size = PREVIEW
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_preview.add_child(_viewport)
	var picture := TextureRect.new()
	picture.texture = _viewport.get_texture()
	picture.size = Vector2(PREVIEW)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(picture)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, 145, 0)
	light.light_energy = 1.5
	_viewport.add_child(light)
	var fill := WorldEnvironment.new()
	fill.environment = Environment.new()
	fill.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fill.environment.ambient_light_color = Color("fff0db")
	fill.environment.ambient_light_energy = 0.65
	_viewport.add_child(fill)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 2.64
	camera.position = Vector3(2.15, 3.15, -4.1)
	_viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.97, 0))
	camera.current = true
	var model := scene.instantiate() as Node3D
	_viewport.add_child(model)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.62, 0.59)
	model.add_child(_lid)
	for part: MeshInstance3D in model.find_children("Lid_*", "MeshInstance3D", true, false):
		part.reparent(_lid, true)
	_tokens = Node3D.new()
	model.add_child(_tokens)
	var token := CylinderMesh.new()
	token.top_radius = 0.18
	token.bottom_radius = 0.18
	token.height = 0.07
	token.radial_segments = 10
	token.rings = 0
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc358")
	token.material = gold
	for p: Vector3 in [Vector3(-0.37, 0.33, -0.13), Vector3(0.20, 0.35, -0.08), Vector3(0.02, 0.4, 0.1)]:
		var piece := MeshInstance3D.new()
		piece.position = p
		piece.rotation.z = p.x * 0.7
		piece.mesh = token
		_tokens.add_child(piece)


func _set_angle(angle: float) -> void:
	_angle = angle
	if is_instance_valid(_lid):
		_lid.rotation_degrees.x = angle
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_preview.queue_redraw()


func _draw_fallback() -> void:
	if is_instance_valid(_viewport):
		return
	var item := _preview.get_canvas_item()
	var lifted := _angle / LID_OPEN
	Atlas.box(item, Rect2(56, 155, 182, 23), 13, Color("133639"))
	Atlas.box(item, Rect2(62, 99, 170, 65), 11, Color("e6ad59"))
	Atlas.box(item, Rect2(75, 105, 144, 49), 8, Color("b44e38"))
	Atlas.box(item, Rect2(61, 83, 172, 33), 10, Color("622e35"))
	if _coins > 0 and lifted > 0.4:
		Atlas.icon(_preview, &"coin", Vector2(147, 99), 35.0)
	var lid := Rect2(59, lerpf(61, 29, lifted), 176, lerpf(47, 57, lifted))
	Atlas.box(item, lid, 16, Color("ffc87a"))
	Atlas.box(item, lid.grow(-6), 10, Color("cc6548"))
	Atlas.box(item, Rect2(lid.get_center().x - 14, lid.end.y - 20, 28, 26), 7, Color("3d887e"))
