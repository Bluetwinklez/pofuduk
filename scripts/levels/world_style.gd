extends RefCounted
## Visual switches and palettes. The village uses the existing hub id.

const VILLAGE_NEW := {
	"land": true, "paving": true, "gates": true, "rings": true,
	"houses": true, "fountain": true, "market": true, "lamps": true,
	"boards": true, "planting": true, "horizon": true, "cloth": true, "sweep": true,
}

const V2 := {
	"meadow": true, "snow": true, "forest": false, "desert": false,
	"sky": true, "lantern": true, "cave": true, "palm": true, "hub": VILLAGE_NEW["land"],
}

const NEW_LOOK := {
	"gate": true, "checkpoint": true, "crate": true, "spring": true, "goal": false,
}

## Cliff depth is [upper tier, lower tier]. Crest radii describe the distant silhouette.
const ROWS := {
	"meadow": {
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
		"seed": 1503, "ground": Color("639e67"), "ground_shade": Color("43836a"), "lip": Color("64a881"),
		"rock": Color("885980"), "rock_base": Color("654562"), "path": Color("d5b49b"), "wood": Color("9a644c"),
		"soil": Color("ac765a"), "accent": Color("7cf5d0"),
		"lip_width": 0.21, "lip_tongues": Vector2(0.18, 0.44), "depth": Vector2(1.65, 5.2),
		"wedges": 8, "kerb_model": 0, "stone_density": 0.9, "crest_tint": Color("b770a8"),
		"horizon": Color("79769f"), "crest": Vector3(0.4, 1.4, 0.88), "far_motif": &"canopy",
		"gate_post": Color("A695B2"), "gate_door": Color("B49A80"),
	},
	"desert": {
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
		"seed": 1506, "ground": Color("367c57"), "ground_shade": Color("235d50"), "lip": Color("3d8865"),
		"rock": Color("8a7da4"), "rock_base": Color("47436e"), "path": Color("e8c9ab"), "wood": Color("b47a65"),
		"accent": Color("ffd36b"), "crest_tint": Color("cf9294"), "horizon": Color("716ca9"),
		"depth": Vector2(1.6, 6.8), "wedges": 5, "kerb_model": 1, "stone_density": 1.0,
		"kerb_color": Color("b5a3c4"), "path_stone": Color("c4b5d0"),
		"crest": Vector3(1.05, 0.85, 0.35), "far_motif": &"eaves",
		"gate_post": Color("A6A0C5"), "gate_door": Color("BD9C87"),
	},
	"palm": {
		"seed": 1508, "ground": Color("6bb83a"), "ground_shade": Color("529b2d"), "lip": Color("4a8c28"),
		"lip_shade": Color("397222"),
		"rock": Color("876b73"), "rock_base": Color("764d3b"), "path": Color("f6c366"), "wood": Color("c4753c"),
		"accent": Color("ff5c40"), "crest_tint": Color("72a452"), "horizon": Color("d49ea8"),
		"depth": Vector2(2.0, 3.8), "wedges": 2, "kerb_model": 0, "stone_density": 0.0,
		"lip_width": 0.12, "lip_drop": 0.06, "lip_face": 0.22, "lip_sag": 0.18,
		"gate_post": Color("e9a657"), "gate_door": Color("21b6a4"),
	},
	"cave": {
		"seed": 1507, "ground": Color("ab939f"), "ground_shade": Color("948090"), "lip": Color("9b8bb8"),
		"lip_shade": Color("5f548c"), "rock": Color("4b4179"), "rock_base": Color("252248"),
		"path": Color("d8c8cc"), "wood": Color("8e7db0"), "accent": Color("67efef"),
		"crest_tint": Color("7d6fb5"), "horizon": Color("2a2e62"),
		"depth": Vector2(1.8, 4.2), "wedges": 4, "kerb_model": 0, "stone_density": 0.9,
		"lip_width": 0.10, "lip_drop": 0.05, "lip_face": 0.17, "lip_sag": 0.14, "lip_hem_inset": 0.06,
		"cliff_tris_per_metre": 5.2, "cliff_lip_shadow": 0.24, "wedge_share": 0.35,
		"boulder_step": 4.8, "boulder_crown": Color("6c5fa0"),
		"kerb_color": Color("9d8dc0"),
		"gate_post": Color("a9b4dc"), "gate_door": Color("8a76ba"),
	},
	"hub": {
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
