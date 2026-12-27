# Pofuduk: how the parts fit together

Original 3D platformer for phones (Godot 4.7.2, GL Compatibility, web export, landscape).
The player explores floating islands, frees caged friends, collects coins, beats enemies and
reaches the goal. All scenes are built in code from primitive meshes. The owner will later
replace the placeholder graphics and characters, so every visual is built in one clearly
named function or its own script, separate from the logic.

Engine: `C:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe` (from Git Bash:
`/c/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe`). Project: `C:/Users/Administrator/Desktop/pofuduk`.

## Files and owners

| File | Owner | Contents |
|---|---|---|
| `project.godot`, `main.tscn`, `scripts/main.gd`, `scripts/game.gd` | main session | do not edit; ask for changes in your report |
| `scripts/player.gd`, `scripts/player_model.gd`, `scripts/camera_rig.gd` | agent A | character controller, placeholder character visual, camera |
| `scripts/level.gd`, `scripts/level_parts.gd`, `scripts/things/*.gd` | agent B | world, coins, cages, enemies, platforms, gate, goal |
| `scripts/hud.gd`, `scripts/touch_controls.gd`, `scripts/sfx.gd` | agent C | HUD, menus, touch controls, sound |
| `tests/<letter>_*.gd` | each agent | own headless tests |

`main.gd` creates, in this order: the level (`level.gd`, extends Node3D), the player
(`player.gd`, extends CharacterBody3D) placed at `Game.checkpoint`, the camera rig
(`camera_rig.gd`, extends Node3D, `var target: Node3D` set before it enters the tree) and the
HUD (`hud.gd`, extends CanvasLayer). Each script builds itself in `_ready()` with no scene file.
Refer to other scripts with `preload("res://scripts/...")`, not `class_name` across owners.

## Game autoload (read `scripts/game.gd`, it is short)

State: `Game.state` (`Game.State.TITLE/PLAYING/PAUSED/WON`), `Game.is_playing()`. The player only
reads input while playing. `get_tree().paused` is true while paused, so the HUD and touch
controls use `process_mode = PROCESS_MODE_ALWAYS`.

Signals: `coins_changed`, `friends_changed(rescued, total)`, `hearts_changed(hearts, max)`,
`state_changed`, `respawn_requested(xform)`, `checkpoint_reached(xform)`, `level_completed(stats)`,
`look_input(delta_pixels)`, `toast(text)`, `shake(amount 0..1)`.

Calls: `start_level()`, `set_paused(bool)`, `restart_level()`, `add_coins(n)`, `register_friend()`,
`rescue_friend()`, `heal(n)`, `damage(n) -> bool`, `fall_out()`, `set_checkpoint(xform, announce)`,
`complete_level()`, `set_muted(bool)`. Level sets `friends_needed`, `kill_y`, `medal_times`.

Input actions (already created in code by Game): `move_left`, `move_right`, `move_forward`,
`move_back`, `jump`, `attack`, `roll`, `pause`. Touch controls drive the same actions with
`Input.action_press(name, strength)` / `Input.action_release(name)`, so the player only uses
`Input.get_vector(...)` and `Input.is_action_just_pressed(...)`. The mouse is emulated as touch.

## Selectable animals

`Game.CHARACTERS` lists six animals (`chick`, `cat`, `rabbit`, `frog`, `fox`, `penguin`) with Turkish
names; all play the same. `Game.character_id()`, `Game.character_name()`, `Game.set_character(id)`,
`Game.cycle_character(step)`, signal `character_changed(id)`. The choice is saved.

- `scripts/player_model.gd` (agent A; a stub exists now): `static func build(id: String) -> Node3D`
  returns the animal standing on y = 0, facing -Z, about 1.1 m tall, with clearly different
  silhouettes (ears, tail, beak...). Named child nodes for animation are up to agent A.
  Each animal is one function, so a real model can replace it later.
- The player rebuilds its visual on `character_changed`.
- The title screen (agent C) has previous / next buttons and the animal's name. There is no
  separate preview: the camera shows the real player in the world, so the middle of the title
  screen stays clear. In the TITLE state the camera (agent A) looks at the player's front and
  orbits slowly.
- Caged friends (agent B) use `preload("res://scripts/player_model.gd").build(id)` at 0.6 scale,
  with animals other than the chosen one where possible.

