extends Control
## The photo mode, opened from the pause menu. The game stays paused: nothing of the level moves,
## no clock runs. A camera of its own (photo_camera.gd) circles round the animal, the animal shows
## a moment of a dance, and photo_looks.gd lies over the picture. "Çek" hides every control for one
## frame and keeps that frame (photo_store.gd). Leaving puts everything back as it was.

const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const Anim := preload("res://scripts/ui/ui_anim.gd")
const Calm := preload("res://scripts/motion.gd")
const Cutout := preload("res://scripts/cutout.gd")
const DanceIcon := preload("res://scripts/ui/dance_icon.gd")
const Dances := preload("res://scripts/things/dance_list.gd")
const Looks := preload("res://scripts/ui/photo_looks.gd")
const PhotoCamera := preload("res://scripts/photo_camera.gd")
const SegmentBar := preload("res://scripts/ui/segment_bar.gd")
const Silhouette := preload("res://scripts/silhouette.gd")
const Store := preload("res://scripts/photo_store.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")

const CARD := 84.0
const GAP := 8.0
const SPIN := 5.2  ## radians for a drag across the height of the screen
const ZOOM_STEP := 0.82
const RAISE_STEP := 0.2
const STICK_SPIN := 2.2  ## radians a second
const DEEPEST := 3.0  ## ground further below than this counts as a fall into nothing

var back_button: Button
var pages_button: Button
var shoot_button: Button
var near_button: Button
var far_button: Button
var up_button: Button
var down_button: Button
var look_button: Button
var pose_tab: Button
var mood_tab: Button
var pose_cards: Array[Button] = []
var mood_cards: Array[Button] = []
var looks: Looks

var camera: PhotoCamera
var pose := ""
var moment := 0
var mood := ""
var looking := true
var busy := false  ## a picture is being taken

var _hud: CanvasLayer
var _controls: Control
var _bar: SegmentBar
var _pose_row: Control
var _mood_row: Control
var _tools: Control
var _old_camera: Camera3D
var _hidden: Array[Node] = []
var _fingers := {}  ## finger -> where it is
var _flash: ColorRect


## A small animal for the pose "as it is", or a sample of a look.
class LookSample extends Control:
	func _draw() -> void:
		Atlas.icon(self, &"picture", size * 0.5, minf(size.x, size.y) * 0.9)


