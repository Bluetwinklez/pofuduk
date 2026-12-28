extends RefCounted
## Shared portraits and the painted surfaces of the title.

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
const ICONS := {
	"coin": preload("res://textures/title/icon_coin.png"),
	"star": preload("res://textures/title/icon_star.png"),
	"acorn": preload("res://textures/title/icon_acorn.png"),
	"brave": preload("res://textures/title/icon_brave.png"),
	"outfits": preload("res://textures/title/icon_outfits.png"),
	"album": preload("res://textures/title/icon_album.png"),
	"help": preload("res://textures/title/icon_help.png"),
	"settings": preload("res://textures/title/icon_settings.png"),
	"map": preload("res://textures/title/icon_map.png"),
	"together": preload("res://textures/title/icon_together.png"),
}
const EMBLEM := preload("res://textures/title/logo_emblem.png")
const RIBBON := preload("res://textures/title/ribbon.png")
const PLAY := preload("res://textures/title/play_plate.png")
const FocusLook := preload("res://scripts/ui/focus_look.gd")
const SoftBox := preload("res://scripts/ui/soft_box.gd")
const Atlas := preload("res://scripts/ui/ui_atlas.gd")
const INK := Color("222d49")
const BLUE := Color("2b6cb0")
const GOLD := Color("ffcb51")
## The least a finger gets of a card of the title, in units of the menus.
const CARD_AREA := 16000.0
const MILK := Color("fffaf2")


static func picture(parent: Control, texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = texture
	parent.add_child(art)
	return art


static func icon(name: String) -> AtlasTexture:
	var key := StringName("title_" + name)
	if not Atlas.has(key):
		var all := {}
		for each: String in ICONS:
			all[StringName("title_" + each)] = ICONS[each]
		Atlas.add(all)
	return Atlas.piece(key)


static func plate(face: Color, radius: int) -> StyleBox:
	var style: StyleBox = SoftBox.new()
	style.bg_color = face
	style.radius = radius
	style.set_content_margin_all(4)
	return style


## The faces of a title button. `shrink` leaves the finger a larger place than is painted.
static func soft(button: Button, face: Color, ink: Color, radius: int, shrink := Vector2.ZERO) -> void:
	var colors := {"normal": face, "hover": face.lightened(0.06), "pressed": face.darkened(0.12),
		"hover_pressed": face.darkened(0.12), "disabled": Color("d4d4dc")}
	for state: String in colors:
		var style := plate(colors[state], radius)
		style.shrink = shrink
		button.add_theme_stylebox_override(state, style)
	_ink(button, ink)


static func milk(button: Button, icon_name: String) -> void:
	button.set_meta("touch_area", CARD_AREA)
	button.icon = icon(icon_name)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	# The picture takes what the name leaves of the card, and does not make the card taller.
	button.expand_icon = true
	button.add_theme_constant_override("h_separation", 2)
	var colors := {"normal": MILK, "hover": Color("fff0bd"), "pressed": Color("ffc879"),
		"hover_pressed": Color("ffc879"), "disabled": Color("d4d4dc")}
	for state: String in colors:
		var style := plate(colors[state], 24)
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)
	_ink(button, INK)


static func _ink(button: Button, color: Color) -> void:
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(state, color)
	button.add_theme_stylebox_override("focus", FocusLook.make(30))


class Wings extends StyleBox:
	var tint: Color

	func _draw(item: RID, rect: Rect2) -> void:
		# Stretch only the middle of the gold face, leaving the curls and wings intact.
		var end := minf(rect.size.y * 0.96, rect.size.x * 0.32)
		var middle := rect.size.x - 2.0 * end
		var target := Rect2(rect.position, Vector2(end, rect.size.y))
		RenderingServer.canvas_item_add_texture_rect_region(item, target, PLAY.get_rid(), Rect2(0, 0, 153, 164), tint)
		target.position.x += end
		target.size.x = middle
		RenderingServer.canvas_item_add_texture_rect_region(item, target, PLAY.get_rid(), Rect2(153, 0, 334, 164), tint)
		target.position.x += middle
		target.size.x = end
		RenderingServer.canvas_item_add_texture_rect_region(item, target, PLAY.get_rid(), Rect2(487, 0, 153, 164), tint)


static func play(button: Button) -> void:
	_ink(button, Color("16385c"))
	var colors := {"normal": Color.WHITE, "hover": Color("fff5d9"), "pressed": Color("e7b68c"),
		"hover_pressed": Color("e7b68c"), "disabled": Color("d0bdb0")}
	for state: String in colors:
		var style := Wings.new()
		style.tint = colors[state]
		style.set_content_margin_all(0)
		button.add_theme_stylebox_override(state, style)


static func paper(control: Control) -> void:
	var w := control.size.x
	var h := control.size.y
	for x: float in [0.0, w]:
		var direction := 1.0 if x == 0.0 else -1.0
		control.draw_colored_polygon(PackedVector2Array([
			Vector2(x, 4), Vector2(x + 32 * direction, 4), Vector2(x + 32 * direction, h - 3),
			Vector2(x, h - 3), Vector2(x + 9 * direction, h * 0.5)
		]), Color("e6bd83"))
	control.draw_rect(Rect2(15, 0, w - 30, h), Color("fff2cf"))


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
