#!/bin/bash
# Runs every headless test one after another and writes a summary.
cd "$(dirname "$0")/.."
mkdir -p build || exit 1
out=build/all_tests.log; : > "$out" || exit 1
failed=0
source tests/log_rules.sh || exit 1
record_result() {
  local log="$1" status="$2"
  if [ "$status" -ne 0 ]; then
    echo "FAIL runner exit $status" >> "$log"
  fi
  if ! grep -aqE '^RESULT|ALL OK|^boot ok|done, failures:' "$log"; then
    echo "FAIL no verdict, the run was cut off" >> "$log"
    failed=1
  fi
  local errors
  errors=$(log_bad "$log" | grep -acE "$BAD")
  if [[ $status != 0 || $errors != 0 ]]; then failed=1; fi
  echo "errors+fails: $errors" >> "$out"
  grep -avE '^ok|^  ok|^$' "$log" | tail -4 >> "$out"
}
# The export leaves these folders out: a shipped script that preloads from them breaks the packed game.
echo "=== packed_paths" >> "$out"
if grep -rnE 'load\("res://(art|tests|build|tools)/' scripts shaders main.tscn project.godot >> "$out"; then echo "errors+fails: 1" >> "$out"; failed=1; else echo "errors+fails: 0" >> "$out"; fi
for t in z_save_empty z_rules21 ads_rules ads_flow ads_ui ads_ios_parse m_boot m_game m_start m_restart a_moves a_camera a_world b_level b_things b_run c_ui c_menus c_main l_snow_level l_snow_run f_forest_level f_forest_run f_boss f_forest_main t_meadow t_snow t_forest t_menus d_desert_level d_desert_run d_desert_treasure d_desert_main h_hub_level h_hub_flow h_hub_leak n_model p_fallback l_snow_main s_audio e_fx k_look u_ui r5_checks e2_feel e2_roofs g_sky_level g_sky_run g_sky_treasure g_sky_main w_perf n_fit x_native y_haptics y_comfort y_motion z_goals z_hub_progress i_i18n s_save r_touch r_camera r_jump web_safe_units r_motion r_motion_run x_blobs x_silhouette v_boss_warn v_idle r_camera_view r_cutout w_ghost o_lantern_level o_lantern_run o_lantern_switch o_lantern_treasure o_hub_full n_animals z_village y_propeller title_layout ui_anim ui_settings challenge_probe challenge_rules challenge_bots compass brave save_code dance photo album r_dive boot_time net_codec net_room room_ui net_live open_all live_world a_attack s_baked boot_staged world_kit world_collision wardrobe r16_readability cave_layout cave_run cave_treasure boss_arenas r16_animals net_game ui_round16 travellers palm_layout z_raft z_dock palm_run palm_treasure extras z_ad_defaults z_boss_exit z_brave_route z_close_save z_first_play z_guest_controls z_mix_steps z_old_slots z_traveller_sets z_turn_steps z_ui_places z_views z_wardrobe_tabs z_web_title room_space z_monkey z_licences z_duck z_voice z_share z_splash z_icons s_leak z_tour z_chase; do
  echo "=== $t" >> $out
  # The loopback room tests use the wall clock.
  pace="--fixed-fps 60"; [[ $t = net_live || $t = net_game ]] && pace="--max-fps 60"
  bash tools_g.sh --headless $pace --quit-after 200000 res://tests/$t.tscn > build/t_$t.log 2>&1
  record_result "build/t_$t.log" "$?"
done
# Long: one place at a time, each within the runner's limit.
for place in course meadow snow forest desert sky lantern cave palm hub; do
  echo "=== r_camera_wall $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/r_camera_wall.tscn -- only=$place > build/t_r_camera_wall_$place.log 2>&1
  record_result "build/t_r_camera_wall_$place.log" "$?"
done
# The places with poses in r_camera_fade.
for place in meadow snow forest desert hub; do
  echo "=== r_camera_fade $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/r_camera_fade.tscn -- only=$place > build/t_r_camera_fade_$place.log 2>&1
  record_result "build/t_r_camera_fade_$place.log" "$?"
done
for place in meadow snow forest desert sky lantern cave palm hub; do
  echo "=== r_camera_open $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/r_camera_open.tscn -- only=$place > build/t_r_camera_open_$place.log 2>&1
  record_result "build/t_r_camera_open_$place.log" "$?"
done
for place in meadow snow forest desert sky lantern cave palm; do
  echo "=== e_roam $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/e_roam.tscn -- $place > build/t_e_roam_$place.log 2>&1
  record_result "build/t_e_roam_$place.log" "$?"
done
for place in meadow snow forest desert sky lantern cave palm hub; do
  echo "=== z_solid $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/z_solid.tscn -- only=$place > build/t_z_solid_$place.log 2>&1
  record_result "build/t_z_solid_$place.log" "$?"
done
for place in meadow snow forest desert sky lantern cave palm; do
  echo "=== j_gaps $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/j_gaps.tscn -- $place > build/t_j_gaps_$place.log 2>&1
  record_result "build/t_j_gaps_$place.log" "$?"
done
for place in meadow snow forest desert sky lantern cave palm; do
  echo "=== z_lanes $place" >> $out
  bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/z_lanes.tscn -- only=$place > build/t_z_lanes_$place.log 2>&1
  record_result "build/t_z_lanes_$place.log" "$?"
done
if [[ ${NO_WINDOW:-0} == 1 ]]; then
  echo "SKIP windowed (no display)" | tee -a "$out"
else
  for t in q_budget x_low_budget challenge_budget; do
    echo "=== $t" >> "$out"
    log="build/t_$t.log"
    bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --audio-driver Dummy --quit-after 200000 res://tests/$t.tscn > "$log" 2>&1
    status=$?
    if grep -aqF 'views NOT measured' "$log"; then
      echo "SKIP windowed (no display)" | tee -a "$out"
      failed=1
    fi
    record_result "$log" "$status"
  done
fi
echo "=== DONE" >> $out
exit "$failed"
