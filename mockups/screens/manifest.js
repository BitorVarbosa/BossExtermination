/* =====================================================================================================================
   Boss Extermination mockups: the screen manifest. Loads every screens/NN_slug.js in order (classic scripts, so
   file:// works), tolerates a missing or broken file (the navigator still lists the others), then starts the app.
   SHARED FILE: screen agents never edit it (all 27 files are listed already).
   ===================================================================================================================== */
(function () {
  'use strict';
  var files = [
    '01_main_menu', '02_boss_selection', '03_character_selection', '04_hunt_start', '05_in_run_hud', '06_character_window',
    '07_inspect', '08_world_map', '09_quest_log', '10_quest_giver', '11_trader', '12_fountain', '13_chest_pile_tooltips',
    '14_level_up', '15_ability_unlock', '16_boss_raid_entrance', '17_pause', '18_settings', '19_victory', '20_defeat',
    '21_run_summary', '22_clue_site', '23_campfire', '24_help', '25_boot', '26_messages', '27_banners_confirmations',
    '99_gallery'
  ];
  var i = 0;
  function next() {
    if (i >= files.length) { window.BE.start(); return; }
    var name = files[i++];
    var s = document.createElement('script');
    s.src = 'screens/' + name + '.js';
    s.onload = next;
    s.onerror = function () { window.BE.warn('screens/' + name + '.js is missing'); next(); };
    document.body.appendChild(s);
  }
  next();
})();
