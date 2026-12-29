# Night of Lanterns — Model Notes (`art/v3/night_*.sculta`)

All dimensions are in metres with `z` up, origin at floor centre (`z = 0`), front facing `-Y` (Godot `+Z`).
All parts keep minimum thickness >= 0.12 m, use overlapping joints (no coplanar faces), and keep large surfaces at or above `#3A4657` (`0.227, 0.275, 0.341`) in sRGB. Glowing materials use `glow_paper` (`#FFC46B`).

Note: Sculta/Godot CLI tools were not executed in this environment, so triangle counts below are analytical estimates from primitive counts (`loft`, `extrude2d`, `box`, `cyl`).

## Summary

| File | Approx Size (W x D x H, m) | Est. Triangles | Budget | Main Materials |
|---|---:|---:|---:|---|
| `night_great.sculta` | 7.8 x 7.8 x 17.0 (base 6.0 x 6.0) | ~1,200–1,290 | 1,300 | `vermilion`, `vermilion_shade`, `roof_tile`, `roof_ridge`, `stone`, `stone_shade`, `dark_rib`, `gold`, `glow_paper` |
| `night_gate.sculta` | 9.04 x 0.92 x 6.46 (opening 5.24 x 4.65) | ~200–224 | 260 | `vermilion`, `vermilion_shade`, `roof_tile`, `stone_shade`, `gold` |
| `night_stone.sculta` | 1.10 x 1.10 x 1.80 | ~216–232 | 240 | `stone`, `stone_shade`, `glow_paper` |
| `night_post.sculta` | 1.43 x 0.80 x 3.20 (lantern 0.80) | ~176–192 | 200 | `wood`, `stone_shade`, `dark_rib`, `glow_paper` |
| `night_string.sculta` | 7.24 x 0.60 x 1.78 (span 7.0, sag 0.9) | ~244–276 | 300 | `wood`, `dark_rib`, `glow_paper` |
| `night_pine_a.sculta` | 3.88 x 3.28 x 7.50 | ~356–376 | 420 | `wood`, `pine`, `pine_shade` |
| `night_pine_b.sculta` | 2.92 x 2.56 x 4.50 | ~224–236 | 300 | `wood`, `pine`, `pine_shade` |
| `night_blossom.sculta` | 4.30 x 3.20 x 6.00 | ~368–388 | 420 | `wood`, `blossom`, `blossom_shade` |
| `night_house.sculta` | 5.30 x 4.24 x 4.80 (footprint 4.9 x 3.9) | ~316–332 | 480 | `wood`, `stone_shade`, `roof_tile`, `roof_ridge`, `glow_paper` |
| `night_bridge.sculta` | 4.00 x 0.36 x 1.00 | ~140–144 | 160 | `vermilion`, `vermilion_shade`, `gold` |
| `night_river_a.sculta` | 2.60 x 2.14 x 0.50 | ~72–80 | 90 | `stone`, `stone_shade` |
| `night_river_b.sculta` | 2.00 x 1.70 x 0.50 | ~72–80 | 90 | `stone`, `stone_shade` |
| `night_reeds.sculta` | 1.12 x 0.90 x 1.58 | ~136–156 | 160 | `moss`, `pine`, `pine_shade`, `wood` |
| `night_rocks.sculta` | 3.02 x 1.60 x 1.24 | ~138–162 | 200 | `stone`, `stone_shade`, `moss` |

## Per-File Notes and Doubts

- **`night_great.sculta`**:
  - Stone base is 6.0 x 6.0 m; posts stand at `(+-2.52, +-2.52)` leaving >= 4.54 m clear between posts so the 4.4 m wide, 5.0 m tall lantern hangs cleanly in the centre with 5 horizontal dark ribs (`#3A4657`) and dark caps.
  - Doubt: Triangle estimate is ~1,200–1,290 depending on whether Sculta triangulates `loft` end caps with `N-2` or `N` triangles; if `sculta --strict` reports just over 1,300, switching `_rib` and `lantern_paper` from 10-sided (`_dec`) to 8-sided (`_oct`) saves ~100 triangles immediately. Also verify the 4 corner `_hip_low`/`_hip_high` ribs meet `_eave_low`/`_eave_high` cleanly in the quad render.

