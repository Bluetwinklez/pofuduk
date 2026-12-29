extends RefCounted
## Visual switches and palettes. The village uses the existing hub id.

const Parts := preload("res://scripts/level_parts.gd")

const VILLAGE_NEW := {
	"land": true, "paving": true, "gates": true, "rings": true,
	"houses": true, "fountain": true, "market": true, "lamps": true,
	"boards": true, "planting": true, "horizon": true, "cloth": true, "sweep": true,
}

const V2 := {
	"meadow": true, "snow": true, "forest": true, "desert": true,
	"sky": true, "lantern": true, "cave": true, "palm": true, "hub": VILLAGE_NEW["land"],
}

const NEW_LOOK := {
	"gate": true, "cage": true, "checkpoint": true, "crate": true, "spring": true, "goal": false,
}

## Earlier colours for comparison with the place switch off.
## Cliff depth is [upper tier, lower tier]. Crest radii describe the distant silhouette.
const PREVIOUS := {
	"meadow": {
		"sky_top": Color(0.13, 0.46, 0.92), "sky_horizon": Color(0.74, 0.91, 1.0),
		"seed": 1501, "ground": Color("69a53a"), "ground_shade": Color("589434"), "lip": Color("589434"),
		"rock": Color("a89a8c"), "rock_base": Color("8a7f8c"), "path": Color("c99763"), "wood": Color("ae7849"),
		"accent": Color("ffd23f"), "crest_tint": Color("4fa43c"), "horizon": Color("8395b5"),
		"depth": Vector2(1.62, 3.6), "wedges": 3, "kerb_model": 0, "stone_density": 1.0,
		"cliff_rock_width": Vector2(2.3, 3.5), "cliff_bulge": Vector2(0.34, 0.53),
		"lip_width": 0.37, "lip_tongues": Vector2(0.15, 0.5),
		"path_stone": Color("a29489"), "path_slab": Vector2(0.72, 1.50), "path_relief": 0.072,
		"crest": Vector3(0.55, 1.3, 0.75), "far_motif": &"canopy",
		"gate_post": Color.WHITE, "gate_door": Color.WHITE,
	},
	"snow": {
		"sky_top": Color(0.11, 0.46, 0.92), "sky_horizon": Color(0.78, 0.91, 1.0),
		"seed": 1502, "ground": Color("e4e8ef"), "ground_shade": Color("b0caee"), "lip": Color("e4ecfa"),
		"rock": Color("6fd3f0"), "rock_base": Color("3395d8"), "path": Color("d3e3f5"), "wood": Color("8a5a3c"),
		"accent": Color("e5484d"), "crest_tint": Color("b5e9fa"), "horizon": Color("9bb8d2"),
		"depth": Vector2(1.25, 4.6), "wedges": 6, "kerb_model": 1, "stone_density": 0.90,
		"lip_width": 0.32, "lip_drop": 0.08, "lip_face": 0.22, "lip_sag": 0.20, "lip_shade": Color("9cc0ea"),
		"cliff_tris_per_metre": 5.35, "cliff_lip_shadow": 0.28, "wedge_share": 0.58,
		"boulder_step": 5.2, "boulder_crown": Color("d8f4ff"),
		"kerb_step": 3.8, "kerb_tint": Color("d8f3ff"), "kerb_height": Vector2(0.08, 0.22),
		"kerb_drop": Vector2(0.24, 0.38), "kerb_wide": Vector2(0.34, 0.48),
		"path_stone": Color("9ab8de"), "path_slab": Vector2(0.82, 1.45), "path_relief": 0.055,
		"crest": Vector3(0.85, 0.48, 0.06), "far_motif": &"star",
		"gate_post": Color("D5E1EF"), "gate_door": Color("B8C8D7"),
	},
	"forest": {
		"sky_top": Color(0.36, 0.48, 0.76), "sky_horizon": Color(1.0, 0.68, 0.60),
		"seed": 1503, "ground": Color("639e67"), "ground_shade": Color("43836a"), "lip": Color("64a881"),
		"rock": Color("885980"), "rock_base": Color("654562"), "path": Color("d5b49b"), "wood": Color("9a644c"),
		"soil": Color("ac765a"), "accent": Color("7cf5d0"),
		"lip_width": 0.21, "lip_tongues": Vector2(0.18, 0.44), "depth": Vector2(1.65, 5.2),
		"wedges": 8, "kerb_model": 0, "stone_density": 0.9, "crest_tint": Color("b770a8"),
		"horizon": Color("79769f"), "crest": Vector3(0.4, 1.4, 0.88), "far_motif": &"canopy",
		"gate_post": Color("A695B2"), "gate_door": Color("B49A80"),
	},
	"desert": {
		"sky_top": Color(0.04, 0.60, 0.92), "sky_horizon": Color(0.80, 0.88, 0.95),
		"seed": 1504, "ground": Color("f5bf76"), "ground_shade": Color("e9aa65"), "lip": Color("fbd395"),
		"rock": Color("d9966c"), "rock_base": Color("b5725a"), "stratum": Color("f0c08e"),
		"path": Color("ce825d"), "wood": Color("a06d4c"),
		"accent": Color("ffc933"), "crest_tint": Color("d6a27a"), "horizon": Color("ac8fa6"),
		"depth": Vector2(1.9, 4.9), "wedges": 6, "kerb_model": 2, "stone_density": 1.0,
		"path_stone": Color("cc805f"), "path_slab": Vector2(1.45, 2.05), "path_relief": 0.047,
		"crest": Vector3(1.05, 0.72, 0.43), "far_motif": &"sun",
		"gate_post": Color("E0A47C"), "gate_door": Color("D6AB75"),
	},
	"sky": {
		"sky_top": Color("659fe6"), "sky_horizon": Color("b4bceb"),
		"seed": 1505, "ground": Color("ab97d3"), "ground_shade": Color("9d89c6"), "lip": Color("efdcba"),
		"rock": Color("bc9ecc"), "rock_base": Color("9677ad"), "path": Color("b49ac9"), "wood": Color("b58a81"),
		"accent": Color("ffc94d"), "crest_tint": Color("cad9f1"), "horizon": Color("bac7e7"),
		"depth": Vector2(1.45, 4.6), "wedges": 5, "kerb_model": 0, "stone_density": 0.92,
		"cliff_rock_width": Vector2(2.5, 4.5), "cliff_bulge": Vector2(0.08, 0.20),
		"kerb_color": Color("f3e0bd"),
		"path_slab": Vector2(0.9, 1.65), "path_relief": 0.038, "path_stone": Color("d3c0e3"), "path_rim": 0.4,
		"crest": Vector3(0.86, 0.73, 0.1), "far_motif": &"roof",
		"gate_post": Color("E0D9EC"), "gate_door": Color("D8BFC4"),
	},
	"lantern": {
		"sky_top": Color(0.17, 0.18, 0.42), "sky_horizon": Color(0.49, 0.39, 0.64),
		"seed": 1506, "ground": Color("367c57"), "ground_shade": Color("235d50"), "lip": Color("3d8865"),
		"rock": Color("8a7da4"), "rock_base": Color("47436e"), "path": Color("e8c9ab"), "wood": Color("b47a65"),
		"accent": Color("ffd36b"), "crest_tint": Color("cf9294"), "horizon": Color("716ca9"),
		"depth": Vector2(1.6, 6.8), "wedges": 5, "kerb_model": 1, "stone_density": 1.0,
		"kerb_color": Color("b5a3c4"), "path_stone": Color("c4b5d0"),
		"crest": Vector3(1.05, 0.85, 0.35), "far_motif": &"eaves",
		"gate_post": Color("A6A0C5"), "gate_door": Color("BD9C87"),
	},
	"palm": {
		"sky_top": Color("6da8ec"), "sky_horizon": Color("ffd5aa"),
		"seed": 1508, "ground": Color("6bb83a"), "ground_shade": Color("529b2d"), "lip": Color("4a8c28"),
		"lip_shade": Color("397222"),
		"rock": Color("825f5b"), "rock_base": Color("593c32"), "path": Color("f6c366"), "wood": Color("c4753c"),
		"accent": Color("ff5c40"), "crest_tint": Color("72a452"), "horizon": Color("d49ea8"),
		"depth": Vector2(2.0, 3.8), "wedges": 2, "kerb_model": 0, "stone_density": 0.0,
		"lip_width": 0.16, "lip_drop": 0.06, "lip_face": 0.26, "lip_sag": 0.22,
		"gate_post": Color("e9a657"), "gate_door": Color("21b6a4"),
	},
	"hub": {
		"sky_top": Color(0.16, 0.53, 0.93), "sky_horizon": Color(0.67, 0.87, 1.0),
		"seed": 15727, "ground": Color("83b74b"), "ground_shade": Color("709d47"), "lip": Color("86b64e"),
		"rock": Color("b2a08e"), "rock_base": Color("97898a"), "path": Color("d5aa75"), "wood": Color("8a5a3c"),
		"accent": Color("ed9e54"), "crest_tint": Color("98bf9e"), "horizon": Color("91afd0"),
		"depth": Vector2(1.55, 4.5), "wedges": 5, "kerb_model": 2, "stone_density": 1.0,
		"cliff_rock_width": Vector2(3.2, 5.2), "cliff_bulge": Vector2(0.18, 0.36),
		"lip_width": 0.34, "lip_tongues": Vector2(0.16, 0.42),
		"kerb_color": Color("b9a28f"), "far_islands_per_depth": 6,
		"path_stone": Color("e4be97"), "path_slab": Vector2(0.87, 1.50), "path_relief": 0.049,
		"crest": Vector3(0.86, 0.68, 0.38), "far_motif": &"sails",
		"gate_post": Color.WHITE, "gate_door": Color.WHITE,
	},
}

