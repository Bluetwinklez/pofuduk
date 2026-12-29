# Canopy Hollow (`art/v3/hollow_*.sculta`) Model Notes

All 14 models are written in Sculta using only features observed in `art/v3/cave_*.sculta` and `art/v3/shared_*.sculta` (`loft`, `extrude2d`, `add`, `move`, `rot`, `smooth`, `mat`, `def`, list comprehensions). Colours are sRGB `(r, g, b)` fractions from the Canopy Hollow palette.

In Sculta coordinates, `+Z` is up and `-Y` is front. Every model has its origin at floor centre (`z = 0`), except `hollow_bounce` (base `z = -0.22`, top `z = +0.44`, matching `forest_bounce` in `build/redesign18/ref/sizes.txt`) and `hollow_spin` (base `z = -0.32`, flat top `z = 0.00`, matching `forest_spin_wdf`).

All glowing materials use the `glow_` prefix (`glow_mint` on `hollow_sprout`). Cap materials are named `cap_red`, `cap_ochre`, `cap_ochre_brown`, `cap_green` (never bare `cap`) so `parts_forest.gd` does not overwrite their painted palette colours with legacy tints.

## Per-file summary

| File | Size (W × D × H, m) | Est. Triangles (Cap) | Notes & Doubts |
|---|---|---|---|
| `hollow_mother.sculta` | ~18.0 × 17.6 × 15.0 | 1106 (1300) | 10 unequal cream spots embedded `0.18 m` into dome along local normal; 12 radial gill ribs (`0.18 m` thick) under gill bell; drooping skirt ring (`z = 6.80..7.95`). Doubt: verify in `--strict` export that the rotated spot pucks (`_spot`) sit cleanly flush across the slight cap asymmetry without burying too deep on one side. |
| `hollow_roof_a.sculta` | ~12.0 × 11.9 × 11.0 | 486 (520) | Ochre-brown flat canopy (`#B57C36`), 8 radial gill ribs (`#C9A36B`), bark trunk + 3 root flares. Doubt: none on geometry; check ochre-brown warmth under forest sun. |
| `hollow_roof_b.sculta` | ~9.1 × 9.0 × 8.5 | 498 (520) | Green-brown cap (`#5F6B3A`) tilted 8° (`rot(-8, 0, 0)`) so gills and rim face the viewer from below, with 6 gill ribs and forked bark stem carrying a 1.38 m companion cap. Doubt: verify `fork_side` clears the tilted main cap cleanly (`fork_side` ends at `z = 5.55`, well below main cap rim). |
| `hollow_bell_a.sculta` | ~3.0 × 3.0 × 6.0 | 300 (340) | Tall red bell cap (`z = 3.55..6.00`), warm gill cone inside skirt, curving cream stem. Doubt: check underside view of `gills` cone at `z = 3.60..4.40` so stem enters smoothly without gap. |
| `hollow_bell_b.sculta` | ~2.7 × 1.8 × 4.6 | 310 (340) | Pair of slim ochre bells (`4.6 m` and `3.2 m` high) leaning slightly apart on curved cream stems. Doubt: none. |
| `hollow_shelf.sculta` | ~2.4 × 1.2 × 1.7 | 256 (280) | 5 tiered ochre shelf fungi (`0.44..1.12 m` wide) with warm gill undersides on a gnarled mossy bark root. Doubt: `shelves_top` and `shelves_gill` are tilted only around Z (`rot_z`) and protrude `-Y`; verify silhouette depth from side angles in `--scene` render. |
| `hollow_arch.sculta` | ~11.6 × 2.3 × 6.9 | 356 (420) | Mossy root arch over path (`Y`), inner clear span `6.65 m` wide (`x = -3.25..+3.40`) and `5.40 m` high, asymmetrical overlapping crown spans (`rot(0, 90, 0)` / `rot(0, -90, 0)`), 3 moss cushions, flat-bottomed root flares. Doubt: verify `span_l` and `span_r` overlap seam at the crown in `--scene` render. |
| `hollow_log.sculta` | ~5.0 × 1.6 × 1.7 | 184 (300) | Fallen hollow log `5.0 m` long along `X`, `1.6 m` thick, built from 6 convex quad staves (`rot(0, 90, 0)`) so both ends stay genuinely open (`~1.12 m` tunnel), plus 2 moss cushions on top. Doubt: verify seam overlap between adjacent staves (`±0.08 rad`) leaves no visible crack under `smooth(50)`. |
| `hollow_fern.sculta` | ~2.4 × 2.4 × 1.5 | 160 (180) | 8 broad arched fronds (`4` tall `#6E9E3F` at `1.50 m`, `4` lower `#4F7F3A` at `~1.10 m`), 4-gon diamond blade `>= 0.125 m` perpendicular thickness everywhere. Doubt: check `smooth(60)` appearance on 4-gon blades (whether `smooth(40)` or `flat()` reads crisper for leaf midrib crease). |
| `hollow_sprout.sculta` | ~1.0 × 1.0 × 1.1 | 192 (200) | Cluster of 5 small mushrooms (`0.43..1.10 m` high) with `glow_mint` (`#8FF0C4`) caps and cream stems (`>= 0.14 m` thick). Doubt: check `smooth(90)` shading on 5- and 6-sided caps vs `smooth(60)` to ensure smooth dome without dark base pinching. |
| `hollow_boulders.sculta` | ~3.0 × 1.6 × 1.24 | 168 (200) | 3 mossy earth-brown boulders (`1.6 m`, `1.1 m`, `0.7 m` wide) with light and dark moss cushions embedded on top. Doubt: none. |
| `hollow_stump.sculta` | ~2.6 × 2.6 × 1.21 | 220 (240) | Broad tree stump (`2.6 m` wide across 4 flat-bottomed root flares, `1.21 m` high) with 3 stepped concentric wood rings on top (`>= 0.13 m` thick each, staggered `z` to avoid coplanar faces). Doubt: none. |
| `hollow_bounce.sculta` | 2.00 × 2.00 × 0.66 (base `-0.22`) | 284 (300) | Exact `forest_bounce` bounding box (`2.00 × 2.00 × 0.66 m`, base `-0.22 m`): red cap, broad cream rim band (`r = 1.00`), 5 unequal cream spots, squat stem. Doubt: verify spot protrusion at `z <= 0.44` stays inside total height `0.66 m` (`±0.01 m`). |
| `hollow_spin.sculta` | ~1.96 × 1.96 × 0.33 (base `-0.32`) | 288 (380) | Matches `forest_spin_wdf` (`1.94 × 1.99 × 0.33 m`, base `-0.32 m`): ochre cap with flat top at `z = 0`, warm gill collar, 4 large curved cream arrows pointing counter-clockwise (`z = +0.011..+0.013` proud, `0.12 m` deep). Doubt: confirm arrow winding (`_seg1`, `_seg2`, `_head`) and `z = +0.013` height do not affect `spin_caps.gd` visual alignment; all 4 arrows point CCW (matching positive `turn_time` in `spin_caps.gd`, flipped automatically when `turn_time < 0`? Note `spin_caps.gd` rotates the whole body, so negative `turn_time` spins CW while arrows stay fixed on the cap—level code can mirror/flip or choose sign if needed). |

