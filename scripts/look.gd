extends Node
## The painted look of a place. `apply(level)` finds the sky and the sun that the level built,
## gives them the place's colours, and sets up the one material shared by the scenery
## (LevelParts.vertex_material). The levels know nothing about it.

const Style := preload("res://scripts/levels/world_style.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Cutout := preload("res://scripts/cutout.gd")
const SkyShader := preload("res://shaders/sky.gdshader")
const CLOUDS := preload("res://textures/clouds.png")
const CLOUD_SEA := preload("res://textures/cloud_sea.png")
const DistanceShader := preload("res://shaders/distance.gdshader")
const Motion := preload("res://scripts/motion.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const DETAILS := {
	"meadow": preload("res://textures/detail_meadow.png"),
	"snow": preload("res://textures/detail_snow.png"),
	"forest": preload("res://textures/detail_forest.png"),
	"desert": preload("res://textures/detail_desert.png"),
	"hub": preload("res://textures/detail_hub.png"),
	"sky": preload("res://textures/detail_sky.png"),
	"lantern": preload("res://textures/detail_lantern.png"),
	"palm": preload("res://textures/detail_palm.png"),
	"cave": preload("res://textures/detail_cave.png"),
}
## The sky swings this far (degrees) to each side in one period (seconds): drifting clouds.
const TERRAIN_TONES := {"sky": 1, "palm": 2, "snow": 3, "lantern": 4, "forest": 5, "desert": 6, "meadow": 7, "hub": 8}
const DRIFT := 9.0
const DRIFT_PERIOD := 420.0
## A sun without a shadow (lowest quality) is drawn together with the ambient light instead of
## being added on top of the finished colour, which comes out much darker. These make up for it.
const LOW_SUN := 2.3
const LOW_AMBIENT := 1.3

## One row per place. world: uniforms of shaders/world_grass.gdshader. sky: of shaders/sky.gdshader.
## fill: energy of the menus' light on the previewed animal (scripts/hud.gd).
## sun: colour, energy; the angle stays the level's own, it decides which shadows are drawn. ambient: colour, energy. fog: colour, density.
## haze: the fog that swallows what lies below this height, and how fast. petals: colours of what drifts in the air.
const PREVIOUS := {
	"meadow": {
		"world": {"broad": 0.42, "pale_soft": 0.35, "ground_amount": 0.27, "detail_strength": 0.35, "wall_amount": 0.75, "ground_size": 3.4, "wall_size": 4.8, "leafy": 1.0,
			"dark_tint": Color(0.86, 0.96, 1.0), "light_tint": Color(1.0, 0.98, 0.84),
			"under_tint": Color(0.72, 0.74, 0.95), "rim_color": Color(0.75, 0.86, 1.0)},
		"sky": {"top_color": Color(0.13, 0.46, 0.92), "horizon_color": Color(0.74, 0.91, 1.0),
			"bottom_color": Color(0.42, 0.72, 0.96), "glow_color": Color(1.0, 0.97, 0.82), "glow_amount": 0.45,
			"cloud_light": Color(1.0, 0.99, 0.95), "cloud_shade": Color(0.60, 0.74, 0.96), "sea_amount": 0.9, "cloud_amount": 0.95},
		"fill": 0.55,
		"sun": [Color(1.0, 0.95, 0.80), 0.92],
		"ambient": [Color(0.66, 0.78, 1.0), 0.50],
		"fog": [Color(0.72, 0.89, 1.0), 0.0030],
		"petals": [Color(1.0, 0.80, 0.90), Color(1.0, 0.98, 0.94), Color(1.0, 0.93, 0.62)],
		"haze": [-6.0, 0.018],
	},
	"snow": {
		"world": {"broad": 0.22, "pale_soft": 0.42, "ground_amount": 0.09, "detail_strength": 0.28, "wall_amount": 0.20, "ground_size": 7.5, "wall_size": 5.0, "leafy": 0.0,
			"dark_tint": Color(0.78, 0.88, 1.0), "light_tint": Color(1.0, 0.98, 0.93),
			"under_tint": Color(0.84, 0.92, 1.0), "rim_color": Color(0.70, 0.86, 1.0)},
		"sky": {"top_color": Color(0.11, 0.46, 0.92), "horizon_color": Color(0.78, 0.91, 1.0),
			"bottom_color": Color(0.54, 0.75, 0.99), "glow_color": Color(1.0, 0.93, 0.86), "glow_amount": 0.55,
			"cloud_light": Color(1.0, 0.98, 0.97), "cloud_shade": Color(0.64, 0.74, 0.94), "sea_amount": 0.85, "cloud_amount": 0.85},
		"fill": 0.65,
		"sun": [Color(1.0, 0.95, 0.86), 0.55],
		"ambient": [Color(0.58, 0.72, 0.98), 0.46],
		"fog": [Color(0.76, 0.89, 1.0), 0.0024],
		"haze": [-8.0, 0.012],
	},
	"forest": {
		"world": {"broad": 0.24, "pale_soft": 0.30, "ground_amount": 0.26, "detail_strength": 0.35, "wall_amount": 0.72, "ground_size": 4.2, "wall_size": 11.4, "leafy": 1.0,
			"dark_tint": Color(0.92, 0.85, 0.96), "light_tint": Color(1.0, 0.96, 0.85),
			"under_tint": Color(0.79, 0.70, 0.89), "rim_color": Color(0.88, 0.54, 0.41)},
		"sky": {"top_color": Color(0.36, 0.48, 0.76), "horizon_color": Color(1.0, 0.68, 0.60),
			"bottom_color": Color(0.56, 0.53, 0.74), "glow_color": Color(1.0, 0.77, 0.64), "glow_amount": 0.48,
			"cloud_light": Color(1.0, 0.74, 0.68), "cloud_shade": Color(0.65, 0.52, 0.73), "cloud_amount": 0.81},
		"fill": 0.55,
		"sun": [Color(1.0, 0.84, 0.70), 0.85],
		"ambient": [Color(0.77, 0.75, 0.95), 0.72],
		"fog": [Color(0.73, 0.60, 0.76), 0.0035],
		"haze": [-5.0, 0.013],
	},
	"desert": {
		"world": {"broad": 0.09, "pale_soft": 0.2, "detail_strength": 1.0, "ground_amount": 0.23, "wall_amount": 0.66, "ground_size": 6.5, "wall_size": 4.8, "leafy": 0.0,
			"dark_tint": Color(0.97, 0.91, 0.91), "light_tint": Color(1.0, 0.98, 0.91),
			"under_tint": Color(0.85, 0.75, 0.88), "rim_color": Color(0.85, 0.66, 0.44)},
		"sky": {"top_color": Color(0.04, 0.60, 0.92), "horizon_color": Color(0.80, 0.88, 0.95),
			"bottom_color": Color(0.96, 0.76, 0.66), "glow_color": Color(1.0, 0.94, 0.74), "glow_amount": 0.7,
			"cloud_light": Color(1.0, 0.98, 0.96), "cloud_shade": Color(0.86, 0.80, 0.90), "cloud_amount": 0.9},
		"fill": 0.6,
		"sun": [Color(1.0, 0.88, 0.66), 0.52],
		"ambient": [Color(0.80, 0.76, 0.92), 0.56],
		"fog": [Color(0.95, 0.85, 0.79), 0.0026],
		"haze": [-8.0, 0.008],
	},
	"sky": {
		"world": {"broad": 0.0, "pale_soft": 0.42, "ground_amount": 0.25, "detail_strength": 0.90, "wall_amount": 0.48, "ground_size": 9.2, "wall_size": 5.1, "leafy": 0.0,
			"dark_tint": Color(0.94, 0.91, 1.0), "light_tint": Color(1.0, 0.98, 0.98),
			"under_tint": Color(0.85, 0.73, 0.93), "rim_color": Color(0.19, 0.15, 0.23)},
		"sky": {"top_color": Color("659fe6"), "horizon_color": Color("b4bceb"),
			"bottom_color": Color("dcb2d7"), "glow_color": Color("ebc4c1"), "glow_amount": 0.28,
			"cloud_light": Color("fde2ee"), "cloud_shade": Color("c6ade0"), "cloud_amount": 0.90},
		"fill": 0.5,
		"sun": [Color(1.0, 0.94, 0.91), 0.56],
		"ambient": [Color(0.87, 0.83, 1.0), 0.52],
		"fog": [Color("d6c3ea"), 0.00145],
		"haze": [-18.0, 0.0035],
	},
	"lantern": {
		"world": {"broad": 0.37, "pale_soft": 0.45, "ground_amount": 0.19, "detail_strength": 0.35, "wall_amount": 0.31, "ground_size": 4.8, "wall_size": 5.8, "leafy": 1.0,
			"dark_tint": Color(0.95, 0.94, 1.0), "light_tint": Color(1.0, 0.98, 0.94),
			"under_tint": Color(0.78, 0.76, 1.0), "rim_color": Color(0.62, 0.74, 1.0)},
		"sky": {"top_color": Color(0.17, 0.18, 0.42), "horizon_color": Color(0.49, 0.39, 0.64),
			"bottom_color": Color(0.22, 0.23, 0.52), "glow_color": Color(0.84, 0.53, 0.65), "glow_amount": 0.27,
			"cloud_light": Color(0.53, 0.50, 0.80), "cloud_shade": Color(0.29, 0.29, 0.57), "cloud_amount": 0.72, "sun_disc": 0.0},
		"fill": 0.6,
		"sun": [Color(0.86, 0.90, 1.0), 0.62],
		"ambient": [Color(0.80, 0.82, 1.0), 0.72],
		"fog": [Color(0.36, 0.34, 0.64), 0.0028],
		"haze": [-6.0, 0.012],
	},
	"palm": {
		"world": {"broad": 0.24, "pale_soft": 0.24, "detail_strength": 0.34, "ground_amount": 0.24, "wall_amount": 0.32, "ground_size": 4.8, "wall_size": 5.2, "leafy": 1.0,
			"dark_tint": Color("e9d8dc"), "light_tint": Color("fff9e4"),
			"under_tint": Color("d4c4d0"), "rim_color": Color("ffd896")},
		"sky": {"top_color": Color("6da8ec"), "horizon_color": Color("ffd5aa"),
			"bottom_color": Color("f0b4a2"), "glow_color": Color("fff3b8"), "glow_amount": 0.55,
			"cloud_light": Color("fff5e4"), "cloud_shade": Color("d9b8cc"), "cloud_amount": 0.80},
		"fill": 0.62,
		"sun": [Color("fff1d4"), 0.58],
		"ambient": [Color("dcd6f4"), 0.56],
		"fog": [Color("ffe0cf"), 0.0020],
		"haze": [-11.0, 0.007],
	},
	"hub": {
		"world": ({"broad": 0.24, "pale_soft": 0.45, "ground_amount": 0.24, "detail_strength": 0.35,
			"wall_amount": 0.75, "ground_size": 6.0, "wall_size": 4.8, "leafy": 1.0,
			"dark_tint": Color(0.92, 0.94, 1.0), "light_tint": Color(1.0, 0.97, 0.88),
			"under_tint": Color(0.78, 0.80, 0.91), "rim_color": Color(1.0, 0.87, 0.72)}
			if preload("res://scripts/levels/world_style.gd").VILLAGE_NEW["land"] else
			{"broad": 0.45, "pale_soft": 0.45, "ground_amount": 0.24, "wall_amount": 0.4, "ground_size": 6.0, "wall_size": 4.0, "leafy": 1.0,
			"dark_tint": Color(0.88, 0.94, 1.0), "light_tint": Color(1.0, 0.97, 0.86),
			"under_tint": Color(0.80, 0.72, 0.92), "rim_color": Color(1.0, 0.88, 0.76)}),
		"sky": {"top_color": Color(0.16, 0.53, 0.93), "horizon_color": Color(0.67, 0.87, 1.0),
			"bottom_color": Color(0.43, 0.72, 0.96), "glow_color": Color(1.0, 0.96, 0.82), "glow_amount": 0.40,
			"cloud_light": Color(1.0, 0.99, 0.95), "cloud_shade": Color(0.62, 0.75, 0.96), "sea_amount": 0.78, "cloud_amount": 0.9},
		"fill": 0.25,
		"sun": [Color(1.0, 0.92, 0.76), 0.70],
		"ambient": [Color(0.78, 0.82, 1.0), 0.54],
		"fog": [Color(0.71, 0.88, 1.0), 0.0011] if preload("res://scripts/levels/world_style.gd").VILLAGE_NEW["horizon"] else
			[Color(1.0, 0.92, 0.86), 0.0030],
		"petals": [Color(1.0, 0.86, 0.62), Color(1.0, 0.97, 0.90), Color(1.0, 0.76, 0.82)],
		"haze": [-9.0, 0.009],
	},
}

const PLACES := {
	"meadow": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "ground_amount": 0.46, "detail_strength": 1.0, "wall_amount": 0.12, "ground_size": 3.4, "wall_size": 5.8, "leafy": 1.0,
			"dark_tint": Color("d1ddec"), "light_tint": Color("fffce9"),
			"top_tint": Color("fffce9"), "top_strength": 0.32,
			"side_tint": Color("f0f1ff"), "side_strength": 0.44,
			"under_tint": Color("d1ddec"), "rim_color": Color("52657b")},
		"sky": {"top_color": Style.ROWS["meadow"].sky_top, "horizon_color": Style.ROWS["meadow"].sky_horizon,
			"bottom_color": Style.ROWS["meadow"].sky_horizon, "glow_color": Color("e2f4ff"), "glow_amount": 0.08,
			"cloud_light": Color("fffefa"), "cloud_shade": Color("bdd5ee"), "sea_amount": 0.9, "cloud_amount": 0.95},
		"fill": 0.55,
		"sun": [Color("fff4d8"), 0.74],
		"ambient": [Color("b8d3ff"), 0.47],
		"fog": [Style.ROWS["meadow"].sky_horizon, 0.0036],
		"petals": [Color(1.0, 0.80, 0.90), Color(1.0, 0.98, 0.94), Color(1.0, 0.93, 0.62)],
		"haze": [-6.0, 0.018],
	} if Style.V2["meadow"] else PREVIOUS["meadow"],
	"snow": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "ground_amount": 0.36, "detail_strength": 1.0, "wall_amount": 0.0, "ground_size": 7.5, "wall_size": 5.8, "leafy": 0.0,
			"dark_tint": Color("c4d5ee"), "light_tint": Color("dce8f8"),
			"top_tint": Color("dce8f8"), "top_strength": 0.32,
			"side_tint": Color("d5e0f0"), "side_strength": 0.40,
			"under_tint": Color("b8cbe4"), "rim_color": Color("52657b")},
		"sky": {"top_color": Style.ROWS["snow"].sky_top, "horizon_color": Style.ROWS["snow"].sky_horizon,
			"bottom_color": Style.ROWS["snow"].sky_horizon, "glow_color": Color("e2f4ff"), "glow_amount": 0.08,
			"cloud_light": Color("fffefa"), "cloud_shade": Color("bdd5ee"), "sea_amount": 0.85, "cloud_amount": 0.85},
		"fill": 0.65,
		"sun": [Color("fff1e0"), 0.53],
		"ambient": [Color("b1cfff"), 0.38],
		"fog": [Style.ROWS["snow"].sky_horizon, 0.0035],
		"haze": [-8.0, 0.012],
	} if Style.V2["snow"] else PREVIOUS["snow"],
	"forest": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "ground_amount": 0.32, "detail_strength": 1.0, "wall_amount": 0.67, "ground_size": 4.2, "wall_size": 5.8, "leafy": 1.0,
			"dark_tint": Color("a8d0b7"), "light_tint": Color("fff0cc"),
			"top_tint": Color("fff0cc"), "top_strength": 0.32,
			"side_tint": Color("e2ead7"), "side_strength": 0.44,
			"under_tint": Color("a8d0b7"), "rim_color": Color("37655a")},
		"sky": {"top_color": Style.ROWS["forest"].sky_top, "horizon_color": Style.ROWS["forest"].sky_horizon,
			"bottom_color": Style.ROWS["forest"].sky_horizon, "glow_color": Color("ffdc93"), "glow_amount": 0.08,
			"cloud_light": Color("b9d8bd"), "cloud_shade": Color("5b9a8a"), "cloud_amount": 0.38},
		"fill": 0.55,
		"sun": [Color("ffe2a8"), 0.79],
		"ambient": [Color("b2d9c8"), 0.56],
		"fog": [Style.ROWS["forest"].sky_horizon, 0.0038],
		"haze": [-5.0, 0.013],
	} if Style.V2["forest"] else PREVIOUS["forest"],
	"desert": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "detail_strength": 1.0, "ground_amount": 0.46, "wall_amount": 0.0, "ground_size": 6.5, "wall_size": 5.8, "leafy": 0.0,
			"dark_tint": Color("d5c6c5"), "light_tint": Color("fff5dd"),
			"top_tint": Color("fff5dd"), "top_strength": 0.32,
			"side_tint": Color("f4e7dc"), "side_strength": 0.44,
			"under_tint": Color("d5c6c5"), "rim_color": Color("52657b")},
		"sky": {"top_color": Style.ROWS["desert"].sky_top, "horizon_color": Style.ROWS["desert"].sky_horizon,
			"bottom_color": Style.ROWS["desert"].sky_horizon, "glow_color": Color("e2f4ff"), "glow_amount": 0.04,
			"cloud_light": Color("fffefa"), "cloud_shade": Color("bdd5ee"), "cloud_amount": 0.9},
		"fill": 0.6,
		"sun": [Color("ffe3bd"), 0.60],
		"ambient": [Color("b9ceef"), 0.42],
		"fog": [Style.ROWS["desert"].sky_horizon, 0.0024],
		"haze": [-8.0, 0.008],
	} if Style.V2["desert"] else PREVIOUS["desert"],
	"sky": {
		"world": {"broad": 0.48, "pale_soft": 0.32, "ground_amount": 0.22, "detail_strength": 1.0, "wall_amount": 0.30, "ground_size": 9.2, "wall_size": 5.8, "leafy": 0.0,
			"dark_tint": Color("a7bfe7"), "light_tint": Color("fffefb"),
			"top_tint": Color("fffefb"), "top_strength": 0.32,
			"side_tint": Color("c6c8f2"), "side_strength": 0.5,
			"under_tint": Color("a7bfe7"), "rim_color": Color("52657b")},
		"sky": {"top_color": Style.ROWS["sky"].sky_top, "horizon_color": Style.ROWS["sky"].sky_horizon,
			"bottom_color": Style.ROWS["sky"].sky_horizon, "glow_color": Color("e2f4ff"), "glow_amount": 0.08,
			"cloud_light": Color("fffefa"), "cloud_shade": Color("bdd5ee"), "cloud_amount": 0.34, "sea_amount": 0.72},
		"fill": 0.5,
		"sun": [Color("fff1b8"), 0.36],
		"ambient": [Color("aebcee"), 0.55],
		"fog": [Style.ROWS["sky"].sky_horizon, 0.00165],
		"haze": [-18.0, 0.0022],
	} if Style.V2["sky"] else PREVIOUS["sky"],
	"lantern": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "ground_amount": 0.46, "detail_strength": 1.0, "wall_amount": 0.67, "ground_size": 4.8, "wall_size": 5.8, "leafy": 1.0,
			"dark_tint": Color("829bc4"), "light_tint": Color("d9ebcf"),
			"top_tint": Color("dcebd6"), "top_strength": 0.28,
			"side_tint": Color("a7c0e6"), "side_strength": 0.44,
			"under_tint": Color("829bc4"), "rim_color": Color("4c6482")},
		"sky": {"top_color": Style.ROWS["lantern"].sky_top, "horizon_color": Style.ROWS["lantern"].sky_horizon,
			"bottom_color": Style.ROWS["lantern"].sky_horizon, "glow_color": Color("4d6aa8"), "glow_amount": 0.06,
			"cloud_light": Color("36508a"), "cloud_shade": Color("192954"), "cloud_amount": 0.72, "sun_disc": 0.0},
		"fill": 0.6,
		"sun": [Color("9ebcf7"), 0.50],
		"ambient": [Color("9dc2c8"), 0.74],
		"fog": [Style.ROWS["lantern"].sky_horizon, 0.0042],
		"haze": [-6.0, 0.012],
	} if Style.V2["lantern"] else PREVIOUS["lantern"],
	"palm": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "detail_strength": 1.0, "ground_amount": 0.32, "wall_amount": 0.37, "ground_size": 4.8, "wall_size": 5.8, "leafy": 1.0,
			"dark_tint": Color("c9d9e7"), "light_tint": Color("fff7e7"),
			"top_tint": Color("fff7e7"), "top_strength": 0.32,
			"side_tint": Color("f0efea"), "side_strength": 0.44,
			"under_tint": Color("c9d9e7"), "rim_color": Color("52657b")},
		"sky": {"top_color": Style.ROWS["palm"].sky_top, "horizon_color": Style.ROWS["palm"].sky_horizon,
			"bottom_color": Style.ROWS["palm"].sky_horizon, "glow_color": Color("e2f4ff"), "glow_amount": 0.08,
			"cloud_light": Color("fffefa"), "cloud_shade": Color("bdd5ee"), "cloud_amount": 0.80},
		"fill": 0.62,
		"sun": [Color("fff0cf"), 0.74],
		"ambient": [Color("b3d3ff"), 0.42],
		"fog": [Style.ROWS["palm"].sky_horizon, 0.0021],
		"haze": [-11.0, 0.007],
	} if Style.V2["palm"] else PREVIOUS["palm"],
	"cave": {
		"world": {"broad": 0.0, "pale_soft": 0.34, "ground_amount": 0.0, "detail_strength": 0.24,
			"wall_amount": 0.0, "ground_size": 5.5, "wall_size": 8.0, "leafy": 0.0,
			"dark_tint": Color("c4c8f5"), "light_tint": Color("fff2f8"),
			"top_tint": Color("f0fbff"), "top_strength": 0.28,
			"side_tint": Color("e0dafa"), "side_strength": 0.34,
			"under_tint": Color("bcb5d4"), "rim_color": Color("8ab9ea")},
		"sky": {"top_color": Color("26233e"), "horizon_color": Color("26233e"),
			"bottom_color": Color("26233e"), "cloud_amount": 0.0, "sea_amount": 0.0},
		"fill": 0.62,
		"sun": [Color("e0efff"), 0.76],
		"ambient": [Color("d5e3ff"), 1.08],
		"fog": [Color("26233e"), 0.006],
		"haze": [-6.0, 0.022],
		# Rim colour, rim strength and own light of the animals: dark coats got lost on the floor.
		"figures": [Color("e4f6ff"), 2.4, 0.3],
	},
	"hub": {
		"world": {"broad": 0.48, "pale_soft": 0.40, "ground_amount": 0.46, "detail_strength": 1.0,
			"wall_amount": 0.67, "ground_size": 6.0, "wall_size": 5.8, "leafy": 1.0,
			"dark_tint": Color("c7d9e8"), "light_tint": Color("fff7e0"),
			"top_tint": Color("fff7e0"), "top_strength": 0.32,
			"side_tint": Color("efeefa"), "side_strength": 0.44,
			"under_tint": Color("c7d9e8"), "rim_color": Color("52657b")},
		"sky": {"top_color": Style.ROWS["hub"].sky_top, "horizon_color": Style.ROWS["hub"].sky_horizon,
			"bottom_color": Style.ROWS["hub"].sky_horizon, "glow_color": Color("e2f4ff"), "glow_amount": 0.08,
			"cloud_light": Color("fffefa"), "cloud_shade": Color("bdd5ee"), "sea_amount": 0.78, "cloud_amount": 0.9},
		"fill": 0.25,
		"sun": [Color("ffeccf"), 0.60],
		"ambient": [Color("b7d0f5"), 0.42],
		"fog": [Style.ROWS["hub"].sky_horizon, 0.0033],
		"petals": [Color(1.0, 0.86, 0.62), Color(1.0, 0.97, 0.90), Color(1.0, 0.76, 0.82)],
		"haze": [-9.0, 0.009],
	} if Style.V2["hub"] else PREVIOUS["hub"],
}

