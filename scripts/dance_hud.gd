extends "res://scripts/play_layer.gd"
## The dances on screen: a small button between the stick and the round buttons that only shows
## while the player stands still for a moment; it opens a row with all dances. The first step takes
## both away. Keyboard: T opens the row, 1 to 6 dance at once. Pad: up opens it and dances, left and
## right choose, down closes it.

const Dances := preload("res://scripts/things/dance_list.gd")
const DanceIcon := preload("res://scripts/ui/dance_icon.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
## Challenges.GROUP, not preloaded from there: the village would compile every trial before Play.
const TRIALS := &"challenges"
const TouchScale := preload("res://scripts/touch_scale.gd")
const Calm := preload("res://scripts/motion.gd")

const WAIT := 1.3  ## seconds of standing still until the button shows
const GAP := 8.0
const LOW := 16.0
const ROOM_GESTURES: Array[String] = ["El salla", "Zıp zıp", "Fırıl fırıl", "Otur dinlen",
	"Göbek dansı", "Yaşasın!", "Göz kırp", "Gülümse"]

var button: Button
var row: Control
var title: Label
var cards: Array[Button] = []
var room_cards: Array[Button] = []
var chosen := 0

var _by_pad := false


class LockMark extends Control:
	func _draw() -> void:
		Atlas.icon(self, &"lock", size * 0.5, minf(size.x, size.y))


func _build() -> void:
	name = "DanceHud"
	button = _button(root, "", toggle)
	button.name = "DanceButton"
	_picture(button, "cheer")
	row = Control.new()
	row.name = "DanceRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	title = _label(row, 26, Tokens.INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var chip := ToyBox.plate(Tokens.PAPER, 20)
	chip.shadow = true
	chip.content_margin_top = 0.0
	chip.content_margin_bottom = 0.0
	title.add_theme_stylebox_override("normal", chip)
	for i in Dances.LIST.size():
		var card := _button(row, "", pick.bind(i))
		_picture(card, Dances.LIST[i].id)
		var lock := LockMark.new()
		lock.name = "Lock"
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(lock)
		lock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		lock.offset_left = -38.0
		lock.offset_top = -40.0
		lock.offset_right = -4.0
		lock.offset_bottom = -6.0
		cards.append(card)
	if Game.room_flow != null:
		_build_emote_wheel()
	button.visible = false
	row.visible = false
	# In the pause nothing here runs any more.
	Game.state_changed.connect(func(state: int) -> void:
		if state != Game.State.PLAYING:
			button.visible = false
			row.visible = false)


func _build_emote_wheel() -> void:
	for i: int in ROOM_GESTURES.size():
		var card := _button(row, "", pick.bind(i))
		card.tooltip_text = ROOM_GESTURES[i]
		if i < Dances.LIST.size():
			_picture(card, Dances.LIST[i].id)
		else:
			var face := _label(card, 31, Color("fff6dc"), true)
			face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			face.text = ";)" if i == 6 else ":)"
		room_cards.append(card)
		card.hide()
	Game.net.state_changed.connect(_room_state_changed)


func _room_state_changed(_state: int) -> void:
	# A scene on its way out still hears the client until it is freed.
	if not is_inside_tree():
		return
	row.hide()
	_refresh()
	_lay_out()


func _picture(parent: Control, id: String) -> void:
	var picture := DanceIcon.new(id)
	picture.name = "Picture"
	parent.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)


## The dances of the animal the player steers now, or null.
func _moves() -> RefCounted:
	var model: Variant = Game.player.get(&"_model") if is_instance_valid(Game.player) else null
	return model.get(&"moves") if model is Node3D else null


func _process(_delta: float) -> void:
	var moves := _moves()
	var ready: bool = moves != null and Game.is_playing() and moves.rest >= WAIT and not _taken()
	if button.visible != ready:
		button.visible = ready
		if ready:
			Calm.fade(button, 0.0, 0.25)
	if row.visible and not ready:
		row.visible = false


## Something else stands in the place: a card of the village, a challenge, an offer of help.
func _taken() -> bool:
	if Game.room_active and is_instance_valid(hud.room_view) and hud.room_view.travel.visible:
		return true
	if hud.gate_card.visible:
		return true
	var trials := get_tree().get_first_node_in_group(TRIALS)
	if trials != null and trials.running >= 0:
		return true
	for other in get_parent().get_children():
		if other.name == &"ChallengeHud" and other.panel.visible:
			return true
	return Game.assist_offer() != ""


func toggle() -> void:
	if not button.visible:
		return
	row.visible = not row.visible
	Sfx.play(&"ui_open" if row.visible else &"ui_close")
	if row.visible:
		_refresh()
		_lay_out()
		Calm.fade(row, 0.0, 0.15)