func build(hud: CanvasLayer) -> void:
	_hud = hud
	name = "PhotoView"
	hud._full(self, hud.root)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	looks = Looks.new()
	add_child(looks)
	looks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud._edge_to_edge.append(looks)
	_controls = hud._full(Control.new(), self)
	back_button = hud._button(_controls, "Geri", Vector2(170, 84), hud.close_overlay)
	hud._set_icon(back_button, &"back", 36)
	pages_button = hud._button(_controls, "Fotoğraflarım", Vector2(270, 84), func() -> void: hud.open_photos("photo"))
	hud._set_icon(pages_button, &"picture", 38)
	for button: Button in [back_button, pages_button]:
		button.add_theme_font_size_override("font_size", 27)

	_tools = hud._full(Control.new(), _controls)
	near_button = _tool(&"plus", func() -> void: camera.zoom(ZOOM_STEP))
	far_button = _tool(&"minus", func() -> void: camera.zoom(1.0 / ZOOM_STEP))
	up_button = _tool(&"up", func() -> void: camera.raise(RAISE_STEP))
	down_button = _tool(&"down", func() -> void: camera.raise(-RAISE_STEP))
	shoot_button = hud._button(_controls, "Çek", Vector2(236, 118), take)
	hud._set_icon(shoot_button, &"camera", 54)
	hud._make_primary(shoot_button)
	shoot_button.add_theme_font_size_override("font_size", 44)

	_bar = SegmentBar.new(_controls, &"Primary", &"")
	_bar.box.name = "Tabs"
	pose_tab = hud._button(_bar.box, "Duruş", Vector2(168, 72), func() -> void: _show_row(0))
	mood_tab = hud._button(_bar.box, "Renk", Vector2(168, 72), func() -> void: _show_row(1))
	for tab: Button in [pose_tab, mood_tab]:
		tab.add_theme_font_size_override("font_size", 27)
		SegmentBar.strip(tab)
	look_button = hud._button(_controls, "Bana bak", Vector2(236, 72), _toggle_look)
	look_button.add_theme_font_size_override("font_size", 27)
	hud._set_icon(look_button, &"eye", 36)

	_pose_row = hud._full(Control.new(), _controls)
	_mood_row = hud._full(Control.new(), _controls)
	var ids: Array[String] = [""]
	for dance in Dances.LIST:
		ids.append(dance.id)
	for id in ids:
		var card: Button = hud._button(_pose_row, "", Vector2(CARD, CARD), choose_pose.bind(id))
		var picture: Control = DanceIcon.new(id)
		picture.name = "Picture"
		_fill(card, picture, 7.0)
		if id != "":
			var lock: Control = hud.LockIcon.new()
			lock.name = "Lock"
			_fill(card, lock, 0.0)
			lock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			lock.offset_left = -40.0
			lock.offset_top = -44.0
		pose_cards.append(card)
	for entry in Looks.LIST:
		var card: Button = hud._button(_mood_row, "", Vector2(CARD, CARD), choose_mood.bind(entry.id))
		var sample := LookSample.new()
		_fill(card, sample, 12.0)
		var over := Looks.new()
		over.set_look(entry.id)
		sample.add_child(over)
		over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mood_cards.append(card)
	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.modulate.a = 0.0
	hud._full(_flash, self)
	hud._edge_to_edge.append(_flash)
	resized.connect(_lay_out)
	_show_row(0)


func _fill(card: Control, inner: Control, margin: float) -> void:
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inner)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(margin))


## A square button with a plain sign.
func _tool(sign_name: StringName, action: Callable) -> Button:
	var button: Button = _hud._button(_tools, "", Vector2(CARD, CARD), action)
	button.draw.connect(_draw_sign.bind(button, sign_name))
	return button


func _draw_sign(button: Button, sign_name: StringName) -> void:
	var middle := button.size * 0.5 - Vector2(0, 3)
	var cream: Color = DanceIcon.CREAM
	if sign_name == &"up" or sign_name == &"down":
		var turn := -1.0 if sign_name == &"up" else 1.0
		button.draw_colored_polygon(PackedVector2Array([middle + Vector2(-19, -11 * turn), middle + Vector2(19, -11 * turn), middle + Vector2(0, 15 * turn)]), cream)
		return
	button.draw_rect(Rect2(middle - Vector2(17, 4), Vector2(34, 8)), cream)
	if sign_name == &"plus":
		button.draw_rect(Rect2(middle - Vector2(4, 17), Vector2(8, 34)), cream)


# --- Open and close ---

## Why there is no photo now, in plain words; "" = everything is fine.
static func refusal() -> String:
	var player: Variant = Game.player
	if not is_instance_valid(player) or not player.is_inside_tree() or Game.state != Game.State.PAUSED:
		return "Şimdi olmaz"
	if player.is_invulnerable() or int(player.move) == player.Move.HURT:
		return "Önce biraz toparlan"
	if not player.is_on_floor():
		var ground: Dictionary = player.ground_below()
		if ground.is_empty() or ground.height > DEEPEST:
			return "Önce yere in"
	return ""


## The animal stands on its feet, so it can take a pose.
func can_pose() -> bool:
	return is_instance_valid(Game.player) and Game.player.is_on_floor() and int(Game.player.move) == Game.player.Move.NORMAL


func set_open(open: bool) -> void:
	if open == visible:
		return
	visible = open
	set_process(open)
	_fingers.clear()
	if open:
		_enter()
	else:
		_leave()


## The page with the pictures lies over it.
func set_covered(covered: bool) -> void:
	_controls.visible = not covered