var place := ""
var environment: Environment
var sun: DirectionalLight3D
var _time := 0.0
var _petals: CPUParticles3D
var _cloud_paint: ShaderMaterial


## The place that is being built now.
static func current_place() -> String:
	return "hub" if Game.in_hub else String(Game.level_entry().id)


## Restyles a built level that is in the tree. The node that keeps it up lives inside the level
## and goes with it.
static func apply(level: Node3D, wanted := "") -> Node:
	var look: Node = load("res://scripts/look.gd").new()
	look.name = "Look"
	look.place = current_place() if wanted == "" else wanted
	if not PLACES.has(look.place):
		look.place = "meadow"
	level.add_child(look)
	return look


func _ready() -> void:
	Cutout.reset()
	# Perf draws a quad for each material, even on a hidden mesh with no faces.
	var empty := ArrayMesh.new()
	for shader: Shader in [Cutout.GRASS_CUT, Cutout.PLAIN_CUT, Cutout.LIGHTS_CUT]:
		var paint := ShaderMaterial.new()
		paint.shader = shader
		var sample := MeshInstance3D.new()
		sample.mesh = empty
		sample.material_override = paint
		sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sample.visible = false
		add_child(sample)
	var level := get_parent()
	for node in level.find_children("*", "WorldEnvironment", true, false):
		environment = (node as WorldEnvironment).environment
	for node in level.find_children("*", "DirectionalLight3D", true, false):
		sun = node
	var style: Dictionary = PLACES[place]
	if sun:
		sun.light_color = style.sun[0]
	if environment:
		_style_environment(style)
	_share_material(level)
	_paint_distance(level, style)
	var figures: Array = style.get("figures", [(style.world.rim_color as Color).lerp(Color(1.0, 0.96, 0.90), 0.5), 1.0, 0.07])
	var figure := PlayerModel._shared_material()
	figure.set_shader_parameter("rim_color", figures[0])
	figure.set_shader_parameter("rim_gain", figures[1])
	figure.set_shader_parameter("own_light", figures[2])
	var world := Parts.vertex_material()
	for key: String in style.world:
		world.set_shader_parameter(key, style.world[key])
	world.set_shader_parameter("detail", DETAILS[place])
	if style.has("petals"):
		_scatter_petals(style.petals)
	Game.settings_changed.connect(_on_settings)
	_on_settings()