func pick(index: int) -> void:
	if not button.visible:
		return
	if Game.room_active:
		if row.visible and index in range(ROOM_GESTURES.size()) and Game.net.send_emote(index):
			if index < Dances.LIST.size() and is_instance_valid(Game.player):
				Game.player._model.perform(Dances.LIST[index].id)
			row.hide()
			Sfx.play(&"friend", 1.3, -9.0)
		return
	chosen = index
	var id: String = Dances.LIST[index].id
	if not Dances.owned(id):
		Sfx.play(&"click", 0.8)
		Game.toast.emit("Çıkartma albümünden kazanılır")
		_refresh()
		return
	if Game.player._model.perform(id):
		row.visible = false
		Sfx.play(&"friend", 1.3, -9.0)


func _refresh() -> void:
	if not room_cards.is_empty():
		_refresh_emote_wheel()
		if Game.room_active:
			return
	for i in cards.size():
		var owned: bool = Dances.owned(Dances.LIST[i].id)
		cards[i].get_node("Lock").visible = not owned
		cards[i].get_node("Picture").locked = not owned
		cards[i].get_node("Picture").queue_redraw()
		cards[i].theme_type_variation = &"Primary" if _by_pad and i == chosen else &""
	title.text = Dances.LIST[chosen].name if _by_pad else "Bir dans seç"
	_place_title(Vector2(row.size.x * 0.5, title.position.y + title.size.y * 0.5))


func _refresh_emote_wheel() -> void:
	for card: Button in cards:
		card.visible = not Game.room_active
	for i: int in room_cards.size():
		room_cards[i].visible = Game.room_active
		room_cards[i].theme_type_variation = &"Primary" if _by_pad and i == chosen else &""
	if Game.room_active:
		title.text = ROOM_GESTURES[chosen] if _by_pad else "Bir hareket seç"
	else:
		chosen = mini(chosen, cards.size() - 1)


func _lay_out() -> void:
	var span := free_span()
	var least := 44.0 * TouchScale.units_per_point(get_viewport()) / root.scale.x
	var side := maxf(80.0, least)
	button.custom_minimum_size = Vector2(side, side)
	button.size = Vector2(side, side)
	button.position = Vector2((span.x + span.y - side) * 0.5, root.size.y - LOW - side)
	if Game.room_active:
		_lay_emote_wheel(maxf(76.0, least))
		return
	var count := cards.size()
	var bottom := button.position.y - 14.0
	var middle := (span.x + span.y) * 0.5
	var width := minf(116.0, (span.y - span.x - GAP * (count + 1)) / count)
	if width < maxf(84.0, least):
		# No room between the stick and the buttons: a row above them.
		width = clampf((root.size.x - 40.0 - GAP * (count - 1)) / count, least, 116.0)
		bottom = minf(bottom, hud.touch.buttons_top() - 16.0)
		middle = root.size.x * 0.5
	var whole := width * count + GAP * (count - 1)
	row.position = Vector2(clampf(middle - whole * 0.5, 0.0, maxf(root.size.x - whole, 0.0)), bottom - width - 40.0)
	row.size = Vector2(whole, width + 40.0)
	_place_title(Vector2(whole * 0.5, 16.0))
	for i in count:
		cards[i].custom_minimum_size = Vector2(width, width)
		cards[i].size = Vector2(width, width)
		cards[i].position = Vector2(i * (width + GAP), 40.0)


## The chip is as wide as its words.
func _place_title(middle: Vector2) -> void:
	title.reset_size()
	title.position = middle - title.size * 0.5


func _lay_emote_wheel(side: float) -> void:
	# Wide enough that the line in the middle stays clear of the buttons left and right of it.
	var radius := side * 2.1
	var whole := radius * 2.0 + side
	var centre := Vector2(root.size.x * 0.5, root.size.y * 0.51)
	row.position = centre - Vector2.ONE * whole * 0.5
	row.size = Vector2.ONE * whole
	_place_title(Vector2.ONE * whole * 0.5)
	for i: int in room_cards.size():
		var card: Button = room_cards[i]
		card.size = Vector2.ONE * side
		card.position = Vector2.ONE * radius + Vector2.from_angle(i * TAU / 8.0 - PI * 0.5) * radius


func _input(event: InputEvent) -> void:
	if button.is_visible_in_tree() and _shortcut(event):
		get_viewport().set_input_as_handled()
		return
	super(event)


func _shortcut(event: InputEvent) -> bool:
	var count := room_cards.size() if Game.room_active else cards.size()
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key == KEY_T:
			_by_pad = false
			toggle()
			return true
		if key >= KEY_1 and key < KEY_1 + count and (row.visible or not Game.room_active):
			pick(key - KEY_1)
			return true
	elif event is InputEventJoypadButton and event.pressed:
		_by_pad = true
		match event.button_index:
			JOY_BUTTON_DPAD_UP:
				if row.visible:
					pick(chosen)
				else:
					toggle()
				return true
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
				if row.visible:
					chosen = posmod(chosen + (1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1), count)
					_refresh()
					return true
			JOY_BUTTON_DPAD_DOWN:
				if row.visible:
					toggle()
					return true
	return false
