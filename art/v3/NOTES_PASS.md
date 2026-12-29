# Bell Pass (`pass_*.sculta`) Model Notes

Conventions across all 15 models:
- Coordinate space: Sculta (`z` up, origin at floor centre `z = 0`, front to `-y` / Godot `+Z`).
- Wind direction: from `-x` toward `+x` (snow caps, pines, drifts, and flags lean/extend toward `+x`).
- Thickness & topology: every solid part is `>= 0.12 m` thick; stacked/joined parts overlap (`0.02–0.12 m`) with zero touching coplanar faces; all `loft` rings are counter-clockwise in XY and all `extrude2d` profiles are strictly convex.
- Glow material: only warm windows and the bell tower chamber back plane use `glow_window` (`#FFC65A`).
- Triangle counts below are exact geometric counts derived from each `loft` (`2*N*K - 4`), `extrude2d` (`4*N - 4`), and `box` (`12`) primitive (un-exported via Sculta CLI because terminal execution is unavailable in this session).

| File | Footprint / Size (X x Y x Z, m) | Est. Triangles | Budget | Doubts / Notes |
|---|---:|---:|---:|---|
| `pass_bell.sculta` | ~5.92 x 5.92 x 15.00 | 1076 | <= 1200 | Bell chamber `glow_window` back plane (`y = 0.96..1.24`) is visible from both front (`-y`) and back (`+y`); if rear should be timber-clad, add a rear panel behind `+1.24`. |
| `pass_cabin_a.sculta` | ~4.98 x 3.96 x 4.60 | 436 | <= 480 | Second window sits on `-x` left wall (matches `snow_view.png` 3/4 view). Plank courses are two proud bands around the walls for low triangle count. |
| `pass_cabin_b.sculta` | ~3.98 x 3.96 x 5.60 | 436 | <= 480 | Steeper gable pitch (`5.60 m` peak); second window sits on `+x` right wall for variety against `pass_cabin_a`. |
| `pass_pine_a.sculta` | ~3.76 x 3.76 x 7.00 | 240 | <= 260 | Four 6-sided bough tiers + four `smooth(60)` wavy overhanging snow caps; lean shifts top to `x = +0.39`. |
| `pass_pine_b.sculta` | ~2.96 x 2.88 x 5.00 | 188 | <= 200 | Three bough tiers; thick snow lobes sit strictly on the windward (`-x`) half of each tier, leaving `+x` bare green. |
| `pass_pine_c.sculta` | ~1.32 x 1.32 x 3.00 | 110 | <= 120 | Young narrow 5-sided pine (`~1.3 m` max diameter) with snow cap on top tier and small windward puff on middle tier. |
| `pass_drift_a.sculta` | 6.00 x 3.00 x 1.30 | 104 | <= 120 | Long gentle windward slope from `x = -3.0` to peak at `x = +1.38`, steep `+x` face with `#C4D6EC` `snow_shade` base cushion. |
| `pass_drift_b.sculta` | 3.50 x 2.00 x 0.80 | 84 | <= 120 | Asymmetric 10-sided mound (`x = -1.75..+1.75`) + `#C4D6EC` leeward cushion. |
| `pass_rock_a.sculta` | ~3.92 x 2.94 x 3.00 | 174 | <= 200 | Faceted `flat()` slate crag + dark buttress, tilted `smooth(60)` snow caps for wavy Z overhang + `#C4D6EC` shade lip. |
| `pass_rock_b.sculta` | ~1.98 x 1.60 x 1.40 | 130 | <= 200 | Compact faceted slate boulder + side wedge with tilted thick snow cap and `#C4D6EC` shade lip. |
| `pass_flags.sculta` | ~6.22 x 0.42 x 2.60 | 200 | <= 260 | Posts at `x = +/- 2.95`, rope sags `0.60 m` (`z = 2.24 -> 1.64`), 5 convex tapered `0.13 m`-thick pennants rotated `14 deg` around Z so they blow toward `+x` without intersecting the next flag. |
| `pass_fence.sculta` | 3.00 x 0.40 x 1.00 | 100 | <= 110 | Two snow-capped posts at `x = +/- 1.22` (`z = 0..1.00`) + one `3.00 m` bevelled rail (`0.18 m` thick). |
| `pass_arch.sculta` | ~7.96 x 2.12 x 5.95 | 296 | <= 320 | Inner clearance `5.08 m` wide x `4.59 m` high; built from 2 piers + 7 overlapping convex `flat()` ice segments + 3 `smooth(60)` snow caps and `snow_shade` crest cushion. |
| `pass_floe.sculta` | ~2.88 x 2.86 x 0.64 | 134 | <= 140 | Flat walkable ice top at Sculta `z = 0.50` (Godot `y = 0.50`) formed by 3 fractured convex plates; two `#4E93C4` crack inlays sit at `z = 0.08..0.45` and `0.09..0.44` below the walkable top; snow rim (`z = 0.34..0.64`) borders `-x` and `+y` outer edges. Verify in Godot that the `0.14 m` crack channels feel seamless when walked across. |
| `pass_wind.sculta` | ~1.72 x 0.48 x 3.40 | 180 | <= 200 | `3.40 m` leaning pole with snow finial; 5 striped red/white `0.18–0.48 m` diameter windsock cones angled `~35 deg` upward toward `+x`. |
