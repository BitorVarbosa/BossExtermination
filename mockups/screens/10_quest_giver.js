/* =====================================================================================================================
   Screen 10 · Quest-giver dialog — GDD §15.4 (POI dialogs), §13.3 (quest states and rewards), §13.4 (the pool),
   §15.6 (item tooltip and Shift compare), §16.11 (POI dialog motion), §16.2 S1-S3, S7-S9, S11.
   The run view (BE.hud, scenario A, Warden L7) under the exclusive POI dialog: a map-area scrim (void 70 %), the DD
   EncounterWindow shell (68 x 68 portrait well, name, micro subtitle, body, buttons right-aligned, primary last),
   360 wide, centred in the free rect. Motion (§16.11): the scrim in 0.10 s, the frame fades 0.08 s and SNAPs from
   4 px, the portrait well BOUNCEs from 6 px above (the portrait wobbles on S1-S3 as it lands), then the title, each text
   block and each button 0.03 s apart (fade 0.08 + SNAP from 4 px). Buttons spring on S9, reward wells on S7-S8, the
   reward tooltip pops on S11 with its Shift comparison. Live: Esc = Leave, Enter = the primary button (0.25-s
   misinput guard); Accept / Complete close the dialog (DD close) and the round's toast and log line follow.

   This file also owns the POI dialog kit shared by screens 12 (fountain), 22 (clue site) and 23 (campfire): it is
   exposed as BE.screens[10].kit (no new globals). Core may move it to js/ui.js + js/motion.js (see the result notes).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui, M = BE.motion;

  // the shared in-run HUD and the tooltip library, until index.html lists them (same guard as screen 5)
  [['js/hud.js', 'hud'], ['js/tooltips.js', 'tips']].forEach(function (p) {
    if (!BE[p[1]] && !document.querySelector('script[src="' + p[0] + '"]')) {
      var s = document.createElement('script'); s.src = p[0]; s.async = false; document.head.appendChild(s);
    }
  });

  /* =================================================================================================================
     THE POI DIALOG KIT (screens 10, 12, 22, 23)
     ================================================================================================================= */
  var KIT = {};
  var DOT = ' · ';
  var OVR = { hp: 1, pool: 1, turn: 1, log: 1, tracker: 1, gateChip: 1, docks: 1, feature: 1, toasts: 1, variant: 1, bossBar: 1, world: 1,
    // an earlier moment of the run (BE.hud.render takes these as model values: level row, bars, gold, tracker counter)
    level: 1, maxHp: 1, xp: 1, xpNext: 1, maxPool: 1, gold: 1, lairIntel: 1, counter: 1, stage: 1 };

  // KIT.run(root, ctx, {scenario, hp, pool, turn, log, ..., world: 'camp' (the Hunter's Camp under the dialog, the
  //   scenario's sidebar kept), patch: {...}, mapHud: true, emptySlots: [2] (abilities not learned yet)}) -> hud
  // The run under an exclusive window: no tooltip, hint or pointer, and the map-area HUD hidden (§15.3).
  KIT.run = function (root, ctx, o) {
    o = o || {};
    if (!BE.hud) { BE.reportError('POI screens: js/hud.js is not loaded'); return null; }
    var opts = { scenario: o.scenario || 'A', size: ctx.W + 'x' + ctx.H, quiet: o.quiet !== false, passive: true,
      hideMapHud: !o.mapHud, toasts: [], feature: null };
    for (var k in o) if (OVR[k]) opts[k] = o[k];
    var hud = BE.hud.render(root, opts);
    (o.emptySlots || []).forEach(function (n) {
      var old = hud.slots && hud.slots[n]; if (!old || !old.parentNode) return;
      var empty = BE.at(U.slot({ kind: 'hotbar', key: n }), old.offsetLeft, old.offsetTop);
      old.parentNode.replaceChild(empty, old); hud.slots[n] = empty;
    });
    KIT.patch(hud, o.patch);
    return hud;
  };

  // KIT.patch(hud, {region: {name, exclusive}, intel, xp: [v, max], conditions: [{id, chip}], corruption: {turn, stage},
  //   calm: true (no threat in view: the In-view block goes and the log takes its place; the HP threat stripe goes),
  //   hide: ['ogre_brute', ...] (world drawings)}) — the sidebar rows a POI moment changes (§15.2 rects kept)
  KIT.patch = function (hud, p) {
    if (!hud || !p) return;
    var R = hud.rows, m = hud.model, L = hud.layout;
    if (p.region) {
      R.H4.className = 'hud-row ' + (p.region.exclusive ? 'HuntLabel' : 'BodyLabel');
      R.H4.textContent = p.region.name;
    }
    if (p.intel != null && hud.bossTracker) {
      var pips = U.intelPips(p.intel, 3, m.boss.color);
      hud.bossTracker.pips.parentNode.replaceChild(pips, hud.bossTracker.pips);
      hud.bossTracker.pips = pips;
    }
    if (p.xp) {
      var xb = BE.at(U.bar({ kind: 'xp', value: p.xp[0], max: p.xp[1], text: 'XP ' + p.xp[0] + '/' + p.xp[1] }), 8, 159);
      R.H10.parentNode.replaceChild(xb, R.H10); R.H10 = xb;
    }
    if (p.conditions) {
      R.H11.innerHTML = '';
      p.conditions.forEach(function (c) { var ch = U.chip(c.chip, { kind: 'condition', id: c.id }); ch.rig = BE.hover.small(ch, { content: 'span' }); R.H11.appendChild(ch); });
    }
    if (p.pool != null) {
      var pk = m.resource === 'Mana' ? 'mana' : 'energy';
      var pb = BE.at(U.bar({ kind: pk, value: p.pool, max: m.maxPool, text: m.resource.toUpperCase(), align: 'left', right: p.pool + '/' + m.maxPool }), 8, 138);
      R.H8.parentNode.replaceChild(pb, R.H8); R.H8 = pb;
    }
    if (p.badges === false) BE.$$('.hud-cmd-badge', hud.layers.sidebar).forEach(function (b) { b.parentNode.removeChild(b); });
    if (p.corruption) {
      var cb = BE.at(U.corruptionBar({ turn: p.corruption.turn, maxTurns: m.maxTurns, stage: p.corruption.stage }), 8, 8);
      R.H1.parentNode.replaceChild(cb, R.H1); R.H1 = cb;
    }
    if (p.calm) {
      // the HP row without a threat stripe
      var hp = p.hp != null ? p.hp : m.hp, low = hp <= 0.25 * m.maxHp;
      var bar = U.bar({ kind: 'hp', value: hp, max: m.maxHp, low: low, text: 'HP', align: 'left' });
      bar.appendChild(h('div.text.right', h('span', { text: hp + '/' + m.maxHp })));
      BE.at(bar, 8, 120);
      R.H7.parentNode.replaceChild(bar, R.H7); R.H7 = bar;
      // nothing in view: the In-view block goes and the log well takes y 305 (H16: Yl = In-view bottom + 4 -> 305)
      if (R.H15 && R.H15.parentNode) { R.H15.parentNode.removeChild(R.H15); R.H15 = null; }
      if (R.H16) {
        var y = 305, hh = L.H - 42 - y, lines = Math.floor((hh - 6) / 15);
        BE.at(R.H16, 8, y, 224, hh);
        var win = R.H16.querySelector('.hud-log-win');
        if (win) BE.at(win, 4, hh - 3 - lines * 15, 205, lines * 15);
      }
      (p.hide || []).forEach(function (id) {
        var e = hud.entities[id]; if (e && e.el) e.el.style.display = 'none';
        BE.$$('.hud-arrow[data-ent="' + id + '"]', hud.root).forEach(function (a) { a.style.display = 'none'; });   // its edge arrow
      });
    }
  };

  // a 64-px POI drawn on a world cell beside the hero (NPCs and props: the engine's dithered contact shadow, no plate,
  // §17.3), with the S1-S3 hover rig; returns {el, sprite, rig}
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  KIT.addPoi = function (hud, art, i, j, opts) {
    opts = opts || {};
    var layer = hud.layers.cam && hud.layers.cam.querySelector('.hud-entities');
    if (!layer) return null;
    var r = hud.cell(i, j);
    var wrap = BE.at(h('div.hud-ent.qg-poi'), r.x, r.y, 64, 64);
    wrap.style.zIndex = 3;
    var c = document.createElement('canvas'); c.width = 128; c.height = 144;
    var g = c.getContext('2d'); g.fillStyle = '#000';
    for (var y = 0; y < 144; y++) for (var x = 0; x < 128; x++) {
      var dx = (x + 0.5 - 64) / 42, dy = (y + 0.5 - 118) / 9;
      if (dx * dx + dy * dy <= 1 && (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16 < 0.5) g.fillRect(x, y, 1, 1);
    }
    var plate = BE.at(h('div.hud-plate'), 0, 0, 64, 72);
    c.style.width = '64px'; c.style.height = '72px'; c.style.imageRendering = 'pixelated';
    plate.appendChild(c); wrap.appendChild(plate);
    var sprite = BE.art(art, { size: 64, label: opts.label });
    sprite.classList.add('hud-sprite');
    wrap.appendChild(sprite);
    layer.appendChild(wrap);
    var rig = BE.hover.entity(sprite, { kind: 'creature', plate: plate });
    if (opts.bob !== false) {   // NPC idle: BREATHE, 1 canvas px over 2.4 s (§17.8)
      BE.idle(function (t) { if (BE.off()) return; BE.body(sprite).set('y', -Math.round(0.5 - 0.5 * Math.cos(2 * Math.PI * (t + 0.7) / 2.4))); }, wrap);
    }
    return { el: wrap, sprite: sprite, rig: rig };
  };

  /* ---------------------------------------------------------------- dialog building blocks */
  // a text block: KIT.text('BodyLabel', 'line') or parts [{text, color|cls}]
  KIT.line = function (cls, parts, opts) {
    opts = opts || {};
    var el = h('div.' + cls.split(/\s+/).join('.') + '.qg-line');
    (Array.isArray(parts) ? parts : [parts]).forEach(function (p) {
      if (p == null) return;
      if (p.nodeType) { el.appendChild(p); return; }
      if (typeof p === 'string') { el.appendChild(document.createTextNode(p)); return; }
      el.appendChild(h('span' + (p.cls ? '.' + p.cls.split(/\s+/).join('.') : ''), { text: p.text, style: p.color ? { color: p.color } : null }));
    });
    if (opts.style) h(el, { style: opts.style });
    return el;
  };
  // a section: SectionHeader + rows (one staged block)
  KIT.section = function (title, rows, opts) {
    opts = opts || {};
    var el = h('div.qg-sec' + (opts.cls ? '.' + opts.cls : ''));
    if (title) el.appendChild(h('div.SectionHeader.qg-sec-head', { text: title, style: opts.headColor ? { color: opts.headColor } : null }));
    (rows || []).forEach(function (r) { if (r) el.appendChild(r); });
    return el;
  };
  // the quest progress row: "Owlbears slain 2/3" with the 60 x 4 progress bar (§15.4 Quest Log entry)
  KIT.progress = function (label, n, of) {
    var done = n >= of;
    var bar = h('div.qg-pbar' + (done ? '.done' : ''), h('i', { style: { width: Math.round(58 * Math.min(1, n / of)) + 'px' } }));
    return h('div.qg-prog', h('span.' + (done ? 'SuccessLabel' : 'BodyLabel'), { text: label + ' ' + n + '/' + of }), bar);
  };
  // the reward line (XP as granted, gold, the item) and, for clue quests, "+1 Lair Intel" in hunt (§13.3)
  KIT.rewards = function (r) {
    var parts = [];
    if (r.xp != null) parts.push({ text: r.xp + ' XP', cls: 'XpLabel' });
    if (r.gold != null) { if (parts.length) parts.push(DOT); parts.push(U.glyph('coin', 'var(--gold)')); parts.push({ text: ' ' + r.gold + ' gold', cls: 'GoldLabel' }); }
    if (r.item) { if (parts.length) parts.push(DOT); parts.push({ text: r.item }); }
    var rows = [KIT.line('BodyLabel', parts)];
    if (r.intel) rows.push(KIT.line('HuntLabel.qg-intel', [U.intelPips(1, 1, r.huntColor), { text: ' +1 Lair Intel' }, r.intelNote ? { text: r.intelNote, cls: 'MutedLabel' } : null]));
    return rows;
  };
  // a dialog button; primary buttons carry the "1 TURN" chip (§15.4)
  KIT.button = function (label, opts) {
    opts = opts || {};
    var b = U.button(label, { kind: opts.kind || 'action', chip: opts.chip, state: opts.state, onClick: opts.onClick });
    b.classList.add('qg-btn');
    if (opts.w) b.style.minWidth = opts.w + 'px';
    return b;
  };

  // KIT.dialog(hud, {w: 360|320, portrait: art id | Node, portraitLabel, dim, name, subtitle, subtitleHunt,
  //   subtitleColor, body: [Node...], buttons: [Node...], cls}) -> d {group, scrim, dlg, well, art, title, parts, row, buttons}
  // Centred in the free rect over the map-area scrim (void 70 %), on the window layer (20): tooltips stay above it.
  KIT.dialog = function (hud, o) {
    var L = hud.layout, F = L.free, w = o.w || 320;
    var group = h('div.qg-group');
    var scrim = BE.at(h('div.be-scrim.qg-scrim'), 0, 0, L.mapW, L.H);
    scrim.style.opacity = 0.7;
    var art = o.portrait && o.portrait.nodeType ? o.portrait : BE.art(o.portrait, { size: 64, label: o.portraitLabel });
    art.classList.add('qg-portrait');
    if (o.dim) art.classList.add('qg-dim');
    var well = h('div.InsetPanel.poi-well.qg-well', art);
    var title = h('div.poi-names.qg-names', h('div.HeadingLabel.qg-name', { text: o.name }),
      h('div.' + (o.subtitleHunt ? 'MicroHuntLabel' : 'MicroLabel') + '.qg-sub', { text: o.subtitle, style: o.subtitleColor ? { color: o.subtitleColor } : null }));
    var dlg = h('div.DialogPanel.poi-dialog.qg-dlg' + (o.cls ? '.' + o.cls.split(/\s+/).join('.') : ''), { style: { width: w + 'px' } },
      h('div.poi-head.qg-head', well, title));
    var parts = [];
    (o.body || []).forEach(function (n) { if (!n) return; n.classList.add('qg-part'); dlg.appendChild(n); parts.push(n); });
    // unstaged blocks (laid out, but shown by the screen's own moment, e.g. a refusal printed when a button is pressed)
    (o.unstaged || []).forEach(function (n) { if (!n) return; n.classList.add('qg-part'); dlg.appendChild(n); });
    var row = h('div.poi-buttons.qg-row');
    var buttons = [];
    (o.buttons || []).forEach(function (b) { if (b) { row.appendChild(b); buttons.push(b); } });
    dlg.appendChild(row);
    group.appendChild(scrim); group.appendChild(dlg);
    hud.layers.windows.appendChild(group);
    BE.at(dlg, Math.round(F.x + (F.w - w) / 2), Math.max(8, Math.round((L.H - dlg.offsetHeight) / 2)));
    var d = { hud: hud, group: group, scrim: scrim, dlg: dlg, well: well, art: art, title: title, parts: parts, row: row, buttons: buttons, openedAt: 0 };
    // the portrait is a POI drawing: S1-S3 on hover (§16.2), pivot at the foot
    d.rig = BE.hover.entity(art, { kind: 'creature', hit: well });
    return d;
  };

  // §16.11 POI dialog opening (DD UiOpening: fade 0.08, rise 4, first part 0.04, 0.03 apart; BOUNCE 6 px):
  // the scrim in 0.10 s, the frame (fade + SNAP from 4 px), the portrait well BOUNCEs from 6 px above and its portrait
  // takes a DH wobble as it lands, then the title, each text block and each button 0.03 s apart. Returns the time the
  // last part starts. Motion moves drawings only: every button works from the first frame.
  KIT.open = function (d, opts) {
    opts = opts || {};
    d.openedAt = BE.clock.t;
    if (BE.off()) return 0;
    BE.tween({ from: 0, to: 0.7, dur: 0.10, update: function (v) { d.scrim.style.opacity = v; } });
    M.windowOpen(d.dlg);
    var wb = BE.body(d.well), wy = wb.spring('qgY', 'y', BE.DD.BOUNCE);
    wb.set('opacity', 0); wy.setTarget(-6, true); wy.snap(-6);
    BE.after(0.04, function () {
      BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { wb.set('opacity', v); } });
      wy.setTarget(0, true);
    });
    BE.after(0.12, function () { if (d.rig) d.rig.enter(-1); });
    var t = 0.07;
    [d.title].concat(d.parts).forEach(function (el) {
      KIT.stage(el, t);
      // slots inside a block (reward wells) pop in after it, 0.02 s apart: icon 0.6 -> 1 on 300/10 with S8's kick
      BE.$$('.ItemSlot > .icon', el).forEach(function (ic, i) { KIT.popIcon(ic, t + 0.04 + 0.02 * i); });
      t += 0.03;
    });
    d.buttons.forEach(function (b) { KIT.stage(b, t); t += 0.03; });
    return t;
  };
  // a slot icon popping in (S7 scale on 300/10 from 0.6, S8's +75 °/s counter-clockwise kick)
  KIT.popIcon = function (ic, delay) {
    if (BE.off()) return;
    var b = BE.body(ic, { pivot: '50% 50%' }), s = b.spring('qgPop', 's', BE.K.SLOT);
    s.setTarget(0.6, true); s.snap(0.6);
    BE.after(delay, function () { s.setTarget(1, true); b.spring('hvR', 'r', BE.K.DEFAULT).kick(-75); });
  };
  // one staged part: hidden until `delay`, then fade 0.08 s while it SNAPs up from 4 px below
  KIT.stage = function (el, delay, px) {
    if (BE.off()) return;
    var b = BE.body(el), y = b.spring('qgY', 'y', BE.DD.SNAP);
    b.set('opacity', 0); y.setTarget(px || 4, true); y.snap(px || 4);
    BE.after(delay, function () {
      BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } });
      y.setTarget(0, true);
    });
  };
  // DD close: the dialog fades 0.06 s while sinking 2 px, the scrim fades out 0.10 s; input is never blocked
  KIT.close = function (d, done) {
    d.dlg.style.pointerEvents = 'none'; d.scrim.style.pointerEvents = 'none';
    var s0 = parseFloat(d.scrim.style.opacity || '0.7');
    BE.tween({ from: s0, to: 0, dur: 0.10, update: function (v) { d.scrim.style.opacity = v; } });
    M.windowClose(d.dlg, function () { if (d.group.parentNode) d.group.parentNode.removeChild(d.group); if (done) done(); });
  };
  // A tooltip (or a {main, compare} pair) anchored to a control inside a dialog, beside the dialog's frame (DD
  // frame_rect placement: a window's tooltips go beside the window, never over it): the main panel right of the frame,
  // overlapping the anchor's rows; the Shift comparison stacked above it (DD place_pair's fallback when no side fits).
  // Both pop on S11 from the edge that faces the anchor.
  KIT.tipBeside = function (hud, t, anchor, frameEl, opts) {
    opts = opts || {};
    var T = BE.tips, main = t.main || t, cmp = t.compare || null, root = hud.layers.tips;
    var W = hud.layout.W, H = hud.layout.H, G = 4;
    var fr = BE.rectIn(frameEl, hud.root);
    root.appendChild(main);
    if (cmp) root.appendChild(cmp);
    var mw = main.offsetWidth, mh = main.offsetHeight, cw = cmp ? cmp.offsetWidth : 0, ch = cmp ? cmp.offsetHeight : 0;
    var x = Math.round(fr.x + fr.w + G), side = 'right';
    if (x + mw > W - G) { x = Math.round(fr.x - G - mw); side = 'left'; }
    var minY = cmp ? G + ch + G : G;
    var y = Math.round(anchor.y + anchor.h / 2 - mh / 2);
    y = Math.max(minY, Math.min(H - G - mh, y));
    BE.at(main, x, y);
    main.side = side;
    if (cmp) { BE.at(cmp, x, y - G - ch); cmp.side = 'above'; }
    if (!BE.off()) {
      if (opts.pop !== false) { M.pop(main, side); if (cmp) T.popCompare(cmp, main); }
      else if (cmp && opts.newCompare) M.pop(cmp, 'above');   // Shift pressed later: the comparison pops alone
    }
    return t;
  };
  // the live presenter for KIT.tipBeside (§15.5: 0.40-s delay, warm sweep, keyboard instant, Shift rebuilds in place
  // without re-popping the main panel, hidden on exit or any press). It plugs into BE.tips' presenter, so the global
  // Shift and press handlers drive it.
  KIT.attachBeside = function (owner, make, o) {
    var T = BE.tips, P = T.presenter, scope = BE.scope, timer = null;
    var st = { tips: null };
    function render(pop) {
      var had = !!(st.tips && st.tips.compare);
      T.hide(st.tips);
      var made = make(P.shift);
      if (!made) { st.tips = null; return; }
      st.tips = made.main ? made : { main: made, compare: null };
      KIT.tipBeside(o.hud, st.tips, BE.rectIn(owner, o.hud.root), o.frame, { pop: pop, newCompare: !had });
    }
    st.open = function (instant) {
      if (timer) { timer.cancel(); timer = null; }
      if (P.cur === st && st.tips) return;
      var warm = BE.clock.t - P.lastHide < 0.30, d = instant || warm ? 0 : T.delay;
      var go = function () { timer = null; if (P.cur && P.cur !== st) P.cur.close(); P.cur = st; render(true); };
      if (d <= 0) go(); else timer = BE.after(d, go, { scope: scope });
    };
    st.refresh = function () { if (st.tips) render(false); };
    st.close = function () {
      if (timer) { timer.cancel(); timer = null; }
      if (st.tips) { T.hide(st.tips); st.tips = null; P.lastHide = BE.clock.t; }
      if (P.cur === st) P.cur = null;
    };
    owner.addEventListener('pointerenter', function () { st.open(false); });
    owner.addEventListener('pointerleave', function () { st.close(); });
    owner.addEventListener('focus', function () { st.open(true); });
    owner.addEventListener('blur', function () { st.close(); });
    owner.tooltip = st;
    return st;
  };
  // an inline refusal (DD rejection): ±2 px, 4 x 0.04 s
  KIT.refuse = function (el) { M.shake(el, 2, 'x'); };
  // after a 1-turn act or Leave: the dialog closes and the map-area HUD comes back (it hides under exclusive windows)
  KIT.leave = function (d, after) {
    KIT.close(d, function () {
      d.hud.layers.maphud.style.display = '';
      if (after) after();
    });
  };
  // live keys: Esc = Leave, Enter = the primary button; the 0.25-s misinput guard (§15.4, §15.8)
  KIT.keys = function (ctx, d, onEsc, onEnter) {
    ctx.onKey(function (e) {
      if (!d.group.parentNode) return false;
      if (e.key === 'Escape') { if (onEsc) onEsc(); return true; }
      if (e.key === 'Enter') { if (BE.clock.t - d.openedAt < 0.25) return true; if (onEnter) onEnter(); return true; }
      return false;
    });
  };
  // wire a button's click to fn with the misinput guard
  KIT.click = function (d, btn, fn) {
    btn.addEventListener('click', function () { if (BE.clock.t - d.openedAt < 0.25) return; fn(); });
  };

  /* =================================================================================================================
     SCREEN 10 · the quest-giver states (scenario A: Standard vs Glacius, Warden L7, turn 412)
     ================================================================================================================= */
  var GLACIUS = '#8FE6FF';

  // the quest title line: "! Proof of the Shadow" (gold !), "… Thin the Owlbears" (muted …), "? Ore for the Forge" (gold ?)
  function questTitle(glyph, title) {
    return h('div.qg-qtitle', h('span.qg-qglyph' + (glyph === '…' ? '.muted' : ''), { text: glyph }), h('span.qg-qname', { text: title }));
  }
  function story(text) { return KIT.line('BodyLabel.qg-story', '“' + text + '”'); }
  function muted(text) { return KIT.line('MutedLabel', text); }

  // ---- the reward items of Ore for the Forge (R2: item level min(9, 7 + 2) = 9; CHOICE_OF_THREE rolls 0/0/85/15/0 for
  //      three different slots, the first from the Warden's favored types, §13.3, §9.7) ----
  function rewardModels() {
    var T = BE.tips;
    return [
      { kind: 'item', name: 'Sharp Sword of the Bear', rarity: 'rare', type: 'Sword', slot: 'Right hand', itemLevel: 9, art: 'sword',
        // §9.5's worked example: Attack round(11 × 1.10) = 12, Sharp T3 +2 (14), of the Bear T3 STR +3; requires 7
        stats: [{ stat: 'attack', text: '+12 Attack' }], weapon: 'Strength weapon · grade B',
        basic: { name: 'Sword Strike', range: 'melee', detail: '6 Slashing · crit 5%' },
        properties: [{ name: 'Sharp', text: '+2 Attack', stat: 'attack' }, { name: 'of the Bear', text: '+3 Strength', stat: 'strength' }],
        // A's Warden: Attack 11 − 3 (kit Sword) + 14 = 22; STR 12 + 3 (+1 Max HP each, §6.1)
        ifEquipped: [{ stat: 'attack', label: 'Attack', before: 11, after: 22 }, { stat: 'strength', label: 'Strength', before: 12, after: 15 },
          { stat: 'max_health', label: 'Max Health', before: 108, after: 111 },
          { label: 'Basic hit', before: 25, after: 45, formula: '(6 + 11) × 1.48 » (6 + 22) × 1.60' }],
        requires: 7, heroLevel: 7, context: 'reward', footer: ['CLICK: CHOOSE THIS REWARD', 'SHIFT: COMPARE'],
        compareTo: T ? T.kitItem('sword') : null, compareSlot: 'Right hand' },
      { kind: 'item', name: 'Sturdy Scale Mail of the Ox', rarity: 'rare', type: 'Mail', slot: 'Chest', itemLevel: 9, art: 'scale_mail',
        // Max HP round(8 × 1.10 × 14 / 6) = 21, Armor 3 (Rare); Sturdy T3 20 % of 21 = 4; of the Ox T3 VIT +3 (3 Max HP each)
        stats: [{ stat: 'max_health', text: '+21 Max Health' }, { stat: 'armor', text: '+3 Armor' }],
        properties: [{ name: 'Sturdy', text: '+4 Max Health', stat: 'max_health' }, { name: 'of the Ox', text: '+3 Vitality', stat: 'vitality' }],
        // A's Warden (Max HP 108, VIT 13): 108 − 8 (kit Scale Mail) + 21 + 4 + 3 × 3 = 134
        ifEquipped: [{ stat: 'max_health', label: 'Max Health', before: 108, after: 134 }, { stat: 'armor', label: 'Armor', before: 3, after: 4 },
          { stat: 'vitality', label: 'Vitality', before: 13, after: 16 }],
        requires: 7, heroLevel: 7, context: 'reward', footer: ['CLICK: CHOOSE THIS REWARD', 'SHIFT: COMPARE'],
        compareTo: T ? T.kitItem('scale_mail') : null, compareSlot: 'Chest' },
      { kind: 'item', name: 'Elusive Cloak of the Fox', rarity: 'epic', type: 'Cloak', slot: 'Cape', itemLevel: 9, art: 'cloak',
        // Max HP round(4 × 1.15 × 14 / 6) = 11, Evasion +5 % (Epic); T4: Elusive +5 %, of the Fox DEX +4, Frostproof +30 %
        stats: [{ stat: 'max_health', text: '+11 Max Health' }, { stat: 'evasion', text: '+5% Evasion' }],
        properties: [{ name: 'Elusive', text: '+5% Evasion', stat: 'evasion' }, { name: 'of the Fox', text: '+4 Dexterity', stat: 'dexterity' },
          { name: 'Frostproof', text: '+30% Cold resistance', el: 'cold' }],
        // A's Warden under Chilled 2 (the sidebar's chip): DEX 7 − 2 = 5, Cold resistance −10 % (§7.11)
        ifEquipped: [{ stat: 'max_health', label: 'Max Health', before: 108, after: 119 }, { stat: 'dexterity', label: 'Dexterity', before: 5, after: 9 },
          { label: 'Cold resistance', before: '−10%', after: '20%', delta: 30, unit: '%' }],
        requires: 7, heroLevel: 7, context: 'reward', footer: ['CLICK: CHOOSE THIS REWARD'] }
    ];
  }

  // ---- the per-state content ----
  var STATES = {
    // §13.3 offer view of a clue quest: Proof of the Shadow (Priestess Ilse, Harrowgate Heights, R3: §13.4's worked
    // example rewards 53 XP · 72 gold · choose 1 of 3, + 1 Lair Intel); Glacius's relic is the Rime Shard
    // A's run accepted it on turn 172 (the Messages log, screen 26), so the offer is that moment: stage 1, the Warden
    // level 4 (§6.8 L4 = STR +3, DEX +1, VIT +2: Max HP 89.5 shown 90, Energy 16.5 shown 17; Charge comes at L5, so slot 2
    // is empty), XP 56/61 (screen 15's level 5 on turn 176 follows), Lair Intel 1, no obelisk down; HP and gold illustrative
    offer: {
      run: { turn: 172, level: 4, maxHp: 90, hp: 77, xp: 56, xpNext: BE.data.xpToNext[4], maxPool: 17, pool: 12, gold: 88, lairIntel: 1, counter: '0/3',
        tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 0/3' }], emptySlots: [2],
        patch: { region: { name: 'Harrowgate Heights' }, conditions: [], calm: true, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        log: [{ t: 'You discover Harrowgate Heights. (+8 XP)', tone: 'xp', old: true }, { t: 'You see a Frost Obelisk. Two Frost Owlbears guard it.', tone: 'hunt', old: true },
          { t: 'Priestess Ilse tends her censer here, eyes on the north.', tone: 'quest' }] },
      dialog: function (ctx) {
        return {
          w: 360, portrait: 'priestess', portraitLabel: 'priestess (new art)', name: 'Priestess Ilse', subtitle: 'QUEST GIVER · HARROWGATE HEIGHTS',
          body: [
            questTitle('!', 'Proof of the Shadow'),
            story('The beasts out there carry Glacius\'s taint. Bring me three Rime Shards and I\'ll read where it comes from.'),
            KIT.section('THE TASK', [KIT.line('BodyLabel', 'Bring Ilse 3 Rime Shards.'), muted('Hostile creatures in R2 or deeper may carry one (35%).')]),
            KIT.section('REWARDS', KIT.rewards({ xp: 53, gold: 72, item: 'choose 1 of 3', intel: true, huntColor: GLACIUS })),
            KIT.line('MicroDimLabel.qg-foot', 'TALKING IS FREE · ACCEPTING COSTS 1 TURN')
          ],
          primary: { label: 'Accept', chip: '1 TURN',
            after: { toast: { text: 'Quest accepted: Proof of the Shadow.', kind: 'success' }, log: { t: 'Quest accepted: Proof of the Shadow.', tone: 'quest' }, track: 'Rime Shards 0/3' } }
        };
      }
    },
    // §13.3 in-progress view: task, live progress, hint (Huntmaster Kessa, Fernhollow Wood; §15.6's "2/3")
    // turn 340 of A's run (stage 2; level 7 came on turn 331, Stonewatch Fells is reached on 352; XP illustrative)
    in_progress: {
      run: { turn: 340, xp: 20, gold: 118, patch: { region: { name: 'Fernhollow Wood' }, conditions: [{ id: 'nourished', chip: 'NOURISHED 4' }], calm: true, badges: false,
        hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 1/3' }, { kind: 'quest', text: 'Rime Shards 1/3' }, { kind: 'quest', text: 'Owlbears slain 2/3' }],
        log: [{ t: 'You eat the Bread. (Nourished ×5)', old: true }, { t: 'You slay the Owlbear. (+7 XP) Thin the Owlbears 2/3.', tone: 'quest', old: true },
          { t: 'You reach Huntmaster Kessa.' }] },
      dialog: function () {
        return {
          w: 360, portrait: 'huntmaster', portraitLabel: 'huntmaster (new art)', name: 'Huntmaster Kessa', subtitle: 'QUEST GIVER · FERNHOLLOW WOOD',
          body: [
            questTitle('…', 'Thin the Owlbears'),
            KIT.section('THE TASK', [KIT.line('BodyLabel', 'Kill 3 Owlbears.'), KIT.progress('Owlbears slain', 2, 3),
              muted('Owlbears roam the woods south of the camp.')]),
            KIT.section('REWARDS', KIT.rewards({ xp: 34, gold: 48, item: 'a Rare or better item' }))
          ]
        };
      }
    },
    // §13.3 ready view with CHOICE_OF_THREE (Old Miner Bram, Stonewatch Fells, R2: 43 XP · 60 gold · choose 1 of 3)
    ready_choice: {
      run: { turn: 420, patch: { calm: true, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 1/3' }, { kind: 'ready', text: '? Return to Old Miner Bram' }, { kind: 'ready', text: '? Return to Huntmaster Kessa' }],
        log: [{ t: 'You slay the Troglodyte Miner. (+6 XP)', old: true }, { t: 'You pick up 2 Iron Ore. (Iron Ore 4/4)', tone: 'quest', old: true },
          { t: 'Quest complete: return to Old Miner Bram.', tone: 'quest' }] },
      dialog: function () {
        return {
          w: 360, portrait: 'old_miner', portraitLabel: 'old miner (new art)', name: 'Old Miner Bram', subtitle: 'QUEST GIVER · STONEWATCH FELLS',
          body: [
            questTitle('?', 'Ore for the Forge'),
            story('That\'s our ore, every lump of it. The forge eats tonight. Take your pick of what we hammered out.'),
            KIT.section('THE TASK', [KIT.progress('Iron Ore', 4, 4)]),
            null   // the REWARDS block with the three wells is built in build() (it needs the models)
          ],
          rewards: { xp: 43, gold: 60 },
          picked: 0,
          primary: { label: 'Complete', chip: '1 TURN',
            after: { toast: { text: 'Quest complete: Ore for the Forge.', kind: 'success' },
              log: { t: 'Quest complete: Ore for the Forge. +43 XP, +60 gold, Sharp Sword of the Bear.', tone: 'quest' }, done: '? Return to Old Miner Bram' } }
        };
      }
    },
    // the COLLECT refusal, shown in place of Complete (§13.1, §15.4): Elder Maren's Meat for the Camp, Raw Meat 3/5
    collect_refusal: {
      // at the Hunter's Camp (the hunt-start camp world): Elder Maren beside the hero, her quest accepted (…). A's run
      // completes it on turn 141 (the Messages log; the World Map and the Quest Log list it done), so this is turn 130:
      // stage 1, the Warden level 4 (Max HP 90, Energy 17, no Charge yet), Lair Intel 1; HP, XP and gold illustrative
      run: { turn: 130, level: 4, maxHp: 90, hp: 64, xp: 21, xpNext: BE.data.xpToNext[4], maxPool: 17, pool: 14, gold: 52, lairIntel: 1, counter: '0/3', emptySlots: [2],
        world: { id: 'camp', move: { elder_maren: [-1, 1] }, glyphs: { elder_maren: 'quest_accepted' } },
        patch: { region: { name: 'The Heartland' }, conditions: [], calm: true },
        tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 0/3' }, { kind: 'quest', text: 'Raw Meat 3/5' }],
        log: [{ t: 'You pick up Raw Meat. (Raw Meat 3/5)', tone: 'quest', old: true }, { t: 'You reach the Hunter\'s Camp.', old: true },
          { t: 'Bring 5 Raw Meat: you have 3.', tone: 'warn' }] },
      dialog: function () {
        return {
          w: 360, portrait: 'elder_maren', name: 'Elder Maren', subtitle: 'QUEST GIVER · THE HEARTLAND',
          body: [
            questTitle('…', 'Meat for the Camp'),
            story('Hunters fight on full bellies. Five cuts of raw meat: boar, stag, owlbear, I\'m not picky.'),
            KIT.section('THE TASK', [KIT.progress('Raw Meat', 3, 5), muted('Wild Boars, Stags and Owlbears nearly always carry some.')]),
            KIT.section('REWARDS', KIT.rewards({ xp: 34, gold: 48, item: 'choose 1 of 3' }))
          ],
          refusal: 'Bring 5 Raw Meat: you have 3.'
        };
      }
    }
  };

  function build(id) {
    return function (root, ctx) {
      var S = STATES[id];
      var hud = KIT.run(root, ctx, S.run);
      if (!hud) return;
      var spec = S.dialog(ctx);
      var leave = KIT.button('Leave');
      var buttons = [leave], primary = null, refusal = null, wells = null;
      if (spec.rewards) {   // the ready view: REWARDS + CHOOSE 1 OF 3 wells (36 x 36, the pick framed in accent)
        var models = rewardModels();
        wells = models.map(function (mo, i) {
          var sl = U.slot({ kind: 'bag', art: mo.art, rarity: mo.rarity, state: i === spec.picked ? 'selected' : null });
          sl.classList.add('qg-wellslot'); sl.model = mo; sl.setAttribute('tabindex', '0');
          return sl;
        });
        var pickName = h('div.qg-pickname', h('span.BodyLabel', { text: models[spec.picked].name, style: { color: 'var(--r-' + models[spec.picked].rarity + ')' } }),
          h('span.MicroLabel', { text: '  RARE SWORD · ITEM LEVEL 9' }));
        var rew = KIT.section('REWARDS', [KIT.rewards(spec.rewards)[0],
          h('div.MicroLabel.qg-choose', { text: 'CHOOSE 1 OF 3 · SHIFT COMPARES' }), h('div.qg-wells', wells), pickName]);
        spec.body[spec.body.indexOf(null)] = rew;
        spec.wells = wells; spec.pickName = pickName; spec.models = models;
      }
      if (spec.primary) {
        primary = KIT.button(spec.primary.label, { kind: 'primary', chip: spec.primary.chip, state: spec.wells && spec.picked == null ? 'disabled' : null });
        buttons.push(primary);
      }
      if (spec.refusal) {   // in place of Complete: the inline refusal in danger
        refusal = h('div.DangerLabel.qg-refusal', { text: spec.refusal });
        buttons.push(refusal);
      }
      var d = KIT.dialog(hud, { w: spec.w, portrait: spec.portrait, portraitLabel: spec.portraitLabel, name: spec.name, subtitle: spec.subtitle, body: spec.body, buttons: buttons });
      ctx.qg = { hud: hud, d: d, spec: spec, primary: primary, refusal: refusal, leave: leave };

      // ---- live behaviour ----
      // any press hides the tooltips (§15.5): the scripted one of the ready view and the live presenter's
      function hideTips() {
        var q = ctx.qg;
        if (q.scripted && BE.tips) { BE.tips.hide(q.scripted); q.scripted = null; }
        if (q.cursor) { q.cursor.remove(); q.cursor = null; }
        var P = BE.tips && BE.tips.presenter;
        if (P && P.cur && P.cur.close) P.cur.close();
      }
      function doLeave() { if (d.done) return; hideTips(); KIT.leave(d); }
      function doPrimary() {
        if (refusal) { KIT.refuse(refusal); return; }
        if (!primary || primary.disabled || d.done) return;
        hideTips();
        var a = spec.primary.after;
        if (spec.wells) { d.done = true; complete(a); return; }
        KIT.leave(d, function () {
          if (a && a.toast) hud.toast(a.toast.text, { kind: a.toast.kind });
          if (a && a.log) hud.addLog(a.log);
          if (a && a.track) trackerAdd(a.track);
        });
      }
      // the objective tracker (§15.3, §16.11): an accepted quest's row slides 8 px from the left (SNAP, fade 0.08 s);
      // a DONE row fades out over 1.0 s
      function trackerAdd(text) {
        var tr = hud.maphud.tracker; if (!tr) return;
        if (tr.children.length >= 4) tr.removeChild(tr.lastChild);
        var row = h('div.hud-tr-row.outline.BodyLabel', { text: text });
        tr.appendChild(row);
        if (BE.off()) return;
        var b = BE.body(row); b.set('opacity', 0);
        BE.tween({ dur: 0.08, update: function (v) { b.set('opacity', v); } });
        b.spring('trX', 'x', BE.DD.SNAP).snap(-8).setTarget(0, true);
      }
      function trackerDone(text) {
        var tr = hud.maphud.tracker; if (!tr) return;
        var row = Array.prototype.filter.call(tr.children, function (r) { return r.textContent === text; })[0];
        if (!row) return;
        BE.tween({ dur: BE.off() ? 0 : 1.0, update: function (v) { row.style.opacity = 1 - v; }, done: function () { row.remove(); } });
      }
      // §16.6 quest reward: "COMPLETE" stamps on the dialog (a 2-px drop, 3 dust puffs, ui_stamp), the dialog closes (a
      // 1-turn act), then the coins and the picked item fly to the HUD (screen 14's flight kit): the item to the BAG button
      // (which knocks 2 px), 2 + ⌈√60⌉ = 10 coins to the gold row, which counts up 137 → 197 with a hop. The XP grant
      // (45 + 43 = 88: the L7 Warden reaches level 8) plays screen 14's level-up moment, not repeated here.
      function complete(a) {
        var mo = spec.models[spec.picked], src = BE.rectIn(spec.wells[spec.picked], hud.root);
        var stamp = h('div.qg-stamp', U.glyph('check', 'var(--success)'), h('span', { text: 'COMPLETE' }));
        d.dlg.querySelector('.qg-head').appendChild(stamp);
        if (primary.rig) primary.rig.press();
        if (!BE.off()) {
          var sb = BE.body(stamp); sb.set('y', -2); sb.set('opacity', 0);
          BE.tween({ dur: 0.06, update: function (k) { sb.set('opacity', k); sb.set('y', Math.round(-2 * (1 - k))); } });
          var sr = BE.rectIn(stamp, d.dlg);
          [[-1, 0.2], [1, 0.2], [0, 1]].forEach(function (p, i) {   // 3 dust puffs from the stamp's foot
            var puff = BE.at(h('i.qg-puff'), Math.round(sr.x + sr.w / 2 + p[0] * (sr.w / 2 - 2)), Math.round(sr.y + sr.h - 2), 3, 3);
            d.dlg.appendChild(puff);
            var pb = BE.body(puff), dx = p[0] * 8 + (i === 2 ? 0 : 0), dy = i === 2 ? 5 : 2;
            BE.tween({ delay: 0.05, dur: 0.30, ease: BE.ease.outQuad, update: function (k) { pb.set('x', Math.round(dx * k)); pb.set('y', Math.round(dy * k)); pb.set('opacity', 1 - k); }, done: function () { puff.remove(); } });
          });
          M.shake(d.dlg, 2, 'y');
        }
        BE.after(BE.off() ? 0 : 0.45, function () {
          KIT.leave(d, function () {
            var K14 = BE.screens[14] && BE.screens[14].kit;
            var from = { x: src.x + src.w / 2, y: src.y + src.h / 2 };
            if (K14 && !BE.off()) {
              var bag = K14.centre(hud, hud.commands.BAG), goldEl = hud.rows.H5 && hud.rows.H5.querySelector('.GoldLabel');
              K14.flyIcon(hud, BE.art(mo.art, { size: 32 }), from, { x: bag.x, y: bag.y - 2 }, { dur: 0.45, lift: 20, pop: 0.08, shrink: 0.6, trail: '#F2C14E',
                onLand: function () { M.knock(hud.commands.BAG, 2, 0, 1); } });
              if (goldEl) {
                var gr = K14.centre(hud, goldEl), lands = K14.orbs(K14.fx(hud, 'flight'), from, { x: gr.x, y: gr.y }, { n: 10, color: '#F2C14E', gap: 0.03 });
                BE.after(lands[0], function () { M.countUp(goldEl, 137, 197, 0.4); M.hop(goldEl); });
              }
            }
            if (a && a.toast) hud.toast(a.toast.text, { kind: a.toast.kind });
            if (a && a.log) hud.addLog({ t: a.log.t.replace('Sharp Sword of the Bear', mo.name), tone: a.log.tone });
            if (a && a.done) trackerDone(a.done);
          });
        });
      }
      KIT.click(d, leave, doLeave);
      if (primary) KIT.click(d, primary, doPrimary);
      if (refusal) refusal.addEventListener('click', function () { KIT.refuse(refusal); });
      KIT.keys(ctx, d, doLeave, doPrimary);

      // the reward wells: click picks (accent frame, the press kick), hover shows the item tooltip; Shift compares
      if (spec.wells && BE.tips) {
        spec.wells.forEach(function (sl, i) {
          KIT.attachBeside(sl, function (shift) { return BE.tips.itemPair(BE.tips.merge(sl.model, { shift: shift })); }, { hud: hud, frame: d.dlg });
          sl.addEventListener('pointerenter', function () { if (ctx.qg.scripted) { BE.tips.hide(ctx.qg.scripted); ctx.qg.scripted = null; } if (ctx.qg.cursor) { ctx.qg.cursor.remove(); ctx.qg.cursor = null; } });
          sl.addEventListener('click', function () {
            if (d.done) return;
            spec.wells.forEach(function (o) { o.classList.remove('selected'); });
            sl.classList.add('selected'); spec.picked = i;
            if (sl.rig) sl.rig.press();
            var mo = sl.model, sub = (mo.rarity + ' ' + mo.type + ' · ITEM LEVEL ' + mo.itemLevel).toUpperCase();
            spec.pickName.firstChild.style.color = 'var(--r-' + mo.rarity + ')'; spec.pickName.firstChild.textContent = mo.name;
            spec.pickName.lastChild.textContent = '  ' + sub;
            if (primary && primary.disabled) { primary.disabled = false; primary.classList.remove('disabled'); }
          });
        });
      }
    };
  }

  function enter(id) {
    return function (ctx) {
      var q = ctx.qg;
      if (!q) return;
      var t = KIT.open(q.d);
      if (id === 'ready_choice' && BE.tips) {
        // the picked well hovered: its S7-S8 spring, then (0.40 s tooltip delay after the dialog settles) the item
        // tooltip pops (S11) with the Shift comparison: "EQUIPPED · RIGHT HAND"
        var well = q.spec.wells[q.spec.picked];
        ctx.after(t + 0.10, function () { if (well.rig) well.rig.show('hover selected', -1); });
        ctx.after(t + 0.50, function () {
          if (!q.d.group.parentNode) return;
          var a = BE.rectIn(well, q.hud.root);
          var pair = BE.tips.itemPair(BE.tips.merge(well.model, { shift: true }));
          KIT.tipBeside(q.hud, pair, a, q.d.dlg);
          q.scripted = pair;
          if (ctx.static) { q.cursor = U.cursor('hand', Math.round(a.x + 22), Math.round(a.y + 24)); q.hud.layers.cursor.appendChild(q.cursor); }
        });
      }
      if (id === 'collect_refusal' && q.refusal) {
        // the player presses Enter: Complete is refused inline (DD rejection shake ±2 px, 4 × 0.04 s)
        ctx.after(t + 0.35, function () { KIT.refuse(q.refusal); });
      }
    };
  }

  BE.screen({
    num: 10, slug: 'quest_giver', title: 'Quest-giver dialog',
    arrive: 'none',
    live: 'offer',
    kit: KIT,
    states: [
      { id: 'offer', label: 'Offer: a clue quest',
        caption: 'Offer view of a clue quest (§13.3, §13.4): Priestess Ilse in Harrowgate Heights offers Proof of the Shadow (Glacius\'s relic, the Rime Shard). Story, THE TASK (the objective and where), REWARDS "53 XP · 72 gold · choose 1 of 3" (R3, XP as granted) and "+1 Lair Intel" in hunt; [Leave] [Accept · 1 TURN]. Motion §16.11: scrim 0.10 s, frame fade + SNAP, the portrait well BOUNCEs from 6 px above, then title, text and buttons 0.03 s apart; S9 buttons. Priestess Ilse\'s portrait is the new 128-px NPC art (assets/sprites/npcs/priestess.png). A\'s run took it on turn 172 (the Messages log), so the sidebar is that moment: stage 1, the Warden level 4 (Max HP 90, Energy 17, slot 2 empty until Charge at level 5), Lair Intel 1, no obelisk down.',
        build: build('offer'), enter: enter('offer') },
      { id: 'in_progress', label: 'In progress',
        caption: 'In-progress view (§13.3): Huntmaster Kessa\'s Thin the Owlbears: the task, live progress "Owlbears slain 2/3" with the 60 × 4 bar, the hint "Owlbears roam the woods south of the camp."; [Leave] only. A in Fernhollow Wood on turn 340 (stage 2, level 7 since turn 331, a Rime Shard already carried; nothing in view).',
        build: build('in_progress'), enter: enter('in_progress') },
      { id: 'ready_choice', label: 'Ready: choice of 3 (picked, Shift compare)',
        caption: 'Ready view with CHOICE_OF_THREE (§13.3): Old Miner Bram\'s Ore for the Forge (R2: 43 XP · 60 gold, item level min(9, 7 + 2) = 9). Three 36 × 36 wells (Rare favored Sword first, a Rare Scale Mail, an Epic Cloak: three slots, 85/15 rarity), the pick framed in accent, hovered: §15.6\'s item tooltip (IF EQUIPPED for A\'s Warden: Attack 11 » 22, Basic hit 25 » 45) popping on S11 with the Shift comparison "EQUIPPED · RIGHT HAND". [Complete · 1 TURN] enabled by the pick. Live: click a well to pick, hold Shift to compare; Complete (or Enter) hides the tooltip, stamps "COMPLETE" on the dialog (§16.6: a 2-px drop, 3 dust puffs), closes it (1 turn), and the picked item flies to BAG while 10 coins fly to the gold row (137 → 197); the toast and log follow and the tracker\'s "? Return to Old Miner Bram" fades out (1.0 s). The XP grant (45 + 43: level 8) is screen 14\'s moment. The turn-in story line is illustrative.',
        build: build('ready_choice'), enter: enter('ready_choice') },
      { id: 'collect_refusal', label: 'COLLECT refusal',
        caption: 'The COLLECT refusal (§13.1, §15.4): Elder Maren\'s Meat for the Camp at the Hunter\'s Camp with Raw Meat 3/5, on turn 130 of A\'s run (it is turned in on turn 141: the World Map and the Quest Log list it done at turn 412), so the sidebar shows stage 1 and the Warden at level 4. In place of [Complete] the inline refusal "Bring 5 Raw Meat: you have 3." in danger; pressing Enter shakes it (DD rejection ±2 px, 4 × 0.04 s). No turn is spent.',
        build: build('collect_refusal'), enter: enter('collect_refusal') }
    ]
  });
})();
