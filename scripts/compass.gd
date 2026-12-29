extends "res://scripts/play_layer.gd"
## Treasure compass: an arrow round the animal to what is still missing in a level, so that the last
## coin is not a long search. In this order: the nearest hidden treasure that was never found, then
## the nearest friend in a cage, then the nearest coin.
##
## It spoils no first visit: the button is only there once the level was finished before, or after
## ten minutes in it. Off until the player presses it; the choice is in the save ("compass").
## Things behind a closed gate or a boss that still stands are left out: nobody can get there yet.
## Treasures are remembered for good; friends and coins are there again in every run, as always.

const Pointer := preload("res://scripts/pointer.gd")
const Challenges := preload("res://scripts/things/challenges.gd")
const TreasureScript := preload("res://scripts/things/treasure.gd")
const CageScript := preload("res://scripts/things/cage.gd")
const CoinFieldScript := preload("res://scripts/things/coin_field.gd")
const GateScript := preload("res://scripts/things/gate.gd")
const BossScript := preload("res://scripts/things/boss.gd")
const TouchScale := preload("res://scripts/touch_scale.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

const LONG_TIME := 600.0  ## seconds in a level after which it helps on the first visit too
const LOOK_EVERY := 0.25
const TOP := 128.0  ## under the row of the treasures
const SIDE := 60.0

var button: Button
var pointer: Control
var level: Node3D

var _treasures: Array[Node] = []
var _cages: Array[Node] = []
var _fields: Array[Node] = []
var _walls: Array[Node] = []  ## gates and the boss
var _way: Array[Vector3] = []
var _wait := 0.0
var _found := false  ## something was missing at the last look


class Needle extends Control:
	## On: the needle stands in a cream dial. Off: a pale needle on the token alone.
	func _draw() -> void:
		var middle := size * 0.5 - Vector2(0, 3)
		var on := bool(Game.save.compass)
		var mesh := FlatMesh.new()
		if on:
			mesh.add(FlatMesh.disc(middle, 26.0, 32), Color("fff6dc"))
		for part: Array in [[-1.0, Tokens.CORAL if on else Color("fff6dc")], [1.0, Tokens.INK_BLUE if on else Color("b79c66")]]:
			var tip: Vector2 = middle + Vector2(9.0, -18.0) * -float(part[0])
			mesh.add(PackedVector2Array([tip, middle + Vector2(7.0, 4.0), middle - Vector2(7.0, 4.0)]), part[1])
		mesh.draw(self)


func _build() -> void:
	name = "Compass"
	pointer = Pointer.new()
	root.add_child(pointer)
	button = _button(root, "", toggle)
	button.theme_type_variation = &"Token"
	var needle := Needle.new()
	needle.name = "Needle"
	needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(needle)
	needle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.visible = false
	Game.state_changed.connect(_on_state_changed)


## Called once by main.gd.
func follow(the_level: Node3D) -> void:
	level = the_level
	_collect(level)
	for stop: Array in (level.get_script() as Script).main_path():
		_way.append(stop[0])
	_look()


func _collect(node: Node) -> void:
	for child in node.get_children():
		match child.get_script():
			null: pass
			TreasureScript: _treasures.append(child)
			CageScript: _cages.append(child)
			CoinFieldScript: _fields.append(child)
			GateScript, BossScript: _walls.append(child)
		_collect(child)


func unlocked() -> bool:
	return Game.everything_open or bool(Game.level_record().done) or Game.time >= LONG_TIME


func toggle() -> void:
	Game.save.compass = not Game.save.compass
	Game._save()
	Sfx.play(&"switch_on" if Game.save.compass else &"switch_off")
	_look()
	if Game.save.compass and not _found:
		Game.toast.emit("Hepsini buldun!")


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and level != null:
		_wait = LOOK_EVERY
		_look()


func _on_state_changed(_state: int) -> void:
	_look()


func _challenge_runs() -> bool:
	var node := get_tree().get_first_node_in_group(Challenges.GROUP) if is_inside_tree() else null
	return node != null and node.running >= 0


func _look() -> void:
	if level == null:
		return
	button.visible = Game.is_playing() and unlocked()
	button.get_node("Needle").queue_redraw()
	pointer.target = Vector3.INF
	if not button.visible or not is_instance_valid(Game.player):
		return
	var next := missing()
	_found = not next.is_empty()
	if _found and Game.save.compass and not _challenge_runs():
		pointer.icon = next[0]
		pointer.target = next[1]


## What is missing now: [kind, place], empty when nothing is or the rest cannot be reached yet.
func missing() -> Array:
	var from := Game.player.global_position
	var open := _open_way()
	var places: Array[Vector3] = []
	for node in _treasures:
		if not Game.brave and is_instance_valid(node) and not Game.has_treasure(Game.level_id(), node.index):
			places.append(node.global_position + Vector3.UP * 0.5)
	var best := _nearest(places, from, open)
	if best.is_finite():
		return ["treasure", best]
	places.clear()
	for node in _cages:
		if is_instance_valid(node) and not node.is_queued_for_deletion() and not node.broken:
			places.append(node.global_position + Vector3.UP * 0.5)
	best = _nearest(places, from, open)
	if best.is_finite():
		return ["friend", best]
	places.clear()
	for node in _fields:
		for i in node._places.size():
			if not node._taken[i]:
				places.append(node.to_global(node._places[i]))
	best = _nearest(places, from, open)
	return ["coin", best] if best.is_finite() else []


## Stop of the main way up to which everything can be reached: before the first gate that is closed
## and the boss that is not beaten.
func _open_way() -> int:
	var last := _way.size()
	for wall in _walls:
		if not is_instance_valid(wall):
			continue
		var closed: bool = not wall.opened if wall.get_script() == GateScript else wall.state != BossScript.State.BEATEN
		if closed:
			last = mini(last, _stop_near(wall.global_position))
	return last


func _stop_near(place: Vector3) -> int:
	var best := 0
	for i in _way.size():
		if _way[i].distance_squared_to(place) < _way[best].distance_squared_to(place):
			best = i
	return best


func _nearest(places: Array[Vector3], from: Vector3, open: int) -> Vector3:
	var best := Vector3.INF
	for place in places:
		if (best == Vector3.INF or place.distance_squared_to(from) < best.distance_squared_to(from)) \
				and (open >= _way.size() or _stop_near(place) <= open):
			best = place
	return best


func _lay_out() -> void:
	var side := maxf(76.0, 44.0 * TouchScale.units_per_point(get_viewport()) / root.scale.x)
	button.custom_minimum_size = Vector2(side, side)
	button.size = Vector2(side, side)
	button.position = Vector2(SIDE - 6.0, TOP)


func _input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C
	pressed = pressed or event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_STICK
	if pressed and button.is_visible_in_tree():
		get_viewport().set_input_as_handled()
		toggle()
		return
	super(event)
