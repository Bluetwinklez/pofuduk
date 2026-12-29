extends RefCounted
## More drawings in the style of icons.gd, for the buttons and the rows of the menus. The game does
## not draw them: tests/icon_atlas.tscn calls draw() to make textures/ui/menu_icons.png, and on screen
## every icon is a piece of that picture (ui_atlas.gd). The light glyphs can be tinted with ink where
## they stand on gold or cream. A change here, or in icons.gd, needs the picture remade.

const Icons := preload("res://scripts/icons.gd")
const FlatMesh := preload("res://scripts/ui/flat_mesh.gd")
const Tokens := preload("res://scripts/ui/ui_tokens.gd")

const RED := Icons.CORAL
const SKY := Icons.BLUE
const LEAF := Icons.GREEN
const LILAC := Color("b9a5ee")
const STEEL := Color("7f93b8")
const LIGHT := Icons.CREAM_LIGHT
const SECOND := Icons.CREAM
const GOLD := Icons.GOLD
const INK := Icons.INK


static func draw(on: CanvasItem, icon: StringName, at: Vector2, side: float) -> void:
	# The drawing of a title card stands on a round ink-blue token.
	if icon.begins_with("card_"):
		Icons._badge(on, at, side, Tokens.INK_BLUE, 1.0)
		draw(on, StringName(icon.substr(5)), at + Vector2(0, -0.015 * side), side * 0.68)
		return
	match icon:
		&"heart": Icons.heart(on, at, side)
		&"heart_off": Icons.heart(on, at, side, false)
		&"coin": Icons.coin(on, at, side)
		&"acorn": Icons.acorn(on, at, side)
		&"acorn_off": Icons.acorn(on, at, side, false)
		&"star": Icons.star(on, at, side)
		&"star_off": Icons.star(on, at, side, false)
		&"clock": Icons.clock(on, at, side)
		&"paw": Icons.paw(on, at, side)
		&"gear": Icons.gear(on, at, side)
		&"lock": Icons.lock(on, at, side)
		&"arrow_left": Icons.arrow(on, at, side, -1.0)
		&"arrow_right": Icons.arrow(on, at, side, 1.0)
		&"pause": Icons.pause(on, at, side, 1.0, false)
		&"play": Icons.arrow(on, at, side, 1.0)
		&"button": Icons.jump(on, at, side)
		&"map": Icons.map(on, at, side)
		_: Icons.art("ui_" + icon, _build.bind(String(icon))).paint(on, at, side, 1.0)


