/* =====================================================================================================================
   Screen 5 · In-run HUD (§2 S6; §15.2 sidebar H1-H17, §15.3 map-area HUD, §14.6 minimap, §16 feel).
   Every state is drawn by the shared HUD component js/hud.js (BE.hud.render), which other in-run screens reuse.
   index.html does not list js/hud.js yet, so this file loads it (Core: add <script src="js/hud.js"> after
   backdrops.js and this guard becomes a no-op).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  if (!BE.hud && !document.querySelector('script[src="js/hud.js"]')) {
    var s = document.createElement('script'); s.src = 'js/hud.js'; s.async = false; document.head.appendChild(s);
  }
  var h = BE.h;

  // draw the HUD for a state; underlaid (Pause, dialogs over the run) = quiet: no tooltip, hint or pointer
  function draw(root, ctx, opts) {
    if (!BE.hud) { BE.reportError('screen 5: js/hud.js is not loaded'); return null; }
    opts.size = ctx.W + 'x' + ctx.H;
    // under a modal or an exclusive window (Pause, dialogs): no tooltip, hint or pointer, and the map-area HUD hides (§15.3)
    if (ctx.underlaid) { opts.quiet = true; opts.passive = true; opts.hideMapHud = true; opts.underModal = true; }
    var hud = BE.hud.render(root, opts);
    ctx.hud = hud;
    if (ctx.live && !ctx.underlaid) liveKeys(ctx, hud);
    return hud;
  }
  // live flow: the hotbar digits press their slot (S7 press) and name it in the caption (H14)
  function liveKeys(ctx, hud) {
    ctx.onKey(function (e) {
      var n = /^[1-9]$/.test(e.key) ? +e.key : 0;
      if (!n || !hud.slots[n]) return false;
      var sl = hud.slots[n];
      if (sl.rig) sl.rig.press();
      hud.setCaption(n);
      return true;
    });
  }
  function enter(ctx) { if (ctx.hud) ctx.hud.enter(); }

  BE.screen({
    num: 5, slug: 'in_run_hud', title: 'In-run HUD (S6)',
    arrive: 'none',
    live: 'a_idle',
    states: [
      { id: 'a_idle', label: 'A idle: Owlbear hovered',
        caption: 'Scenario A (turn 412, Stonewatch Fells, Warden L7): the Owlbear hovered with its §15.6 tooltip, the hint chip "ATTACK · PROVOKES", the travel path to it with its cost ghost on the corruption bar (412 » 415), the Skull Spider\'s edge arrow, the adjacent Ogre Brute (ATK 9, the HP bar\'s threat stripe). Rows H1-H17, the tracker, the feature chip and toasts. R replays: tracker rows, toasts, the DH hover kick, the tooltip pop after 0.40 s.',
        build: function (root, ctx) {
          // the live flow lands here after Hunt start: BE.liveRun() gives the scenario whose boss AND hero the player
          // picked (A Glacius + Warden, B Pyraxis + Ranger, C Morvath + Pyromancer), else the run at its turn 0 at the
          // camp with the picked boss and hero (never another hero's HUD); live, the pointer hovers for real (no forced
          // tooltip or drawn cursor). The navigator always shows A with the Owlbear hovered.
          if (ctx.live && !ctx.underlaid && BE.liveRun) {
            var run = BE.liveRun();
            draw(root, ctx, run.scenario ? { scenario: run.scenario } : { scenario: 'A', variant: 'start', boss: run.boss, character: run.character, expert: run.expert });
            return;
          }
          draw(root, ctx, { scenario: 'A', hover: { id: 'owlbear', side: -1, px: 40, py: 26 } });
        }, enter: enter },
      { id: 'a_800', label: 'A at 800 x 450', size: '800x450',
        caption: 'Scenario A at the minimum 800 x 450 canvas: the In-view list capped at 2 rows ("+2 more · Tab"), the log at 3 lines, slot 2 (Charge, cooling: the sweep and "2", READY IN 2 as the SKILLS tab says) hovered: the caption "2 · Charge · 3 Energy · CD 4 · range 1-4" and the Energy cost ghost "9 » 6".',
        build: function (root, ctx) { draw(root, ctx, { scenario: 'A', hotbarHover: 2, toasts: [{ text: 'You stop: an Ogre Brute comes into view.', kind: 'warning' }] }); }, enter: enter },
      { id: 'c_aiming', label: 'C aiming Fireball',
        caption: 'Scenario C (turn 1,090, stage 6, past 90 %): the Pyromancer aims Fireball at a wave of undead. The cast panel replaces the caption (H14), In-view moves to y 354 with predictions and KILL, slot 2 Active, the Mana cost ghost "21 » 16"; the range tint clipped to sight with the out-of-sight shade, the 3×3 blast, brackets, predicted labels, the target card, the corruption vignette and the danger pulse.',
        build: function (root, ctx) { draw(root, ctx, { scenario: 'C', variant: 'aim' }); }, enter: enter },
      { id: 'boss_fight', label: 'Boss fight: Glacius WARDED',
        caption: 'A boss fight in the Frozen Wastes: the boss bar with WARDED (pulsing) and GUARD 5, the ward ripple and the WARDED word on each hit, the ice shell, the ki aura and rim glow, Cold Presence\'s frost shards, Frost Breath\'s telegraphed cone, the threat stripe "−58" (Frost Breath 36 × 1.4 level gap × 1.15 Chilled 3), the hunt toast and log tones.',
        build: function (root, ctx) { draw(root, ctx, { scenario: 'A', variant: 'boss' }); }, enter: enter },
      { id: 'low_hp', label: 'Low HP: heartbeat',
        caption: 'Low HP (19/108, ≤ 25 %): the HP bar\'s low frame and its 0.8-s danger pulse, the heartbeat vignette (24 px, every 0.9 s), the tip toast; the Health Potion slot hovered shows the heal preview "19 » 51". R replays the crit Slam: lunge, white flash, hit squash, "18!", knock, loss ghost, sidebar jolt (S14), damage band.',
        build: function (root, ctx) { draw(root, ctx, { scenario: 'A', variant: 'lowhp' }); },
        enter: function (ctx) { if (!ctx.hud) return; ctx.hud.enter(); BE.hud.hitMoment(ctx.hud, { delay: 0.2 }); } },
      { id: 'arrival', label: 'Run start: the arrival motion',
        caption: 'BE.hud.arrive (shared with screen 4): turn 0 at the Hunter\'s Camp. The intro zoom (S12: 2× the view springing to 1× on 150/10), the sidebar sliding in and slamming to a stop (S13: 300/1, clamped, target tweened over 1.2 s QUINT out), "THE HUNT BEGINS" and §3\'s run-start log line, then the tracker rows spring in from the left 0.05 s apart and the minimap pops (S11). The screenshot is a composite still (view at 1.5×, sidebar sliding, banner); open the page and press R to watch it.',
        build: function (root, ctx) { draw(root, ctx, { scenario: 'A', variant: 'start', arrival: true }); },
        enter: function (ctx) { if (ctx.hud) BE.hud.arrive(ctx.hud, { still: ctx.static && BE.params.at == null }); } }
    ]
  });
})();
