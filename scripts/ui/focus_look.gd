extends StyleBox
## The one mark of the chosen button, for all menus: a soft glow without a line, seen only by who
## steers with a pad or with keys. A finger or the mouse takes it away again (hud.gd).

static var shown := false

var glow := StyleBoxFlat.new()


static func make(radius: int) -> StyleBox:
	var out: StyleBox = new()
	out.glow.draw_center = false
	out.glow.set_corner_radius_all(radius)
	out.glow.shadow_color = Color(1.0, 0.64, 0.06, 0.95)
	out.glow.shadow_size = 16
	return out


func _draw(item: RID, rect: Rect2) -> void:
	if shown:
		glow.draw(item, rect)


## What a press says about how the menu is steered: true for pad and keys, false for touch and
## mouse, null for anything else.
static func told_by(event: InputEvent) -> Variant:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		return false if event.is_pressed() else null
	if event is InputEventJoypadButton:
		return true if event.is_pressed() else null
	if event is InputEventJoypadMotion:
		return true if absf(event.axis_value) > 0.5 else null
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_focus_next", &"ui_focus_prev"]:
		if event.is_action_pressed(action):
			return true
	return null
