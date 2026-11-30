/* =====================================================================================================================
   Screen 9 · Quest Log (GDD §13.5, §15.4, §15.6 quest template, §15.9 row 9, §16.11 UI motion).
   DD's in-run window in the LEFT dock, 240 × min(H − 16, 412), over scenario A's live run (the free rect and the camera
   follow the dock, so the map-area HUD keeps running beside it). Title "QUESTS" + key cap L + "3 ACTIVE". Sections,
   top to bottom: THE HUNT (the boss's 32-px head chip and name with its gate chip, LAIR INTEL ◆◆◇ 2/3 and the
   structures n/3, the Hunt objective, §14.5's Next line, the Intel sources), READY (gold "?"), ACTIVE, DONE collapsed.
   An entry shows its title, giver · region and task with a 60 × 4 progress bar; the selected entry opens its hint, its
   rewards as granted (§13.3: XP · gold · item, "+1 LAIR INTEL" for clue quests) and [Show on map]. Hovering an entry
   shows §15.6's quest tooltip (DD presenter, LEFT_DOCK side order). Values are scenario A's (§15.9) and §13.3/§13.4's.
   Motion (§16.11, DD): the window opens with a 0.08-s fade and a SNAP spring from 4 px, staged (sections 0.03 s apart,
   rows 0.02 s apart, nothing after 0.10 s, settled by 0.25 s); the progress bars count up (0.3-0.8 s QUAD out) and the
   Intel pips ping; selecting an entry stages its details in; DONE expands and collapses on a SNAP spring; every button
   springs (S9), the close button, key caps and rows' glyphs like small controls (S10). L or Esc closes (DD: the
   picture fades 0.06 s while sinking 2 px).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  function need(src, ok) {
    if (!ok() && !document.querySelector('script[src="' + src + '"]')) { var s = document.createElement('script'); s.src = src; s.async = false; document.head.appendChild(s); }
  }
  need('js/hud.js', function () { return !!BE.hud; });
  need('js/tooltips.js', function () { return !!BE.tips; });
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K;

  /* =================================================================== scenario A's quests (§13.3, §13.4, §15.9) */
  // rewards as granted: Standard ×0.8 (Camp/R1 34 XP · 48 gold, R2 43 · 60, R3 53 · 72)
  var Q = {
    ready: [
      { qid: 'owlbears', title: 'Thin the Owlbears', giver: 'Huntmaster Kessa', region: 'Fernhollow Wood', task: 'Owlbears slain', n: 3, of: 3,
        hint: 'Owlbears roam the berry slopes of Fernhollow Wood.', back: 14, reward: { xp: 34, gold: 48, item: 'Rare+ item' } }
    ],
    active: [
      { qid: 'ore', title: 'Ore for the Forge', giver: 'Old Miner Bram', region: 'Stonewatch Fells', task: 'Iron Ore', n: 2, of: 4,
        hint: 'Troglodyte Miners carry it (50%); Miner Brutes always do.', reward: { xp: 43, gold: 60, item: 'Choose 1 of 3' } },
      { qid: 'proof', title: 'Proof of the Shadow', giver: 'Priestess Ilse', region: 'Harrowgate Heights', task: 'Rime Shards', n: 1, of: 3, clue: true,
        hint: 'Hostile creatures in R2 or deeper may carry one (35%).', reward: { xp: 53, gold: 72, item: 'Choose 1 of 3', intel: true } }
    ],
    done: [
      { qid: 'meat', title: 'Meat for the Camp', giver: 'Elder Maren', region: 'The Heartland', task: 'Raw Meat', n: 5, of: 5, done: true,
        hint: 'Turned in on turn 141: Keen Short Bow.', reward: { xp: 34, gold: 48, item: 'Choose 1 of 3' } }
    ]
  };

  /* =================================================================== small parts */
  function pbar(n, of) {   // the 60 x 4 progress bar (§15.4)
    var b = h('span.ql-pbar' + (n >= of ? '.full' : ''), h('span.ql-pfill'));
    b.firstChild.style.width = Math.round(58 * n / of) + 'px';
    b._to = Math.round(58 * n / of);
    return b;
  }
  function rewardLine(r) {   // "★34 · ●48 · Rare+ item" (XP as granted, §13.3)
    var el = h('span.ql-reward.BodyLabel');
    el.appendChild(U.glyph('star', 'var(--xp)')); el.appendChild(h('span.XpLabel', { text: String(r.xp) }));
    el.appendChild(h('span.MutedLabel', { text: ' · ' }));
    el.appendChild(U.glyph('coin', 'var(--gold)')); el.appendChild(h('span.GoldLabel', { text: String(r.gold) }));
    el.appendChild(h('span.MutedLabel', { text: ' · ' }));
    el.appendChild(h('span', { text: r.item }));
    return el;
  }
  // a map icon tinted in code (white glyph -> colour), 12 x 12
  function mapIcon(name, tint) {
    var box = h('span.ql-ic'), c = document.createElement('canvas'); c.width = 12; c.height = 12; box.appendChild(c);
    BE.loadArt('map:' + name, function (img) {
      if (!img) { box.innerHTML = ''; box.appendChild(BE.placeholder(name, 12, 12, { short: '·' })); return; }
      var g = c.getContext('2d'); g.imageSmoothingEnabled = false; g.drawImage(img, 0, 0, 12, 12);
      if (tint) { g.globalCompositeOperation = 'multiply'; g.fillStyle = tint; g.fillRect(0, 0, 12, 12); g.globalCompositeOperation = 'destination-in'; g.drawImage(img, 0, 0, 12, 12); }
    });
    return box;
  }
  function tipModel(q) {
    return { kind: 'quest', title: q.title, giver: q.giver, region: q.region, progress: { label: q.task, n: q.n, of: q.of },
      hint: q.n >= q.of ? null : q.hint, reward: q.reward, ready: q.back ? { giver: q.giver, steps: q.back } : null, hunt: q.clue ? 'glacius' : null };
  }

  /* =================================================================== the window */
  function shell(o) {
    var win = U.gameWindow({ dock: 'left', w: o.w, h: o.h, title: o.title, focused: o.focused });
    win.classList.add('ql-win');
    var bar = win.bar, lab = bar.firstChild;
    lab.parentNode.insertBefore(U.keycap(o.key), lab.nextSibling);
    var cnt = h('span.MicroLabel.ql-counter', { text: o.counter });
    bar.insertBefore(cnt, bar.querySelector('.bar-close'));
    var content = BE.at(h('div.ql-content'), 5, 5, o.w - 20, o.h - 36);
    win.body.appendChild(content);
    win.content = content;
    return win;
  }

  function build(root, ctx, o) {
    o = o || {};
    root.classList.add('ql-screen', 'hunt-glacius');
    var A = ctx.scenario('A'), b = BE.data.bosses[A.boss];
    var hud = null, dockH = Math.min(ctx.H - 16, 412);
    if (BE.hud) hud = BE.hud.render(root, { scenario: 'A', size: ctx.W + 'x' + ctx.H, docks: { left: 240 }, quiet: true, passive: true });
    else BE.warn('quest log: js/hud.js is not loaded');
    var layer = hud ? hud.layers.windows : root;
    var win = shell({ w: 240, h: dockH, title: 'Quests', key: 'L', counter: (Q.ready.length + Q.active.length) + ' active', focused: true });
    win.style.pointerEvents = 'auto';
    layer.appendChild(win);
    var cw = 220, chH = dockH - 36;
    var list = BE.at(h('div.ql-list'), 0, 0, cw, chH - 13);
    win.content.appendChild(list);
    var foot = BE.at(h('div.MicroLabel.ql-foot', { text: 'ARROWS SELECT · ENTER MAP · L CLOSE' }), 0, chH - 11, cw, 11);
    win.content.appendChild(foot);
    var S = { root: root, ctx: ctx, hud: hud, win: win, list: list, sel: o.select || 'proof', doneOpen: !!o.doneOpen, stage: [], bars: [], entries: {} };
    ctx.ql = S;

    /* ---- THE HUNT (§13.5, §14.5) ---- */
    var hh = h('div.SectionHeader.ql-sec', { text: 'The Hunt' });
    var well = h('div.InsetPanel.ql-well', BE.art(b.art, { size: 32, crop: 'head', label: b.shortName }));
    well.rig = BE.hover.slot(well, { icon: well.firstChild });
    var l1 = h('div.ql-hl1', h('span.HuntLabel', { text: b.name }), U.chip(A.gateChip, { kind: 'hunt' }));
    var pips = U.intelPips(A.lairIntel, 3, b.color);
    var l2 = h('div.ql-hl2', h('span.MicroBoldLabel', { text: 'Lair Intel' }), pips, h('span.MicroBoldLabel.c-hunt', { text: A.lairIntel + '/3' }),
      h('span.MicroDimLabel', { text: '·' }), mapIcon('structure_obelisk', b.color), h('span.BodyLabel', { text: A.structures.done + '/' + A.structures.total }));
    var top = h('div.ql-htop', well, h('div.ql-hcol', l1, l2));
    var obj = h('div.HuntLabel.ql-obj', { text: '◆ ' + b.objectiveLines[0].replace('n/3', A.structures.done + '/3') });
    var next = h('div.MutedLabel.ql-next', { text: 'Search the circles. Intel 3 marks the lair.' });
    var src = h('div.MicroLabel.ql-src', { text: 'Clue sites 1/3 · clue quests 0/2 · rumors bought 0' });
    var hunt = h('div.ql-hunt', top, obj, next, src);
    hunt.addEventListener('click', function () { showOnMap(S, null); });
    list.appendChild(hh); list.appendChild(hunt);
    S.stage.push({ el: hh, kind: 'section' }, { el: top, kind: 'row' }, { el: obj, kind: 'row' }, { el: next, kind: 'row' }, { el: src, kind: 'row' });
    S.pips = pips;
    if (BE.tips) BE.tips.attach(hunt, function () {
      return BE.tips.fromModel({ kind: 'bossTracker', name: b.name, subtitle: 'BOSS · ' + b.biome.toUpperCase() + ' · STANDARD HUNT', hunt: 'glacius',
        gate: b.gateLine, intel: 'Lair Intel 2/3: its obelisks are circled on your map.', next: 'Next: search the circles. Intel 3 marks the lair.', stage: 'Hardened Scales: Guard 5 (stage 3).' });
    }, { placement: 'leftDock', root: root });

    /* ---- READY, ACTIVE, DONE ---- */
    section(S, 'ready', 'Ready', Q.ready);
    section(S, 'active', 'Active', Q.active);
    var dh = h('div.SectionHeader.ql-sec.ql-done-head', { attrs: { tabindex: '0' } }, h('span.ql-tri', U.glyph(S.doneOpen ? 'tri_down' : 'tri_right', 'var(--title-text)')), h('span', { text: 'Done' }), h('span.ql-hcount', { text: String(Q.done.length) }));
    dh.rig = BE.hover.small(dh, { content: '.ql-tri' });
    list.appendChild(dh); S.stage.push({ el: dh, kind: 'section' });
    var doneBox = h('div.ql-donebox');
    Q.done.forEach(function (q) { doneBox.appendChild(entry(S, q, 'done')); });
    if (!S.doneOpen) doneBox.style.display = 'none';
    list.appendChild(doneBox);
    dh.addEventListener('click', function () { toggleDone(S, dh, doneBox); });
    S.doneHead = dh; S.doneBox = doneBox;

    /* ---- the close button, keys ---- */
    var close = win.bar.querySelector('.bar-close');
    if (close) close.addEventListener('click', function () { closeLog(S); });
    ctx.onKey(function (e) {
      if (!win.isConnected || S.closing) return false;
      var all = Q.ready.concat(Q.active).concat(S.doneOpen ? Q.done : []);
      var idx = all.map(function (q) { return q.qid; }).indexOf(S.sel);
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { var n = all[(idx + (e.key === 'ArrowDown' ? 1 : -1) + all.length) % all.length]; select(S, n.qid, true); return true; }
      if (e.key === 'Enter') { var q0 = all[idx]; if (q0) showOnMap(S, q0); return true; }
      if (e.key === 'Escape' || ((e.key === 'l' || e.key === 'L') && !e.shiftKey)) { closeLog(S); return true; }
      return false;
    });
    select(S, S.sel, false);
    return S;
  }
  function section(S, kind, title, quests) {
    var head = h('div.SectionHeader.ql-sec', kind === 'ready' ? h('span.ql-q', { text: '?' }) : null, h('span', { text: title }), h('span.ql-hcount', { text: String(quests.length) }));
    S.list.appendChild(head); S.stage.push({ el: head, kind: 'section' });
    quests.forEach(function (q) { S.list.appendChild(entry(S, q, kind)); });
  }
  // one entry (DD ListRow): title (+ the READY "?"), giver · region, task with its 60 x 4 bar; details when selected
  function entry(S, q, kind) {
    var row = h('div.ListRow.ql-entry.' + kind, { attrs: { tabindex: '0' }, data: { q: q.qid } });
    // the title row carries the clue quest's "+1 LAIR INTEL" badge, so a clue quest reads as one even when collapsed
    var t = h('div.ql-title', kind === 'ready' ? h('span.GoldLabel.ql-glyph', { text: '?' }) : null,
      h('span.' + (kind === 'ready' ? 'GoldLabel' : kind === 'done' ? 'DimLabel' : 'BodyLabel') + '.ql-tname', { text: q.title }),
      q.reward.intel ? h('span.ql-badge', U.chip('+1 Lair Intel', { kind: 'hunt' })) : null);
    var g = h('div.MicroLabel.ql-giver', { text: q.giver + ' · ' + q.region });
    var bar = pbar(q.n, q.of);
    var task = h('div.ql-task', h('span.' + (kind === 'done' ? 'DimLabel' : 'BodyLabel'), { text: q.task }), bar,
      h('span.' + (q.n >= q.of ? 'SuccessLabel' : 'BodyLabel') + '.ql-num', { text: q.n + '/' + q.of }));
    row.appendChild(t); row.appendChild(g); row.appendChild(task);
    var det = h('div.ql-det');
    if (kind === 'ready') det.appendChild(h('div.GoldLabel.ql-hint', { text: 'Return to ' + q.giver + ' · ' + q.back + ' steps.' }));
    else det.appendChild(h('div.MutedLabel.ql-hint', { text: q.hint }));
    // rewards as granted (+ [Show on map] on the same row)
    var rw = h('div.ql-rw', rewardLine(q.reward));
    if (kind !== 'done') {
      var btn = U.button('Show on map', { kind: 'action' });
      btn.classList.add('ql-map');
      btn.addEventListener('click', function (e) { e.stopPropagation(); showOnMap(S, q); });
      rw.appendChild(btn);
      row.btn = btn;
    }
    det.appendChild(rw);
    row.appendChild(det);
    row.det = det;
    row.addEventListener('click', function () { select(S, q.qid, true); });
    row.addEventListener('dblclick', function () { showOnMap(S, q); });
    if (BE.tips) BE.tips.attach(row, function () { return BE.tips.quest(tipModel(q)); }, { placement: 'leftDock', root: S.root });
    S.entries[q.qid] = row;
    S.bars.push(bar);
    S.stage.push({ el: row, kind: 'row' });
    return row;
  }
  // selection: the selected entry opens its details (hint, rewards, [Show on map]); its parts stage in (DD SNAP)
  function select(S, qid, animate) {
    S.sel = qid;
    Object.keys(S.entries).forEach(function (id) {
      var row = S.entries[id], on = id === qid;
      row.classList.toggle('selected', on);
      row.det.style.display = on ? '' : 'none';
      if (on && animate && !BE.off()) {
        Array.prototype.forEach.call(row.det.children, function (el, k) {
          var bd = BE.body(el); bd.set('opacity', 0); el.style.visibility = 'hidden';
          var sp = bd.spring('selY', 'y', BE.DD.SNAP).hold(-4);
          BE.after(0.02 * k, function () { el.style.visibility = ''; sp.setTarget(0, true); BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { bd.set('opacity', v); } }); });
        });
        if (row.btn && row.btn.rig) BE.after(0.06, function () { row.btn.rig.scale.kick(2); });
      }
    });
  }
  function toggleDone(S, head, box) {
    S.doneOpen = !S.doneOpen;
    var tri = head.querySelector('.ql-tri');
    tri.innerHTML = ''; tri.appendChild(U.glyph(S.doneOpen ? 'tri_down' : 'tri_right', 'var(--title-text)'));
    if (head.rig) head.rig.press();
    box.style.display = S.doneOpen ? '' : 'none';
    if (S.doneOpen && !BE.off()) Array.prototype.forEach.call(box.children, function (el, k) {
      var bd = BE.body(el); bd.set('opacity', 0);
      bd.spring('dnY', 'y', BE.DD.SNAP).snap(-6).setTarget(0, true);
      BE.tween({ from: 0, to: 1, delay: 0.02 * k, dur: 0.08, update: function (v) { bd.set('opacity', v); } });
    });
  }
  function showOnMap(S, q) {
    var btn = q && S.entries[q.qid] && S.entries[q.qid].btn;
    if (btn && btn.rig) btn.rig.press();
    if (S.ctx.live) { closeLog(S, function () { S.ctx.go('world_map', { via: 'cut', state: q && q.qid === 'owlbears' ? 'local_path' : 'island_intel2' }); }); return; }
  }
  function closeLog(S, then) {
    if (S.closing) return; S.closing = true;
    if (BE.tips && BE.tips.presenter.cur) BE.tips.presenter.cur.close();
    M.windowClose(S.win, function () { S.win.style.visibility = 'hidden'; if (then) then(); else if (S.ctx.live) S.ctx.go('in_run_hud', { via: 'cut' }); });
  }

  /* =================================================================== motion */
  // DD's staged opening (dungeon window cap): sections from 0.04 s, 0.03 s apart, rows 0.02 s apart, nothing after
  // 0.10 s; each part fades 0.08 s while a SNAP spring lifts it 4 px; the boss chip's well BOUNCEs from 6 px above
  function ddStage(list) {
    if (BE.off()) return;
    var t = 0.04, first = true;
    list.forEach(function (it) {
      if (!first) t += it.kind === 'section' ? 0.03 : 0.02;
      first = false;
      var d = Math.min(t, 0.10), el = it.el, b = BE.body(el);
      el.style.visibility = 'hidden';
      var sp = b.spring('stY', 'y', BE.DD.SNAP).hold(4);   // held until its start time (snap alone flies home while hidden)
      b.set('opacity', 0);
      BE.after(d, function () { el.style.visibility = ''; sp.setTarget(0, true); BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } }); });
    });
  }
  function enter(ctx, o) {
    var S = ctx.ql; if (!S) return;
    o = o || {};
    M.windowOpen(S.win);
    ddStage(S.stage);
    var well = S.list.querySelector('.ql-well');
    if (well && !BE.off()) { var wb = BE.body(well); wb.spring('bnY', 'y', BE.DD.BOUNCE).hold(-6); BE.after(0.06, function () { wb.get('bnY').setTarget(0, true); }); }
    // counters: the bars fill (0.3-0.8 s QUAD out) and the Intel pips ping one after another
    S.bars.forEach(function (bar, k) {
      var f = bar.firstChild, to = bar._to;
      if (BE.off()) return;
      f.style.width = '0px';
      BE.tween({ from: 0, to: to, delay: 0.12 + 0.03 * k, dur: 0.45, ease: BE.ease.outQuad, update: function (v) { f.style.width = Math.round(v) + 'px'; },
        done: function () { if (bar.classList.contains('full')) M.hop(bar); } });
    });
    if (!BE.off()) Array.prototype.forEach.call(S.pips.querySelectorAll('.pip'), function (pip, k) {
      var b = BE.body(pip, { pivot: '50% 50%' }); BE.after(0.16 + 0.06 * k, function () { b.spring('pipS', 's', K.SLOT).kick(4); });
    });
    // the forced look: the pointer on the selected entry's [Show on map] (S9 hover), or an entry's tooltip
    if (o.hoverMap) {
      var row = S.entries[S.sel], btn = row && row.btn;
      if (btn) BE.after(0.30, function () {
        btn.rig.show('hover', 1);
        var r = BE.rectIn(btn, S.root);
        S.root.appendChild(U.cursor('hand', Math.round(r.x + r.w * 0.62), Math.round(r.y + 12)));
      });
    }
    if (o.tipFor) {
      var tr = S.entries[o.tipFor];
      BE.after(0.30, function () {
        tr.classList.add('hover');
        var tip = BE.tips ? BE.tips.quest(tipModel(Q.active.concat(Q.ready).filter(function (q) { return q.qid === o.tipFor; })[0])) : null;
        if (!tip) return;
        S.root.appendChild(tip);
        var r = BE.rectIn(tr, S.root);
        BE.tips.place(tip, { x: 8, y: Math.round(r.y), w: 240, h: Math.round(r.h) }, 'leftDock', { pop: false });
        // never over the hero's cell (§15.5): slide below it when the dock-side spot would cover it
        if (S.hud) {
          var hc = S.hud.cell(0, 0), tx = tip.offsetLeft, ty = tip.offsetTop, tw = tip.offsetWidth, th = tip.offsetHeight;
          if (tx < hc.x + hc.w && hc.x < tx + tw && ty < hc.y + hc.h && hc.y < ty + th) tip.style.top = Math.min(ctx.H - th - 4, hc.y + hc.h + 4) + 'px';
        }
        tip.style.visibility = 'hidden';
        BE.after(0.40, function () { tip.style.visibility = ''; BE.tips.pop(tip); });
        S.root.appendChild(U.cursor('arrow', Math.round(r.x + 120), Math.round(r.y + 9)));
      });
    }
  }

  var CAP = ' DD window in the LEFT dock (240 × 412) beside scenario A\'s live run (the free rect and camera follow the dock; the tracker and toasts stay). R replays the opening: 0.08-s fade + SNAP from 4 px, staged sections (0.03 s) and rows (0.02 s), the bars count up, the pips ping, the chip\'s well bounces. Click an entry to select it (its details stage in), click DONE to expand it, hover an entry for its §15.6 quest tooltip; ↑↓ select, Enter shows it on the map, L / Esc closes.';
  BE.screen({
    num: 9, slug: 'quest_log', title: 'Quest Log', arrive: 'none', live: 'log',
    states: [
      { id: 'log', label: 'THE HUNT, READY, ACTIVE, DONE',
        caption: '"QUESTS · L" · "3 ACTIVE". THE HUNT: Glacius\'s head chip, "Glacius, the Rimeback" with WARDED, LAIR INTEL ◆◆◇ 2/3 and the obelisks 1/3, "◆ Shatter the Frost Obelisks 1/3", "Search the circles. Intel 3 marks the lair." (the Next line of §14.5), "Clue sites 1/3 · clue quests 0/2 · rumors bought 0". READY (gold "?"): Thin the Owlbears (Huntmaster Kessa · Fernhollow Wood, 3/3). ACTIVE: Ore for the Forge (Old Miner Bram · Stonewatch Fells, Iron Ore 2/4) and the clue quest Proof of the Shadow (Priestess Ilse · Harrowgate Heights, Rime Shards 1/3), with the "+1 LAIR INTEL" badge on its title row, selected: its hint, "★53 · ●72 · Choose 1 of 3" and [Show on map] under the pointer. DONE (1) collapsed.' + CAP,
        build: function (root, ctx) { build(root, ctx, { select: 'proof' }); },
        enter: function (ctx) { enter(ctx, { hoverMap: true }); } },
      { id: 'ready_tip', label: 'READY selected + entry tooltip',
        caption: 'The same log opened from the tracker\'s "? Return to Huntmaster Kessa" (the READY quest selected: "Return to Huntmaster Kessa · 14 steps.", "★34 · ●48 · Rare+ item", [Show on map]), and the pointer over Ore for the Forge showing §15.6\'s quest tooltip (QUEST · OLD MINER BRAM · STONEWATCH FELLS · Iron Ore 2/4 · hint · reward · CLICK: QUEST LOG · RIGHT-CLICK: SHOW ON MAP) on the dock\'s side.' + CAP,
        build: function (root, ctx) { build(root, ctx, { select: 'owlbears' }); },
        enter: function (ctx) { enter(ctx, { tipFor: 'ore' }); } }
    ]
  });
})();
