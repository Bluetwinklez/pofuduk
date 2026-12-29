# Village (`art/v3/`) Model Notes

All 19 models are written in Sculta using only features observed in `art/v3/cave_*.sculta` and `art/v3/shared_*.sculta` (`loft`, `extrude2d`, `box`, `cyl`, `icosphere`, `add`, `cut`, `move`, `rot`, `scale`, `smooth`, `mat`, `def`, list comprehensions). Colours are sRGB `(r, g, b)` fractions following `build/redesign18/PLAN.md` §2.2.

In Sculta coordinates, `+Z` is up and `-Y` is front. Origin is at floor centre (`z = 0`) for all models except `village_sails.sculta`, whose origin is at the hub centre with turning axis `Y`. All parts are `>= 0.12 m` thick, without brick geometry or touching coplanar faces.

## Per-file summary

| File | Approx. Size (W × D × H, m) | Est. Triangles (Cap) | Glowing (`glow_*`) Parts | Doubts / Notes |
|---|---|---|---|---|
| `village_mill.sculta` | 5.3 × 5.7 × 14.0 | ~712 (800) | None | Balcony sits at `z = 4.35..5.30 m` so 4.5 m sails centred at `z = 10.20 m` clear it by ~0.4 m; verify sail mount offset `(0, -1.88, 10.20)` in `level_hub.gd` and run `--strict` export to confirm triangle count. |
| `village_sails.sculta` | 9.0 × 0.40 × 9.0 | ~224 (260) | None | Turning axis `Y`, origin at hub centre; verify rotation direction/blade sweep clearance near mill tower eaves. |
| `village_house_a.sculta` | 5.5 × 3.7 × 5.0 | ~464 (550) | None | Low wide cottage + side lean-to wing; verify roof coin height (`4.45 m` in `level_hub.gd`?) when placing `HOUSES`. |
| `village_house_b.sculta` | 5.0 × 4.8 × 6.5 | ~504 (550) | None | Medium cottage + projecting front cross-gable entry; steeper roof (`6.12 m` ridge, `6.50 m` chimney). |
| `village_house_c.sculta` | 5.3 × 4.3 × 8.0 | ~494 (550) | None | Tall two-story cottage + left stair bay and upper front jetty (`7.66 m` ridge, `8.00 m` chimney). |
| `village_well.sculta` | 5.0 × 5.0 × 2.6 | ~492 (600) | None | Uses `cut()` for hollow lower basin, rim, and upper bowl (NO water); exact exported triangle count after CSG should be verified during `--strict` export. |
| `village_door_meadow.sculta` | 5.0 × 0.9 × 4.95 | ~320 (350) | None | Inner clearance `>= 3.32 × 3.46 m`; plate `2.6 × 0.6 m` front at `y = -0.52`. |
| `village_door_snow.sculta` | 5.0 × 0.96 × 5.18 | ~248 (350) | None | Icicles placed at `|x| >= 1.69 m` outside the `3.2 × 3.4 m` inner opening; snow cap depth `0.96 m` (`0.03 m` proud of `0.90 m` gable). |
| `village_door_forest.sculta` | 5.0 × 0.9 × 5.18 | ~284 (350) | None | Wide mushroom cap scaled to `0.90 m` depth; check `spots` embedding on curved cap during `--strict` visual inspect. |
| `village_door_desert.sculta` | 5.0 × 0.94 × 5.20 | ~196 (350) | None | Sun disc crowns top centre at `z = 4.62..5.20 m`; turquoise band `0.02 m` proud of `0.90 m` lintel. |
| `village_door_sky.sculta` | 5.0 × 0.9 × 5.20 | ~280 (350) | None | Twin blue cones reach `5.20 m` with finials; asymmetric small cloud on right shoulder. |
| `village_door_lantern.sculta` | 5.0 × 0.9 × 5.10 | ~268 (350) | `lamp_l`, `lamp_r` (`glow_lantern`) | Glowing lanterns hang at `x = ±2.05, y = -0.62` outside the `3.2 m` opening. |
| `village_door_cave.sculta` | 5.0 × 0.9 × 5.15 | ~316 (350) | `crystals` (`glow_crystal`) | Five cyan crystals point clear of the `3.2 × 3.4 m` opening; check `plate` contrast against dark rock in hub. |
| `village_door_palm.sculta` | 5.0 × 0.9 × 5.14 | ~304 (350) | None | Four segmented bamboo posts, layered thatch roof, two palm fronds and hibiscus blossoms. |
| `village_stand.sculta` | 4.1 × 2.5 × 3.2 | ~288 (320) | None | Striped teal/cream roof slopes to front (`-Y`) with scalloped flaps; verify counter height (`0.98 m`) for shop hats. |
| `village_kiosk.sculta` | 4.16 × 1.12 × 3.56 | ~176 (260) | None | Two blank cream panels (`1.36 × 1.58 m` each) side by side under a small curved terracotta tiled roof. |
| `village_light.sculta` | 0.84 × 0.84 × 3.40 | ~148 (180) | `lantern` (`glow_lamp`) | Radially symmetric so arbitrary placement yaws in `level_hub.gd` read identically. |
| `village_planter.sculta` | 1.48 × 1.48 × 1.06 | ~196 (220) | None | Smooth leafy mound (`icosphere subdiv=1`) with three large bevelled terracotta/cream blossoms. |
| `village_tree.sculta` | 3.6 × 3.4 × 5.0 | ~272 (320) | None | Three unequal `icosphere subdiv=1` leaf masses on a slightly leaning tapered trunk. |

## Palette notes (sRGB)

- **Village** (`mill`, `sails`, `house_*`, `well`, `stand`, `kiosk`, `light`, `planter`, `tree`): plaster/cloth `#FFF1D6` `(1.000, 0.945, 0.839)`, stone `#E6D2AE` `(0.902, 0.824, 0.682)`, stone dark `#B99A72` `(0.725, 0.604, 0.447)`, roof `#D9603B` `(0.851, 0.376, 0.231)`, roof dark `#B8492A` `(0.722, 0.286, 0.165)`, timber `#905834` `(0.565, 0.345, 0.204)`, timber dark `#5C361E` `(0.361, 0.212, 0.118)`, teal accent `#2E8C8A` `(0.180, 0.549, 0.541)`, plant `#3F8F4F` `(0.247, 0.561, 0.310)`, lamp glow `#FFC65A` `(1.000, 0.776, 0.353)`.
- **Doors**: each `village_door_<level>.sculta` uses its target level's palette row from `build/redesign18/PLAN.md` §2.2, keeping `glow_*` limited to `village_door_lantern` (`glow_lantern`) and `village_door_cave` (`glow_crystal`).

## Export & camera checks still needed

1. Models were authored with file tools only (no Sculta CLI or Godot run in this session), so `--strict --critique --scene` export, exact CSG triangle count on `village_well.sculta`, and `r_camera_wall -- only=hub` clearance on the eight `village_door_*` arches remain to be verified during integration.
2. Confirm `portal_board` / gate `NameLabel` alignment against the `2.6 × 0.6 m` plate (`y = -0.52`, `z ≈ 3.55..4.15`) and `SIZE` scaling in `scripts/things/level_portal.gd`.