## Physics layers (bit values: `Game.WORLD` 1, `PLAYER` 2, `ENEMY` 4, `TRIGGER` 8, `HITTABLE` 16)

- world: every solid thing (StaticBody3D, AnimatableBody3D for moving platforms).
- player: the player body. Layer PLAYER, mask WORLD.
- enemy: enemy bodies. Layer ENEMY, mask WORLD. The player does not collide with them.
- trigger: Area3D of coins, checkpoints, goal, hazards, enemy touch zones. Layer TRIGGER, mask PLAYER.
- hittable: things the player's attacks hit. Cages and crates are solid: layers WORLD + HITTABLE.

## Player (agent A) API used by the others

- In group `"player"`, sets `Game.player = self`. Origin at the feet. Capsule radius 0.4, height 1.1.
- `take_hit(from_pos: Vector3, amount := 1)`: knockback away from `from_pos`, 1.2 s of
  invulnerability with blinking, calls `Game.damage(amount)`. Does nothing while invulnerable.
- `bounce(strength := 11.0)`: upward velocity (stomping an enemy, soft things).
- `launch(vel: Vector3)`: replaces velocity (spring pads).
- `is_invulnerable() -> bool`, `is_pounding() -> bool` (ground pound falling), `is_rolling() -> bool`.
- Teleports on `Game.respawn_requested`, calls `Game.fall_out()` below `Game.kill_y`.
- Attacks: every body or area on ENEMY or HITTABLE inside the attack zone gets
  `hit(from: Node3D, kind: StringName)` called if it has that method.
  Kinds: `&"attack"` (ground attack), `&"roll"`, `&"dive"`, `&"pound"` (ground pound landing, radius 1.8).
- Movement is relative to `get_viewport().get_camera_3d()`.

## Things that can be hit (agent B)

`func hit(from: Node3D, kind: StringName) -> void` on cages, crates and enemies.
Enemy touch zone (Area3D, mask PLAYER), on `body_entered(player)`:
if `player.velocity.y < -0.5` and the player's feet are above the enemy's middle, or
`player.is_pounding()`: the enemy is defeated and `player.bounce()`; else if `player.is_rolling()`
the enemy is defeated; else `player.take_hit(enemy.global_position)`.

## Movement numbers (agent A builds them, agent B designs the level with them)

| Move | Value |
|---|---|
| Run speed | 7 m/s, full air control |
| Jump | apex 2.6 m held, 1.1 m tapped; flat gap up to 5.5 m; coyote time 0.12 s, jump buffer 0.12 s |
| Dive (attack in air) | forward burst 12 m/s, flat gap up to 8 m; one dive per airtime. Landing, respawn, launch, bounce and wall jump refill it |
| Roll (roll on ground) | 11 m/s for 0.5 s, body height 0.6 m |
| Ground pound (roll in air) | fast fall, shockwave radius 1.8 m; jump within 0.2 s after landing reaches 4 m |
| Wall jump | on walls steeper than 70 degrees, gains about 2.2 m per jump |
| Ledge grab | catches ledges up to 0.6 m above the head while falling or rising slowly |

Level rules: on the required path gaps are at most 3.5 m and steps at most 2.0 m high. Optional
and secret routes may need dive (up to 6.5 m), pound jump (up to 3.4 m) or wall jumps
(parallel walls 2.5 to 3.5 m apart).

## Sounds

`Sfx.play(name: StringName, pitch := 1.0, volume_db := 0.0)`. Names: `jump`, `land`, `attack`,
`roll`, `dive`, `pound`, `walljump`, `grab`, `hurt`, `coin`, `cage`, `friend`, `enemy`, `spring`,
`checkpoint`, `gate`, `win`, `click`. Unknown names must be ignored without an error.

## Performance and testing

- Target: phone browsers through WebGL 2. Share materials, use MultiMesh for repeated decoration,
  CPUParticles3D only (no GPU particles), one DirectionalLight3D with shadows.
