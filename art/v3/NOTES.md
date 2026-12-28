# Crystal Cave (`art/v3/`) Model Notes

All 13 models are written in Sculta using only features observed in existing `art/` and `art/v2/` `.sculta` files (`loft`, `extrude2d`, `cyl`, `box`, `icosphere`, `add`, `move`, `rot`, `scale`, `smooth`, `mat`, `def`, list comprehensions). Colours are sRGB `(r, g, b)` tuples taken from the Crystal Cave row of `build/redesign18/PLAN.md` §2.2.

In Sculta coordinates, `+Z` is up and `-Y` is front (which maps to `+Z` on Godot import, as documented in `art/hub_house.sculta` and `art/v2/meadow_cottage.sculta`).

## Per-file summary

| File | Approx. Size (W × D × H, m) | Est. Triangles (Cap) | Unshaded (`glow_*`) Parts |
|---|---|---|---|
| `cave_wall_a.sculta` | 7.2 × 2.7 × 8.2 | ~370 (700) | None |
| `cave_wall_b.sculta` | 7.0 × 2.7 × 7.6 | ~448 (700) | `crystals` (`glow_crystal`) |
| `cave_wall_c.sculta` | 7.4 × 2.8 × 8.8 | ~422 (700) | None |
| `cave_ledge.sculta` | 6.1 × 4.1 × 3.0 | ~358 (500) | None |
| `cave_ceiling.sculta` | 6.0 × 2.1 × 3.8 (top origin) | ~352 (450) | None |
| `cave_shards.sculta` | 2.0 × 1.3 × 2.6 | ~184 (220) | `shards` (`glow_crystal`), `core_faces` (`glow_core`) |
| `cave_shards_big.sculta` | 3.7 × 1.7 × 5.0 | ~184 (320) | `shards` (`glow_crystal`), `core_faces` (`glow_core`) |
| `cave_geode.sculta` | 15.0 × 7.6 × 15.0 | ~1292 (1500) | `shards_outer` (`glow_crystal`), `shards_bright` (`glow_core`), `core_orb` (`glow_core`), `core_halo` (`glow_core_halo`) |
| `cave_frame.sculta` | 8.6 × 1.0 × 5.5 (inner >= 5.8 × 4.6) | ~292 (350) | None |
| `cave_lamp.sculta` | 1.4 × 0.6 × 3.1 | ~248 (300) | `lantern` (`glow_lamp`) |
| `cave_cart.sculta` | 1.2 × 1.6 × 1.6 | ~372 (400) | `crystals` (`glow_crystal`), `crystal_cores` (`glow_core`) |
| `cave_rail.sculta` | 1.5 × 4.0 × 0.058 | ~84 (200) | None |
| `cave_rubble.sculta` | 2.1 × 1.5 × 0.9 | ~138 (200) | None |

## Palette mapping (sRGB)

- Ceiling / deepest rock: `#141026` `(0.078, 0.063, 0.149)`
- Rock dark: `#1B1730` `(0.106, 0.090, 0.188)`
- Ground shade / iron dark: `#2A2440` `(0.165, 0.141, 0.251)`
- Rock: `#3B3358` `(0.231, 0.200, 0.345)`
- Ground / ledge top: `#4A4063` `(0.290, 0.251, 0.388)`
- Cave moss: `#3E8F86` `(0.243, 0.561, 0.525)`
- Structure light (timber): `#8E7B5E` `(0.557, 0.482, 0.369)`
- Structure dark (timber dark): `#5A4A3A` `(0.353, 0.290, 0.227)`
- Water / deep crystal halo: `#1C8C9A` `(0.110, 0.549, 0.604)`
- Crystal accent: `#4EE3E0` `(0.306, 0.890, 0.878)`
- Crystal lighter core face (pale tint of `#4EE3E0`): `#B8FAF8` `(0.722, 0.980, 0.973)`
- Amber lamp glass (per lamp post requirement & §4.7): `#FFB84D` `(1.000, 0.722, 0.302)`

## Format & export uncertainties

1. **No Sculta README or CLI run here:** `README.md` only mentions `art/*.sculta` without syntax documentation, and commands were not executed in this session, so these files have not yet been run through `sculta --strict --critique --scene`.
2. **Glow material prefix (`glow_*`) vs `parts_cave.gd`:** `parts_forest.gd` automatically splits materials whose names start with `"glow"` onto its unshaded glow surface (`mat_name.begins_with("glow")`). I named all glowing surfaces `"glow_*"` (`glow_crystal`, `glow_core`, `glow_core_halo`, `glow_lamp`) so `parts_cave.gd` can route them the same way, instead of relying on `vcolor` without `mat` (because `level_parts.gd` only runs `linear_to_srgb()` when `material.resource_name == "vertex_colour"`).
3. **`loft` winding & end caps:** All 2D cross-section polygons passed to `loft` are ordered counter-clockwise in `(x, y)` from lowest `z` to highest `z`, matching `art/v2/gate_post_wa6.sculta` and `art/v2/cage.sculta`. Exact triangle counts assume `loft` triangulates each `N`-gon cap into `N - 2` triangles and each side quad into 2 triangles; actual exported counts should be checked during `--strict` export.
4. **`cave_rail.sculta` axis ("along z"):** Because Sculta uses Z-up and exports `-Y` to Godot `+Z`, the 4 m rail runs along Sculta `Y` (`-2.0..+2.0`) so it aligns with Godot `Z` in the level. If the exporter is configured with a different axis convention, rotate `cave_rail` by 90° around Z.
5. **Minimum thickness exception:** All models keep parts `>= 0.12 m` except `cave_rail.sculta`, which is capped at `0.058 m` (`<= 0.06 m`) height as explicitly required so it does not disturb character walking, while keeping sleepers `>= 0.22 m` wide and rails `>= 0.10 m` wide horizontally.
