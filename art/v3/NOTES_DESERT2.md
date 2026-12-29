# Desert Ruins (`art/v3/desert_*.sculta`) Model Notes

All 11 `art/v3/desert_*.sculta` sources were updated using only Sculta features observed in `art/v3/cave_*.sculta` and `art/v3/shared_*.sculta` (`loft`, `extrude2d`, `icosphere`, `add`, `cut`, `move`, `rot`, `smooth`, `mat`, `def`, list comprehensions). Colours are sRGB `(r, g, b)` fractions, with no large surface darker than `#7A4A30` (`(0.478, 0.290, 0.188)`).

## Palette (sRGB)

- Terracotta: `#C8694A` `(0.784, 0.412, 0.290)`
- Terracotta shade: `#A9553C` `(0.663, 0.333, 0.235)`
- Light plaster: `#F3E3C3` `(0.953, 0.890, 0.765)`
- Light plaster shade: `#DCC49B` `(0.863, 0.769, 0.608)`
- Wood: `#A8713F` `(0.659, 0.443, 0.247)` (posts & palm trunk `#B07B4A` `(0.690, 0.482, 0.290)`)
- Turquoise: `#2FB5A8` `(0.184, 0.710, 0.659)`
- Gold: `#EDB73C` `(0.929, 0.718, 0.235)` (rim shade `#D49B2A` `(0.831, 0.608, 0.165)`)
- Palm greens: `#3F9A4C` `(0.247, 0.604, 0.298)` and `#6BBE57` `(0.420, 0.745, 0.341)`
- Agave: `#4FA08A` `(0.310, 0.627, 0.541)` with lighter tips `#7BC2AD` `(0.482, 0.761, 0.678)`
- Dark doorway / pot interior / coconuts: `#7A4A30` `(0.478, 0.290, 0.188)`

## Per-file summary

| File | Approx. Outer Size (W × D × H, m) | Est. Triangles (Cap) | Notes |
|---|---|---|---|
| `desert_agave.sculta` | ~1.8 × 1.8 × 0.92 | 144 (160) | 9 outward-curved pointed leaves (6 outer, 3 inner) in `#4FA08A` with `#7BC2AD` tips. |
| `desert_arch.sculta` | 10.24 × 2.66 × 9.19 (opening 6.6 × ~7.5) | 280 (300) | 7 clean bevelled plaster wedge stones in a semicircle between plaster pillars with terracotta feet and terracotta top beam. |
| `desert_awning.sculta` | 3.84 × 2.09 × 2.84 | 396 (420) | Lean-to striped cloth roof with slight sag & scalloped front edge, plaster counter with turquoise band & wood top, light wood posts, bowl with 3 round fruits, 2 small pots. |
| `desert_canopy.sculta` | 3.84 × 2.11 × 2.96 | 416 (420) | Tent-like striped cloth roof with central ridge, sagging slopes & scalloped front edge, matching counter/posts/goods arranged on opposite sides. |
| `desert_columns.sculta` | 3.26 × 1.04 × 3.70 | 168 (—) | Only the 3 base plinth colours updated to `#C8694A`. |
| `desert_obelisk.sculta` | 2.00 × 2.00 × 8.60 | 84 (—) | Only the base plinth colour updated to `#C8694A`. |
| `desert_palm.sculta` | ~5.0 × 5.0 × 9.0 (crown at x=0.731, z=8.60) | 404 (420) | 6 curved tapering segments in `#B07B4A`, 8 arched folded fronds in 2 greens, 3 small coconuts. |
| `desert_palm_low.sculta` | ~4.6 × 4.6 × 5.0 (crown at x=0.391, z=4.60) | 384 (420) | 5 curved tapering segments in `#B07B4A`, 8 arched folded fronds in 2 greens, 3 small coconuts. |
| `desert_pots.sculta` | 2.1 × 1.7 × 1.18 | ~304 (320) | 3 smoothed round-bodied terracotta pots with 1 turquoise band, 1 cream band, and cut open mouths with rims (no flat lids). |
| `desert_temple.sculta` | 33.0 × 10.6 × 23.2 | ~736 (800) | Re-oriented so FRONT (`-Y` / Godot `+Z`) carries the broad middle stair, dark doorway, turquoise lintel, turquoise bands on tiers 2 & 4, and big gold sun disc with thick rim & 12 short rays. |
| `desert_wall.sculta` | 8.68 × 1.08 × 4.30 | 196 (—) | Only the dark red middle coping block and base plinth updated to `#C8694A`. |

## Doubts & export checks needed

1. **No Sculta export / Godot render run here:** Built-in file tools only were used per instructions; none of the `.sculta` files have been exported or visually inspected in-engine yet.
2. **Exact `cut` triangle counts (`desert_pots.sculta`, `desert_temple.sculta`):** Boolean `cut` on `loft` meshes is estimated at `~20` extra triangles per pot (`~304` total vs 320 cap) and `~108` triangles for `sun_rim` (`~736` total vs 800 cap); actual exported counts from `sculta --strict` should be checked.
3. **`desert_temple.sculta` front orientation vs `level_desert.gd`:** The previous `art/v3/desert_temple.sculta` had its stepped body extending toward `-Y` (`y = -8..0`) and its doorway/sun disc facing `+Y` (away from the player). I restored `-Y` as the front face (matching `art/desert_temple.sculta` and `level_desert.gd`'s collision boxes at `TEMPLE + (0, 6, -3.2)` and `TEMPLE + (+-11.5, 10, -4)` in Godot `-Z`). Verify placement relative to `GOAL` (`(14.4, 18.6, -195)`) and `TEMPLE` (`(14.4, 18.6, -203)`).
4. **Minimum thickness (`0.12 m`):** All structural solids are `>= 0.12 m` thick except pointed leaf/ray tips tapering to `0.025–0.04 m` and scaled sub-elements on the smallest pot in `desert_pots.sculta` (`0.58x` internal scale and `0.68x` `parts_desert.gd` scale), whose rim wall is `~0.10 m` in-file (`~0.068 m` in-game).
5. **Canopy triangle margin:** `desert_canopy.sculta` is estimated at `416` triangles (4 below the `420` limit) assuming `N-2` cap triangulation; if Sculta's `extrude2d` or `icosphere` adds extra cap vertices, simplify the canopy scallops or pot rings slightly.
