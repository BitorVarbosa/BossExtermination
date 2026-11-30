/* =====================================================================================================================
   Screen 11 · Trader panel — the Character window's TRADE tab. GDD §15.4 (window and TRADE rects), §13.6 (traders:
   stock, prices, selling, buyback, rumors), §9.15 (prices), §15.6 (trader tooltip lines), §16.11 (DD window motion),
   §16.2 S7-S10 (slot, button and tab springs).
   Scenario A (Warden L7, 137 gold, Lair Intel 2) at Marta's stall in Stonewatch Fells: the window docks RIGHT at
   490 x 412 (396 grown left by the TRADE tab), tabs "BAG · I", "STATS · C", "SKILLS · S", "TRADE · MARTA" (selected; the
   others one click away). Content 470 x 372 at §15.4's rects: header (0, 0, 470, 15), wares (0, 19, 228, 49), supplies
   (0, 72, 228, 49), rumor (0, 125, 228, 36), details (0, 166, 228, 150), bag header (242, 0) + grid (242, 19, 228, 190),
   sell box (242, 214, 228, 102), "Sold this visit" (0, 322, 470, 50).
   The state shows a SOLD ware, the selected unaffordable ware ("PRICE 140 · YOU HAVE 137", [Need 3 more]), the selected
   bag item ("SELLS FOR 9", [Sell · Enter]) and 2 buyback items. Motion: DD's window opening (fade 0.08 s + SNAP from
   4 px), sections staged 0.03 s apart (none after 0.10 s), Marta's wares popping onto the stall (S7 scale on 300/10);
   every slot springs on hover (S7-S8), buttons on S9, tabs on S10. Live: click selects, double-click / Enter buys or
   sells, buyback slots buy back; tooltips (§15.6 trader lines) beside the window; Esc closes the window.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui, M = BE.motion;
  function kit() { var s = BE.screens[10]; return s && s.kit; }
  var DOT = ' · ';
  var TRADER = 'Marta';

  /* ------------------------------------------------------------------ the stall (A: an R2 trader, item level <= 9) */
  // prices: value × 125 % × jitter (90-110), rounded half up (§9.15); value = base × (100 + 15 Σ tiers) / 100 ×
  // 1.045^(IL − 1). The Round Shield of the Ox (Uncommon, IL 9: value round(55 × 1.30 × 1.4221) = 102) at jitter 110 %
  // costs round(102 × 1.25 × 1.10) = 140 g: §15.9's "Need 3 more" at 137 gold (an Uncommon tops out at 140 g by IL 9).
  // IF EQUIPPED is A's Warden: Max HP 108, Attack 11, VIT 13 (STR 12, DEX 7, VIT 13; §6.8).
  function wares() {
    return [
      { name: 'Sword', art: 'sword', rarity: 'common', type: 'Sword', slot: 'Right hand', il: 5, price: 31,   // §13.6's worked example (jitter 104 %)
        stats: ['+7 Attack'], weapon: 'Strength weapon · grade B', basic: { name: 'Sword Strike', range: 'melee', detail: '6 Slashing · crit 5%' },
        eq: [['Attack', 11, 15, 'attack'], ['Basic hit', 25, 31]], requires: 3 },
      { name: 'Round Shield of the Ox', art: 'round_shield', rarity: 'uncommon', type: 'Round Shield', slot: 'Left hand', il: 9, price: 140,
        // Max HP round(4 × 1.05 × 14 / 6) = 10, Armor 1, Attack 1 (Uncommon); of the Ox T2: VIT +2 (3 Max HP each):
        // 108 − 4 (kit shield) + 10 + 6 = 120
        stats: ['+10 Max Health', '+1 Armor', '+1 Attack'], props: [{ name: 'of the Ox', text: '+2 Vitality', stat: 'vitality' }],
        eq: [['Max Health', 108, 120, 'max_health'], ['Attack', 11, 12, 'attack'], ['Vitality', 13, 15, 'vitality']], requires: 7, selected: true },
      { name: 'Elusive Cloak', art: 'cloak', rarity: 'uncommon', type: 'Cloak', slot: 'Cape', il: 7, price: 109, sold: true,
        stats: ['+9 Max Health', '+3% Evasion'], props: [{ name: 'Elusive', text: '+3% Evasion', stat: 'evasion' }], requires: 5 },
      { name: 'Magic Staff', art: 'magic_staff', rarity: 'common', type: 'Magic Staff', slot: 'Right hand', il: 8, price: 32,
        stats: ['+10 Spell Power', '+1 Intelligence', '+2 Max Mana'], basic: { name: 'Fists', range: 'melee', detail: '3 Slashing · crit 0%' },
        eq: [['Attack', 11, 8, 'attack'], ['Basic hit', 25, 16]], requires: 6 },
      { name: 'Robe of Clarity', art: 'robe', rarity: 'uncommon', type: 'Robe', slot: 'Chest', il: 7, price: 115,
        stats: ['+11 Max Health', '+2 Intelligence', '+5 Max Mana'], props: [{ name: 'of Clarity', text: '+1 Mana Regen', stat: 'mana_regen' }],
        eq: [['Max Health', 108, 111, 'max_health'], ['Armor', 3, 1, 'armor']], requires: 5 },
      { name: 'Scale Mail', art: 'scale_mail', rarity: 'common', type: 'Mail', slot: 'Chest', il: 9, price: 36,
        stats: ['+19 Max Health', '+2 Armor'], eq: [['Max Health', 108, 119, 'max_health']], requires: 7 }
    ];
  }
  function supplies() {   // fixed prices = the item's value, stock chips (§13.6)
    return [
      { name: 'Health Potion', art: 'health_potion', stock: 5, price: 12, use: 'Drink: heals 30% of Max HP (32).', kind: 'potion' },
      { name: 'Energy Tonic', art: 'energy_tonic', stock: 3, price: 14, use: 'Drink: restores 30% of your Energy (5).', kind: 'tonic' },
      { name: 'Bread', art: 'bread', stock: 10, price: 3, use: 'Eat: heals 10% of Max HP (11) over 5 turns.', kind: 'food' },
      { name: 'Scroll of Recall', art: 'scroll_of_recall', short: 'RECALL', stock: 2, price: 18, use: 'Read: teleports you to the Hunter\'s Camp or a fountain that is not scorched.', kind: 'scroll' },
      { name: 'Respec Potion', art: 'item:respec_potion', short: 'RESPEC', stock: 1, price: 60, use: 'Drink: refunds every allocated attribute point.', kind: 'potion', rarity: 'uncommon' }
    ];
  }
  // A's bag is screen 6's 22-item bag (same order and slots), after this visit's trades: the Leather Armor sold first
  // (its slot then took the Elusive Cloak bought here: DD fills the first free slot), then the Wizard Hat sold (its slot
  // stays empty: DD keeps slots). 21/30. Sale = max(1, floor(value × 40 %)), value = base × (100 + 15 Σ tiers) / 100 ×
  // 1.045^(IL − 1) (§9.5, §9.15); valuables at 100 %; quest items cannot be sold (§13.6).
  function bag() {
    return [
      { name: 'Magic Staff', art: 'magic_staff', rarity: 'common', type: 'Magic Staff', slot: 'Right hand', il: 6, sells: 10,                  // value 25
        stats: ['+8 Spell Power', '+1 Intelligence', '+2 Max Energy'], basic: { name: 'Fists', range: 'melee', detail: '3 Slashing · crit 0%' } },
      { name: 'Elusive Cloak', art: 'cloak', rarity: 'uncommon', type: 'Cloak', slot: 'Cape', il: 7, sells: 37, isNew: true,                     // value 93, bought here
        stats: ['+9 Max Health', '+3% Evasion'], props: [{ name: 'Elusive', text: '+3% Evasion', stat: 'evasion' }] },
      { name: 'Plate Armor', art: 'plate_armor', short: 'PLATE', rarity: 'common', type: 'Plate Armor', slot: 'Chest', il: 10, sells: 12,       // value 30
        stats: ['+20 Max Health', '+3 Armor', '−3% Evasion'], requires: 8 },
      { name: 'Robe', art: 'robe', rarity: 'common', type: 'Robe', slot: 'Chest', il: 4, sells: 9, selected: true,                              // value 23
        stats: ['+8 Max Health', '+1 Intelligence', '+3 Max Energy'] },
      null,   // the Wizard Hat's slot (sold)
      { name: 'Restoration Draught', art: 'restoration_draught', short: 'RESTO', rarity: 'uncommon', kind: 'potion', n: 1, sells: 10,
        use: 'Drink: heals 25% of Max HP (26) and restores 25% of your Energy (5).' },
      { name: 'Potion of Might', art: 'potion_of_might', short: 'MIGHT', rarity: 'uncommon', kind: 'potion', n: 1, sells: 8,
        use: 'Drink: Might ×5: +5 Attack, fading by 1 a turn.' },
      { name: 'Energy Tonic', art: 'energy_tonic', kind: 'tonic', n: 2, sells: 5, use: 'Drink: restores 30% of your Energy (5).' },
      { name: 'Health Potion', art: 'health_potion', kind: 'potion', n: 3, sells: 4, use: 'Drink: heals 30% of Max HP (32).', warn: 'On your hotbar (key 9).' },
      { name: 'Potion of Cold Resistance', art: 'potion_of_cold_resistance', short: 'COLD', kind: 'potion', n: 2, sells: 6,
        use: 'Drink: Resist Cold ×8: +40% Cold resistance, fading by 5% a turn.' },
      { name: 'Keen Short Bow', art: 'short_bow', rarity: 'rare', type: 'Short Bow', slot: 'Right hand', il: 7, sells: 114, isNew: true,      // value 285
        stats: ['+10 Attack', '+3 Dexterity'], weapon: 'Dexterity weapon · grade A', basic: { name: 'Shoot', range: 'range 5', detail: '5 Slashing · crit 5%' },
        props: [{ name: 'Keen', text: '+2 Attack, +2 Dexterity', stat: 'attack' }, { name: 'of the Fox', text: '+3 Dexterity', stat: 'dexterity' }], requires: 5 },
      { name: 'Potion of Fire Resistance', art: 'potion_of_fire_resistance', short: 'FIRE', kind: 'potion', n: 1, sells: 6,
        use: 'Drink: Resist Fire ×8: +40% Fire resistance, fading by 5% a turn.' },
      { name: 'Scroll of Magic Mapping', art: 'scroll_of_magic_mapping', short: 'MAP', rarity: 'uncommon', kind: 'scroll', n: 1, sells: 10,
        use: 'Read: maps every cell within 20 cells and the static things in it.' },
      { name: 'Scroll of Recall', art: 'scroll_of_recall', short: 'RECALL', kind: 'scroll', n: 1, sells: 7,
        use: 'Read: teleports you to the Hunter\'s Camp or a fountain that is not scorched.' },
      { name: 'Honeycomb', art: 'honeycomb', short: 'HONEY', rarity: 'uncommon', kind: 'food', n: 1, sells: 2, use: 'Eat: heals 18% of Max HP (19) over 5 turns.' },
      { name: 'Meat Ration', art: 'meat_ration', short: 'RATION', rarity: 'uncommon', kind: 'food', n: 1, sells: 3, use: 'Eat: heals 25% of Max HP (26) over 5 turns.' },
      { name: 'Apple', art: 'apple', short: 'APPLE', kind: 'food', n: 3, sells: 1, use: 'Eat: heals 8% of Max HP (8) over 5 turns.' },
      { name: 'Bread', art: 'bread', kind: 'food', n: 2, sells: 1, use: 'Eat: heals 10% of Max HP (11) over 5 turns.', warn: 'On your hotbar (key 8).' },
      { name: 'Cheese', art: 'cheese', short: 'CHEESE', kind: 'food', n: 2, sells: 1, use: 'Eat: heals 12% of Max HP (13) over 5 turns.' },
      { name: 'Raw Meat', art: 'raw_meat', kind: 'food', n: 3, sells: 1, isNew: true, use: 'Eat: heals 15% of Max HP (16) over 5 turns.' },
      { name: 'Coin Sack', art: 'coin_sack', short: 'SACK', kind: 'valuable', n: 1, sells: 25, stack: 10 },
      { name: 'Iron Ore', art: 'iron_ore', short: 'ORE', n: 2, quest: true, kind: 'quest item', isNew: true }
    ];
  }
  function bagCount(list) { return list.filter(Boolean).length; }
  function buyback() {   // newest first; bought back at the price received (screen 6's Wizard Hat IL 5 and Leather Armor IL 3)
    return [
      { name: 'Wizard Hat', art: 'wizard_hat', rarity: 'common', type: 'Wizard Hat', slot: 'Head', il: 5, back: 9,                              // value 24
        stats: ['+1 Intelligence', '+2 Max Energy'] },
      { name: 'Leather Armor', art: 'leather_armor', rarity: 'common', type: 'Leather Armor', slot: 'Chest', il: 3, back: 8,                     // value 22
        stats: ['+11 Max Health', '+1 Armor', '+2% Evasion'] }
    ];
  }
  // the details column: "name, item level" (§15.4) -> "UNCOMMON · ITEM LEVEL 9"; the sell box: "COMMON SHORT BOW · ITEM LEVEL 5"
  function subOf(it, short) {
    if (it.type) return ((short ? it.rarity : it.rarity + ' ' + it.type) + DOT + 'item level ' + it.il).toUpperCase();
    if (it.quest) return 'QUEST ITEM' + DOT + 'STACK ' + it.n + '/10';
    return ((it.rarity || 'common') + ' ' + (it.kind || 'item')).toUpperCase() + (it.n || it.stock ? DOT + 'STACK ' + (it.n || it.stock) : '');
  }

  /* ------------------------------------------------------------------ tooltips (§15.6 trader lines; BE.tips) */
  function tipFor(it, ctxKind, purse) {
    var T = BE.tips;
    if (!T) return null;
    if (it.type) {
      var m = { name: it.name, rarity: it.rarity, type: it.type, slot: it.slot, itemLevel: it.il, art: it.art, stats: it.stats || [],
        weapon: it.weapon, basic: it.basic, properties: it.props, requires: it.requires, heroLevel: 7, context: ctxKind };
      if (it.eq) m.ifEquipped = it.eq.map(function (e) { return e[0] === 'Basic hit' ? { label: e[0], before: e[1], after: e[2] } : { stat: e[3], label: e[0], before: e[1], after: e[2] }; });
      if (ctxKind === 'trade') { m.price = it.price; m.carry = purse; if (it.sold) { m.price = null; m.tradeLines = [{ text: 'Sold out.', color: 'danger' }]; m.footer = null; } }
      if (ctxKind === 'sell') { m.sells = it.sells; m.ifEquipped = null; }
      if (ctxKind === 'buyback') { m.buyback = it.back; m.ifEquipped = null; }
      return T.item(m);
    }
    if (it.kind === 'quest item') return T.build({ title: it.name, titleSuffix: ' ×' + it.n, icon: it.art, subtitle: 'QUEST ITEM' + DOT + 'STACK ' + it.n + '/10',
      sections: [[{ text: 'For Ore for the Forge (Old Miner Bram).', color: 'accent' }, { text: TRADER + ' won\'t take that.', color: 'danger' }]] });
    var c = { name: it.name, art: it.art, rarity: it.rarity || 'common', kind: it.kind === 'valuable' ? 'valuable' : it.kind, count: it.n || null, stack: it.stack || (it.kind === 'food' ? 9 : 5),
      use: it.use || (it.kind === 'valuable' ? 'Open: a handful of gold, or sell it whole.' : it.kind === 'food' ? 'Eat: heals over 5 turns.' : 'Use: 1 turn.'), context: ctxKind };
    if (ctxKind === 'trade') { c.price = it.price; c.carry = purse; c.footer = ['DOUBLE-CLICK: BUY (FREE)']; }
    if (ctxKind === 'sell') { c.sells = it.sells; c.footer = ['DOUBLE-CLICK: SELL (FREE)', 'RIGHT-CLICK: MORE']; }
    return T.consumable(c);
  }

  /* ------------------------------------------------------------------ building blocks */
  function priceChip(text, cls) { return h('div.tr-price' + (cls ? '.' + cls : ''), { text: text }); }
  function slotFor(it, o) {
    o = o || {};
    var sl = U.slot({ kind: 'bag', art: it.art, rarity: it.type ? it.rarity : (it.rarity === 'uncommon' ? 'uncommon' : null), count: o.count, isNew: it.isNew,
      state: o.state, short: it.short || it.name.split(' ')[0].slice(0, 6).toUpperCase() });
    sl.setAttribute('tabindex', '0');
    sl.item = it;
    return sl;
  }

  function build(root, ctx) {
    var K = kit();
    if (!K) { BE.reportError('screen 11: the POI kit of screen 10 is not loaded'); return; }
    var A = ctx.scenario('A');
    var st = { purse: A.gold, wares: wares(), supplies: supplies(), bag: bag(), buyback: buyback(), ware: null, bagSel: null };
    var hud = K.run(root, ctx, { mapHud: true, docks: { right: 490 }, feature: { key: 'E', text: 'Trade with ' + TRADER },
      patch: { calm: true, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
      log: [{ t: TRADER + ' the trader has set out her wares here.', old: true }, { t: TRADER + ' spreads out her wares.' },
        { t: 'You sell the Leather Armor. (+8 gold)' }, { t: 'You buy the Elusive Cloak. (−109 gold)' }, { t: 'You sell the Wizard Hat. (+9 gold)' }] });
    if (!hud) return;
    var marta = K.addPoi(hud, 'npc:trader', -1, 0, { label: 'trader' });

    // the Character window, RIGHT dock, 490 x 412 with the TRADE tab (§15.4)
    var win = U.gameWindow({ dock: 'right', w: 490, h: 412, tabs: ['BAG · I', 'STATS · C', 'SKILLS · S', 'TRADE · ' + TRADER.toUpperCase()], selectedTab: 3, focused: true });
    win.classList.add('tr-window');
    hud.layers.windows.appendChild(win);
    var C = BE.at(h('div.tr-content'), 5, 5, 470, 372);
    win.body.appendChild(C);
    var tabTrade = win.bar.children[3];

    // header (0, 0, 470, 15): the stall's name, the bag header at 242, the purse at the right
    var purseEl = h('span.GoldLabel.tr-purse', { text: String(st.purse) });
    var bagCountEl = h('span.tr-bagcount', { text: 'BAG ' + bagCount(st.bag) + '/30' });
    var header = BE.at(h('div.SectionHeader.tr-header', h('span', { text: TRADER.toUpperCase() + '\'S STALL' })), 0, 0, 470, 15);
    header.appendChild(BE.at(bagCountEl, 242, 0));
    header.appendChild(h('span.tr-carry', h('span', { text: 'YOU CARRY ' }), purseEl, h('span', { text: ' GOLD' })));
    C.appendChild(header);

    // wares (0, 19, 228, 49): 6 slots at pitch 38 with 13-px price chips
    var waresEl = BE.at(h('div.tr-row'), 0, 19, 228, 49);
    st.wares.forEach(function (w, k) {
      var sl = slotFor(w, { state: w.selected ? 'selected' : null });
      if (w.sold) sl.classList.add('tr-sold');
      BE.at(sl, 38 * k, 0);
      waresEl.appendChild(sl);
      var chip = w.sold ? priceChip('SOLD', 'BadgeSold') : priceChip(String(w.price), w.price > st.purse ? 'danger' : null);
      BE.at(chip, 38 * k, 36, 36, 13);
      waresEl.appendChild(chip);
      w.el = sl; w.chip = chip;
    });
    C.appendChild(waresEl);

    // supplies (0, 72, 228, 49): stock chips, fixed prices
    var supEl = BE.at(h('div.tr-row'), 0, 72, 228, 49);
    st.supplies.forEach(function (s, k) {
      var sl = slotFor(s, { count: s.stock });
      BE.at(sl, 38 * k, 0); supEl.appendChild(sl);
      var chip = priceChip(String(s.price)); BE.at(chip, 38 * k, 36, 36, 13); supEl.appendChild(chip);
      s.el = sl; s.chip = chip;
    });
    C.appendChild(supEl);

    // rumor (0, 125, 228, 36): the sealed-scroll slot + "Rumor · 40 g · +1 Lair Intel" (hunt)
    var scroll = BE.art('glyph:rumor_note', { size: 24, short: 'scroll' });
    var rumorSlot = h('div.ItemSlot.tr-rumorslot', h('div.icon.tr-rumoricon', scroll), h('div.ring'));
    rumorSlot.rig = BE.hover.slot(rumorSlot);
    rumorSlot.setAttribute('tabindex', '0');
    var rumor = BE.at(h('div.tr-rumor', BE.at(rumorSlot, 0, 0),
      BE.at(h('div.BodyLabel.tr-rumortext', h('span', { text: 'Rumor' }), h('span.MutedLabel', { text: DOT }), h('span.GoldLabel', { text: '40 g' }),
        h('span.MutedLabel', { text: DOT }), h('span.HuntLabel', { text: '+1 Lair Intel' })), 44, 3),
      BE.at(h('div.MicroDimLabel', { text: 'LAIR INTEL 2 → 3 · DOUBLE-CLICK: BUY' }), 44, 20)), 0, 125, 228, 36);
    C.appendChild(rumor);

    // details (0, 166, 228, 150): the selected ware
    var details = BE.at(h('div.InsetPanel.tr-details'), 0, 166, 228, 150);
    C.appendChild(details);
    // bag grid (242, 19, 228, 190): 30 slots, 6 × 5, pitch 38
    var grid = BE.at(h('div.tr-grid'), 242, 19, 228, 190);
    var cells = [];
    for (var i = 0; i < 30; i++) {
      var it = st.bag[i];
      var cell = it ? slotFor(it, { count: it.n > 1 ? it.n : null, state: it.selected ? 'selected focus' : null }) : U.slot({ kind: 'bag' });
      BE.at(cell, 38 * (i % 6), 38 * Math.floor(i / 6));
      grid.appendChild(cell); cells.push(cell);
      if (it) it.el = cell;
    }
    C.appendChild(grid);
    // sell box (242, 214, 228, 102)
    var sellBox = BE.at(h('div.InsetPanel.tr-sell'), 242, 214, 228, 102);
    C.appendChild(sellBox);
    // sold this visit (0, 322, 470, 50): <= 10 buyback slots, newest first
    var sold = BE.at(h('div.tr-sold-strip'), 0, 322, 470, 50);
    sold.appendChild(BE.at(h('div.SectionHeader.tr-soldhead', h('span', { text: 'SOLD THIS VISIT' }), h('span.tr-soldhint', { text: 'CLICK: BUY BACK · CLEARED WHEN YOU LEAVE' })), 0, 0, 470, 13));
    var backCells = [];
    for (var b = 0; b < 10; b++) { var bc = U.slot({ kind: 'bag' }); BE.at(bc, 38 * b, 14); sold.appendChild(bc); backCells.push(bc); }
    C.appendChild(sold);

    /* ---- renderers ---- */
    function eqRows(it) {
      return (it.eq || []).slice(0, 4).map(function (e) {
        var d = e[2] - e[1];
        return h('div.tr-eq', e[3] ? U.statIcon(BE.tips && BE.tips.STATS[e[3]] ? BE.tips.STATS[e[3]][0] : e[3]) : null,
          h('span.BodyLabel', { text: e[0] + '  ' + e[1] + ' » ' + e[2] + '  ' }), h('span.' + (d > 0 ? 'SuccessLabel' : d < 0 ? 'DangerLabel' : 'MutedLabel'), { text: (d > 0 ? '+' : d < 0 ? '−' : '') + Math.abs(d) }));
      });
    }
    function renderDetails() {
      details.innerHTML = '';
      var it = st.ware;
      if (!it) { details.appendChild(h('div.MicroDimLabel.tr-empty', { text: 'CLICK A WARE TO SEE IT HERE' })); return; }
      details.appendChild(h('div.TipTitle.tr-dname', { text: it.name, style: { color: 'var(--r-' + (it.rarity || 'common') + ')' } }));
      details.appendChild(h('div.TipSubtitle.tr-dsub', { text: subOf(it, true) }));
      if (it.eq && it.eq.length) { details.appendChild(h('div.SectionHeader.tr-dhead', { text: 'IF EQUIPPED' })); eqRows(it).forEach(function (r) { details.appendChild(r); }); }
      else if (it.use) details.appendChild(h('div.BodyLabel.tr-use', { text: it.use }));
      var short = it.price - st.purse;
      details.appendChild(h('div.tr-pricerow', h('span.' + (short > 0 ? 'DangerLabel' : 'GoldLabel'), { text: 'PRICE ' + it.price }), h('span.MutedLabel', { text: DOT + 'YOU HAVE ' + st.purse })));
      var blocker = it.sold ? 'Sold out' : short > 0 ? 'Need ' + short + ' more' : bagCount(st.bag) >= 30 ? 'No room' : null;
      var buy = K.button(blocker || 'Buy · Enter', { kind: 'primary', state: blocker ? 'disabled' : null });
      buy.classList.add('tr-buy'); if (blocker) buy.classList.add('tr-blocked');
      buy.addEventListener('click', function () { doBuy(it); });
      details.appendChild(buy);
      st.buyBtn = buy;
    }
    function renderSell() {
      sellBox.innerHTML = '';
      var it = st.bagSel;
      if (!it) { sellBox.appendChild(h('div.MicroDimLabel.tr-empty', { text: 'CLICK A BAG ITEM TO SELL IT' })); return; }
      sellBox.appendChild(h('div.BodyLabel.tr-sname', { text: it.name + (it.n > 1 ? ' ×' + it.n : ''), style: { color: 'var(--r-' + (it.rarity || 'common') + ')' } }));
      sellBox.appendChild(h('div.TipSubtitle', { text: subOf(it) }));
      if (it.quest) { sellBox.appendChild(h('div.DangerLabel.tr-sellsfor', { text: TRADER + ' won\'t take that.' })); }
      else {
        sellBox.appendChild(h('div.GoldLabel.tr-sellsfor', { text: 'SELLS FOR ' + it.sells }));
        if (it.warn) sellBox.appendChild(h('div.WarningLabel.tr-warn', { text: it.warn }));
      }
      var sell = K.button('Sell · Enter', { kind: 'primary', state: it.quest ? 'disabled' : null });
      sell.classList.add('tr-sellbtn');
      sell.addEventListener('click', function () { doSell(it); });
      sellBox.appendChild(sell);
      st.sellBtn = sell;
    }
    function renderBuyback() {
      backCells.forEach(function (c, i) {
        var it = st.buyback[i], fresh = it ? slotFor(it, {}) : U.slot({ kind: 'bag' });
        if (it) { fresh.appendChild(h('span.tr-back', { text: String(it.back) })); wireBuyback(fresh, it); }
        BE.at(fresh, 38 * i, 14);
        c.parentNode.replaceChild(fresh, c); backCells[i] = fresh;
      });
    }
    function refreshPrices() {
      purseEl.textContent = String(st.purse);
      st.wares.forEach(function (w) { if (!w.sold) w.chip.className = 'tr-price' + (w.price > st.purse ? ' danger' : ''); });
    }

    /* ---- live trading: every transaction is free and immediate (§13.6) ---- */
    function selectWare(it) {
      st.wares.concat(st.supplies).forEach(function (w) { if (w.el) w.el.classList.remove('selected'); });
      it.el.classList.add('selected'); st.ware = it; renderDetails();
      if (!BE.off()) K.stage(details, 0, 2);
    }
    function selectBag(it) {
      st.bag.forEach(function (b2) { if (b2 && b2.el) b2.el.classList.remove('selected', 'focus'); });
      it.el.classList.add('selected'); st.bagSel = it; renderSell();
      if (!BE.off()) K.stage(sellBox, 0, 2);
    }
    function countTo(from, to) { M.countUp(purseEl, from, to, 0.4); var sb = hud.rows.H5 && hud.rows.H5.querySelector('.GoldLabel'); if (sb) { M.countUp(sb, from, to, 0.4); M.hop(sb); } }
    // §16.6 trade flights: the item's 32-px icon flies from its slot to the slot that receives it in 0.25 s (a 10-px lift)
    // inside the window, then the receiving slot's icon pops (S7) with S8's kick. Interface motion Off: it lands at once.
    function slotRect(el) { var r = BE.rectIn(el, C); return { x: r.x, y: r.y }; }
    function fly(fromRect, toEl, it, done) {
      var ic = toEl.querySelector('.icon');
      if (BE.off() || !fromRect) { if (done) done(); return; }
      if (ic) ic.style.visibility = 'hidden';
      var to = slotRect(toEl), flyer = BE.art(it.art, { size: 32, short: it.short || it.name.split(' ')[0].slice(0, 6).toUpperCase() });
      flyer.classList.add('tr-flyer');
      BE.at(flyer, fromRect.x + 2, fromRect.y + 2, 32, 32);
      C.appendChild(flyer);
      var b = BE.body(flyer, { pivot: '50% 50%' }), dx = to.x - fromRect.x, dy = to.y - fromRect.y;
      BE.tween({ dur: 0.25, ease: BE.ease.inOutQuad, update: function (k) { b.set('x', Math.round(dx * k)); b.set('y', Math.round(dy * k - 10 * Math.sin(Math.PI * k))); },
        done: function () { flyer.remove(); if (ic) { ic.style.visibility = ''; K.popIcon(ic, 0); } M.knock(toEl, 1, 0, 1); if (done) done(); } });
    }
    function freeSlot() { for (var i = 0; i < 30; i++) if (!st.bag[i]) return i; return -1; }
    function doBuy(it) {
      if (!it || it.sold || it.price > st.purse || freeSlot() < 0) { if (st.buyBtn) M.shake(st.buyBtn, 2); return; }
      var from = st.purse; st.purse -= it.price; countTo(from, st.purse);
      var got = { name: it.name, art: it.art, short: it.short, rarity: it.rarity, type: it.type, slot: it.slot, il: it.il, n: it.stock ? 1 : null, kind: it.kind, use: it.use,
        stats: it.stats, props: it.props, weapon: it.weapon, basic: it.basic, requires: it.requires,
        sells: it.type ? Math.max(1, Math.floor(it.price / 1.25 * 0.4)) : Math.max(1, Math.floor(it.price * 0.4)), isNew: true };
      var src = slotRect(it.el);
      if (it.stock) { it.stock--; var cnt = it.el.querySelector('.slot-count'); if (cnt) cnt.textContent = String(it.stock); if (!it.stock) { it.sold = true; it.chip.className = 'tr-price BadgeSold'; it.chip.textContent = 'SOLD'; it.el.classList.add('tr-sold'); } }
      else { it.sold = true; it.chip.className = 'tr-price BadgeSold'; it.chip.textContent = 'SOLD'; it.el.classList.add('tr-sold'); }
      addToBag(got, src);
      refreshPrices(); renderDetails();
      hud.addLog({ t: 'You buy the ' + it.name + '. (−' + it.price + ' gold)' });
    }
    // a new item takes the first free slot (DD Inventory.add)
    function addToBag(got, fromRect) {
      var i = freeSlot(); if (i < 0) return;
      st.bag[i] = got;
      var old = cells[i];
      var cell = slotFor(got, { count: got.n > 1 ? got.n : null });
      BE.at(cell, 38 * (i % 6), 38 * Math.floor(i / 6));
      old.parentNode.replaceChild(cell, old); cells[i] = cell; got.el = cell;
      wireBag(cell, got);
      if (fromRect) fly(fromRect, cell, got);
      else { var ic = cell.querySelector('.icon'); if (ic) K.popIcon(ic, 0); }
      bagCountEl.textContent = 'BAG ' + bagCount(st.bag) + '/30';
    }
    // selling empties the item's slot (DD keeps slots: the grid never closes up); the item flies to "Sold this visit"
    function doSell(it) {
      if (!it || it.quest) { if (st.sellBtn) M.shake(st.sellBtn, 2); return; }
      var from = st.purse; st.purse += it.sells; countTo(from, st.purse);
      var idx = st.bag.indexOf(it), src = slotRect(it.el);
      st.bag[idx] = null;
      var empty = U.slot({ kind: 'bag' });
      BE.at(empty, 38 * (idx % 6), 38 * Math.floor(idx / 6));
      cells[idx].parentNode.replaceChild(empty, cells[idx]); cells[idx] = empty;
      st.buyback.unshift({ name: it.name, art: it.art, short: it.short, rarity: it.rarity, type: it.type, slot: it.slot, il: it.il, back: it.sells, n: it.n, kind: it.kind,
        sells: it.sells, use: it.use, stats: it.stats, props: it.props, weapon: it.weapon, basic: it.basic, requires: it.requires });
      st.buyback = st.buyback.slice(0, 10);
      renderBuyback();
      fly(src, backCells[0], it);
      st.bagSel = null; renderSell(); refreshPrices(); renderDetails();
      bagCountEl.textContent = 'BAG ' + bagCount(st.bag) + '/30';
      hud.addLog({ t: 'You sell the ' + it.name + '. (+' + it.sells + ' gold)' });
    }
    function doBuyback(it) {
      var k = st.buyback.indexOf(it);
      if (it.back > st.purse || freeSlot() < 0) { M.shake(backCells[k], 2); return; }
      var from = st.purse; st.purse -= it.back; countTo(from, st.purse);
      var src = slotRect(backCells[k]);
      st.buyback.splice(k, 1); renderBuyback();
      addToBag({ name: it.name, art: it.art, short: it.short, rarity: it.rarity, type: it.type, slot: it.slot, il: it.il, n: it.n, kind: it.kind, sells: it.back,
        use: it.use, stats: it.stats, props: it.props, weapon: it.weapon, basic: it.basic, requires: it.requires }, src);
      refreshPrices(); renderDetails();
      hud.addLog({ t: 'You buy back the ' + it.name + '. (−' + it.back + ' gold)' });
    }

    /* ---- wiring: click selects, double-click acts, tooltips beside the window ---- */
    var frame = { x: win.rect.x, y: win.rect.y, w: win.rect.w, h: win.rect.h };
    function tip(owner, kind, it) {
      if (!BE.tips) return;
      BE.tips.attach(owner, function () { return tipFor(it, kind, st.purse); }, { placement: 'rightDock', frame: frame, root: hud.layers.tips });
    }
    function wireWare(el, it) {
      tip(el, 'trade', it);
      el.addEventListener('click', function () { selectWare(it); });
      el.addEventListener('dblclick', function () { doBuy(it); });
    }
    function wireBag(el, it) {
      tip(el, 'sell', it);
      el.addEventListener('click', function () { selectBag(it); });
      el.addEventListener('dblclick', function () { doSell(it); });
    }
    function wireBuyback(el, it) {
      tip(el, 'buyback', it);
      el.addEventListener('click', function () { doBuyback(it); });
    }
    st.wares.forEach(function (w) { wireWare(w.el, w); });
    st.supplies.forEach(function (s) { wireWare(s.el, s); });
    st.bag.forEach(function (b2) { if (b2) wireBag(b2.el, b2); });
    if (BE.tips) BE.tips.attach(rumorSlot, function () {
      return BE.tips.build({ title: 'Rumor', icon: scroll.cloneNode(true), subtitle: 'SEALED NOTE' + DOT + '40 GOLD',
        sections: [[{ parts: [{ text: '+1 Lair Intel', color: 'hunt' }, ' (2 → 3): ' + TRADER + ' tells you what she has heard.'] }, { text: 'Only one rumor per trader.', color: 'text-muted' }]],
        footer: ['DOUBLE-CLICK: BUY (FREE)'], hunt: 'glacius' });
    }, { placement: 'rightDock', frame: frame, root: hud.layers.tips });

    // the initial selections: the unaffordable ware, the Robe in the bag (Common, item level 4: value 23, sells for 9)
    st.ware = st.wares[1]; st.bagSel = st.bag[3];
    renderDetails(); renderSell(); renderBuyback();

    // keys: Enter buys or sells (the TRADE tab borrows Enter, §15.7); Esc closes the window, not the session
    ctx.onKey(function (e) {
      if (!win.parentNode) return false;
      if (e.key === 'Escape') { M.windowClose(win, function () { if (win.parentNode) win.parentNode.removeChild(win); }); return true; }
      if (e.key === 'Enter') { if (st.bagSel) doSell(st.bagSel); else if (st.ware) doBuy(st.ware); return true; }
      return false;
    });
    // the other tabs stay one click away (§15.4): a click swaps the page with DD's tab motion (SNAP from 6 px on the new
    // tab's side, fade 0.08 s); their pages are screen 6's, so this mockup shows a pointer to it; TRADE comes back the same way
    var other = BE.at(h('div.tr-otherpage', h('div.MicroDimLabel', { text: '' })), 5, 5, 470, 372);
    other.style.display = 'none';
    win.body.appendChild(other);
    var cur = 3;
    Array.prototype.slice.call(win.bar.children).forEach(function (tb, i) {
      tb.addEventListener('click', function () {
        if (i === cur) return;
        var side = i > cur ? 1 : -1;
        win.bar.children[cur].classList.remove('selected'); tb.classList.add('selected');
        cur = i;
        var page = i === 3 ? C : other;
        C.style.display = i === 3 ? '' : 'none'; other.style.display = i === 3 ? 'none' : '';
        if (i !== 3) other.firstChild.textContent = ['BAG', 'STATS', 'SKILLS'][i] + ' · THE CHARACTER WINDOW\'S PAGE (SCREEN 6). EQUIPPING OR DRINKING HERE COSTS ITS TURN; THE STALL STAYS OPEN.';
        if (!BE.off()) {
          var b = BE.body(page); b.set('opacity', 0);
          BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } });
          b.spring('tabX', 'x', BE.DD.SNAP).snap(6 * side).setTarget(0, true);
        }
      });
    });
    var close = win.querySelector('.tab-close');
    if (close) close.addEventListener('click', function () { M.windowClose(win, function () { if (win.parentNode) win.parentNode.removeChild(win); }); });

    ctx.tr = { hud: hud, win: win, tabTrade: tabTrade, header: header, waresEl: waresEl, supEl: supEl, rumor: rumor, details: details,
      grid: grid, sellBox: sellBox, sold: sold, st: st, marta: marta };
  }

  // DD's window opening (§16.11): fade 0.08 s + SNAP from 4 px; sections staged 0.03 s apart from 0.04 s (none after
  // 0.10 s, settled by ~0.25 s). The new TRADE tab's label kicks (S10) and Marta's wares pop onto the stall (S7 scale
  // 0.6 -> 1 on 300/10, rows 0.01 s apart, the last at 0.10 s: nothing starts later) as "Marta spreads out her wares.";
  // Marta herself takes the S1-S3 wobble.
  function enter(ctx) {
    var t = ctx.tr, K = kit();
    if (!t || !K) return;
    M.windowOpen(t.win);
    if (BE.off()) return;
    var secs = [t.header, t.waresEl, t.supEl, t.rumor, t.details, t.grid, t.sellBox, t.sold];
    secs.forEach(function (s, i) { K.stage(s, Math.min(0.10, 0.04 + 0.03 * i)); });
    var lab = t.tabTrade && t.tabTrade.querySelector('.label');
    if (lab) { var ls = BE.body(lab, { pivot: '50% 50%' }).spring('hvS', 's', BE.K.DEFAULT); ctx.after(0.04, function () { ls.kick(3); }); }
    BE.$$('.ItemSlot > .icon', t.waresEl).forEach(function (ic, i) { K.popIcon(ic, Math.min(0.10, 0.05 + 0.01 * i)); });
    if (t.marta && t.marta.rig) ctx.after(0.05, function () { t.marta.rig.enter(1); });
  }

  BE.screen({
    num: 11, slug: 'trader', title: 'Trader panel',
    arrive: 'none',
    live: 'trade',
    states: [
      { id: 'trade', label: 'TRADE tab',
        caption: 'The Character window\'s TRADE tab (§15.4, §13.6): RIGHT dock, 490 × 412, tabs BAG · I, STATS · C, SKILLS · S one click away and TRADE · MARTA selected. "MARTA\'S STALL", "BAG 21/30", "YOU CARRY 137 GOLD"; six wares with price chips (a SOLD Elusive Cloak, bought this visit and now in the bag with its new dot; the unaffordable Round Shield of the Ox in danger), supplies with stock chips, the rumor "Rumor · 40 g · +1 Lair Intel"; the selected ware\'s details (Uncommon, item level 9: value 102 × 125 % × jitter 110 % = 140 g; IF EQUIPPED Max Health 108 » 120, Attack 11 » 12, Vitality 13 » 15) "PRICE 140 · YOU HAVE 137" with [Need 3 more] (the Robe it could sell covers it); the bag is screen 6\'s (A\'s 22 items) after this visit: the Leather Armor and the Wizard Hat sold (both in "Sold this visit", 8 and 9 g; DD keeps the hat\'s slot empty) and the cloak in the first free slot; the selected Robe (Common, item level 4) "SELLS FOR 9" [Sell · Enter]. Marta stands beside the hero, the feature chip reads "[E] Trade with Marta"; the objective tracker hides (free width under 400 px, §15.3). Live: click selects, double-click or Enter buys/sells, buyback slots buy back, each with §16.6\'s 0.25-s icon flight and the purse counting; tooltips beside the window. R replays DD\'s opening with the wares popping onto the stall. At 800 × 450 (the Size button) the 490-px window cannot dock: it would leave a 54-px free rect, under §15.4\'s 80 px, so it floats where the dock would put it; the free rect stays the whole map area (the camera keeps the hero centred there, under the window) and the feature chip "[E] Trade with Marta" sits bottom-centre below it, clamped inside the map area.',
        build: build, enter: enter }
    ]
  });
})();