func _style_environment(style: Dictionary) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = SkyShader
	for key: String in style.sky:
		paint.set_shader_parameter(key, style.sky[key])
	paint.set_shader_parameter("clouds", CLOUDS)
	paint.set_shader_parameter("sea", CLOUD_SEA)
	if sun:
		paint.set_shader_parameter("sun_direction", sun.global_basis.z)
	environment.sky.sky_material = paint
	environment.ambient_light_color = style.ambient[0]
	environment.fog_enabled = true
	environment.fog_light_color = style.fog[0]
	environment.fog_density = style.fog[1]
	environment.fog_sky_affect = 0.0
	environment.fog_height = style.haze[0]
	environment.fog_height_density = style.haze[1]


## Clouds, far islands and peaks get painted light and a foot in the haze instead of one flat colour.
func _paint_distance(level: Node, style: Dictionary) -> void:
	for wanted: String in ["Clouds", "FarIslands", "Backdrop"]:
		var node := level.get_node_or_null(wanted) as GeometryInstance3D
		var mesh: Mesh = null
		if node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		elif node is MeshInstance3D:
			mesh = node.mesh
		if mesh == null or mesh.get_surface_count() != 1:
			continue
		var own := mesh.surface_get_material(0) as StandardMaterial3D
		var paint := ShaderMaterial.new()
		paint.shader = DistanceShader
		if own:
			paint.set_shader_parameter("tint", own.albedo_color)
		if sun:
			paint.set_shader_parameter("sun_direction", sun.global_basis.z)
		paint.set_shader_parameter("haze", style.fog[0])
		if wanted == "Clouds":
			_cloud_paint = paint
			paint.set_shader_parameter("light_tint", style.sky.cloud_light)
			paint.set_shader_parameter("shade_tint", (style.sky.cloud_shade as Color).lerp(style.sky.cloud_light, 0.25))
		else:
			if wanted == "FarIslands" and place == "hub":
				_cloud_paint = paint
				paint.set_shader_parameter("drift_marked_only", true)
			var night: bool = place == "lantern" and Style.V2[place]
			paint.set_shader_parameter("light_tint", Color(0.68, 0.76, 0.95) if night else Color(1.0, 0.99, 0.94))
			paint.set_shader_parameter("shade_tint", Color(0.42, 0.52, 0.72) if night else Color(0.72, 0.76, 0.92))
			# Islands of a MultiMesh are one size high; the others stand at their place in the world.
			var own_height := wanted == "FarIslands" and node is MultiMeshInstance3D
			paint.set_shader_parameter("haze_own", own_height)
			paint.set_shader_parameter("haze_low", -0.95 if own_height else -30.0)
			paint.set_shader_parameter("haze_high", 0.05 if own_height else 24.0)
		node.material_override = paint


