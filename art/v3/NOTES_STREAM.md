# Mill Stream Terraces (`art/v3/stream_*.sculta`) Model Notes

All 18 models are written in Sculta using only features observed in `art/v3/cave_*.sculta`, `art/v3/shared_*.sculta`, and `art/v3/village_*.sculta` (`loft`, `extrude2d`, `box`, `cyl`, `icosphere`, `add`, `move`, `rot`, `scale`, `smooth`, `flat`, `mat`, `def`, list comprehensions). Colours are sRGB `(r, g, b)` fractions using the Meadow / Stream palette (no pink, no purple).

In Sculta coordinates, `+Z` is up and `-Y` is front. Origin is at floor centre (`z = 0`), except `stream_leaf_a.sculta` and `stream_leaf_b.sculta` (origin at centre) and `stream_wheel.sculta` (origin at hub centre, turning axis `X`). Every part is `>= 0.12 m` thick, with overlapping joints instead of coplanar faces, and without CSG `cut()`/`intersect()` so triangle counts are exact.

## Per-file summary

| File | Approx. Size (W × D × H, m) | Est. Triangles (Cap) | Glowing (`glow_*`) Parts | Doubts / Notes |
|---|---|---|---|---|
| `stream_trunk.sculta` | ~9.8 × 9.8 × 13.6 | ~378 (420) | None | Trunk foot `r = 3.5 m`, mid `r = 3.0 m`, top `r = 3.4 m` with 5 branch stubs (`z <= 13.55 m`); 6 roots stay `<= 5.0 m` (`<= 1.5 m` past foot) and `z <= 0.88 m < 0.9 m`. Verify spiral step clearance at `r = 9.5 m`. |
| `stream_leaf_a.sculta` | 7.0 × 6.4 × 5.4 | ~132 (150) | None | Origin at centre (`z = -2.7..+2.7 m`); 3 stacked 8-sided `flat()` lobes (lighter crown top, mid green, darker shade underside). |
| `stream_leaf_b.sculta` | 4.6 × 4.4 × 3.8 | ~96 (100) | None | Origin at centre (`z = -1.9..+1.9 m`); 3 stacked 6-sided `flat()` lobes (lighter crown top, mid green, darker shade underside). |
| `stream_mill.sculta` | 6.0 × 5.0 × 7.0 | ~476 (560) | None | Related to `village_house_*` with stone foot (`z = 0..1.05 m`), timber-framed plaster walls, red gable roof, teal shutters, and `-X` axle stub at `z = 2.00 m` (`x = -3.00..-2.28`). Verify wheel mount offset on `-X` side. |
| `stream_wheel.sculta` | 1.00 × 4.40 × 4.40 | ~396 (420) | None | Origin at hub, axis along `X` (wheel lies in `YZ` plane); 8 spokes (4 cross-bars), 2 10-sided felloe rims with clean joints, 12 paddles (`r = 2.20 m`). Note `r = 2.20 m` at `z = 2.00 m` dips `0.20 m` below `z = 0` into the stream trough. |
| `stream_cottage_a.sculta` | 5.0 × 4.0 × 5.0 | ~352 (380) | None | Front-gabled plaster cottage (ridge along `Y`) with stone plinth, red roof, timber posts/ties, front door + step, teal shutters. |
| `stream_cottage_b.sculta` | 4.0 × 3.6 × 4.0 | ~352 (380) | None | Compact side-gabled plaster cottage (ridge along `X`) with stone plinth, red roof, timber posts/ties, front door + step, teal shutters. |
| `stream_oak.sculta` | ~4.8 × 4.6 × 6.0 | ~240 (260) | None | Slightly leaning trunk + 4 unequal `smooth(60)` 7-sided crown masses (`#5CA84B`, `#3F8A3E`, `#2F6E35`). |
| `stream_poplar.sculta` | ~2.2 × 2.0 × 8.0 | ~164 (180) | None | Tall narrow silhouette with 3 stacked `smooth(60)` 6-sided crown masses. |
| `stream_apple.sculta` | ~4.5 × 4.2 × 3.6 | ~248 (260) | None | Low wide crown of 3 `smooth(60)` 6-sided masses + 6 red apples (`icosphere subdiv=0`, `#E5402F`). |
| `stream_bush.sculta` | ~2.2 × 2.0 × 1.2 | ~60 (90) | None | Three unequal `smooth(60)` `icosphere(subdiv=0)` masses (`#5CA84B`, `#3F8A3E`, `#2F6E35`). |
| `stream_bridge.sculta` | 2.6 × 6.0 × 1.34 | ~380 (420) | None | Span along `Y` (`-3.0..+3.0 m`), width along `X` (`-1.3..+1.3 m`); 9 tilted planks + 2 arched stringers rising `0.40 m` at `y = 0`, 8 thick posts, 6 rail segments. Rotate `90°` if placed across `X`. |
| `stream_fence.sculta` | 3.0 × 0.25 × 0.90 | ~60 (80) | None | Span along `X` (`-1.5..+1.5 m`); 3 slightly tilted posts (`>= 0.18 m`) + 2 rails (`>= 0.14 m`). |
| `stream_reeds.sculta` | ~0.7 × 0.7 × 1.50 | ~132 (150) | None | 3 leaning stalks (`0.12 m` square) with concentric brown cat-tail heads and 4 broad basal leaves (`>= 0.13 m`). |
| `stream_poppies.sculta` | ~0.9 × 0.8 × 0.50 | ~184 (200) | None | 5 chunky poppies (`3`-sided stems, `5`-sided `#E5402F` cups, `3`-sided `#142C49` centres) + 3 basal leaves (`>= 0.12 m`). |
| `stream_stones.sculta` | 2.4 × 1.4 × 0.88 | ~108 (130) | None | 3 unequal `smooth(60)` river-worn stones spanning `x = -1.20..+1.20 m`. |
| `stream_raft.sculta` | 3.0 × 3.0 × 1.10 | ~204 (220) | None | `0.40 m` thick plank tray with flat top at Sculta `z = 0.40 m` (prompt wrote `y = 0.4`, meaning height `0.40 m` above floor origin `z = 0`), 4 corner posts (`z = 1.10 m`) with hemp rope wraps. In Godot `MovingPlatform` (`y = 0` top), offset visual by `-0.40 m` in Y. |
| `stream_awning.sculta` | 3.0 × 2.0 × 2.80 | ~398 (420) | None | Market stand with 4 posts, 2 knee braces, 6 alternating blue (`#399AB5`) and cream (`#F5E8CF`) sloped awning stripes with scalloped front flaps, 2 framed wooden crates and 1 hooped barrel underneath. |

