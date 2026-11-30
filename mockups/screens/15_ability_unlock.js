/* =====================================================================================================================
   Screen 15 · Ability-unlock toast — GDD §8.7 (unlock flow), §8.8 (hotbar placement, the New state), §15.3 (toasts),
   §15.9 row 15, §16.7 (ability unlock).
   The Warden learns Charge at level 5 (§5): scenario A's run view with its level rows at the moment of that level-up
   (Level 5, XP 3/66, Max HP 95, Energy 17: illustrative) and hotbar slot 2 still empty. 0.4 s after the level-up toast:
   `ability_learned`, 24 motes in the martial school colour burst around the hero (0.6 s), the toast "You learned Charge!
   — slot 2" rises (DD: 6 px, BACK out, 3.5 s), and Charge's 32-px icon pops on the hero (S17 pop + tilt kick) and flies
   hero → slot 2 in 0.45 s, lifting 20 canvas px, a trail of motes behind it; the slot knocks 2 px (DD KNOCK), its icon
   pops (S7) and it sparkles for 3 s (DD's "New" state: twinkling stars and the accent dot). Nothing pauses.
   Uses screen 14's in-run moment kit (BE.screens[14].kit).
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  function kit() { return BE.screens[14] && BE.screens[14].kit; }

  // the Warden at level 5 (§5, §6.8: L5 = STR 10, DEX 7, VIT 11 -> Max HP 30 + 10 + 33 + 2.5 × 4 + 12 (kit) = 95;
  // Energy 15 + 0.5 × 4 = 17); XP and current HP illustrative
  var L5 = { level: 5, xp: 3, xpNext: D.xpToNext[5], hp: 71, maxHp: 95, pool: 9, maxPool: 17 };
  // A's run at the moment it reached level 5: turn 176 in Harrowgate Heights (the Messages log's timeline, screen 26:
  // Proof of the Shadow accepted on turn 172, level 5 on 176), stage 1, before the first obelisk fell (0/3, Lair Intel 1)
  var RUN = { turn: 176, gold: 92 /* illustrative */, region: { name: 'Harrowgate Heights', exclusive: false, ring: 'R3' }, lairIntel: 1, counter: '0/3',
    tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 0/3' }, { kind: 'quest', text: 'Rime Shards 0/3' }] };
  var LOG = [
    { t: 'You stop: an Ogre Brute comes into view.', old: true },
    { t: 'The Ogre Brute notices you!', tone: 'warn', old: true },
    { t: 'You slay the Rat King. (+8 XP)', old: true },   // an R3 Standard kill: K(9) 10 x 0.8 (§6.6)
    { t: 'The Ogre Brute\'s Slam hits you for 9.', tone: 'hurt' }
  ];

  function build(variant) {
    return function (root, ctx) {
      var KIT = kit();
      if (!KIT) { BE.reportError('screen 15 needs screen 14\'s kit'); return; }
      root.classList.add('au-screen');
      var hud = KIT.hud(root, ctx, { scenario: 'A', turn: RUN.turn, gold: RUN.gold, region: RUN.region, lairIntel: RUN.lairIntel, counter: RUN.counter, tracker: RUN.tracker.slice(),
        toasts: [{ text: 'Level 5! (Vitality +1, Dexterity +1)', kind: 'success' }], log: LOG.slice() });
      if (!hud) return;
      var R = hud.rows;
      // level 5's rows
      var lv = R.H3.querySelector('.XpLabel'); if (lv) lv.textContent = 'Level ' + L5.level;
      KIT.bar(R.H10, { v: L5.xp / L5.xpNext, text: 'XP ' + L5.xp + '/' + L5.xpNext });
      var hpNums = R.H7.querySelector('.text.right'); if (hpNums && hpNums.lastChild) hpNums.lastChild.textContent = L5.hp + '/' + L5.maxHp;
      KIT.bar(R.H7, { v: L5.hp / L5.maxHp });
      var thr = R.H7.querySelector('.threat'); if (thr) { thr.style.setProperty('--from', (L5.hp - 9) / L5.maxHp); thr.style.setProperty('--w', 9 / L5.maxHp); }
      KIT.bar(R.H8, { v: L5.pool / L5.maxPool, text: L5.pool + '/' + L5.maxPool });
      // the level-up's log line (§8.7: one line in the progress tone)
      KIT.newRound(hud);
      KIT.log(hud, 'You reach level 5. (Vitality +1, Dexterity +1) You learned Charge!', null, 'XpLabel');
      // slot 2 is empty until Charge lands
      var old = hud.slots[2], empty = BE.at(U.slot({ kind: 'hotbar', key: 2 }), old.offsetLeft, old.offsetTop);
      old.parentNode.replaceChild(empty, old);
      hud.slots[2] = empty;
      KIT.fx(hud, 'world'); KIT.fx(hud, 'flight');
      ctx.parts = { hud: hud, KIT: KIT };
    };
  }

  var T = { learn: 0.10, fly: 0.20, dur: 0.45 };
  T.land = T.fly + T.dur;

  function enter(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT, world = KIT.fx(hud, 'world');
    var H = KIT.anchor(hud, 'hero'), school = D.schools.martial;
    // the level-up toast is already up (0.4 s earlier): it rose and holds
    ctx.after(T.learn, function () {
      KIT.toast(hud, ctx, 'You learned Charge! — slot 2', 'success', 3.5);
      KIT.burst(world, { x: H.x, y: H.y - 2, n: 24, even: true, angle: 0, r0: 10, speed: [150, 260], drag: 4.5, gravity: -50, life: [0.40, 0.60],
        size: [2, 4], colors: [school, '#E8E3DA', '#FFFFFF', school, '#F2C14E'], twinkle: true, shadow: true });
      var slot = hud.slots[2], target = KIT.centre(hud, slot);
      KIT.flyIcon(hud, BE.abilityIcon('charge'), { x: H.x, y: H.y - 8 }, { x: target.x, y: target.y }, {
        delay: 0, pop: T.fly - T.learn, dur: T.dur, lift: 20, trail: school,
        onLand: function () { land(ctx, hud, KIT); }
      });
    });
  }
  // Charge lands in slot 2: the slot fills, knocks 2 px, its icon pops (S7) and it sparkles 3 s (DD "New")
  function land(ctx, hud, KIT) {
    var old = hud.slots[2];
    var ab = D.abilityIndex.charge;
    var sl = BE.at(U.slot({ kind: 'hotbar', ability: 'charge', key: 2, cost: ab.cost, costKind: 'energy' }), old.offsetLeft, old.offsetTop);
    old.parentNode.replaceChild(sl, old);
    hud.slots[2] = sl;
    M.knock(sl, 2, 0, 1);
    if (sl.rig && sl.rig.scale && !BE.off()) { sl.rig.scale.kick(4); sl.rig.tilt.kick(-75); }
    KIT.sparkle(sl, 3.0);
  }

  var CAP = 'The Warden learns Charge at level 5 (§5, §8.7), on turn 176 of scenario A\'s run (stage 1, Harrowgate Heights, no obelisk down yet; the Messages log\'s timeline): 0.4 s after the level-up toast, `ability_learned`, 24 martial motes burst around the hero, the toast "You learned Charge! — slot 2" (3.5 s) rises, the 32-px icon pops on the hero and flies to the first empty hotbar slot (slot 2) in 0.45 s, lifting 20 px, trailing motes; slot 2 knocks 2 px, its icon pops (S7) and it sparkles 3 s (DD "New": twinkling stars, the accent dot). Scenario A\'s run view at that level-up (Level 5, XP 3/66, HP 71/95, Energy 9/17: illustrative).';
  BE.screen({
    num: 15, slug: 'ability_unlock', title: 'Ability-unlock toast', arrive: 'none', live: 'live',
    states: [
      { id: 'in_flight', label: 'The icon in flight', at: T.fly + 0.24, caption: 'Frozen 0.24 s into the flight (R replays the moment): the icon mid-arc over the map toward slot 2 with its mote trail, the motes bursting around the hero, the toast risen. ' + CAP, build: build({}), enter: enter },
      { id: 'sparkle', label: 'Slot 2 sparkles', at: T.land + 0.40, caption: 'Frozen 0.40 s after the landing: slot 2 holds Charge (cost chip 3, key 2), the "New" sparkle twinkling around it (3 s) with the accent dot, the toast "You learned Charge! — slot 2" under the level-up toast. ' + CAP, build: build({}), enter: enter },
      { id: 'live', label: 'The moment, live (R replays)', caption: 'The whole moment; the screenshot is its settled end (the sparkle over, toasts kept). ' + CAP, build: build({}), enter: enter }
    ]
  });
})();