## A few petals on the wind around the camera, for the places that have nothing in the air yet.
func _scatter_petals(tones: Array) -> void:
	var petal := QuadMesh.new()
	petal.size = Vector2(0.10, 0.07)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal.material = paint
	_petals = CPUParticles3D.new()
	_petals.name = "Petals"
	_petals.mesh = petal
	_petals.amount = 22
	_petals.lifetime = 7.0
	_petals.preprocess = 7.0
	_petals.local_coords = false
	_petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_petals.emission_box_extents = Vector3(11, 3.5, 9)
	_petals.direction = Vector3(1, -0.15, 0.35)
	_petals.spread = 14.0
	_petals.gravity = Vector3(0, -0.08, 0)
	_petals.initial_velocity_min = 0.6
	_petals.initial_velocity_max = 1.4
	_petals.particle_flag_rotate_y = true
	_petals.angle_min = -180.0
	_petals.angle_max = 180.0
	_petals.angular_velocity_min = -90.0
	_petals.angular_velocity_max = 90.0
	_petals.scale_amount_min = 0.7
	_petals.scale_amount_max = 1.3
	var size := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.12, 1), Vector2(0.85, 1), Vector2(1, 0)]:
		size.add_point(point)
	_petals.scale_amount_curve = size
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(tones)
	ramp.offsets = PackedFloat32Array(range(tones.size()).map(func(i: int) -> float: return i / maxf(tones.size() - 1.0, 1.0)))
	_petals.color_initial_ramp = ramp
	_petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petals.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_petals)