## Palette notes (sRGB)

- Grass `#74B544` `(0.455, 0.710, 0.267)`, Grass light `#93CB5C` `(0.576, 0.796, 0.361)`
- Crown green `#3F8A3E` `(0.247, 0.541, 0.243)`, Crown light `#5CA84B` `(0.361, 0.659, 0.294)`, Crown shade `#2F6E35` `(0.184, 0.431, 0.208)`
- Chalk `#EFE6D2` `(0.937, 0.902, 0.824)`, Chalk shade `#D2C5AB` `(0.824, 0.773, 0.671)`
- Timber `#8A5A34` `(0.541, 0.353, 0.204)`, Timber dark `#6A4225` `(0.416, 0.259, 0.145)`
- Red roof `#CF4A33` `(0.812, 0.290, 0.200)`, Red roof shade `#A93A28` `(0.663, 0.227, 0.157)`
- Plaster `#F5E8CF` `(0.961, 0.910, 0.812)`, Teal shutters `#2F8E93` `(0.184, 0.557, 0.576)`, Awning blue `#399AB5` `(0.224, 0.604, 0.710)`
- Poppy `#E5402F` `(0.898, 0.251, 0.184)`, Stone `#B9B09E` `(0.725, 0.690, 0.620)`, Stone shade `#988F7E` `(0.596, 0.561, 0.494)`
- Window glass `#2A3548` `(0.165, 0.208, 0.282)` (matches `village_house_*`), Poppy centre ink `#142C49` `(0.078, 0.173, 0.286)` (matches `village_door_meadow.sculta`)

## Export & integration checks still needed

1. Models were authored with file tools only (no Sculta CLI, terminal, or Godot run in this session), so `--strict --critique --scene` export, exact exported triangle counts, bounding boxes, and `q_budget` / `x_low_budget` / `r_camera_wall` remain unverified.
2. Confirm `stream_raft` vertical offset (`-0.40 m` in Godot Y so its `z = 0.40 m` top aligns with `MovingPlatform` collision `y = 0`) and `stream_wheel` axle alignment on the `-X` side of `stream_mill` (`z = 2.00 m`).
