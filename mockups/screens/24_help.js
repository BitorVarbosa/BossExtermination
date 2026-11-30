/* =====================================================================================================================
   Screen 24 · Help (S9) — GDD §2 S9, §4.7 (keys and mouse), §14.2 (World Map keys), §15.4, §15.9 row 24, §16.2 S19 S21.
   DD's help overlay (help_overlay.gd), widened for BE's third column: a focused window "HELP AND CONTROLS" with the F1
   key cap and the close button, the tabs KEYS · MOUSE · THE HUNT, and the footer "Rebind in Settings > Controls" ·
   "Esc or F1 closes". KEYS lists every default binding in DD's groups plus the World Map's own keys (§14.2); MOUSE the
   world, POI, item, aiming and map gestures; THE HUNT a one-page primer: the clock (what costs a turn, what is free),
   Lair Intel, dispositions, fountains, resting and the campfire, and the four ways a hunt ends.
   From the Main Menu it is a menu screen (S16 swap + S17 staging, the columns landing one after another); from Pause or
   F1 in a run it is a popup (S19). Tabs slide (S21: the page from 40 px on the new tab's side, the plate on 300/10).
   Keys: Left/Right or Ctrl+Tab switch tabs; Esc, F1 or the close button leave.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion;
  var TABS = ['keys', 'mouse', 'the_hunt'], TAB_LABEL = { keys: 'KEYS', mouse: 'MOUSE', the_hunt: 'THE HUNT' };
  var P = { w: 800, h: 480 };
  var AREA = { x: 10, y: 50, w: 780, h: 398 };     // the page area, in panel px
  var NAME_W = 124, LINE = 15;

  var E = '…';
  var KEYS = [
    [ // column 1
      ['MOVEMENT', [['Move north', ['UP', 'NUM 8']], ['Move north-east', ['PAGE UP', 'NUM 9']], ['Move east', ['RIGHT', 'NUM 6']], ['Move south-east', ['PAGE DOWN', 'NUM 3']],
        ['Move south', ['DOWN', 'NUM 2']], ['Move south-west', ['END', 'NUM 1']], ['Move west', ['LEFT', 'NUM 4']], ['Move north-west', ['HOME', 'NUM 7']]],
        'Run: Shift or Ctrl + a move key.'],
      ['ACTIONS', [['Wait a turn', ['.', 'NUM 5', 'SPACE']], ['Rest until full', ['SHIFT+R']], ['Interact', ['E']], ['Pick up', ['G', ',']], ['Danger map', ['F']], ['Travel to the flag', ['>']]]]
    ],
    [ // column 2
      ['ITEMS', [['Drink or eat', ['Q']], ['Read', ['R']], ['Wear or wield', ['W']], ['Take off', ['T']], ['Drop', ['D']]]],
      ['HOTBAR', [['Cast slots 1-9', ['1', E, '9']], ['Bind to slots 1-9', ['CTRL+1', E, 'CTRL+9']], ['Hotbar menu', ['SHIFT+ENTER', 'MENU']]]],
      ['TARGETING AND LOOK', [['Look', ['X']], ['Inspect', ['V']], ['Next target', ['TAB']], ['Previous target', ['SHIFT+TAB']], ['Confirm', ['ENTER']], ['Step back', ['BACKSPACE']], ['Cancel, close, menu', ['ESC']]]]
    ],
    [ // column 3
      ['WINDOWS', [['Bag · Stats · Skills', ['I', 'C', 'S']], ['Quest log', ['L']], ['World Map', ['M']], ['Messages', ['P']], ['Help', ['F1', '?']], ['Next tab', ['CTRL+TAB']],
        ['Previous tab', ['CTRL+SHIFT+TAB']], ['Sort (in a window)', ['SHIFT+S']], ['Fullscreen', ['F11', 'ALT+ENTER']]]],
      ['WORLD MAP', [['Move the cursor', ['ARROWS', 'NUMPAD']], ['Zoom in · out', ['+', '−', 'WHEEL']], ['Cursor to the hero', ['SPACE']], ['Next marker', ['TAB', 'SHIFT+TAB']],
        ['Nearest of a kind', ['H', 'Q', 'T', 'F', 'C', 'R']], ['Show or hide a kind', ['SHIFT+H', E, 'R']], ['Travel there', ['ENTER']], ['Travel, no arrival act', ['SHIFT+ENTER']],
        ['Clear the flag', ['DELETE']], ['Close the map', ['M', 'ESC']]],
        'Shift + arrows: 8 cells. World keys do not apply inside the map.']
    ]
  ];
  var MOUSE = [
    [['IN THE WORLD', [
      'Left click: step to a cell beside you, attack an adjacent enemy, open a chest, or travel to a far cell. A bow shoots a target in range with line of sight.',
      'Shift + left click: travel without acting (next to an enemy, onto a pile).',
      'Right click: the options of the cell, creature, item, slot or row under the pointer.',
      'Hover: the tooltip after 0.40 s, the path preview with its turns on the corruption bar, and the hint chip saying what a click does.',
      'Click the minimap: travel there; the flag marks the goal (> resumes).']],
     ['TRADERS, QUEST GIVERS, FOUNTAINS, CLUES', [
      'Click one: bump it if it is beside you, or travel there and act on arrival (a trader opens for 1 turn, a dialog opens free). Shift + click only travels.']]],
    [['ITEMS AND WINDOWS', [
      'Drag: move items between the bag and the paperdoll; drop one on the map to drop it at your feet.',
      'Shift + drag a stack onto an empty slot: split it.',
      'Drag an ability or a usable item onto the hotbar to bind it; drag it off the bar to remove it.',
      'Double-click: use or equip an item. Hold Shift over an item: compare it with what you wear.']],
     ['AIMING', ['Click a target or a cell: cast. Click the same slot again: quick cast.', 'Wheel while aiming: next or previous target. Right click or Esc: cancel.']],
     ['WORLD MAP', ['Click: travel there and act on arrival · Shift + click: travel only · drag: pan · wheel: zoom · right click: more.']]]
  ];
  var HUNT = [
    [['THE CLOCK', [
      'Every accepted action is 1 turn: a step, an attack, a cast, using, equipping or dropping an item, opening a chest, a POI act, a wait; each step of travel and each round of rest.',
      { t: 'Free: windows, tooltips, Inspect, the World Map, sorting the bag, the hotbar, attribute points, trading at an open stall, Pause, Settings and Help. Real time never moves the clock.', c: 'MutedLabel' },
      'The hunt lasts 1,200 turns in 6 stages of 200 (Expert 2,400 in 6 of 400). Each stage makes the boss stronger.']],
     ['LAIR INTEL', [
      'Clue sites, clue quests, traders\' rumors and the boss\'s own region raise Lair Intel, 0 to 3. Each point marks more of the lair on the World Map in the boss\'s colour; at 3 the tracker shows its abilities.']],
     ['DISPOSITIONS', [
      { t: 'Hostile: hunts you once it notices you.', c: 'c-hostile' }, { t: 'Passive: fights back if attacked.', c: 'c-passive' },
      { t: 'Timid: flees if attacked; bites when cornered. Skittish: flees when you come within 4 cells.', c: 'c-flee' }]]],
    [['FOUNTAINS', [
      'Drinking costs 1 turn: health and Energy or Mana refill and harmful conditions are cleansed; then the fountain cools for 150 turns. Pyraxis scorches fountains from stage 5.']],
     ['RESTING AND THE CAMPFIRE', [
      'Shift+R rests until full and shows its cost in turns first. Resting refills Mana or Energy; it heals only with Health Regen gear, or within 2 cells of the Hunter\'s Camp campfire (+2 % Max HP a round). You can\'t rest with an enemy in view.']],
     ['HOW A HUNT ENDS', [
      { t: 'Victory: the boss dies.', c: 'SuccessLabel' }, { t: 'Death: your hero dies.', c: 'DangerLabel' },
      { t: 'Corruption: the last turn passes and the world is lost.', c: 'HuntLabel' }, { t: 'Abandoned: you give the hunt up from Pause.', c: 'MutedLabel' },
      'Every ending leads to the Run Summary.']]]
  ];

  function isPopup(root) { return !!(root.parentNode && root.parentNode.id === 'be-overlay'); }

  /* ------------------------------------------------------------------ pages */
  function keysPage(pg) {
    KEYS.forEach(function (colDef, ci) {
      var col = BE.at(h('div.hp-col', { data: { stage: 'card' } }), ci * 264, 0, 252);
      colDef.forEach(function (g) {
        col.appendChild(U.sectionHeader(g[0]));
        g[1].forEach(function (r) {
          var row = h('div.hp-row', h('span.BodyLabel.hp-name', { text: r[0] }));
          var caps = h('span.hp-caps');
          r[1].forEach(function (k) { caps.appendChild(k === E ? h('span.MutedLabel', { text: E }) : U.keycap(k)); });
          row.appendChild(caps);
          col.appendChild(row);
        });
        if (g[2]) col.appendChild(h('div.MutedLabel.hp-note', { text: g[2] }));
        col.appendChild(h('div.hp-gap'));
      });
      pg.appendChild(col);
    });
  }
  function textPage(pg, def) {
    def.forEach(function (colDef, ci) {
      var col = BE.at(h('div.hp-col', { data: { stage: 'card' } }), ci * 396, 0, 384);
      colDef.forEach(function (g) {
        col.appendChild(U.sectionHeader(g[0]));
        g[1].forEach(function (s) {
          if (typeof s === 'string') { col.appendChild(h('div.BodyLabel.hp-p', { text: s })); return; }
          // disposition colours are §17's plate tokens (always with the word)
          var DISP = { 'c-hostile': 'var(--disp-hostile)', 'c-passive': 'var(--disp-passive)', 'c-flee': 'var(--disp-flee)' };
          col.appendChild(DISP[s.c] ? h('div.BodyLabel.hp-p', { text: s.t, style: { color: DISP[s.c] } }) : h('div.hp-p.' + s.c, { text: s.t }));
        });
        col.appendChild(h('div.hp-gap'));
      });
      pg.appendChild(col);
    });
  }

  /* ------------------------------------------------------------------ the screen */
  function build(variant) {
    return function (root, ctx) {
      root.classList.add('hp-screen');
      var popup = isPopup(root), asPopup = popup || variant.popup;
      if (variant.popup && !popup) ctx.underlay('in_run_hud', 'a_idle');
      var scrim = null;
      if (asPopup) { scrim = U.scrim(0.6); root.appendChild(scrim); }
      var panel = BE.at(h('div.WindowPanel.hp-panel'), Math.round((ctx.W - P.w) / 2), Math.round((ctx.H - P.h) / 2), P.w, P.h);
      if (asPopup) panel.setAttribute('data-popup', '');
      root.appendChild(panel);
      function put(el, x, y, w, hh) { panel.appendChild(BE.at(el, x, y, w, hh)); return el; }

      // title bar: HELP AND CONTROLS · F1 · close
      var bar = put(h('div.WindowTitleBarFocused.hp-bar', { data: { stage: 'header' } }, h('span.WindowTitleLabelFocused', { text: 'HELP AND CONTROLS' }), U.keycap('F1', 'dim')), 5, 5, P.w - 10, 16);
      var close = U.closeButton();
      close.classList.add('hp-close');
      bar.appendChild(close);
      // tabs with the sliding plate (S21)
      var tabs = put(h('div.WindowTabsFocused.hp-tabs', { data: { stage: 'header' } }), 10, 26);
      var plate = h('div.hp-plate');
      tabs.appendChild(plate);
      var tabEls = TABS.map(function (t, i) {
        var b = h('button.tab', { type: 'button' }, h('span.label', { text: TAB_LABEL[t] }));
        b.rig = BE.hover.small(b);
        b.addEventListener('click', function () { show(i); });
        tabs.appendChild(b);
        return b;
      });
      var area = put(h('div.hp-area'), AREA.x, AREA.y, AREA.w, AREA.h);
      var foot = put(h('div.hp-foot', { data: { stage: 'fade' } }, h('span.MicroLabel', { text: 'REBIND IN SETTINGS > CONTROLS' }), h('span.MicroLabel', { text: 'ESC OR F1 CLOSES · LEFT/RIGHT: TABS' })), 10, P.h - 26, P.w - 20, 13);
      void foot;

      var st = { tab: TABS.indexOf(variant.tab || 'keys'), leaving: false };
      var page = null;
      function layoutPlate(i) {
        var t = tabEls[i];
        plate.style.left = t.offsetLeft + 'px'; plate.style.width = t.offsetWidth + 'px';
        tabEls.forEach(function (b, j) { b.classList.toggle('hp-on', j === i); });
      }
      function show(i, quiet) {
        if (page && i === st.tab) return;
        var prev = st.tab, oldLeft = tabEls[prev].offsetLeft;
        st.tab = i;
        if (page) page.remove();
        page = BE.at(h('div.hp-page'), 0, 0, AREA.w, AREA.h);
        if (TABS[i] === 'keys') keysPage(page); else textPage(page, TABS[i] === 'mouse' ? MOUSE : HUNT);
        area.appendChild(page);
        layoutPlate(i);
        if (!quiet && prev !== i) {
          // S21, then the page's columns land one after another (S17)
          page.querySelectorAll('[data-stage]').forEach(function (c) { c.setAttribute('data-stage', 'row'); });
          M.tabSlide(page, i > prev ? 1 : -1, plate, oldLeft - tabEls[i].offsetLeft);
          M.stageChildren(page, { start: 0.02, gap: 0.05 });
        }
      }
      function leave() {
        if (st.leaving) return; st.leaving = true;
        close.rig.press();
        if (popup) { ctx.back(); return; }
        if (asPopup) { M.popupClose(panel, scrim); return; }
        var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(0, 0.35);
        ctx.after(0.06, function () { ctx.go('main_menu', { via: 'swap', dir: 'back' }); });
      }
      close.addEventListener('click', leave);
      ctx.onKey(function (e) {
        if (e.key === 'ArrowRight' || e.key === 'ArrowLeft' || (e.key === 'Tab' && e.ctrlKey)) {
          var d = e.key === 'ArrowLeft' || (e.key === 'Tab' && e.shiftKey) ? -1 : 1;
          show((st.tab + d + TABS.length) % TABS.length);
          return true;
        }
        if (e.key === 'F1' || e.key === '?') { leave(); return true; }
        if (e.key === 'Escape') { if (popup) return false; leave(); return true; }
        return false;
      });
      show(st.tab, true);
      ctx.parts = { panel: panel, plate: plate, tabs: tabEls, page: function () { return page; }, slideFrom: variant.slideFrom, popup: asPopup };
    };
  }

  function enter(ctx) {
    var p = ctx.parts;
    if (!p) return;
    if (!p.popup) { var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(0.6, 0.35); }
    else M.stageChildren(p.panel, { start: 0.3, gap: 0.05 });   // as the popup rises, its parts land in turn
    if (p.slideFrom != null) {
      var cur = TABS.indexOf(ctx.state.tab), prev = TABS.indexOf(p.slideFrom);
      if (cur >= 0 && prev >= 0) M.tabSlide(p.page(), cur > prev ? 1 : -1, p.plate, p.tabs[prev].offsetLeft - p.tabs[cur].offsetLeft);
    }
  }

  var CAP = ' DD\'s help overlay (800 x 480 for BE\'s third column): HELP AND CONTROLS with F1 and the close button, the tabs KEYS · MOUSE · THE HUNT, "Rebind in Settings > Controls", "Esc or F1 closes". From the Main Menu: S16 swap + S17 (columns land in turn); tabs slide (S21).';
  function S(id, label, cap, opts) {
    opts = opts || {};
    return { id: id, label: label, tab: opts.tab || id, caption: cap + CAP, arrive: opts.arrive || 'none', backdrop: opts.popup ? undefined : 'camp',
      build: build({ tab: opts.tab || id, popup: opts.popup, slideFrom: opts.slideFrom }), enter: enter };
  }
  BE.screen({
    num: 24, slug: 'help', title: 'Help (S9)', live: 'keys', backdrop: null,
    states: [
      S('keys', 'KEYS', 'KEYS: every default binding (§4.7) in DD\'s groups (Movement, Actions, Items, Hotbar, Targeting and look, Windows) and the World Map\'s own keys (§14.2: cursor, zoom, Space, markers, H Q T F C R, Shift to filter, Enter / Shift+Enter, Delete, M / Esc).', { arrive: 'swap' }),
      S('mouse', 'MOUSE', 'MOUSE: the world (click, Shift+click, right click, hover, the minimap), POIs (bump or travel and act; Shift+click travels only), items and windows (drag, split, bind, double-click, Shift compare), aiming, the World Map. Slides in from KEYS.', { slideFrom: 'keys' }),
      S('the_hunt', 'THE HUNT', 'THE HUNT: the clock (what costs a turn, what is free), Lair Intel, dispositions in their colours, fountains, resting and the campfire, the four ways a hunt ends. Slides in from MOUSE.', { slideFrom: 'mouse' }),
      S('popup', 'KEYS, from Pause or F1 (popup over the run)', 'Help opened in a run (F1 or from Pause): the same overlay as a DH popup over the run (S19), its parts landing as it rises; Esc sinks it.', { tab: 'keys', popup: true, arrive: 'popup' })
    ]
  });
})();