## The snow level has a matt vertex-colour material of its own. Its surfaces get the shared one.
func _share_material(level: Node) -> void:
	if place != "snow":
		return
	var own: Material = load("res://scripts/levels/parts_snow.gd").matt()
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		if mesh is ArrayMesh:
			for i in mesh.get_surface_count():
				if mesh.surface_get_material(i) == own:
					mesh.surface_set_material(i, Parts.vertex_material())


func _exit_tree() -> void:
	Cutout.reset()


func _on_settings() -> void:
	var low := int(Game.setting("quality")) == 0
	var world := Parts.vertex_material()
	Cutout.set_quality(low)
	# The world material survives level and quality changes.
	var painted: bool = place != "cave" and Style.V2[place]
	for key: String in ["top_strength", "side_strength"]:
		world.set_shader_parameter(key, PLACES[place].world.get(key, 0.0))
	for key: String in ["top_tint", "side_tint", "under_tint"]:
		world.set_shader_parameter(key, PLACES[place].world.get(key, Color.WHITE))
	if low:
		world.set_shader_parameter("pale_soft", PLACES[place].world.pale_soft if painted else 0.0)
	world.set_shader_parameter("detail_strength", PLACES[place].world.get("detail_strength", 1.0))
	var treatment: int = TERRAIN_TONES.get(place, 0)
	world.set_shader_parameter("treatment", treatment if painted else 0)
	if _cloud_paint:
		var drift := 18.0 if place == "sky" else 10.0
		_cloud_paint.set_shader_parameter("drift_amount", drift * (0.5 if Motion.reduced() else 1.0))
	PlayerModel._shared_material().shader = Parts.PLAIN_SHADER if low else PlayerModel.FIGURE_SHADER
	if sun:
		var sun_boost := 1.55 if painted else LOW_SUN
		sun.light_energy = PLACES[place].sun[1] * (sun_boost if low else 1.0)
	if environment:
		var ambient_boost := 1.12 if painted else LOW_AMBIENT
		environment.ambient_light_energy = PLACES[place].ambient[1] * (ambient_boost if low else 1.0)
	if _petals:
		_petals.visible = not low
		_petals.emitting = not low
	set_process(not low and environment != null)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d() if _petals else null
	if camera:
		_petals.global_position = camera.global_position - camera.global_basis.z * 8.0
	environment.sky_rotation.y = deg_to_rad(DRIFT) * sin(_time * TAU / DRIFT_PERIOD)
