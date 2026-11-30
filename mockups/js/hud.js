/* =====================================================================================================================
   Boss Extermination mockups: the in-run HUD (GDD §15.1-15.3, §14.6, §16.2-16.4, §16.8-16.12, §17.3, §17.4).
   Owned by screen 5 (In-run HUD); shared by every in-run screen (windows, dialogs, Pause, banners, endings...).

   BE.hud.render(stage, opts) draws one moment of a hunt into `stage` (a screen root, 960 x 540 or 800 x 450) and
   returns handles so other screens can overlay windows, dialogs, tooltips, banners and toasts on the run view.

     var hud = BE.hud.render(root, {scenario: 'A'});                 // A, B or C (§15.9)
     opts: size '960x540'|'800x450' (default: the stage's) · variant 'start' (turn 0 at the Hunter's Camp) | 'boss' (A's
           Glacius fight in the Frozen Wastes) | 'lowhp' (A after a crit Slam) | 'aim' (C aiming Fireball) | 'raid' (B,
           Pyraxis landed) · docks {left: w, right: w} (open docked windows: the free rect and the camera follow, §15.4;
           a window that would leave the free rect under 80 px floats instead: layout.floating) · world 'camp' (this
           moment of the scenario at the Hunter's Camp: the hunt-start camp world, the scenario's sidebar kept)
           · hover {id, side, tooltip, path, cursor} (force a hovered entity) · hotbarHover n · quiet (no tooltip, hint
           or cursor: under a modal) · hideMapHud (under exclusive windows) · toasts [...] · banner [lines] ·
           feature 'text'|null · bossBar bool · log [...] · boss/character (variant 'start' only: BE.session's picks)
     hud.layers.{world, cam, overlays, fx, maphud, sidebar, windows, tips, modal, toasts, cursor}: append your own
     hud.layout {W, H, mapW, free: {x, y, w, h}, ax, ay}; hud.cell(i, j) -> the canvas rect of cell (i, j) from the hero
     hud.entities[id] {def, el, sprite, plate, rig, rect}; hud.rows.H1 ... H17; hud.minimap; hud.model (the numbers)
     hud.toast(text, {kind, merge, animate}) · hud.banner(lines, {animate, hold}) · hud.tooltip(tipEl, anchorRect, side)
     hud.creatureTip(id) -> a tooltip element (§15.6 templates) · hud.placeWorldTip(tip, id) · hud.showHover(id, opts)
     hud.enter(opts) plays the state motion (tracker rows, toasts, hover kick, tooltip pop, boss bar SNAP ...)
   BE.hud.arrive(hud, opts) plays the run-start arrival (§16.12): the intro zoom (S12: view size 2 -> 1 on 150/10),
   the sidebar slide-in slam (S13: 300/1 clamped, target tweened +240 -> 0 over 1.2 s QUINT out), the opening banner
   and log line (§3), then the map-area HUD springs in (tracker rows from the left 0.05 s apart, minimap S11 pop).
   Every motion goes through BE.motion / BE.Spring on the motion clock (static screenshots settle it).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  if (!BE || BE.hud) return;
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K;
  var HUD = BE.hud = {};
  var CELL = 64, SIDE = 240, FOV2 = 42;   // 64 canvas px per 128-px cell (zoom 0.5); FOV r(r+1) = 42 (§4.9)

  /* =================================================================== small helpers */
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function bayer(x, y) { return (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16; }
  function rgb(hex) { hex = String(hex).replace('#', ''); return [parseInt(hex.substr(0, 2), 16), parseInt(hex.substr(2, 2), 16), parseInt(hex.substr(4, 2), 16)]; }
  function mixc(a, b, k) { return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k]; }
  function css(c, a) { return 'rgba(' + Math.round(c[0]) + ',' + Math.round(c[1]) + ',' + Math.round(c[2]) + ',' + (a == null ? 1 : a) + ')'; }
  function hashf(i, j, s) { var x = Math.imul((i | 0) ^ 0x27d4eb2d, 0x165667b1) ^ Math.imul((j | 0) + 0x3c6ef372, 0x27d4eb2f) ^ Math.imul((s | 0) + 0x61c88647, 0x85ebca6b); x ^= x >>> 15; x = Math.imul(x, 0x2c1b3c6d); x ^= x >>> 12; x = Math.imul(x, 0x297a2d39); x ^= x >>> 15; return (x >>> 0) / 4294967296; }
  function smooth(i, j, s, sc) {   // value noise in [0, 1)
    var x = i / sc, y = j / sc, x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0;
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
    var a = hashf(x0, y0, s), b = hashf(x0 + 1, y0, s), c = hashf(x0, y0 + 1, s), d = hashf(x0 + 1, y0 + 1, s);
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
  }
  function cheb(i, j) { return Math.max(Math.abs(i), Math.abs(j)); }
  function inFov(i, j) { return i * i + j * j <= FOV2; }
  function cv(w, hh) { var c = document.createElement('canvas'); c.width = w; c.height = hh; return c; }
  function rectsHit(a, b) { return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h; }
  function cssVar(name, el) { return getComputedStyle(el || document.documentElement).getPropertyValue(name).trim(); }
  var GAP = function (lv, hero) { var d = lv - hero; return d <= -3 ? 'trivial' : d <= -1 ? 'easy' : d <= 1 ? 'even' : d <= 3 ? 'hard' : 'deadly'; };

  /* =================================================================== biomes (§10.4 looks, §17.4 map colours) */
  var BIOMES = {
    heartland_meadow: { name: 'Heartland Meadow', map: { ground: '#6F8A3E', tree: '#3E5A2B', rock: '#7E7B69', bush: '#58783A', water: '#4F86B8' }, tint: [1.00, 1.00, 0.96], mix: [45, 15, 40], share: 0.06 },
    whispering_woods: { name: 'Whispering Woods', map: { ground: '#4E6634', tree: '#2B4325', rock: '#6A695A', bush: '#46683C', water: '#3F7396' }, tint: [0.88, 0.96, 0.86], mix: [75, 5, 20], share: 0.22 },
    stonebarrow_highlands: { name: 'Stonebarrow Highlands', map: { ground: '#857762', tree: '#3F5634', rock: '#9C978A', bush: '#7A5B72', water: '#456E8C' }, tint: [0.94, 0.92, 0.88], mix: [15, 70, 15], share: 0.15 },
    necropolis: { name: 'Necropolis', map: { ground: '#57535F', tree: '#3A3138', rock: '#7A7684', bush: '#9893A0', water: '#24272D' }, tint: [0.74, 0.82, 0.92], mix: [15, 25, 60], share: 0.12, noRock: true },
    frozen_wastes: { name: 'Frozen Wastes', map: { ground: '#9AAEBD', tree: '#4D6E73', rock: '#8EA2AE', bush: '#A3D7E8', water: '#6AA8CC' }, tint: [0.84, 0.94, 1.00], mix: [25, 15, 60], share: 0.06, noBush: true },
    ember_peaks: { name: 'Ember Peaks', map: { ground: '#423838', tree: '#2C2323', rock: '#5C4B49', bush: '#6E625C', water: '#E8692A' }, tint: [1.00, 0.86, 0.76], mix: [10, 75, 15], share: 0.12 }
  };

  /* =================================================================== the scenario models (§15.9; values marked
     illustrative are not fixed by the GDD) */
  function ability(id) { return BE.data.abilityIndex[id] || { id: id, name: id, cost: 0 }; }
  function itemName(id) { var it = BE.data.items[id]; return it ? it.name : id; }

  // creature tooltips (§15.6 creature template; §11.11 wording)
  function tipOwlbear() {
    return { title: 'Owlbear', level: 7, subtitle: 'PASSIVE · 3 CELLS', lines: [
      { bar: true }, { text: 'Passive: fights back if attacked.', color: 'var(--disp-passive)' }, 'Won\'t attack unless provoked.',
      'Maul · melee · hits you for 8 Slashing', 'Enrage: at half health, +4 Attack for good', { text: 'Resists nothing.', cls: 'MutedLabel' },
      'Drops: Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%'], footer: 'CLICK: ATTACK · PROVOKES (1 TURN) · V: DETAILS' };
  }

  function baseModel(sid) {
    var D = BE.data, S = D.scenarios[sid];
    var boss = D.bosses[S.boss], ch = D.characters[S.character];
    return {
      sid: sid, S: S, boss: boss, ch: ch, hunt: boss.hunt, expert: !!S.expert, seed: S.seed,
      turn: S.turn, maxTurns: S.maxTurns, stage: S.stage, stages: S.stages || 6,
      level: S.level, xp: S.xp, xpNext: S.xpNext, hp: S.hp, maxHp: S.maxHp, pool: S.pool, maxPool: S.maxPool,
      resource: S.resource, gold: S.gold, lairIntel: S.lairIntel, gateChip: S.gateChip, counter: S.trackerCounter,
      region: { name: S.region.name, exclusive: !!S.region.exclusive, ring: S.region.ring }, biome: 'stonebarrow_highlands',
      hotbar: S.hotbar.slice(), conditions: (S.conditions || []).slice(), tracker: (S.tracker || []).slice(),
      entities: [], obstacles: {}, explored: null, toasts: [], log: [], feature: null, badges: {}, threat: 0, threatLethal: false,
      regen: { segments: 2, lit: 1 }, bossBar: false, edgeFlag: null, minimap: { markers: [], circles: [], flag: null },
      seedN: BE.hash(sid + 'world')
    };
  }
  // obstacle layout helper: [[i, j, look], ...]
  function setObs(m, list) { list.forEach(function (o) { m.obstacles[o[0] + ',' + o[1]] = o[2]; }); }
  // trail-shaped explored memory: cells within `r` (+ noise) of a polyline the hero walked, plus the FOV disc
  function trailExplored(m, pts, r) {
    return function (i, j) {
      if (inFov(i, j)) return true;
      var best = 1e9;
      for (var k = 0; k < pts.length - 1; k++) {
        var ax = pts[k][0], ay = pts[k][1], bx = pts[k + 1][0], by = pts[k + 1][1];
        var dx = bx - ax, dy = by - ay, L2 = dx * dx + dy * dy || 1, t = Math.max(0, Math.min(1, ((i - ax) * dx + (j - ay) * dy) / L2));
        var px = ax + dx * t - i, py = ay + dy * t - j; best = Math.min(best, Math.sqrt(px * px + py * py));
      }
      return best <= r + 2.2 * (smooth(i, j, m.seedN + 7, 3) - 0.5);
    };
  }

  // ---- A (default): Standard vs Glacius, turn 412, Stonewatch Fells (R2), Warden L7 (§15.9) ----
  function compA(m) {
    m.biome = 'stonebarrow_highlands';
    m.entities = [
      { id: 'hero', kind: 'hero', art: m.ch.art, name: m.ch.name, at: [0, 0] },
      { id: 'ogre_brute', kind: 'creature', art: 'ogre_brute', name: 'Ogre Brute', at: [1, 0], level: 8, disp: 'hostile', state: 'HUNTING YOU', rank: 'Strong',
        hp: 206, maxHp: 206 /* L8 Strong: round(hit(8) x k(8) x 2 x 1.2) (§6.10; §11's L9 example has 243), as BE.tips */, chip: 'ATK 9', threat: 9,
        tip: { title: 'Ogre Brute', level: 8, subtitle: 'STRONG · HUNTING YOU · 1 CELL', lines: [{ bar: true },
          { text: 'Hostile: hunts you once it notices you.', color: 'var(--disp-hostile)' }, { text: 'Can hit you for 9 next turn (Slam).', cls: 'DangerLabel' },
          'Slam · melee · hits you for 9 Slashing', 'Enrage: at half health, attacks harder for good', { text: 'Resists nothing.', cls: 'MutedLabel' },
          'Drops: Meat Ration 25% · gold 60% · gear 25%'], footer: 'CLICK: ATTACK (1 TURN) · V: DETAILS' } },
      { id: 'owlbear', kind: 'creature', art: 'owlbear', name: 'Owlbear', at: [-3, 2], level: 7, disp: 'passive', state: 'PASSIVE', rank: 'Standard',
        hp: 101, maxHp: 101, chip: 'PASSIVE', tip: tipOwlbear() },
      { id: 'skull_spider', kind: 'creature', art: 'skull_spider', name: 'Skull Spider', at: [2, 5], level: 6 /* illustrative */, disp: 'hostile', state: 'SEARCHING', rank: 'Standard',
        hp: 38, maxHp: 38 /* illustrative */, chip: '?', search: true,
        tip: { title: 'Skull Spider', level: 6, subtitle: 'SEARCHING · 5 CELLS', lines: [{ bar: true },
          { text: 'Hostile: hunts you once it notices you.', color: 'var(--disp-hostile)' }, { text: 'Has lost track of you.', cls: 'MutedLabel' },
          'Venom Fang · melee · 3 Slashing + Poisoned ×1', 'Throw Net · range 4 · Slowed ×2', { text: 'Resists: Poison 30%', cls: 'MutedLabel' },
          'Drops: Potion of Curing 5% · gold 60% · gear 8%'], footer: 'CLICK: LOOK' } }
    ];
    setObs(m, [[-2, -2, 'rock'], [-3, -2, 'rock'], [-2, -3, 'rock'], [-4, -3, 'tree'], [3, -3, 'rock'], [4, -3, 'rock'], [4, -2, 'rock'],
      [2, -2, 'bush'], [-1, -3, 'bush'], [5, -1, 'tree'], [-5, 0, 'rock'], [-5, 1, 'rock'], [-6, 1, 'rock'], [5, 2, 'rock'], [6, 2, 'rock'],
      [5, 3, 'rock'], [-6, 3, 'tree'], [1, 3, 'bush'], [-1, 4, 'rock'], [0, 4, 'rock'], [3, -4, 'tree'], [-6, -2, 'bush'], [6, -3, 'rock'], [2, 2, 'rock']]);
    m.explored = trailExplored(m, [[0, 0], [-4, 4], [-9, 7], [-14, 9], [-18, 14]], 6.5);
    m.threat = 9;
    m.feature = { key: '>', text: 'Resume travel: 23 steps' };
    m.badges = { QUEST: '?' };
    m.regen = { segments: 2, lit: 1 };
    m.toasts = [{ text: 'Thin the Owlbears 3/3: return to Huntmaster Kessa.', kind: 'success' }, { text: 'You stop: an Ogre Brute comes into view.', kind: 'warning' }];
    m.log = [
      { t: 'You eat the Bread. (Nourished ×5)', old: true },
      { t: 'You pick up 2 Iron Ore. (Iron Ore 2/4)', tone: 'quest', old: true },
      { t: 'You slay the Owlbear. (+7 XP) Thin the Owlbears 3/3: return to Huntmaster Kessa.', tone: 'quest', old: true },
      { t: 'You stop: an Ogre Brute comes into view.', old: true },
      { t: 'The Ogre Brute notices you!', tone: 'warn' },
      { t: 'The Skull Spider loses track of you.' },
      { t: 'The Ogre Brute\'s Slam hits you for 9.', tone: 'hurt' }
    ];
    m.minimap = { markers: [{ at: [-8, 6], c: '#4A86E8' }, { at: [9, -5], c: 'var(--text-muted)', label: 'quest' }, { at: [-12, 10], c: '#F2C14E' }],
      circles: [{ at: [15, -12], r: 4 }], rubble: [], flag: [18, -15] };
  }
  // ---- A at the Glacius fight (the boss bar WARDED, the ward ripple; the Frozen Wastes) ----
  function compBoss(m) {
    m.biome = 'frozen_wastes';
    m.turn = 446; m.lairIntel = 3; m.hp = 71; m.pool = 6; m.xp = 52;   // illustrative moment of scenario A
    m.region = { name: 'The Frozen Wastes', exclusive: true, ring: 'R3' };
    m.conditions = [{ id: 'chilled', chip: 'CHILLED 3' }];
    m.tracker = [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 1/3' }, { kind: 'ready', text: '? Return to Huntmaster Kessa' }, { kind: 'quest', text: 'Iron Ore 2/4' }];
    var b = m.boss;
    m.entities = [
      { id: 'hero', kind: 'hero', art: m.ch.art, name: m.ch.name, at: [0, 0] },
      { id: 'glacius', kind: 'boss', art: b.art, name: b.name, at: [0, -2], level: 15, disp: 'hostile', state: 'HUNTING YOU', rank: 'Boss',
        hp: 484, maxHp: 484, chip: 'AREA 58', warded: true, guard: 5,
        tip: { title: b.name, level: 15, subtitle: 'BOSS · HUNTING YOU · 2 CELLS', hunt: true, lines: [{ bar: true },
          { text: 'Hostile: hunts you once it notices you.', color: 'var(--disp-hostile)' }, { text: 'Warded: immune while 2 Frost Obelisks stand.', cls: 'HuntLabel' },
          { text: 'Lair Intel 3/3 · Hardened Scales: Guard 5 (stage 3).', cls: 'HuntLabel' }, { text: 'Can hit you for 58 next turn (Frost Breath).', cls: 'DangerLabel' },
          'Frost Breath · cone 3 · hits you for 58 Cold + Chilled ×2 · winding up', 'Cold Presence: within 3 cells you gain Chilled ×1 each turn; 3 Cold if adjacent.',
          { text: 'Resists: Cold 100% · Fire −30%', cls: 'MutedLabel' }], footer: 'CLICK: ATTACK · WARDED (1 TURN) · V: DETAILS' } }
    ];
    setObs(m, [[-3, -3, 'tree'], [-4, -2, 'tree'], [3, -3, 'rock'], [4, -3, 'tree'], [-5, 1, 'rock'], [5, 1, 'tree'], [4, 3, 'rock'], [-3, 3, 'tree'],
      [-6, -1, 'tree'], [6, -2, 'rock'], [2, 4, 'tree'], [-1, 4, 'rock']]);
    m.explored = trailExplored(m, [[0, 0], [2, 5], [5, 10], [8, 16]], 6);
    // Frost Breath base 36.0 (§12.8) x 1.4 (L7 vs L15: Δ8, the §7.7 cap) x 1.15 (Chilled 3: −15 % Cold resistance) = 58,
    // as Inspect shows (screen 7)
    m.threat = 58;
    m.bossBar = true;
    m.feature = null;
    m.badges = { QUEST: '?' };
    m.telegraph = { from: [0, -2], dir: [0, 1], r: 3 };
    m.ward = 'glacius';
    m.toasts = [{ text: 'The Frost Obelisks shield Glacius (2 left).', kind: 'hunt' }];
    m.log = [
      { t: 'You enter The Frozen Wastes.', tone: 'hunt', old: true },
      { t: 'Glacius notices you!', tone: 'hunt', old: true },
      { t: 'You charge Glacius: WARDED.', old: true },
      { t: 'The Frost Obelisks shield Glacius (2 left).', tone: 'hunt' },
      { t: 'Glacius\'s Cold Presence chills you. (Chilled ×3)' },
      { t: 'Glacius draws a frozen breath: Frost Breath next turn.', tone: 'hurt' }
    ];
    m.minimap = { markers: [], circles: [{ at: [-10, -9], r: 4 }], rubble: [[9, 11]], flag: null, lair: [0, -2] };
  }
  // ---- A, low HP: after the Ogre Brute's crit Slam (heartbeat, ≤ 25 % pulse) ----
  function compLow(m) {
    compA(m);
    m.turn = 413; m.hp = 19; m.hpBefore = 37;   // illustrative: a crit Slam for 18
    m.entities.forEach(function (e) { if (e.id === 'ogre_brute') { e.hp = 170; } });
    m.toasts = [{ text: 'Low health: drink a potion, eat, or reach a fountain.', kind: 'tip' }];
    m.log = m.log.slice(2).concat([{ t: 'The Ogre Brute\'s Slam hits you for 18! (crit)', tone: 'hurt' }]);
    m.log.forEach(function (l, i) { l.old = i < m.log.length - 1; });
    m.hotbarHover = 9;
  }
  // ---- B: Pyraxis, Ranger L10, turn 690, the raid (§15.9) ----
  function compB(m) {
    m.biome = 'stonebarrow_highlands';
    m.regen = { segments: 2, lit: 0 };
    m.entities = [
      { id: 'hero', kind: 'hero', art: m.ch.art, name: m.ch.name, at: [0, 0] },
      { id: 'troglodyte_miner', kind: 'creature', art: 'troglodyte_miner', name: 'Troglodyte Miner', at: [-3, -1], level: 10, disp: 'passive', state: 'PASSIVE', rank: 'Standard', hp: 96, maxHp: 96, chip: 'PASSIVE' },
      { id: 'coin_goblin', kind: 'creature', art: 'coin_goblin', name: 'Coin Goblin', at: [3, 2], level: 9, disp: 'flee', state: 'TIMID', rank: 'Standard', hp: 40, maxHp: 40, chip: 'TIMID' },
      { id: 'chest', kind: 'prop', art: 'chest', name: 'Chest', at: [-2, 2] }
    ];
    setObs(m, [[-2, -2, 'rock'], [-1, -3, 'rock'], [-3, -3, 'rock'], [3, -2, 'rock'], [4, -2, 'rock'], [4, -1, 'tree'], [-5, 1, 'tree'], [5, 3, 'rock'],
      [-4, 3, 'bush'], [1, 3, 'rock'], [2, -4, 'tree'], [-6, -1, 'rock']]);
    m.explored = trailExplored(m, [[0, 0], [6, 4], [12, 9]], 6);
    m.feature = { text: 'Raid in 3 turns', danger: true };
    m.gateChip = 'RAID';
    m.toasts = [{ text: 'PYRAXIS IS COMING · it lands in 3 turns.', kind: 'danger' }];   // the §12.9 banner's two lines as a toast
    m.log = [
      { t: 'You open the chest: Greed 15. (+9 XP)', tone: 'hunt', old: true },
      { t: 'A great shadow passes overhead. Pyraxis is coming for its gold.', tone: 'hunt', old: true },   // §12.9 (it raids while ASLEEP: no wake line)
      { t: 'PYRAXIS IS COMING. It lands in 5 turns.', tone: 'hurt' },
      { t: 'A winged shadow crosses the sky.', tone: 'hunt' }
    ];
    m.minimap = { markers: [{ at: [-2, 2], c: '#FFE27A' }, { at: [7, 9], c: '#7BD66A' }], circles: [{ at: [16, -4], r: 10 }], flag: null };
  }
  function compRaid(m) {
    compB(m);
    var b = m.boss;
    m.entities.push({ id: 'pyraxis', kind: 'boss', art: b.art, name: b.name, at: [2, -2], level: 15, disp: 'hostile', state: 'RAIDING', rank: 'Boss',
      hp: 1286, maxHp: 1286, chip: 'AREA 31',
      tip: { title: b.name, level: 15, subtitle: 'BOSS · HUNTING YOU · 2 CELLS', hunt: true, lines: [{ bar: true },
        { text: 'Hostile: hunts you once it notices you.', color: 'var(--disp-hostile)' }, { text: 'Raiding: it leaves in 10 turns.', cls: 'HuntLabel' }], footer: 'CLICK: ATTACK (1 TURN) · V: DETAILS' } });
    m.bossBar = true; m.feature = null;
    m.toasts = [];   // §12.9 names no landing toast: DD's boss entrance (drop, flash, roar) is the cue
  }
  // ---- C: Morvath, Pyromancer L9, turn 1,090 (stage 6, past 90 %), the Necropolis, a wave (§15.9) ----
  function compC(m) {
    m.biome = 'necropolis';
    // §10.3: the exclusive regions have fixed names (data.js scenario C now agrees)
    m.region = { name: 'The Necropolis', exclusive: true, ring: 'R3' };
    m.regen = { segments: 4, lit: 2 };
    var sk = function (id, at, hp, extra) { var e = { id: id, kind: 'creature', art: 'skeleton_spearman', name: 'Skeleton Spearman', at: at, level: 13, disp: 'hostile', state: 'HUNTING YOU', rank: 'Standard', hp: hp, maxHp: 118, chip: 'MOVE' }; for (var k in extra || {}) e[k] = extra[k]; return e; };
    var zb = function (id, at, hp, extra) { var e = { id: id, kind: 'creature', art: 'zombie', name: 'Zombie', at: at, level: 13, disp: 'hostile', state: 'HUNTING YOU', rank: 'Standard', hp: hp, maxHp: 214, chip: 'MOVE' }; for (var k in extra || {}) e[k] = extra[k]; return e; };
    m.entities = [
      { id: 'hero', kind: 'hero', art: m.ch.art, name: m.ch.name, at: [0, 0] },
      sk('skeleton_a', [3, -2], 74, { aimed: true }), zb('zombie_a', [4, -2], 120), sk('skeleton_b', [2, -1], 18), zb('zombie_b', [4, -3], 214),
      { id: 'wraith', kind: 'creature', art: 'shadow_wraith', name: 'Shadow Wraith', at: [5, 0], level: 13, disp: 'hostile', state: 'HUNTING YOU', rank: 'Standard', hp: 104, maxHp: 104, chip: 'MOVE', floater: true },
      zb('zombie_c', [6, 1], 214), sk('skeleton_c', [1, -4], 118)
    ];
    setObs(m, [[-4, -2, 'bush'], [-3, -2, 'bush'], [-2, -2, 'bush'], [-5, 2, 'bush'], [-4, 2, 'bush'], [-3, 2, 'bush'], [-2, 2, 'bush'],
      [2, 2, 'tree'], [-1, -3, 'tree'], [5, 3, 'tree'], [-6, 0, 'tree'], [1, 1, 'tree'], [3, 3, 'bush'], [4, 3, 'bush'], [-1, 4, 'tree'], [6, -2, 'tree'], [-5, -3, 'tree']]);
    m.explored = trailExplored(m, [[0, 0], [-6, 3], [-12, 5], [-18, 9]], 7);
    m.vignette = true;
    m.feature = null;
    m.toasts = [];
    m.log = [
      { t: 'Only 120 turns remain before Morvath claims the world.', tone: 'hurt', old: true },
      { t: 'The dead rise around you: 8 undead.', tone: 'hunt', old: true },
      { t: 'You drink the Mana Tonic. (+14 Mana)', old: true },
      { t: 'Your Throw Flame hits a Zombie for 14.' },
      { t: 'The dead close in: 7 in view.', tone: 'warn' }
    ];
    m.minimap = { markers: [], circles: [], rubble: [[-14, 6]], flag: null, lair: [12, -14] };
  }
  // the Fireball aim in C (§8.5, DD UI_DESIGN 7.3-7.5; predictions illustrative)
  function aimC(m) {
    m.aim = { ability: 'fireball', at: [3, -2], area: 1, dmg: 21, crit: 42, element: 'fire', range: 6,
      hits: [{ id: 'skeleton_a', dmg: 21 }, { id: 'zombie_a', dmg: 21 }, { id: 'skeleton_b', dmg: 21, kill: true }, { id: 'zombie_b', dmg: 21 }],
      card: ['Skeleton Spearman', '74/118 HP', '−21 Fire', 'Resists: Poison 50% · Shadow 50%', 'crit 10%: −42'],
      panel: ['Fireball · 5 Mana (21 » 16)', 'Range 6 · 3×3 blast · needs sight', 'Hits 4: Skeleton Spearman 18 » DEAD · +3 more', 'ENTER/2 CAST · TAB NEXT · ESC CANCEL'] };
    m.poolCost = 5;
  }
  // ---- run start (§3 Opening moment): turn 0 at the Hunter's Camp, the Heartland ----
  function compStart(m, bossId, charId, expert) {
    var D = BE.data;
    if (bossId && D.bosses[bossId]) { m.boss = D.bosses[bossId]; m.hunt = m.boss.hunt; }
    if (charId && D.characters[charId]) m.ch = D.characters[charId];
    var ch = m.ch, b = m.boss;
    m.biome = 'heartland_meadow';
    m.turn = 0; m.stage = 1; m.lairIntel = 0; m.level = 1; m.xp = 0; m.xpNext = D.xpToNext[1];
    if (expert) { m.expert = true; m.maxTurns = 2400; }   // Expert: 2,400 turns, 4 boss structures (§3)
    m.maxHp = ch.l1.maxHp; m.hp = ch.l1.maxHp; m.maxPool = ch.l1.pool; m.pool = ch.l1.pool; m.resource = ch.resource; m.gold = 0;
    m.region = { name: 'The Heartland', exclusive: false, ring: 'R0' };
    m.gateChip = b.tracker.chips[0]; m.counter = b.tracker.glyph === 'coin' ? '0/8' : (expert ? '0/4' : '0/3');
    var hb = []; for (var k in ch.hotbar) { var id = ch.hotbar[k]; if (D.abilityIndex[id]) hb.push({ slot: +k, ability: id }); else { var n = 0; ch.kit.bag.forEach(function (x) { if (x.id === id) n = x.n; }); hb.push({ slot: +k, item: id, count: n }); } }
    m.hotbar = hb;
    m.conditions = [];
    var obj = b.objectiveLines[0].replace('n/3', expert ? '0/4' : '0/3');
    m.tracker = [{ kind: 'hunt', text: '◆ ' + obj }];
    campWorld(m);
    m.feature = null; m.toasts = []; m.badges = {};
    m.regen = { segments: Math.ceil(10 / (ch.l1.regen || 5)), lit: 0 };   // one segment per turn a point takes (DD S10)
    m.log = [{ t: b.arrival + ' ' + BE.fmt(m.maxTurns) + ' turns remain.', tone: 'hunt', arrival: true }];
    m.isStart = true;
  }
  // the Hunter's Camp world (§13.9): the hunt-start diorama's biome, NPCs, props and obstacles, the camp clearing kept
  // free of generated obstacles. compStart draws it at turn 0; opts.world 'camp' (or {id: 'camp', move: {id: [i, j]},
  // glyphs: {id: glyph}}) draws a later moment of a scenario at the camp (a dialog there: Campfire, Elder Maren) with
  // that scenario's sidebar
  function campWorld(m, o) {
    o = o || {};
    m.biome = 'heartland_meadow';
    m.entities = [
      { id: 'hero', kind: 'hero', art: m.ch.art, name: m.ch.name, at: [0, 0] },
      { id: 'campfire', kind: 'prop', art: 'prop:campfire', name: 'Hunter\'s Camp', at: [0, -1] },
      { id: 'elder_maren', kind: 'npc', art: 'npc:elder_maren', name: 'Elder Maren', at: [-2, 1], glyph: 'quest_offered' },
      { id: 'trader', kind: 'npc', art: 'npc:trader', name: 'Trader', at: [3, 0] },
      { id: 'fountain', kind: 'prop', art: 'prop:fountain_ready', name: 'Fountain', at: [-4, -1] }
    ];
    m.entities.forEach(function (e) {
      if (o.move && o.move[e.id]) e.at = o.move[e.id].slice();
      if (o.glyphs && o.glyphs[e.id] !== undefined) e.glyph = o.glyphs[e.id];
    });
    m.obstacles = {};
    setObs(m, [[-2, -2, 'camp_tent'], [2, -2, 'camp_crates'], [-5, -3, 'tree'], [5, -3, 'tree'], [-6, 2, 'tree'], [6, 1, 'tree'], [4, 3, 'bush'], [-3, 3, 'bush'],
      [1, 4, 'rock'], [-1, -4, 'bush'], [3, -4, 'tree'], [-4, 4, 'tree'], [6, -1, 'bush'], [-6, -1, 'rock']]);
    m.explored = function (i, j) { return inFov(i, j); };
    m.campClear = true;
    var mk = function (id) { var e = m.entities.filter(function (x) { return x.id === id; })[0]; return e ? e.at : [0, 0]; };
    m.minimap = { markers: [{ at: mk('fountain'), c: '#4A86E8' }, { at: mk('trader'), c: '#7BD66A' }, { at: mk('elder_maren'), c: '#F2C14E' }], circles: [], rubble: [], flag: null };
  }

  function model(opts) {
    var sid = opts.scenario || 'A', v = opts.variant || null;
    if (!BE.data.scenarios[sid]) sid = 'A';
    var m = baseModel(sid);
    m.variant = v;
    if (v === 'start') compStart(m, opts.boss, opts.character, opts.expert);
    else if (sid === 'A' && v === 'boss') compBoss(m);
    else if (sid === 'A' && v === 'lowhp') compLow(m);
    else if (sid === 'A') compA(m);
    else if (sid === 'B' && v === 'raid') compRaid(m);
    else if (sid === 'B') compB(m);
    else { compC(m); if (v === 'aim') aimC(m); }
    // opts.world: draw this moment of the scenario somewhere else, its sidebar kept. 'camp' (or {id: 'camp', move,
    // glyphs}): the Hunter's Camp of the hunt start (a dialog there: Campfire, Elder Maren's quests), in the Heartland
    var wo = typeof opts.world === 'string' ? { id: opts.world } : opts.world;
    if (wo && wo.id === 'camp' && v !== 'start') {
      campWorld(m, wo);
      m.region = { name: 'The Heartland', exclusive: false, ring: 'R0' };
      m.threat = 0; m.feature = null; m.edgeFlag = null; m.telegraph = null; m.ward = null; m.vignette = false;
    }
    // overrides
    // (a later moment of a scenario needs no DOM patching for these: level, maxHp, xp/xpNext, maxPool, gold, stage, the
    // tracker counter, Lair Intel, region, conditions and the threat stripe)
    ['toasts', 'log', 'feature', 'bossBar', 'tracker', 'hp', 'pool', 'turn', 'gateChip', 'level', 'maxHp', 'xp', 'xpNext', 'maxPool', 'gold',
      'stage', 'counter', 'lairIntel', 'region', 'conditions', 'threat'].forEach(function (k) { if (opts[k] !== undefined) m[k] = opts[k]; });
    // a moment at another turn is in that turn's stage (§3: 200-turn stages; turn 318 is stage 2), unless the caller says
    if (opts.turn !== undefined && opts.stage === undefined && BE.data.stageOf) m.stage = BE.data.stageOf(m.turn, m.expert);
    if (opts.hotbarHover != null) m.hotbarHover = opts.hotbarHover;
    var cs = m.boss.color;
    m.tint = (function () { var bt = BIOMES[m.biome].tint, k = 0.05 * (m.stage - 1), bc = rgb(cs).map(function (x) { return x / 255; }); return [0, 1, 2].map(function (c) { return bt[c] * (1 + (bc[c] - 1) * k); }); })();
    m.entities.forEach(function (e) { e.dist = cheb(e.at[0], e.at[1]); });
    return m;
  }

  /* =================================================================== layout (§15.2-15.4, DD UI_DESIGN 3.8) */
  // §15.4 (DD WindowDocks): docking leaves the free rect (the map area minus the docked windows and their 8-px gutters)
  // at least 80 px wide. A window that cannot dock floats instead, at its dock position (the 490-px TRADE window at
  // 800 x 450 would leave 54 px): undocked, it no longer narrows the free rect or moves the camera. Two docks that do not
  // fit together: the LEFT one gives way (DD closes it; the mockups float it). layout.floating names the floating docks.
  var MIN_FREE = 80;
  function layout(W, H, docks) {
    docks = docks || {};
    var mapW = W - SIDE, left = docks.left || 0, right = docks.right || 0, floating = {};
    function freeW(l, r) { return (r ? mapW - r - 16 : mapW) - (l ? l + 16 : 0); }
    if (right && freeW(0, right) < MIN_FREE) { floating.right = right; right = 0; }
    if (left && freeW(left, 0) < MIN_FREE) { floating.left = left; left = 0; }
    if (left && right && freeW(left, right) < MIN_FREE) { floating.left = left; left = 0; }
    var fx0 = left ? left + 16 : 0, fx1 = right ? mapW - right - 16 : mapW;
    var ax = Math.floor(fx0 + (fx1 - fx0) / 2), ay = Math.floor(H / 2);
    return { W: W, H: H, mapW: mapW, fx0: fx0, fx1: fx1, free: { x: fx0, y: 0, w: fx1 - fx0, h: H }, ax: ax, ay: ay, hx: ax - 32, hy: ay - 32,
      floating: floating, cls: H < 500 ? 'compact' : H < 720 ? 'regular' : 'tall', ivCap: H < 500 ? 2 : H < 720 ? 4 : 6 };
  }

  /* =================================================================== render */
  HUD.render = function (stage, opts) {
    opts = opts || {};
    var sz = opts.size && BE.SIZES[opts.size] ? BE.SIZES[opts.size] : [BE.stage.W, BE.stage.H];
    var m = model(opts), L = layout(sz[0], sz[1], opts.docks);
    var root = BE.at(h('div.hud-root.' + m.hunt + (m.aim ? '.hud-aiming' : '')), 0, 0, L.W, L.H);
    stage.appendChild(root);
    var hud = { root: root, model: m, layout: L, opts: opts, entities: {}, rows: {}, maphud: {}, layers: {}, obstacles: {} };
    hud.cell = function (i, j) { return { x: L.hx + CELL * i, y: L.hy + CELL * j, w: CELL, h: CELL }; };
    function layer(name, z, x, y, w, hh, cls) { var el = BE.at(h('div.hud-layer.hud-' + name + (cls ? '.' + cls : '')), x, y, w, hh); el.style.zIndex = z; root.appendChild(el); hud.layers[name] = el; return el; }
    layer('world', 0, 0, 0, L.W, L.H);      // DD: the camera renders the whole canvas; the sidebar covers its right 240 px
    layer('overlays', 1, 0, 0, L.mapW, L.H);
    layer('fx', 2, 0, 0, L.mapW, L.H);
    layer('maphud', 10, 0, 0, L.mapW, L.H);
    layer('sidebar', 11, L.mapW, 0, SIDE, L.H);
    layer('windows', 20, 0, 0, L.W, L.H);
    layer('tips', 30, 0, 0, L.W, L.H);
    layer('modal', 50, 0, 0, L.W, L.H);
    layer('toasts', 60, 0, 0, L.mapW, L.H);
    layer('cursor', 70, 0, 0, L.W, L.H);
    buildWorld(hud);
    buildOverlays(hud);
    buildFx(hud);
    buildSidebar(hud);
    buildMapHud(hud);
    buildApi(hud);
    if (opts.hover && !opts.quiet) hud.showHover(opts.hover.id, opts.hover);
    if (!opts.passive) wireLive(hud);
    return hud;
  };

  /* =================================================================== the world (layer 0) */
  // a cell's terrain: 'ground' | obstacle look | null (unexplored)
  function obstacleAt(m, i, j) {
    var k = m.obstacles[i + ',' + j];
    if (k !== undefined) return k;
    if (Math.abs(i) <= 7 && Math.abs(j) <= 6) return null;   // the hand-placed composition
    var B = BIOMES[m.biome];
    var clump = smooth(i, j, m.seedN, 3.2), r = hashf(i, j, m.seedN + 3);
    if (clump < 1 - B.share * 2.4 || r > 0.62) return null;
    var t = hashf(i, j, m.seedN + 5) * 100, look = t < B.mix[0] ? 'tree' : t < B.mix[0] + B.mix[1] ? 'rock' : 'bush';
    if (B.noRock && look === 'rock') look = 'bush';
    if (B.noBush && look === 'bush') look = 'rock';
    if ((m.isStart || m.campClear) && cheb(i, j) <= 3) return null;
    return look;
  }
  function isOccupied(m, i, j) { for (var k = 0; k < m.entities.length; k++) { var a = m.entities[k].at; if (a[0] === i && a[1] === j) return m.entities[k]; } return null; }
  function walkable(m, i, j) { return m.explored(i, j) && !obstacleAt(m, i, j); }

  function buildWorld(hud) {
    var m = hud.model, L = hud.layout, world = hud.layers.world;
    world.classList.add('hud-worldclip');
    var cam = BE.at(h('div.hud-cam'), 0, 0, L.W, L.H);
    world.appendChild(cam);
    hud.layers.cam = cam;
    // the cell range: the map area (and its 2x view for the intro zoom)
    var z = hud.opts.arrival || m.isStart ? 2 : 1;
    var xmin = L.ax - L.ax * z, xmax = L.ax + (L.W - L.ax) * z, ymin = L.ay - L.ay * z, ymax = L.ay + (L.H - L.ay) * z;
    var i0 = Math.floor((xmin - L.hx) / CELL), i1 = Math.floor((xmax - L.hx) / CELL), j0 = Math.floor((ymin - L.hy) / CELL), j1 = Math.floor((ymax - L.hy) / CELL);
    hud.range = { i0: i0, i1: i1, j0: j0, j1: j1 };
    var tw = (i1 - i0 + 1) * CELL, th = (j1 - j0 + 1) * CELL;
    var terr = cv(tw * 2, th * 2);
    terr.className = 'hud-terrain';
    BE.at(terr, L.hx + CELL * i0, L.hy + CELL * j0, tw, th);
    cam.appendChild(terr);
    hud.terrain = terr;
    drawTerrain(hud, terr);
    // obstacles (S5 springs, x0.5) and the entities, as DOM drawings on their cells
    var obsLayer = h('div.hud-obstacles'), entLayer = h('div.hud-entities');
    cam.appendChild(obsLayer); cam.appendChild(entLayer);
    var B = m.biome;
    for (var j = j0; j <= j1; j++) for (var i = i0; i <= i1; i++) {
      if (!m.explored(i, j)) continue;
      var look = obstacleAt(m, i, j);
      if (!look) continue;
      var id = /^camp_/.test(look) ? 'terrain:' + look : 'terrain:' + B + '_' + look;
      var r = hud.cell(i, j);
      var el = BE.at(h('div.hud-obst' + (inFov(i, j) ? '' : '.dim')), r.x, r.y, CELL, CELL);
      var art = BE.art(id, { size: 64, short: look.replace('camp_', '').toUpperCase() });
      el.appendChild(art);
      obsLayer.appendChild(el);
      hud.obstacles[i + ',' + j] = { el: el, sprite: art, look: look, rig: null };
    }
    m.entities.forEach(function (e) {
      if ((e.kind === 'creature' || e.kind === 'boss') && !inFov(e.at[0], e.at[1])) return;   // creatures show only while in view (§14.1)
      if (!m.explored(e.at[0], e.at[1])) return;
      buildEntity(hud, e, entLayer);
    });
    // the corruption x biome tint (CanvasModulate: the world only, never the UI, §15.1)
    var t = m.tint;
    var tint = BE.at(h('div.hud-tint', { style: { background: 'rgb(' + Math.round(t[0] * 255) + ',' + Math.round(t[1] * 255) + ',' + Math.round(t[2] * 255) + ')' } }), 0, 0, L.W, L.H);
    world.appendChild(tint);
    hud.tintEl = tint;
  }

  function drawTerrain(hud, c) {
    var m = hud.model, R = hud.range, B = BIOMES[m.biome];
    var g = c.getContext('2d'); g.imageSmoothingEnabled = false;
    var ground = { a: null, b: null }, left = 2;
    function paint() {
      var mapc = rgb(B.map.ground);
      for (var j = R.j0; j <= R.j1; j++) for (var i = R.i0; i <= R.i1; i++) {
        var x = (i - R.i0) * 128, y = (j - R.j0) * 128;
        if (!m.explored(i, j)) { g.fillStyle = '#0C0B10'; g.fillRect(x, y, 128, 128); continue; }
        var useA = hashf(i, j, 11) < 0.5, img = useA ? ground.a : ground.b, flip = hashf(i, j, 17) < 0.5;
        if (img) {
          if (flip) { g.save(); g.translate(x + 128, y); g.scale(-1, 1); g.drawImage(img, 0, 0, 128, 128); g.restore(); }
          else g.drawImage(img, x, y, 128, 128);
        } else {   // missing ground art: the biome's map colour with seeded specks (labelled once in the corner)
          g.fillStyle = B.map.ground; g.fillRect(x, y, 128, 128);
          var rr = BE.rng(BE.hash(i + ':' + j));
          for (var k = 0; k < 60; k++) { g.fillStyle = css(mixc(mapc, rr() < 0.5 ? [0, 0, 0] : [255, 255, 255], 0.12)); g.fillRect(Math.floor(rr() * 64) * 2, Math.floor(rr() * 64) * 2, 2, 2); }
        }
      }
      // fog: explored but out of view dims (DD fog_seen), drawn over the ground; frontier cells dither into the void
      for (var jj = R.j0; jj <= R.j1; jj++) for (var ii = R.i0; ii <= R.i1; ii++) {
        if (!m.explored(ii, jj) || inFov(ii, jj)) continue;
        g.fillStyle = 'rgba(12,11,16,0.46)'; g.fillRect((ii - R.i0) * 128, (jj - R.j0) * 128, 128, 128);
      }
      // the edge of the known map: a 2-texel Bayer fringe into the void
      for (var j2 = R.j0; j2 <= R.j1; j2++) for (var i2 = R.i0; i2 <= R.i1; i2++) {
        if (!m.explored(i2, j2)) continue;
        var nb = [[1, 0], [-1, 0], [0, 1], [0, -1]];
        for (var q = 0; q < 4; q++) {
          if (m.explored(i2 + nb[q][0], j2 + nb[q][1])) continue;
          var bx = (i2 - R.i0) * 128, by = (j2 - R.j0) * 128;
          g.fillStyle = '#0C0B10';
          for (var d = 0; d < 24; d += 2) for (var s = 0; s < 128; s += 2) {
            var px = nb[q][0] === 1 ? bx + 126 - d : nb[q][0] === -1 ? bx + d : bx + s, py = nb[q][1] === 1 ? by + 126 - d : nb[q][1] === -1 ? by + d : by + s;
            if (nb[q][0] !== 0) py = by + s;
            if ((1 - d / 24) * 0.85 > bayer(px >> 1, py >> 1)) g.fillRect(px, py, 2, 2);
          }
        }
      }
      if (hud.onTerrain) hud.onTerrain(g);
      c.setAttribute('data-ready', '1');
    }
    function done() { if (--left === 0) paint(); }
    BE.loadArt('terrain:' + m.biome + '_ground_a', function (img) { ground.a = img; done(); });
    BE.loadArt('terrain:' + m.biome + '_ground_b', function (img) { ground.b = img; done(); });
  }

  // §17.3 shadow + plate under the sprite, drawn in world px (128-px cell space) on a 128 x 144 canvas (64 x 72 canvas px)
  var PLATE_COL = { hostile: '#E25544', passive: '#E8DC3C', flee: '#7BD66A', hero: '#F4ECD8' };
  function plateCanvas(e, huntCol) {
    var c = cv(128, 144), g = c.getContext('2d');
    var rank = e.rank || 'Standard', kind = e.kind;
    // shadow: dithered #000 ellipse at 50 % ordered density (floaters: S at 30 %, lower)
    var sh = kind === 'boss' || rank === 'Strong' ? [112, 22] : rank === 'Minion' || e.small ? [56, 14] : [84, 18];
    var scy = 118, dens = 0.5;
    if (e.floater) { sh = [56, 14]; scy = 122; dens = 0.3; }
    if (kind === 'prop' || kind === 'npc') sh = e.bigShadow ? [84, 18] : [84, 18];
    g.fillStyle = '#000';
    for (var y = 0; y < 144; y++) for (var x = 0; x < 128; x++) {
      var dx = (x + 0.5 - 64) / (sh[0] / 2), dy = (y + 0.5 - scy) / (sh[1] / 2);
      if (dx * dx + dy * dy <= 1 && bayer(x, y) < dens) g.fillRect(x, y, 1, 1);
    }
    // plate: an ellipse rim 4 px thick at (64, 114) (none on POIs, props, piles, NPCs)
    if (kind === 'hero' || kind === 'creature' || kind === 'boss' || kind === 'structure') {
      var size = kind === 'boss' ? [124, 36] : rank === 'Minion' ? [80, 24] : [104, 30];
      var col = kind === 'boss' || kind === 'structure' ? huntCol : kind === 'hero' ? PLATE_COL.hero : (e.provoked ? PLATE_COL.hostile : PLATE_COL[e.disp] || PLATE_COL.hostile);
      var style = kind === 'structure' ? 'dashed' : rank === 'Minion' ? 'dotted' : rank === 'Strong' ? 'double' : 'single';
      var a = size[0] / 2, b = size[1] / 2, cx = 64, cy = 114, per = Math.PI * (3 * (a + b) - Math.sqrt((3 * a + b) * (a + 3 * b)));
      g.fillStyle = col;
      for (var yy = 0; yy < 144; yy++) for (var xx = 0; xx < 128; xx++) {
        var px = xx + 0.5 - cx, py = yy + 0.5 - cy;
        var on = ringHit(px, py, a, b, 0) || (style === 'double' && ringHit(px, py, a, b, 6));
        if (!on) continue;
        if (style === 'dotted' || style === 'dashed') {
          var seg = style === 'dotted' ? 6 : 12, ang = Math.atan2(py / b, px / a); if (ang < 0) ang += 2 * Math.PI;
          if (Math.floor(ang / (2 * Math.PI) * per / seg) % 2) continue;
        }
        g.fillRect(xx, yy, 1, 1);
      }
    }
    return c;
  }
  function ringHit(px, py, a, b, inset) {   // inside the ellipse (a - inset, b - inset), outside (a - inset - 4, b - inset - 4)
    var ao = a - inset, bo = b - inset, ai = ao - 4, bi = bo - 4;
    var o = (px * px) / (ao * ao) + (py * py) / (bo * bo), n = ai > 0 && bi > 0 ? (px * px) / (ai * ai) + (py * py) / (bi * bi) : 2;
    return o <= 1 && n > 1;
  }

  function buildEntity(hud, e, parent) {
    var m = hud.model, r = hud.cell(e.at[0], e.at[1]);
    var huntCol = m.boss.color;
    var wrap = BE.at(h('div.hud-ent.hud-ent-' + e.kind, { data: { ent: e.id } }), r.x, r.y, CELL, CELL);
    wrap.style.zIndex = { prop: 2, npc: 3, structure: 3, creature: 4, boss: 4, hero: 5 }[e.kind] || 4;
    var pc = plateCanvas(e, huntCol);
    var plate = BE.at(h('div.hud-plate'), 0, 0, 64, 72);
    pc.style.width = '64px'; pc.style.height = '72px';
    plate.appendChild(pc);
    wrap.appendChild(plate);
    var extra = {};
    if (e.kind === 'boss') {   // DD BossKi: flame tongues and sparks in the boss colour (idle) + the rim glow on the sprite
      var ki = cv(192, 192); ki.className = 'hud-ki'; BE.at(ki, -16, -24, 96, 96); wrap.appendChild(ki); extra.ki = ki;
    }
    var sprite = BE.art(e.art, { size: 64, flip: e.flip, label: e.name });
    sprite.classList.add('hud-sprite');
    if (e.kind === 'boss') sprite.classList.add('hud-rim');
    wrap.appendChild(sprite);
    if (e.warded) {   // §12.2 BossWardPassive: an ice-shell attachment shows
      var shell = cv(128, 128); shell.className = 'hud-shell'; BE.at(shell, 0, 0, 64, 64); drawShell(shell, huntCol); wrap.appendChild(shell); extra.shell = shell;
    }
    if (e.glyph) {   // a quest giver's !, … or ? above the head (§17.3: the §14 icon at 48 cell px, bobbing 4 px)
      var gl = BE.art('map:' + e.glyph, { size: 24, short: '!' }); gl.classList.add('hud-qglyph'); BE.at(gl, 20, -20);
      wrap.appendChild(gl); extra.glyph = gl;
    }
    parent.appendChild(wrap);
    var kind = e.kind === 'boss' ? 'boss' : e.kind === 'hero' ? 'hero' : 'creature';
    var rig = BE.hover.entity(sprite, { kind: kind, bind: false });
    BE.body(plate, { pivot: '50% 79.2%' }).attach('entTilt', 'r', rig.tilt);   // the plate and shadow tilt with the hidden driver
    if (extra.shell) BE.body(extra.shell, { pivot: '50% 87.5%' }).attach('entR', 'r', rig.rotation);
    var ent = { def: e, el: wrap, sprite: sprite, plate: plate, rig: rig, rect: r, extra: extra };
    hud.entities[e.id] = ent;
    // idle bob (§16.5 tier 2 / §17.8): creatures 2 world px (1 canvas px) every 2.4 s, bosses 4 (2) every 3.2 s; floaters 6 px
    if (e.kind === 'creature' || e.kind === 'boss' || e.kind === 'npc') {
      var amp = e.kind === 'boss' ? 2 : e.floater ? 3 : 1, per = e.kind === 'boss' ? 3.2 : e.floater ? 2.0 : 2.4, ph = hashf(e.at[0], e.at[1], 99) * per;
      BE.idle(function (t) { if (BE.off()) return; var v = -Math.round(amp * (0.5 - 0.5 * Math.cos(2 * Math.PI * (t + ph) / per))); BE.body(sprite).set('y', v); if (extra.shell) BE.body(extra.shell).set('y', v); }, wrap);
    }
    if (extra.glyph) BE.idle(function (t) { BE.body(extra.glyph).set('y', -Math.round(2 * (0.5 - 0.5 * Math.cos(2 * Math.PI * t / 1.6)))); }, wrap);
    if (extra.ki) kiLoop(extra.ki, huntCol, wrap);
    // world HP bar (§16.4: 60 x 6 canvas px at (2, 54)): bosses and structures always, others when damaged
    if ((e.kind === 'boss' || e.kind === 'structure' || (e.hp != null && e.hp < e.maxHp))) ent.hpBar = worldHpBar(hud, e);
    return ent;
  }
  // the ward's ice shell: a 2-texel dome rim in the boss colour with a frosted highlight arc and a glint (no fill, so
  // the boss stays readable through it)
  function drawShell(c, col) {
    var g = c.getContext('2d'), cc = rgb(col);
    for (var y = 0; y < 128; y++) for (var x = 0; x < 128; x++) {
      var dx = (x + 0.5 - 64) / 62, dy = (y + 0.5 - 70) / 60, d = Math.sqrt(dx * dx + dy * dy);
      if (y > 122 || d > 1) continue;
      if (d > 0.965) { g.fillStyle = css(mixc(cc, [255, 255, 255], 0.3), 0.85); g.fillRect(x, y, 1, 1); continue; }
      var ang = Math.atan2(dy, dx);
      if (d > 0.90 && ang < -1.75 && ang > -2.9) { g.fillStyle = 'rgba(255,255,255,0.55)'; g.fillRect(x, y, 1, 1); }   // the highlight arc
    }
    g.fillStyle = 'rgba(255,255,255,0.9)';
    [[34, 26], [36, 24], [38, 22], [32, 28]].forEach(function (p) { g.fillRect(p[0], p[1], 2, 2); });
    g.fillStyle = css(mixc(cc, [255, 255, 255], 0.6), 0.9);
    [[96, 40], [20, 74], [104, 84]].forEach(function (p) { g.fillRect(p[0], p[1], 2, 2); g.fillRect(p[0] - 2, p[1] + 2, 6, 2); g.fillRect(p[0], p[1] + 4, 2, 2); });
  }
  // DD BossKi: flame tongues licking up around the silhouette and sparks rising, in the boss colour (behind the sprite)
  function kiLoop(c, col, owner) {
    var g = c.getContext('2d'), cc = rgb(col), tongues = [], rr = BE.rng(7), W = c.width, H = c.height;
    for (var k = 0; k < 22; k++) tongues.push({ a: Math.PI * (0.92 + 1.16 * k / 21) + (rr() - 0.5) * 0.12, s: 0.6 + rr() * 0.8, p: rr() * 6.28 });
    var sparks = []; for (var s = 0; s < 10; s++) sparks.push({ x: 40 + rr() * 112, life: 0.9 + rr() * 0.9, ph: rr() });
    BE.idle(function (t) {
      g.clearRect(0, 0, W, H);
      if (BE.off()) return;
      tongues.forEach(function (tg) {
        var x = W / 2 + Math.cos(tg.a) * 66, y = 118 + Math.sin(tg.a) * 70;
        var len = Math.round(8 + 12 * (0.5 + 0.5 * Math.sin(t * 7 * tg.s + tg.p)));
        for (var q = 0; q < len; q += 2) {
          var w = q < len * 0.4 ? 4 : 2;
          g.fillStyle = css(mixc(cc, [255, 255, 255], q < 4 ? 0.45 : 0), 0.85 * (1 - q / len));
          g.fillRect(Math.round((x - w / 2) / 2) * 2, Math.round((y - q) / 2) * 2, w, 2);
        }
      });
      sparks.forEach(function (sp) { var k = ((t / sp.life) + sp.ph) % 1; g.fillStyle = css(mixc(cc, [255, 255, 255], 0.5), 1 - k); g.fillRect(Math.round((sp.x + 6 * Math.sin(t * 3 + sp.ph * 6)) / 2) * 2, Math.round((150 - k * 140) / 2) * 2, 2, 2); });
    }, owner);
  }
  function worldHpBar(hud, e) {
    var r = hud.cell(e.at[0], e.at[1]);
    var bar = BE.at(h('div.hud-whp' + (e.kind === 'boss' ? '.boss' : '')), r.x + 2, r.y + 54, 60, 6);
    var fill = h('div.fill', { style: { width: Math.max(0, Math.round(58 * e.hp / e.maxHp)) + 'px' } });
    bar.appendChild(fill);
    hud.layers.overlays.appendChild(bar);
    return bar;
  }

  /* =================================================================== world overlays (layer 1) and screen FX (layer 1-2) */
  function buildOverlays(hud) {
    var m = hud.model, L = hud.layout, ov = hud.layers.overlays;
    ov.classList.add('hud-wov');
    if (m.telegraph) buildTelegraph(hud);
    if (m.ward) buildWard(hud);
    if (m.boss && m.ward) buildShards(hud);
    if (m.aim) buildAim(hud);
    hud.bracket = null; hud.pathCv = null;
  }
  // Frost Breath windup: the locked cone cells pulse in `hunt` (alpha 0.25 <-> 0.55, 0.5 s, §16.4)
  function buildTelegraph(hud) {
    var m = hud.model, L = hud.layout, T = m.telegraph;
    var c = cv(L.mapW, L.H), g = c.getContext('2d'); c.className = 'hud-telegraph'; BE.at(c, 0, 0, L.mapW, L.H);
    var col = rgb(m.boss.color), cells = {};
    for (var d = 1; d <= T.r; d++) for (var w = -d; w <= d; w++) {
      var i = T.from[0] + (T.dir[0] ? T.dir[0] * d : w), j = T.from[1] + (T.dir[1] ? T.dir[1] * d : w);
      if (obstacleAt(m, i, j)) continue;
      cells[i + ',' + j] = true;
    }
    Object.keys(cells).forEach(function (k) {
      var p = k.split(',').map(Number), r = hud.cell(p[0], p[1]);
      g.fillStyle = css(col, 0.55); g.fillRect(r.x, r.y, 64, 64);
      // a 1-px edge on the cone's outline only, and a 2-texel hatch so the cells read as "locked"
      g.fillStyle = css(mixc(col, [255, 255, 255], 0.5), 1);
      if (!cells[p[0] + ',' + (p[1] - 1)]) g.fillRect(r.x, r.y, 64, 1);
      if (!cells[p[0] + ',' + (p[1] + 1)]) g.fillRect(r.x, r.y + 63, 64, 1);
      if (!cells[(p[0] - 1) + ',' + p[1]]) g.fillRect(r.x, r.y, 1, 64);
      if (!cells[(p[0] + 1) + ',' + p[1]]) g.fillRect(r.x + 63, r.y, 1, 64);
      g.fillStyle = css(mixc(col, [255, 255, 255], 0.35), 0.5);
      for (var yy = 0; yy < 64; yy += 1) for (var xx = 0; xx < 64; xx += 1) if (((xx + r.x) + (yy + r.y)) % 8 === 0) g.fillRect(r.x + xx, r.y + yy, 1, 1);
    });
    hud.layers.overlays.appendChild(c);
    hud.telegraphEl = c;
    BE.idle(function (t) { var k = 0.5 - 0.5 * Math.cos(2 * Math.PI * (t + 0.125) / 0.5); c.style.opacity = (0.25 + 0.30 * (BE.off() ? 0.5 : k)) / 0.55; }, c);
  }
  // WARDED: a `hunt` ring ripples from the boss (12 -> 40 canvas px over 0.25 s) + the WARDED word (§16.4); replayed
  // every 1.8 s as the hero keeps striking (the static frame shows the ring mid-ripple and the word rising)
  function buildWard(hud) {
    var m = hud.model, e = hud.entities.glacius || hud.entities[Object.keys(hud.entities).filter(function (k) { return hud.entities[k].def.warded; })[0]];
    if (!e) return;
    var r = e.rect, cx = r.x + 32, cy = r.y + 36;
    var ring = cv(96 * 2, 96 * 2); ring.className = 'hud-ripple'; BE.at(ring, cx - 48, cy - 48, 96, 96);
    var word = BE.at(h('div.hud-word.t-micro-bold-2x', { text: 'WARDED' }), 0, 0);
    hud.layers.overlays.appendChild(ring); hud.layers.overlays.appendChild(word);
    var g = ring.getContext('2d'), col = m.boss.color, ww = 0;
    function draw(rad, alpha) {
      g.clearRect(0, 0, 192, 192);
      if (alpha <= 0) return;
      g.fillStyle = col; g.globalAlpha = alpha;
      for (var y = 0; y < 96; y++) for (var x = 0; x < 96; x++) { var d = Math.sqrt((x + 0.5 - 48) * (x + 0.5 - 48) + (y + 0.5 - 48) * (y + 0.5 - 48)); var dd = Math.abs(d - rad); if (dd <= 1.5) { g.fillStyle = dd <= 0.6 ? '#FFFFFF' : col; g.fillRect(x * 2, y * 2, 2, 2); } }
      g.globalAlpha = 1;
    }
    hud.wardWord = word; hud.wardRing = ring;
    BE.idle(function (t) {
      if (!ww) ww = word.offsetWidth || 90;
      var p = ((t + 0.2) % 1.8);
      if (BE.off()) p = 0.2;
      var k = Math.min(1, p / 0.25);
      draw(12 + 28 * k, p < 0.25 ? 1 - 0.6 * k : 0);
      // the word: rise 32 canvas px over 0.60 s CUBIC out, hold 0.10, fade 0.25
      var rise = 32 * BE.ease.outCubic(Math.min(1, p / 0.6)), a = p < 0.7 ? 1 : p < 0.95 ? 1 - (p - 0.7) / 0.25 : 0;
      BE.at(word, Math.round(cx - ww / 2), Math.round(r.y - 6 - rise));
      word.style.opacity = a;
    }, ring);
  }
  // Cold Presence: 12 frost shards drifting on a radius-3 ring (§16.4)
  function buildShards(hud) {
    var e = hud.entities.glacius; if (!e) return;
    var r = e.rect, cx = r.x + 32, cy = r.y + 40, R = 3 * CELL, list = [];
    for (var k = 0; k < 12; k++) { var s = BE.at(h('div.hud-shard'), 0, 0, 2, 4); hud.layers.overlays.appendChild(s); list.push(s); }
    BE.idle(function (t) {
      list.forEach(function (s, k) {
        var a = (k / 12) * Math.PI * 2 + t * 0.35 + 0.3 * Math.sin(t * 0.9 + k), rr = R + 6 * Math.sin(t * 1.3 + k * 1.7);
        BE.at(s, Math.round(cx + Math.cos(a) * rr), Math.round(cy + Math.sin(a) * rr * 0.62));
        s.style.opacity = 0.55 + 0.45 * Math.sin(t * 2 + k);
      });
    }, hud.layers.overlays);
  }
  // C aiming (§8.5, §4.8; DD 7.3-7.5): range tint clipped to the sight disc, out-of-sight shade, range edge, line of fire,
  // the 3x3 blast in the element colour, brackets, the pulsing aim cursor, predicted labels with KILL chips
  function los(m, i0, j0, i1, j1) {   // symmetric-ish Bresenham: blocked by TREE / ROCK (endpoints never tested)
    function walk(ax, ay, bx, by) {
      var dx = Math.abs(bx - ax), dy = Math.abs(by - ay), sx = ax < bx ? 1 : -1, sy = ay < by ? 1 : -1, err = dx - dy, x = ax, y = ay;
      while (!(x === bx && y === by)) {
        var e2 = 2 * err; if (e2 > -dy) { err -= dy; x += sx; } if (e2 < dx) { err += dx; y += sy; }
        if (x === bx && y === by) break;
        var o = obstacleAt(m, x, y); if (o === 'tree' || o === 'rock') return false;
      }
      return true;
    }
    return walk(i0, j0, i1, j1) || walk(i1, j1, i0, j0);
  }
  function buildAim(hud) {
    var m = hud.model, L = hud.layout, A = m.aim, ov = hud.layers.overlays;
    var c = cv(L.mapW, L.H), g = c.getContext('2d'); c.className = 'hud-range'; BE.at(c, 0, 0, L.mapW, L.H);
    var inRange = {}, region = {};
    for (var j = -A.range; j <= A.range; j++) for (var i = -A.range; i <= A.range; i++) {
      if (!m.explored(i, j) || !inFov(i, j)) continue;
      region[i + ',' + j] = true;   // the range region (sight blockers inside it take the tint but draw no edge)
      var r = hud.cell(i, j);
      if (obstacleAt(m, i, j) === 'tree' || obstacleAt(m, i, j) === 'rock') { g.fillStyle = 'rgba(77,153,255,0.18)'; g.fillRect(r.x, r.y, 64, 64); continue; }
      var ok = los(m, 0, 0, i, j);
      inRange[i + ',' + j] = ok;
      g.fillStyle = ok ? 'rgba(77,153,255,0.18)' : 'rgba(12,11,16,0.55)';   // range tint / the out-of-sight shade
      g.fillRect(r.x, r.y, 64, 64);
    }
    // the region's outer boundary: a 1-px range_edge line
    g.fillStyle = 'rgba(143,200,255,0.8)';
    Object.keys(region).forEach(function (k) {
      var p = k.split(',').map(Number), r = hud.cell(p[0], p[1]);
      if (!region[(p[0]) + ',' + (p[1] - 1)]) g.fillRect(r.x, r.y, 64, 1);
      if (!region[(p[0]) + ',' + (p[1] + 1)]) g.fillRect(r.x, r.y + 63, 64, 1);
      if (!region[(p[0] - 1) + ',' + (p[1])]) g.fillRect(r.x, r.y, 1, 64);
      if (!region[(p[0] + 1) + ',' + (p[1])]) g.fillRect(r.x + 63, r.y, 1, 64);
    });
    // line of fire (excluding both ends): dotted ray
    var a0 = hud.cell(0, 0), a1 = hud.cell(A.at[0], A.at[1]);
    var x0 = a0.x + 32, y0 = a0.y + 32, x1 = a1.x + 32, y1 = a1.y + 32, n = Math.floor(Math.hypot(x1 - x0, y1 - y0) / 6);
    g.fillStyle = 'rgba(255,226,122,0.85)';
    for (var s = 3; s < n - 3; s++) { var px = Math.round(x0 + (x1 - x0) * s / n), py = Math.round(y0 + (y1 - y0) * s / n); g.fillRect(px - 1, py - 1, 2, 2); }
    // the blast: element colour at 32 % with a 1-px edge at 85 %
    var fire = rgb('#FF8A3D');
    for (var bj = -A.area; bj <= A.area; bj++) for (var bi = -A.area; bi <= A.area; bi++) {
      var br = hud.cell(A.at[0] + bi, A.at[1] + bj);
      g.fillStyle = css(fire, 0.32); g.fillRect(br.x, br.y, 64, 64);
    }
    var tl = hud.cell(A.at[0] - A.area, A.at[1] - A.area), sz = (2 * A.area + 1) * 64;
    g.fillStyle = css(fire, 0.85); g.fillRect(tl.x, tl.y, sz, 1); g.fillRect(tl.x, tl.y + sz - 1, sz, 1); g.fillRect(tl.x, tl.y, 1, sz); g.fillRect(tl.x + sz - 1, tl.y, 1, sz);
    ov.insertBefore(c, ov.firstChild);
    hud.rangeEl = c;
    // brackets: danger on hostiles in the blast, text_muted on other valid targets
    var hitIds = {}; A.hits.forEach(function (x) { hitIds[x.id] = x; });
    m.entities.forEach(function (e) {
      if (e.kind !== 'creature' && e.kind !== 'boss') return;
      if (!hud.entities[e.id]) return;
      var okT = inRange[e.at[0] + ',' + e.at[1]];
      if (!hitIds[e.id] && !okT) return;
      var br = bracket(hud, hud.cell(e.at[0], e.at[1]), hitIds[e.id] ? 'var(--danger)' : 'var(--text-muted)', 6, 1);
      ov.appendChild(br);
    });
    // the aim cursor (pulsing 1.0 <-> 0.55, 0.8 s) on the aimed cell
    var ac = bracket(hud, hud.cell(A.at[0], A.at[1]), 'var(--accent)', 12, 2);
    ac.classList.add('hud-aimcur');
    ov.appendChild(ac);
    BE.idle(function (t) { ac.style.opacity = BE.off() ? 1 : (0.775 + 0.225 * Math.cos(2 * Math.PI * t / 0.8)).toFixed(3); }, ac);
    // predicted damage labels above every affected entity (element colour; KILL chip when the non-crit kills)
    hud.aimLabels = [];
    A.hits.forEach(function (x) {
      var e = hud.entities[x.id]; if (!e) return;
      var lab = h('div.hud-pred', h('span.hud-pred-n.outline', { text: '−' + x.dmg }), x.kill ? U.chip('KILL', { kind: 'lethal' }) : null);
      ov.appendChild(lab);
      var w = lab.offsetWidth || 40;
      BE.at(lab, Math.round(e.rect.x + 32 - w / 2), e.rect.y - 14);
      hud.aimLabels.push(lab);
    });
    // the pointer on the aim and its hint chip ("CAST -21"), at pointer + (12, 12)
    if (!hud.opts.quiet && hud.opts.aimPointer !== false) {
      var ar = hud.cell(A.at[0], A.at[1]), px = ar.x + 36, py = ar.y + 30;
      hud.aimCursor = U.cursor('target', px, py);
      hud.layers.cursor.appendChild(hud.aimCursor);
      hud.aimHint = BE.at(h('div.HintChip.hud-hint', { text: 'CAST −' + A.dmg }), px + 12, py + 12);
      hud.layers.cursor.appendChild(hud.aimHint);
    }
  }
  // four L corners around a rect (DD brackets / BE hover bracket)
  function bracket(hud, r, color, arm, th) {
    var el = BE.at(h('div.hud-bracket', { style: { '--bc': color } }), r.x, r.y, r.w, r.h);
    ['tl', 'tr', 'bl', 'br'].forEach(function (k) {
      var c = h('i.' + k); c.style.width = arm + 'px'; c.style.height = arm + 'px'; c.style.borderWidth = th + 'px'; el.appendChild(c);
    });
    return el;
  }

  function buildFx(hud) {
    var m = hud.model, L = hud.layout;
    if (m.vignette) hud.vignette = vignette(hud, 'corruption');
    if (m.hp <= m.maxHp * 0.25) hud.heartbeat = vignette(hud, 'heartbeat');
  }
  // Bayer-dithered edge vignettes on the map area, precomputed at 6 strengths and swapped (DD vignette.gdshader):
  // corruption: `hunt`, 48 px deep, alpha 0.15 <-> 0.35 on a 1.2-s sine (§16.8); heartbeat: 50 % `danger` pixels, 24 px,
  // strength 1.0 on each beat breathing to 0.5 over the beat (QUAD out), every 0.9 s (0.6 s under 10 % HP) (§16.4, DD 7125)
  function vignette(hud, kind) {
    var L = hud.layout, m = hud.model, W = L.mapW, H = L.H;
    var depth = kind === 'corruption' ? 48 : 24;
    var col = kind === 'corruption' ? rgb(m.boss.color) : rgb('#E25544');
    var levels = kind === 'corruption' ? [0.15, 0.19, 0.23, 0.27, 0.31, 0.35] : [0.5, 0.6, 0.7, 0.8, 0.9, 1.0];
    var host = BE.at(h('div.hud-vig.hud-vig-' + kind), 0, 0, W, H);
    var frames = levels.map(function (lv) {
      var c = cv(W, H), g = c.getContext('2d'), img = g.createImageData(W, H), d = img.data;
      var pc = col, alpha = kind === 'corruption' ? 255 : 128;
      for (var y = 0; y < H; y++) {
        var dy = Math.min(y, H - 1 - y);
        if (dy >= depth) { var x0 = depth, x1 = W - depth; for (var x = 0; x < x0; x++) put(x, y); for (var x2 = x1; x2 < W; x2++) put(x2, y); }
        else for (var x3 = 0; x3 < W; x3++) put(x3, y);
      }
      function put(x, y) {
        var dd = Math.min(x, W - 1 - x, y, H - 1 - y); if (dd >= depth) return;
        var dens = lv * (1 - dd / depth);
        if (kind === 'corruption') dens = lv * Math.pow(1 - dd / depth, 1.2) * 1.9;
        if (dens <= bayer(x, y)) return;
        var o = (y * W + x) * 4; d[o] = pc[0]; d[o + 1] = pc[1]; d[o + 2] = pc[2]; d[o + 3] = alpha;
      }
      g.putImageData(img, 0, 0);
      c.style.cssText = 'position:absolute;left:0;top:0;width:' + W + 'px;height:' + H + 'px;display:none;image-rendering:pixelated;';
      host.appendChild(c);
      return c;
    });
    hud.layers.fx.appendChild(host);
    var cur = -1;
    function show(k) { k = Math.max(0, Math.min(frames.length - 1, k)); if (k === cur) return; if (cur >= 0) frames[cur].style.display = 'none'; frames[k].style.display = ''; cur = k; }
    var period = kind === 'heartbeat' ? (m.hp <= m.maxHp * 0.10 ? 0.6 : 0.9) : 1.2;
    BE.idle(function (t) {
      if (BE.off()) { show(Math.floor(frames.length / 2)); return; }
      var v;
      if (kind === 'corruption') v = 0.5 - 0.5 * Math.cos(2 * Math.PI * (t + 0.3) / period);
      else { var p = ((t + 0.12) % period) / period; v = p < 0.08 ? p / 0.08 : 1 - BE.ease.outQuad((p - 0.08) / 0.92) * 0.5; v = (v - 0.5) / 0.5; }
      show(Math.round(v * (frames.length - 1)));
    }, host);
    return host;
  }

  /* =================================================================== the sidebar (§15.2, rows H1-H17) */
  function buildSidebar(hud) {
    var m = hud.model, L = hud.layout, sb = hud.layers.sidebar, R = hud.rows;
    sb.classList.add('SidebarPanel');
    sb.style.pointerEvents = 'auto';
    var ghost = m.ghostTo || null;
    // H1 corruption bar
    R.H1 = BE.at(U.corruptionBar({ turn: m.turn, maxTurns: m.maxTurns, stage: m.stage, ghostTo: ghost }), 8, 8);
    sb.appendChild(R.H1);
    var frac = m.turn / m.maxTurns;
    if (frac >= 0.75) {   // from 75 %: warning text, 1.6-s pulse; from 90 %: danger, 0.8-s pulse
      var pulse = h('div.hud-corr-pulse' + (frac >= 0.9 ? '.danger' : '.warning')); R.H1.appendChild(pulse);
      var per = frac >= 0.9 ? 0.8 : 1.6;
      BE.idle(function (t) { pulse.style.opacity = BE.off() ? 0.6 : (0.5 + 0.5 * Math.cos(2 * Math.PI * t / per)).toFixed(3); }, pulse);
    }
    // H2 boss tracker
    var bt = R.H2 = BE.at(h('div.hud-bt'), 8, 28, 132, 34);
    var well = BE.at(h('div.InsetPanel.hud-bt-well'), 0, 0, 34, 34);
    var chip = BE.art(m.boss.art, { size: 32, crop: 'head', label: m.boss.shortName });
    chip.classList.add('icon'); BE.at(chip, 1, 1, 32, 32);
    well.appendChild(chip);
    bt.appendChild(well);
    well.rig = BE.hover.slot(well, { icon: chip });   // S6: the boss tracker chip springs like a slot icon
    var l1 = BE.at(h('div.hud-bt-l1', h('span.HuntLabel', { text: m.boss.shortName }), U.chip(m.gateChip, { kind: 'hunt' })), 38, 1);
    var glyph = { grave: 'structure_grave', obelisk: 'structure_obelisk', coin: null, eye: 'structure_eye' }[m.boss.tracker.glyph];
    var gEl = glyph ? BE.art('map:' + glyph, { size: 12, short: '·' }) : U.glyph('coin', 'var(--gold)');
    if (glyph) { gEl.style.width = '12px'; gEl.style.height = '12px'; }
    var l2 = BE.at(h('div.hud-bt-l2', U.intelPips(m.lairIntel, 3, m.boss.color), gEl, h('span.BodyLabel', { text: m.counter })), 38, 17);
    bt.appendChild(l1); bt.appendChild(l2);
    sb.appendChild(bt);
    hud.bossTracker = { el: bt, well: well, chip: chip, gate: l1.lastChild, pips: l2.firstChild };
    // H3 character · H4 region · H5 gold · turn
    R.H3 = BE.at(h('div.BodyLabel.hud-row', h('span', { text: m.ch.name + ' · ' }), h('span.XpLabel', { text: 'Level ' + m.level })), 8, 66, 132, 15);
    R.H4 = BE.at(h('div.hud-row' + (m.region.exclusive ? '.HuntLabel' : '.BodyLabel'), { text: m.region.name }), 8, 81, 132, 15);
    R.H5 = BE.at(h('div.BodyLabel.hud-row.hud-gold', U.glyph('coin', 'var(--gold)'), h('span.GoldLabel', { text: BE.fmt(m.gold) }), h('span.MutedLabel', { text: ' · Turn ' + BE.fmt(m.turn) })), 8, 96, 132, 15);
    sb.appendChild(R.H3); sb.appendChild(R.H4); sb.appendChild(R.H5);
    // H6 minimap
    R.H6 = buildMinimap(hud);
    sb.appendChild(R.H6);
    // H7 HP: "HP" left, numbers right; threat stripe "-9" (danger), heal preview "19 » 51", low frame + pulse
    var heal = 0, hover = m.hotbarHover;
    if (hover) { var hs = m.hotbar.filter(function (x) { return x.slot === hover; })[0]; if (hs && hs.item === 'health_potion') heal = Math.min(m.maxHp - m.hp, Math.round(0.30 * m.maxHp)); }
    var low = m.hp <= 0.25 * m.maxHp;
    var hp = U.bar({ kind: 'hp', value: m.hp, max: m.maxHp, low: low, threat: m.threat || null, text: 'HP', align: 'left' });
    if (heal) { var gain = h('div.gain', { style: { left: 'calc(1px + (100% - 2px) * ' + (m.hp / m.maxHp) + ')', width: 'calc((100% - 2px) * ' + (heal / m.maxHp) + ')' } }); hp.insertBefore(gain, hp.querySelector('.fill').nextSibling); }
    var nums = h('div.text.right');
    if (m.threat) nums.appendChild(h('span.hud-threat-n', { text: '−' + m.threat + '  ' }));
    nums.appendChild(h('span', { text: heal ? m.hp + ' » ' + (m.hp + heal) : m.hp + '/' + m.maxHp }));
    hp.appendChild(nums);
    if (low) {
      var lp = h('div.hud-low-pulse'); hp.appendChild(lp);
      BE.idle(function (t) { lp.style.opacity = BE.off() ? 1 : (0.5 + 0.5 * Math.cos(2 * Math.PI * t / 0.8)).toFixed(3); }, lp);
    }
    R.H7 = BE.at(hp, 8, 120);
    sb.appendChild(R.H7);
    // H8 Energy / Mana: cost ghost "9 » 6" (the cost segment blinks, 0.5 s)
    var poolKind = m.resource === 'Mana' ? 'mana' : 'energy';
    var hovAb = null;
    if (hover) { var hv = m.hotbar.filter(function (x) { return x.slot === hover; })[0]; if (hv && hv.ability) hovAb = ability(hv.ability); }
    var cost = m.poolCost || (hovAb ? hovAb.cost : 0);
    var pool = U.bar({ kind: poolKind, value: m.pool, max: m.maxPool, cost: cost || null, text: m.resource.toUpperCase(), align: 'left',
      right: cost ? m.pool + ' » ' + (m.pool - cost) : m.pool + '/' + m.maxPool });
    R.H8 = BE.at(pool, 8, 138);
    sb.appendChild(R.H8);
    if (cost) { var cseg = pool.querySelector('.cost'); BE.idle(function (t) { if (cseg) cseg.style.opacity = BE.off() ? 1 : (Math.floor(t / 0.25) % 2 ? 0.35 : 1); }, cseg); }
    // H9 regen strip
    R.H9 = BE.at(U.regenStrip(m.regen.lit, m.regen.segments, { kind: poolKind, w: 224 }), 8, 154, 224, 2);
    sb.appendChild(R.H9);
    // H10 XP
    R.H10 = BE.at(U.bar({ kind: 'xp', value: m.xp, max: m.xpNext, text: 'XP ' + m.xp + '/' + m.xpNext }), 8, 159);
    sb.appendChild(R.H10);
    // H11 conditions, newest first
    R.H11 = BE.at(h('div.hud-conds'), 8, 177, 224, 13);
    m.conditions.forEach(function (c) { var ch = U.chip(c.chip, { kind: 'condition', id: c.id }); ch.rig = BE.hover.small(ch, { content: 'span' }); R.H11.appendChild(ch); });
    sb.appendChild(R.H11);
    // H12-H13 hotbar: 9 slots + Wait
    hud.slots = {};
    var hb = {}; m.hotbar.forEach(function (x) { hb[x.slot] = x; });
    for (var n = 1; n <= 9; n++) {
      var k = n <= 5 ? n - 1 : n - 6, y = n <= 5 ? 196 : 242, x = hb[n], o = { kind: 'hotbar', key: n };
      if (x && x.ability) {
        var ab = ability(x.ability); o.ability = x.ability; o.cost = ab.cost; o.costKind = poolKind;
        if (ab.cost > m.pool) o.noResource = true;
        if (x.cooldown) o.cooldown = x.cooldown;
      } else if (x && x.item) { o.art = BE.data.items[x.item] && BE.data.items[x.item].art || x.item; o.count = x.count; }
      if (m.aim && x && x.ability === m.aim.ability) o.state = 'active';
      if (hover === n) o.state = 'hover';
      var sl = BE.at(U.slot(o), 8 + 46 * k, y);
      hud.slots[n] = sl;
      sb.appendChild(sl);
    }
    var wait = BE.at(U.waitButton(), 192, 242);
    sb.appendChild(wait); hud.slots.wait = wait;
    R.H12 = hud.slots[1]; R.H13 = hud.slots[6];
    if (m.aim) {   // the Active slot: a 2-px accent frame pulsing 100/60 % (1.0 s)
      var act = hud.slots[m.hotbar.filter(function (x) { return x.ability === m.aim.ability; })[0].slot];
      var ring = act && act.querySelector('.ring');
      if (ring) BE.idle(function (t) { ring.style.opacity = BE.off() ? 1 : (0.8 + 0.2 * Math.cos(2 * Math.PI * t / 1.0)).toFixed(3); }, ring);
    }
    // H14 caption / cast panel
    if (m.aim) {
      var cp = BE.at(h('div.CastPanel.hud-cast'), 8, 286, 224, 64);
      m.aim.panel.forEach(function (ln, i) { cp.appendChild(h('div.' + (i === 3 ? 'MicroLabel' : i === 2 ? 'BodyLabel.hud-cast-hits' : 'BodyLabel'), { text: ln })); });
      R.H14 = cp;
    } else {
      R.H14 = BE.at(h('div.hud-row.hud-caption'), 8, 286, 224, 15);
      setCaption(hud, hover);
    }
    sb.appendChild(R.H14);
    // H15 In-view · H16 log
    var ivY = m.aim ? 354 : 305;
    var iv = buildInView(hud, ivY);
    var logY = iv ? ivY + iv.h + 4 : ivY;
    R.H15 = iv ? iv.el : null;
    if (iv) {
      sb.appendChild(iv.el);
      // a wide chip (PASSIVE, SKITTISH, AREA 36) pushes the mini bar right instead of covering it
      Array.prototype.slice.call(iv.el.querySelectorAll('.hud-iv-row')).forEach(function (row) {
        var chip = row.querySelector('.hud-iv-chip'), bar = row.querySelector('.bar.mini');
        if (!chip || !bar) return;
        var right = 100 + chip.offsetWidth + 3;
        if (right > 148) { bar.style.left = right + 'px'; bar.style.width = Math.max(20, 192 - right) + 'px'; }
      });
    }
    R.H16 = buildLog(hud, logY);
    if (R.H16) sb.appendChild(R.H16);
    // H17 command buttons with their badges
    hud.commands = {};
    BE.data.commands.forEach(function (c, i) {
      var b = BE.at(U.button(c.label, { kind: 'command', key: c.key, w: 34 }), 8 + 38 * i, L.H - 36, 34, 28);
      b.classList.add('hud-cmd');
      var badge = m.badges[c.label];
      if (badge) b.appendChild(h('span.' + (badge === 'FULL' ? 'DangerBadge' : badge === 'NEW' ? 'BadgeNew' : 'CountBadge') + '.hud-cmd-badge', { text: badge }));
      sb.appendChild(b);
      hud.commands[c.label] = b;
    });
    R.H17 = hud.commands.BAG;
    // the sidebar's slide channel (S13 arrival, S14 jolt): x offset on 300/1, clamped at rest, stop on clamp
    hud.sidebarSpring = BE.body(sb).spring('slide', 'x', K.HUD, { lo: 0, stopOnClamp: true });
  }
  function setCaption(hud, n) {
    var m = hud.model, el = hud.rows.H14; if (!el || m.aim) return;
    el.innerHTML = '';
    var x = n ? m.hotbar.filter(function (s) { return s.slot === n; })[0] : null;
    if (!x) { el.appendChild(h('span.DimLabel', { text: '1-9 cast · drag skills or items here' })); return; }
    var txt;
    if (x.ability) {
      var a = ability(x.ability), r = a.range ? String(a.range).split(' · ')[0] : '';
      txt = n + ' · ' + a.name + ' · ' + (a.costText || (a.cost + ' ' + m.resource)) + (a.cd ? ' · CD ' + a.cd : '') + (r ? ' · range ' + r : '');
    } else {
      var it = BE.data.items[x.item] || {};
      var eff = x.item === 'health_potion' ? 'heals 30% of Max HP (' + Math.round(0.3 * m.maxHp) + ')' : x.item === 'mana_tonic' || x.item === 'energy_tonic' ? 'restores 30% of ' + m.resource : it.heal ? 'heals ' + it.heal + '% of Max HP over 5 turns' : '';
      txt = n + ' · ' + (it.name || x.item) + ' ×' + x.count + (eff ? ' · ' + eff : '');
    }
    el.appendChild(h('span.BodyLabel', { text: txt }));
  }

  // H15: "IN VIEW n" + 16-px rows (stripe with colour and pattern, name, chip, mini HP bar, distance), §15.2, DD 3.6
  function inViewList(m) {
    var list = m.entities.filter(function (e) { return (e.kind === 'creature' || e.kind === 'boss' || e.kind === 'structure') && inFov(e.at[0], e.at[1]); });
    function grp(e) { return e.kind === 'boss' || e.disp === 'hostile' || e.provoked ? 0 : e.kind === 'structure' ? 1 : 2; }
    list.sort(function (a, b) { return grp(a) - grp(b) || a.dist - b.dist || a.hp - b.hp; });
    return list;
  }
  function buildInView(hud, y) {
    var m = hud.model, L = hud.layout, list = inViewList(m);
    if (!list.length) return null;
    var cap = L.ivCap, rows = list.length > cap ? cap : list.length;
    var el = BE.at(h('div.hud-iv'), 8, y, 224, 13 + 16 * rows);
    el.appendChild(h('div.MicroBoldLabel.hud-iv-head', { text: 'IN VIEW ' + list.length }));
    var hits = {}; if (m.aim) m.aim.hits.forEach(function (x) { hits[x.id] = x; });
    for (var k = 0; k < rows; k++) {
      var row;
      if (k === cap - 1 && list.length > cap) {
        row = h('div.InViewRow.hud-iv-row', h('div.BodyLabel.hud-iv-more', { text: '+' + (list.length - cap + 1) + ' more · Tab' }));
      } else row = ivRow(list[k], hits[list[k].id], m);
      BE.at(row, 0, 13 + 16 * k, 224, 16);
      el.appendChild(row);
    }
    hud.inView = list;
    return { el: el, h: 13 + 16 * rows };
  }
  function ivRow(e, hit, m) {
    var row = h('div.InViewRow.hud-iv-row' + (e.aimed ? '.InViewRowAimed' : ''), { data: { ent: e.id } });
    var stripe = 'solid', col = 'var(--disp-hostile)';
    if (e.kind === 'boss' || e.kind === 'structure') { col = 'var(--hunt)'; }
    else if (e.disp === 'hostile') { if (e.search) col = 'var(--warning)'; else if (e.state === 'UNAWARE') col = 'var(--text-dim)'; }
    else if (e.disp === 'passive') { col = 'var(--disp-passive)'; stripe = 'dashed'; }
    else if (e.disp === 'flee') { col = 'var(--disp-flee)'; stripe = 'dotted'; }
    row.appendChild(h('div.hud-iv-stripe.' + stripe, { style: { '--sc': col } }));
    row.appendChild(h('div.BodyLabel.hud-iv-name', { text: e.name }));
    var nonHostile = e.disp !== 'hostile' && e.kind !== 'boss' && e.kind !== 'structure';
    if (hit) {
      row.appendChild(h('div.hud-iv-pred.outline', { text: '−' + hit.dmg }));
      if (hit.kill) row.appendChild(BE.at(U.chip('KILL', { kind: 'lethal' }), 126, 1));
    } else {
      var chip = nonHostile ? U.chip(e.chip, { kind: 'disposition', disp: e.disp }) : U.chip(e.chip, { kind: e.chip === '?' || e.chip === 'z' || e.chip === 'MOVE' || e.chip === '–' ? 'threat-muted' : 'threat' });
      if (nonHostile) chip.classList.add('hud-dim');
      if (e.kind === 'boss') chip.classList.add('hud-boss-threat');
      chip.classList.add('hud-iv-chip');
      row.appendChild(chip);
    }
    var bar = U.bar({ kind: 'mini', value: e.hp, max: e.maxHp, w: hit ? 28 : 44 });
    BE.at(bar, hit ? 168 : 148, 6);
    row.appendChild(bar);
    row.appendChild(h('div.MutedLabel.hud-iv-dist', { text: String(e.dist) }));
    if (nonHostile) row.classList.add('hud-iv-calm');
    return row;
  }

  // H16 the log: an InsetPanel, 15-px lines aligned to the bottom (a whole number of lines), older rounds at 65 %,
  // tones (hunt, quest accent, danger); "+" opens Messages (DD 4.14, §15.2)
  function buildLog(hud, y) {
    var m = hud.model, L = hud.layout, hh = L.H - 42 - y;
    if (hh < 21) return null;
    var well = BE.at(h('div.InsetPanel.hud-log'), 8, y, 224, hh);
    var lines = Math.floor((hh - 6) / 15);
    var win = BE.at(h('div.hud-log-win'), 4, hh - 3 - lines * 15, 205, lines * 15);
    var body = h('div.hud-log-body');
    win.appendChild(body);
    well.appendChild(win);
    var plus = U.button('', { kind: 'icon', glyph: 'plus' });
    plus.classList.add('hud-log-plus'); BE.at(plus, 224 - 13 - 2, 2, 13, 13);
    well.appendChild(plus);
    hud.logBody = body;
    (m.log || []).forEach(function (l) { addLogLine(hud, l); });
    return well;
  }
  function addLogLine(hud, l) {
    var cls = { hunt: 'HuntLabel', quest: 'AccentLabel', hurt: 'DangerLabel', warn: 'WarningLabel', gain: 'SuccessLabel', xp: 'XpLabel' }[l.tone] || 'BodyLabel';
    var el = h('div.hud-log-line.' + cls + (l.old ? '.old' : ''), { text: l.t });
    hud.logBody.appendChild(el);
    return el;
  }

  // H6 the minimap (§14.6): 28 x 28 cells at 3 px, north up, 13 cells west/north of the hero, 14 east/south
  function buildMinimap(hud) {
    var m = hud.model, L = hud.layout, B = BIOMES[m.biome];
    var frame = BE.at(h('div.MinimapFrame.hud-mm'), 146, 28, 86, 86);
    var c = cv(84, 84), g = c.getContext('2d'); BE.at(c, 1, 1, 84, 84); c.className = 'hud-mm-cv';
    var mk = cv(84, 84); BE.at(mk, 1, 1, 84, 84); mk.className = 'hud-mm-cv';
    frame.appendChild(c); frame.appendChild(mk);
    function P(i, j) { return [(i + 13) * 3, (j + 13) * 3]; }
    for (var mj = 0; mj < 28; mj++) for (var mi = 0; mi < 28; mi++) {
      var i = mi - 13, j = mj - 13, col;
      if (!m.explored(i, j)) col = '#24202A';   // the land silhouette (known from turn 0)
      else { var o = obstacleAt(m, i, j); col = B.map[o && !/^camp_/.test(o) ? o : 'ground'] || B.map.ground; if (!inFov(i, j)) col = css(mixc(rgb(col), [0, 0, 0], 0.25)); }
      g.fillStyle = col; g.fillRect(mi * 3, mj * 3, 3, 3);
    }
    // camera box: the free rect's world area (1-px border_hi)
    var bw = Math.round(L.free.w / CELL * 3), bh = Math.round(L.H / CELL * 3);
    var cx = 13 * 3 + 1.5 - (L.ax - L.free.x) / CELL * 3, cy = 13 * 3 + 1.5 - L.ay / CELL * 3;
    g.fillStyle = '#5B5363';
    var bx = Math.round(cx), by = Math.round(cy);
    g.fillRect(bx, by, bw, 1); g.fillRect(bx, by + bh - 1, bw, 1); g.fillRect(bx, by, 1, bh); g.fillRect(bx + bw - 1, by, 1, bh);
    var hunt = m.boss.color, mm = m.minimap || {};
    // Intel circles (1-px rings in the boss colour) and rubble
    (mm.circles || []).forEach(function (ci) {
      var p = P(ci.at[0], ci.at[1]), R = ci.r * 3; g.fillStyle = hunt;
      for (var a = 0; a < 360; a += 2) { var x = Math.round(p[0] + 1 + Math.cos(a * Math.PI / 180) * R), y = Math.round(p[1] + 1 + Math.sin(a * Math.PI / 180) * R); if (x >= 0 && x < 84 && y >= 0 && y < 84) g.fillRect(x, y, 1, 1); }
    });
    (mm.rubble || []).forEach(function (rb) { var p = P(rb[0], rb[1]); if (p[0] < 0 || p[0] > 81 || p[1] < 0 || p[1] > 81) return; g.fillStyle = '#6E665F'; g.fillRect(p[0], p[1] + 1, 3, 1); g.fillRect(p[0] + 1, p[1], 1, 3); });
    // POI markers: 3 x 3 squares in their category colour
    (mm.markers || []).forEach(function (mkr) { var p = P(mkr.at[0], mkr.at[1]); if (p[0] < 0 || p[0] > 81 || p[1] < 0 || p[1] > 81) return; g.fillStyle = mkr.c.indexOf('var(') === 0 ? cssVar(mkr.c.slice(4, -1)) : mkr.c; g.fillRect(p[0], p[1], 3, 3); });
    // creatures in view: threats red, unprovoked non-hostiles muted, the boss 5 x 5 in its colour
    m.entities.forEach(function (e) {
      if (!inFov(e.at[0], e.at[1])) return;
      var p = P(e.at[0], e.at[1]);
      if (e.kind === 'boss') { g.fillStyle = hunt; g.fillRect(p[0] - 1, p[1] - 1, 5, 5); }
      else if (e.kind === 'creature') { g.fillStyle = e.disp === 'hostile' || e.provoked ? '#E25544' : '#A89F92'; g.fillRect(p[0], p[1], 3, 3); }
      else if (e.kind === 'npc') { g.fillStyle = '#F2C14E'; g.fillRect(p[0], p[1], 3, 3); }
    });
    // you: 3 x 3 white with a 1-px accent outline
    var y0 = P(0, 0); g.fillStyle = '#F2C14E'; g.fillRect(y0[0] - 1, y0[1] - 1, 5, 5); g.fillStyle = '#FFFFFF'; g.fillRect(y0[0], y0[1], 3, 3);
    // the flag: a pennant in the window, else a 3-px tick on the frame's edge pointing at it
    if (mm.flag) {
      var fp = P(mm.flag[0], mm.flag[1]);
      if (fp[0] >= 0 && fp[0] <= 81 && fp[1] >= 0 && fp[1] <= 81) { g.fillStyle = '#EDE4D0'; g.fillRect(fp[0], fp[1], 1, 3); g.fillRect(fp[0] + 1, fp[1], 2, 1); g.fillRect(fp[0] + 1, fp[1] + 1, 1, 1); }
      else {   // a 3-px tick on the frame's edge, on the line from the hero toward the flag
        var dx = fp[0] + 1 - 41.5, dy = fp[1] + 1 - 41.5, t = Math.min(41 / Math.abs(dx || 1e-6), 41 / Math.abs(dy || 1e-6));
        var tx = Math.max(1, Math.min(82, Math.round(41.5 + dx * t))), ty = Math.max(1, Math.min(82, Math.round(41.5 + dy * t)));
        g.fillStyle = '#EDE4D0';
        if (Math.abs(dx * t) >= 40.5) g.fillRect(dx > 0 ? 81 : 0, ty - 1, 3, 3);
        else g.fillRect(tx - 1, dy > 0 ? 81 : 0, 3, 3);
      }
    }
    // Hunt markers: the boss colour with a pulsing 5 x 5 ring (the lair, the boss)
    var huntMarks = [];
    if (mm.lair) huntMarks.push(mm.lair);
    (mm.circles || []).forEach(function (ci) { huntMarks.push(ci.at); });
    var mg = mk.getContext('2d');
    BE.idle(function (t) {
      mg.clearRect(0, 0, 84, 84);
      var a = BE.off() ? 1 : 0.7 + 0.3 * Math.cos(2 * Math.PI * t / 1.2);
      mg.globalAlpha = a; mg.fillStyle = hunt;
      huntMarks.forEach(function (at) {
        var p = P(at[0], at[1]); if (p[0] < 1 || p[0] > 80 || p[1] < 1 || p[1] > 80) return;
        mg.fillRect(p[0] - 1, p[1] - 1, 5, 1); mg.fillRect(p[0] - 1, p[1] + 3, 5, 1); mg.fillRect(p[0] - 1, p[1], 1, 3); mg.fillRect(p[0] + 3, p[1], 1, 3);
        mg.globalAlpha = 1; mg.fillRect(p[0] + 1, p[1] + 1, 1, 1); mg.globalAlpha = a;
      });
      mg.globalAlpha = 1;
    }, mk);
    hud.minimap = frame;
    return frame;
  }

  /* =================================================================== the map-area HUD (§15.3) */
  function buildMapHud(hud) {
    var m = hud.model, L = hud.layout, mh = hud.layers.maphud, F = L.free, O = hud.opts;
    // under a modal or an exclusive window the map-area HUD hides (§15.3). opts.underModal (a true modal over a paused run:
    // Pause, Settings, Help, confirmations) also hides the run's toast stack: toasts sit on layer 60 above modals (§15.1),
    // but nothing advances while paused, so the paused run's stack waits underneath, unseen
    if (O.hideMapHud) mh.style.display = 'none';
    if (O.underModal) hud.layers.toasts.style.display = 'none';
    // the boss bar: top-centre, y 8, min(320, free - 16) x 26
    var bossBarRect = null;
    if (m.bossBar) {
      var bw = Math.min(320, F.w - 16), bx = Math.round(F.x + (F.w - bw) / 2);
      bossBarRect = { x: bx, y: 8, w: bw, h: 26 };
      hud.maphud.bossBar = buildBossBar(hud, bossBarRect);
      mh.appendChild(hud.maphud.bossBar);
    }
    // the objective tracker: free rect top-left + (8, 8), 184 wide, <= 4 rows of 16 px; hidden while aiming, under 400 px
    // of free width, or when the boss bar would overlap it
    var trRect = { x: F.x + 8, y: 8, w: 184, h: 16 * Math.min(4, m.tracker.length) };
    // a floating window (§15.4: it could not dock) lies over the map area: the tracker hides under it rather than peek out
    var underFloat = false, FL = L.floating || {};
    if (FL.right) underFloat = underFloat || rectsHit(trRect, { x: L.mapW - 8 - FL.right, y: 8, w: FL.right, h: L.H - 16 });
    if (FL.left) underFloat = underFloat || rectsHit(trRect, { x: 8, y: 8, w: FL.left, h: L.H - 16 });
    if (!m.aim && F.w >= 400 && !underFloat && !(bossBarRect && rectsHit(trRect, bossBarRect)) && m.tracker.length) {
      var tr = BE.at(h('div.hud-tracker'), trRect.x, trRect.y, 184);
      m.tracker.slice(0, 4).forEach(function (row) {
        var cls = row.kind === 'hunt' ? 'HuntLabel' : row.kind === 'ready' ? 'GoldLabel' : 'BodyLabel';
        var el = h('div.hud-tr-row.outline.' + cls, { text: row.text });
        if (row.kind === 'ready') el.classList.add('ready');
        tr.appendChild(el);
      });
      mh.appendChild(tr);
      hud.maphud.tracker = tr;
    }
    // the feature chip: bottom-centre, 21 tall, bottom edge at H - 8 (hidden while aiming)
    var chipH = 0;
    if (m.feature && !m.aim) {
      var f = m.feature;
      var fc = U.button(f.text, { kind: 'feature' });
      fc.classList.add('hud-feature');
      if (f.key) fc.insertBefore(U.keycap(f.key), fc.firstChild);
      if (f.danger) fc.classList.add('danger');
      mh.appendChild(fc);
      var fw = fc.offsetWidth || 160;
      // centred in the free rect, clamped inside the map area (8-px margins): never cut by the canvas edge or the sidebar
      BE.at(fc, Math.max(8, Math.min(L.mapW - 8 - fw, Math.round(F.x + (F.w - fw) / 2))), L.H - 8 - 21);
      fc.style.pointerEvents = 'auto';
      hud.maphud.feature = fc;
      chipH = 21;
    }
    // toasts: the DD stack above the chip (<= 3), centred in the free rect, bottom edge at H - 37 (H - 16 without the chip)
    var stack = h('div.hud-toaststack');
    hud.layers.toasts.appendChild(stack);
    hud.maphud.toasts = stack;
    hud.toastBottom = chipH ? L.H - 37 : L.H - 16;
    stack.style.left = Math.round(F.x + F.w / 2) + 'px';
    stack.style.bottom = (L.H - hud.toastBottom) + 'px';
    stack.style.maxWidth = Math.min(360, F.w - 16) + 'px';
    (m.toasts || []).forEach(function (t) { var el = U.toast(t.text, t); stack.appendChild(el); });
    // the stack's centre stays where the whole stack fits inside the map area (8-px margins)
    var sw = stack.offsetWidth;
    if (sw) stack.style.left = Math.max(8 + Math.ceil(sw / 2), Math.min(L.mapW - 8 - Math.ceil(sw / 2), Math.round(F.x + F.w / 2))) + 'px';
    // edge arrows: visible threats whose cell lies outside the free rect (<= 6, nearest first; the boss first)
    buildEdgeArrows(hud);
    // the target card while aiming (<= 200 wide, beside the aimed cell and its area, never over the hero)
    if (m.aim) buildTargetCard(hud);
    // a banner (§15.3): top-centre y 72, min(480, free - 16) x 90
    if (O.banner) hud.maphud.banner = makeBanner(hud, O.banner);
  }
  function buildBossBar(hud, r) {
    var m = hud.model, e = m.entities.filter(function (x) { return x.kind === 'boss'; })[0];
    var hp = e ? e.hp : m.boss.maxHp, max = e ? e.maxHp : m.boss.maxHp;
    var el = BE.at(h('div.hud-bossbar'), r.x, r.y, r.w, r.h);
    var top = h('div.hud-bb-top', h('span.MicroBoldLabel.hud-bb-name', { text: m.boss.name }));
    var chips = h('span.hud-bb-chips');
    if (e && e.warded) { var w = U.chip('WARDED', { kind: 'hunt' }); w.classList.add('hud-warded'); chips.appendChild(w); hud.wardedChip = w; }
    if (e && e.guard) chips.appendChild(U.chip('GUARD ' + e.guard, { kind: 'keycap' }));
    if (e && e.state === 'ASLEEP') chips.appendChild(U.chip('ASLEEP', { kind: 'hunt' }));
    top.appendChild(chips);
    el.appendChild(top);
    var bar = U.bar({ kind: 'hunt', value: hp, max: max, text: BE.fmt(hp) + '/' + BE.fmt(max), h13: true, w: r.w });
    bar.classList.add('hud-bb-bar');
    bar.appendChild(h('div.hud-bb-tick', { style: { left: Math.round(1 + (r.w - 2) * 0.5) + 'px' } }));   // phase tick (Shatterscale 50 %)
    el.appendChild(bar);
    if (hud.wardedChip) { var wc = hud.wardedChip; BE.idle(function (t) { wc.style.opacity = BE.off() ? 1 : (0.75 + 0.25 * Math.cos(2 * Math.PI * t / 1.2)).toFixed(3); }, wc); }
    return el;
  }
  function buildEdgeArrows(hud) {
    var m = hud.model, L = hud.layout, F = L.free, mh = hud.layers.maphud;
    var list = m.entities.filter(function (e) {
      if (e.kind !== 'boss' && !(e.kind === 'creature' && (e.disp === 'hostile' || e.provoked))) return false;
      if (!inFov(e.at[0], e.at[1])) return false;
      var c = hud.cell(e.at[0], e.at[1]), cx = c.x + 32, cy = c.y + 32;
      return cx < F.x || cx >= F.x + F.w || cy < 0 || cy >= L.H;
    });
    list.sort(function (a, b) { return (a.kind === 'boss' ? -1 : 0) - (b.kind === 'boss' ? -1 : 0) || a.dist - b.dist; });
    hud.maphud.arrows = [];
    var feat = hud.maphud.feature ? BE.rectIn(hud.maphud.feature, hud.root) : null;
    list.slice(0, 6).forEach(function (e) {
      var c = hud.cell(e.at[0], e.at[1]), dx = c.x + 32 - L.ax, dy = c.y + 32 - L.ay;
      var boss = e.kind === 'boss', sz = boss ? 14 : 10, ins = 6 + sz / 2;
      var tx = dx > 0 ? (F.x + F.w - ins - L.ax) / dx : dx < 0 ? (F.x + ins - L.ax) / dx : 1e9;
      var ty = dy > 0 ? (L.H - ins - L.ay) / dy : dy < 0 ? (ins - L.ay) / dy : 1e9;
      var t = Math.min(tx, ty), px = Math.round(L.ax + dx * t - sz / 2), py = Math.round(L.ay + dy * t - sz / 2);
      var ang = Math.atan2(dy, dx) * 180 / Math.PI, dirs = ['e', 'se', 's', 'sw', 'w', 'nw', 'n', 'ne'];
      var dir = dirs[((Math.round(ang / 45) % 8) + 8) % 8];
      var threatens = e.chip && /^(ATK|SHOT|AREA)/.test(e.chip);
      var wrap = h('div.hud-arrow' + (boss ? '.boss' : '') + (threatens ? '.danger' : '.warning'), { data: { ent: e.id } });
      var glyph = boss ? h('canvas.hud-arrow-boss', { width: 14, height: 14 }) : U.glyph('arrow_' + dir);
      if (boss) drawBossArrow(glyph, dir, m.boss.color);
      wrap.appendChild(h('span.hud-arrow-g', glyph));
      var num = e.chip ? (e.chip.match(/\d+/) ? e.chip.match(/\d+/)[0] : e.chip) : '';
      if (boss && e.state === 'ASLEEP') num = 'z';   // a sleeping Pyraxis shows "z" (§4.11)
      var chip = U.chip(num, { kind: threatens ? 'threat' : 'threat-muted' });
      wrap.appendChild(chip);
      mh.appendChild(wrap);
      // the chip sits beside the arrow, toward the inside of the free rect
      var cw = chip.offsetWidth || 14, left = px, top = py;
      var horizontal = ty <= tx;   // the arrow sits on the top or bottom border
      if (horizontal) { chip.style.left = (sz + 2) + 'px'; chip.style.top = Math.round((sz - 13) / 2) + 'px'; }
      else { chip.style.left = dx > 0 ? -(cw + 2) + 'px' : (sz + 2) + 'px'; chip.style.top = Math.round((sz - 13) / 2) + 'px'; }
      if (feat && rectsHit({ x: left - 2, y: top - 2, w: sz + cw + 6, h: sz + 4 }, feat)) left = feat.x + feat.w + 4;
      BE.at(wrap, left, top, sz, sz);
      wrap.rig = BE.hover.small(wrap, { contentEl: wrap.firstChild });
      hud.maphud.arrows.push({ el: wrap, def: e });
    });
  }
  function drawBossArrow(c, dir, col) {
    var g = c.getContext('2d'), v = { e: [1, 0], se: [1, 1], s: [0, 1], sw: [-1, 1], w: [-1, 0], nw: [-1, -1], n: [0, -1], ne: [1, -1] }[dir];
    var len = Math.hypot(v[0], v[1]), ux = v[0] / len, uy = v[1] / len;
    for (var pass = 0; pass < 2; pass++) for (var y = 0; y < 14; y++) for (var x = 0; x < 14; x++) {
      var px = x + 0.5 - 7, py = y + 0.5 - 7, a = px * ux + py * uy, b = -px * uy + py * ux;   // along / across
      var inside = a <= 5.2 && a >= -2 && Math.abs(b) <= (5.2 - a) * 0.9 || (a < -1 && a > -5.5 && Math.abs(b) <= 1.6);
      var grow = pass === 0 ? 1 : 0;
      var inside2 = (a <= 5.2 + grow && a >= -2 - grow && Math.abs(b) <= (5.2 - a) * 0.9 + grow) || (a < -1 + grow && a > -5.5 - grow && Math.abs(b) <= 1.6 + grow);
      if (pass === 0 && inside2) { g.fillStyle = '#07060A'; g.fillRect(x, y, 1, 1); }
      if (pass === 1 && inside) { g.fillStyle = col; g.fillRect(x, y, 1, 1); }
    }
  }
  function buildTargetCard(hud) {
    var m = hud.model, L = hud.layout, A = m.aim, F = L.free;
    var card = h('div.TargetCard.hud-tcard');
    card.appendChild(h('div.hud-tc-head', h('span.BodyLabel', { text: A.card[0] }), h('span.MutedLabel', { text: A.card[1] })));
    card.appendChild(h('div.hud-tc-dmg', h('span.hud-tc-n', { text: A.card[2] })));
    card.appendChild(h('div.MutedLabel', { text: A.card[3] }));
    card.appendChild(h('div.BodyLabel', { text: A.card[4] }));
    hud.layers.maphud.appendChild(card);
    card.style.maxWidth = '200px'; card.style.whiteSpace = 'nowrap';
    var cw = card.offsetWidth, ch = card.offsetHeight;
    // anchor: the aimed cell, its whole area and the predicted labels above it
    var tl = hud.cell(A.at[0] - A.area, A.at[1] - A.area), sz = (2 * A.area + 1) * CELL;
    var an = { x: tl.x, y: tl.y - 16, w: sz, h: sz + 16 }, hero = hud.cell(0, 0), g = 4;
    var cands = [
      { x: an.x + an.w + g, y: an.y }, { x: an.x + an.w + g, y: an.y + an.h - ch },
      { x: an.x - cw - g, y: an.y }, { x: an.x - cw - g, y: an.y + an.h - ch },
      { x: an.x, y: an.y - ch - g }, { x: an.x + an.w - cw, y: an.y - ch - g },
      { x: an.x, y: an.y + an.h + g }, { x: an.x + an.w - cw, y: an.y + an.h + g }
    ];
    if (an.x + an.w / 2 < hero.x + 32) { var sw = cands.slice(0, 2); cands.splice(0, 2); cands.splice(2, 0, sw[0], sw[1]); }
    var pick = null;
    for (var k = 0; k < cands.length && !pick; k++) {
      var c = cands[k], r = { x: Math.max(F.x + 4, Math.min(F.x + F.w - cw - 4, c.x)), y: Math.max(4, Math.min(L.H - ch - 4, c.y)), w: cw, h: ch };
      if (Math.abs(r.x - c.x) > 0 && (k < 4)) continue;   // a side that does not fit
      if (!rectsHit(r, hero) && !rectsHit(r, an)) pick = r;
    }
    if (!pick) pick = { x: F.x + 4, y: 4 };
    BE.at(card, pick.x, pick.y);
    hud.maphud.targetCard = card;
  }
  function makeBanner(hud, lines, opts) {
    var L = hud.layout, F = L.free, w = Math.min(480, F.w - 16);
    var el = U.banner(lines.map(function (l) { return typeof l === 'string' ? { text: l } : l; }), { w: w });
    el.classList.add('hud-banner');
    BE.at(el, Math.round(F.x + (F.w - w) / 2), 72, w, 90);
    hud.layers.maphud.appendChild(el);
    return el;
  }

  /* =================================================================== API for screens */
  function buildApi(hud) {
    var m = hud.model, L = hud.layout;
    hud.toast = function (text, o) {
      o = o || {};
      var st = hud.maphud.toasts, el = U.toast(text, o);
      st.appendChild(el);
      while (st.children.length > 3) st.removeChild(st.firstChild);
      if (o.animate !== false) M.toastIn(el);
      return el;
    };
    hud.banner = function (lines, o) {
      o = o || {};
      if (hud.maphud.banner) hud.maphud.banner.remove();
      var el = hud.maphud.banner = makeBanner(hud, lines, o);
      if (o.animate !== false) {
        M.bannerIn(el, Array.prototype.slice.call(el.children));
        if (o.hold) BE.after(0.2 + o.hold, function () { M.bannerOut(el, false, function () { el.remove(); }); });
      }
      return el;
    };
    hud.tooltip = function (tip, anchor, side, o) {
      hud.layers.tips.appendChild(tip);
      U.placeTooltip(tip, anchor, side || 'below', o);
      return tip;
    };
    hud.creatureTip = function (id) { return creatureTip(hud, id); };
    hud.placeWorldTip = function (tip, id, avoid) { return placeWorldTip(hud, tip, id, avoid); };
    hud.showHover = function (id, o) { return showHover(hud, id, o || {}); };
    hud.clearHover = function () { clearHover(hud); };
    hud.enter = function (o) { return enterMotion(hud, o || {}); };
    hud.addLog = function (l) { var el = addLogLine(hud, typeof l === 'string' ? { t: l } : l); return el; };
    hud.setCaption = function (n) { setCaption(hud, n); };
    hud.jolt = function () { hud.sidebarSpring.kick(100); };   // S14
  }

  // §15.6 creature / boss tooltip (the parallel tooltips agent's js/tooltips.js may replace this local version)
  function creatureTip(hud, id) {
    var m = hud.model, e = null;
    m.entities.forEach(function (x) { if (x.id === id) e = x; });
    if (!e || !e.tip) return null;
    var T = e.tip, lines = T.lines.map(function (ln) {
      if (ln && ln.bar) return { bar: { kind: 'mini', value: e.hp, max: e.maxHp, w: 120 }, text: e.hp + '/' + e.maxHp };
      return ln;
    });
    var tip = U.tooltip({ title: T.title, titleColor: T.hunt ? 'var(--hunt)' : null, level: { text: 'Lv ' + T.level, tone: GAP(T.level, m.level) },
      subtitle: T.subtitle, sections: [lines], footer: T.footer, w: 232 });
    tip.classList.add('hud-tip');
    return tip;
  }
  // DD world placement (5.3 / 3.4): beside the 64-px cell, the side away from the hero first, then the other side, then
  // above / below (left- else right-aligned), slid inside the free rect; never over its anchor, the hero's cell or the
  // hint chip
  function placeWorldTip(hud, tip, id, avoid) {
    var L = hud.layout, F = L.free, e = hud.entities[id];
    if (!tip.parentNode) hud.layers.tips.appendChild(tip);
    var tw = tip.offsetWidth, th = tip.offsetHeight, a = e ? e.rect : hud.cell(0, 0), hero = hud.cell(0, 0), g = 4;
    var away = a.x + 32 >= hero.x + 32 ? 1 : -1;
    var sides = [];
    function horiz(dir) { var x = dir > 0 ? a.x + a.w + g : a.x - tw - g; sides.push({ x: x, y: a.y, side: dir > 0 ? 'right' : 'left', fixX: true }, { x: x, y: a.y + a.h - th, side: dir > 0 ? 'right' : 'left', fixX: true }); }
    horiz(away); horiz(-away);
    sides.push({ x: a.x, y: a.y - th - g, side: 'above', fixY: true }, { x: a.x + a.w - tw, y: a.y - th - g, side: 'above', fixY: true });
    sides.push({ x: a.x, y: a.y + a.h + g, side: 'below', fixY: true }, { x: a.x + a.w - tw, y: a.y + a.h + g, side: 'below', fixY: true });
    var bad = [a, hero].concat(avoid || []), pick = null;
    for (var k = 0; k < sides.length && !pick; k++) {
      var s = sides[k];
      if (s.fixX && (s.x < F.x + g || s.x + tw > F.x + F.w - g)) continue;
      if (s.fixY && (s.y < g || s.y + th > L.H - g)) continue;
      var r = { x: Math.max(F.x + g, Math.min(F.x + F.w - tw - g, s.x)), y: Math.max(g, Math.min(L.H - th - g, s.y)), w: tw, h: th };
      if (bad.some(function (b) { return rectsHit(r, b); })) continue;
      pick = r; pick.side = s.side;
    }
    if (!pick) pick = { x: F.x + g, y: g, side: 'below' };
    BE.at(tip, Math.round(pick.x), Math.round(pick.y));
    tip._side = pick.side;
    return tip;
  }

  // a hovered world cell: bracket, hint chip at the pointer + (12, 12), the travel path + its cost ghost, the tooltip
  function hintFor(hud, e, steps) {
    if (!e) return steps ? 'TRAVEL ' + steps : 'NO PATH';
    if (e.kind === 'boss' && e.warded) return 'ATTACK · WARDED';
    if (e.kind === 'creature' || e.kind === 'boss') {
      if (e.disp !== 'hostile' && !e.provoked) return 'ATTACK · PROVOKES';
      return e.dist <= 1 ? 'ATTACK' : 'ATTACK · ' + steps + ' STEPS';
    }
    if (e.kind === 'npc') return 'TALK';
    if (e.kind === 'prop') return /fountain/.test(e.art) ? 'DRINK' : /chest/.test(e.art) ? 'OPEN' : 'CAMP SUMMARY';
    return '';
  }
  // BFS over explored walkable cells, 8 ways, corner rule; level by level, so among the nearest goals (an attack cell
  // beside a creature) the one closest to it in a straight line wins (orthogonal before diagonal)
  function findPath(hud, ti, tj, adjacent) {
    var m = hud.model, start = '0,0', prev = {}, level = [[0, 0]], seen = {}; seen[start] = 1;
    var lim = 20;
    function isGoal(ci, cj) { return adjacent ? cheb(ci - ti, cj - tj) === 1 : ci === ti && cj === tj; }
    function trace(c) { var path = [], k = c[0] + ',' + c[1]; while (k !== start) { path.unshift(k.split(',').map(Number)); k = prev[k]; } return path; }
    if (isGoal(0, 0)) return [];
    while (level.length) {
      var next = [];
      level.forEach(function (c) {
        var ci = c[0], cj = c[1];
        for (var dj = -1; dj <= 1; dj++) for (var di = -1; di <= 1; di++) {
          if (!di && !dj) continue;
          var ni = ci + di, nj = cj + dj, key = ni + ',' + nj;
          if (seen[key] || Math.abs(ni) > lim || Math.abs(nj) > lim) continue;
          if (!walkable(m, ni, nj)) continue;
          var occ = isOccupied(m, ni, nj); if (occ && !(ni === ti && nj === tj && !adjacent)) continue;
          if (di && dj && (obstacleAt(m, ci + di, cj) || obstacleAt(m, ci, cj + dj))) continue;
          seen[key] = 1; prev[key] = ci + ',' + cj; next.push([ni, nj]);
        }
      });
      var goals = next.filter(function (c) { return isGoal(c[0], c[1]); });
      if (goals.length) {
        goals.sort(function (a, b) { return Math.hypot(a[0] - ti, a[1] - tj) - Math.hypot(b[0] - ti, b[1] - tj); });
        return trace(goals[0]);
      }
      level = next;
    }
    return null;
  }
  function drawPath(hud, path) {
    var L = hud.layout;
    if (!hud.pathCv) { hud.pathCv = cv(L.mapW, L.H); hud.pathCv.className = 'hud-path'; BE.at(hud.pathCv, 0, 0, L.mapW, L.H); hud.layers.overlays.insertBefore(hud.pathCv, hud.layers.overlays.firstChild); }
    var g = hud.pathCv.getContext('2d'); g.clearRect(0, 0, L.mapW, L.H);
    if (!path || !path.length) return;
    var pts = [[0, 0]].concat(path), col = '#F2C14E';
    g.fillStyle = col;
    for (var k = 0; k < pts.length - 1; k++) {
      var a = hud.cell(pts[k][0], pts[k][1]), b = hud.cell(pts[k + 1][0], pts[k + 1][1]);
      var x0 = a.x + 32, y0 = a.y + 32, x1 = b.x + 32, y1 = b.y + 32, n = Math.max(1, Math.round(Math.hypot(x1 - x0, y1 - y0) / 6));
      for (var s = k === 0 ? 2 : 1; s < n; s++) { var px = Math.round(x0 + (x1 - x0) * s / n), py = Math.round(y0 + (y1 - y0) * s / n); g.fillRect(px - 1, py - 1, 2, 2); }
    }
    // a small diamond on each step's cell centre, the last one larger
    pts.slice(1).forEach(function (p, i) {
      var r = hud.cell(p[0], p[1]), cx = r.x + 32, cy = r.y + 32, big = i === pts.length - 2 ? 4 : 2;
      g.fillStyle = '#07060A'; for (var d = -big - 1; d <= big + 1; d++) { var w = big + 1 - Math.abs(d); g.fillRect(cx - w, cy + d, 2 * w, 1); }
      g.fillStyle = col; for (var d2 = -big; d2 <= big; d2++) { var w2 = big - Math.abs(d2); g.fillRect(cx - w2, cy + d2, Math.max(1, 2 * w2), 1); }
    });
  }
  function setGhost(hud, turns) {
    var m = hud.model, old = hud.rows.H1, nb = U.corruptionBar({ turn: m.turn, maxTurns: m.maxTurns, stage: m.stage, ghostTo: turns ? m.turn + turns : null });
    BE.at(nb, 8, 8);
    var pulse = old.querySelector('.hud-corr-pulse'); if (pulse) nb.appendChild(pulse);
    old.parentNode.replaceChild(nb, old);
    hud.rows.H1 = nb;
  }
  function clearHover(hud) {
    if (hud.bracket) { hud.bracket.remove(); hud.bracket = null; }
    if (hud.hint) { hud.hint.remove(); hud.hint = null; }
    if (hud.hoverTip) { hud.hoverTip.remove(); hud.hoverTip = null; }
    if (hud.fakeCursor) { hud.fakeCursor.remove(); hud.fakeCursor = null; }
    if (hud.tipTimer) { hud.tipTimer.cancel(); hud.tipTimer = null; }
    drawPath(hud, null);
    if (hud.ghostOn) { setGhost(hud, 0); hud.ghostOn = false; }
  }
  function showHover(hud, id, o) {
    var m = hud.model, L = hud.layout;
    clearHover(hud);
    var e = null; m.entities.forEach(function (x) { if (x.id === id) e = x; });
    var at = e ? e.at : o.at;
    if (!at) return null;
    var r = hud.cell(at[0], at[1]);
    var isFoe = e && (e.kind === 'creature' || e.kind === 'boss');
    var path = null, steps = 0;
    if (o.path !== false && !(e && e.kind === 'hero')) {
      path = isFoe ? (e.dist > 1 ? findPath(hud, at[0], at[1], true) : []) : findPath(hud, at[0], at[1], false);
      steps = path ? path.length : 0;
    }
    var col = isFoe ? 'var(--danger)' : e && (e.kind === 'npc' || e.kind === 'prop') ? 'var(--info)' : 'var(--success)';
    hud.bracket = bracket(hud, r, col, 10, 2);
    hud.bracket.classList.add('hud-hover');
    hud.layers.overlays.appendChild(hud.bracket);
    if (path && path.length) { drawPath(hud, path); setGhost(hud, steps + (isFoe ? 1 : 0)); hud.ghostOn = true; }
    // the pointer and the hint chip at pointer + (12, 12)
    var px = r.x + (o.px != null ? o.px : 40), py = r.y + (o.py != null ? o.py : 26);
    var txt = o.hint || hintFor(hud, e, steps);
    if (txt && !hud.opts.quiet) {
      hud.hint = h('div.HintChip.hud-hint', { text: txt });
      hud.layers.cursor.appendChild(hud.hint);
      var hw = hud.hint.offsetWidth || 80, hx = px + 12, hy = py + 12;
      if (hx + hw > L.mapW - 2) hx = px - 12 - hw;
      if (hy + 13 > L.H - 2) hy = py - 12 - 13;
      BE.at(hud.hint, hx, hy);
    }
    if (o.cursor !== false && !hud.opts.quiet && (BE.isStatic || o.cursor)) {
      hud.fakeCursor = U.cursor(isFoe ? 'attack' : e ? 'interact' : 'move', px, py);
      hud.layers.cursor.appendChild(hud.fakeCursor);
    }
    if (o.tooltip !== false && e && e.tip && !hud.opts.quiet) {
      var tip = creatureTip(hud, e.id);
      hud.layers.tips.appendChild(tip);
      var avoid = hud.hint ? [BE.rectIn(hud.hint, hud.root)] : [];
      placeWorldTip(hud, tip, e.id, avoid);
      hud.hoverTip = tip;
      if (o.delay) { tip.style.visibility = 'hidden'; hud.tipTimer = BE.after(o.delay, function () { tip.style.visibility = ''; M.pop(tip, tip._side); }); }
    }
    hud.hovered = { id: e ? e.id : null, at: at, side: o.side || (px < r.x + 32 ? -1 : 1) };
    return hud.hovered;
  }

  /* =================================================================== live pointer interaction (the world) */
  function wireLive(hud) {
    var m = hud.model, L = hud.layout, world = hud.layers.world;
    world.style.pointerEvents = 'auto';
    var cur = null;
    function cellOf(ev) {
      var z = BE.stage.scale || 1;
      var b = world.getBoundingClientRect(), x = (ev.clientX - b.left) / z, y = (ev.clientY - b.top) / z;
      return { i: Math.floor((x - L.hx) / CELL), j: Math.floor((y - L.hy) / CELL), x: x, y: y };
    }
    world.addEventListener('pointermove', function (ev) {
      if (m.aim) return;
      var c = cellOf(ev), key = c.i + ',' + c.j;
      if (key === cur) { if (hud.hint) { var hw = hud.hint.offsetWidth; BE.at(hud.hint, Math.min(L.mapW - hw - 2, Math.round(c.x) + 12), Math.min(L.H - 15, Math.round(c.y) + 12)); } return; }
      cur = key;
      var occ = isOccupied(m, c.i, c.j), r = hud.cell(c.i, c.j), side = c.x < r.x + 32 ? -1 : 1;
      if (occ && !inFov(c.i, c.j) && (occ.kind === 'creature' || occ.kind === 'boss')) occ = null;
      if (!m.explored(c.i, c.j)) { clearHover(hud); world.style.cursor = ''; return; }
      // DH: kicks fire when the hovered cell's occupant changes (never the hero); obstacles spring at x0.5 (S5)
      var ent = occ && hud.entities[occ.id];
      if (ent && occ.kind !== 'hero') ent.rig.enter(side);
      var ob = hud.obstacles[key];
      if (ob && !occ) { if (!ob.rig) ob.rig = BE.hover.entity(ob.sprite, { kind: 'obstacle', bind: false }); ob.rig.enter(side); }
      if (occ && occ.kind === 'hero') { clearHover(hud); world.style.cursor = ''; return; }
      if (ob && !occ) {
        clearHover(hud);
        hud.bracket = bracket(hud, r, 'var(--danger)', 10, 2); hud.bracket.classList.add('hud-hover'); hud.layers.overlays.appendChild(hud.bracket);
        hud.hint = h('div.HintChip.hud-hint', { text: 'BLOCKED' }); hud.layers.cursor.appendChild(hud.hint); BE.at(hud.hint, Math.round(c.x) + 12, Math.round(c.y) + 12);
        world.style.cursor = cursorCss('blocked');
        return;
      }
      showHover(hud, occ ? occ.id : null, { at: [c.i, c.j], px: Math.round(c.x - r.x), py: Math.round(c.y - r.y), side: side, delay: 0.40, cursor: false });
      M.pop(hud.bracket, 'center', 2);
      world.style.cursor = cursorCss(occ ? (occ.kind === 'creature' || occ.kind === 'boss' ? 'attack' : 'interact') : 'move');
    });
    world.addEventListener('pointerleave', function () { cur = null; clearHover(hud); world.style.cursor = ''; });
    // HUD tooltips (§15.6 HUD templates) on the corruption bar, the boss tracker and the HP bar; slot captions (H14)
    hudTip(hud, function () { return hud.rows.H1; }, function () { return corruptionTip(hud); }, 'below');
    hudTip(hud, function () { return hud.bossTracker.el; }, function () { return trackerTip(hud); }, 'below');
    hudTip(hud, function () { return hud.rows.H7; }, function () { return hpTip(hud); }, 'left');
    Object.keys(hud.slots).forEach(function (n) {
      var s = hud.slots[n]; if (n === 'wait') return;
      s.addEventListener('pointerenter', function () { if (!m.aim) setCaption(hud, +n); });
      s.addEventListener('pointerleave', function () { if (!m.aim) setCaption(hud, m.hotbarHover || null); });
    });
    // in-view rows and tracker rows: the creature / quest tooltip, left of the sidebar
    (hud.layers.sidebar.querySelectorAll('.hud-iv-row[data-ent]') || []).forEach(function (row) {
      var id = row.getAttribute('data-ent');
      hudTip(hud, function () { return row; }, function () { return creatureTip(hud, id); }, 'left');
    });
  }
  function cursorCss(kind) { var k = Math.min(4, Math.max(1, BE.stage.scale || 1)); var hs = { move: '8 14', attack: '2 2', interact: '6 1', blocked: '8 8' }[kind] || '0 0'; return 'url("assets/skin/cursors/x' + k + '/' + kind + '.png") ' + hs.split(' ').map(function (v) { return v * k; }).join(' ') + ', default'; }
  function hudTip(hud, getEl, build, side) {
    var timer = null, tip = null;
    var el = getEl(); if (!el) return;
    el.addEventListener('pointerenter', function () {
      timer = BE.after(0.40, function () {
        tip = build(); if (!tip) return;
        hud.layers.tips.appendChild(tip);
        U.placeTooltip(tip, BE.rectIn(getEl(), hud.root), side);
      });
    });
    el.addEventListener('pointerleave', function () { if (timer) timer.cancel(); if (tip) tip.remove(); tip = null; });
  }
  function corruptionTip(hud) {
    var m = hud.model, left = m.maxTurns - m.turn, nextStage = m.stage < 6 ? (m.stage * 200 - m.turn) : 0;
    var lines = ['Every accepted action is 1 turn. ' + BE.fmt(left) + ' turns left.'];
    if (m.sid === 'A' && !m.isStart) lines.push(m.S.nextStage);
    else if (nextStage) lines.push('Stage ' + (m.stage + 1) + ' in ' + nextStage + ' turns.');
    lines.push('Warnings at turns 900 and 1,080.', { text: 'Free: windows, the map, your bag, trading at an open stall.', cls: 'MutedLabel' });
    return U.tooltip({ title: 'Corruption ' + m.turn + '/' + m.maxTurns + ' · Stage ' + m.stage + '/6', sections: [lines], w: 232 });
  }
  function trackerTip(hud) {
    var m = hud.model, b = m.boss;
    var lines = [{ text: b.gateLine, cls: 'HuntLabel' }, { text: 'Lair Intel ' + m.lairIntel + '/3' + (m.lairIntel >= 2 ? ': its obelisks are circled on your map.' : '.'), cls: 'HuntLabel' }];
    if (m.lairIntel < 3) lines.push({ text: 'Lair Intel 3 reveals its abilities.', cls: 'MutedLabel' });
    return U.tooltip({ title: b.name, titleColor: 'var(--hunt)', subtitle: 'BOSS · ' + b.biome.toUpperCase() + ' · STANDARD HUNT', sections: [lines],
      footer: 'CLICK: WORLD MAP · RIGHT-CLICK: QUEST LOG' + (m.lairIntel >= 3 ? ' · SHIFT+CLICK: DETAILS' : ''), w: 232 });
  }
  function hpTip(hud) {
    var m = hud.model, lines = ['No natural regeneration: potions, food and fountains restore it.'];
    if (m.threat) lines.push({ text: 'If you wait: ' + (m.boss && m.bossBar ? m.boss.shortName : 'Ogre Brute') + ' ' + m.threat + ' = up to ' + m.threat + '.', cls: 'DangerLabel' });
    return U.tooltip({ title: 'Health ' + m.hp + '/' + m.maxHp, sections: [lines], w: 220 });
  }

  /* =================================================================== motion */
  // the state's entrance on the in-run screen (R replays it): the map-area HUD springs in (tracker rows from the left
  // 0.05 s apart), the boss bar slides in (8-px SNAP), toasts rise (DD), the hovered entity takes its DH kick and the
  // tooltip pops (S11) after the 0.40-s delay; the target card pops beside the aim
  function enterMotion(hud, o) {
    var m = hud.model, t0 = o.delay || 0;
    trackerIn(hud, t0);
    if (hud.maphud.bossBar && !BE.off()) { var bb = BE.body(hud.maphud.bossBar); bb.set('opacity', 0); BE.tween({ from: 0, to: 1, delay: t0, dur: 0.12, update: function (v) { bb.set('opacity', v); } }); bb.spring('bbY', 'y', BE.DD.SNAP).hold(-8); BE.after(t0, function () { bb.get('bbY').setTarget(0, true); }); }
    var ts = hud.maphud.toasts ? Array.prototype.slice.call(hud.maphud.toasts.children) : [];
    ts.forEach(function (el, i) { M.toastIn(el, t0 + 0.15 + 0.12 * i); });
    if (hud.maphud.feature && !BE.off()) { var fb = BE.body(hud.maphud.feature, { pivot: '50% 100%' }); fb.spring('fcY', 'y', BE.DD.SNAP).hold(10); BE.after(t0 + 0.1, function () { fb.get('fcY').setTarget(0, true); }); }
    if (hud.hovered) {
      var e = hud.hovered.id && hud.entities[hud.hovered.id];
      var ht = t0 + 0.25;
      [hud.bracket, hud.hint, hud.fakeCursor].forEach(function (el) { if (el) { el.style.visibility = 'hidden'; BE.after(ht, function () { el.style.visibility = ''; }); } });
      if (hud.bracket) BE.after(ht, function () { M.pop(hud.bracket, 'center', 2); });
      if (hud.hint) BE.after(ht, function () { M.pop(hud.hint, 'center', 2); });
      if (e) BE.after(ht, function () { e.rig.enter(hud.hovered.side || 1); });
      if (hud.hoverTip) { var tip = hud.hoverTip; tip.style.visibility = 'hidden'; BE.after(ht + 0.40, function () { tip.style.visibility = ''; M.pop(tip, tip._side); }); }
      if (hud.pathCv) { var pc = hud.pathCv; pc.style.visibility = 'hidden'; BE.after(ht, function () { pc.style.visibility = ''; }); }
    }
    if (hud.maphud.targetCard) BE.after(t0 + 0.1, function () { M.pop(hud.maphud.targetCard, 'left'); });
    if (hud.aimLabels) hud.aimLabels.forEach(function (lab, i) { BE.after(t0 + 0.05 + 0.04 * i, function () { M.hop(lab); }); });
    if (hud.rangeEl && !BE.off()) { var rb = BE.body(hud.rangeEl); rb.set('opacity', 0); BE.tween({ from: 0, to: 1, delay: t0, dur: 0.12, update: function (v) { rb.set('opacity', v); } }); }
    if (m.hotbarHover && hud.slots[m.hotbarHover] && hud.slots[m.hotbarHover].rig) BE.after(t0 + 0.2, function () { var s = hud.slots[m.hotbarHover]; s.rig.show('hover'); });
  }
  function trackerIn(hud, t0, far) {
    var tr = hud.maphud.tracker; if (!tr || BE.off()) return;
    Array.prototype.slice.call(tr.children).forEach(function (row, i) {
      var b = BE.body(row), x = b.spring('trX', 'x', K.DEFAULT);
      x.hold(far ? -(hud.layout.free.x + 8 + 190) : -8);
      if (!far) { x.setParams(BE.DD.SNAP); }
      row.style.visibility = 'hidden';
      BE.after(t0 + 0.05 * i, function () { row.style.visibility = ''; x.setTarget(0, true); });
    });
  }

  // the low-HP moment (screen 5): the Ogre's crit Slam lands (lunge 44 world px, white flash, DH hit squash, "18!"),
  // the HP bar knocks and its ghost drains, the sidebar jolts (S14), the damage band flashes, the heartbeat begins
  HUD.hitMoment = function (hud, o) {
    o = o || {};
    var m = hud.model, at = o.attacker || 'ogre_brute', A = hud.entities[at], hero = hud.entities.hero, t0 = o.delay || 0.15;
    if (!A || !hero) return;
    var before = m.hpBefore || m.hp + 18, dmg = before - m.hp, L = hud.layout;
    // the HP bar starts full of the old value: a loss ghost holds 0.15 s, drains 0.30 s
    var bar = hud.rows.H7, fill = bar.querySelector('.fill');
    var ghost = h('div.ghost', { style: { '--v': before / m.maxHp } }); bar.insertBefore(ghost, fill);
    fill.style.setProperty('--v', before / m.maxHp);
    var vig = hud.heartbeat; if (vig) vig.style.visibility = 'hidden';
    var dx = hero.rect.x - A.rect.x, dy = hero.rect.y - A.rect.y, dl = Math.hypot(dx, dy) || 1, lx = Math.round(22 * dx / dl), ly = Math.round(22 * dy / dl);
    var ab = BE.body(A.sprite);
    BE.tween({ from: 0, to: 1, delay: t0, dur: 0.06, ease: BE.ease.outQuad, update: function (v) { ab.set('x', lx * v); } });
    BE.tween({ from: 1, to: 0, delay: t0 + 0.06, dur: 0.08, ease: BE.ease.inQuad, update: function (v) { ab.set('x', lx * v); } });
    var hit = t0 + 0.06;
    BE.after(hit, function () {
      fill.style.setProperty('--v', m.hp / m.maxHp);
      hero.sprite.classList.add('hud-flash');
      BE.after(0.08, function () { hero.sprite.classList.remove('hud-flash'); });
      BE.body(hero.sprite).spring('sq', 'sx', K.SQUASH).kick(-40);
      if (dmg >= 0.10 * m.maxHp) hud.jolt();
      M.knock(bar, dmg >= 0.5 * m.maxHp ? 3 : dmg >= 0.25 * m.maxHp ? 2 : 1, 0, 1);
      // the number: a crit "18!" in Jersey 37, `danger`, rises 64 canvas px over 0.70 s (§16.4: crits 64, normal hits 32;
      // hold 0.15, fade 0.25), hop 600
      var num = h('div.hud-num.crit.outline', { text: dmg + '!' }); hud.layers.overlays.appendChild(num);
      var nw = num.offsetWidth || 40, nx = hero.rect.x + 32 - nw / 2, ny = hero.rect.y - 24;
      BE.at(num, Math.round(nx), Math.round(ny));
      var nb = BE.body(num); nb.spring('hop', 'y', BE.DD.HOP).kick(-600);
      BE.tween({ from: 0, to: 1, dur: 0.70, ease: BE.ease.outCubic, update: function (v) { nb.set('y', -64 * v); } });
      BE.tween({ from: 1, to: 0, delay: 0.85, dur: 0.25, update: function (v) { nb.set('opacity', v); }, done: function () { num.remove(); } });
      // the damage band: 3 px on the map area's edge facing the attacker, thinning by dither over 0.25 s
      var band = BE.at(h('div.hud-band'), dx < 0 ? L.mapW - 3 : 0, 0, 3, L.H); hud.layers.fx.appendChild(band);
      BE.tween({ from: 1, to: 0, dur: 0.25, update: function (v) { band.style.opacity = v; }, done: function () { band.remove(); } });
      BE.after(0.15, function () { BE.tween({ from: before / m.maxHp, to: m.hp / m.maxHp, dur: 0.30, update: function (v) { ghost.style.setProperty('--v', v); }, done: function () { ghost.remove(); } }); });
      if (vig) BE.after(0.2, function () { vig.style.visibility = ''; });
    });
  };

  // BE.hud.arrive(hud, {delay, banner: true}): the run-start arrival (§16.12, §3 Opening moment)
  HUD.arrive = function (hud, o) {
    o = o || {};
    var m = hud.model, L = hud.layout, t0 = o.delay || 0, mode = BE.motionMode;
    var cam = hud.layers.cam, cb = BE.body(cam, { pivot: L.ax + 'px ' + L.ay + 'px', round: false });
    // {still: true}: one composite pose for a screenshot (the view at 1.5x, the sidebar 96 px out, the banner and the
    // log line shown; the tracker not yet in), no motion
    if (o.still) {
      cb.set('s', 1 / 1.5);
      BE.body(hud.layers.sidebar).set('x', 96);
      if (o.banner !== false) hud.maphud.banner = makeBanner(hud, [{ text: 'THE HUNT BEGINS', cls: 'MicroBold2xLabel' }, { text: m.boss.name, cls: 'TitleLabel c-hunt' }, { text: BE.fmt(m.maxTurns) + ' turns before the world is lost', cls: 'MutedLabel' }]);
      if (hud.maphud.tracker) hud.maphud.tracker.style.visibility = 'hidden';
      return { duration: 0 };
    }
    // S12 intro zoom: the view opens at 2x the normal area and springs to 1x on 150/10 (scale = 1 / view size)
    var zoom = null;
    if (mode === 'full') {
      zoom = new BE.Spring(K.DEFAULT, { kind: 'value', rest: 1, value: 2 });
      cb.set('s', 0.5);
      BE.after(t0, function () {
        zoom.setTarget(1, true);
        BE.loop(function () { cb.set('s', 1 / zoom.value()); return zoom.isLive; });
      });
      if (!BE.isStatic) {   // the first input snaps it to normal (§4.11); the listener leaves after 1.2 s or with the screen
        var unhook = function () { document.removeEventListener('keydown', snap, true); document.removeEventListener('pointerdown', snap, true); };
        var snap = function () { unhook(); if (!cam.isConnected) return; zoom.snap(1); zoom.target = 1; cb.set('s', 1); };
        document.addEventListener('keydown', snap, true); document.addEventListener('pointerdown', snap, true);
        BE.after(t0 + 1.2, unhook, { scope: BE.globalScope });
      }
    } else if (mode === 'calm') {
      cb.set('s', 0.5);
      BE.tween({ from: 2, to: 1, delay: t0, dur: 0.6, ease: BE.ease.smoothstep, update: function (v) { cb.set('s', 1 / v); } });
    }
    // S13 sidebar slide-in: x snapped +240, target tweened to 0 over 1.2 s QUINT out, the panel follows on 300/1 clamped
    var sp = hud.sidebarSpring, sbb = BE.body(hud.layers.sidebar);
    if (mode === 'full') { sp.hold(240); BE.after(t0, function () { BE.tweenTarget(sp, 240, 0, 1.2, BE.ease.outQuint); }); }
    else if (mode === 'calm') { sbb.set('x', 240); BE.tween({ from: 240, to: 0, delay: t0, dur: 0.3, ease: BE.ease.outQuad, update: function (v) { sbb.set('x', v); } }); }
    // the opening banner (§3: held 2.0 s) and the log line
    var tb = t0 + 0.30;
    if (o.banner !== false) {
      var b = m.boss, lines = [{ text: 'THE HUNT BEGINS', cls: 'MicroBold2xLabel' }, { text: b.name, cls: 'TitleLabel c-hunt' }, { text: BE.fmt(m.maxTurns) + ' turns before the world is lost', cls: 'MutedLabel' }];
      var ban = makeBanner(hud, lines); ban.style.visibility = 'hidden';
      hud.maphud.banner = ban;
      BE.after(tb, function () { ban.style.visibility = ''; M.bannerIn(ban, Array.prototype.slice.call(ban.children)); BE.after(0.2 + 2.0, function () { M.bannerOut(ban, false, function () { ban.remove(); }); }); });
    }
    var logLines = hud.logBody ? Array.prototype.slice.call(hud.logBody.children) : [];
    logLines.forEach(function (el) { el.style.visibility = 'hidden'; BE.after(tb, function () { el.style.visibility = ''; }); });
    // the map-area HUD springs in once the view has settled: tracker rows from the left 0.05 s apart, the minimap pops (S11)
    var th = t0 + 0.55;
    trackerIn(hud, th, true);
    if (hud.minimap) { hud.minimap.style.visibility = 'hidden'; BE.after(t0 + 0.75, function () { hud.minimap.style.visibility = ''; M.pop(hud.minimap, 'center'); }); }
    var ts = hud.maphud.toasts ? Array.prototype.slice.call(hud.maphud.toasts.children) : [];
    ts.forEach(function (el, i) { M.toastIn(el, th + 0.2 + 0.12 * i); });
    return { duration: t0 + 2.9 };
  };
})();
