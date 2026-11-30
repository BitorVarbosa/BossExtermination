/* =====================================================================================================================
   Reference · Component gallery (not one of the 27 screens): every BE.ui component on the Torchlit Stone skin, in its
   states, at 1x canvas size. Screen agents: look here before building; the code below is the usage example.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui;
  function lab(text, x, y) { return BE.at(h('div.MicroDimLabel', { text: text }), x, y); }

  function buttonsPage(root, ctx) {
    root.style.background = 'var(--panel)';
    var y = 8;
    root.appendChild(lab('BUTTONS: NORMAL · HOVER · PRESSED · FOCUS · DISABLED', 8, y)); y += 14;
    ['action', 'primary', 'danger'].forEach(function (k, r) {
      ['normal', 'hover', 'pressed', 'focus', 'disabled'].forEach(function (st, i) {
        root.appendChild(BE.at(U.button(k === 'primary' ? 'Begin Hunt' : k === 'danger' ? 'Abandon' : 'Leave', { kind: k, state: st, spring: st !== 'hover' && st !== 'focus' ? false : true }), 8 + i * 92, y + r * 27));
      });
    });
    root.appendChild(BE.at(U.holdButton('Abandon Hunt', 0.55), 8 + 5 * 92, y));
    root.appendChild(BE.at(U.button('Accept', { kind: 'primary', chip: '1 TURN' }), 8 + 5 * 92, y + 27));
    root.appendChild(BE.at(U.button('[E] Trade with Marta', { kind: 'feature' }), 8 + 5 * 92, y + 54));
    y += 86;
    root.appendChild(lab('MAIN MENU BUTTON (NORMAL · HOVER · FOCUS)', 8, y)); y += 14;
    ['normal', 'hover', 'focus'].forEach(function (st, i) { root.appendChild(BE.at(U.button(['Play', 'Settings', 'Help'][i], { kind: 'menu', state: st, spring: false }), 18 + i * 300, y)); });
    y += 48;
    root.appendChild(lab('COMMAND BUTTONS · STEPPERS · CLOSE · TOGGLES · KEY CAPS', 8, y)); y += 14;
    BE.data.commands.forEach(function (c, i) { root.appendChild(BE.at(U.button(c.label, { kind: 'command', key: c.key, state: i === 2 ? 'pressed' : i === 4 ? 'hover' : null }), 8 + 38 * i, y)); });
    root.appendChild(BE.at(U.stepper(12), 250, y + 6));
    root.appendChild(BE.at(U.closeButton(), 330, y + 8));
    root.appendChild(BE.at(U.toggle('Auto-assign attribute points', true), 360, y + 6));
    root.appendChild(BE.at(U.toggle('Rarity pips', false), 560, y + 6));
    var caps = h('div', { style: { display: 'flex', gap: '4px' } }, U.keycap('ESC'), U.keycap('X', 'accent'), U.keycap('F1', 'dim'), U.chip('ATK 9', { kind: 'threat' }), U.chip('PASSIVE', { kind: 'disposition', disp: 'passive' }),
      U.chip('TIMID', { kind: 'disposition', disp: 'flee' }), U.chip('WARDED', { kind: 'hunt' }), U.chip('BURN 2', { kind: 'condition', id: 'burn' }), U.chip('CHILLED 2', { kind: 'condition', id: 'chilled' }),
      U.chip('NOURISHED 3', { kind: 'condition', id: 'nourished' }), U.chip('SECOND WIND', { kind: 'condition', id: 'second-wind' }), U.chip('Lv 7', { kind: 'level', tone: 'even' }), U.chip('Lv 15', { kind: 'level', tone: 'deadly' }),
      U.chip('KILL', { kind: 'lethal' }), U.chip('BOSS', { kind: 'boss' }), U.chip('NEW', { kind: 'new' }), U.chip('SOLD', { kind: 'sold' }), U.chip('+2', { kind: 'count' }));
    root.appendChild(BE.at(caps, 8, y + 34));
    y += 60;
    root.appendChild(lab('TABS (WINDOW · FOCUSED WINDOW · SETTINGS)', 8, y)); y += 14;
    root.appendChild(BE.at(U.tabs(['BAG · I', 'STATS · C (2)', 'SKILLS · S'], 0, { kind: 'window', hover: 2 }), 8, y));
    root.appendChild(BE.at(U.tabs(['BAG · I', 'STATS · C (2)', 'SKILLS · S', 'TRADE · MARTA'], 3, { kind: 'windowFocused' }), 300, y));
    root.appendChild(BE.at(U.tabs(['Video', 'Audio', 'Interface', 'Gameplay', 'Controls'], 2, { kind: 'settings', focus: 2 }), 8, y + 26));
    y += 56;
    root.appendChild(lab('BARS: HP · ENERGY (COST GHOST) · MANA · XP · CORRUPTION (STAGE 3/6, GHOST) · MINI', 8, y)); y += 16;
    root.appendChild(BE.at(U.bar({ kind: 'hp', value: 71, max: 108, text: 'HP 71/108', threat: 8 }), 12, y));
    root.appendChild(BE.at(U.bar({ kind: 'energy', value: 9, max: 18, text: 'ENERGY 9 » 6', cost: 3 }), 12, y + 20));
    root.appendChild(BE.at(U.bar({ kind: 'mana', value: 23, max: 31, text: 'MANA 23/31' }), 12, y + 40));
    root.appendChild(BE.at(U.bar({ kind: 'xp', value: 45, max: 75, text: 'XP 45/75' }), 12, y + 60));
    root.appendChild(BE.at(U.regenStrip(2, 4, { kind: 'energy', w: 224 }), 12, y + 76));
    root.appendChild(BE.at(U.corruptionBar({ turn: 412, maxTurns: 1200, stage: 3 }), 260, y));
    root.appendChild(BE.at(U.corruptionBar({ turn: 412, maxTurns: 1200, stage: 3, ghostTo: 435 }), 260, y + 24));
    root.appendChild(BE.at(h('div.hunt-morvath', U.corruptionBar({ turn: 1090, maxTurns: 1200, stage: 6 })), 260, y + 48));
    root.appendChild(BE.at(U.bar({ kind: 'hp', value: 20, max: 108, text: 'HP 20/108', low: true, ghost: 34 }), 500, y));
    root.appendChild(BE.at(U.bar({ kind: 'mini', value: 60, max: 101 }), 500, y + 24));
    root.appendChild(BE.at(U.bar({ kind: 'hunt', value: 300, max: 484, text: 'GLACIUS 300/484' }), 500, y + 40));
  }

  function slotsPage(root, ctx) {
    root.style.background = 'var(--panel)';
    root.appendChild(lab('ITEM SLOTS (RARITY FRAMES, HOVER, FOCUS, COUNT, NEW) · EQUIP · HOTBAR (KEYS, COST, COOLDOWN, NO RESOURCE, ACTIVE) · WAIT', 8, 8));
    var items = [['sword', 'common'], ['round_shield', 'uncommon'], ['short_bow', 'rare'], ['magic_staff', 'epic'], ['cloak', 'legendary'], ['health_potion', 'common'], ['bread', null], [null, null]];
    items.forEach(function (it, i) {
      root.appendChild(BE.at(U.slot({ kind: 'bag', art: it[0], rarity: it[1], count: it[0] === 'health_potion' ? 3 : it[0] === 'bread' ? 2 : null, state: i === 2 ? 'hover' : i === 3 ? 'focus' : null, isNew: i === 4 }), 8 + 38 * i, 24));
    });
    root.appendChild(BE.at(U.slot({ kind: 'equip', art: 'scale_mail', rarity: 'common' }), 330, 24));
    root.appendChild(BE.at(U.slot({ kind: 'equip' }), 368, 24));
    var hb = [{ ability: 'shield_bash', key: 1, cost: 2, costKind: 'energy' }, { ability: 'charge', key: 2, cost: 3, costKind: 'energy', cooldown: { turns: 2, done: 0.5 } },
      { ability: 'fireball', key: 3, cost: 5, noResource: true }, { ability: 'second_wind', key: 4 }, { key: 5 }, { art: 'bread', key: 8, count: 2 }, { art: 'health_potion', key: 9, count: 3, state: 'active' }];
    hb.forEach(function (o, i) { o.kind = 'hotbar'; root.appendChild(BE.at(U.slot(o), 8 + 46 * i, 72)); });
    root.appendChild(BE.at(U.waitButton(), 8 + 46 * 7, 72));
    root.appendChild(lab('ABILITY ICONS ON SCHOOL PLATES (ACTIVE SQUARE · PASSIVE ROUND · LOCKED)', 8, 122));
    ['shield_bash', 'bloodthirst', 'charge', 'second_wind', 'cleave', 'aimed_shot', 'disengage', 'keen_eye', 'throw_flame', 'kindling', 'fireball', 'blink', 'fire_storm'].forEach(function (id, i) {
      root.appendChild(BE.at(BE.abilityIcon(id, { locked: i === 12 }), 8 + 36 * i, 138));
    });
    root.appendChild(lab('GAME ART (128 / 64 / 32 / HEAD CROPS) WITH FALLBACKS AND PLACEHOLDERS', 8, 180));
    root.appendChild(BE.at(BE.art('glacius', { size: 128 }), 8, 196));
    root.appendChild(BE.at(BE.art('owlbear', { size: 64 }), 144, 196));
    root.appendChild(BE.at(BE.art('warden', { size: 64 }), 216, 196));
    root.appendChild(BE.at(BE.art('ogre_brute', { size: 32 }), 288, 196));
    ['morvath', 'glacius', 'pyraxis', 'gleaming_one'].forEach(function (b, i) { root.appendChild(BE.at(BE.art(b, { size: 32, crop: 'head' }), 288 + 36 * i, 236)); });
    root.appendChild(BE.at(BE.art('prop:campfire', { size: 64 }), 440, 196));
    root.appendChild(BE.at(BE.art('random_card_back', { w: 96, h: 128 }), 512, 196));
    root.appendChild(lab('UI GLYPHS, STAT ICONS, LAIR INTEL PIPS, SPINNER', 8, 334));
    var gl = h('div', { style: { display: 'flex', gap: '6px', alignItems: 'center' } });
    ['arrow_n', 'arrow_e', 'tri_right', 'tri_down', 'check', 'cross', 'plus', 'minus', 'lock', 'hourglass', 'skull', 'coin', 'heart', 'drop', 'star', 'dice', 'dot'].forEach(function (g) { gl.appendChild(U.glyph(g, 'var(--text)')); });
    ['armour', 'attack', 'strength', 'dexterity', 'intellect', 'willpower', 'vitality', 'max_health', 'crit', 'gold'].forEach(function (s) { gl.appendChild(U.statIcon(s)); });
    gl.appendChild(U.intelPips(2, 3, '#8FE6FF'));
    gl.appendChild(U.spinner());
    root.appendChild(BE.at(gl, 8, 350));
  }

  function panelsPage(root, ctx) {
    root.style.background = 'var(--void)';
    var win = U.gameWindow({ tabs: ['BAG · I', 'STATS · C (2)', 'SKILLS · S'], selectedTab: 0, focused: true, x: 8, y: 8, w: 300, h: 220, footer: 'I CLOSE · SHIFT+S SORT' });
    win.body.appendChild(h('div.BodyLabel', { text: 'WindowPanel, 20-px tab bar, WindowBody (5 + 5).' }));
    root.appendChild(win);
    var win2 = U.gameWindow({ title: 'QUESTS · L', x: 320, y: 8, w: 240, h: 160 });
    win2.body.appendChild(U.sectionHeader('THE HUNT'));
    win2.body.appendChild(h('div.HuntLabel', { text: '◆ Shatter the Frost Obelisks 1/3' }));
    win2.body.appendChild(h('div.BodyLabel', { text: 'Lair Intel ', style: { display: 'flex', gap: '4px', alignItems: 'center' } }, U.intelPips(2, 3)));
    root.appendChild(win2);
    root.appendChild(U.panel('card', [h('div.CardTitle', { text: 'CARD PANEL' }), h('div.BodyLabel', { text: 'Menu cards, summary blocks.' })], { x: 580, y: 8, w: 180, h: 70 }));
    root.appendChild(U.panel('inset', [h('div.BodyLabel', { text: 'Inset well (log, fields).' })], { x: 580, y: 86, w: 180, h: 40 }));
    root.appendChild(BE.at(U.toastStack([{ text: 'You learned Charge! — slot 2', kind: 'success' }, { text: 'Lair Intel 2/3: its obelisks are circled on your map.', kind: 'hunt' }, { text: 'You can\'t focus with enemies watching.', kind: 'warning', merge: 2 }]), 580, 140));
    var tip = U.tooltip({ title: 'Owlbear', level: { text: 'Lv 7', tone: 'even' }, subtitle: 'PASSIVE · 3 CELLS', w: 232,
      sections: [[{ bar: { kind: 'mini', value: 101, max: 101, w: 120 } , text: '101/101' }, { text: 'Passive: fights back if attacked.', color: 'var(--disp-passive)' }, 'Won\'t attack unless provoked.',
        'Maul · melee · hits you for 8 Slashing', 'Enrage: at half health, +4 Attack for good', { text: 'Resists nothing.', cls: 'MutedLabel' }, 'Drops: Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%']],
      footer: 'CLICK: ATTACK · PROVOKES (1 TURN) · V: DETAILS' });
    root.appendChild(tip);
    U.placeTooltip(tip, { x: 8, y: 240, w: 64, h: 0 }, 'below', { pop: false });
    root.appendChild(BE.at(U.banner([{ text: 'STAGE 3 OF 6', cls: 'MicroBold2xLabel c-hunt' }, { text: 'Rivers freeze in their beds.', cls: 'BodyLabel' }, { text: '800 turns left', cls: 'MicroLabel' }], { w: 300 }), 320, 190));
    var m = U.modal({ title: 'Quit Boss Extermination?', body: 'The hunt in progress will be lost.', buttons: [{ label: 'Cancel', kind: 'action' }, { label: 'Quit', kind: 'danger' }], w: 260, y: 300, scrim: 0 });
    m.dialog.style.left = '620px';
    root.appendChild(m);
  }

  BE.screen({
    num: 99, slug: 'gallery', title: 'Component gallery (reference)', ref: true,
    states: [
      { id: 'buttons', label: 'Buttons, chips, tabs, bars', caption: 'Reference: BE.ui buttons (S9 springs), chips and key caps, tabs, bars. Not a GDD screen.', build: buttonsPage },
      { id: 'slots', label: 'Slots, icons, art', caption: 'Reference: item / equip / hotbar slots, ability plates, BE.art with fallbacks and placeholders, glyphs.', build: slotsPage },
      { id: 'panels', label: 'Windows, tooltips, toasts, dialogs', caption: 'Reference: GameWindow, tooltip shell, toasts, banner, modal.', build: panelsPage }
    ]
  });
})();