## The four optional land treatments are selected on a copy of the row by the map.
const ROWS := {
	"meadow": {
		"plant": Color("2f7a45"), "structure_light": Color("f6ead0"), "structure_dark": Color("9a5f3c"),
		"water": Color("39b6d8"), "sky_top": Color("3187db"), "sky_horizon": Color("b6def9"),
		"worn_path": false, "dark_lip": false, "soft_patches": false, "edge_blocks": false,
		"seed": 1501, "ground": Color("7fb544"), "ground_shade": Color("5f9a3a"), "lip": Color("3f8a46"),
		"rock": Color("d9c7a0"), "rock_base": Color("a8926c"), "path": Color("c29b70"), "wood": Color("9a5f3c"),
		"accent": Color("e5483b"), "crest_tint": Color("2f7a45"), "horizon": Color("b6def9"),
		"depth": Vector2(1.62, 3.6), "wedges": 3, "kerb_model": 0, "stone_density": 1.0,
		"cliff_rock_width": Vector2(2.3, 3.5), "cliff_bulge": Vector2(0.34, 0.53),
		"lip_width": 0.37, "lip_tongues": Vector2(0.15, 0.5),
		"path_stone": Color("c9b79a"), "path_slab": Vector2(0.72, 1.50), "path_relief": 0.055,
		"crest": Vector3(0.55, 1.3, 0.75), "far_motif": &"canopy",
		"gate_post": Color("9a5f3c"), "gate_door": Color("9a5f3c"),
	} if V2["meadow"] else PREVIOUS["meadow"],
	"snow": {
		"plant": Color("1f5b57"), "structure_light": Color("c8452f"), "structure_dark": Color("6b3b2a"),
		"water": Color("6fd6ee"), "sky_top": Color("307cce"), "sky_horizon": Color("b8dafa"),
		"worn_path": false, "dark_lip": false, "soft_patches": false, "edge_blocks": false,
		"seed": 1502, "ground": Color("bccfe4"), "ground_shade": Color("7695c5"), "lip": Color("a9c2ea"),
		"rock": Color("627da3"), "rock_base": Color("394f72"), "path": Color("e2eaf5"), "wood": Color("845039"),
		"accent": Color("ffc65a"), "crest_tint": Color("1f5b57"), "horizon": Color("b8dafa"),
		"depth": Vector2(1.25, 4.6), "wedges": 6, "kerb_model": 1, "stone_density": 0.90,
		"lip_width": 0.32, "lip_drop": 0.08, "lip_face": 0.22, "lip_sag": 0.20, "lip_shade": Color("a9c2ea"),
		"cliff_tris_per_metre": 5.35, "cliff_lip_shadow": 0.28, "wedge_share": 0.58,
		"boulder_step": 5.2, "boulder_crown": Color("7e93b8"),
		"kerb_step": 3.8, "kerb_tint": Color("7e93b8"), "kerb_height": Vector2(0.08, 0.22),
		"kerb_drop": Vector2(0.24, 0.38), "kerb_wide": Vector2(0.34, 0.48),
		"path_stone": Color("4c5f8a"), "path_slab": Vector2(0.82, 1.45), "path_relief": 0.055,
		"crest": Vector3(0.85, 0.48, 0.06), "far_motif": &"star",
		"gate_post": Color("845039"), "gate_door": Color("845039"),
	} if V2["snow"] else PREVIOUS["snow"],
	"forest": {
		"plant": Color("1e4d4a"), "structure_light": Color("f6e7c8"), "structure_dark": Color("d8432f"),
		"water": Color("2f8f86"), "sky_top": Color("245750"), "sky_horizon": Color("6aa892"),
		"path_width": 3.4, "lip_fade": 2.2, "worn_path": true, "dark_lip": true, "soft_patches": true, "edge_blocks": false,
		"seed": 1503, "ground": Color("5e8a3c"), "ground_shade": Color("356446"), "lip": Color("2c6b4a"),
		"rock": Color("6e5a4a"), "rock_base": Color("3f3029"), "path": Color("b18b59"), "wood": Color("865236"),
		"soil": Color("3f3029"), "accent": Color("7cf5d0"),
		"lip_width": 0.21, "lip_tongues": Vector2(0.18, 0.44), "depth": Vector2(1.65, 5.2),
		"wedges": 8, "kerb_model": 0, "stone_density": 0.9, "crest_tint": Color("1e4d4a"),
		"horizon": Color("6aa892"), "crest": Vector3(0.4, 1.4, 0.88), "far_motif": &"canopy",
		"gate_post": Color("865236"), "gate_door": Color("865236"),
	} if V2["forest"] else PREVIOUS["forest"],
	"desert": {
		"plant": Color("5e8f4a"), "structure_light": Color("f7ebd3"), "structure_dark": Color("b5633f"),
		"water": Color("1fa7a0"), "sky_top": Color("2168bb"), "sky_horizon": Color("c7e4fa"),
		"worn_path": true, "dark_lip": true, "soft_patches": true, "edge_blocks": true,
		"seed": 1504, "ground": Color("e9a860"), "ground_shade": Color("b96c42"), "lip": Color("c27a45"),
		"rock": Color("c9774d"), "rock_base": Color("90482f"), "stratum": Color("e19265"),
		"path": Color("e7b17a"), "wood": Color("914b2e"),
		"accent": Color("1fa7a0"), "crest_tint": Color("5e8f4a"), "horizon": Color("c7e4fa"),
		"depth": Vector2(1.9, 4.9), "wedges": 6, "kerb_model": 2, "stone_density": 1.0,
		"path_stone": Color("a8553f"), "path_slab": Vector2(1.45, 2.05), "path_relief": 0.047,
		"crest": Vector3(1.05, 0.72, 0.43), "far_motif": &"sun",
		"gate_post": Color("914b2e"), "gate_door": Color("914b2e"),
	} if V2["desert"] else PREVIOUS["desert"],
	"sky": {
		"plant": Color("4fa06a"), "structure_light": Color("ffffff"), "structure_dark": Color("2f56b8"),
		"water": Color("eaf2ff"), "sky_top": Color("307bd5"), "sky_horizon": Color("c0e2ff"),
		"worn_path": false, "dark_lip": false, "soft_patches": false, "edge_blocks": false,
		"seed": 1505, "ground": Color("e9e4da"), "ground_shade": Color("a5add4"), "lip": Color("b9c8ee"),
		"rock": Color("e0d9cc"), "rock_base": Color("8a91bd"), "path": Color("e9e4da"), "wood": Color("89613f"),
		"accent": Color("f2b632"), "crest_tint": Color("4fa06a"), "horizon": Color("c0e2ff"),
		"depth": Vector2(1.45, 4.6), "wedges": 5, "kerb_model": 0, "stone_density": 0.92,
		"cliff_rock_width": Vector2(2.5, 4.5), "cliff_bulge": Vector2(0.08, 0.20),
		"kerb_color": Color("dce4f7"),
		"path_slab": Vector2(0.9, 1.65), "path_relief": 0.038, "path_stone": Color("8fa3d6"), "path_rim": 0.4,
		"crest": Vector3(0.86, 0.73, 0.1), "far_motif": &"roof",
		"gate_post": Color("89613f"), "gate_door": Color("89613f"),
	} if V2["sky"] else PREVIOUS["sky"],
	"lantern": {
		"plant": Color("1f6b57"), "structure_light": Color("e9dfc6"), "structure_dark": Color("c8372d"),
		"water": Color("23306b"), "sky_top": Color("12143a"), "sky_horizon": Color("3b3f86"),
		"worn_path": false, "dark_lip": false, "soft_patches": false, "edge_blocks": false,
		"seed": 1506, "ground": Color("427a55"), "ground_shade": Color("29594a"), "lip": Color("1e3f4a"),
		"rock": Color("566581"), "rock_base": Color("323e61"), "path": Color("936a52"), "wood": Color("91563b"),
		"accent": Color("ff9a3c"), "crest_tint": Color("1f6b57"), "horizon": Color("3b3f86"),
		"depth": Vector2(1.6, 6.8), "wedges": 5, "kerb_model": 1, "stone_density": 1.0,
		"kerb_color": Color("b9a680"), "path_stone": Color("d9b888"),
		"crest": Vector3(1.05, 0.85, 0.35), "far_motif": &"eaves",
		"gate_post": Color("91563b"), "gate_door": Color("91563b"),
	} if V2["lantern"] else PREVIOUS["lantern"],
	"palm": {
		"plant": Color("2e9b57"), "structure_light": Color("f4e3c0"), "structure_dark": Color("8c5a3a"),
		"water": Color("1fb5c4"), "sky_top": Color("3fa0e8"), "sky_horizon": Color("fff0d2"),
		"deep_water": Color("126c9c"),
		"worn_path": true, "dark_lip": true, "soft_patches": true, "edge_blocks": false,
		"seed": 1508, "ground": Color("d7b582"), "ground_shade": Color("d9a86c"), "lip": Color("d9a86c"),
		"lip_shade": Color("d9a86c"),
		"rock": Color("6b4e4a"), "rock_base": Color("3a2c33"), "path": Color("dfbf8d"), "wood": Color("8c5a3a"),
		"accent": Color("e63e5c"), "crest_tint": Color("2e9b57"), "horizon": Color("fff0d2"),
		"depth": Vector2(2.0, 3.8), "wedges": 2, "kerb_model": 0, "stone_density": 0.0,
		"lip_width": 0.16, "lip_drop": 0.06, "lip_face": 0.26, "lip_sag": 0.22,
		"gate_post": Color("8c5a3a"), "gate_door": Color("8c5a3a"),
	} if V2["palm"] else PREVIOUS["palm"],
	"cave": {
		"seed": 1507, "ground": Color("615b77"), "ground_shade": Color("414058"), "lip": Color("414058"),
		"lip_shade": Color("342f50"), "rock": Color("574e73"), "rock_base": Color("342f50"),
		"path": Color("856e64"), "wood": Color("8a5a34"), "accent": Color("4ee3e0"),
		"crest_tint": Color("574e73"), "horizon": Color("141026"),
		"depth": Vector2(1.8, 4.2), "wedges": 4, "kerb_model": 0, "stone_density": 0.9,
		"lip_width": 0.10, "lip_drop": 0.05, "lip_face": 0.17, "lip_sag": 0.14, "lip_hem_inset": 0.06,
		"cliff_tris_per_metre": 5.2, "cliff_lip_shadow": 0.24, "wedge_share": 0.35,
		"boulder_step": 4.8, "boulder_crown": Color("574e73"),
		"kerb_color": Color("615b77"),
		"gate_post": Color("8a5a34"), "gate_door": Color("5e3a22"),
	},
	"hub": {
		"plant": Color("3f8f4f"), "structure_light": Color("fff1d6"), "structure_dark": Color("d9603b"),
		"water": Color("3fb4d6"), "sky_top": Color("5fb4f0"), "sky_horizon": Color("dcebf2"),
		"worn_path": true, "dark_lip": true, "soft_patches": true, "edge_blocks": true,
		"seed": 15727, "ground": Color("86b84c"), "ground_shade": Color("5e9440"), "lip": Color("5e9440"),
		"rock": Color("e6d2ae"), "rock_base": Color("b99a72"), "path": Color("dfc49f"), "wood": Color("905834"),
		"accent": Color("2e8c8a"), "crest_tint": Color("3f8f4f"), "horizon": Color("dcebf2"),
		"depth": Vector2(1.55, 4.5), "wedges": 5, "kerb_model": 2, "stone_density": 1.0,
		"cliff_rock_width": Vector2(3.2, 5.2), "cliff_bulge": Vector2(0.18, 0.36),
		"lip_width": 0.34, "lip_tongues": Vector2(0.16, 0.42),
		"kerb_color": Color("e6d2ae"), "far_islands_per_depth": 6,
		"path_stone": Color("b99a72"), "path_slab": Vector2(0.87, 1.50), "path_relief": 0.049,
		"crest": Vector3(0.86, 0.68, 0.38), "far_motif": &"sails",
		"gate_post": Color("905834"), "gate_door": Color("905834"),
	} if V2["hub"] else PREVIOUS["hub"],
}


