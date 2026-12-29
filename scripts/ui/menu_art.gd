extends RefCounted
## The island portraits, the logo and the surfaces of the title, on the tokens of the other menus.

const ISLANDS := {
	"meadow": preload("res://textures/title/island_meadow.png"),
	"snow": preload("res://textures/title/island_snow.png"),
	"forest": preload("res://textures/title/island_forest.png"),
	"desert": preload("res://textures/title/island_desert.png"),
	"sky": preload("res://textures/title/island_sky.png"),
	"lantern": preload("res://textures/title/island_lantern.png"),
	"cave": preload("res://textures/title/island_cave.png"),
	"palm": preload("res://textures/title/island_palm.png"),
}
const EMBLEM := preload("res://textures/title/logo_emblem.png")
const FocusLook := preload("res://scripts/ui/focus_look.gd")
const SoftBox := preload("res://scripts/ui/soft_box.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const ToyBox := preload("res://scripts/ui/toy_box.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")
const INK := Tokens.INK
## The least a finger gets of a card of the title, in units of the menus.
const CARD_AREA := 16000.0


static func picture(parent: Control, texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = texture
	parent.add_child(art)
	return art


static func plate(face: Color, radius := Tokens.RADIUS_PAPER) -> StyleBox:
	var style: StyleBox = SoftBox.new()
	style.bg_color = face
	style.radius = radius
	style.set_content_margin_all(4)
	return style


## The faces of a button that is pressed: a flat token on its darker underside, as in the other
## menus. `inset` leaves the finger a larger place than is painted.
static func token(button: Button, face: Color, inset := 0.0, round_by := Tokens.RADIUS_TOKEN,
		side_margin := 12.0) -> void:
	var looks := {"normal": [face, 0.0], "hover": [face.lightened(0.035), 0.0], "pressed": [face.darkened(0.08), 3.0],
		"hover_pressed": [face.darkened(0.08), 3.0], "disabled": [Tokens.DISABLED, 0.0]}
	for state: String in looks:
		var style := ToyBox.key(looks[state][0], Tokens.THICKNESS, looks[state][1], side_margin)
		style.radius = round_by
		style.inset = inset
		style.shadow = true
		button.add_theme_stylebox_override(state, style)
	var ink := Color.WHITE if face == Tokens.INK_BLUE else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", Tokens.DISABLED_INK)
	button.add_theme_stylebox_override("focus", FocusLook.make(int(minf(round_by, 34.0)) + 2))


## A card of the title: the drawing above on its round token, the name below on cream.
static func card(button: Button, icon_name: StringName) -> void:
	button.set_meta("touch_area", CARD_AREA)
	button.icon = Atlas.piece(icon_name)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	# The picture takes what the name leaves of the card, and does not make the card taller.
	button.expand_icon = true
	button.add_theme_constant_override("h_separation", 2)
	token(button, Tokens.CREAM, 0.0, Tokens.RADIUS_TOKEN, 6.0)
	# The drawings keep their own colours on cream.
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color",
			"icon_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)


## Fit the translated string before the container gets a chance to grow.
static func fit(control: Control, text: String, width: float, largest: int) -> void:
	var font := control.get_theme_font("font")
	var pixels := largest
	var shown := control.atr(text)
	while pixels > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > width:
		pixels -= 1
	control.add_theme_font_size_override("font_size", pixels)


static func place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