func _enter() -> void:
	pose = ""
	moment = 0
	_old_camera = get_viewport().get_camera_3d()
	camera = PhotoCamera.new()
	camera.name = "PhotoCamera"
	Game.player.get_parent().add_child(camera)
	camera.begin(Game.player, _old_camera)
	camera.make_current()
	Cutout.set_aside(true)
	_hidden.assign([_hud.top_bar] if _hud.top_bar.visible else [])
	for layer in _hud.get_parent().find_children("*", "CanvasLayer", true, false):
		if layer != _hud and layer.visible:
			_hidden.append(layer)
	# The shape seen through walls does not know the poses.
	for shape in Game.player.find_children(Silhouette.NODE_NAME, "", true, false):
		if shape.visible:
			_hidden.append(shape)
	for node in _hidden:
		node.visible = false
	_controls.visible = true
	looks.set_look(mood)
	_show_row(0)
	_refresh()
	_lay_out()
	_pose_now()


func _leave() -> void:
	busy = false
	var moves := _moves()
	if moves:
		moves.hide_still()
	for node: Variant in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()
	if is_instance_valid(_old_camera) and _old_camera.is_inside_tree():
		_old_camera.make_current()
	if is_instance_valid(camera):
		camera.queue_free()
	camera = null
	_flash.modulate.a = 0.0
	Cutout.set_aside(false)


func _moves() -> RefCounted:
	if not is_instance_valid(Game.player):
		return null
	var model: Variant = Game.player.get(&"_model")
	return model.get(&"moves") if is_instance_valid(model) else null


# --- Choices ---

func _show_row(index: int) -> void:
	_pose_row.visible = index == 0
	_mood_row.visible = index == 1
	_bar.choose(index)


## The same card again shows another moment of the dance.
func choose_pose(id: String) -> void:
	if id != "" and not Dances.owned(id):
		Game.toast.emit("Çıkartma albümünden kazanılır")
		Anim.shake(pose_cards[_index_of(id)])
		return
	if id != "" and not can_pose():
		Game.toast.emit("Önce yere in")
		return
	moment = moment + 1 if id == pose else 0
	pose = id
	_pose_now()
	_refresh()


func choose_mood(id: String) -> void:
	mood = id
	looks.set_look(id)
	_refresh()


func _toggle_look() -> void:
	looking = not looking
	_pose_now()
	_refresh()


func _index_of(id: String) -> int:
	for i in Dances.LIST.size():
		if Dances.LIST[i].id == id:
			return i + 1
	return 0


func _pose_now() -> void:
	var moves := _moves()
	if moves and is_instance_valid(camera):
		moves.show_still(pose, moment, looking, camera.global_position, can_pose())


func _refresh() -> void:
	var stands := can_pose()
	for i in pose_cards.size():
		var id: String = "" if i == 0 else Dances.LIST[i - 1].id
		var free: bool = i == 0 or (Dances.owned(id) and stands)
		pose_cards[i].theme_type_variation = &"Primary" if id == pose else &""
		var picture: Control = pose_cards[i].get_node("Picture")
		picture.locked = not free
		picture.queue_redraw()
		if i > 0:
			pose_cards[i].get_node("Lock").visible = not Dances.owned(id)
	for i in mood_cards.size():
		mood_cards[i].theme_type_variation = &"Primary" if Looks.LIST[i].id == mood else &""
	look_button.theme_type_variation = &"Primary" if looking else &""


# --- Layout ---

