/* =====================================================================================================================
   Screen 27 · Banners and confirmations — GDD §3 (stage change), §2 S7 (closing the window), §12.4 + §14.5 (Lair Intel
   gain), §14.2 + §14.4 (region discovery, pings), §15.2 (H1, H2, H4), §15.3 (banners and toasts), §15.9 row 27,
   §16.8 (stage moments), §16.11-16.12 (banners, toasts, modals: DH's popup S19 [USER]).
   - A's stage banner at turn 400: "STAGE 3 OF 6" (hunt) / "Rivers freeze in their beds." / "800 turns left" (priority 3,
     held 1.6 s, letters over 0.3 s); the corruption fill flashes white twice (2 × 0.10 s), the passed 400 tick pulses 3
     times, "STAGE 2/6" hops to "STAGE 3/6"; a dark ripple from the map area's edges (Bayer vignette 0 -> 48 -> 0 canvas
     px over 0.8 s), the world tint +5 % toward Glacius's colour over 1.5 s, trauma 0.30; the warning toast "Stage 3/6:
     the corruption spreads. Traders restocked." (3.5 s) and §3's log line.
   - The region-discovered banner (§14.2: DD floor banner, in 0.20 s, hold 1.20 s, out 0.40 s, letters over 0.3 s):
     "Discovered: Stonewatch Fells" / "Stonebarrow Highlands · Ring 2 · Levels 5-9 · +6 XP"; H4 cross-fades (0.12 s), the
     XP bar counts up (+6), the log line.
   - The Lair Intel toast (hunt kind, 3.5 s) "Lair Intel 2/3: the Frost Obelisks are marked on your map.", the boss
     tracker's second diamond filling and pinging, the new "?" circle drawn on the minimap and both Hunt markers pinging
     twice (DD's ring 3 -> 9 px over 0.6 s), the log line.
   - "Quit Boss Extermination?" / "The hunt in progress will be lost." [Cancel] [Quit] (§2 S7: the window X or Alt+F4
     during a hunt) as a DH popup (S19: rises 159 px in 0.45 s OUT overhead, then a +3 /s pop; the scrim to 60 % in
     0.35 s; sinks 193 px on close), its title, line and buttons staged in (S17), springy buttons (S9), DD's 0.25-s
     misinput guard; Esc or Cancel sinks it; Quit closes the game (a 0.4-s fade to void here).
   Uses screen 14's in-run moment kit (BE.screens[14].kit).
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  function kit() { return BE.screens[14] && BE.screens[14].kit; }
  var SA = D.scenarios.A, GL = D.bosses.glacius;
  var LOG = [
    { t: 'You eat the Bread. (Nourished ×5)', old: true },
    { t: 'You pick up 2 Iron Ore. (Iron Ore 2/4)', tone: 'quest', old: true },
    { t: 'You stop: an Ogre Brute comes into view.', old: true },
    { t: 'The Ogre Brute notices you!', tone: 'warn' }
  ];
  function runView(root, ctx, opts) {
    var KIT = kit(); if (!KIT) { BE.reportError('screen 27 needs screen 14\'s kit'); return null; }
    root.classList.add('bc-screen');
    var o = { scenario: 'A', toasts: [], log: LOG.map(function (l) { return { t: l.t, tone: l.tone, old: l.old }; }) };
    for (var k in opts || {}) o[k] = opts[k];
    var hud = KIT.hud(root, ctx, o);
    if (!hud) return null;
    KIT.fx(hud, 'world');
    return { hud: hud, KIT: KIT };
  }

  /* ================================================================ A's stage banner (turn 400) */
  // the corruption × biome tint (§16.8: +5 % toward the boss colour per stage; CanvasModulate = biome tint × corruption)
  function tintOf(KIT, stage) {
    var bt = [0.94, 0.92, 0.88], bc = KIT.rgb(GL.color).map(function (x) { return x / 255; }), k = 0.05 * (stage - 1);
    return bt.map(function (b, i) { return b * (1 + (bc[i] - 1) * k); });
  }
  function rgbCss(t) { return 'rgb(' + t.map(function (x) { return Math.round(x * 255); }).join(',') + ')'; }
  // the dark ripple from the map area's edges: a void Bayer vignette at depths 8..48 canvas px, precomputed and swapped
  function rippleFrames(hud, KIT) {
    var L = hud.layout, W = L.mapW, H = L.H, depths = [8, 16, 24, 32, 40, 48];
    var host = BE.at(h('div.bc-ripple'), 0, 0, W, H); hud.layers.fx.appendChild(host);
    var frames = depths.map(function (depth) {
      var c = document.createElement('canvas'); c.width = W; c.height = H;
      var g = c.getContext('2d'), img = g.createImageData(W, H), d = img.data;
      function put(x, y) {
        var dd = Math.min(x, W - 1 - x, y, H - 1 - y); if (dd >= depth) return;
        if (0.92 * Math.pow(1 - dd / depth, 1.1) <= KIT.bayer(x, y)) return;
        var o = (y * W + x) * 4; d[o] = 12; d[o + 1] = 11; d[o + 2] = 16; d[o + 3] = 255;
      }
      for (var y = 0; y < H; y++) {
        if (y < depth || y >= H - depth) { for (var x = 0; x < W; x++) put(x, y); }
        else { for (var x1 = 0; x1 < depth; x1++) put(x1, y); for (var x2 = W - depth; x2 < W; x2++) put(x2, y); }
      }
      g.putImageData(img, 0, 0);
      c.className = 'bc-ripple-f'; c.style.display = 'none';
      host.appendChild(c);
      return c;
    });
    var cur = -1;
    return { show: function (k) { if (k === cur) return; if (cur >= 0) frames[cur].style.display = 'none'; if (k >= 0) frames[k].style.display = ''; cur = k; }, n: depths.length };
  }
  function buildStage(root, ctx) {
    var v = runView(root, ctx, { turn: 400 }); if (!v) return;
    var hud = v.hud, KIT = v.KIT, R = hud.rows;
    // the round before: turn 399, stage 2 (the 400 tick not yet passed), the stage-2 tint
    var left = R.H1.querySelector('.text.left'), right = R.H1.querySelector('.text.right'), ticks = R.H1.querySelectorAll('.stage-tick');
    left.textContent = 'CORRUPTION 399/1200'; right.textContent = 'STAGE 2/6';
    if (ticks[1]) ticks[1].classList.remove('passed');
    KIT.bar(R.H1, { v: 399 / 1200 });
    var turnSpan = R.H5.lastChild; if (turnSpan) turnSpan.textContent = ' · Turn 399';
    if (hud.tintEl) hud.tintEl.style.background = rgbCss(tintOf(KIT, 2));
    ctx.parts = { hud: hud, KIT: KIT, ripple: rippleFrames(hud, KIT), left: left, right: right, tick: ticks[1], turnSpan: turnSpan };
  }
  function enterStage(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT, R = hud.rows, sb = SA.stageBanner;
    ctx.after(0, function () {
      // the banner (priority 3, held 1.6 s), the stage_gong, trauma 0.30
      KIT.banner(hud, [{ text: sb[0], cls: 'MicroBold2xLabel lu-hunt' }, { text: sb[1], cls: 'TitleLabel' }, { text: sb[2], cls: 'MutedLabel' }], 1.6);
      KIT.shake(hud, 0.30);
      // H1: 400/1200, STAGE 3/6 (a number hop), the fill flashes white twice, the passed tick pulses 3 times
      p.left.textContent = 'CORRUPTION 400/1200'; p.right.textContent = 'STAGE 3/6';
      if (!BE.off()) M.hop(p.right, true);
      KIT.bar(R.H1, { v: 400 / 1200, fill: '#FFFFFF' });
      if (p.turnSpan) p.turnSpan.textContent = ' · Turn 400';
      if (p.tick) p.tick.classList.add('passed');
      KIT.newRound(hud);
      KIT.log(hud, sb[1].replace(/\.$/, '') + ' (stage 3/6): 800 turns left.', 'hunt');
    });
    ctx.after(0.10, function () { KIT.bar(R.H1, { fill: null }); });
    ctx.after(0.15, function () { KIT.bar(R.H1, { fill: '#FFFFFF' }); });
    ctx.after(0.25, function () { KIT.bar(R.H1, { fill: null }); });
    [0, 0.3, 0.6].forEach(function (t) {
      ctx.after(t, function () { if (p.tick) p.tick.classList.add('bc-pulse'); });
      ctx.after(t + 0.15, function () { if (p.tick) p.tick.classList.remove('bc-pulse'); });
    });
    // the dark ripple: depth 0 -> 48 -> 0 over 0.8 s
    ctx.tween({ dur: 0.8, update: function (k) {
      var depth = 48 * Math.sin(Math.PI * k), i = Math.round(depth / 8) - 1;
      p.ripple.show(k >= 1 ? -1 : Math.min(p.ripple.n - 1, i));
    }, done: function () { p.ripple.show(-1); } });
    // the world tint +5 % toward the boss colour over 1.5 s
    var t2 = tintOf(KIT, 2), t3 = tintOf(KIT, 3);
    ctx.tween({ dur: 1.5, update: function (k) { if (hud.tintEl) hud.tintEl.style.background = rgbCss(t2.map(function (a, i) { return a + (t3[i] - a) * k; })); } });
    ctx.after(0.10, function () { KIT.toast(hud, ctx, 'Stage 3/6: the corruption spreads. Traders restocked.', 'warning', 3.5); });
  }

  /* ================================================================ region discovered (§14.2) */
  // A's run entered Stonewatch Fells from Harrowgate Heights on turn 352 (the Messages log, screen 26; both regions are
  // discovered on the World Map, screen 8): stage 2, one obelisk down, a Rime Shard carried, Bram's ore quest not yet taken
  var REGION = { prev: 'Harrowgate Heights', name: SA.region.name, line: 'Stonebarrow Highlands · Ring 2 · Levels 5-9 · +6 XP', xp: 6, turn: 352, after: 32 /* illustrative */, gold: 121 /* illustrative */,
    tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 1/3' }, { kind: 'quest', text: 'Rime Shards 1/3' }, { kind: 'quest', text: 'Owlbears slain 2/3' }],
    conditions: [{ id: 'chilled', chip: 'CHILLED 1' }],
    log: [{ t: 'You pick up a Rime Shard. (Rime Shards 1/3)', tone: 'quest', old: true }, { t: 'You reach level 7. (Strength +1, Vitality +1)', tone: 'xp', old: true },
      { t: 'You stop: an Ogre Brute comes into view.', old: true }, { t: 'The Ogre Brute notices you!', tone: 'warn' }] };
  function buildRegion(root, ctx) {
    var v = runView(root, ctx, { turn: REGION.turn, gold: REGION.gold, tracker: REGION.tracker.slice(), conditions: REGION.conditions.slice(), log: REGION.log.slice() }); if (!v) return;
    var hud = v.hud, KIT = v.KIT, R = hud.rows;
    // the step before: still in the previous region, 6 XP short
    R.H4.textContent = '';
    var a = h('span.bc-x.BodyLabel', { text: REGION.prev }), b = h('span.bc-x.BodyLabel', { text: REGION.name, style: { opacity: 0 } });
    R.H4.appendChild(a); R.H4.appendChild(b);
    KIT.bar(R.H10, { v: (REGION.after - REGION.xp) / SA.xpNext, text: 'XP ' + (REGION.after - REGION.xp) + '/' + SA.xpNext });
    ctx.parts = { hud: hud, KIT: KIT, a: a, b: b };
  }
  function enterRegion(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT, R = hud.rows;
    ctx.after(0, function () {
      // DD floor banner: in 0.20 s, letters over 0.3 s, held 1.20 s, out 0.40 s; `region_discovered`
      KIT.banner(hud, [{ text: 'Discovered: ' + REGION.name, cls: 'TitleLabel lu-title' }, { text: REGION.line, cls: 'BodyLabel' }], 1.2);
      // H4 cross-fades (0.12 s)
      BE.tween({ dur: 0.12, update: function (k) { p.a.style.opacity = 1 - k; p.b.style.opacity = k; } });
      KIT.newRound(hud);
      KIT.log(hud, 'You discover ' + REGION.name + '. (+' + REGION.xp + ' XP)');
    });
    // the XP counts up (DD counter: QUAD out)
    ctx.after(0.05, function () {
      var from = REGION.after - REGION.xp;
      BE.tween({ dur: 0.5, ease: BE.ease.outQuad, update: function (v) { var x = from + REGION.xp * v; KIT.bar(R.H10, { v: x / SA.xpNext, text: 'XP ' + Math.round(x) + '/' + SA.xpNext }); } });
    });
  }

  /* ================================================================ Lair Intel gain (§12.4, §14.4-14.5) */
  var NEW_CIRCLE = [7, -8];   // the second unseen obelisk's "?" circle (illustrative; A's other circle is at [15, -12])
  // A's gain came with the first obelisk, shattered on turn 298 in Harrowgate Heights (the Messages log, screen 26; the
  // World Map's rubble, screen 8): stage 2, the Warden still level 6 (§6.8 L6: STR 11, VIT 12 -> Max HP 101.5 shown 102,
  // Energy 17.5 shown 18; XP 70 to level 7, the current values illustrative)
  var INTEL = { turn: 298, gold: 108 /* illustrative */, level: 6, maxHp: 102, xp: 52, xpNext: D.xpToNext[6], region: { name: 'Harrowgate Heights', exclusive: false, ring: 'R3' },
    tracker: [{ kind: 'hunt', text: '◆ Shatter the Frost Obelisks 1/3' }, { kind: 'quest', text: 'Rime Shards 0/3' }, { kind: 'quest', text: 'Owlbears slain 2/3' }],
    conditions: [{ id: 'chilled', chip: 'CHILLED 3' }],
    log: [{ t: 'You slay the Frost Owlbear. (+9 XP)', tone: 'xp', old: true }, { t: 'You strike the Frost Obelisk for 23.', tone: 'hunt', old: true },
      { t: 'Frost Obelisk shattered (1/3)! (+19 XP)', tone: 'hunt' }] };
  function buildIntel(root, ctx) {
    var v = runView(root, ctx, { turn: INTEL.turn, gold: INTEL.gold, level: INTEL.level, maxHp: INTEL.maxHp, xp: INTEL.xp, xpNext: INTEL.xpNext, region: INTEL.region,
      tracker: INTEL.tracker.slice(), conditions: INTEL.conditions.slice(), log: INTEL.log.slice() }); if (!v) return;
    var hud = v.hud, KIT = v.KIT, bt = hud.bossTracker;
    // Intel 1 before the gain
    var pips = U.intelPips(1, 3, GL.color);
    bt.pips.parentNode.replaceChild(pips, bt.pips); bt.pips = pips;
    // the minimap overlay: the new circle and the pings
    var mm = hud.minimap, c = document.createElement('canvas'); c.width = 84; c.height = 84; c.className = 'hud-mm-cv bc-mm'; BE.at(c, 1, 1, 84, 84);
    mm.appendChild(c);
    // the pip ping overlay (a ring 3 -> 9 px around the second diamond)
    var pc = document.createElement('canvas'); pc.width = 24; pc.height = 24; pc.className = 'bc-ping';
    bt.el.appendChild(pc);
    ctx.parts = { hud: hud, KIT: KIT, mm: c, pc: pc };
  }
  // DD's minimap ping: a 1-px ring growing 3 -> 9 px over 0.6 s, twice, fading
  function ring(g, cx, cy, r, col, a) {
    g.globalAlpha = a; g.fillStyle = col;
    for (var an = 0; an < 360; an += 4) { var x = Math.round(cx + Math.cos(an * Math.PI / 180) * r), y = Math.round(cy + Math.sin(an * Math.PI / 180) * r); g.fillRect(x, y, 1, 1); }
    g.globalAlpha = 1;
  }
  function pingAt(t) { if (t < 0 || t >= 1.2) return null; var k = (t % 0.6) / 0.6; return { r: 3 + 6 * BE.ease.outQuad(k), a: 1 - k * k }; }
  function enterIntel(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT, bt = hud.bossTracker, col = GL.color;
    var mg = p.mm.getContext('2d'), pg = p.pc.getContext('2d');
    var cP = KIT.mmP(NEW_CIRCLE[0], NEW_CIRCLE[1]), oP = KIT.mmP(15, -12), t0 = BE.clock.t;
    ctx.after(0, function () {
      KIT.toast(hud, ctx, 'Lair Intel 2/3: the Frost Obelisks are marked on your map.', 'hunt', 3.5);
      KIT.newRound(hud);
      KIT.log(hud, 'Lair Intel 2/3: the Frost Obelisks are marked on your map.', 'hunt');
      // the second diamond fills and pops
      var pips = U.intelPips(2, 3, col); bt.pips.parentNode.replaceChild(pips, bt.pips); bt.pips = pips;
      var pip = pips.children[1];
      if (pip && !BE.off()) { var s = BE.body(pip, { pivot: '50% 50%' }).spring('popS', 's', K.SLOT); s.snap(2.2); s.setTarget(1, true); }
      // place the ping canvas on that diamond
      var r = BE.rectIn(pip || pips, bt.el);
      BE.at(p.pc, Math.round(r.x + r.w / 2 - 12), Math.round(r.y + r.h / 2 - 12), 24, 24);
    });
    // draw: the circle unrolls (0.25 s), then pulses; pings on the new markers and the diamond (2 × 0.6 s)
    ctx.tween({ dur: 1.25, update: function () {
      var t = BE.clock.t - t0;
      mg.clearRect(0, 0, 84, 84);
      var k = Math.min(1, t / 0.25), R = 12, cx = cP[0] + 1.5, cy = cP[1] + 1.5;
      mg.fillStyle = col;
      for (var an = 0; an < 360 * k; an += 2) { var x = Math.round(cx + Math.cos((an - 90) * Math.PI / 180) * R - 0.5), y = Math.round(cy + Math.sin((an - 90) * Math.PI / 180) * R - 0.5); if (x >= 0 && x < 84 && y >= 0 && y < 84) mg.fillRect(x, y, 1, 1); }
      var pg1 = pingAt(t);
      if (pg1) { ring(mg, cx, cy, pg1.r, '#FFFFFF', pg1.a); ring(mg, oP[0] + 1.5, oP[1] + 1.5, pg1.r, '#FFFFFF', pg1.a); }
      pg.clearRect(0, 0, 24, 24);
      if (pg1) ring(pg, 12, 12, pg1.r, col, pg1.a);
    } });
  }

  /* ================================================================ "Quit Boss Extermination?" (§2 S7) */
  function buildQuit(variant) {
    return function (root, ctx) {
      root.classList.add('bc-screen');
      var popup = !!(root.parentNode && root.parentNode.id === 'be-overlay');
      if (!popup) ctx.underlay('in_run_hud', 'a_idle');
      var cancel = U.button('Cancel', { kind: 'action' }), quit = U.button('Quit', { kind: 'danger', state: variant.hover ? 'hover' : null, side: 1 });
      cancel.appendChild(h('span.KeyCapDim.bc-key', { text: 'ESC' }));
      var grp = U.modal({ title: 'Quit Boss Extermination?', body: 'The hunt in progress will be lost.', danger: true, w: 300, buttons: [cancel, quit] });
      grp.classList.add('bc-quit');
      root.appendChild(grp);
      var dlg = grp.dialog;
      dlg.classList.add('bc-dialog');
      var title = dlg.querySelector('.modal-title'), body = dlg.querySelector('.modal-body');
      if (title) title.setAttribute('data-stage', 'header');
      if (body) body.setAttribute('data-stage', 'fade');
      [cancel, quit].forEach(function (b) { b.setAttribute('data-stage', 'row'); });
      var closing = false;
      function sink(done) {
        if (closing) return; closing = true;
        if (popup) { ctx.back(); if (done) done(); return; }
        M.popupClose(dlg, grp.scrim, done);
      }
      cancel.addEventListener('click', function () { sink(); });
      quit.addEventListener('click', function () {
        sink(function () {
          // the game closes (mockup: a 0.4-s fade to void)
          var v = h('div.bc-closed', h('div.MicroDimLabel', { text: 'THE GAME CLOSES · R REPLAYS' }));
          root.appendChild(v);
          BE.tween({ dur: 0.4, update: function (k) { v.style.opacity = k; } });
        });
      });
      ctx.onKey(function (e) { if (e.key === 'Escape') { sink(); return true; } return false; });
      ctx.parts = { dlg: dlg, scrim: grp.scrim, cancel: cancel, quit: quit, variant: variant, popup: popup };
    };
  }
  function enterQuit(ctx) {
    var p = ctx.parts; if (!p) return;
    // the title, the line and the buttons land one after another while the panel rises (S17 inside S19)
    M.stageChildren(p.dlg, { start: 0.12, gap: 0.05 });
    // DD's 0.25-s misinput guard; then the keyboard rests on Cancel (Enter cancels, Esc cancels: quitting takes a click)
    p.dlg.style.pointerEvents = 'none';
    ctx.after(0.25, function () {
      p.dlg.style.pointerEvents = '';
      if (p.variant.hover) return;
      p.cancel.classList.add('focus');
      if (p.cancel.rig) p.cancel.rig.enter(1);
      try { p.cancel.focus({ preventScroll: true }); } catch (e) { /* headless */ }
      p.cancel.addEventListener('blur', function () { p.cancel.classList.remove('focus'); }, { once: true });
    });
    if (p.variant.hover) {
      ctx.after(0.5, function () {
        var r = BE.rectIn(p.quit, ctx.root);
        ctx.root.appendChild(U.cursor('hand', Math.round(r.x + r.w * 0.62), Math.round(r.y + r.h * 0.55)));
      });
    }
  }

  BE.screen({
    num: 27, slug: 'banners_confirmations', title: 'Banners and confirmations', arrive: 'none', live: 'stage_banner',
    states: [
      { id: 'stage_banner', label: 'Stage banner: STAGE 3 OF 6', at: 0.42, build: buildStage, enter: enterStage,
        caption: 'Scenario A at turn 400 (§3: stage 3 starts at turn 400): the priority-3 banner "STAGE 3 OF 6" (hunt) / "Rivers freeze in their beds." / "800 turns left" (held 1.6 s, letters over 0.3 s); H1 reads 400/1200 and hops "STAGE 2/6" → "STAGE 3/6", its fill flashes white twice (2 × 0.10 s) and the passed 400 tick pulses 3 times; a dark ripple rolls in from the map area\'s edges (dithered, depth 0 → 48 → 0 px over 0.8 s), the world tint moves +5 % toward Glacius\'s colour over 1.5 s, trauma 0.30; the warning toast "Stage 3/6: the corruption spreads. Traders restocked." and the log line "Rivers freeze in their beds (stage 3/6): 800 turns left.". Frozen at 0.42 s (ripple at its deepest); R replays.' },
      { id: 'region_banner', label: 'Region discovered', at: 0.60, build: buildRegion, enter: enterRegion,
        caption: 'The first step into Stonewatch Fells (§14.2), on turn 352 of A\'s run (stage 2; the Messages log\'s timeline): DD\'s floor banner "Discovered: Stonewatch Fells" / "Stonebarrow Highlands · Ring 2 · Levels 5-9 · +6 XP" (priority 5; in 0.20 s, letters over 0.3 s, held 1.2 s, out 0.40 s; 6 XP = an R2 region\'s 8 × 0.8), the region row H4 cross-fading from Harrowgate Heights (0.12 s), the XP bar counting up 26 → 32 (illustrative), the log "You discover Stonewatch Fells. (+6 XP)". Frozen at 0.60 s; R replays.' },
      { id: 'intel_toast', label: 'Lair Intel toast + map ping', at: 0.35, build: buildIntel, enter: enterIntel,
        caption: 'A Lair Intel gain, 1 → 2 (§12.4, §14.5), when the first Frost Obelisk shatters on turn 298 in Harrowgate Heights (stage 2, the Warden level 6; the Messages log\'s timeline): the hunt toast "Lair Intel 2/3: the Frost Obelisks are marked on your map." (3.5 s), the boss tracker\'s second diamond filling with a pop and a ping, the new "?" circle unrolling on the minimap (radius 4 cells) and the new Hunt markers pinging twice (DD\'s ring 3 → 9 px over 0.6 s; the other circle is just off the minimap\'s north-east edge), the hunt-tone log line. Frozen at 0.35 s; R replays.' },
      { id: 'quit_dialog', label: '"Quit Boss Extermination?"', arrive: 'popup', build: buildQuit({}), enter: enterQuit,
        caption: 'Closing the window during a hunt (§2 S7: the window X or Alt+F4): "Quit Boss Extermination?" / "The hunt in progress will be lost." [Cancel] [Quit] in DD\'s danger dialog over the dimmed run (the map-area HUD hides under modals). DH\'s popup (S19): it rises 159 px in 0.45 s (OUT overhead) and pops +3 /s, the scrim fades to 60 % in 0.35 s; the title, line and buttons land one after another (S17); after DD\'s 0.25-s guard the keyboard rests on Cancel (springing to 1.1, S9). Esc or Cancel sinks it 193 px; Quit closes the game. R replays.' },
      { id: 'quit_hover', label: 'Quit dialog: Quit hovered', arrive: 'popup', build: buildQuit({ hover: true }), enter: enterQuit,
        caption: 'The same dialog with the pointer on Quit: the danger button at 1.1 after its tilt kick toward the pointer\'s side (S9: 150/10, ±75 °/s), the hand cursor. A press dips it to 0.78 and back (−10 /s). R replays the popup.' }
    ]
  });
})();