- **`night_gate.sculta`**:
  - Inner clear opening is 5.24 m wide at the top beam (5.54 m at base) and 4.65 m high under the lower curved beam.
  - Doubt: None on budget; check visually that the inclined post tops embed cleanly inside `beam_top` without poking out above `cap_top`.

- **`night_stone.sculta`**:
  - Height 1.80 m; 4 stone mullions frame a 6-sided `glow_paper` core visible from all sides, under a pyramidal cap with 4 upturned diagonal eaves.
  - Doubt: Check `cap_eaves` (`_wing` 45/135/225/315 deg) visual thickness and intersection with `cap_body` corners in the render; triangle count is close to 232 worst-case if `loft` uses centroid caps.

- **`night_post.sculta`**:
  - Post is 3.20 m tall with bracket extending to `+X`; round `0.80 x 0.80 m` lantern hangs centered at `x = 0.88`, `z = 1.68..2.48 m`.
  - Doubt: Confirm the `cyl` cap placement (`z = 1.75` and `2.41`) aligns seamlessly with `lantern` (`z = 1.78..2.38`) with no visible step/seam.

- **`night_string.sculta`**:
  - Hooks are placed at `(+-3.50, 0, 1.65)` and the rope sags 0.90 m to `z = 0.75 m`, keeping the lowest lantern bottom at `z = 0.06 m` (above `z = 0` so it sits above the floor in preview renders).
  - Doubt: When integrating in `level_lantern.gd` / `parts_lantern.gd`, offset placement height by `-1.65 m` if positioning by hook anchor points. Also check whether `_tcap` / `_bcap` square caps look balanced or if hexagonal caps are preferred (budget has ~24 tris spare).

- **`night_pine_a.sculta` & `night_pine_b.sculta`**:
  - `night_pine_a` leans toward `+X` with 5 flat layered needle clouds (7.5 m tall); `night_pine_b` leans toward `-X/-Y` with 3 clouds (4.5 m tall).
  - Doubt: None; verify smooth-group shading on the 4-level needle clouds in Sculta export.

- **`night_blossom.sculta`**:
  - Crooked trunk and 2 spreading boughs carry 5 cream (`#F7EBD6` / `#E5D7BF`) blossom masses up to 6.0 m high.
  - Doubt: Verify that the two lower branches connect into the underside of the side blossom masses cleanly without poking through the upper surface.

- **`night_house.sculta`**:
  - Stone plinth + wooden cabin + front veranda facing `-Y`, two proud `glow_paper` windows flanking the door, upturned tiled roof with 4 corner horns.
  - Doubt: Check that the wooden gable fill (`extrude2d` in `walls`) stays completely inside `roof_main` without poking through the tiled slope, and that `roof_main` eaves + `_horn` tips look crisp from below on the veranda.

- **`night_bridge.sculta`**:
  - 4.0 m long along `X`, 1.0 m high to top of gold post caps, slightly curved top rail (`0.16 m` thick) and lower shade rail (`0.14 m` thick).
  - Doubt: Verify whether `parts_lantern.gd` expects bridge railing oriented along `X` (written along `X` here to match `BRIDGE` in `level_lantern.gd`).

- **`night_river_a.sculta` & `night_river_b.sculta`**:
  - Distinct irregular 10-sided pebble silhouettes (`2.6 x 2.2 m` and `2.0 x 1.7 m`, `0.50 m` high) with flat walkable stone tops.
  - Doubt: None; double-check `smooth(50)` on `belly` vs flat `top` keeps a crisp readable walkable plateau.

- **`night_reeds.sculta`**:
  - 1.58 m tall clump with 3 leaning stalks, 2 broad blades, and 3 chunky cat-tails (`0.19–0.20 m` diameter) on a mossy mound; all widths >= 0.12 m.
  - Doubt: Triangle count is ~136–156 (within 160); verify the 5-sided cat-tails look plump enough without `smooth(60)`.

- **`night_rocks.sculta`**:
  - Asymmetric big/medium/small cluster spanning 3.02 m across `X` with flat-shaded stone facets and overlapping moss caps.
  - Doubt: Verify moss cap overhangs on `rock_small` and `rock_med` sit snugly without floating edges.