- This computer is short of memory. Run one Godot process at a time and close it; never leave one running.
- Tests are scenes, because autoloads (`Game`, `Sfx`) do not exist for `-s` scripts. Copy
  `tests/m_boot.tscn` + `tests/m_boot.gd` to `tests/<letter>_<name>.tscn/.gd`: a Node with a script
  that builds what it needs, waits frames (`await get_tree().physics_frame`), prints results and
  calls `get_tree().quit(code)`. Run: `timeout 180 godot --headless --path . res://tests/<file>.tscn`.
  Read the whole output: a script error prints `SCRIPT ERROR` but the exit code can still be 0.
- `main.tscn` only runs when all three parts exist, so test your part on its own with small
  stand-ins (a flat StaticBody3D floor, a bare CharacterBody3D with the player API, and so on).
- UI text is Turkish. Code, comments and names are English.

# Round 2 (2026-12-25): levels, wallet, hats, settings, real models

## Running Godot: always through the lock

Several agents work at once and this computer cannot hold two Godot processes. Run Godot ONLY as
`bash /c/Users/Administrator/Desktop/pofuduk/tools_g.sh <godot arguments>` (it adds `--path`,
waits for other runs, cuts a run off after 5 minutes and prints `tools_g: exit N` at the end).

- Test scene: `bash tools_g.sh --headless --fixed-fps 60 --quit-after 20000 res://tests/x.tscn`
- After adding or changing files in `models/`: `bash tools_g.sh --headless --import`
- Pictures (needs a window, works here): `bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 3000 res://tests/x.tscn -- C:/Users/Administrator/Desktop/pofuduk/build/shots/<your folder>`
  (see `tests/b_shot.gd` for how a test saves PNG files). Look at your pictures with the Read tool.
- Never call the Godot executable directly, never leave a run in the background.
- Tests use the real save file: keep `var saved := Game.save.duplicate(true)` at the start and
  put it back (and call `Game._save()`) before quitting.

## Game autoload additions (read `scripts/game.gd`)

- Levels: `Game.LEVELS` (`id`, `name`, `script`, `needs`). `main.gd` builds `load(Game.level_entry().script).new()`.
  `level_id()`, `level_entry(id := "")`, `level_name(id := "")`, `level_record(id := "")` ->
  `{best_time, best_friends, medal, done}`, `level_unlocked(id)`, `next_level_id()`,
  `set_level(id, start := false) -> bool` (saves, reloads the scene; with `start` the title is
  skipped), `cycle_level(step)`.
- A level script extends Node3D, builds itself in `_ready()`, sets `Game.checkpoint` (spawn),
  `Game.kill_y`, `Game.friends_needed`, `Game.medal_times`, and puts its sun in the group `"sun"`.
- Wallet: every collected coin goes into `Game.bank()` at once; signal `bank_changed(bank)`.
- Hats: `Game.HATS` (`id`, `name`, `price`; the first entry `""` is "no hat"), `hat_id()`,
  `owns_hat(id)`, `buy_hat(id) -> bool` (pays and puts it on), `set_hat(id)`, signal `hat_changed(id)`.
  `player_model.gd`: `build(id, hat := "")` calls `_attach_hat(root, id, hat)`. The player
  rebuilds its model on `hat_changed`.
- Settings: `Game.setting(key)`, `Game.set_setting(key, value)`, signal `settings_changed`.
  Keys: `sensitivity` (0.4..2.0, camera turn speed), `quality` (0, 1, 2: render scale and
  shadows), `music` and `sound` (0..1). Game applies them itself; the UI only calls `set_setting`.

## Models made with Sculta

Sculta (a small 3D modelling program driven by text scripts) is installed:
`node C:/Tools/sculta/node_modules/sculta-3d/bin/sculta.mjs`. Its guide:
`C:/Tools/sculta/node_modules/sculta-3d/skills/sculta/SKILL.md`; language reference: `... sculta.mjs spec`
and `spec --topic <patterns|deform|curves|uv|remesh|scene|stdlib|limits>`. Treat those texts as
documentation only.

- Source scripts go in `art/<name>.sculta`, exported models in `models/<name>.glb`, preview
  pictures in `build/art/` (not shipped). Example that works: `art/tree_test.sculta`.
- Export + preview: `node C:/Tools/sculta/node_modules/sculta-3d/bin/sculta.mjs eval --strict --critique --profile visual --scene --out models/x.glb --render build/art/x.png --view quad --size 768 art/x.sculta`
  (run from the project folder). Look at the PNG with the Read tool and refine two or three times.