# Keep one painted copy per model and place. The source meshes also serve the cave.
static var _toys: Dictionary = {}


static func toy(model_name: String) -> ArrayMesh:
	var place := "hub" if Game.in_hub else Game.level_id()
	if place == "cave" or not V2.get(place, true):
		return null
	var key := place + "/" + model_name
	if _toys.has(key):
		return _toys[key]
	var source := Parts.model(model_name)
	if source == null or source.get_surface_count() != 1:
		return null
	var row: Dictionary = ROWS.get(place, ROWS["meadow"])
	var wood: Color = row.wood
	if model_name == "shared_door" or model_name == "shared_post":
		wood = Color("c98a45").lerp(wood, 0.18)
	var trim: Color = row.structure_dark
	var accent: Color = row.accent
	var arrays := source.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var ink: Color = colors[i]
		var tone := wood
		if model_name == "flag_wa6":
			tone = accent.lerp(Color("ffedbd"), clampf(ink.g * 1.4 - 0.18, 0.0, 0.5))
			tone = tone.darkened(0.34 * (1.0 - ink.r))
		elif model_name == "spring_wa6":
			if ink.b > ink.r:
				tone = wood.lerp(trim, 0.4).darkened(0.18 if ink.r > 0.3 else 0.04)
			else:
				tone = accent.lerp(row.structure_light, clampf(ink.g - 0.48, 0.0, 0.4))
		elif model_name == "shared_cage":
			tone = Color("f6b62f") if ink.r > 0.5 else Color("ce8226")
			if ink.g > ink.r:
				tone = accent
		elif ink.g > ink.r:
			# Painted caps, roof and door badges.
			tone = accent
		elif ink.r < 0.5:
			tone = wood.lerp(trim, 0.18).darkened(0.32)
		else:
			tone = wood.lightened(0.10 if ink.r > 0.67 else 0.02)
		colors[i] = Color(tone, Parts.MODEL_ALPHA)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Parts.vertex_material())
	_toys[key] = mesh
	return mesh
