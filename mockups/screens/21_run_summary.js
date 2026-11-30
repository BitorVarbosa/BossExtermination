/* =====================================================================================================================
   Screen 21 · Run Summary (S12) — GDD §2 S12, §3 Run Summary (every block, in its order), §3 End sequences (the
   headline lines), §12.7-12.8 (per-boss lines), §15.9 row 21, §16.2 S9 S22, §16.10 (confetti), §16.12 (the curtain
   leads in and out; S22 stamps; buttons on 70/6), DD run_summary_screen.gd (cards, CardTitle, FOUND icons + names).
   Layout (960 x 540, the night camp behind at 60 % dim): the Headline band (the result stamp left, the headline
   centred, the big number right: turns to spare for wins), then the blocks on DD CardPanels:
     row 1  THE HUNT (boss and hero portraits, mode, RANDOM / HUNTER'S GAMBLE chips, difficulty, matchup) · THE CLOCK
            (turns, stage, time played, turns rested, the miniature corruption bar with its 6 stage ticks and markers
            for every 5th level, each Lair Intel gain, each structure destroyed, the boss first seen and the ending)
     row 2  THE HERO (level, XP, abilities with locked ones dimmed, gold, attributes, Auto-assign) · COMBAT (kills by
            rank, champions, damage dealt and taken, potions and food, Second Wind) · THE WORLD (regions, explored,
            chests, fountains, quests, Lair Intel and the turn the lair was found, the explored-map thumbnail)
     row 3  THE BOSS (structures, the per-boss line, the fight) · FOUND (up to 12 icons, rarest first, with tooltips)
            · DEATH RECAP (DIED only: the killing blow and the last 3 hits)
     foot   SEED (code, Copy, mode) · Main Menu (Esc) · New Hunt · Hunt Again (Enter)
   Motion: the Hunter's Curtain leads in (the navigator plays it over the ending's last pose; the live flow arrives
   through it) holding the result word, which slams in; then S22: the blocks slam in from 1.6, 0.12 s apart, their
   numbers counting up (the clock bar sweeps and its markers pop, ability icons and FOUND slots pop one by one), the
   result stamp slams last from 2.0 with a 4-px panel shake and dust; a won hunt rains 60 confetti in 2 waves; the
   buttons spring up 60 px on k 70 / c 6. Any key finishes the sequence at once (Enter still hunts again). Hunt
   Again leaves through the curtain (the boss emblem), New Hunt and Main Menu through DH's panel swap.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  if (!BE.tips && !document.querySelector('script[src="js/tooltips.js"]')) {   // the tooltip library (index.html lacks it)
    var s = document.createElement('script'); s.src = 'js/tooltips.js'; s.async = false; document.head.appendChild(s);
  }
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;

  /* ================================================================== the four summaries (illustrative numbers,
     consistent with scenarios A and C and the endings of screens 19-20) */
  var ITEM = {   // found items (§9.4 names: first prefix + base + first suffix; Legendary names undecorated)
    aegis: { name: 'Frostward Aegis', rarity: 'legendary', type: 'Round Shield', slot: 'Left hand', il: 13, art: 'round_shield', model: 'frostward_aegis' },
    mail_ox: { name: 'Guarding Scale Mail of the Ox', rarity: 'epic', type: 'Scale Mail', slot: 'Chest', il: 12, art: 'scale_mail', stats: ['+19 Max Health', '+3 Armor'], props: [['Guarding', '+2 Armor', 'armor'], ['of the Ox', '+4 Vitality', 'vitality'], ['Sturdy', '+5 Max Health', 'max_health']] },
    sword_bear: { name: 'Sharp Sword of the Bear', rarity: 'rare', type: 'Sword', slot: 'Right hand', il: 11, art: 'sword', stats: ['+15 Attack'], props: [['Sharp', '+3 Attack', 'attack'], ['of the Bear', '+3 Strength', 'strength']] },
    keen_bow: { name: 'Keen Short Bow', rarity: 'rare', type: 'Short Bow', slot: 'Right hand', il: 7, art: 'short_bow', model: 'keen_short_bow' },
    cloak_frost: { name: 'Frostproof Cloak of the Ox', rarity: 'rare', type: 'Cloak', slot: 'Cape', il: 10, art: 'cloak', stats: ['+9 Max Health', '+4% Evasion'], props: [['Frostproof', '+20% Cold resistance', null], ['of the Ox', '+3 Vitality', 'vitality']] },
    mail_sturdy: { name: 'Sturdy Scale Mail', rarity: 'uncommon', type: 'Scale Mail', slot: 'Chest', il: 8, art: 'scale_mail', stats: ['+14 Max Health', '+2 Armor'], props: [['Sturdy', '+2 Max Health', 'max_health']] },
    leather_elusive: { name: 'Elusive Leather Armor', rarity: 'uncommon', type: 'Leather Armor', slot: 'Chest', il: 6, art: 'leather_armor', stats: ['+12 Max Health', '+1 Armor', '+3% Evasion'], props: [['Elusive', '+3% Evasion', 'evasion']] },
    hat_mystic: { name: 'Mystic Wizard Hat', rarity: 'uncommon', type: 'Wizard Hat', slot: 'Head', il: 5, art: 'wizard_hat', stats: ['+2 Intelligence', '+3 Max Mana', '+1 Spell Power'], props: [['Mystic', '+1 Spell Power', 'spell_power']] },
    staff_mystic: { name: 'Mystic Magic Staff', rarity: 'uncommon', type: 'Magic Staff', slot: 'Right hand', il: 6, art: 'magic_staff', stats: ['+9 Spell Power', '+2 Intelligence', '+3 Max Mana'], props: [['Mystic', '+1 Spell Power', 'spell_power']] },
    robe_owl: { name: 'Arcane Robe of the Owl', rarity: 'epic', type: 'Robe', slot: 'Chest', il: 9, art: 'robe', stats: ['+8 Max Health', '+4 Intelligence', '+10 Max Mana', '+3 Spell Power'], props: [['Arcane', '+6 Max Mana', 'max_mana'], ['of the Owl', '+3 Intelligence', 'intelligence'], ['of Clarity', '+1 Mana Regen', 'mana_regen']] },
    staff_owl: { name: 'Mystic Magic Staff of the Owl', rarity: 'rare', type: 'Magic Staff', slot: 'Right hand', il: 8, art: 'magic_staff', stats: ['+12 Spell Power', '+3 Intelligence', '+5 Max Mana'], props: [['Mystic', '+2 Spell Power', 'spell_power'], ['of the Owl', '+2 Intelligence', 'intelligence']] },
    hat_clarity: { name: 'Arcane Wizard Hat of Clarity', rarity: 'rare', type: 'Wizard Hat', slot: 'Head', il: 8, art: 'wizard_hat', stats: ['+3 Intelligence', '+5 Max Mana', '+2 Spell Power'], props: [['Arcane', '+4 Max Mana', 'max_mana'], ['of Clarity', '+1 Mana Regen', 'mana_regen']] },
    cloak_elusive: { name: 'Elusive Cloak', rarity: 'uncommon', type: 'Cloak', slot: 'Cape', il: 7, art: 'cloak', stats: ['+6 Max Health', '+3% Evasion'], props: [['Elusive', '+3% Evasion', 'evasion']] },
    cloak_sturdy: { name: 'Sturdy Cloak', rarity: 'uncommon', type: 'Cloak', slot: 'Cape', il: 5, art: 'cloak', stats: ['+6 Max Health', '+3% Evasion'], props: [['Sturdy', '+1 Max Health', 'max_health']] },
    leather_sturdy: { name: 'Sturdy Leather Armor', rarity: 'uncommon', type: 'Leather Armor', slot: 'Chest', il: 7, art: 'leather_armor', stats: ['+12 Max Health', '+1 Armor', '+3% Evasion'], props: [['Sturdy', '+2 Max Health', 'max_health']] },
    robe_wisdom: { name: 'Robe of Wisdom', rarity: 'uncommon', type: 'Robe', slot: 'Chest', il: 5, art: 'robe', stats: ['+6 Max Health', '+2 Intelligence', '+5 Max Mana'], props: [['of Wisdom', '+4 Max Mana', 'max_mana']] },
    shield: { name: 'Round Shield', rarity: 'common', type: 'Round Shield', slot: 'Left hand', il: 6, art: 'round_shield', stats: ['+6 Max Health', '+1 Armor'] },
    sword: { name: 'Sword', rarity: 'common', type: 'Sword', slot: 'Right hand', il: 5, art: 'sword', stats: ['+7 Attack'] },
    bow: { name: 'Short Bow', rarity: 'common', type: 'Short Bow', slot: 'Right hand', il: 4, art: 'short_bow', stats: ['+6 Attack', '+1 Dexterity'] },
    robe: { name: 'Robe', rarity: 'common', type: 'Robe', slot: 'Chest', il: 4, art: 'robe', stats: ['+5 Max Health', '+1 Intelligence', '+3 Max Mana'] },
    leather: { name: 'Leather Armor', rarity: 'common', type: 'Leather Armor', slot: 'Chest', il: 5, art: 'leather_armor', stats: ['+10 Max Health', '+1 Armor', '+2% Evasion'] },
    mail: { name: 'Scale Mail', rarity: 'common', type: 'Scale Mail', slot: 'Chest', il: 6, art: 'scale_mail', stats: ['+11 Max Health', '+2 Armor'] }
  };
  var V = {
    win_a: {
      label: 'Win (A)', scenario: 'A', boss: 'glacius', character: 'warden', expert: false, random: false, gamble: false, auto: true, seed: '7F3A-92C1',
      result: 'victory', head: ['GLACIUS FALLS', 'The thaw begins.'], big: { n: 237, label: ['TURNS', 'TO SPARE'], tone: 'success' },
      matchup: 'hard', back: ['victory', 'victory'],
      clock: { turns: 963, max: 1200, stage: 5, time: '37:12', rested: 46,
        marks: [[131, 'intel'], [239, 'level', 5], [318, 'intel'], [391, 'struct'], [423, 'intel'], [446, 'seen'], [618, 'struct'], [652, 'level', 10], [731, 'struct'], [963, 'end']] },
      hero: { level: 13, xp: 931, learned: ['shield_bash', 'bloodthirst', 'charge', 'second_wind', 'cleave'], locked: [], earned: 712, spent: 559,
        attrs: { str: 17, dex: 10, int: 5, wil: 5, vit: 17 }, focus: 'Bulwark' },
      combat: { kills: [7, 46, 9], champions: 'Grishna the Thorned', dealt: 9486, taken: 2214, potions: 6, food: 9, secondWind: 'Saved you once' },
      world: { regions: 9, explored: 38, chests: 13, fountains: 7, quests: 4, intel: 3, lair: 423,
        map: { lair: [75, 21], lairFound: true, you: [73, 23], camp: [48, 48], sector: -45,
          path: [[48, 48], [40, 56], [33, 63], [44, 67], [57, 59], [62, 46], [64, 30], [70, 20], [74, 22]],
          structs: [[62, 15, 'gone'], [82, 33, 'gone'], [68, 9, 'gone']], circles: [] } },
      bossRows: [['Frost Obelisks shattered', '3/3', 'success'], ['Guard reached', '7 (stage 5)'], ['Rounds fought', 22, null, 'n'], ['Damage dealt to Glacius', 484, null, 'n']],
      fight: { text: 'Slain on turn 963', tone: 'success' },
      found: ['aegis', 'mail_ox', 'sword_bear', 'keen_bow', 'cloak_frost', 'mail_sturdy', 'leather_elusive', 'hat_mystic', 'shield', 'sword', 'bow', 'robe'],
      emblemLine: 'GLACIUS FALLS · 237 TURNS TO SPARE', confetti: true
    },
    corrupted_c: {
      label: 'CORRUPTED loss (C)', scenario: 'C', boss: 'morvath', character: 'pyromancer', expert: false, random: false, gamble: false, auto: true, seed: '0C9E-55A2',
      result: 'corrupted', head: ['THE WORLD IS CORRUPTED', null, 'Too late! The world is already lost.'], big: { n: 1200, label: ['OF 1,200', 'TURNS SPENT'], tone: 'danger', fmt: 'n' },
      matchup: 'recommended', back: ['defeat', 'corrupted'],
      clock: { turns: 1200, max: 1200, stage: 6, time: '41:37', rested: 341,
        marks: [[188, 'intel'], [351, 'level', 5], [402, 'intel'], [690, 'intel'], [840, 'struct'], [1032, 'seen'], [1200, 'end']] },
      hero: { level: 9, xp: 543, learned: ['throw_flame', 'kindling', 'fireball', 'blink', 'ember_skin'], locked: ['flame_wall', 'fire_storm'], earned: 538, spent: 374,
        attrs: { str: 5, dex: 5, int: 23, wil: 10, vit: 6 }, focus: 'Inferno' },
      combat: { kills: [9, 58, 4], champions: 'None', dealt: 7940, taken: 1733, potions: 8, food: 3, secondWind: '—' },
      world: { regions: 10, explored: 47, chests: 16, fountains: 9, quests: 5, intel: 3, lair: 690,
        map: { lair: [21, 75], lairFound: true, you: [33, 70], camp: [48, 48], sector: 135,
          path: [[48, 48], [58, 40], [67, 51], [61, 64], [49, 71], [40, 62], [30, 57], [23, 66], [20, 73], [28, 80], [34, 71]],
          structs: [[30, 85, 'gone'], [12, 64, 'up'], [24, 60, 'up']], circles: [] } },
      bossRows: [['Cursed Graveyards destroyed', '1/3', 'danger'], ['Undead risen · slain', '236 · 97'], ['Rounds fought', 9, null, 'n'], ['Damage dealt to Morvath', 212, null, 'n']],
      fight: { text: 'Morvath\'s HP left', hp: 755, max: 967 },
      found: ['robe_owl', 'staff_owl', 'hat_clarity', 'cloak_elusive', 'leather_sturdy', 'sword', 'shield', 'mail', 'bow'],
      emblemLine: 'THE WORLD IS CORRUPTED'
    },
    died: {
      label: 'DIED with the death recap (Random)', scenario: 'C', boss: 'morvath', character: 'pyromancer', expert: false, random: true, gamble: true, auto: true, seed: '5D21-C0B8',
      result: 'died', head: ['YOU DIED', 'Slain by a Skeleton Spearman\'s Thrust on turn 612.'], big: { n: 612, label: ['OF 1,200', 'TURNS SPENT'], tone: 'muted', fmt: 'n' },
      matchup: null, back: ['defeat', 'died'],
      clock: { turns: 612, max: 1200, stage: 4, time: '21:48', rested: 118,
        marks: [[196, 'intel'], [368, 'level', 5], [455, 'intel'], [612, 'end']] },
      hero: { level: 7, xp: 389, learned: ['throw_flame', 'kindling', 'fireball', 'blink'], locked: ['ember_skin', 'flame_wall', 'fire_storm'], earned: 301, spent: 205,
        attrs: { str: 5, dex: 5, int: 20, wil: 9, vit: 6 }, focus: 'Inferno' },
      combat: { kills: [3, 31, 1], champions: 'None', dealt: 3302, taken: 941, potions: 4, food: 2, secondWind: '—' },
      world: { regions: 7, explored: 29, chests: 9, fountains: 4, quests: 2, intel: 2, lair: null,
        map: { lair: null, you: [31, 69], camp: [48, 48], sector: 135,
          path: [[48, 48], [57, 56], [47, 64], [37, 66], [31, 69]],
          structs: [], circles: [[22, 74, 9]] } },
      bossRows: [['Cursed Graveyards destroyed', '0/3', 'danger'], ['Undead risen · slain', '104 · 38']],
      fight: { text: 'Lair never found', tone: 'muted' },
      found: ['staff_mystic', 'robe_wisdom', 'cloak_sturdy', 'sword', 'bow', 'leather'],
      recap: { blow: ['Skeleton Spearman', 'Thrust', '14 (crit)'], hits: [['Shadow Wraith', 'Draining Touch', '10'], ['Zombie', 'Rend', '11'], ['Skeleton Spearman', 'Thrust', '9']],
        where: 'You died on turn 612 in the Necropolis.' },
      emblemLine: 'SLAIN ON TURN 612'
    },
    abandoned_a: {
      label: 'ABANDONED (A, turn 412)', scenario: 'A', boss: 'glacius', character: 'warden', expert: false, random: false, gamble: false, auto: true, seed: '7F3A-92C1',
      result: 'abandoned', head: ['HUNT ABANDONED', 'Glacius, the Rimeback · Standard Hunt · turn 412'], big: { n: 412, label: ['OF 1,200', 'TURNS SPENT'], tone: 'muted', fmt: 'n' },
      matchup: 'hard', back: ['pause', 'abandon_hold'],
      clock: { turns: 412, max: 1200, stage: 3, time: '14:05', rested: 22,
        marks: [[131, 'intel'], [239, 'level', 5], [318, 'intel'], [391, 'struct'], [412, 'end']] },
      hero: { level: 7, xp: 403, learned: ['shield_bash', 'bloodthirst', 'charge'], locked: ['second_wind', 'cleave'], earned: 284, spent: 147,
        attrs: { str: 12, dex: 7, int: 5, wil: 5, vit: 13 }, focus: 'Bulwark' },   // §6.8's 5-level Bulwark cycle at L7
      combat: { kills: [3, 22, 3], champions: 'None', dealt: 2960, taken: 812, potions: 3, food: 5, secondWind: 'Not learned' },
      world: { regions: 6, explored: 21, chests: 6, fountains: 3, quests: 1, intel: 2, lair: null,
        map: { lair: null, you: [58, 45], camp: [48, 48], sector: -45,
          path: [[48, 48], [40, 56], [44, 66], [56, 58], [61, 40], [63, 22], [61, 31], [58, 45]],
          structs: [[62, 15, 'gone']], circles: [[82, 33, 6], [68, 9, 6]] } },
      bossRows: [['Frost Obelisks shattered', '1/3', 'danger'], ['Guard reached', '5 (stage 3)']],
      fight: { text: 'Lair never found', tone: 'muted' },
      found: ['keen_bow', 'cloak_sturdy', 'leather', 'sword', 'shield', 'robe'],
      emblemLine: 'GLACIUS, THE RIMEBACK · TURN 412'
    }
  };
  // the result stamp (§16.12: VICTORY, DIED, CORRUPTED, ABANDONED) and the headline's colour
  var RESULT = {
    victory: { word: 'VICTORY', color: function () { return 'var(--gold)'; }, head: 'var(--hunt)', cls: 'rs-r-victory' },
    corrupted: { word: 'CORRUPTED', color: function (b) { return b.color; }, head: 'var(--hunt)', cls: 'rs-r-corrupted' },
    died: { word: 'DIED', color: function () { return 'var(--danger)'; }, head: 'var(--danger)', cls: 'rs-r-died', emblem: 'YOU DIED' },
    abandoned: { word: 'ABANDONED', color: function () { return 'var(--text-muted)'; }, head: 'var(--text-muted)', cls: 'rs-r-abandoned', emblem: 'HUNT ABANDONED' }
  };
  var STATS = [['str', 'STR', 'strength', '--st-str'], ['dex', 'DEX', 'dexterity', '--st-dex'], ['int', 'INT', 'intellect', '--st-int'], ['wil', 'WIL', 'willpower', '--st-wil'], ['vit', 'VIT', 'vitality', '--st-vit']];
  var SKULL = { 1: 'var(--gap-easy)', 2: 'var(--gap-even)', 3: 'var(--gap-deadly)' };

  /* ================================================================== the live flow's own hunt */
  // The live flow keeps the player's picks (BE.session: boss, hero, mode, Random, Auto-assign). A summary state whose
  // hunt is not the session's is redrawn for it: the boss's and hero's own lines (headline, matchup, abilities by level,
  // attributes by §6.8's allocator, focus, the per-boss rows) at the moment the run ended. That moment is the live run's
  // (BE.liveRun: §15.9's scenario turn and level, else turn 0 at the camp) or the ending's own (BE.session.ending, set by
  // screens 19-20 when they draw the player's run); the variant's other numbers scale with it (illustrative).
  var ATTR_NAME = { Strength: 'str', Dexterity: 'dex', Intelligence: 'int', Willpower: 'wil', Vitality: 'vit' };
  function attrsAt(ch, level) {   // §6.8's allocator (DD PointAllocator.next_attribute) at `level`, plus the kit's grants
    var share = {}, order = ['str', 'dex', 'int', 'wil', 'vit'], alloc = {}, total = 0, main = null;
    String(ch.focus.text).split(' : ').forEach(function (p) { var q = p.split(' '); share[q[0].toLowerCase()] = +q[1]; });
    order.forEach(function (k) { alloc[k] = 0; total += Math.max(0, share[k] || 0); if (main == null || (share[k] || 0) > (share[main] || 0)) main = k; });
    for (var n = 0; n < 2 * (level - 1); n++) {
      var spent = 1, best = null, bestD = 0;
      order.forEach(function (k) { spent += alloc[k]; });
      [main].concat(order).forEach(function (k) { var d = Math.max(0, share[k] || 0) * spent - alloc[k] * total; if (best == null || d > bestD) { best = k; bestD = d; } });
      alloc[best]++;
    }
    var a = {};
    order.forEach(function (k) { a[k] = ch.attributes[k] + alloc[k]; });
    ch.kit.worn.forEach(function (id) { ((D.items[id] || {}).lines || []).forEach(function (ln) { var m = /^\+(\d+) (\w+)$/.exec(ln); if (m && ATTR_NAME[m[2]]) a[ATTR_NAME[m[2]]] += +m[1]; }); });
    return a;
  }
  function xpTo(level) { var n = 0; for (var l = 1; l < level; l++) n += D.xpToNext[l] || 0; return n; }
  function clockTime(t, f) { var p = String(t).split(':'), s = Math.round((+p[0] * 60 + +p[1]) * f); return Math.floor(s / 60) + ':' + ('0' + (s % 60)).slice(-2); }
  function runMoment() {
    var run = BE.liveRun ? BE.liveRun() : {}, sc = run.scenario ? D.scenarios[run.scenario] : null;
    return sc ? { run: run, turn: sc.turn, level: sc.level, xp: sc.xp, stage: sc.stage, maxTurns: sc.maxTurns, intel: sc.lairIntel, seed: sc.seed, region: sc.region.name, greed: sc.greed }
      : { run: run, turn: 0, level: 1, xp: 0, stage: 1, maxTurns: run.expert ? 2400 : 1200, intel: 0, seed: run.seed, region: 'The Heartland' };
  }
  function liveVariant(v) {
    var s = BE.session || {};
    if (!s.boss || !s.character || !D.bosses[s.boss] || !D.characters[s.character]) return v;
    var e = s.ending && s.ending.result === v.result ? s.ending : null;
    var o = {}, k;
    for (k in v) o[k] = v[k];
    o.random = !!s.random; o.gamble = !!s.random; o.auto = s.auto !== false;
    // the session's own hunt, drawn by screens 19-20 or Pause as this variant: only the Random chips follow the session
    if (!e && s.boss === v.boss && s.character === v.character && !!s.expert === !!v.expert && (v.result !== 'abandoned' || (BE.liveRun && BE.liveRun().scenario === v.scenario))) return o;
    var M0 = runMoment(), b = D.bosses[s.boss], ch = D.characters[s.character];
    // the clock ends at the run's turn (CORRUPTED: at the hunt's length); the hunt's progress (kills, finds, structures,
    // markers) is the run's own turn's share of the variant's
    var max = M0.maxTurns, turn = v.result === 'corrupted' ? max : M0.turn, level = M0.level, stage = v.result === 'corrupted' ? 6 : M0.stage;
    var f = v.clock.turns ? Math.min(1, M0.turn / v.clock.turns) : 0;
    var sc = function (n) { return Math.round(n * f); };
    o.boss = s.boss; o.character = s.character; o.expert = !!s.expert; o.scenario = M0.run.scenario || null; o.seed = M0.seed || v.seed;
    o.matchup = b.hardMatchup && b.hardMatchup.character === s.character ? 'hard' : (b.recommended || []).some(function (r) { return r.character === s.character; }) ? 'recommended' : null;
    var mode = o.expert ? 'Expert' : 'Standard';
    if (v.result === 'victory') { o.head = [b.victoryBanner[0], b.victoryBanner[1]]; o.big = { n: max - turn, label: ['TURNS', 'TO SPARE'], tone: 'success' }; o.emblemLine = b.victoryBanner[0] + ' · ' + BE.fmt(max - turn) + ' TURNS TO SPARE'; }
    else if (v.result === 'corrupted') { o.big = { n: max, label: ['OF ' + BE.fmt(max), 'TURNS SPENT'], tone: 'danger', fmt: 'n' }; }
    else if (v.result === 'died') { o.head = ['YOU DIED', (e && e.cause) || 'Slain on turn ' + turn + '.']; o.big = { n: turn, label: ['OF ' + BE.fmt(max), 'TURNS SPENT'], tone: 'muted', fmt: 'n' }; o.emblemLine = 'SLAIN ON TURN ' + turn; }
    else { o.head = ['HUNT ABANDONED', b.name + ' · ' + mode + ' Hunt · turn ' + turn]; o.big = { n: turn, label: ['OF ' + BE.fmt(max), 'TURNS SPENT'], tone: 'muted', fmt: 'n' }; o.emblemLine = b.name.toUpperCase() + ' · TURN ' + turn; }
    var structs = b.id === 'pyraxis' ? 0 : (o.expert ? 4 : 3);
    o.clock = { turns: turn, max: max, stage: stage, time: clockTime(v.clock.time, f), rested: sc(v.clock.rested),
      marks: v.clock.marks.filter(function (mk) { return mk[1] !== 'end' && mk[0] < M0.turn && (mk[1] !== 'struct' || structs); }).concat([[turn, 'end']]) };
    var learned = [], locked = [];
    ch.abilities.forEach(function (a) { (a.level <= level ? learned : locked).push(a.id); });
    o.hero = { level: level, xp: xpTo(level) + (M0.xp || 0), learned: learned, locked: locked, earned: sc(v.hero.earned), spent: sc(v.hero.spent), attrs: attrsAt(ch, level), focus: ch.focus.name };
    var sw = ch.id !== 'warden' ? '—' : level < 8 ? 'Not learned' : v.combat.secondWind;
    o.combat = { kills: v.combat.kills.map(sc), champions: f >= 0.9 ? v.combat.champions : 'None', dealt: sc(v.combat.dealt), taken: sc(v.combat.taken), potions: sc(v.combat.potions), food: sc(v.combat.food), secondWind: sw };
    var lair = v.world.lair && v.world.lair <= M0.turn ? v.world.lair : null, map = {};
    for (k in v.world.map) map[k] = v.world.map[k];
    if (!lair) map.lair = null;
    o.world = { regions: sc(v.world.regions), explored: Math.max(1, sc(v.world.explored)), chests: sc(v.world.chests), fountains: sc(v.world.fountains), quests: sc(v.world.quests),
      intel: M0.intel, lair: lair, map: map };
    // THE BOSS: the boss's own rows (§3, §12): its structures or Greed, then the fight
    var done = v.result === 'victory' ? structs : sc(Math.min(structs, 2)), tone = done >= structs && structs ? 'success' : 'danger';
    var rows = { glacius: [['Frost Obelisks shattered', done + '/' + structs, tone], ['Guard reached', (3 + Math.min(5, stage - 1)) + ' (stage ' + stage + ')']],
      morvath: [['Cursed Graveyards destroyed', done + '/' + structs, tone], ['Undead risen · slain', sc(236) + ' · ' + sc(97)]],
      pyraxis: [['Greed reached', String(M0.greed != null ? M0.greed : sc(16))], ['Raids survived', String(sc(2))]],
      gleaming: [['Anchor Eyes destroyed', done + '/' + structs, tone], ['Tendrils cut', String(sc(9))]] }[b.id];
    if (v.result === 'victory') rows = rows.concat([['Rounds fought', 22, null, 'n'], ['Damage dealt to ' + b.shortName, b.maxHp, null, 'n']]);
    o.bossRows = rows;
    o.fight = v.result === 'victory' ? { text: 'Slain on turn ' + turn, tone: 'success' } : v.result === 'corrupted' && lair ? { text: b.shortName + '\'s HP left', hp: Math.round(b.maxHp * 0.78), max: b.maxHp }
      : { text: lair ? 'Never fought' : 'Lair never found', tone: 'muted' };
    o.found = v.found.slice(0, Math.round(v.found.length * f));
    // DEATH RECAP: the killing blow and the hits before it as the ending recorded them (no foe in view: no recap card)
    if (v.recap) o.recap = e && e.blow ? { blow: e.blow, hits: e.hits || [], where: 'You died on turn ' + turn + ' in ' + M0.region + '.' } : null;
    return o;
  }

  /* ================================================================== helpers */
  function rgbOf(hex) { hex = String(hex).replace('#', ''); return [parseInt(hex.substr(0, 2), 16), parseInt(hex.substr(2, 2), 16), parseInt(hex.substr(4, 2), 16)]; }
  function sched(scope) {
    function wrap(fn) { return function () { var a = arguments; return BE.withScope(scope, function () { return fn.apply(null, a); }); }; }
    return {
      at: function (t, fn) { return BE.after(t, wrap(fn), { scope: scope }); },
      tween: function (o) { o.scope = scope; if (o.update) o.update = wrap(o.update); if (o.done) o.done = wrap(o.done); return BE.tween(o); },
      loop: function (fn) { return BE.loop(fn, { scope: scope }); }
    };
  }
  var FMT = {
    n: function (v) { return BE.fmt(v); },
    pct: function (v) { return Math.round(v) + '%'; }
  };
  // a value that counts up when its block lands: el._count = {to, fmt}
  function counted(el, to, fmt) { el._count = { to: to, fmt: typeof fmt === 'function' ? fmt : FMT[fmt || 'n'] }; el.textContent = el._count.fmt(to); return el; }
  function card(cls, x, y, w, hh, title, right) {
    var el = BE.at(h('div.CardPanel.rs-card.' + cls), x, y, w, hh);
    el.appendChild(BE.at(h('div.CardTitle', { text: title }), 8, 6));
    if (right) { var r = h('div.MicroDimLabel.rs-card-right', right.nodeType ? null : { text: right }); if (right.nodeType) r.appendChild(right); el.appendChild(r); }
    return el;
  }
  // a label / value row of a card (DD's THE RUN rows: MutedLabel left, BodyLabel value right-aligned)
  function row(parent, x, y, w, label, value, o) {
    o = o || {};
    var lab = BE.at(h('div.MutedLabel.rs-lab', { text: label }), x, y, w);
    var val = BE.at(h('div.BodyLabel.rs-val' + (o.cls ? '.' + o.cls : '')), x, y, w);
    if (value && value.nodeType) val.appendChild(value);
    else if (o.count != null) counted(val, o.count, o.fmt);
    else val.textContent = value == null ? '' : String(value);
    if (o.tone) val.style.color = 'var(--' + o.tone + ')';
    parent.appendChild(lab); parent.appendChild(val);
    return val;
  }
  function skulls(n) {
    var r = h('span.rs-skulls');
    for (var i = 1; i <= 3; i++) r.appendChild(U.glyph('skull', i <= n ? SKULL[n] : 'var(--border-hi)'));
    return r;
  }
  function tip(owner, make, placement) {
    if (BE.tips && BE.tips.attach) return BE.tips.attach(owner, make, { placement: placement || 'menu' });
    return null;
  }
  function itemModel(id, heroLevel) {
    var it = ITEM[id];
    if (it.model && BE.tips && BE.tips.model) {
      var m = BE.tips.model(it.model, { heroLevel: heroLevel, context: 'summary', footer: null, sells: null, compareTo: null, ifEquipped: null, requires: null });
      if (m) return m;
    }
    return { kind: 'item', name: it.name, rarity: it.rarity, type: it.type, slot: it.slot, itemLevel: it.il, art: it.art,
      stats: (it.stats || []).slice(), properties: (it.props || []).map(function (p) { return { name: p[0], text: p[1], stat: p[2] || undefined }; }),
      context: 'summary', footer: null };
  }

  /* ================================================================== the world-map thumbnail (96 x 96 cells, 1 px each) */
  var GROUND = { heartland: '#6F8A3E', woods: '#4E6634', highlands: '#857762', necropolis: '#57535F', frozen: '#9AAEBD', ember: '#423838', water: '#3F7396' };
  function hash2(i, j, s) { var x = Math.imul((i | 0) ^ 0x27d4eb2d, 0x165667b1) ^ Math.imul((j | 0) + 0x3c6ef372, 0x27d4eb2f) ^ Math.imul((s | 0) + 0x61c88647, 0x85ebca6b); x ^= x >>> 15; x = Math.imul(x, 0x2c1b3c6d); x ^= x >>> 13; return (x >>> 0) / 4294967296; }
  function vnoise(x, y, s) { var x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
    var a = hash2(x0, y0, s), b = hash2(x0 + 1, y0, s), c = hash2(x0, y0 + 1, s), d = hash2(x0 + 1, y0 + 1, s); return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy; }
  function islandModel(v) {
    var mp = v.world.map, s = BE.hash(v.seed) & 0xffff, N = 96, cells = [], exclusive = v.boss === 'glacius' ? 'frozen' : v.boss === 'morvath' ? 'necropolis' : 'ember';
    function segDist(px, py) { var best = 1e9, P = mp.path; for (var k = 0; k < P.length - 1; k++) { var ax = P[k][0], ay = P[k][1], bx = P[k + 1][0], by = P[k + 1][1], dx = bx - ax, dy = by - ay, L2 = dx * dx + dy * dy || 1, t = Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / L2)); var qx = ax + dx * t - px, qy = ay + dy * t - py; best = Math.min(best, Math.sqrt(qx * qx + qy * qy)); } return best; }
    for (var y = 0; y < N; y++) for (var x = 0; x < N; x++) {
      var dx = x + 0.5 - 48, dy = y + 0.5 - 48, r = Math.sqrt(dx * dx + dy * dy), ang = Math.atan2(dy, dx) * 180 / Math.PI;
      var coast = 43 + 4 * (vnoise(Math.cos(ang * Math.PI / 180) * 3 + 9, Math.sin(ang * Math.PI / 180) * 3 + 9, s) - 0.5) * 2;
      if (r > coast) { cells.push(null); continue; }
      var rn = r + 3 * (vnoise(x / 6, y / 6, s + 3) - 0.5), biome;
      var da = Math.abs(((ang - mp.sector + 540) % 360) - 180);
      if (rn < 6) biome = 'heartland';
      else if (rn < 18) biome = vnoise(x / 9, y / 9, s + 5) < 0.55 ? 'woods' : 'heartland';
      else if (rn < 31) biome = vnoise(x / 10, y / 10, s + 7) < 0.5 ? 'highlands' : 'woods';
      else biome = da < 42 ? exclusive : (vnoise(x / 12, y / 12, s + 9) < 0.5 ? 'highlands' : (exclusive === 'ember' ? 'woods' : 'ember'));
      if (vnoise(x / 5, y / 5, s + 11) > 0.86 && rn > 8) biome = 'water';
      var ex = segDist(x + 0.5, y + 0.5) <= 5.2 + 2.4 * (vnoise(x / 3, y / 3, s + 13) - 0.5) || r < 7;
      cells.push({ biome: biome, explored: ex, d: Math.hypot(x - mp.you[0], y - mp.you[1]) });
    }
    return cells;
  }
  // draws the thumbnail; `reveal` (0..1) unrolls the explored land from the hero's final cell (DD map unroll, Bayer)
  var BAY = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function drawIsland(c, v, cells, reveal) {
    var g = c.getContext('2d'), N = 96, img = g.createImageData(N, N), px = img.data, mp = v.world.map, hunt = rgbOf(D.bosses[v.boss].color);
    var R = reveal == null ? 1e9 : reveal * 120;
    for (var i = 0; i < N * N; i++) {
      var cell = cells[i], o = i * 4, x = i % N, y = Math.floor(i / N), col;
      if (!cell) col = [20, 17, 25];
      else if (!cell.explored) col = [43, 39, 51];
      else {
        var lit = cell.d + (BAY[(y & 3) * 4 + (x & 3)] / 16) * 6 < R;
        col = lit ? rgbOf(GROUND[cell.biome]) : [43, 39, 51];
        if (lit && ((x * 7 + y * 13) % 11 === 0)) col = col.map(function (q) { return Math.max(0, q - 14); });
      }
      px[o] = col[0]; px[o + 1] = col[1]; px[o + 2] = col[2]; px[o + 3] = 255;
    }
    g.putImageData(img, 0, 0);
    if (reveal != null && reveal < 1) return;
    function sq(x, y, w, col) { g.fillStyle = col; g.fillRect(x, y, w, w); }
    // Intel circles (rings in the boss colour), structures (standing: boss colour; destroyed: rubble), the camp
    mp.circles.forEach(function (ci) { g.fillStyle = 'rgb(' + hunt.join(',') + ')'; for (var a = 0; a < 360; a += 4) g.fillRect(Math.round(ci[0] + Math.cos(a * Math.PI / 180) * ci[2]), Math.round(ci[1] + Math.sin(a * Math.PI / 180) * ci[2]), 1, 1); });
    mp.structs.forEach(function (st) {
      if (st[2] === 'gone') { g.fillStyle = '#6E665F'; g.fillRect(st[0] - 1, st[1], 3, 1); g.fillRect(st[0], st[1] - 1, 1, 3); }
      else { sq(st[0] - 2, st[1] - 2, 5, '#07060A'); sq(st[0] - 1, st[1] - 1, 3, 'rgb(' + hunt.join(',') + ')'); }
    });
    sq(mp.camp[0] - 1, mp.camp[1] - 1, 3, '#F2C14E');
    // the lair: a 5 x 5 ring in the boss colour with its centre
    if (mp.lair) { var lx = mp.lair[0], ly = mp.lair[1]; g.fillStyle = '#07060A'; g.fillRect(lx - 3, ly - 3, 7, 7); g.fillStyle = 'rgb(' + hunt.join(',') + ')'; g.fillRect(lx - 2, ly - 2, 5, 5); g.fillStyle = '#07060A'; g.fillRect(lx - 1, ly - 1, 3, 3); g.fillStyle = 'rgb(' + hunt.join(',') + ')'; g.fillRect(lx, ly, 1, 1); }
    // the final position: 3 x 3 white with a 1-px accent outline
    var yx = mp.you[0], yy = mp.you[1]; sq(yx - 2, yy - 2, 5, '#F2C14E'); sq(yx - 1, yy - 1, 3, '#FFFFFF');
  }

  /* ================================================================== particles (confetti, dust) */
  function confetti(S, layer, W, H) {
    var c = BE.at(h('canvas.rs-confetti', { width: W, height: H }), 0, 0, W, H); layer.appendChild(c);
    var g = c.getContext('2d'), list = [], running = false;
    function run() {
      if (running) return; running = true;
      S.loop(function (dt) {
        g.clearRect(0, 0, W, H);
        var alive = 0, now = BE.clock.t;
        list.forEach(function (p) {
          if (p.dead) return;
          alive++;
          if (now < p.born) return;
          p.age += dt; if (p.age >= p.life || p.y > H + 8) { p.dead = true; return; }
          p.vy += 700 * dt; var d = Math.pow(0.45, dt); p.vx *= d; p.vy = p.vy * Math.pow(0.8, dt);
          p.x += (p.vx + 18 * Math.sin(p.age * 6 + p.ph)) * dt; p.y += p.vy * dt;
          var k = p.age / p.life, a = k > 0.8 ? 1 - (k - 0.8) / 0.2 : 1, flip = Math.abs(Math.sin(p.age * 11 + p.ph));
          var w = p.w, hh = Math.max(1, Math.round(4 * flip)), x = Math.round(p.x), y = Math.round(p.y);
          g.globalAlpha = a * 0.6; g.fillStyle = '#07060A'; g.fillRect(x, y + 1, w, hh);
          g.globalAlpha = a; g.fillStyle = p.col; g.fillRect(x, y, w, hh);
        });
        g.globalAlpha = 1;
        if (!alive) { running = false; list = []; return false; }
      });
    }
    return {
      wave: function (cols, n, y) {
        var pts = 4;
        for (var i = 0; i < n; i++) {
          var k = i % pts, x = W * (0.14 + 0.24 * k) + BE.randRange(-40, 40);
          list.push({ x: x, y: y, vx: BE.randRange(-130, 130), vy: -BE.randRange(220, 380), age: 0, life: BE.randRange(1.8, 2.6), w: BE.pick([2, 3, 3, 4]),
            col: cols[i % cols.length], ph: BE.rand() * 6.28, born: BE.clock.t });
        }
        run();
      }
    };
  }
  function dust(S, parent, el) {
    if (BE.off()) return;
    var foot = el.offsetTop + el.offsetHeight - 2, x0 = el.offsetLeft;
    [0.15, 0.5, 0.85].forEach(function (k, i) {
      for (var j = 0; j < 3; j++) {
        var px = BE.at(h('div.rs-dust'), Math.round(x0 + el.offsetWidth * k + (j - 1) * 3), foot, 2, 2);
        parent.appendChild(px);
        var pb = BE.body(px), dx = (j - 1) * BE.randRange(2, 6), dy = -BE.randRange(3, 8);
        S.tween({ from: 0, to: 1, dur: 0.35 + 0.05 * i, ease: BE.ease.outQuad, update: function (u) { pb.set('x', Math.round(dx * u)); pb.set('y', Math.round(dy * u)); pb.set('opacity', 1 - u); }, done: (function (e) { return function () { e.remove(); }; })(px) });
      }
    });
  }

  /* ================================================================== build */
  function build(id) {
    return function (root, ctx) {
      var v = ctx.live ? liveVariant(V[id]) : V[id], b = D.bosses[v.boss], ch = D.characters[v.character], R = RESULT[v.result];
      root.classList.add('rs-screen', b.hunt, R.cls);
      var panel = BE.at(h('div.rs-panel'), 0, 0, ctx.W, ctx.H);
      root.appendChild(panel);
      var blocks = [], S = sched(BE.scope), parts = {};

      /* ---- the Headline: the result stamp (left), the headline (centre), the big number (right) ---- */
      var head = BE.at(h('div.rs-head'), 0, 0, ctx.W, 100);
      var title = BE.at(h('div.DisplayLabel.rs-title', { text: v.head[0], style: { color: R.head } }), 0, 4, ctx.W);
      head.appendChild(title);
      var subY = 64;
      var sub1 = v.result === 'corrupted' ? b.lossLine : v.head[1];
      if (sub1) { head.appendChild(BE.at(h('div.BodyLabel.rs-sub', { text: sub1 }), 0, subY, ctx.W)); subY += 15; }
      if (v.head[2]) head.appendChild(BE.at(h('div.BodyLabel.rs-sub.rs-sub2', { text: v.head[2] }), 0, subY, ctx.W));
      var bigN = counted(h('span.rs-big-n.rs-' + v.big.tone), v.big.n, v.big.fmt || 'n');
      var big = BE.at(h('div.rs-big', bigN, h('span.rs-big-l', h('span.MicroBoldLabel', { text: v.big.label[0] }), h('span.MicroBoldLabel', { text: v.big.label[1] }))), null, 22);
      big.style.right = '24px';
      head.appendChild(big);
      panel.appendChild(head);
      blocks.push(head);
      var stampWord = h('span.rs-stamp-word', { text: R.word, style: { color: R.color(b) } });
      var stamp = BE.at(h('div.rs-stamp', stampWord), 24, 24);
      stamp.style.setProperty('--stamp', R.color(b));
      panel.appendChild(stamp);

      /* ---- THE HUNT ---- */
      var hunt = card('rs-hunt', 16, 104, 456, 108, 'The hunt');
      var bw = BE.at(h('div.InsetPanel.rs-well'), 8, 20, 66, 66); bw.appendChild(BE.art(b.art, { size: 64, label: b.shortName })); hunt.appendChild(bw);
      hunt.appendChild(BE.at(h('div.HeadingLabel.rs-name', { text: b.id === 'gleaming' ? 'The Gleaming One' : b.shortName, style: { color: 'var(--hunt)' } }), 82, 20));
      hunt.appendChild(BE.at(h('div.MicroLabel', { text: b.title || b.biome }), 82, 42));
      hunt.appendChild(BE.at(h('div.rs-chips', U.chip(b.style, { kind: 'tint', color: 'var(--hunt)' }), U.chip('Lv ' + (v.expert ? b.levelExpert : b.level), { kind: 'level', tone: 'even' })), 82, 58));
      hunt.appendChild(BE.at(h('div.MicroDimLabel.rs-vs', { text: 'VS' }), 222, 46));
      var cw = BE.at(h('div.InsetPanel.rs-well'), 244, 20, 66, 66); cw.appendChild(BE.art(ch.art, { size: 64, label: ch.name })); hunt.appendChild(cw);
      hunt.appendChild(BE.at(h('div.HeadingLabel.rs-name', { text: ch.name }), 318, 20));
      hunt.appendChild(BE.at(h('div.rs-diff', skulls(ch.difficulty), h('span.MicroLabel', { text: ch.difficultyWord.toUpperCase(), style: { color: SKULL[ch.difficulty] } })), 318, 44));
      if (v.matchup === 'hard') hunt.appendChild(BE.at(U.chip('HARD MATCHUP', { kind: 'danger' }), 318, 60));
      if (v.matchup === 'recommended') hunt.appendChild(BE.at(U.chip('RECOMMENDED', { kind: 'tint', color: 'var(--success)' }), 318, 60));
      var mode = BE.at(h('div.rs-chips'), 8, 90);
      mode.appendChild(v.expert ? U.chip('EXPERT HUNT', { kind: 'danger' }) : U.chip('STANDARD HUNT', { kind: 'quiet' }));
      if (v.random) mode.appendChild(U.chip('? RANDOM', { kind: 'random' }));
      if (v.gamble) mode.appendChild(U.chip('HUNTER\'S GAMBLE +10 % XP AND GOLD', { kind: 'tint', color: 'var(--gold)' }));
      hunt.appendChild(mode);
      panel.appendChild(hunt); blocks.push(hunt);

      /* ---- THE CLOCK: the numbers, the miniature corruption bar with its stage ticks and markers ---- */
      var C = v.clock;
      var legend = h('span.rs-legend');
      // (Pyraxis has no structures, §12.9: no structure marker)
      [['intel', 'INTEL'], v.boss === 'pyraxis' ? null : ['struct', ({ glacius: 'OBELISK', morvath: 'GRAVEYARD', gleaming: 'EYE' })[v.boss] || 'STRUCTURE'], ['seen', 'FIRST SIGHT'], ['level', 'LEVEL'], ['end', v.result === 'victory' ? 'SLAIN' : 'END']].filter(Boolean).forEach(function (L) {
        legend.appendChild(markerIcon(L[0], v, b, true)); legend.appendChild(h('span', { text: L[1] }));
      });
      var clock = card('rs-clock', 480, 104, 464, 108, 'The clock', legend);
      var cells = [[C.turns, function (n) { return BE.fmt(n) + '/' + BE.fmt(C.max); }, 'TURNS SPENT'], [C.stage, function (n) { return Math.round(n) + '/6'; }, 'STAGE REACHED'],
        [C.time, null, 'TIME PLAYED'], [C.rested, 'n', 'TURNS RESTED']];
      cells.forEach(function (cl, i) {
        var val = h('div.HeadingLabel.rs-cval');
        if (cl[1]) counted(val, cl[0], cl[1]); else val.textContent = cl[0];
        if (i === 0 && v.result === 'corrupted') val.style.color = 'var(--danger)';
        clock.appendChild(BE.at(val, 8 + 114 * i, 17));
        clock.appendChild(BE.at(h('div.MicroDimLabel', { text: cl[2] }), 8 + 114 * i, 38));
      });
      var bar = BE.at(U.corruptionBar({ turn: C.turns, maxTurns: C.max, stage: C.stage, w: 448, left: '', right: '' }), 8, 68);
      bar.classList.add('rs-cbar');
      clock.appendChild(bar);
      var markers = [];
      C.marks.forEach(function (mk) {
        var x = 8 + 1 + Math.round(446 * mk[0] / C.max);
        var el = BE.at(h('div.rs-mark.rs-mark-' + mk[1]), x, 0);
        if (mk[1] === 'level') { el.appendChild(h('div.rs-mark-tick')); el.appendChild(h('div.MicroLabel.rs-mark-lv', { text: 'L' + mk[2] })); el.style.top = '84px'; }
        else { el.appendChild(markerIcon(mk[1], v, b)); el.appendChild(h('div.rs-mark-tick')); el.style.top = '53px'; }
        clock.appendChild(el);
        markers.push({ el: el, t: mk[0] });
      });
      panel.appendChild(clock); blocks.push(clock);
      parts.clock = { bar: bar, markers: markers, C: C };

      /* ---- THE HERO ---- */
      var Hh = v.hero;
      var hero = card('rs-hero', 16, 220, 304, 132, 'The hero', v.auto ? 'AUTO-ASSIGN ON' : 'AUTO-ASSIGN OFF');
      var lv = counted(h('span.HeadingLabel.XpLabel'), Hh.level, function (n) { return 'Level ' + Math.max(1, Math.round(n)); });
      hero.appendChild(BE.at(lv, 8, 18));
      var xpEl = counted(h('span.BodyLabel'), Hh.xp, 'n');
      hero.appendChild(BE.at(h('div.rs-inline', xpEl, h('span.MutedLabel', { text: ' XP earned' })), 96, 22));
      var abil = BE.at(h('div.rs-abil'), 8, 44);
      var icons = [];
      Hh.learned.concat(Hh.locked).forEach(function (aid) {
        var a = D.abilityIndex[aid], locked = Hh.locked.indexOf(aid) >= 0;
        var w = h('div.rs-abil-icon' + (locked ? '.locked' : ''), BE.abilityIcon(aid, { locked: locked }));
        w.setAttribute('tabindex', '0');
        abil.appendChild(w); icons.push(w);
        tip(w, function () {
          if (!BE.tips) return null;
          return BE.tips.build({ title: a.name, titleColor: locked ? 'text-dim' : null, icon: 'ability:' + aid, subtitle: (a.type === 'passive' ? 'PASSIVE' : 'ACTIVE') + ' · ' + (locked ? 'LOCKED · LEVEL ' + a.level : 'LEARNED AT LEVEL ' + a.level),
            sections: [[{ text: a.short, color: locked ? 'text-muted' : null }]], dim: locked });
        });
      });
      hero.appendChild(abil);
      var goldE = counted(h('span.GoldLabel'), Hh.earned, 'n'), goldS = counted(h('span.BodyLabel'), Hh.spent, 'n');
      hero.appendChild(BE.at(h('div.rs-inline', U.glyph('coin', 'var(--gold)'), goldE, h('span.MutedLabel', { text: ' earned · ' }), goldS, h('span.MutedLabel', { text: ' spent' })), 8, 82));
      var attrs = BE.at(h('div.rs-attrs'), 8, 98);
      STATS.forEach(function (s2) { attrs.appendChild(h('span.rs-attr', U.statIcon(s2[2]), h('span.MicroLabel', { text: s2[1] + ' ' }), h('span.BodyLabel', { text: String(Hh.attrs[s2[0]]), style: { color: 'var(' + s2[3] + ')' } }))); });
      hero.appendChild(attrs);
      hero.appendChild(BE.at(h('div.MicroDimLabel', { text: 'FOCUS: ' + Hh.focus.toUpperCase() + ' · ' + ch.focus.text }), 8, 116));
      panel.appendChild(hero); blocks.push(hero);
      parts.icons = icons;

      /* ---- COMBAT ---- */
      var Cb = v.combat, kills = Cb.kills[0] + Cb.kills[1] + Cb.kills[2];
      var combat = card('rs-combat', 328, 220, 304, 132, 'Combat');
      row(combat, 8, 20, 288, 'Kills', null, { count: kills });
      row(combat, 8, 35, 288, 'Minion · Standard · Strong', Cb.kills.join(' · '), { cls: 'rs-muted' });
      row(combat, 8, 50, 288, 'Champions slain', Cb.champions, { tone: Cb.champions === 'None' ? 'text-dim' : 'gold' });
      row(combat, 8, 65, 288, 'Damage dealt', null, { count: Cb.dealt });
      row(combat, 8, 80, 288, 'Damage taken', null, { count: Cb.taken, tone: 'danger' });
      row(combat, 8, 95, 288, 'Potions · food used', Cb.potions + ' · ' + Cb.food);
      row(combat, 8, 110, 288, 'Second Wind', Cb.secondWind, { tone: /once/.test(Cb.secondWind) ? 'cond-second-wind' : 'text-dim' });
      panel.appendChild(combat); blocks.push(combat);

      /* ---- THE WORLD ---- */
      var Wd = v.world, regMax = v.expert ? 17 : 12;
      var world = card('rs-world', 640, 220, 304, 132, 'The world');
      row(world, 8, 20, 178, 'Regions discovered', null, { count: Wd.regions, fmt: function (n) { return Math.round(n) + '/' + regMax; } });
      row(world, 8, 35, 178, 'Island explored', null, { count: Wd.explored, fmt: 'pct' });
      row(world, 8, 50, 178, 'Chests opened', null, { count: Wd.chests });
      row(world, 8, 65, 178, 'Fountains used', null, { count: Wd.fountains });
      row(world, 8, 80, 178, 'Quests completed', null, { count: Wd.quests });
      row(world, 8, 95, 178, 'Lair Intel', h('span.rs-inline', U.intelPips(Wd.intel, 3, b.color), h('span', { text: ' ' + Wd.intel + '/3' })));
      row(world, 8, 110, 178, 'Lair found', Wd.lair ? 'turn ' + Wd.lair : 'Never', { tone: Wd.lair ? null : 'text-dim' });
      var thumbWell = BE.at(h('div.InsetPanel.rs-thumb'), 196, 21, 100, 100);
      var thumb = BE.at(h('canvas.rs-thumb-cv', { width: 96, height: 96 }), 2, 2, 96, 96);
      thumbWell.appendChild(thumb);
      world.appendChild(thumbWell);
      var cellsW = islandModel(v);
      drawIsland(thumb, v, cellsW, null);
      tip(thumbWell, function () {
        if (!BE.tips) return null;
        return BE.tips.build({ title: 'Your island', subtitle: 'EXPLORED ' + Wd.explored + '% · ' + Wd.regions + '/' + regMax + ' REGIONS',
          sections: [[{ text: Wd.lair ? 'The lair (boss colour), found on turn ' + Wd.lair + '.' : 'The lair was never found: the rings mark what your Lair Intel narrowed down.', color: 'hunt' },
            { text: 'White: where the hunt ended. Gold: the Hunter\'s Camp.', color: 'text-muted' }]], hunt: v.boss });
      });
      panel.appendChild(world); blocks.push(world);
      parts.thumb = { cv: thumb, cells: cellsW };

      /* ---- THE BOSS ---- */
      var died = v.result === 'died' && !!v.recap;   // the DEATH RECAP card takes the third column
      var bossW = died ? 304 : 456;
      var boss = card('rs-boss', 16, 360, bossW, 116, 'The boss · ' + b.name);
      var hw = BE.at(h('div.InsetPanel.rs-headwell'), 8, 20, 34, 34); hw.appendChild(BE.art(b.art, { size: 32, crop: 'head', label: b.shortName })); boss.appendChild(hw);
      var y0 = 20;
      v.bossRows.forEach(function (r) { row(boss, 50, y0, bossW - 58, r[0], r[3] ? null : r[1], { count: r[3] ? r[1] : null, fmt: r[3], tone: r[2] }); y0 += 15; });
      var F = v.fight;
      if (F.hp != null) {
        row(boss, 50, y0, bossW - 58, F.text, null, { count: F.hp, fmt: function (n) { return BE.fmt(n) + '/' + BE.fmt(F.max); }, tone: 'danger' });
        var hb = BE.at(U.bar({ kind: 'hunt', value: F.hp, max: F.max, w: bossW - 58, h13: true, text: '' }), 50, y0 + 17);
        boss.appendChild(hb);
      } else {
        boss.appendChild(BE.at(h('div.HeadingLabel.rs-fight', { text: F.text, style: { color: 'var(--' + (F.tone === 'muted' ? 'text-muted' : F.tone) + ')' } }), 50, y0 + 2));
      }
      panel.appendChild(boss); blocks.push(boss);

      /* ---- FOUND: up to 12 icons, rarest first, with tooltips; the names in their rarity colours ---- */
      var fx = died ? 328 : 480, fw = died ? 304 : 464;
      var found = card('rs-found', fx, 360, fw, 116, 'Found', v.found.length + (v.found.length === 1 ? ' ITEM' : ' ITEMS') + ' · RAREST FIRST');
      var slots = [];
      v.found.slice(0, 12).forEach(function (fid, i) {
        var it = ITEM[fid];
        var sl = U.slot({ kind: 'bag', art: it.art, rarity: it.rarity });
        sl.setAttribute('tabindex', '0');
        var col = died ? i % 6 : i, rowI = died ? Math.floor(i / 6) : 0;
        BE.at(sl, 8 + (died ? 38 : 37) * col, 20 + 38 * rowI);
        found.appendChild(sl); slots.push(sl);
        tip(sl, function () { return BE.tips ? BE.tips.fromModel(itemModel(fid, v.hero.level)) : null; });
      });
      if (!died) {
        var names = BE.at(h('div.rs-names'), 8, 60, fw - 16);
        v.found.forEach(function (fid, i) { if (i) names.appendChild(h('span.MutedLabel', { text: ' · ' })); names.appendChild(h('span', { text: ITEM[fid].name, style: { color: 'var(--r-' + ITEM[fid].rarity + ')' } })); });
        found.appendChild(names);
      }
      found.appendChild(BE.at(h('div.MicroDimLabel', { text: 'HOVER AN ITEM FOR ITS TOOLTIP' }), 8, 99));
      panel.appendChild(found); blocks.push(found);
      parts.slots = slots;

      /* ---- DEATH RECAP (DIED): the killing blow and the last 3 hits ---- */
      if (v.recap) {
        var rc = card('rs-recap', 640, 360, 304, 116, 'Death recap');
        rc.appendChild(BE.at(h('div.MicroDangerLabel', { text: 'KILLING BLOW' }), 8, 20));
        rc.appendChild(BE.at(h('div.DangerLabel', { text: v.recap.blow[0] + '\'s ' + v.recap.blow[1] + ': ' + v.recap.blow[2] }), 8, 31));
        rc.appendChild(BE.at(h('div.MicroLabel', { text: 'THE 3 HITS BEFORE IT' }), 8, 50));
        v.recap.hits.forEach(function (ht, i) { rc.appendChild(BE.at(h('div.BodyLabel', h('span', { text: ht[0] + '\'s ' + ht[1] + ': ' }), h('span.DangerLabel', { text: ht[2] })), 8, 61 + 13 * i)); });
        rc.appendChild(BE.at(h('div.MicroDimLabel', { text: v.recap.where.toUpperCase() }), 8, 101));
        panel.appendChild(rc); blocks.push(rc);
      }

      /* ---- SEED: the code with Copy, and the mode ---- */
      var seed = BE.at(h('div.CardPanel.rs-card.rs-seed'), 16, 484, v.random ? 330 : 268, 31);
      seed.appendChild(BE.at(h('div.CardTitle', { text: 'Seed' }), 8, 10));
      seed.appendChild(BE.at(h('div.BodyLabel.rs-seedval', { text: v.seed }), 44, 8));
      var copy = U.button('Copy', { kind: 'action' }); copy.classList.add('rs-copy');
      seed.appendChild(BE.at(copy, 112, 5));
      var mchip = v.expert ? U.chip('EXPERT HUNT', { kind: 'danger' }) : U.chip('STANDARD HUNT', { kind: 'quiet' });
      seed.appendChild(BE.at(mchip, 176, 9));
      panel.appendChild(seed); blocks.push(seed);
      var seedW = 176 + mchip.offsetWidth + 8;
      if (v.random) { var rchip = BE.at(U.chip('? RANDOM', { kind: 'random' }), seedW - 4, 9); seed.appendChild(rchip); seedW += rchip.offsetWidth + 4; }
      seed.style.width = seedW + 'px';
      copy.addEventListener('click', function () {
        try { if (navigator.clipboard) navigator.clipboard.writeText(v.seed).catch(function () {}); } catch (e) { /* file:// */ }
        var lab = copy.querySelector('.label');
        M.flip(copy, function () { lab.textContent = 'Copied'; });
        BE.after(1.2, function () { M.flip(copy, function () { lab.textContent = 'Copy'; }); });
      });

      /* ---- the buttons: Main Menu (Esc) · New Hunt · Hunt Again (Enter, primary last) ---- */
      function keyed(label, key, kind) { var bt = U.button(label, { kind: kind }); bt.classList.add('rs-btn'); if (key) bt.appendChild(h('span.KeyCapDim.rs-btnkey', { text: key })); return bt; }
      var bMenu = keyed('Main Menu', 'ESC', 'action'), bNew = keyed('New Hunt', null, 'action'), bAgain = keyed('Hunt Again', 'ENTER', 'primary');
      var btnRow = BE.at(h('div.rs-buttons'), null, 489); btnRow.style.right = '16px';
      [bMenu, bNew, bAgain].forEach(function (bt) { btnRow.appendChild(bt); });
      panel.appendChild(btnRow);
      tip(bAgain, function () {
        if (!BE.tips) return null;
        var lines = [{ text: 'The same boss, character, mode and Auto-assign choice, on a new seed.' }];
        if (v.random) lines.push({ text: 'Replays ' + b.shortName + ' without the Hunter\'s Gamble.', color: 'gold' });
        return BE.tips.build({ title: 'Hunt Again', subtitle: (v.random ? b.shortName.toUpperCase() + ' (REVEALED)' : b.shortName.toUpperCase()) + ' · ' + ch.name.toUpperCase() + ' · ' + (v.expert ? 'EXPERT' : 'STANDARD'), sections: [lines], footer: 'ENTER' });
      }, 'menu');
      tip(bNew, function () { return BE.tips ? BE.tips.build({ title: 'New Hunt', sections: [[{ text: 'Back to Boss Selection, your last choices picked.' }]] }) : null; }, 'menu');
      // Hunt Again / New Hunt: the live flow keeps the player's picks (a Random hunt replays its revealed boss without the
      // Gamble, §20 Q3); from the navigator they start the flow with this summary's hunt
      function session() {
        BE.session = BE.session || {};
        if (!ctx.live) { BE.session.boss = v.boss; BE.session.character = v.character; BE.session.expert = v.expert; BE.session.auto = v.auto; BE.session.scenario = v.scenario; }
        BE.session.random = false; BE.session.ending = null;
      }
      bAgain.addEventListener('click', function () { session(); ctx.go('hunt_start', { via: 'curtain', emblem: 'boss' }); });
      bNew.addEventListener('click', function () { session(); ctx.go('boss_selection', { via: 'swap', dir: 'forward' }); });
      bMenu.addEventListener('click', function () { ctx.go('main_menu', { via: 'swap', dir: 'back' }); });

      // the result stamp lands last (on top of the headline band)
      panel.appendChild(stamp);
      var fxLayer = BE.at(h('div.rs-fxlayer'), 0, 0, ctx.W, ctx.H); root.appendChild(fxLayer);

      ctx.s = { v: v, b: b, panel: panel, blocks: blocks, stamp: stamp, stampWord: stampWord, buttons: [bMenu, bNew, bAgain], parts: parts, fxLayer: fxLayer, S: S, again: bAgain };
      keys(ctx);
    };
  }
  // the clock's marker icons (8-12 px): Intel ◆ in the boss colour, the structure and first-sight map icons, a level
  // tick, the ending (star for a kill, skull for a death, the bar's end otherwise)
  function markerIcon(kind, v, b, small) {
    var el;
    if (kind === 'intel') { el = U.intelPips(1, 1, b.color); el.classList.add('rs-mi'); return el; }
    if (kind === 'struct') { el = BE.art('map:' + ({ glacius: 'structure_obelisk', morvath: 'structure_grave', gleaming: 'structure_eye' }[v.boss] || 'structure_destroyed'), { size: 12, short: '▲' }); el.style.width = el.style.height = '12px'; el.classList.add('rs-mi'); return el; }
    if (kind === 'seen') { el = BE.art('map:boss_skull', { size: 12, short: '!' }); el.style.width = el.style.height = '12px'; el.classList.add('rs-mi'); return el; }
    if (kind === 'level') { return h('span.rs-mi.rs-mi-level'); }
    if (kind === 'end') {
      var g = v.result === 'victory' ? U.glyph('star', 'var(--gold)') : v.result === 'died' ? U.glyph('skull', 'var(--danger)') : U.glyph('hourglass', v.result === 'corrupted' ? 'var(--danger)' : 'var(--text-muted)');
      g.classList.add('rs-mi'); return g;
    }
    return h('span');
  }

  /* ================================================================== the sequence (S22) */
  // The shared S22 helpers hold their start pose through the wait (Spring.hold): BE.motion.stamps slams the blocks from
  // 1.6, 0.12 s apart, and the stamp from 2.0 with a 4-px panel shake; BE.motion.stageOne(el, 'buttons', t) springs a
  // button up 60 px on k 70 / c 6 (DH S15 / S17), unseen but clickable until its moment
  function run(ctx) {
    var s = ctx.s; if (!s) return;
    var S = sched(BE.scope), v = s.v, t0 = BE.clock.t, gap = 0.12, start = 0.05;
    s.playing = true; s.t0 = t0;
    // the blocks the curtain hid come back (each slam hides its block again until its moment; Off: they just show)
    s.blocks.concat([s.stamp]).forEach(function (bl) { bl.style.visibility = ''; });
    // hide what pops inside the blocks
    s.parts.clock.markers.forEach(function (mk) { mk.el.style.visibility = 'hidden'; });
    s.parts.icons.concat(s.parts.slots).forEach(function (el) { el.style.visibility = 'hidden'; });
    s.buttons.forEach(function (bt) { bt.style.visibility = 'hidden'; });
    // S22: the blocks slam in from 1.6, 0.12 s apart; the result stamp from 2.0 with a 4-px panel shake
    var end = M.stamps(s.blocks, s.stamp, { start: start, gap: gap, shake: s.panel });
    s.blocks.forEach(function (bl, i) { S.at(start + gap * i, function () { land(ctx, S, bl); }); });
    var tStamp = start + gap * s.blocks.length;
    if (!BE.off()) S.at(tStamp, function () { BE.body(s.stamp).spring('stR', 'r', K.DEFAULT).kick(BE.sign() * 120); });
    S.at(tStamp + 0.08, function () { dust(S, s.panel, s.stamp); });
    // a won hunt rains 60 confetti in the boss colour and gold, in 2 waves (§16.10)
    if (v.confetti) {
      var cf = confetti(S, s.fxLayer, ctx.W, ctx.H), cols = [s.b.color, '#FFE27A', '#F0CF7C', '#FFFFFF', '#DFF7FF'];
      S.at(tStamp + 0.10, function () { cf.wave(cols, 30, 96); });
      S.at(tStamp + 0.45, function () { cf.wave(cols, 30, 96); });
    }
    // the buttons spring up 60 px on k 70 / c 6, after the stamp
    s.buttons.forEach(function (bt, i) { bt.style.visibility = ''; M.stageOne(bt, 'buttons', end + 0.05 + 0.06 * i); });
    S.at(end + 0.9, function () { s.playing = false; });
  }
  // a block lands: its numbers count up (QUAD out, 0.5 s); the clock bar sweeps and its markers pop; icons and slots pop
  function land(ctx, S, bl) {
    var s = ctx.s;
    Array.prototype.forEach.call(bl.querySelectorAll('*'), function (el) { if (el._count) M.countUp(el, 0, el._count.to, 0.55, el._count.fmt); });
    if (bl._count) M.countUp(bl, 0, bl._count.to, 0.55, bl._count.fmt);
    var P = s.parts;
    if (bl.classList.contains('rs-clock')) {
      var C = P.clock.C, fill = P.clock.bar.querySelector('.fill'), ticks = P.clock.bar.querySelectorAll('.stage-tick'), sweep = 0.6;
      var ltext = P.clock.bar.querySelector('.text.left'), warnEls = P.clock.bar.querySelectorAll('.corr-text');
      S.tween({ from: 0, to: C.turns, dur: sweep, update: function (n) {
        if (fill) { fill.style.setProperty('--v', n / C.max); fill.style.display = n > 0 ? '' : 'none'; }
        if (ltext) ltext.textContent = 'CORRUPTION ' + Math.round(n) + '/' + C.max;
        Array.prototype.forEach.call(warnEls, function (t) { t.classList.toggle('warning', n >= 0.75 * C.max && n < 0.9 * C.max); t.classList.toggle('danger', n >= 0.9 * C.max); });
        Array.prototype.forEach.call(ticks, function (t, i) { t.classList.toggle('passed', n >= C.max * (i + 1) / 6); });
      } });
      P.clock.markers.forEach(function (mk) {
        S.at(sweep * mk.t / Math.max(1, C.turns), function () { mk.el.style.visibility = ''; pop(mk.el, 0.2); });
      });
    }
    if (bl.classList.contains('rs-hero')) P.icons.forEach(function (el, i) { S.at(0.10 + 0.05 * i, function () { el.style.visibility = ''; pop(el, 0.6, true); }); });
    if (bl.classList.contains('rs-found')) P.slots.forEach(function (el, i) { S.at(0.08 + 0.035 * i, function () { el.style.visibility = ''; pop(el, 0.5, true); }); });
    if (bl.classList.contains('rs-world')) {
      var th = P.thumb;
      S.tween({ from: 0, to: 1, dur: 0.4, update: function (k) { drawIsland(th.cv, s.v, th.cells, k); }, done: function () { drawIsland(th.cv, s.v, th.cells, null); } });
    }
  }
  // a scale pop on the slot spring (S17 pop, S7's 300/10), with a small tilt kick for the cards' wobble
  function pop(el, from, tilt) {
    if (BE.off()) return;
    var b = BE.body(el, { pivot: '50% 50%' });
    b.spring('rsPop', 's', K.SLOT).snap(from).setTarget(1, true);
    if (tilt) b.spring('rsTilt', 'r', K.DEFAULT).kick(BE.sign() * 90);
  }

  /* ================================================================== the curtain lead-in (navigator) and keys */
  var PREV = {};
  function enter(ctx) {
    var s = ctx.s; if (!s) return;
    var bd = ctx.backdrop && ctx.backdrop(); if (bd && bd.dim) bd.dim(0.6, 0);
    if (ctx.live || ctx.underlaid) { run(ctx); return; }
    // the navigator plays the scene change too: the ending's last pose, the Hunter's Curtain holding the result word,
    // then the summary (§16.12: hunt → summary)
    var back = s.v.back, holder = null;
    try { holder = ctx.underlay(back[0], back[1]); } catch (e) { holder = null; }
    if (holder) { holder.classList.add('rs-prev'); }
    s.panel.style.visibility = 'hidden';
    var root = ctx.root, scope = BE.scope;
    M.curtain({
      emblem: emblem(ctx.state.id),
      covered: function () {
        if (!root.isConnected) return;
        if (holder) holder.remove();
        s.panel.style.visibility = '';
        // the blocks wait (hidden) for the curtain to lift
        s.blocks.concat([s.stamp]).forEach(function (bl) { bl.style.visibility = 'hidden'; });
        s.buttons.forEach(function (bt) { bt.style.visibility = 'hidden'; });
      },
      onEmblem: function (node) { if (node._onCovered) node._onCovered(); },
      out: function () { if (root.isConnected) BE.withScope(scope, function () { run(ctx); }); }
    });
  }
  function keys(ctx) {
    ctx.onKey(function (e) {
      var s = ctx.s; if (!s || /^(Shift|Control|Alt|Meta)$/.test(e.key)) return false;
      var was = s.playing;
      if (was) { BE.settle(4); s.playing = false; }
      if (e.key === 'Enter') { s.again.click(); return true; }
      return was;   // any key finishes the sequence; Esc still leaves (the flow's Back: Main Menu)
    });
  }
  // the result word the Hunter's Curtain holds on the way to the summary (§16.12); screens 19-20 use it too (live: the
  // emblem of the player's own hunt, as liveVariant draws the summary)
  function emblem(stateId, live) {
    var v = V[stateId] || V[String(stateId).replace(/_(blocks|stamp|item|curtain|held)$/, '')] || V.win_a;
    if (live) v = liveVariant(v);
    var b = D.bosses[v.boss], R = RESULT[v.result];
    var word = h('div.rs-emblem-stamp', h('span.DisplayLabel.rs-emblem-word', { text: R.emblem || R.word, style: { color: R.color(b) } }));
    word.style.setProperty('--stamp', R.color(b));
    var line = h('div.MicroBoldLabel.rs-emblem-line', { text: v.emblemLine });
    var box = h('div.rs-emblem', word, line);
    word.style.visibility = 'hidden'; line.style.visibility = 'hidden';
    box._onCovered = function () {
      word.style.visibility = '';
      if (!BE.off()) {
        var wb = BE.body(word, { pivot: '50% 50%' });
        wb.spring('stampS', 's', K.SLOT).snap(2.0).setTarget(1, true);
        wb.spring('emR', 'r', K.DEFAULT).kick(BE.sign() * 120);
      }
      BE.after(0.12, function () { line.style.visibility = ''; M.shake(box, 4, 'y'); }, { scope: BE.globalScope });
    };
    return box;
  }

  /* ================================================================== states */
  // the Found tooltip forced for a screenshot (Frostward Aegis hovered: S7 hover look + the §15.6 item tooltip)
  function withItemHover(base) {
    return function (root, ctx) {
      base(root, ctx);
      var s = ctx.s, sl = s.parts.slots[0];
      if (!sl) return;
      var r = BE.rectIn(sl, root);
      if (sl.rig) sl.rig.show('hover');
      if (BE.tips) {
        var t = BE.tips.fromModel(itemModel(s.v.found[0], s.v.hero.level));
        if (t) { root.appendChild(t); BE.tips.place(t, r, 'menu', { pop: false }); t.classList.add('rs-forced-tip'); s.forcedTip = t; }
      }
      root.appendChild(U.cursor('hand', r.x + 22, r.y + 20));
    };
  }
  var CAP = ' Every §3 block in its order on DD CardPanels: Headline (result stamp, headline, big number), THE HUNT, THE CLOCK (turns, stage, time played, turns rested; the miniature corruption bar with 6 stage ticks, the 75 / 90 % notches and markers for levels 5 and 10, each Lair Intel gain, each structure destroyed, the boss first seen and the ending), THE HERO, COMBAT, THE WORLD (with the explored-map thumbnail: lair, structures, camp, final position), THE BOSS (structures, the per-boss line, the fight), FOUND (rarest first, tooltips), SEED (Copy, mode); Main Menu · New Hunt · Hunt Again. ' +
    'Motion: the Hunter\'s Curtain leads in over the ending\'s last pose and holds the result word, which slams in; S22: blocks slam in from 1.6 (300/10) 0.12 s apart while their numbers count up (the clock bar sweeps and pops its markers; ability icons and FOUND slots pop), the result stamp slams last from 2.0 with a 4-px shake and dust, the buttons spring up 60 px on 70/6. Any key finishes the sequence. Hunt Again leaves through the curtain (boss emblem), New Hunt and Main Menu through DH\'s panel swap. R replays.';
  function st(id, label, caption, extra) {
    var v = V[id.replace(/_(blocks|stamp|item|curtain|held)$/, '')] || V.win_a;
    // the night camp behind, its horizon holding the hunt's boss (the live flow: the player's own boss)
    var o = { id: id, label: label, caption: caption + CAP, build: build(id.replace(/_(blocks|stamp|item|curtain|held)$/, '')), enter: enter,
      backdrop: function (live) { return { id: 'camp', dim: 0.6, boss: (live && BE.session && BE.session.boss) || v.boss }; } };
    for (var k in extra || {}) o[k] = extra[k];
    return o;
  }
  var def = BE.screen({
    num: 21, slug: 'run_summary', title: 'Run Summary (S12)', arrive: 'none', live: 'abandoned_a',
    states: [
      st('win_a', 'Win (A)', 'BOSS_SLAIN, scenario A: "GLACIUS FALLS" · "The thaw begins.", the VICTORY stamp, 237 turns to spare as the big number; the Warden L13 vs Glacius (hard matchup), turn 963/1,200, stage 5; 60 confetti in Glacius\'s frost cyan and gold.'),
      st('corrupted_c', 'CORRUPTED loss (C)', 'CORRUPTED, scenario C: "THE WORLD IS CORRUPTED", Morvath\'s loss_line as the subtitle, "Too late! The world is already lost."; the CORRUPTED stamp in the boss colour; the Pyromancer L9 at 1,200/1,200 with 341 turns rested (the Clock shows the over-rested hunt, §3 guardrail 6: the lair found at turn 690, first sight only at 1,032), Flame Wall and Fire Storm still locked, Morvath 755/967.'),
      st('win_a_blocks', 'Win (A): blocks stamping in', 'Mid-sequence (0.5 s after the curtain lifts): the first blocks have slammed in (the clock bar sweeping, its markers popping, the hero\'s icons popping), their numbers counting up; the later blocks are still to come.', { at: 1.42 }),
      st('win_a_stamp', 'Win (A): the stamp slams, confetti', 'The result stamp has slammed down last (2.0 → 1 with its tilt wobble, the 4-px panel shake, dust), the confetti waves pop up under the headline, the buttons spring up from 60 px below on 70/6 (DH\'s button spring, still overshooting).', { at: 2.45 }),
      st('win_a_curtain', 'Win (A): the curtain sweeps in', 'The Hunter\'s Curtain leading in over the Victory\'s last pose (0.17 s): the three layers (border, stone_lo, void) sweep left to right with smoothstep, 0.10 and 0.15 s apart, their 8-px stepped edges, the front layer\'s brass rim.', { at: 0.17 }),
      st('win_a_held', 'Win (A): the curtain holds VICTORY', 'The held curtain (0.80 s): the result word VICTORY slammed in from 2.0 (S22) with a tilt kick and a 4-px shake, over "GLACIUS FALLS · 237 TURNS TO SPARE"; the summary is built behind it and the front layer sweeps on to the right at 0.85 s.', { at: 0.80 }),
      st('win_a_item', 'Win (A): a Found item hovered', 'The Frostward Aegis (Legendary, rarest first) hovered: the slot icon at 1.2 (S7), its §15.6 item tooltip with the LEGENDARY powers (S11 pop).', { build: withItemHover(build('win_a')) }),
      st('died', 'DIED: death recap (Random)', 'DIED: "YOU DIED" with the cause line, the DIED stamp; a Random hunt (the revealed Morvath, RANDOM and HUNTER\'S GAMBLE chips, no matchup chip), the Pyromancer L7 at turn 612; the Lair never found (Intel 2/3: the thumbnail shows the Intel ring); DEATH RECAP: the killing blow and the 3 hits before it.'),
      st('abandoned_a', 'ABANDONED (A)', 'ABANDONED from Pause at turn 412 (the live flow\'s Abandon Hunt lands here, redrawn for the player\'s own hunt: its boss, hero, mode and turn, as F7-F9\'s endings lead to theirs): "HUNT ABANDONED", the ABANDONED stamp; Warden L7 (STR 12, DEX 7, VIT 13), obelisks 1/3, the lair never found (Intel 2/3: the two rings).')
    ]
  });
  if (def) def.emblem = emblem;
})();
