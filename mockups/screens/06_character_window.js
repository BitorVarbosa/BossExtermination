/* =====================================================================================================================
   Screen 6 · Character window — GDD §15.4 (BAG / STATS / SKILLS), §15.6 (item, ability and stat tooltips), §6.8
   (auto-assign, manual points), §8.7 (Skills order and chips), §9.1-9.2 (the 30-slot bag, the paperdoll), §15.9 row 6,
   §16.2 S7-S11, §16.11 (DD's fast window motion), scenario A (Warden L7, turn 412, Stonewatch Fells).
   The RIGHT-docked window (396 x 412 at (316, 8), content 376 x 372 at (326, 38)) over the in-run HUD (js/hud.js, the
   free rect narrowed by the dock). Every rect is §15.4's (content-relative).
   Motion: DD's in-run window (fade 0.08 s + SNAP from 4 px, then sections 0.03 s apart and rows 0.02 s apart, nothing
   after 0.10 s, settled by 0.25 s); tab pages SNAP from 6 px on the new tab's side with a 0.08-s fade; every slot icon
   springs (S7 1.2 on 300/10 + S8 +75 deg/s CCW), tabs, steppers, toggles and the close button spring their content
   (S10), buttons spring whole (S9); tooltips pop from the edge facing the window (S11), the Shift comparison with them.
   Live (navigator or flow): hover anything for its tooltip (0.40 s, warm sweep, Shift compares), I / C / S switch or
   close, Esc closes, the sidebar's BAG / STATS / SKILL buttons switch tabs, the STATS toggle, steppers, Reset and Apply
   work (free, as §6.8).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui, M = BE.motion, D = BE.data;
  // the shared HUD and tooltip library are not in index.html yet (screen 5 loads hud.js the same way)
  function need(src) { if (document.querySelector('script[src="' + src + '"]')) return; var s = document.createElement('script'); s.src = src; s.async = false; document.head.appendChild(s); }
  if (!BE.hud) need('js/hud.js');
  if (!BE.tips) need('js/tooltips.js');

  var WIN = { w: 396, h: 412 }, CW = 376;
  var DOT = ' · ';

  /* =================================================================== scenario A's Warden (§15.9; §5.3, §6.1-6.2) */
  var L7 = 7;
  var BASE = { str: 7, dex: 5, int: 5, wil: 5, vit: 8 };
  // §15.9 A: STR 12, DEX 7, VIT 13 (allocated STR +5, DEX +2, VIT +5: §6.8's 5-level Bulwark cycle, L7 = STR VIT);
  // the auto-off variant is the L6 allocation with the 2 points of L7 still unspent (planning STR +1, VIT +1, the points
  // auto would give, lands exactly on A)
  var ALLOC_A = { str: 5, dex: 2, int: 0, wil: 0, vit: 5 };
  var ALLOC_L6 = { str: 4, dex: 2, int: 0, wil: 0, vit: 4 };
  // A's Chilled 2 (§7.11: DEX −1 a stack): the attribute rows and every derived number use the final DEX (7 − 2 = 5)
  var CHILL = D.scenarios.A.chilledDex || 0;
  var ATTRS = [
    { k: 'str', name: 'Strength', icon: 'strength', st: 'strength' },
    { k: 'dex', name: 'Dexterity', icon: 'dexterity', st: 'dexterity' },
    { k: 'int', name: 'Intelligence', icon: 'intellect', st: 'intelligence' },
    { k: 'wil', name: 'Willpower', icon: 'willpower', st: 'willpower' },
    { k: 'vit', name: 'Vitality', icon: 'vitality', st: 'vitality' }
  ];
  // the base values (CharacterDef + allocated + planned); fin() applies the conditions (Chilled: DEX − stacks)
  function attrs(alloc, plan) {
    var a = {};
    ATTRS.forEach(function (r) { a[r.k] = BASE[r.k] + (alloc[r.k] || 0) + ((plan && plan[r.k]) || 0); });
    return a;
  }
  function fin(a) { var f = {}; for (var k in a) f[k] = a[k]; f.dex = Math.max(0, a.dex - CHILL); return f; }
  // the derived block (§6.1-6.2): kit worn = Sword (+3 Attack), Round Shield (+4 HP, Armor 1), Scale Mail (+8 HP, Armor 2);
  // crit = Sword Strike's 5 % + the final DEX (§7.5)
  function derive(a) {
    var maxHp = 30 + 2.5 * (L7 - 1) + a.str + 3 * a.vit + 12;
    return {
      maxHp: Math.round(maxHp), pool: Math.round(10 + a.int + 0.5 * (L7 - 1)), regen: 1.25 + 3 + 0.25 * a.wil,
      attack: 11, hit: Math.round((6 + 11) * (1 + a.str * 0.04)), hitExact: ((6 + 11) * (1 + a.str * 0.04)), crit: 5 + fin(a).dex
    };
  }
  // §6.1's "Stats tab shows" effects, on the attribute's final value
  function effect(k, v) {
    switch (k) {
      case 'str': return ['+' + 4 * v + '%', '+' + v + ' HP'];
      case 'dex': return ['+' + 4 * v + '%', 'crit +' + v + '%'];
      case 'int': return ['+' + 5 * v + '% spells', '+' + v + ' Energy'];
      case 'wil': return ['+' + 5 * v + '% heals', '+' + fmt1(0.25 * v) + ' regen'];
      default: return ['+' + 3 * v + ' HP'];
    }
  }
  function fmt1(n) { return (Math.round(n * 100) / 100).toString(); }

  /* =================================================================== the bag (§9.1: 30 slots, 6 x 5; 22 used) */
  // Sorted earlier (weapons, armor, potions, scrolls, food, valuables, quest); the Keen Short Bow took the first gap
  // (a Potion of Curing drunk). Item levels and affix-free commons are illustrative loot for Marta's stall.
  var BAG = [
    { ref: 'magic_staff', art: 'magic_staff', name: 'Magic Staff', rarity: 'common', kind: 'gear', type: 'Magic Staff', slot: 'Right hand', il: 6,
      stats: [{ stat: 'spell_power', text: '+8 Spell Power' }, { stat: 'intelligence', text: '+1 Intelligence' }, { stat: 'max_health', text: '+2 Max Energy', icon: 'max_mana' }],
      basic: { name: 'Fists', range: 'melee', detail: '3 Slashing · crit 0%' }, summary: 'Magic Staff · both hands · +8 Spell Power',
      // previews (DD G10): a rising maximum raises the current value by the same amount, a falling one only clamps it;
      // both hands: the Round Shield goes to the bag (Max HP −4); Fists crit 0 % + DEX 5 (Chilled 2)
      preview: { hp: [71, 104], pool: [12, 21], attack: 8, armor: 2, int: 6, crit: 5 } },
    { ref: 'leather_armor', art: 'leather_armor', name: 'Leather Armor', rarity: 'common', kind: 'gear', type: 'Leather Armor', slot: 'Chest', il: 3,
      stats: [{ stat: 'max_health', text: '+11 Max Health' }, { stat: 'armor', text: '+1 Armor' }, { stat: 'evasion', text: '+2% Evasion' }],
      summary: 'Chest armor · +11 Max Health · +1 Armor', preview: { hp: [74, 111], armor: 2 } },
    { ref: 'plate_armor', art: 'plate_armor', short: 'PLATE', name: 'Plate Armor', rarity: 'common', kind: 'gear', type: 'Plate Armor', slot: 'Chest', il: 10,
      stats: [{ stat: 'max_health', text: '+20 Max Health' }, { stat: 'armor', text: '+3 Armor' }, { stat: 'evasion', text: '−3% Evasion' }],
      summary: 'Chest armor · +20 Max Health · requires level 8', refused: true },
    { ref: 'robe', art: 'robe', name: 'Robe', rarity: 'common', kind: 'gear', type: 'Robe', slot: 'Chest', il: 4,
      stats: [{ stat: 'max_health', text: '+8 Max Health' }, { stat: 'intelligence', text: '+1 Intelligence' }, { stat: 'max_health', text: '+3 Max Energy', icon: 'max_mana' }, { stat: 'mana_regen', text: '+0.5 Energy Regen' }],
      summary: 'Chest armor · +8 Max Health · +1 Intelligence', preview: { hp: [71, 108], pool: [13, 22], armor: 1, int: 6 } },
    { ref: 'wizard_hat', art: 'wizard_hat', name: 'Wizard Hat', rarity: 'common', kind: 'gear', type: 'Wizard Hat', slot: 'Head', il: 5,
      stats: [{ stat: 'intelligence', text: '+1 Intelligence' }, { stat: 'max_health', text: '+2 Max Energy', icon: 'max_mana' }],
      summary: 'Hat · +1 Intelligence · +2 Max Energy', preview: { pool: [12, 21], int: 6 } },
    { ref: 'restoration_draught', art: 'restoration_draught', short: 'RESTO', name: 'Restoration Draught', rarity: 'uncommon', kind: 'potion', count: 1, stack: 5,
      use: 'Drink: heals 25% of Max HP (26) and restores 25% of your Energy (5).', summary: 'Potion · heals 26 HP · restores 5 Energy' },
    { ref: 'potion_of_might', art: 'potion_of_might', short: 'MIGHT', name: 'Potion of Might', rarity: 'uncommon', kind: 'potion', count: 1, stack: 5,
      use: 'Drink: Might ×5: +5 Attack, fading by 1 a turn.', summary: 'Potion · Might ×5 (+5 Attack, fading)' },
    { ref: 'energy_tonic', art: 'energy_tonic', name: 'Energy Tonic', rarity: 'common', kind: 'tonic', count: 2, stack: 5,
      use: 'Drink: restores 30% of your Energy (5).', summary: 'Tonic · restores 5 Energy' },
    { ref: 'health_potion', art: 'health_potion', name: 'Health Potion', rarity: 'common', kind: 'potion', count: 3, stack: 5,
      use: 'Drink: heals 30% of Max HP (32).', summary: 'Potion · heals 32 HP · on the hotbar (9)', model: 'health_potion' },
    { ref: 'potion_of_cold_resistance', art: 'potion_of_cold_resistance', short: 'COLD', name: 'Potion of Cold Resistance', rarity: 'common', kind: 'potion', count: 2, stack: 5,
      use: 'Drink: Resist Cold ×8: +40% Cold resistance, fading by 5% a turn.', summary: 'Potion · +40% Cold resistance, fading' },
    { ref: 'keen_short_bow', art: 'short_bow', name: 'Keen Short Bow', rarity: 'rare', kind: 'gear', slot: 'Right hand', model: 'keen_short_bow', isNew: true,
      summary: 'Short Bow · both hands · +10 Attack · Shoot, range 5',
      // DEX 5 + 8 = 13 (Chilled 2); Shoot's crit 5 % + 13 % = 18 %
      preview: { hp: [71, 104], attack: 20, armor: 2, dex: 13, crit: 18 } },
    { ref: 'potion_of_fire_resistance', art: 'potion_of_fire_resistance', short: 'FIRE', name: 'Potion of Fire Resistance', rarity: 'common', kind: 'potion', count: 1, stack: 5,
      use: 'Drink: Resist Fire ×8: +40% Fire resistance, fading by 5% a turn.', summary: 'Potion · +40% Fire resistance, fading' },
    { ref: 'scroll_of_magic_mapping', art: 'scroll_of_magic_mapping', short: 'MAP', name: 'Scroll of Magic Mapping', rarity: 'uncommon', kind: 'scroll', count: 1, stack: 5, verb: 'READ',
      use: 'Read: maps every cell within 20 cells and the static things in it.', summary: 'Scroll · maps 20 cells around you' },
    { ref: 'scroll_of_recall', art: 'scroll_of_recall', short: 'RECALL', name: 'Scroll of Recall', rarity: 'common', kind: 'scroll', count: 1, stack: 5, verb: 'READ', model: 'scroll_of_recall',
      summary: 'Scroll · teleports you to the camp or a fountain', blocked: true },
    { ref: 'honeycomb', art: 'honeycomb', short: 'HONEY', name: 'Honeycomb', rarity: 'uncommon', kind: 'food', count: 1, stack: 9, heal: 18, amount: 19, summary: 'Food · heals 19 HP over 5 turns' },
    { ref: 'meat_ration', art: 'meat_ration', short: 'RATION', name: 'Meat Ration', rarity: 'uncommon', kind: 'food', count: 1, stack: 9, heal: 25, amount: 26, summary: 'Food · heals 26 HP over 5 turns' },
    { ref: 'apple', art: 'apple', short: 'APPLE', name: 'Apple', rarity: 'common', kind: 'food', count: 3, stack: 9, heal: 8, amount: 8, summary: 'Food · heals 8 HP over 5 turns' },
    { ref: 'bread', art: 'bread', name: 'Bread', rarity: 'common', kind: 'food', count: 2, stack: 9, heal: 10, amount: 11, summary: 'Food · heals 11 HP over 5 turns · on the hotbar (8)' },
    { ref: 'cheese', art: 'cheese', short: 'CHEESE', name: 'Cheese', rarity: 'common', kind: 'food', count: 2, stack: 9, heal: 12, amount: 13, summary: 'Food · heals 13 HP over 5 turns' },
    { ref: 'raw_meat', art: 'raw_meat', name: 'Raw Meat', rarity: 'common', kind: 'food', count: 3, stack: 9, heal: 15, amount: 16, isNew: true, model: 'raw_meat', summary: 'Food · heals 16 HP over 5 turns' },
    { ref: 'coin_sack', art: 'coin_sack', short: 'SACK', name: 'Coin Sack', rarity: 'common', kind: 'valuable', count: 1, stack: 10, verb: 'OPEN',
      use: 'Open: +25 gold.', summary: 'Valuable · open it for 25 gold' },
    { ref: 'iron_ore', art: 'iron_ore', short: 'ORE', name: 'Iron Ore', rarity: 'common', kind: 'quest', count: 2, stack: 10, isNew: true,
      summary: 'Quest item · Ore for the Forge 2/4' }
  ];
  var BOW_SLOT = 10;
  // the paperdoll (§15.4: left column x 0, right column x 108, rows y 25 + 38k; DD order); A wears the starting kit
  var DOLL = [
    { slot: 'Head', cap: ['HEAD'], col: 0, row: 0 }, { slot: 'Cape', cap: ['CAPE'], col: 0, row: 1 },
    { slot: 'Right hand', cap: ['RIGHT', 'HAND'], col: 0, row: 2, item: 'sword' }, { slot: 'Gloves', cap: ['GLOVE'], col: 0, row: 3 },
    { slot: 'Right ring', cap: ['RIGHT', 'RING'], col: 0, row: 4 },
    { slot: 'Necklace', cap: ['NECK'], col: 1, row: 0 }, { slot: 'Chest', cap: ['CHEST'], col: 1, row: 1, item: 'scale_mail' },
    { slot: 'Left hand', cap: ['LEFT', 'HAND'], col: 1, row: 2, item: 'round_shield' }, { slot: 'Boots', cap: ['BOOTS'], col: 1, row: 3 },
    { slot: 'Left ring', cap: ['LEFT', 'RING'], col: 1, row: 4 }
  ];
  var EMPTY_RULE = { Head: 'Accepts helmets and hats.', Cape: 'Accepts cloaks.', Gloves: 'Accepts gloves.', 'Right ring': 'Accepts a ring.', Necklace: 'Accepts amulets.',
    Boots: 'Accepts boots.', 'Left ring': 'Accepts a ring.' };

  /* =================================================================== the Skills tab (§8.7 order and chips) */
  var SKILLS = [
    { ref: 'shield_bash', key: 1, chip: ['READY', 'success'], line2: '2 Energy · cooldown 2 · range 1 · learned at level 1', model: 'shield_bash' },
    { ref: 'bloodthirst', passive: true, chip: ['PASSIVE', 'tip-passive'], line2: 'heals 15% of what your basic hits remove · learned at level 3', model: 'bloodthirst' },
    { ref: 'charge', key: 2, chip: ['READY IN 2', 'warning'], line2: '3 Energy · cooldown 4 · range 1-4 · learned at level 5', model: 'charge' },
    { ref: 'second_wind', passive: true, locked: 8, chip: ['LEVEL 8', 'text-dim'], line2: 'Unlocks at level 8 — 1 level to go', model: 'second_wind_locked' },
    { ref: 'cleave', locked: 11, chip: ['LEVEL 11', 'text-dim'], line2: 'Unlocks at level 11 — 4 levels to go', model: 'cleave_locked' }
  ];

  /* =================================================================== small helpers */
  function at(el, x, y, w, hh) { return BE.at(el, x, y, w, hh); }
  function col(c) { return BE.tips ? BE.tips.color(c) : 'var(--' + c + ')'; }
  // "11 » 20": the base value and, when it changes, " » new" in success (better) or danger (worse)
  function delta(base, next, better, cls) {
    var el = h('span' + (cls ? '.' + cls : ''), { text: base });
    if (next != null && String(next) !== String(base)) el.appendChild(h('span', { text: ' » ' + next, style: { color: better ? 'var(--success)' : 'var(--danger)' } }));
    return el;
  }
  function sectionHeader(text, x, y, w) { return at(h('div.SectionHeader.cw-sh', { text: text }), x, y, w); }
  // an ordered-dither ellipse drawn at world-texel resolution (2 per canvas px), like the HUD's shadows (§17.3)
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function ditherEllipse(w, hh, color, density) {
    var c = document.createElement('canvas'); c.width = w * 2; c.height = hh * 2;
    var g = c.getContext('2d'); g.fillStyle = color;
    for (var y = 0; y < c.height; y++) for (var x = 0; x < c.width; x++) {
      var dx = (x + 0.5 - w) / w, dy = (y + 0.5 - hh) / hh;
      if (dx * dx + dy * dy <= 1 && (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16 < density) g.fillRect(x, y, 1, 1);
    }
    c.style.width = w + 'px'; c.style.height = hh + 'px';
    return c;
  }

  // DD's staged window opening (§16.11): parts fade 0.08 s and SNAP up from 4 px; section k from 0.04 + 0.03k, rows
  // 0.02 apart, nothing after 0.10 s (settled by 0.25 s)
  function partIn(el, t) {
    var b = BE.body(el);
    b.set('opacity', 0);
    var y = b.spring('stgY', 'y', BE.DD.SNAP);
    y.hold(4);   // held at the start pose until its turn (snap alone would fly home while hidden)
    BE.after(t, function () {
      BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } });
      y.setTarget(0, true);
    });
  }
  function stageSections(groups) {
    if (BE.off()) return;
    groups.forEach(function (g, k) {
      var ts = Math.min(0.10, 0.04 + 0.03 * k);
      g.forEach(function (el, i) { if (el) partIn(el, Math.min(0.10, ts + 0.02 * i)); });
    });
  }
  // DD tab page: SNAP from 6 px on the new tab's side, fade 0.08 s
  function tabPageIn(page, side) {
    if (BE.off()) return;
    var b = BE.body(page);
    b.set('opacity', 0);
    BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } });
    b.spring('tabX', 'x', BE.DD.SNAP).snap(6 * (side || 1)).setTarget(0, true);
  }

  /* =================================================================== the tooltip presenter (§15.5, RIGHT_DOCK) */
  // DD's single presenter for this window: 0.40-s delay, warm sweep (0 s within 0.30 s of the last hide), keyboard
  // instant, Shift rebuilds in place (formula rows, the comparison), hidden on exit or any press. Placement: left of
  // the window, top-aligned with the anchor; the comparison beside the main panel away from the anchor, else below,
  // else above, else the main panel slides up (least move) so both fit (DD TooltipPlacement.place_pair).
  function presenter(layer, frame, scope) {
    var P = { cur: null, owner: null, timer: null, lastHide: -1e9, shift: false, make: null, anchor: null, onHide: null };
    function clear() { if (P.cur) { [P.cur.main, P.cur.compare].forEach(function (el) { if (el && el.parentNode) el.remove(); }); P.cur = null; } }
    function render(pop) {
      var hadCompare = !!(P.cur && P.cur.compare);
      clear();
      var made = P.make(P.shift);
      if (!made) return;
      var pair = made.main ? made : { main: made, compare: null };
      layer.appendChild(pair.main);
      if (pair.compare) layer.appendChild(pair.compare);
      placePair(pair.main, pair.compare, P.anchor(), frame);
      P.cur = pair;
      if (pop) popPair(pair);
      else if (pair.compare && !hadCompare && !BE.off()) M.pop(pair.compare, pair.compare._side || 'below');
    }
    P.show = function (owner, make, anchor, opts) {
      opts = opts || {};
      if (P.timer) { P.timer.cancel(); P.timer = null; }
      if (P.owner === owner && P.cur) return;
      P.hide(true);
      P.owner = owner; P.make = make; P.anchor = anchor;
      var warm = BE.clock.t - P.lastHide < 0.30;
      var d = opts.instant || warm ? 0 : (opts.delay != null ? opts.delay : 0.40);
      if (d <= 0) render(true);
      else P.timer = BE.after(d, function () { P.timer = null; render(true); }, { scope: scope });
    };
    P.hide = function (quiet) {
      if (P.timer) { P.timer.cancel(); P.timer = null; }
      if (P.cur) { clear(); P.lastHide = BE.clock.t; }
      if (P.owner && P.onHide && !quiet) P.onHide(P.owner);
      P.owner = null;
    };
    P.setShift = function (v) { if (P.shift === v) return; P.shift = v; if (P.cur) render(false); };
    P.refresh = function () { if (P.cur) render(false); };
    return P;
  }
  function placePair(main, cmp, anchor, frame) {
    var W = BE.stage.W, H = BE.stage.H, g = 4;
    var mw = main.offsetWidth, mh = main.offsetHeight;
    var mx = frame.x - g - mw, side = 'left';
    if (mx < g) { mx = frame.x + frame.w + g; side = 'right'; }
    if (mx + mw > W - g) { mx = Math.max(g, Math.min(W - mw - g, anchor.x)); side = 'below'; }
    var my = side === 'below' ? anchor.y + anchor.h + g : anchor.y;
    my = Math.max(g, Math.min(H - mh - g, my));
    var cx = 0, cy = 0, cside = null;
    if (cmp) {
      var cw = cmp.offsetWidth, ch = cmp.offsetHeight;
      if (side === 'left' && mx - g - cw >= g) { cx = mx - g - cw; cy = my; cside = 'left'; }
      else if (side === 'right' && mx + mw + g + cw <= W - g) { cx = mx + mw + g; cy = my; cside = 'right'; }
      else {
        cx = Math.max(g, side === 'left' ? mx + mw - cw : mx);   // a wider comparison under a main panel left of its anchor aligns right
        if (my + mh + g + ch <= H - g) { cy = my + mh + g; cside = 'below'; }
        else if (my - g - ch >= g) { cy = my - g - ch; cside = 'above'; }
        else { my = Math.max(g, H - g - (mh + g + ch)); cy = my + mh + g; cside = 'below'; }
      }
      cy = Math.max(g, Math.min(H - ch - g, cy));
      at(cmp, Math.round(cx), Math.round(cy));
      cmp._side = cside;
    }
    at(main, Math.round(mx), Math.round(my));
    main._side = side; main.side = side;
  }
  function popPair(pair) {
    if (BE.off()) return;
    M.pop(pair.main, pair.main._side);
    if (pair.compare) {
      // the pair grows as one picture: the comparison scales about the main panel's anchor-facing pivot (S11)
      var k = { left: [1, 0.5], right: [0, 0.5], below: [0.5, 0], above: [0.5, 1] }[pair.main._side] || [0.5, 0.5];
      var px = pair.main.offsetLeft + pair.main.offsetWidth * k[0] - pair.compare.offsetLeft, py = pair.main.offsetTop + pair.main.offsetHeight * k[1] - pair.compare.offsetTop;
      BE.body(pair.compare).pivot(Math.round(px) + 'px ' + Math.round(py) + 'px').spring('popS', 's', BE.K.DEFAULT).kick(3);
    }
  }

  /* =================================================================== tooltip models (BE.tips, §15.6) */
  function itemTip(it, shift) {
    var T = BE.tips;
    if (!T) return null;
    if (it.model) {
      var m = T.model(it.model, { shift: shift });
      if (it.ref === 'health_potion') m = T.merge(m, { context: 'bag', key: null });
      if (m.kind === 'item') return T.itemPair(m);
      return T.fromModel(m);
    }
    if (it.kind === 'gear') {
      var refused = it.il - 2 > L7;
      return T.itemPair({ name: it.name, rarity: it.rarity, type: it.type, slot: it.slot, itemLevel: it.il, art: it.art, stats: it.stats,
        weapon: it.basic ? null : null, basic: it.basic, requires: it.il > 3 ? it.il - 2 : null, heroLevel: L7, context: 'bag', shift: shift,
        ifEquipped: refused ? null : ifEquipped(it), compareTo: compareTo(it), compareSlot: it.slot });
    }
    if (it.kind === 'food') return T.food({ name: it.name, art: it.art, rarity: it.rarity, count: it.count, stack: it.stack, heal: it.heal, amount: it.amount, context: 'bag' });
    if (it.kind === 'quest') {
      return T.build({ title: it.name, titleColor: 'r-common', titleSuffix: ' ×' + it.count, icon: it.art, subtitle: 'QUEST ITEM · STACK ' + it.count + '/' + it.stack,
        sections: [[{ text: 'Ore for the Forge: Iron Ore 2/4 (Old Miner Bram).' }, { text: 'Vanishes when the quest is turned in. Traders won\'t take it.', color: 'text-muted' }]],
        footer: ['DRAG: MOVE', 'RIGHT-CLICK: MORE'] });
    }
    return T.consumable({ name: it.name, art: it.art, rarity: it.rarity, kind: it.kind === 'valuable' ? 'valuable' : it.kind, count: it.count, stack: it.stack,
      use: it.use, verb: it.verb || 'DRINK', context: 'bag' });
  }
  function ifEquipped(it) {
    var p = it.preview || {}, rows = [];
    if (p.attack != null) rows.push({ stat: 'attack', label: 'Attack', before: 11, after: p.attack });
    if (p.int != null) rows.push({ stat: 'intelligence', label: 'Intelligence', before: 5, after: p.int });
    if (p.hp) rows.push({ stat: 'max_health', label: 'Max Health', before: D.scenarios.A.maxHp, after: p.hp[1] });
    if (p.pool) rows.push({ stat: 'max_mana', label: 'Max Energy', before: 18, after: p.pool[1] });
    if (p.armor != null) rows.push({ stat: 'armor', label: 'Armor', before: 3, after: p.armor });
    if (it.basic) { rows.push({ label: 'Basic attack', from: 'Sword Strike', to: it.basic.name }); rows.push({ label: 'Basic hit', before: 25, after: 16, formula: '(6 + 11) × 1.48 » (3 + 8) × 1.48' }); }
    return rows;
  }
  function compareTo(it) {
    var T = BE.tips;
    var worn = { 'Right hand': 'sword', Chest: 'scale_mail', 'Left hand': 'round_shield' }[it.slot];
    return worn ? T.kitItem(worn) : null;
  }
  function wornTip(id) {
    var T = BE.tips; if (!T) return null;
    return T.item(T.kitItem(id, { context: 'equipped' }));
  }
  function emptyDollTip(d) {
    var T = BE.tips; if (!T) return null;
    return T.build({ title: d.slot + ': empty', titleColor: 'text-muted', sections: [[{ text: EMPTY_RULE[d.slot] || 'Empty.', color: 'text-muted' }]] });
  }
  function abilityTip(sk, shift) { var T = BE.tips; return T ? T.sample(sk.model, { shift: shift }) : null; }

  /* =================================================================== the window */
  // cfg: {tab: 0|1|2, auto: bool, plan: {k: n}, hover: 'bow' | 'skill:charge' | 'stat:armor' | 'attr:str' | 'toggle', shift}
  function buildWindow(root, ctx, cfg) {
    var hud = BE.hud.render(root, { scenario: 'A', size: ctx.W + 'x' + ctx.H, docks: { right: WIN.w }, toasts: [] });
    ctx.hud = hud;
    // the auto-off variants run on the L6 allocation (STR 11, VIT 12): Max HP 104 until the points are spent (H7 follows)
    if (cfg.auto === false && hud.rows.H7) Array.prototype.forEach.call(hud.rows.H7.querySelectorAll('span'), function (s) { if (s.textContent === '71/108') s.textContent = '71/104'; });
    var S = {
      tab: cfg.tab || 0, auto: cfg.auto !== false, alloc: cfg.auto === false ? copy(ALLOC_L6) : copy(ALLOC_A),
      unspent: cfg.auto === false ? 2 : 0, plan: cfg.plan ? copy(cfg.plan) : {}, focused: true, open: true
    };
    var win = U.gameWindow({ dock: 'right', w: WIN.w, h: WIN.h, tabs: tabLabels(S), selectedTab: S.tab, focused: true, footer: ' ' });
    win.classList.add('cw-window');
    hud.layers.windows.appendChild(win);
    var R = win.rect, frame = { x: R.x, y: R.y, w: R.w, h: R.h }, origin = { x: R.x + 10, y: R.y + 30 };
    var tipLayer = hud.layers.tips;
    var P = presenter(tipLayer, frame, BE.scope);
    var cw = { hud: hud, win: win, S: S, P: P, origin: origin, frame: frame, ctx: ctx, cfg: cfg, pages: [], page: null, hoverEls: {} };
    var foot = win.querySelector('.win-footer');
    cw.footer = foot;
    // tabs: click switches (S10 springs come with BE.ui.tabs)
    Array.prototype.forEach.call(win.bar.children, function (t, i) { t.addEventListener('click', function () { setTab(cw, i, true); }); });
    var close = win.querySelector('.tab-close');
    if (close) close.addEventListener('click', function () { closeWindow(cw); });
    renderPage(cw, false);
    if (ctx.live || !ctx.static) wireKeys(cw);
    return cw;
  }
  function copy(o) { var r = {}; for (var k in o) r[k] = o[k]; return r; }
  function planned(S) { var n = 0; for (var k in S.plan) n += S.plan[k]; return n; }
  function tabLabels(S) { return ['BAG · I', 'STATS · C' + (S.unspent ? ' (' + S.unspent + ')' : ''), 'SKILLS · S']; }
  function refreshTabs(cw) {
    var labels = tabLabels(cw.S);
    Array.prototype.forEach.call(cw.win.bar.children, function (t, i) {
      t.classList.toggle('selected', i === cw.S.tab);
      var lab = t.querySelector('.label'); if (lab && lab.textContent !== labels[i]) lab.textContent = labels[i];
    });
  }
  var FOOTERS = [
    'ENTER USE · SHIFT+ENTER MORE · DEL DROP · CTRL+1-9 BAR',
    '',   // the STATS tab's respec hint sits at y 359 (§15.4), over DD's footer line: no footer there
    'ENTER CAST · CTRL+1-9 PUT ON BAR · DEL TAKE OFF BAR'
  ];
  function renderPage(cw, animate, side) {
    cw.P.hide(true);
    if (cw.page) cw.page.remove();
    var page = at(h('div.cw-page'), 5, 5, CW, 372);
    cw.win.body.insertBefore(page, cw.footer);
    cw.page = page;
    cw.groups = [];
    cw.hoverEls = {};
    [bagPage, statsPage, skillsPage][cw.S.tab](cw, page);
    cw.footer.textContent = FOOTERS[cw.S.tab];
    refreshTabs(cw);
    if (animate) tabPageIn(page, side);
  }
  function setTab(cw, i, animate) {
    if (!cw.S.open) { openWindow(cw, i); return; }
    if (i === cw.S.tab) return;
    var side = i > cw.S.tab ? 1 : -1;
    cw.S.tab = i;
    renderPage(cw, animate, side);
  }
  function closeWindow(cw) {
    if (!cw.S.open) return;
    cw.S.open = false;
    cw.P.hide(true);
    M.windowClose(cw.win, function () { cw.win.style.visibility = 'hidden'; });
    setDock(cw, false);
  }
  function openWindow(cw, tab) {
    cw.S.open = true;
    cw.S.tab = tab;
    cw.win.style.visibility = '';
    BE.body(cw.win).set('y', 0);
    renderPage(cw, false);
    M.windowOpen(cw.win);
    stageSections(cw.groups);
    setDock(cw, true);
  }
  // the camera follows the free rect when the dock opens or closes (§15.4): a 0.25-s QUAD-out glide of the world
  function setDock(cw, open) {
    var hud = cw.hud, cam = hud.layers.cam;
    if (!cam) return;
    var dx = open ? 0 : Math.round((WIN.w + 16) / 2);
    var b = BE.body(cam), from = b.fixed.x;
    BE.tween({ from: from, to: dx, dur: 0.25, ease: BE.ease.outQuad, update: function (v) { b.set('x', v); } });
  }
  function wireKeys(cw) {
    cw.ctx.onKey(function (e) {
      var k = (e.key || '').toLowerCase();
      if (e.ctrlKey || e.altKey || e.metaKey) return false;
      var map = { i: 0, c: 1, s: 2 };
      if (map[k] != null && !e.shiftKey) {
        var t = map[k];
        if (!cw.S.open) openWindow(cw, t);
        else if (t === cw.S.tab) closeWindow(cw);
        else setTab(cw, t, true);
        return true;
      }
      if (e.key === 'Escape' && cw.S.open) { closeWindow(cw); return true; }
      return false;
    });
    function onKey(e) {
      if (!cw.win.isConnected) { document.removeEventListener('keydown', onKey, true); document.removeEventListener('keyup', onKey, true); return; }
      if (e.key === 'Shift') cw.P.setShift(e.type === 'keydown');
    }
    document.addEventListener('keydown', onKey, true);
    document.addEventListener('keyup', onKey, true);
    // the sidebar's BAG / STATS / SKILL command buttons (H17) switch the tab or open the window
    Array.prototype.forEach.call(cw.hud.layers.sidebar.querySelectorAll('.CommandButton'), function (b) {
      var lab = (b.textContent || '').toUpperCase(), t = /^BAG/.test(lab) ? 0 : /^STATS/.test(lab) ? 1 : /^SKILL/.test(lab) ? 2 : -1;
      if (t < 0) return;
      b.style.pointerEvents = 'auto';
      b.addEventListener('click', function () { if (!cw.S.open) openWindow(cw, t); else if (t === cw.S.tab) closeWindow(cw); else setTab(cw, t, true); });
    });
  }
  // hover wiring for any owner: tooltip (RIGHT_DOCK) + an optional enter/leave hook
  function hoverable(cw, el, make, anchor, hooks) {
    hooks = hooks || {};
    el.addEventListener('pointerenter', function () {
      if (hooks.enter) hooks.enter();
      cw.P.onHide = function () { if (hooks.leave) hooks.leave(); };
      cw.P.show(el, make, anchor || function () { return BE.rectIn(el, cw.hud.root); });
    });
    el.addEventListener('pointerleave', function () { cw.P.hide(); });
    el.addEventListener('pointerdown', function () { cw.P.hide(); });
  }

  /* =================================================================== BAG (§15.4, content 376 x 372) */
  function bagPage(cw, page) {
    var S = cw.S, A = D.scenarios.A, o = cw.origin;
    // header: WORN (DD) · "BAG 22/30" (148, 0) · gold · [Sort]
    var worn = sectionHeader('WORN', 0, 4, 144);
    page.appendChild(worn);
    var used = BAG.length;
    var head = at(h('div.cw-baghead'), 148, 0, 228, 21);
    head.appendChild(at(h('span.MicroBoldLabel' + (used >= 30 ? '.c-danger' : ''), { text: 'BAG ' + used + '/30' }), 0, 4));
    head.appendChild(at(h('span.cw-gold', U.glyph('coin', 'var(--gold)'), h('span.GoldLabel', { text: String(A.gold) })), 66, 3));
    var sort = U.button('Sort', { kind: 'action', w: 48 });
    head.appendChild(at(sort, 180, 0));
    page.appendChild(head);
    // paperdoll: two columns of 36 x 36 EquipSlots, the 64-px sprite at (40, 87)
    var colEls = [at(h('div.cw-dollcol'), 0, 25, 36, 188), at(h('div.cw-dollcol'), 108, 25, 36, 188)];
    var dollSlots = {};
    DOLL.forEach(function (d) {
      var it = d.item ? D.items[d.item] : null;
      var sl = U.slot({ kind: 'equip', art: it ? d.item : null, rarity: it ? 'common' : null });
      if (!it) sl.appendChild(h('span.cw-cap.MicroDimLabel', d.cap.map(function (c) { return h('span', { text: c }); })));
      at(sl, 0, 38 * d.row);
      colEls[d.col].appendChild(sl);
      dollSlots[d.slot] = sl;
      var anchor = function () { return { x: o.x + (d.col ? 108 : 0), y: o.y + 25 + 38 * d.row, w: 36, h: 36 }; };
      hoverable(cw, sl, function () { return it ? wornTip(d.item) : emptyDollTip(d); }, anchor, {
        enter: function () { setCaption(cw, it ? { line1: [{ text: d.slot + ': ', color: 'text-muted' }, { text: it.name, color: 'r-common' }], line2: summaryOfWorn(d.item) } : { line1: [{ text: d.slot + ': empty', color: 'text' }], line2: EMPTY_RULE[d.slot] }); },
        leave: function () { setCaption(cw, null); }
      });
    });
    page.appendChild(colEls[0]); page.appendChild(colEls[1]);
    var doll = at(h('div.cw-doll'), 40, 87, 64, 64);
    doll.appendChild(at(ditherEllipse(42, 9, '#000', 0.5), 11, 54));   // §17.3's M shadow (84 x 18 world px, 50 % dither)
    doll.appendChild(BE.art('warden', { size: 64 }));
    page.appendChild(doll);
    cw.dollSlots = dollSlots;
    // the bag grid (148, 25, 228, 190): 30 slots, 6 x 5, pitch 38; count chips, new dots, no letters
    var rows = [];
    for (var r = 0; r < 5; r++) { var row = at(h('div.cw-bagrow'), 148, 25 + 38 * r, 228, 36); rows.push(row); page.appendChild(row); }
    cw.bagSlots = [];
    for (var i = 0; i < 30; i++) (function (i) {
      var it = BAG[i] || null;
      var sl = U.slot({ kind: 'bag', art: it ? it.art : null, short: it ? it.short : null, rarity: it && it.rarity !== 'common' ? it.rarity : (it && it.kind === 'gear' ? 'common' : null),
        count: it && it.count > 1 ? it.count : null, isNew: it && it.isNew && !(cw.cfg.hover === 'bow' && i === BOW_SLOT) });
      if (it && it.refused) sl.classList.add('cw-refused');
      at(sl, 38 * (i % 6), 0);
      rows[Math.floor(i / 6)].appendChild(sl);
      cw.bagSlots.push(sl);
      if (!it) { hoverable(cw, sl, function () { return null; }, null, { enter: function () { setCaption(cw, { line1: [{ text: 'Empty slot', color: 'text' }], line2: 'Drag an item here to move it.' }); }, leave: function () { setCaption(cw, null); } }); return; }
      var anchor = function () { return { x: o.x + 148 + 38 * (i % 6), y: o.y + 25 + 38 * Math.floor(i / 6), w: 36, h: 36 }; };
      hoverable(cw, sl, function (shift) { return itemTip(it, shift); }, anchor, {
        enter: function () {
          var nd = sl.querySelector('.slot-new'); if (nd) nd.remove();   // the new dot clears when hovered (§9.1)
          hoverItem(cw, it);
        },
        leave: function () { hoverItem(cw, null); }
      });
    })(i);
    // caption (0, 221, 376, 30) and stat strip (0, 257, 376, 60)
    var cap = at(h('div.cw-caption'), 0, 221, CW, 30);
    page.appendChild(cap);
    cw.capEl = cap;
    var strip = at(h('div.cw-strip'), 0, 257, CW, 60);
    page.appendChild(strip);
    cw.stripEl = strip;
    setCaption(cw, null);
    setStrip(cw, null);
    cw.groups = [[worn, head], [colEls[0], doll, colEls[1]], rows, [cap, strip]];
  }
  function summaryOfWorn(id) { return { sword: 'Sword · right hand · +3 Attack · Sword Strike, melee', scale_mail: 'Chest armor · +8 Max Health · +2 Armor', round_shield: 'Shield · left hand · +4 Max Health · +1 Armor' }[id] || ''; }
  // the caption: line 1 the name in its rarity colour (+ " ×N" muted), line 2 the summary (DD UI_DESIGN 4.9)
  function setCaption(cw, c) {
    var el = cw.capEl; if (!el) return;
    el.innerHTML = '';
    if (!c) c = { line1: [{ text: 'Bag 22/30 · Gold ' + D.scenarios.A.gold, color: 'text' }], line2: 'DOUBLE-CLICK USE · RIGHT-CLICK MORE · DRAG TO MOVE', micro: true };
    var l1 = h('div.cw-cap1.BodyLabel');
    c.line1.forEach(function (p) { l1.appendChild(h('span', { text: p.text, style: p.color ? { color: col(p.color) } : null })); });
    el.appendChild(l1);
    el.appendChild(h('div.cw-cap2' + (c.micro ? '.MicroDimLabel' : '.MutedLabel') + (c.dim ? '.cw-dim' : ''), { text: c.line2 || '' }));
  }
  function hoverItem(cw, it) {
    if (!it) { setCaption(cw, null); setStrip(cw, null); tryOn(cw, null); return; }
    var l1 = [{ text: it.name, color: 'r-' + it.rarity }];
    if (it.count > 1) l1.push({ text: ' ×' + it.count, color: 'text-muted' });
    setCaption(cw, { line1: l1, line2: it.summary, dim: it.refused || it.blocked });
    setStrip(cw, it.kind === 'gear' && !it.refused ? it.preview : null);
    tryOn(cw, it.kind === 'gear' && !it.refused ? it.slot : null);
  }
  // the try-on: the legal slot lights a 2-px success frame (§15.4 / DD 4.9)
  function tryOn(cw, slot) {
    for (var k in cw.dollSlots) cw.dollSlots[k].classList.toggle('drop-valid', k === slot);
  }
  // the stat strip: HP, Energy, Attack, Armor · STR, DEX, INT, Crit with "» new" while an equippable is hovered
  function setStrip(cw, p) {
    var el = cw.stripEl; if (!el) return;
    el.innerHTML = '';
    p = p || {};
    var A = D.scenarios.A;
    var left = [
      { icon: 'max_health', label: 'HP', base: A.hp + '/' + A.maxHp, next: p.hp ? p.hp[0] + '/' + p.hp[1] : null, better: p.hp && p.hp[1] > A.maxHp },
      { icon: 'max_mana', label: 'Energy', base: A.pool + '/' + A.maxPool, next: p.pool ? p.pool[0] + '/' + p.pool[1] : null, better: true },
      { icon: 'attack', label: 'Attack', base: 11, next: p.attack, better: p.attack > 11 },
      { icon: 'armour', label: 'Armor', base: '3 (15%)', next: p.armor != null ? p.armor + ' (' + p.armor * 5 + '%)' : null, better: p.armor > 3 }
    ];
    var a0 = attrs(ALLOC_A), f0 = fin(a0), crit0 = derive(a0).crit;   // STR 12, DEX 5 (7 − Chilled 2), INT 5, crit 10 %
    var right = [
      { icon: 'strength', label: 'Strength', base: f0.str, next: null },
      { icon: 'dexterity', label: 'Dexterity', base: f0.dex, next: p.dex, better: true },
      { icon: 'intellect', label: 'Intelligence', base: f0.int, next: p.int, better: true },
      { icon: 'crit', label: 'Crit', base: crit0 + '%', next: p.crit != null ? p.crit + '%' : null, better: p.crit > crit0 }
    ];
    [left, right].forEach(function (list, c) {
      list.forEach(function (r, i) {
        var row = at(h('div.cw-srow'), c ? 188 : 0, 15 * i, 184, 15);
        row.appendChild(U.statIcon(r.icon));
        row.appendChild(h('span.cw-slab.MutedLabel', { text: r.label }));
        row.appendChild(delta(r.base, r.next, r.better, 'cw-sval'));
        el.appendChild(row);
      });
    });
  }

  /* =================================================================== STATS (§15.4, §6.8; DD stats_tab_five) */
  function statsPage(cw, page) {
    var S = cw.S, A = D.scenarios.A, o = cw.origin;
    var a0 = attrs(S.alloc), a1 = attrs(S.alloc, S.plan), d0 = derive(a0), d1 = derive(a1), hasPlan = planned(S) > 0;
    var f0 = fin(a0), f1 = fin(a1);   // the final values the rows show (Chilled 2 lowers DEX)
    // header (y 0): "Warden · Level 7 · 45/75 XP"
    var head = at(h('div.cw-head.BodyLabel', h('span', { text: 'Warden' }), h('span.c-muted', { text: DOT }), h('span.c-xp', { text: 'Level ' + A.level }),
      h('span.c-muted', { text: DOT }), h('span.c-muted', { text: A.xp + '/' + A.xpNext + ' XP' })), 0, 0, CW, 15);
    page.appendChild(head);
    // auto row (y 17): [■] Auto-assign points · Focus: Bulwark · STR 2 : DEX 1 : VIT 2 · Next level: DEX, STR
    var autoRow = at(h('div.cw-autorow'), 0, 17, CW, 21);
    var tog = U.toggle('Auto-assign points', S.auto, { state: cw.cfg.hover === 'toggle' ? 'hover' : null });
    tog.classList.add('cw-toggle');
    autoRow.appendChild(tog);
    autoRow.appendChild(h('span.cw-focus.MutedLabel', h('span.c-muted', { text: DOT }), h('span', { text: 'Focus: ' }), h('span.c-text', { text: 'Bulwark' }), h('span', { text: ' · STR 2 : DEX 1 : VIT 2' })));
    // "Next level: DEX, STR" (the allocator run two points ahead) sits at the right of the points row: the auto row has no room
    page.appendChild(autoRow);
    tog.addEventListener('click', function () { toggleAuto(cw); });
    tog.addEventListener('keydown', function (e) { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); toggleAuto(cw); } });
    hoverable(cw, tog, function () {
      return BE.tips.build({ title: 'Auto-assign points', subtitle: S.auto ? 'ON · FOCUS: BULWARK' : 'OFF · YOU SPEND YOUR POINTS',
        sections: [[{ text: 'Each level\'s 2 points follow your focus. Turning auto back on first feeds the attributes that fell behind.' },
          { text: 'Focus: Bulwark · STR 2 : DEX 1 : VIT 2', color: 'text-muted' }]], footer: ['CLICK: TURN ' + (S.auto ? 'OFF' : 'ON') + ' (FREE)'] });
    }, function () { return { x: o.x, y: o.y + 17, w: tog.offsetWidth, h: 15 }; });
    // points row (y 40): ATTRIBUTES · "Points follow your focus" | "2 points to spend" + [Reset] [Apply]
    var pts = at(h('div.cw-pointsrow'), 0, 40, CW, 21);
    pts.appendChild(at(h('div.SectionHeader.cw-sh', { text: 'ATTRIBUTES' }), 0, 4, 112));
    var left = S.unspent - planned(S);
    var ptsText = S.auto ? h('span.MutedLabel', { text: 'Points follow your focus' })
      : left > 0 ? h('span.AccentLabel', { text: left + (left === 1 ? ' point' : ' points') + ' to spend' })
      : h('span.MutedLabel', { text: 'No points to spend' });
    pts.appendChild(at(h('div.cw-ptstext', ptsText), 120, 3));
    // L8's two points are DEX then STR (§6.8's Bulwark cycle, points 13-14), named in the order they are spent, as the
    // level-up log names them (DD points_text: "(Dexterity +1, Strength +1)")
    if (S.auto) pts.appendChild(at(h('div.cw-next.MutedLabel', h('span', { text: 'Next level: ' }), h('span.c-text', { text: A.nextLevel || 'DEX, STR' })), 0, 3, CW));
    var applyBtns = [];
    if (!S.auto) {
      var reset = U.button('Reset', { kind: 'action', w: 49, state: hasPlan ? null : 'disabled' });
      var apply = U.button('Apply', { kind: 'primary', w: 48, state: hasPlan ? null : 'disabled' });
      pts.appendChild(at(reset, 275, 0)); pts.appendChild(at(apply, 328, 0));
      reset.addEventListener('click', function () { if (!planned(S)) return; S.plan = {}; rerender(cw); });
      apply.addEventListener('click', function () { if (!planned(S)) { M.shake(apply, 2); return; } for (var k in S.plan) S.alloc[k] = (S.alloc[k] || 0) + S.plan[k]; S.unspent -= planned(S); S.plan = {}; rerender(cw); });
      applyBtns = [reset, apply];
    }
    page.appendChild(pts);
    // the five attribute rows (y 58 + 22k)
    var rows = [];
    ATTRS.forEach(function (r, k) {
      var v0 = f0[r.k], v1 = f1[r.k], p = S.plan[r.k] || 0;
      var row = at(h('div.cw-attr'), 0, 58 + 22 * k, CW, 22);
      row.appendChild(at(U.statIcon(r.icon), 0, 4));
      row.appendChild(at(h('span.BodyLabel.cw-aname', { text: r.name }), 17, 3));
      // a value a condition lowers shows in danger (its tooltip names the condition)
      var val = at(h('span.BodyLabel.cw-aval' + (v0 < a0[r.k] ? '.c-danger' : ''), { text: String(v0) }), 0, 3, 88);
      row.appendChild(val);
      if (p) row.appendChild(at(h('span.SuccessLabel', { text: '(+' + p + ')' }), 92, 3));
      if (!S.auto) {
        var minus = U.button('', { kind: 'stepper', glyph: 'minus', state: p ? null : 'disabled' });
        var plus = U.button('', { kind: 'stepper', glyph: 'plus', state: left > 0 ? null : 'disabled' });
        row.appendChild(at(minus, 116, 3)); row.appendChild(at(plus, 134, 3));
        plus.addEventListener('click', function () { if (S.unspent - planned(S) <= 0) { M.shake(plus, 2); return; } S.plan[r.k] = (S.plan[r.k] || 0) + 1; rerender(cw); });
        minus.addEventListener('click', function () { if (!S.plan[r.k]) { M.shake(minus, 2); return; } S.plan[r.k]--; rerender(cw); });
        if (left > 0) row._pulse = plus;
      }
      var e0 = effect(r.k, v0), e1 = effect(r.k, v1);
      var eff = at(h('span.BodyLabel.cw-aeff'), 156, 3);
      e0.forEach(function (part, i) {
        if (i) eff.appendChild(h('span.c-muted', { text: DOT }));
        eff.appendChild(delta(part, e1[i] !== part ? e1[i] : null, true));
      });
      row.appendChild(eff);
      page.appendChild(row);
      rows.push(row);
      hoverable(cw, val, function () { return attrTip(r, v0, S); }, function () { return { x: o.x, y: o.y + 58 + 22 * k + 3, w: 88, h: 15 }; });
      cw.hoverEls['attr:' + r.k] = { el: val, rect: { x: o.x, y: o.y + 58 + 22 * k + 3, w: 88, h: 15 } };
    });
    // DERIVED (y 172): two columns (0-184, 192-376), 7 rows at 187 + 14k
    var dh = sectionHeader('DERIVED', 0, 172, CW);
    page.appendChild(dh);
    var L = [
      ['Max Health', d0.maxHp, d1.maxHp, 'max_health'], ['Max Energy', d0.pool, d1.pool, 'max_mana'], ['Energy Regen', fmt1(d0.regen) + '/10 turns', fmt1(d1.regen) + '/10 turns', 'mana_regen'],
      ['Health Regen', '—', '—', 'hp_regen'], ['Armor', '3 · −15%', '3 · −15%', 'armor'], ['Evasion', '—', '—', 'evasion'], ['Guard', '—', '—', 'guard']
    ];
    var Rr = [
      ['Attack', d0.attack, d1.attack, 'attack'], ['Spell Power', '—', '—', 'spell_power'], ['Basic hit', d0.hit, d1.hit, 'hit', ' · melee'],
      ['Crit Chance', d0.crit + '%', d1.crit + '%', 'crit'], ['Crit Damage', '×2', '×2', 'crit_damage'], ['Gold Find', '—', '—', 'gold_find'], [null, 'Equips up to item level 9', null, 'equips']
    ];
    var cols = [at(h('div.cw-dcol'), 0, 187, 184, 98), at(h('div.cw-dcol'), 192, 187, 184, 98)];
    [L, Rr].forEach(function (list, c) {
      list.forEach(function (d, k) {
        var row = at(h('div.cw-drow'), 0, 14 * k, 184, 14);
        if (d[0] == null) row.appendChild(h('span.cw-dfull.BodyLabel', { text: d[1] }));
        else {
          row.appendChild(h('span.cw-dlab.MutedLabel', { text: d[0] }));
          var zero = d[1] === '—';
          var dv = delta(String(d[1]), d[2] !== d[1] ? d[2] : null, true, 'cw-dval' + (zero ? '.c-dim' : ''));
          if (d[4]) dv.appendChild(h('span', { text: d[4] }));
          row.appendChild(dv);
        }
        cols[c].appendChild(row);
        var rect = { x: o.x + (c ? 192 : 0), y: o.y + 187 + 14 * k, w: 184, h: 14 };
        hoverable(cw, row, function () { return derivedTip(d[3], d0, a0); }, function () { return rect; });
        cw.hoverEls['stat:' + d[3]] = { el: row, rect: rect };
      });
      page.appendChild(cols[c]);
    });
    // RESISTS (y 290): "Phys 0 · Fire 0 · Cold −10% · ..." (Chilled 2: −5 % Cold a stack)
    var rh = sectionHeader('RESISTS', 0, 290, CW);
    page.appendChild(rh);
    var res = at(h('div.cw-resists'), 0, 304, CW, 13);
    [['Phys', 0], ['Fire', 0], ['Cold', -10], ['Ltng', 0], ['Pois', 0], ['Shad', 0], ['Holy', 0]].forEach(function (r, i) {
      if (i) res.appendChild(h('span.MicroDimLabel.cw-rsep', { text: '·' }));
      res.appendChild(h('span.' + (r[1] < 0 ? 'MicroDangerLabel' : r[1] > 0 ? 'MicroBoldLabel' : 'MicroDimLabel'), { text: r[0] + ' ' + (r[1] ? (r[1] < 0 ? '−' + (-r[1]) : r[1]) + '%' : '0') }));
    });
    page.appendChild(res);
    hoverable(cw, res, function () {
      return BE.tips.build({ title: 'Resistances', subtitle: 'DAMAGE × (1 − RESISTANCE)', sections: [[{ parts: [{ text: 'Cold −10%', el: 'cold', color: 'danger' }, ': Chilled ×2 (−5% a stack).'] },
        { text: 'Physical, Fire, Lightning, Poison, Shadow, Holy: 0.', color: 'text-muted' }]] });
    }, function () { return { x: o.x, y: o.y + 304, w: res.offsetWidth, h: 13 }; });
    // ACTIVE (y 319): up to 2 condition lines with exact effects
    var ah = sectionHeader('ACTIVE', 0, 319, CW);
    page.appendChild(ah);
    var act = at(h('div.cw-active'), 0, 333, CW, 26);
    act.appendChild(at(h('div.BodyLabel', h('span', { text: 'Nourished 3', style: { color: 'var(--cond-nourished)' } }), h('span', { text: ': heals 6 more HP over 3 turns.' })), 0, 0, CW, 13));
    act.appendChild(at(h('div.BodyLabel', h('span', { text: 'Chilled 2', style: { color: 'var(--cond-chilled)' } }), h('span', { text: ': −2 Dexterity · −10% Cold resistance; loses 1 a turn.' })), 0, 13, CW, 13));
    page.appendChild(act);
    // respec hint (y 359)
    var resp = at(h('div.MutedLabel.cw-respec', { text: 'Respec: drink a Respec Potion (traders sell them for 60 gold).' }), 0, 359, CW, 13);
    page.appendChild(resp);
    cw.groups = [[head, autoRow], [pts].concat(rows), [dh, cols[0], cols[1]], [rh, res, ah, act, resp]];
    cw.statRows = rows;
    cw.applyBtns = applyBtns;
  }
  function rerender(cw) {
    // free commands refresh at once (no page motion); the tab label follows the points
    var tip = cw.P.owner;
    renderPage(cw, false);
    void tip;
  }
  function toggleAuto(cw) {
    var S = cw.S;
    S.auto = !S.auto;
    if (S.auto && S.unspent > 0) {
      // turning auto back on spends every unspent point at once (§6.8); for A's L7 points that is STR, VIT
      S.plan = {};
      S.alloc.str = (S.alloc.str || 0) + 1; S.alloc.vit = (S.alloc.vit || 0) + 1; S.unspent = 0;
    }
    if (S.auto) S.plan = {};
    rerender(cw);
  }
  function attrTip(r, v, S) {
    var T = BE.tips, base = BASE[r.k], al = S.alloc[r.k] || 0;
    var rule = { str: 'Each point: +4% damage with Strength weapons and techniques, and +1 Max Health.', dex: 'Each point: +4% damage with Dexterity weapons, and +1% crit chance on every attack.',
      int: 'Each point: +5% spell damage, and +1 Max Energy.', wil: 'Each point: +5% healing from abilities, and +0.25 Energy Regen.', vit: 'Each point: +3 Max Health.' }[r.k];
    var e = effect(r.k, v), chill = r.k === 'dex' && CHILL ? ' − ' + CHILL + ' Chilled' : '';
    return T.stat({ name: r.name, value: v, stat: r.st, subtitle: 'ATTRIBUTE', breakdown: base + ' Warden' + (al ? ' + ' + al + ' allocated' : '') + chill + ' = ' + v, rule: rule, now: 'Now: ' + e.join(' · ') + '.',
      footer: S.auto ? null : ['[+] / [−]: PLAN A POINT (FREE)', 'APPLY: SPEND THEM'] });
  }
  function derivedTip(key, d, a) {
    var T = BE.tips;
    switch (key) {
      case 'armor': return T.sample('armor_stat');
      case 'max_health': return T.stat({ name: 'Max Health', value: d.maxHp, stat: 'max_health', breakdown: '30 base + 15 from levels + ' + 3 * a.vit + ' from Vitality + ' + a.str + ' from Strength + 12 from gear = ' + d.maxHp });
      case 'max_mana': return T.stat({ name: 'Max Energy', value: d.pool, stat: 'max_mana', breakdown: '10 base + 3 from levels + ' + a.int + ' from Intelligence = ' + d.pool, rule: 'Energy pays for your abilities.' });
      case 'mana_regen': return T.stat({ name: 'Energy Regen', value: fmt1(d.regen) + '/10 turns', stat: 'mana_regen', breakdown: '1.25 base + 3 Warden + ' + fmt1(0.25 * a.wil) + ' from Willpower = ' + fmt1(d.regen), now: 'Now: +1 Energy every ' + fmt1(10 / d.regen) + ' turns.' });
      case 'attack': return T.stat({ name: 'Attack', value: d.attack, stat: 'attack', breakdown: '4 base + 4 Warden + 3 from Sword = 11', rule: 'Adds to every weapon strike and technique.' });
      case 'hit': return T.stat({ name: 'Basic hit', value: d.hit, subtitle: 'SWORD STRIKE · MELEE', breakdown: '(6 + 11) × ' + (1 + a.str * 0.04).toFixed(2) + ' = ' + d.hitExact.toFixed(1), rule: 'Sword: Strength grade B, +4% a point.' });
      case 'crit': return T.stat({ name: 'Crit Chance', value: d.crit + '%', stat: 'crit', breakdown: '5% Sword Strike + ' + fin(a).dex + '% from Dexterity' + (CHILL ? ' (' + a.dex + ', Chilled −' + CHILL + ')' : '') + ' = ' + d.crit + '%',
        rule: 'Every attack adds Dexterity\'s +1% a point to its own crit. A crit deals ×2.' });
      case 'crit_damage': return T.stat({ name: 'Crit Damage', value: '×2', stat: 'crit_damage', breakdown: '×2 base', rule: 'Axes, Deadly and Keen Eye raise it.' });
      case 'equips': return T.stat({ name: 'Equips up to item level 9', value: '', subtitle: 'YOUR LEVEL + 2', breakdown: 'Items of a higher item level can be carried and sold, not worn.', rule: '"Requires level 9: you are level 7."' });
      case 'guard': return T.stat({ name: 'Guard', value: '—', breakdown: 'No guard source.', rule: 'Every hit you take is lower by your Guard.' });
      case 'evasion': return T.stat({ name: 'Evasion', value: '—', stat: 'evasion', breakdown: 'No evasion source.', rule: 'Dodges single-target hostile skills; up to 50%.' });
      case 'hp_regen': return T.stat({ name: 'Health Regen', value: '—', stat: 'hp_regen', breakdown: 'No regeneration source.', rule: 'Food and potions heal; Bloodthirst heals on basic hits.' });
      case 'spell_power': return T.stat({ name: 'Spell Power', value: '—', stat: 'spell_power', breakdown: 'No spell power source.', rule: 'Adds to every spell.' });
      default: return T.stat({ name: 'Gold Find', value: '—', stat: 'gold_find', breakdown: 'No gold find source.', rule: 'of Greed raises it.' });
    }
  }

  /* =================================================================== SKILLS (§15.4, §8.7; DD 4.11) */
  function skillsPage(cw, page) {
    var o = cw.origin;
    var bh = sectionHeader('BASIC ATTACK', 0, 0, CW);
    page.appendChild(bh);
    var basic = at(h('div.cw-skrow.cw-basic'), 0, 17, CW, 34);
    var bslot = h('div.cw-skicon', BE.art('sword', { size: 32 }));
    basic.appendChild(at(bslot, 1, 1));
    basic.appendChild(at(h('div.BodyLabel.cw-sk1', h('span', { text: 'Sword Strike' }), h('span.c-muted', { text: ' · bump or click an enemy' })), 38, 2));
    var critA = derive(attrs(cw.S.alloc)).crit;   // Sword Strike 5 % + DEX 5 (7, Chilled 2) = 10 %
    basic.appendChild(at(h('div.MutedLabel.cw-sk2', h('span', { text: '25 Slashing', style: { color: 'var(--el-slashing)' } }), h('span', { text: ' · crit ' + critA + '% · from Sword (right hand)' })), 38, 17));
    page.appendChild(basic);
    hoverable(cw, basic, function () {
      return BE.tips.build({ title: 'Sword Strike', titleColor: 'el-slashing', icon: 'sword', subtitle: 'BASIC ATTACK · MELEE · FROM SWORD (RIGHT HAND)',
        sections: [[{ text: '25 Slashing to the enemy you bump or click.', el: 'slashing' }, { text: 'Weapon strike: (6 + 11) × 1.48 = 25.2', color: 'text-muted' }, { text: 'Crit ' + critA + '%: 50.' }],
          [{ text: 'Free to use · 1 turn per strike', color: 'text-muted' }]], footer: ['BUMP OR CLICK AN ENEMY'] });
    }, function () { return { x: o.x, y: o.y + 17, w: CW, h: 34 }; });
    var ah = sectionHeader('ABILITIES', 0, 59, CW);
    page.appendChild(ah);
    var list = at(h('div.cw-sklist'), 0, 76, CW, 280);
    var rows = [];
    SKILLS.forEach(function (sk, k) {
      var a = D.abilityIndex[sk.ref];
      var row = at(h('button.ListRow.cw-skrow' + (sk.locked ? '.cw-locked' : ''), { type: 'button' }), 0, 34 * k, CW, 34);
      var ic = h('div.cw-skicon.cw-skslot', BE.abilityIcon(sk.ref, { locked: !!sk.locked }));
      ic.firstChild.classList.add('icon');
      row.appendChild(at(ic, 1, 1));
      var l1 = at(h('div.cw-sk1'), 38, 2, 250, 15);
      l1.appendChild(h('span.BodyLabel.cw-skname', { text: a.name }));
      if (sk.key) l1.appendChild(U.keycap(String(sk.key)));
      else if (!sk.passive && !sk.locked) l1.appendChild(U.keycap('-', 'dim'));
      row.appendChild(l1);
      var chip = U.chip(sk.chip[0], { kind: 'tint', color: col(sk.chip[1]) });
      chip.classList.add('cw-skchip');
      row.appendChild(chip);
      row.appendChild(at(h('div.MutedLabel.cw-sk2', { text: sk.line2 }), 38, 17, 334, 15));
      list.appendChild(row);
      rows.push(row);
      // S7-S8 on the row's icon; the tooltip left of the window
      var rig = BE.hover.slot(ic, { bind: false });
      ic.rig = rig;
      row.addEventListener('pointerenter', function () { row.classList.add('hover'); rig.enter(); });
      row.addEventListener('pointerleave', function () { row.classList.remove('hover'); rig.exit(); });
      row.addEventListener('pointerdown', function () { rig.press(); });
      var rect = { x: o.x, y: o.y + 76 + 34 * k, w: CW, h: 34 };
      hoverable(cw, row, function (shift) { return abilityTip(sk, shift); }, function () { return rect; });
      cw.hoverEls['skill:' + sk.ref] = { el: row, rig: rig, rect: rect };
    });
    page.appendChild(list);
    cw.groups = [[bh, basic], [ah].concat(rows)];
  }

  /* =================================================================== states */
  // the forced look of a state: hover springs at the end of the opening, the tooltip 0.40 s later (§15.5)
  function forceHover(cw, cfg, t0) {
    var hv = cfg.hover;
    if (!hv) return;
    var hud = cw.hud, o = cw.origin;
    var item = null, owner = null, make = null, anchor = null, cursor = null;
    if (hv === 'apply') {   // a button hovered: S9 (1.1 + the tilt kick toward the pointer's side), no tooltip
      var btn = cw.applyBtns && cw.applyBtns[1];
      if (!btn) return;
      BE.after(t0, function () { if (btn.rig) btn.rig.show('hover', 1); });
      if (BE.isStatic) { var c2 = U.cursor('hand', cw.origin.x + 328 + 34, cw.origin.y + 40 + 13); c2.style.visibility = 'hidden'; hud.layers.cursor.appendChild(c2); BE.after(t0, function () { c2.style.visibility = ''; }); }
      return;
    }
    if (hv === 'bow') {
      var sl = cw.bagSlots[BOW_SLOT];
      item = BAG[BOW_SLOT];
      owner = sl;
      anchor = function () { return { x: o.x + 148 + 38 * (BOW_SLOT % 6), y: o.y + 25 + 38 * Math.floor(BOW_SLOT / 6), w: 36, h: 36 }; };
      make = function (shift) { return itemTip(item, shift); };
      var ar = anchor();
      cursor = [ar.x + 22, ar.y + 20];
      BE.after(t0, function () { if (sl.rig) sl.rig.show('hover'); hoverItem(cw, item); });
    } else {
      var he = cw.hoverEls[hv];
      if (!he) return;
      owner = he.el;
      anchor = function () { return he.rect; };
      if (/^skill:/.test(hv)) {
        var sk = SKILLS.filter(function (s) { return 'skill:' + s.ref === hv; })[0];
        make = function (shift) { return abilityTip(sk, shift); };
        BE.after(t0, function () { he.el.classList.add('hover'); if (he.rig) he.rig.enter(); });
        cursor = [he.rect.x + 120, he.rect.y + 12];
      } else if (/^attr:/.test(hv)) {
        var r = ATTRS.filter(function (x) { return 'attr:' + x.k === hv; })[0];
        make = function () { return attrTip(r, fin(attrs(cw.S.alloc))[r.k], cw.S); };
        cursor = [he.rect.x + 80, he.rect.y + 8];
      } else {
        var key = hv.replace(/^stat:/, '');
        make = function () { return derivedTip(key, derive(attrs(cw.S.alloc)), attrs(cw.S.alloc)); };
        cursor = [he.rect.x + 150, he.rect.y + 7];
        BE.after(t0, function () { he.el.classList.add('cw-rowhover'); });
      }
    }
    if (cfg.shift) cw.P.shift = true;
    BE.after(t0, function () { cw.P.show(owner, make, anchor, { delay: 0.40 }); });
    if (cursor && (BE.isStatic || cfg.cursor)) {
      var cur = U.cursor('arrow', cursor[0], cursor[1]);
      cur.style.visibility = 'hidden';
      hud.layers.cursor.appendChild(cur);
      BE.after(t0, function () { cur.style.visibility = ''; });
    }
  }
  // a state literal {id, label, caption, cfg} gets its build and enter
  function withBuild(st) {
    var cfg = st.cfg;
    st.build = function (root, ctx) {
      if (!BE.hud || !BE.tips) { BE.reportError('screen 6: js/hud.js or js/tooltips.js is not loaded'); return; }
      root.classList.add('cw-screen');
      ctx.cw = buildWindow(root, ctx, cfg);
    };
    st.enter = function (ctx) {
      var cw = ctx.cw; if (!cw) return;
      M.windowOpen(cw.win);
      stageSections(cw.groups);
      // the [+] steppers pulse once when points are waiting (DD: 0.4 s)
      if (!cw.S.auto && cw.statRows) cw.statRows.forEach(function (row, i) {
        if (row._pulse && row._pulse.rig) BE.after(0.25 + 0.04 * i, function () { row._pulse.rig.scale.kick(4); });
      });
      forceHover(cw, cfg, 0.25);
    };
    return st;
  }

  BE.screen({
    num: 6, slug: 'character_window', title: 'Character window',
    arrive: 'none',
    live: 'bag_bow',
    states: [
      { id: 'bag_bow', label: 'BAG: Keen Short Bow hovered', cfg: { tab: 0, hover: 'bow' },
        caption: 'BAG tab (I), scenario A: the paperdoll (Sword, Round Shield, Scale Mail; empty slots captioned), the Warden at 64 px, "BAG 22/30" · 137 gold · [Sort], the 6 × 5 grid at pitch 38 (count chips, new dots, the Plate Armor needing level 8 dimmed). The hovered Keen Short Bow: S7-S8 icon spring, its new dot cleared, the caption, the right hand\'s 2-px try-on frame, the stat strip\'s "» new" (HP 71/108 » 71/104: a falling maximum only clamps, DD G10; Attack 11 » 20, Armor 3 » 2, DEX 5 » 13 and Crit 10% » 18%, DEX counting A\'s Chilled 2) and §15.6\'s tooltip left of the window (S11 pop). R replays DD\'s window opening; hover anything, hold Shift, press I / C / S.' },
      { id: 'bag_shift', label: 'BAG: Shift comparison', cfg: { tab: 0, hover: 'bow', shift: true },
        caption: 'The same hover with Shift held: the formula row "(6 + 11) × 1.48 » (5 + 20) × 1.65" appears under Basic hit and the comparison panel "EQUIPPED · RIGHT HAND" (the kit Sword) pops with it. With the window docked right, the pair cannot sit side by side left of the window, so the comparison stacks under the main panel and the main panel slides up (DD place_pair).' },
      { id: 'stats_auto_on', label: 'STATS: Auto-assign on', cfg: { tab: 1, auto: true, hover: 'stat:armor' },
        caption: 'STATS tab (C), Auto-assign on: "Warden · Level 7 · 45/75 XP"; [■] Auto-assign points · Focus: Bulwark · STR 2 : DEX 1 : VIT 2 · Next level: DEX, STR (§6.8\'s 5-level cycle: L8 = points 13-14); "Points follow your focus"; the five attributes with their effects (no steppers): STR 12, DEX 5 in danger (7, lowered by Chilled 2; its tooltip says so), INT 5, WIL 5, VIT 13; DERIVED in two columns (Max Health 108, Crit Chance 10% … "Equips up to item level 9"); RESISTS (Cold −10% from Chilled 2); ACTIVE (Nourished 3, Chilled 2); the respec hint. Armor is hovered: §15.6\'s stat tooltip. Click the toggle to turn auto off.' },
      { id: 'stats_auto_off', label: 'STATS: auto off, 2 points to spend', cfg: { tab: 1, auto: false, hover: 'attr:str' },
        caption: 'Auto-assign off at level 7 with the 2 level-up points unspent (the L6 allocation: STR 11, DEX 7 (5 under Chilled 2), VIT 12; Max HP 104): "STATS · C (2)", "2 points to spend" in accent, the [+] steppers pulse once, [Reset] and [Apply] disabled until a plan exists. The Strength value is hovered with its formula tooltip. Click [+] to plan, [−] to take a planned point back.' },
      { id: 'stats_plan', label: 'STATS: auto off, 2 points planned', cfg: { tab: 1, auto: false, plan: { str: 1, vit: 1 }, hover: 'apply' },
        caption: 'The 2 points planned (STR +1, VIT +1, the points auto would give; free): "(+1)" in success, every changed value previews "» new" (Strength +44% » +48% · +11 » +12 HP, Vitality +36 » +39 HP, Max Health 104 » 108, Basic hit 24 » 25), "No points to spend", [Reset] and [Apply] enabled, Apply hovered (S9: 1.1 with the tilt kick); Apply commits (free) and lands on scenario A.' },
      { id: 'skills', label: 'SKILLS', cfg: { tab: 2, hover: 'skill:charge' },
        caption: 'SKILLS tab (S): BASIC ATTACK (Sword Strike · 25 Slashing · crit 10%: 5% + DEX 5 under Chilled 2 · from Sword), then the abilities in unlock order: Shield Bash [1] READY, Bloodthirst PASSIVE, Charge [2] READY IN 2 ("3 Energy · cooldown 4 · range 1-4 · learned at level 5"), then the locked rows dimmed: Second Wind LEVEL 8 ("Unlocks at level 8 — 1 level to go"), Cleave LEVEL 11. Charge is hovered: the row lights, its icon springs (S7-S8) and §8.11\'s tooltip pops left of the window ("Crit 15%": its own 10% + DEX 5, §7.5; "Cooldown: 2 turns left.", as the hotbar\'s slot 2 sweep shows).' }
    ].map(withBuild)
  });
})();