static func _build(a: Icons.Art, icon: String) -> void:
	match icon:
		"flame":
			a.fill(Icons.poly([0.03, -0.47, 0.18, -0.23, 0.29, -0.3, 0.4, 0.04, 0.36, 0.27, 0.19, 0.42, 0.0, 0.46,
					-0.21, 0.41, -0.37, 0.25, -0.39, 0.01, -0.27, -0.2, -0.17, -0.11, -0.13, -0.3], 0.09), RED)
			a.mark(Icons.poly([0.03, -0.08, 0.2, 0.17, 0.19, 0.3, 0.09, 0.4, -0.07, 0.4, -0.19, 0.29, -0.18, 0.16], 0.09), GOLD)
			a.shine(Vector2(-0.27, 0.14), Vector2(-0.24, 0.0), 0.06)
		"book":
			a.fill(Icons.box(-0.35, -0.45, 0.72, 0.9, 0.1), RED)
			a.mark(Icons.box(-0.23, -0.45, 0.06, 0.9, 0.01), Color("c44a37"))
			a.mark(Icons._star(0.21, 0.1, 5, Vector2(0.09, -0.03)), GOLD)
			a.shine(Vector2(-0.29, -0.34), Vector2(-0.29, -0.14), 0.05)
		"friends":
			a.fill(Icons.poly([0.04, 0.33, 0.08, 0.08, 0.2, -0.01, 0.36, 0.05, 0.47, 0.33], 0.1), GOLD)
			a.fill(Icons.disc(0.24, -0.19, 0.15), GOLD)
			a.fill(Icons.poly([-0.47, 0.42, -0.39, 0.12, -0.24, 0.01, -0.1, 0.01, 0.05, 0.12, 0.13, 0.42], 0.11), LIGHT)
			a.fill(Icons.disc(-0.17, -0.21, 0.19), LIGHT)
			a.shine(Vector2(-0.29, -0.23), Vector2(-0.22, -0.32), 0.055)
		"help":
			var hook := FlatMesh.arc(Vector2(0.0, -0.19), 0.21, PI, PI * 2.4, 18)
			hook.append_array(PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.0, 0.14)]))
			a.fill(FlatMesh.stroke(hook, 0.15), LIGHT)
			a.fill(Icons.disc(0.0, 0.35, 0.1), LIGHT)
			a.shine(Vector2(-0.2, -0.23), Vector2(-0.12, -0.34), 0.05)
		"back":
			var way := FlatMesh.arc(Vector2(0.08, 0.14), 0.24, PI * 1.5, PI * 2.25, 14)
			way.insert(0, Vector2(-0.2, -0.1))
			a.fill(FlatMesh.stroke(way, 0.15), LIGHT)
			a.fill(Icons.poly([-0.46, -0.1, -0.14, -0.38, -0.14, 0.18]), LIGHT)
			a.shine(Vector2(-0.12, -0.12), Vector2(0.08, -0.12), 0.05)
		"home":
			a.fill(Icons.box(-0.3, -0.08, 0.6, 0.5), LIGHT)
			a.fill(Icons.poly([-0.46, -0.04, 0.0, -0.45, 0.46, -0.04, 0.4, 0.04, -0.4, 0.04], 0.07), GOLD)
			a.mark(Icons.box(-0.1, 0.15, 0.2, 0.27), INK)
			a.shine(Vector2(-0.27, -0.09), Vector2(-0.09, -0.26))
		"restart", "motion":
			a.fill(Icons.bow(0.0, 0.01, 0.31, PI * 0.02, PI * 1.6, 0.14), LIGHT)
			a.fill(Icons.poly([0.0, -0.47, 0.34, -0.3, 0.02, -0.12]), LIGHT)
			a.shine(Vector2(-0.31, -0.05), Vector2(-0.23, -0.2), 0.05)
		"sound_on", "sound_off":
			a.fill(Icons.poly([-0.45, -0.15, -0.26, -0.15, 0.02, -0.39, 0.02, 0.39, -0.26, 0.15, -0.45, 0.15]), LIGHT)
			if icon == "sound_on":
				a.fill(Icons.bow(0.04, 0.0, 0.17, -PI * 0.3, PI * 0.3, 0.09), LIGHT)
				a.fill(Icons.bow(0.04, 0.0, 0.34, -PI * 0.3, PI * 0.3, 0.09), LIGHT)
			else:
				a.fill(Icons.stroke([0.16, -0.14, 0.42, 0.14]), RED)
				a.fill(Icons.stroke([0.42, -0.14, 0.16, 0.14]), RED)
			a.shine(Vector2(-0.34, -0.07), Vector2(-0.24, -0.08), 0.055)
		"hat":
			a.fill(Icons.poly([-0.27, 0.16, -0.24, -0.22, -0.14, -0.36, 0.14, -0.36, 0.24, -0.22, 0.27, 0.16], 0.1), GOLD)
			a.mark(Icons.box(-0.27, 0.0, 0.54, 0.14, 0.02), RED)
			a.fill(Icons.box(-0.47, 0.13, 0.94, 0.2, 0.1), GOLD)
			a.shine(Vector2(-0.16, -0.14), Vector2(-0.12, -0.26))
		"bow":
			a.fill(Icons.poly([-0.46, -0.3, -0.02, -0.08, -0.02, 0.08, -0.46, 0.3], 0.09), RED)
			a.fill(Icons.poly([0.02, -0.08, 0.46, -0.3, 0.46, 0.3, 0.02, 0.08], 0.09), RED)
			a.fill(Icons.disc(0, 0, 0.14), GOLD)
			a.shine(Vector2(-0.36, -0.13), Vector2(-0.24, -0.09))
		"camera":
			a.fill(Icons.box(-0.19, -0.37, 0.38, 0.2), LIGHT)
			a.fill(Icons.box(-0.47, -0.25, 0.94, 0.62, 0.11), LIGHT)
			a.mark(Icons.disc(0, 0.06, 0.23), Tokens.INK_BLUE)
			a.mark(Icons.disc(0, 0.06, 0.13), SKY)
			a.mark(Icons.disc(-0.045, 0.015, 0.04), Color.WHITE)
			a.shine(Vector2(-0.36, -0.13), Vector2(-0.28, -0.14), 0.06)
		"music":
			a.fill(Icons.poly([-0.23, -0.33, 0.37, -0.44, 0.37, -0.26, -0.23, -0.15], 0.04), LIGHT)
			a.fill(Icons.stroke([-0.18, -0.24, -0.18, 0.29], 0.1), LIGHT)
			a.fill(Icons.stroke([0.32, -0.34, 0.32, 0.21], 0.1), LIGHT)
			a.fill(Icons.disc(-0.28, 0.3, 0.14), LIGHT)
			a.fill(Icons.disc(0.22, 0.22, 0.14), LIGHT)
			a.shine(Vector2(-0.34, 0.27), Vector2(-0.29, 0.23), 0.05)
		"eye":
			a.fill(Icons.poly([-0.47, 0.0, -0.24, -0.25, 0.0, -0.31, 0.24, -0.25, 0.47, 0.0, 0.24, 0.25, 0.0, 0.31, -0.24, 0.25], 0.12), LIGHT)
			a.mark(Icons.disc(0, 0, 0.19), Tokens.INK_BLUE)
			a.mark(Icons.disc(0, 0, 0.09), INK)
			a.shine(Vector2(-0.07, -0.08), Vector2(-0.05, -0.1), 0.07)
		"hand":
			a.fill(Icons.box(-0.22, -0.08, 0.5, 0.52, 0.17), LIGHT)
			for finger: Array in [[-0.165, -0.33], [-0.035, -0.42], [0.095, -0.38], [0.22, -0.25]]:
				a.fill(Icons.stroke([finger[0], 0.05, finger[0], finger[1]], 0.11), LIGHT)
			a.fill(Icons.stroke([-0.18, 0.24, -0.37, 0.04], 0.13), LIGHT)
			a.shine(Vector2(-0.13, 0.12), Vector2(-0.13, 0.22), 0.055)
		"buzz":
			a.fill(Icons.box(-0.22, -0.43, 0.44, 0.84, 0.1), LIGHT)
			a.mark(Icons.box(-0.13, -0.31, 0.26, 0.56, 0.04), Tokens.INK_BLUE)
			a.fill(Icons.stroke([-0.38, -0.15, -0.38, 0.13], 0.09), GOLD)
			a.fill(Icons.stroke([0.38, -0.15, 0.38, 0.13], 0.09), GOLD)
			a.shine(Vector2(-0.08, -0.25), Vector2(-0.08, -0.14), 0.05)
		"speed":
			a.fill(Icons.poly([-0.44, -0.34, 0.02, 0.0, -0.44, 0.34], 0.08), LIGHT)
			a.fill(Icons.poly([0.01, -0.34, 0.47, 0.0, 0.01, 0.34], 0.08), LIGHT)
			a.shine(Vector2(-0.35, -0.17), Vector2(-0.27, -0.11), 0.055)
		"shield":
			a.fill(Icons.poly([-0.39, -0.33, 0.0, -0.45, 0.39, -0.33, 0.37, 0.08, 0.22, 0.31, 0.0, 0.45, -0.22, 0.31, -0.37, 0.08], 0.09), SKY)
			a.mark(Icons.stroke([0.0, -0.18, 0.0, 0.18], 0.13), LIGHT)
			a.mark(Icons.stroke([-0.18, 0.0, 0.18, 0.0], 0.13), LIGHT)
			a.shine(Vector2(-0.29, -0.07), Vector2(-0.29, -0.23))
		"ghost":
			var body := FlatMesh.arc(Vector2(0, -0.1), 0.35, PI, TAU, 18)
			body.append_array(Icons.poly([0.35, 0.4, 0.23, 0.31, 0.11, 0.4, 0.0, 0.31, -0.11, 0.4, -0.23, 0.31, -0.35, 0.4], 0.0))
			a.fill(body, LILAC)
			a.mark(Icons.disc(-0.12, -0.1, 0.075), INK)
			a.mark(Icons.disc(0.12, -0.1, 0.075), INK)
			a.shine(Vector2(-0.25, -0.17), Vector2(-0.14, -0.33))
		"globe":
			a.fill(Icons.disc(0, -0.01, 0.45), SKY)
			a.mark(Icons.poly([-0.32, -0.22, -0.1, -0.34, 0.04, -0.22, -0.05, -0.05, -0.2, 0.05, -0.34, -0.04], 0.08), LEAF)
			a.mark(Icons.poly([0.02, 0.07, 0.21, -0.04, 0.35, 0.06, 0.25, 0.26, 0.08, 0.32, 0.01, 0.2], 0.08), LEAF)
			a.shine(Vector2(-0.35, 0.07), Vector2(-0.25, 0.23), 0.06)
		"size":
			a.fill(Icons.disc(-0.12, 0.09, 0.33), LIGHT)
			a.fill(Icons.disc(0.28, -0.26, 0.18), LEAF)
			a.shine(Vector2(-0.34, 0.03), Vector2(-0.24, -0.11), 0.065)
		"stick":
			a.fill(Icons.disc(0, -0.01, 0.45), STEEL)
			a.fill(Icons.disc(0.1, -0.09, 0.22), LIGHT)
			a.shine(Vector2(-0.34, -0.09), Vector2(-0.22, -0.3), 0.06)
		"across", "upright", "move":
			if icon != "upright":
				a.fill(Icons.stroke([-0.28, 0.0, 0.28, 0.0], 0.11), LIGHT)
				a.fill(Icons.poly([-0.48, 0.0, -0.24, -0.22, -0.24, 0.22]), LIGHT)
				a.fill(Icons.poly([0.48, 0.0, 0.24, 0.22, 0.24, -0.22]), LIGHT)
			if icon != "across":
				a.fill(Icons.stroke([0.0, -0.28, 0.0, 0.28], 0.11), LIGHT)
				a.fill(Icons.poly([0.0, -0.48, 0.22, -0.24, -0.22, -0.24]), LIGHT)
				a.fill(Icons.poly([0.0, 0.48, -0.22, 0.24, 0.22, 0.24]), LIGHT)
			var high := -0.02 if icon == "across" else -0.3
			a.shine(Vector2(-0.16, high) if icon == "across" else Vector2(-0.02, high), Vector2(-0.06, high) if icon == "across" else Vector2(-0.07, high - 0.06), 0.045)
		"picture":
			a.fill(Icons.box(-0.47, -0.37, 0.94, 0.74, 0.1), LIGHT)
			a.mark(Icons.box(-0.37, -0.27, 0.74, 0.54, 0.04), SKY)
			a.mark(Icons.poly([-0.37, 0.12, -0.16, -0.09, 0.03, 0.1, 0.18, 0.0, 0.37, 0.15, 0.37, 0.27, -0.37, 0.27], 0.03), LEAF)
			a.mark(Icons.disc(0.21, -0.13, 0.075), GOLD)
			a.shine(Vector2(-0.3, -0.19), Vector2(-0.19, -0.19), 0.045)
		"shake":
			a.fill(Icons.poly([-0.06, -0.47, 0.27, -0.45, 0.11, -0.13, 0.33, -0.11, -0.14, 0.46, -0.04, 0.07, -0.3, 0.05], 0.04), GOLD)
			a.shine(Vector2(-0.14, -0.11), Vector2(-0.03, -0.35), 0.055)
		"pad":
			a.fill(Icons.poly([-0.47, 0.24, -0.38, -0.17, -0.22, -0.26, 0.22, -0.26, 0.38, -0.17, 0.47, 0.24, 0.36, 0.34, 0.2, 0.15, -0.2, 0.15, -0.36, 0.34], 0.1), LIGHT)
			a.mark(Icons.stroke([-0.31, -0.04, -0.13, -0.04], 0.065), INK)
			a.mark(Icons.stroke([-0.22, -0.13, -0.22, 0.05], 0.065), INK)
			a.mark(Icons.disc(0.27, -0.1, 0.06), RED)
			a.mark(Icons.disc(0.15, 0.02, 0.06), LEAF)
			a.shine(Vector2(-0.11, -0.19), Vector2(0.03, -0.19), 0.045)
		"target":
			a.fill(Icons.disc(0, -0.01, 0.45), GOLD)
			a.mark(Icons.disc(0, -0.01, 0.3), Tokens.INK_BLUE)
			a.mark(Icons.disc(0, -0.01, 0.16), GOLD)
			a.shine(Vector2(-0.34, -0.15), Vector2(-0.22, -0.32), 0.055)
		"sun":
			for i in 8:
				var out := Vector2.from_angle(TAU * i / 8.0)
				a.fill(FlatMesh.stroke(PackedVector2Array([out * 0.35, out * 0.44]), 0.11), GOLD)
			a.fill(Icons.disc(0, 0, 0.26), GOLD)
			a.shine(Vector2(-0.15, -0.03), Vector2(-0.07, -0.14))
		"sparkle":
			a.fill(Icons._star(0.38, 0.13, 4, Vector2(-0.1, 0.08)), GOLD)
			a.fill(Icons._star(0.2, 0.07, 4, Vector2(0.29, -0.28)), LIGHT)
			a.fill(Icons._star(0.15, 0.06, 4, Vector2(0.31, 0.29)), LIGHT)
			a.shine(Vector2(-0.14, 0.03), Vector2(-0.11, -0.07), 0.045)
		"bars":
			a.fill(Icons.box(-0.43, 0.08, 0.25, 0.35), RED)
			a.fill(Icons.box(-0.125, -0.14, 0.25, 0.57), GOLD)
			a.fill(Icons.box(0.18, -0.41, 0.25, 0.84), LEAF)
			a.shine(Vector2(0.25, -0.32), Vector2(0.25, -0.19), 0.055)
		"auto":
			a.fill(Icons.disc(0, -0.01, 0.45), LEAF)
			a.mark(Icons.poly([-0.1, -0.29, 0.1, -0.29, 0.1, -0.02, 0.26, -0.02, 0.0, 0.29, -0.26, -0.02, -0.1, -0.02]), LIGHT)
			a.shine(Vector2(-0.34, -0.15), Vector2(-0.22, -0.32), 0.055)
		"trash":
			a.fill(Icons.stroke([-0.09, -0.4, 0.09, -0.4], 0.09), LIGHT)
			a.fill(Icons.poly([-0.31, -0.2, 0.31, -0.2, 0.25, 0.43, -0.25, 0.43], 0.09), LIGHT)
			a.fill(Icons.box(-0.41, -0.34, 0.82, 0.13, 0.06), LIGHT)
			for x: float in [-0.1, 0.1]:
				a.mark(Icons.stroke([x, -0.05, x * 0.85, 0.3], 0.07), Icons.CREAM_SHADE)
			a.shine(Vector2(-0.31, -0.29), Vector2(-0.18, -0.29), 0.045)
		"far":
			a.fill(Icons.stroke([0.16, 0.16, 0.37, 0.37], 0.17), GOLD)
			a.fill(Icons.disc(-0.1, -0.1, 0.33), LIGHT)
			a.mark(Icons.disc(-0.1, -0.1, 0.22), SKY)
			a.shine(Vector2(-0.23, -0.12), Vector2(-0.14, -0.23), 0.055)
		"data":
			a.fill(Icons.poly([-0.42, -0.43, 0.27, -0.43, 0.43, -0.27, 0.43, 0.41, -0.42, 0.41], 0.08), SKY)
			a.mark(Icons.box(-0.27, 0.04, 0.55, 0.37, 0.05), LIGHT)
			a.mark(Icons.box(-0.2, -0.43, 0.36, 0.27, 0.04), INK)
			a.shine(Vector2(-0.33, -0.32), Vector2(-0.33, -0.14), 0.055)
		"check":
			a.fill(Icons.stroke([-0.34, 0.01, -0.11, 0.24, 0.34, -0.25], 0.19), LEAF)
			a.shine(Vector2(-0.33, -0.01), Vector2(-0.24, 0.08), 0.05)