## Palette mapping (sRGB)

- Moss light: `#6E9E3F` `(0.431, 0.620, 0.247)`
- Moss dark: `#4F7F3A` `(0.310, 0.498, 0.227)`
- Dark soil: `#5B4430` `(0.357, 0.267, 0.188)`
- Stems cream: `#EAD9B4` `(0.918, 0.851, 0.706)`
- Stems shade: `#C9B083` `(0.788, 0.690, 0.514)`
- Cap red: `#D2483A` `(0.824, 0.282, 0.227)`
- Cap ochre: `#D99A3C` `(0.851, 0.604, 0.235)`
- Cap ochre-brown (roof A): `#B57C36` `(0.710, 0.486, 0.212)`
- Cap deep green-brown (roof B): `#5F6B3A` `(0.373, 0.420, 0.227)`
- Spots / arrows cream: `#FFF1D0` `(1.000, 0.945, 0.816)`
- Gill undersides warm: `#E7C58F` `(0.906, 0.773, 0.561)` (rib shade `#C9A36B` `(0.788, 0.639, 0.420)`)
- Bark: `#7A5A3E` `(0.478, 0.353, 0.243)`
- Bark shade: `#5E4430` `(0.369, 0.267, 0.188)`
- Mint glow (`glow_mint`): `#8FF0C4` `(0.561, 0.941, 0.769)`

## Verification status

Commands and Sculta export were not executed in this environment (file tools only), so exact triangle counts, `--strict` checks, and rendered silhouettes remain to be verified by the export pipeline.