func _lay_out() -> void:
	if _controls == null:
		return
	var room := size
	var side: float = _hud.SIDE
	var margin: float = _hud.MARGIN
	var upright := room.y > room.x
	if is_instance_valid(camera):
		camera.fit(upright)
	for button: Button in [back_button, pages_button, shoot_button, look_button]:
		button.size = button.get_combined_minimum_size()
	back_button.position = Vector2(side, margin)
	pages_button.position = Vector2(room.x - side - pages_button.size.x, margin)
	var low := room.y - margin
	shoot_button.position = Vector2(room.x - side - shoot_button.size.x, low - shoot_button.size.y)
	if upright:
		shoot_button.position = Vector2((room.x - shoot_button.size.x) * 0.5, low - shoot_button.size.y)
		low = shoot_button.position.y - 16.0
	var count := pose_cards.size()
	var card := minf(CARD, (room.x - 2.0 * side - (0.0 if upright else shoot_button.size.x + 24.0) - GAP * (count - 1)) / count)
	var from := side if not upright else (room.x - card * count - GAP * (count - 1)) * 0.5
	for row: Array[Button] in [pose_cards, mood_cards]:
		for i in row.size():
			row[i].custom_minimum_size = Vector2(card, card)
			row[i].size = Vector2(card, card)
			row[i].position = Vector2(from + i * (card + GAP), low - card)
	var bar := _bar.box.get_combined_minimum_size()
	_bar.box.size = bar
	_bar.box.position = Vector2(from, low - card - 14.0 - bar.y)
	look_button.position = Vector2(from + bar.x + 14.0, _bar.box.position.y)
	var tools: Array[Button] = [near_button, far_button, up_button, down_button]
	var top := margin + pages_button.size.y + 26.0
	for i in 4:
		tools[i].size = Vector2(CARD, CARD)
		@warning_ignore("integer_division")
		tools[i].position = Vector2(room.x - side - CARD * (2 - i / 2) - (GAP + 2.0) * (1 - i / 2), top + (i % 2) * (CARD + GAP + 2.0))


# --- Camera ---

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_fingers[event.index] = get_global_transform() * event.position
	elif event is InputEventMouseButton and event.pressed and is_instance_valid(camera):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom(0.93)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom(1.0 / 0.93)


## A finger that began on the picture keeps it, wherever it goes.
func _input(event: InputEvent) -> void:
	if not visible or _fingers.is_empty():
		return
	if event is InputEventScreenTouch and not event.pressed:
		_fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index) and is_instance_valid(camera):
		var span := _span()
		_fingers[event.index] = event.position
		if _fingers.size() == 1:
			camera.turn(event.relative * SPIN / get_viewport_rect().size.y)
		elif span > 20.0:
			camera.zoom(span / maxf(_span(), 20.0))
		_pose_now()


## Room between the first two fingers.
func _span() -> float:
	var all := _fingers.values()
	return (all[0] as Vector2).distance_to(all[1]) if all.size() > 1 else 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	for pad in Input.get_connected_joypads():
		var tilt := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if tilt.length() > 0.2:
			camera.turn(tilt * STICK_SPIN * delta)
			_pose_now()


# --- The picture ---

func take() -> void:
	if busy or not visible:
		return
	busy = true
	_fingers.clear()
	_controls.visible = false
	var model: Node3D = Game.player.get(&"_model") if is_instance_valid(Game.player) else null
	if is_instance_valid(model):
		model.call(&"set_camera_wink", true)
	# Whatever else of the HUD is still on screen, a toast above all.
	var others: Array[Node] = []
	for child in _hud.root.get_children():
		if child != self and child is CanvasItem and child.visible:
			others.append(child)
			child.visible = false
	var image: Image = null
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		image = Image.create(320, 180, false, Image.FORMAT_RGB8)
		image.fill(Color("7ed0ff"))
	else:
		for i in 2:
			await RenderingServer.frame_post_draw
		if visible:
			image = get_viewport().get_texture().get_image()
	if is_instance_valid(model):
		model.call(&"set_camera_wink", false)
	for child in others:
		if is_instance_valid(child):
			child.visible = true
	_controls.visible = true
	if not visible:
		busy = false
		return
	var number := Store.keep(image)
	image = null
	busy = false
	if number == 0:
		Game.toast.emit("Fotoğraf kaydedilemedi")
		return
	Sfx.play(&"click", 1.7)
	_flash.modulate.a = 0.25 if Calm.reduced() else 0.8
	Anim.tween(_flash).tween_property(_flash, "modulate:a", 0.0, 0.35)
	Game.photo_taken.emit()
	_hud.open_photos("photo", number)