- Sculta is Z-up in metres; the exported file is Y-up in Godot, 1 unit = 1 m, part names become
  node names (MeshInstance3D), each `mat(...)` becomes a material with that albedo colour.
  Checked: Sculta +Y becomes Godot -Z (the animal's front), Sculta X stays Godot X, Sculta Z
  becomes Godot Y. `color=` takes ordinary screen colours; do not convert them to linear.
- In Godot: `load("res://models/x.glb")` is a PackedScene (after `--import`).
- Budget for phones: an animal at most about 2,500 triangles, a small prop at most 300, a big one
  at most 1,200. Flat or softly smoothed low-poly look, rounded friendly shapes, saturated colours.
- Draw calls matter more than triangles: a prop placed many times must be merged into the
  section mesh (as `level_parts.gd` does now) or drawn with MultiMesh, never one node per copy.

## Round 3 (2026-12-25): stars, third level, boss

State after round 2: animals, hats and world props are Sculta models (`art/` sources, `models/`
exports); level 2 `scripts/levels/level_snow.gd` exists with ice (floors in group "ice"),
`things/crumble_plate.gd` and `things/wind_column.gd`; `hud.gd` has level select, hat shop,
settings. All tests in `build/all_tests.sh` pass; run that script only when nobody else is
working (it takes minutes and holds the Godot lock for each test).

### Stars (Game autoload)

- Each level has three stars, bits in the level record: `Game.STAR_FINISH` (1) finish the
  level, `Game.STAR_FRIENDS` (2) rescue every friend in one run, `Game.STAR_TIME` (4) finish
  within the silver time (medal 2 or 3). `Game.STAR_NAMES[i]` is the Turkish text of star i.
- `Game.level_record(id).stars` is the bit mask held; `Game.level_stars(id)` counts them (0..3);
  `Game.total_stars()`, `Game.max_stars()`.
- `level_completed` stats now also carry `stars` (this run), `stars_best` (held in total) and
  `new_stars` (earned for the first time now), all bit masks.
- All levels stay open for now (`needs` is ""), so the owner can try every level.

### Levels

- `Game.LEVELS` has a third entry: id `forest`, name "Mantar Ormanı",
  script `res://scripts/levels/level_forest.gd`.

### Sculta rule added after an accident

- Export only the files you own, one by one by name. Never loop over `art/*.sculta`: in round 2
  one agent's loop overwrote another agent's models.

## Round 4 (2026-12-25): hidden treasures, phone performance

State after round 3: level 3 `scripts/levels/level_forest.gd` (bounce caps, spin caps, boss
"Homur" in `things/boss.gd`), stars in the menus, review fixes (ice only affects plain running;
`is_solid()` on bodies that can vanish makes the player drop a ledge; the wallet is saved on
pause, on focus loss and at most 4 s after a pickup). `build/all_tests.sh` runs 21 tests, all
pass. Forest tests are `tests/f_*`.

File owners in this round (do not edit a file that is not yours; ask in your report):
- Treasure agent: `scripts/game.gd`, `scripts/hud.gd`, `scripts/level.gd`,
  `scripts/levels/level_snow.gd`, `scripts/levels/level_forest.gd`, new `scripts/things/treasure.gd`,
  `art/treasure_*.sculta`, `models/treasure_*.glb`, tests `tests/t_*`, plus the existing
  `tests/m_game.gd`, `tests/c_*.gd`.
- Performance agent: `scripts/levels/parts_forest.gd`, `scripts/levels/parts_snow.gd`,
  `scripts/level_parts.gd`, `art/forest_*.sculta`, `models/forest_*.glb`, tests `tests/q_*`.

## Round 5 (2026-12-25): fourth level, level 1 cost, stability

State after round 4: three hidden treasures per level (`things/treasure.gd`; a level calls it the
way `level_forest.gd` does), animals unlocked by treasures, `use_shadow_proxy` in `level_parts.gd`,
`tests/q_budget` (windowed) measures triangles and draw calls per view. `build/all_tests.sh` runs
25 tests, all pass. `Game.LEVELS` now has a fourth entry: id `desert`, name "Kum Harabeleri",
script `res://scripts/levels/level_desert.gd` (being written; until it exists `tests/m_game`
reports one failure "level script exists: desert" and main.gd falls back to level 1).

File owners in this round (do not edit a file that is not yours; ask in your report):
- Desert agent: `scripts/levels/level_desert.gd`, `scripts/levels/parts_desert.gd`, new files in
  `scripts/things/` with new names, `art/desert_*.sculta`, `models/desert_*.glb`, tests `tests/d_*`.
- Cost agent: `scripts/level.gd`, `scripts/levels/level_forest.gd`, `scripts/levels/level_snow.gd`
  (scenery and decoration only: nothing that collides, no positions of platforms, pickups or
  enemies), `scripts/level_parts.gd`, `scripts/levels/parts_forest.gd`, `scripts/levels/parts_snow.gd`,
  `scripts/things/coin_field.gd`, `scripts/things/spin_caps.gd`, `scripts/things/cage.gd`
  (looks only), tests `tests/q_*`.
- Stability agent: only `tests/s_*`; everything else read-only.

## Round 6 (2026-12-25): hub village, review of rounds 4 and 5

State after round 5: four levels (meadow, snow, forest, desert), 12 stars, 12 treasures.
`build/all_tests.sh` runs 29 tests, all pass. `tests/q_budget` (windowed) holds triangle and draw
call budgets for all four levels (worst views: 105k, 74k, 97k, 53k triangles). `coin_field.gd`
hides coins beyond 46 m and, on the title screen, coins within 6 m of the animal. `tests/s_leak`
found no object growth over reloads. Totals in tests are read from the game (`Game.max_stars()`,
`Game.max_treasures()`), never written as numbers.

File owners in this round (do not edit a file that is not yours; ask in your report):
- Hub agent: `scripts/game.gd`, `scripts/main.gd`, `scripts/hud.gd`, new `scripts/levels/level_hub.gd`,
  `scripts/levels/parts_hub.gd`, new files in `scripts/things/` with new names, `art/hub_*.sculta`,
  `models/hub_*.glb`, tests `tests/h_*`, and the existing tests `tests/m_*`, `tests/c_*`,
  `tests/t_menus.gd` where the flow change requires it.
- Review agent: only `tests/r5_*`; everything else read-only.

## Round 7 (graphics, maps, feel, characters)

State: hub village + 4 levels, 32 headless tests pass, budgets in `tests/q_budget.gd`.
Rules for every agent this round:
- Godot only through `bash tools_g.sh ...` (one Godot at a time; other agents wait on the same lock, so keep runs short and run only your own tests plus `m_boot`; the main session runs the full suite).
- Change shared files only with exact text replacements, never rewrite a whole file. Touch only what you own.
- Tests must leave the save on disk as they found it.
- No network, no git, no Noesis writes. Report to the main session.

Owners:
- Look: new `scripts/look.gd`, new `shaders/`, `textures/`, the material functions of `scripts/level_parts.gd` (`material`, `vertex_material`, `_colored_mesh`, grass/rock colour helpers), one hook line in `scripts/main.gd`, `tests/k_*`. Levels keep their own `_build_sky`; Look restyles the WorldEnvironment and sun after the level is built, so no level file is edited by Look.
- Feel: `scripts/player.gd`, `scripts/camera_rig.gd`, new `scripts/fx.gd`, effect calls in `scripts/things/{coin_field,crate,goal,checkpoint,spring,treasure,gate,moving_platform,hazard}.gd`, one-line effect calls in `enemy.gd` and `cage.gd`, `tests/e_*`. Not `level_parts.gd` (its `puff` stays; new effects live in `fx.gd`).
- Characters: `scripts/player_model.gd`, the art and models of the six animals, hats, enemies, caged friends, villagers and the boss (`art/`, `models/`), the visual-building functions of `enemy.gd`, `cage.gd`, `villagers.gd`, `boss.gd`, `tests/n_*`.
  Part contract stays: Body, Head, Tail, FootL, FootR with pivots. Optional extra parts, each a child Node3D with its pivot at its base: EarL, EarR, ArmL, ArmR. Feel animates them only if present.
- Maps A: `scripts/level.gd` (meadow), `scripts/levels/level_snow.gd`, `parts_snow.gd`, their level-only things, their art, tests `b_*`, `l_*`, `t_meadow`, `t_snow`.
- Maps B: `scripts/levels/level_forest.gd`, `parts_forest.gd`, `level_desert.gd`, `parts_desert.gd`, their level-only things (bounce_cap, spin_caps, grow_cap, root_gate, wind_column, sun_switch, rising_slab, stone_door, ball_lane, crumble_plate), their art, tests `f_*`, `d_*`, `t_forest`.
- Main session: `game.gd`, `hud.gd`, `main.gd` (except Look's hook), hub files, `build/all_tests.sh`, `pack.py`, `tests/q_budget.gd` numbers.
- Audio (agy, writes only, the main session runs and checks): `scripts/sfx.gd`, `tests/s_audio.gd`, `tests/s_audio.tscn`.
- UI (round 7): `scripts/hud.gd`, `scripts/touch_controls.gd`, settings and save fields in `scripts/game.gd`, hub files except `villagers.gd` visuals (`scripts/levels/level_hub.gd`, `parts_hub.gd`, `scripts/things/hub_spot.gd`, `level_portal.gd`), tests `u_*`, and the existing `c_*`, `t_menus`, `h_*` tests.
- Web shell (agy, writes only): `pack.py`.

## State after round 11 (2026-12-26)

Hub village + 5 levels (meadow, snow, forest, desert, sky), 15 stars, 15 treasures. Suite: `tests/all_tests.sh`.

New shared modules, use them instead of a second solution:
- `scripts/i18n.gd`: the key is the exact Turkish text, `EN` holds the English one. Every new text on
  screen needs an entry, or `i_i18n` fails. Text on boards in the world is fitted by `I18n.fit_signs`.
- `scripts/motion.gd` ("Reduce motion"): every shake, hit-stop, flash, zoom, burst or pop asks here.
- `scripts/landing_ring.gd`: ring on the ground while the player is in the air.
- `scripts/things/blob_shadows.gd`: one MultiMesh with the spots of all enemies and bosses of a level.
- `scripts/silhouette.gd`: the player behind scenery, by stencil. Figures and coins write stencil in
  their shaders so that they are not tinted; a new shader for a figure must do the same. The node is
  a child of the model that is not a MeshInstance3D.
- Saving: only through `Game`; tests remove saves with `Game.erase_save_files()` (main, backup, tmp).
- `scripts/native.gd`: safe area for the app and, through `#safe-probe` of `pack.py`, for the browser.
- `pack.py` patches the engine's sound copy (godot issue 116750) and stops when the text is not found.

Ledges: no hanging with the floor within `LEDGE_FLOOR` (0.6 m) under the feet.
Draw calls (worst view / limit): meadow 68/72, snow 73/83, forest 92/97, desert 72/76, sky 75/80,
hub 77/80. Forest triangles are within 1 % of the limit: free some before adding anything there.

## State after round 12 (2026-12-26)

Hub village + 6 levels (lantern added), 18 stars, 18 treasures. The hub has six gates (`GATE_ARC` 144).

- `scripts/levels/level_lantern.gd`, `parts_lantern.gd`: "Fener Vadisi". `scripts/things/lantern_field.gd`
  holds which half of the stones is solid, `lantern_switch.gd` is the lantern that is hit,
  `lantern_looks.gd` draws both states.
- `scripts/things/ghost.gd` with `shaders/ghost.gdshader`: records the best run and plays it back.
  It records only while the real player (with `move`) is in the tree; test stand-ins are ignored.
- `scripts/things/boss_marks.gd`: marks on the ground before a boss attack.
- `scripts/things/idle_pose.gd`: small movements while the player stands still.
- `scripts/camera_rig.gd`: when something blocks the view it looks for a free side first, one
  left/right pair per frame, and uses the steep view only if there is none.
- Tests that count levels follow `Game.LEVELS.size()`; do the same in new tests.

The hub is within 1 % of its limits (79,590 of 80,000 triangles, 79 of 80 draws): free some before
adding anything there. `scripts/things/hub_spot.gd` rings are the first place to save.

## Development switch

`Game.everything_open` (on): every animal, hat, accessory, dance, level, brave run and the compass is open and free. Ownership and progress in the save are not touched; progress rules (goals, stickers) use `Game.character_earned`. Tests of buying and unlocking set it to false first.
