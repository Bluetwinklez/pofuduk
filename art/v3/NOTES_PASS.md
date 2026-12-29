# Bell Pass (`pass_*.sculta`) Model Notes

Conventions across all 15 models:
- Coordinate space: Sculta (`z` up, origin at floor centre `z = 0`, front to `-y` / Godot `+Z`).
- Wind direction: from `-x` toward `+x` (snow caps, pines, drifts, and flags lean/extend toward `+x`).
- Thickness & topology: every solid part is `>= 0.12 m` thick; stacked/joined parts overlap (`0.02–0.12 m`) with zero touching coplanar faces; all `loft` rings are counter-clockwise in XY and all `extrude2d` profiles are strictly convex.
- Glow material: only warm windows and the bell tower chamber back plane use `glow_window` (`#FFC65A`).
- Triangle counts below are exact geometric counts derived from each `loft` (`2*N*K - 4`), `extrude2d` (`4*N - 4`), and `box` (`12`) primitive (un-exported via Sculta CLI because terminal execution is unavailable in this session).

| File | Footprint / Size (X x Y x Z, m) | Est. Triangles | Budget | Doubts / Notes |
|---|---:|---:|---:|---|
| `pass_bell.sculta` | ~5.92 x 5.92 x 15.00 | 1104 | <= 1200 | Centered `2.20 m` bell + `2.60 x 2.40 m` `glow_window` back plane (`y = 1.32..1.54`); closed roof snow slab offset `>= 0.22 m` along normal, leaving `0.35 m` red bands at gables and wavy eaves. |
| `pass_cabin_a.sculta` | ~4.98 x 3.96 x 4.60 | 476 | <= 480 | Unobstructed `0.90 x 0.90 m` `glow_window` panes `0.03 m` proud of `-y` front and `-x` side walls with perimeter frame + front cross; closed roof snow slab offset `>= 0.22 m` along normal, leaving `0.35 m` red bands at gables and wavy eaves. |
| `pass_cabin_b.sculta` | ~3.98 x 3.96 x 5.60 | 476 | <= 480 | Unobstructed `0.90 x 0.90 m` `glow_window` panes `0.03 m` proud of `-y` front and `+x` side walls with perimeter frame + front cross; closed roof snow slab offset `>= 0.18 m` along normal, leaving `0.35 m` red bands at gables and wavy eaves. |
| `pass_pine_a.sculta` | ~3.76 x 3.76 x 7.00 | 240 | <= 260 | Four 6-sided bough tiers + four `smooth(60)` wavy overhanging snow caps; lean shifts top to `x = +0.39`. |
| `pass_pine_b.sculta` | ~2.96 x 2.88 x 5.00 | 180 | <= 200 | Three bough tiers; thin snow shells conform to the `-x` windward half of each tier's hex profile. |
| `pass_pine_c.sculta` | ~1.32 x 1.32 x 3.00 | 118 | <= 120 | Young narrow 5-sided pine (`~1.3 m` max diameter) with thin snow shells over the upper third of every tier. |
| `pass_drift_a.sculta` | 6.00 x 3.00 x 1.30 | 104 | <= 120 | Long gentle windward slope from `x = -3.0` to peak at `x = +1.38`, steep `+x` face with `#C4D6EC` `snow_shade` base cushion. |
| `pass_drift_b.sculta` | 3.50 x 2.00 x 0.80 | 84 | <= 120 | Asymmetric 10-sided mound (`x = -1.75..+1.75`) + `#C4D6EC` leeward cushion. |
| `pass_rock_a.sculta` | ~3.85 x 2.95 x 3.00 | 198 | <= 200 | Faceted `flat()` slate crag + dark buttress, one closed rounded wavy overhanging (`>= 0.15 m`) snow cap per rock derived from the rock profile (`>= 0.18 m` outside), no second torn layer. |
| `pass_rock_b.sculta` | ~1.98 x 1.58 x 1.40 | 166 | <= 200 | Compact faceted slate boulder + side wedge with one closed rounded wavy overhanging (`>= 0.15 m`) snow cap derived from the rock profile (`>= 0.18 m` outside), no second torn layer. |
| `pass_flags.sculta` | ~6.22 x 0.60 x 2.60 | 240 | <= 260 | Posts at `x = +/- 2.95`, rope sags `0.60 m` (`z = 2.24 -> 1.64`), 5 thin (`0.04 m`) triangular swallow-tail pennants (`0.9 m` long, `0.5 m` high at rope) hanging under the rope and swinging toward `+x` and up, alternating red/white. |
| `pass_fence.sculta` | 3.00 x 0.40 x 1.00 | 100 | <= 110 | Two snow-capped posts at `x = +/- 1.22` (`z = 0..1.00`) + one `3.00 m` bevelled rail (`0.18 m` thick). |
| `pass_arch.sculta` | ~7.96 x 2.28 x 6.32 | 288 | <= 320 | Inner clearance `5.08 m` wide x `4.59 m` high; built from 2 piers + 7 overlapping convex `flat()` ice segments + one continuous `smooth(60)` snow layer across `-35..+35 deg` (`x = -2.25..+2.25`), thickest in the middle. |
| `pass_floe.sculta` | ~2.88 x 2.86 x 0.64 | 134 | <= 140 | Flat walkable ice top at Sculta `z = 0.50` (Godot `y = 0.50`) formed by 3 fractured convex plates; two `#4E93C4` crack inlays sit at `z = 0.08..0.45` and `0.09..0.44` below the walkable top; snow rim (`z = 0.34..0.64`) borders `-x` and `+y` outer edges. Verify in Godot that the `0.14 m` crack channels feel seamless when walked across. |
| `pass_wind.sculta` | ~1.72 x 0.48 x 3.40 | 180 | <= 200 | `3.40 m` leaning pole with snow finial; 5 striped red/white `0.18–0.48 m` diameter windsock cones angled `~35 deg` upward toward `+x`. |
