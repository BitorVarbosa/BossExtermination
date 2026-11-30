/* =====================================================================================================================
   Screen 18 · Settings (S8) — GDD §2 S8, §15.8, §15.9 row 18, §4.7 (keys), §16.2 S9 S10 S16 S19 S20 S21.
   DD's settings screen (settings_screen.gd, setting_row.gd, controls_panel.gd): the title, the tab bar (VIDEO · AUDIO ·
   INTERFACE · GAMEPLAY · CONTROLS, "Ctrl+Tab: next tab"), 21-px rows (label 220, value 180: choices with arrows,
   toggles On / Off, sliders with a 100 x 7 track and "80 %", notes after), the footer (key hints, Reset this tab,
   Back). Every §15.8 setting at its default. Controls: every action with up to 3 keys in groups, the preset choice
   (Default / Vi keys) and Reset all; a capture with a conflict shows "Already used by Wait a turn. Press it again to
   swap, Esc to cancel." Rows apply at once (Interface motion switches the mockup's own motion).
   From the Main Menu it is a menu screen (S16 swap + S17 staging over the camp); from Pause a popup over the run (S19).
   Motion: tab pages slide from 40 px on the new tab's side (S21, 150/10) while the selected-tab plate springs along
   the row (300/10); a changed value flips (S20); every control springs (S10 content scale, press -10 /s).
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  var TABS = ['video', 'audio', 'interface', 'gameplay', 'controls'];
  var P = { x: 32, y: 6, w: 896, h: 528 };          // the panel, in canvas px
  var LIST = { x: 16, y: 80, w: 864, h: 404 };      // the rows' scroll area, in panel px
  var LABEL_W = 220, VALUE_W = 180, ROW_H = 21, CELL_W = 120, CELL_GAP = 4;
  var HINTS = 'UP/DOWN ROW · LEFT/RIGHT CHANGE · ENTER TOGGLE · CTRL+TAB NEXT TAB';
  var CHINTS = 'ARROWS MOVE · ENTER CAPTURES A KEY · BACKSPACE CLEARS · ESC CANCELS';
  var NOTES = {
    'Interface motion': 'hover springs, windows, tooltip pop, slide-ins, intro zoom',
    'Creature plates': 'the disposition plates under creatures',
    'Auto-pickup': 'Skip Common gear leaves Common equipment on the ground',
    'Animation speed': 'Instant skips the replay; hover springs still play'
  };

  // §4.7 key bindings (Default preset); null = empty; {lock: true} = cannot be rebound
  var CONTROLS = [
    ['Movement', [['Move north', 'Up', 'Numpad 8'], ['Move north-east', 'Page Up', 'Numpad 9'], ['Move east', 'Right', 'Numpad 6'], ['Move south-east', 'Page Down', 'Numpad 3'],
      ['Move south', 'Down', 'Numpad 2'], ['Move south-west', 'End', 'Numpad 1'], ['Move west', 'Left', 'Numpad 4'], ['Move north-west', 'Home', 'Numpad 7']]],
    ['Actions', [['Wait a turn', '.', 'Numpad 5', 'Space'], ['Rest until full', 'Shift+R'], ['Interact', 'E'], ['Pick up', 'G', ','], ['Danger map', 'F'], ['Travel to the flag', '>']]],
    ['Items', [['Drink or eat', 'Q'], ['Read', 'R'], ['Wear or wield', 'W'], ['Take off', 'T'], ['Drop', 'D']]],
    ['Hotbar', [1, 2, 3, 4, 5, 6, 7, 8, 9].map(function (n) { return ['Cast hotbar slot ' + n, String(n)]; })
      .concat([1, 2, 3, 4, 5, 6, 7, 8, 9].map(function (n) { return ['Put on hotbar slot ' + n, 'Ctrl+' + n]; }))
      .concat([['Hotbar menu', 'Shift+Enter', 'Menu']])],
    ['Targeting and look', [['Look', 'X'], ['Inspect', 'V'], ['Next target', 'Tab'], ['Previous target', 'Shift+Tab'], ['Confirm', 'Enter'], ['Step back', 'Backspace']]],
    ['Windows', [['Bag', 'I'], ['Stats', 'C'], ['Skills', 'S'], ['Quest log', 'L'], ['World Map', 'M'], ['Messages', 'P'], ['Help', { lock: 'F1' }, '?'],
      ['Next tab', 'Ctrl+Tab'], ['Previous tab', 'Ctrl+Shift+Tab'], ['Sort', 'Shift+S'], ['Fullscreen', 'F11', 'Alt+Enter']]]
  ];

  function isPopup(root) { return !!(root.parentNode && root.parentNode.id === 'be-overlay'); }
  function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1); }
  function keyed(label, key, kind) {
    var b = U.button(label, { kind: kind });
    if (key) b.appendChild(h('span.KeyCapDim.st-btnkey', { text: key }));
    return b;
  }
  function keyLabel(e) {
    var map = { ' ': 'Space', ArrowUp: 'Up', ArrowDown: 'Down', ArrowLeft: 'Left', ArrowRight: 'Right', PageUp: 'Page Up', PageDown: 'Page Down' };
    var k = map[e.key] || (e.key.length === 1 ? e.key.toUpperCase() : e.key);
    if (e.code && /^Numpad\d$/.test(e.code)) k = 'Numpad ' + e.code.slice(6);
    var mods = (e.ctrlKey ? 'Ctrl+' : '') + (e.altKey ? 'Alt+' : '') + (e.shiftKey && k.length > 1 ? 'Shift+' : '');
    if (e.shiftKey && k.length === 1 && /[A-Z]/.test(k)) mods += 'Shift+';
    return mods + k;
  }

  /* ------------------------------------------------------------------ a setting row */
  function row(def, onChange) {
    var el = h('div.ListRowCompact.st-row', { attrs: { tabindex: '-1' } });
    var label = h('span.BodyLabel.st-label', { text: def.name });
    el.appendChild(label);
    // §15.8's [NEW] marks a design annotation (new vs DD), not something the player sees: no badge on the row
    var val = h('span.st-value');
    el.appendChild(val);
    var note = h('span.MutedLabel.st-note');
    el.appendChild(note);
    var st = { value: def.value };
    function noteText() {
      if (def.name === 'UI scale') return /^×(1|3)$/.test(st.value) ? 'Odd scales make the art shimmer.' : '';
      return def.note || NOTES[def.name] || '';
    }
    function paint() {
      val.innerHTML = '';
      if (def.toggle) {
        val.appendChild(U.glyph('checkbox_' + (st.value ? 'on' : 'off'), st.value ? 'var(--accent)' : 'var(--border-hi)'));
        val.appendChild(h('span.BodyLabel.st-vtext', { text: st.value ? 'On' : 'Off' }));
      } else if (def.slider) {
        val.appendChild(h('span.st-arrow', U.glyph('tri_left', st.value > 0 ? 'var(--text)' : 'var(--text-dim)')));
        var track = h('span.st-track', h('i', { style: { width: Math.floor(98 * st.value / 100) + 'px' } }));
        val.appendChild(track);
        val.appendChild(h('span.BodyLabel.st-pct', { text: st.value + ' %' }));
        val.appendChild(h('span.st-arrow.r', U.glyph('tri_right', st.value < 100 ? 'var(--text)' : 'var(--text-dim)')));
      } else {
        var i = def.options.indexOf(st.value);
        val.appendChild(h('span.st-arrow', U.glyph('tri_left', i > 0 ? 'var(--text)' : 'var(--text-dim)')));
        val.appendChild(h('span.BodyLabel.st-choice', { text: st.value }));
        val.appendChild(h('span.st-arrow.r', U.glyph('tri_right', i < def.options.length - 1 ? 'var(--text)' : 'var(--text-dim)')));
      }
      note.textContent = noteText();
      note.classList.toggle('WarningLabel', def.name === 'UI scale' && !!note.textContent);
    }
    function step(dir, to) {
      var before = st.value;
      if (def.toggle) st.value = !st.value;
      else if (def.slider) st.value = to != null ? to : Math.max(0, Math.min(100, st.value + dir * 10));
      else { var i = def.options.indexOf(st.value); st.value = def.options[Math.max(0, Math.min(def.options.length - 1, i + dir))]; }
      if (st.value === before) { M.shake(val, 2); return; }
      // S20: the value flips to its new face (a slider just moves)
      if (def.slider) paint(); else M.flip(val, paint);
      if (onChange) onChange(def, st.value);
    }
    paint();
    el.addEventListener('click', function (e) {
      if (def.toggle) { step(1); return; }
      var r = val.getBoundingClientRect(), k = (e.clientX - r.left) / r.width;   // 0..1 across the 180-px value
      if (k < 0.12) step(-1);
      else if (k > 0.88 || !def.slider) step(1);
      else step(0, Math.max(0, Math.min(100, Math.round((k * 180 - 12) / 100 * 10) * 10)));   // the track sets it
    });
    if (def.extra) {
      var extra = U.button(def.extra, { kind: 'action' });
      extra.classList.add('st-extra');
      extra.addEventListener('click', function (e) { e.stopPropagation(); M.flip(extra, function () { extra.querySelector('.label').textContent = 'Tips reset'; }); });
      el.appendChild(extra);
    }
    el.rig = BE.hover.small(el, { contentEl: val });
    el._step = step;
    el._def = def;
    return el;
  }

  /* ------------------------------------------------------------------ the controls page */
  function controlsPage(page, ctx, conflict, api) {
    var y = 0;
    function put(el, x, yy, w, hh) { page.appendChild(BE.at(el, x, yy, w, hh)); return el; }
    var preset = row({ name: 'Preset', options: ['Default', 'Vi keys'], value: 'Default', note: 'Vi keys: h j k l y u b n move; Quests move to O' });
    put(preset, 0, y, LIST.w - 180);
    var resetAll = U.button('Reset all to defaults', { kind: 'action' });
    put(resetAll, LIST.w - 168, y);
    y += ROW_H + 6;
    var head = put(h('div.st-chead', h('span.MicroLabel', { text: 'ACTION', style: { width: LABEL_W + 'px' } })), 0, y, LIST.w);
    for (var k = 1; k <= 3; k++) head.appendChild(h('span.MicroLabel.st-ccap', { text: 'KEY ' + k }));
    y += 15;
    var rows = {}, cells = {}, lines = {};
    CONTROLS.forEach(function (g) {
      y += 4;
      put(U.sectionHeader(g[0].toUpperCase()), 0, y, LABEL_W + 3 * (CELL_W + CELL_GAP));
      y += 15;
      g[1].forEach(function (a) {
        var r = put(h('div.st-crow'), 0, y, LIST.w);
        r.appendChild(h('span.BodyLabel.st-clabel', { text: a[0] }));
        cells[a[0]] = [];
        for (var i = 1; i <= 3; i++) {
          var v = a[i], locked = v && v.lock;
          var c = h('button.ListRowCompact.st-cell' + (locked ? '.disabled' : ''), { type: 'button' }, h('span.label', { text: locked ? v.lock : (v || '-') }));
          if (locked) c.appendChild(U.glyph('lock', 'var(--text-dim)'));
          if (!v) c.classList.add('st-empty');
          c.rig = BE.hover.small(c);
          r.appendChild(c);
          cells[a[0]].push(c);
          (function (action, idx, cell) { cell.addEventListener('click', function () { if (!cell.classList.contains('disabled')) api.capture(action, idx); }); })(a[0], i - 1, c);
        }
        rows[a[0]] = r;
        y += ROW_H;
        var line = put(h('div.WarningLabel.st-cline'), LABEL_W, y, LIST.w - LABEL_W);
        line.style.display = 'none';
        lines[a[0]] = { el: line, y: y };
      });
    });
    y += 10;
    put(h('div.MutedLabel', { text: 'Esc, F1 and the mouse buttons cannot be rebound. Up to 3 keys per action; conflicts are checked per context (world, targeting and look, windows).' }), 0, y, LIST.w);
    page.style.height = (y + 20) + 'px';
    return { rows: rows, cells: cells, lines: lines, preset: preset, resetAll: resetAll };
  }

  /* ------------------------------------------------------------------ the screen */
  function build(variant) {
    return function (root, ctx) {
      root.classList.add('st-screen');
      var popup = isPopup(root);
      var asPopup = popup || variant.popup;
      if (variant.popup && !popup) ctx.underlay('in_run_hud', 'a_idle');
      var scrim = null;
      if (asPopup) { scrim = U.scrim(0.6); root.appendChild(scrim); }
      var panel = BE.at(h('div.WindowPanel.st-panel'), P.x, P.y, P.w, P.h);
      if (asPopup) panel.setAttribute('data-popup', '');
      root.appendChild(panel);
      function put(el, x, y, w, hh) { panel.appendChild(BE.at(el, x, y, w, hh)); return el; }
      var stage = function (el, kind) { el.setAttribute('data-stage', kind); return el; };

      stage(put(h('div.TitleLabel.st-title', { text: 'SETTINGS' }), 16, 8), 'header');
      stage(put(h('div.MicroLabel.st-sub', { text: asPopup ? 'OVER THE HUNT · NOTHING ADVANCES · APPLIED AT ONCE, SAVED ON THIS DEVICE' : 'APPLIED AT ONCE · SAVED ON THIS DEVICE' }), 16, 46), 'header');
      // the tab bar with its sliding plate (S21)
      var bar = stage(put(h('div.SettingsTabs.st-tabs'), 16, 58), 'header');
      var plate = h('div.st-plate');
      bar.appendChild(plate);
      var tabEls = TABS.map(function (t, i) {
        var b = h('button.tab', { type: 'button' }, h('span.label', { text: t.toUpperCase() }));
        b.rig = BE.hover.small(b);
        b.addEventListener('click', function () { show(i); });
        bar.appendChild(b);
        return b;
      });
      var hint = stage(put(h('div.MicroLabel.st-tabhint', { text: 'CTRL+TAB: NEXT TAB' }), null, 62), 'header');
      hint.style.right = '16px';
      var list = stage(put(h('div.st-list'), LIST.x, LIST.y, LIST.w, LIST.h), 'row');
      var scroll = put(h('div.ListScrollBar.st-scroll', h('div.grabber')), LIST.x + LIST.w + 4, LIST.y, 6, LIST.h);
      var foot = stage(put(h('div.st-foot'), 16, P.h - 32, P.w - 32, 21), 'buttons');
      var hints = h('div.MicroLabel.st-hints', { text: HINTS });
      var reset = U.button('Reset this tab', { kind: 'action' });
      var back = keyed('Back', 'ESC', 'action');
      foot.appendChild(hints);
      foot.appendChild(h('div.st-fbtns', reset, back));

      var st = { tab: TABS.indexOf(variant.tab || 'video'), focus: -1, rows: [], capture: null, pending: null, controls: null, leaving: false };
      var page = null;
      function layoutPlate(i) {
        var t = tabEls[i];
        plate.style.left = t.offsetLeft + 'px'; plate.style.width = t.offsetWidth + 'px';
        tabEls.forEach(function (b, j) { b.classList.toggle('st-on', j === i); });
      }
      function fill(i) {
        var pg = h('div.st-page');
        st.rows = []; st.focus = -1; st.controls = null; st.capture = null; st.pending = null;
        var key = TABS[i];
        if (key === 'controls') {
          st.controls = controlsPage(pg, ctx, null, { capture: beginCapture });
          hints.textContent = CHINTS;
        } else {
          D.settings[key].forEach(function (def, k) {
            var r = row(def, onChange);
            BE.at(r, 0, k * ROW_H, LIST.w);
            pg.appendChild(r);
            st.rows.push(r);
            r.addEventListener('pointerenter', function () { setFocus(k, true); });
          });
          pg.style.height = (D.settings[key].length * ROW_H) + 'px';
          hints.textContent = HINTS;
        }
        return pg;
      }
      function paintScroll(pg, offset) {
        var total = parseInt(pg.style.height, 10) || LIST.h;
        var gr = scroll.firstChild;
        scroll.style.visibility = total > LIST.h ? '' : 'hidden';
        var gh = Math.max(16, Math.round(LIST.h * LIST.h / Math.max(total, LIST.h)));
        gr.style.height = gh + 'px';
        gr.style.top = Math.round((LIST.h - gh) * (offset || 0) / Math.max(1, total - LIST.h)) + 'px';
      }
      function show(i, quiet, fromTab) {
        if (i === st.tab && page && !fromTab) return;
        var prev = fromTab != null ? fromTab : st.tab;
        var oldLeft = tabEls[prev] ? tabEls[prev].offsetLeft : 0;
        st.tab = i;
        if (page) page.remove();
        page = fill(i);
        list.appendChild(page);
        paintScroll(page, 0);
        layoutPlate(i);
        if (!quiet && prev !== i) M.tabSlide(page, i > prev ? 1 : -1, plate, oldLeft - tabEls[i].offsetLeft);
      }
      function setFocus(k, fromPointer) {
        st.rows.forEach(function (r, j) { r.classList.toggle('focus', j === k && !fromPointer); });
        st.focus = k;
      }
      function onChange(def, v) {
        if (def.name === 'Interface motion') BE.setMotion(String(v).toLowerCase());
      }

      /* --- the controls capture --- */
      function allBindings() {
        var out = {};
        Object.keys(st.controls.cells).forEach(function (a) { st.controls.cells[a].forEach(function (c, i) { var t = c.querySelector('.label').textContent; if (t !== '-') out[t] = { action: a, idx: i }; }); });
        return out;
      }
      function beginCapture(action, idx) {
        endCapture();
        var cells = st.controls.cells[action];
        // bindings stay packed from KEY 1: a capture on an empty cell starts on the first empty one
        for (var j = 0; j < idx; j++) if (cells[j].classList.contains('st-empty')) { idx = j; break; }
        var c = cells[idx];
        c.classList.add('st-capture');
        c._was = c.querySelector('.label').textContent;
        c.querySelector('.label').textContent = 'PRESS A KEY';
        st.capture = { action: action, idx: idx, cell: c };
        st.capture.blink = BE.idle(function (t) { c.style.opacity = (BE.off() || Math.floor(t / 0.6) % 2 === 0) ? 1 : 0.55; }, c);
        say(action, 'Press a key to bind it · Backspace clears · Esc cancels', 'MutedLabel');
        M.pop(c, 'center', 2);
      }
      function say(action, text, cls) {
        var ln = st.controls.lines[action];
        Object.keys(st.controls.lines).forEach(function (a) { st.controls.lines[a].el.style.display = 'none'; });
        ln.el.style.display = '';
        ln.el.className = cls + ' st-cline';
        ln.el.textContent = text;
        // the rows below the line move down to make room
        reflowControls(action);
      }
      function reflowControls(open) {
        var pg = page, shift = 0;
        BE.$$('.st-crow, .SectionHeader, .st-cline, .st-page > .MutedLabel', pg).forEach(function (el) {
          if (el._y0 == null) el._y0 = parseInt(el.style.top, 10);
          el.style.top = (el._y0 + shift) + 'px';
          if (el.classList.contains('st-cline') && el.style.display !== 'none') shift += 15;
        });
        void open;
      }
      function endCapture() {
        if (!st.capture) return;
        var c = st.capture.cell;
        c.classList.remove('st-capture'); c.style.opacity = '';
        if (st.capture.blink) st.capture.blink.stop();
        c.querySelector('.label').textContent = c._was;
        Object.keys(st.controls.lines).forEach(function (a) { st.controls.lines[a].el.style.display = 'none'; });
        BE.$$('.st-conflict', page).forEach(function (n) { n.classList.remove('st-conflict'); });
        reflowControls(null);
        st.capture = null; st.pending = null;
      }
      function offer(label) {
        var cap = st.capture, hit = allBindings()[label];
        if (hit && hit.action !== cap.action) {
          if (st.pending === label) {
            // the same key again swaps the two bindings
            var other = st.controls.cells[hit.action][hit.idx];
            other.querySelector('.label').textContent = cap.cell._was;
            other.classList.toggle('st-empty', cap.cell._was === '-');
            other.classList.remove('st-conflict');
            M.flip(other, function () {});
            bind(label);
            return;
          }
          st.pending = label;
          st.controls.cells[hit.action][hit.idx].classList.add('st-conflict');
          say(cap.action, 'Already used by ' + hit.action + '. Press it again to swap, Esc to cancel.', 'WarningLabel');
          M.shake(cap.cell, 2);
          return;
        }
        bind(label);
      }
      function bind(label) {
        var c = st.capture.cell;
        c._was = label;
        c.classList.remove('st-empty');
        endCapture();
        M.flip(c, function () {});
      }

      /* --- keys --- */
      function goBack() {
        if (st.leaving) return; st.leaving = true;
        back.rig.press();
        if (popup) { ctx.back(); return; }
        if (asPopup) { M.popupClose(panel, scrim); return; }
        var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(0, 0.35);
        ctx.after(0.06, function () { ctx.go('main_menu', { via: 'swap', dir: 'back' }); });
      }
      back.addEventListener('click', goBack);
      reset.addEventListener('click', function () { var i = st.tab; page.remove(); page = null; show(i, true); M.pop(list, 'center', 1); });
      ctx.onKey(function (e) {
        if (st.capture) {
          if (e.key === 'Escape') { endCapture(); return true; }
          if (e.key === 'Backspace') { st.capture.cell._was = '-'; st.capture.cell.classList.add('st-empty'); endCapture(); return true; }
          if (/^(Shift|Control|Alt|Meta)$/.test(e.key)) return true;
          if (e.key === 'F1') { say(st.capture.action, 'F1 always opens Help.', 'DangerLabel'); return true; }
          offer(keyLabel(e));
          return true;
        }
        if (e.key === 'Tab' && e.ctrlKey) { show((st.tab + (e.shiftKey ? -1 : 1) + TABS.length) % TABS.length); return true; }
        if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
          if (!st.rows.length) return true;
          setFocus((st.focus + (e.key === 'ArrowDown' ? 1 : -1) + st.rows.length) % st.rows.length);
          var fr = st.rows[st.focus]; fr.rig.enter(1); BE.after(0.15, function () { fr.rig.exit(); });
          return true;
        }
        if ((e.key === 'ArrowLeft' || e.key === 'ArrowRight') && st.focus >= 0) { st.rows[st.focus]._step(e.key === 'ArrowLeft' ? -1 : 1); return true; }
        if (e.key === 'Enter' && st.focus >= 0) { st.rows[st.focus]._step(1); return true; }
        if (e.key === 'Escape') { if (popup) return false; goBack(); return true; }
        return false;
      });

      show(st.tab, true);
      if (variant.conflict && st.controls) {
        beginCapture('Rest until full', 1);
        offer('Space');
      }
      ctx.parts = { panel: panel, scrim: scrim, plate: plate, tabs: tabEls, list: list, page: function () { return page; }, slideFrom: variant.slideFrom, popup: asPopup };
    };
  }

  function enter(ctx) {
    var p = ctx.parts;
    if (!p) return;
    if (!p.popup) { var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(0.6, 0.35); }
    else M.stageChildren(p.panel, { start: 0.3, gap: 0.05 });   // as the popup rises, its parts land in turn
    // in the navigator, a tab state slides in from the previous tab (S21), so stepping through the states shows it
    if (p.slideFrom != null) {
      var cur = TABS.indexOf(ctx.state.tab), prev = TABS.indexOf(p.slideFrom);
      if (cur >= 0 && prev >= 0) M.tabSlide(p.page(), cur > prev ? 1 : -1, p.plate, p.tabs[prev].offsetLeft - p.tabs[cur].offsetLeft);
    }
  }

  var CAP = ' DD\'s settings screen with §15.8\'s rows at their defaults (bold in §15.8), 21-px rows (label 220, value 180, notes), the tab bar with "Ctrl+Tab: next tab", key hints, Reset this tab, Back. Motion: from the Main Menu S16 swap + S17 staging; tabs slide (S21: the page from 40 px on the new tab\'s side on 150/10, the plate on 300/10); changed values flip (S20).';
  function S(id, label, cap, opts) {
    opts = opts || {};
    return { id: id, label: label, tab: opts.tab || id, caption: cap + CAP, arrive: opts.arrive || 'none', backdrop: opts.popup ? undefined : 'camp',
      build: build({ tab: opts.tab || id, conflict: opts.conflict, popup: opts.popup, slideFrom: opts.slideFrom }), enter: enter };
  }
  BE.screen({
    num: 18, slug: 'settings', title: 'Settings (S8)', live: 'video', backdrop: null,
    states: [
      S('video', 'Video', 'VIDEO: Window mode Maximized, UI scale Auto (odd values warn "Odd scales make the art shimmer."), VSync on, Max FPS 60. Arrives with the menu swap.', { arrive: 'swap' }),
      S('audio', 'Audio', 'AUDIO: Master 80, Effects 70, Interface 50, Music 80, Ambience 70 (sliders), Mute in background on. Slides in from VIDEO.', { slideFrom: 'video' }),
      S('interface', 'Interface', 'INTERFACE: Tooltip delay 0.40 s, Show tips on (Reset tips), Cursor hints, Path preview, Threat preview on, Enemy HP bars damaged (bosses and structures always), Creature plates On, Quest tracker on, Rarity pips off, Keep the hero visible beside windows on, Interface motion Full (it switches this mockup\'s motion), Screen shake, Particles, Blood Full, Reduce flashing off.', { slideFrom: 'audio' }),
      S('gameplay', 'Gameplay', 'GAMEPLAY: Animation speed Normal 1.0, Hit pause, Damage numbers on, Show grid off, Stop walking when an enemy appears, Stop for discoveries on, Travel needs a second click off, Auto-pickup All, Confirm long rests, Confirm dropping Rare+ items, Quick cast on.', { slideFrom: 'interface' }),
      S('controls', 'Controls', 'CONTROLS: every action of §4.7 with up to 3 keys in groups (Movement, Actions, Items, Hotbar, Targeting and look, Windows), the Default / Vi keys preset, Reset all; Help\'s F1 locked. Click a cell to capture a key.', { slideFrom: 'gameplay' }),
      S('controls_conflict', 'Controls with a conflict', 'CONTROLS capturing KEY 2 of Rest until full: Space is offered, but Wait a turn uses it in the same context: the cell blinks PRESS A KEY, Wait\'s Space cell is flagged and the line reads "Already used by Wait a turn. Press it again to swap, Esc to cancel."', { tab: 'controls', conflict: true }),
      S('popup', 'Video, from Pause (popup over the run)', 'Settings opened from Pause: the same screen as a DH popup over the run (S19: rises 159 px with an overhead ease and pops, scrim 60 %); Back or Esc sinks it back to Pause.', { tab: 'video', popup: true, arrive: 'popup' })
    ]
  });
})();
