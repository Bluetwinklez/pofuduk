# Palm Island (`art/v3/`) Model Notes

All 14 models are written in Sculta using only features observed in `art/v3/cave_*.sculta` and `art/v3/shared_*.sculta` (`loft`, `box`, `icosphere`, `add`, `cut`, `intersect`, `deform`, `move`, `rot`, `scale`, `smooth`, `flat`, `mat`, `def`, list comprehensions). Colours are sRGB `(r, g, b)` fractions from the Palm Island row of `build/redesign18/PLAN.md` §2.2.

In Sculta coordinates, `+Z` is up and `-Y` is front (mapping to Godot `+Z`), with the origin at floor centre (`z = 0`). Every part is at least `0.12 m` thick, and overlapping parts embed cleanly with no touching coplanar faces.

## Per-file summary

| File | Approx. Size (W × D × H, m) | Est. Triangles (Cap) | Glowing (`glow_*`) Parts | Doubts / Notes |
|---|---|---|---|---|
| `palm_tall.sculta` | 5.4 × 5.4 × 7.0 | 376 (420) | None | Fronds use a 4-gon folded V-keel strip (`>= 0.14 m` thick at tip) so they are solid from below without thin edges. Verify `rot(0, 90, 0)` frond arch curve on export. |
| `palm_short.sculta` | 4.2 × 4.2 × 3.6 | 308 (340) | None | Includes 2 small coconuts tucked under the 6 fronds; can be deleted (`-40` tris) if a bare crown is preferred. |
| `palm_log.sculta` | 1.0 × 4.0 × 0.8 | 128 (160) | None | Trunk rotated onto ground via `rot(90, 0, 0)` so `+Y` is base collar end; verify moss cushions sit flush without gaps. |
| `palm_bush.sculta` | 2.6 × 2.6 × 1.4 | 180 (200) | None | 8 broad jungle leaves (2 tiers of 4) around a grounded central mound. |
| `palm_hibiscus.sculta` | 2.0 × 2.0 × 0.85 | 244 (260) | None | 5 low 3-gon leaves (`8` tris each, separate variables) + 3 five-petal flowers using V-folded 4-gon petals (`12` tris each, `2` tris per side, disjoint at base) + 3 tapered 3-gon centers (`8` tris each). Disjoint/separate parts prevent CSG `add()` triangle blowup. |
| `palm_drift.sculta` | 2.8 × 1.2 × 0.9 | 98 (120) | None | Sun-bleached warm sand-tan wood; confirm `fork_a`/`fork_b` intersections at `main_log` look natural from all angles. |
| `palm_hut.sculta` | 5.5 × 5.5 × 6.0 | 620 (700) | None | 4 stilts, bevelled deck, cabin with front door + 2 side windows, 6 rail posts + rope rails, front ladder, 3-layer scalloped straw roof + finial. `box(..., at=..., rot=...)` matches `cave_ledge.sculta`; check ladder tilt (`rot(-22, 0, 0)`) meets deck edge cleanly. |
| `palm_rock_a.sculta` | 3.2 × 2.5 × 2.05 | 106 (120) | None | 3 unevenly tilted faceted bevelled 5-gon blocks (`flat()`) with broad flat top planes; `#3A2C33` wet base is lowest ~20% of the exact same silhouette via flush loft section boundary (`intersect(box(...))` grounds `z=0`). |
| `palm_rock_b.sculta` | 1.85 × 1.55 × 1.28 | 94 (120) | None | 2 unevenly tilted faceted bevelled blocks (6-gon + 5-gon, `flat()`) with broad flat tops and flush `#3A2C33` 20% wet base. |
| `palm_rock_c.sculta` | 0.95 × 0.82 × 0.64 | 74 (120) | None | 2 compact tilted faceted 5-gon blocks (`flat()`) with broad flat tops and flush `#3A2C33` 20% wet base. |
| `palm_lava_a.sculta` | 3.4 × 2.7 × 3.2 | 112 (130) | None | 4 jagged wedge-like slabs (`flat()`) leaning together toward `(+X, -Y)` with slanted cut tops (`deform("shear")` + `rot`), width >= 100% of height, and lighter violet-grey `#584958` top face each. |
| `palm_lava_b.sculta` | 2.4 × 1.9 × 2.2 | 96 (130) | None | 3 jagged wedge-like slabs leaning together with slanted cut tops, width >= 109% of height, lighter violet-grey `#584958` top face each. |
| `palm_lava_c.sculta` | 1.5 × 1.15 × 1.2 | 80 (130) | None | 3 compact jagged wedge slabs leaning together with slanted cut tops, width >= 125% of height, lighter violet-grey `#584958` top face each. |
| `palm_volcano.sculta` | 36.0 × 36.0 × 26.0 | ~562 (800) | `stream_center`, `stream_left`, `stream_right` (`glow_lava`) | Concave flaring 14-gon cone (`8` rings), slightly slanted irregular open rim + dark crater carved via `cut`, 3 broad stepped `#3A2C33` lava-rock shoulders wrapping slope arcs, and 3 winding `glow_lava` streams widening downwards `0.8 -> 2.2 m` at `0.12 m` perpendicular above exact cone chord facets. |

## Palette mapping (sRGB)

- Sand / hibiscus center / straw light: `#F2D49B` `(0.949, 0.831, 0.608)`
- Structure light (cabin plaster): `#F4E3C0` `(0.957, 0.890, 0.753)`
- Straw mid / dark / rope: `(0.910, 0.776, 0.510)`, `(0.824, 0.671, 0.412)`, `(0.886, 0.776, 0.565)`
- Driftwood (bleached sand-wood): `(0.886, 0.808, 0.678)`, `(0.761, 0.651, 0.510)`
- Structure dark (wood / palm trunk): `#8C5A3A` `(0.549, 0.353, 0.227)` + dark bark `(0.431, 0.271, 0.173)`, coconut `(0.353, 0.216, 0.141)`
- Plant (palm / bush / moss / hibiscus leaves): `#2E9B57` `(0.180, 0.608, 0.341)` + sunlit `(0.247, 0.678, 0.369)` and shade `(0.141, 0.486, 0.271)`
- Beach rock / volcano cone: `#6B4E4A` `(0.420, 0.306, 0.290)` + rim `(0.310, 0.224, 0.231)`
- Rock dark (wet base / volcano ridges / hut interior): `#3A2C33` `(0.227, 0.173, 0.200)`
- Lava rocks & crater pit: `(0.188, 0.145, 0.169)`, `(0.137, 0.106, 0.125)`, crater floor `(0.118, 0.086, 0.102)`, lava slab top face `#584958` `(0.345, 0.286, 0.345)`
- Accent (hibiscus petals): `#E63E5C` `(0.902, 0.243, 0.361)`
- Lava hazard (`glow_lava`): `#FF6A2A` `(1.000, 0.416, 0.165)`

## Verification status

- Per workspace instructions (file read/write tools only, no commands or external tools), none of these `.sculta` files have been exported through `sculta` or rendered in Godot yet. Triangle counts above are calculated from the exact ring/polygon counts of each `loft`, `box`, and `icosphere` call (`loft` of `R` `N`-gon rings = `2(N - 2) + 2N(R - 1)`, `box` = `12`, `icosphere(subdiv=0)` = `20`).
