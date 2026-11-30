/* =====================================================================================================================
   Screen 19 · Victory (S10) — GDD §2 S10, §3 End sequences, §12.2 Death, §12.8 (Glacius's victory_banner),
   §15.3 (banners: endings first), §15.9 row 19, §16.4 (hit-stop, trauma, kill flash, dissolve), §16.10 (the victory
   timeline, DD's bout fanfare), §16.11, §16.12 (then the Hunter's Curtain to the Run Summary).
   Scenario A won: turn 963 of 1,200 (stage 5), the Warden (L13) lands the killing blow on Glacius in the Frozen Wastes.
     0.00  finale hit-stop 0.30 s (the frame holds: the hero's lunge, the shards), kill flash, trauma 0.90 (world only),
           a double burst of Cold; the crit "70!" rises (texts are never held); the boss bar drops to 0
     0.30  Glacius dissolves (0.30-s Bayer), its family burst; the corruption tint washes away to 0 over 1.2 s (QUAD
           out); 3 waves of 30 motes, 0.4 s apart, the boss colour turning gold; the boss bar leaves
     0.35  the hero hops 12 world px (6 canvas px) twice, 0.45 s apart
     0.45  the banner drops 6 px (BOUNCE) as it fades in, its letters revealing: "GLACIUS FALLS" · "The thaw begins."
     0.50  "VICTORY" stamps in (2-px drop, 3 dust puffs); the shine crosses it from 0.60 s over 0.6 s
     0.80  the corruption bar drains to 0 over 0.5 s while "237 turns to spare" counts up
     3.00  (live flow) the Hunter's Curtain with the result word to the Run Summary; any key skips from 0.6 s
   The world stays visible behind (§2 S10). Uses BE.hud (js/hud.js, screen 5) for the run view; the sidebar rows are
   brought to the moment of the win (turn 963, L13, Max HP 211 per §12.11, Energy 21, obelisks 3/3).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  if (!BE.hud && !document.querySelector('script[src="js/hud.js"]')) {   // same guard as screen 5 (index.html lacks it)
    var s = document.createElement('script'); s.src = 'js/hud.js'; s.async = false; document.head.appendChild(s);
  }
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;

  // the moment of the win (scenario A continued; illustrative values marked in data.js's spirit)
  var V = {
    turn: 963, max: 1200, stage: 5, spare: 237,
    level: 13, xp: 37, xpNext: 113, hp: 74, maxHp: 211, pool: 6, maxPool: 21, gold: 153,
    bossHp: 38, bossMax: 484, guard: 7, crit: 70, at: [1, -1]
  };
  var T_SKIP = 0.6, T_CURTAIN = 3.0;
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

  /* ================================================================== small helpers */
  function rgbOf(hex) { hex = String(hex).replace('#', ''); return [parseInt(hex.substr(0, 2), 16) / 255, parseInt(hex.substr(2, 2), 16) / 255, parseInt(hex.substr(4, 2), 16) / 255]; }
  function cssRgb(c) { return 'rgb(' + Math.round(c[0] * 255) + ',' + Math.round(c[1] * 255) + ',' + Math.round(c[2] * 255) + ')'; }
  function mix(a, b, k) { return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k]; }
  // §16.8: tint = biome tint x (1 + (boss - 1) x k); hud.js gives the tint at the model's stage, so recover the biome's
  function biomeTint(hud) {
    var m = hud.model, bc = rgbOf(m.boss.color), k = 0.05 * (m.stage - 1);
    return [0, 1, 2].map(function (c) { return m.tint[c] / (1 + (bc[c] - 1) * k); });
  }
  function corruptTint(bt, bossHex, k) { var bc = rgbOf(bossHex); return [0, 1, 2].map(function (c) { return bt[c] * (1 + (bc[c] - 1) * k); }); }
  // scheduling bound to the screen's scope (nested timers and M.* calls stay disposable with the screen)
  function sched(scope) {
    function wrap(fn) { return function () { var a = arguments; return BE.withScope(scope, function () { return fn.apply(null, a); }); }; }
    return {
      at: function (t, fn) { return BE.after(t, wrap(fn), { scope: scope }); },
      tween: function (o) { o.scope = scope; if (o.update) o.update = wrap(o.update); if (o.done) o.done = wrap(o.done); return BE.tween(o); },
      loop: function (fn) { return BE.loop(fn, { scope: scope }); }
    };
  }

  // DD trauma shake (§16.4): trauma² × 8 canvas px (Full), decay 1.8 /s, resampled every 1/30 s, within 90° of the
  // blow; it moves the world-anchored layers only, never the HUD. Interface motion Off: none.
  function trauma(S, els, amount, angle) {
    if (BE.off()) return;
    var bodies = els.filter(Boolean).map(function (el) { return BE.body(el); }), tr = amount, acc = 1;
    S.loop(function (dt) {
      tr = Math.max(0, tr - 1.8 * dt); acc += dt;
      if (acc >= 1 / 30) {
        acc = 0;
        var mag = tr * tr * 8 * BE.rand(), th = angle + (BE.rand() - 0.5) * Math.PI / 2;
        var x = Math.round(Math.cos(th) * mag), y = Math.round(Math.sin(th) * mag);
        bodies.forEach(function (b) { b.set('x', x); b.set('y', y); });
      }
      if (tr <= 0) { bodies.forEach(function (b) { b.set('x', 0); b.set('y', 0); }); return false; }
    });
  }

  // a pixel particle layer (canvas px): bursts, motes. Particles born during a hold are drawn where they spawned
  // (the hit-stop holds particles, §16.4).
  function particles(S, layer, W, H) {
    var c = BE.at(h('canvas.vi-fx', { width: W, height: H }), 0, 0, W, H);
    layer.appendChild(c);
    var g = c.getContext('2d'), list = [], running = false, holdUntil = -1;
    function draw() {
      g.clearRect(0, 0, W, H);
      var now = BE.clock.t;
      list.forEach(function (p) {
        if (p.dead || now < p.born) return;
        var k = Math.min(1, p.age / p.life), col = p.c1 ? mix(p.c0, p.c1, Math.min(1, k * 1.3)) : p.c0;
        var a = k > p.fade ? 1 - (k - p.fade) / (1 - p.fade) : 1;
        g.globalAlpha = Math.max(0, Math.min(1, a));
        var sz = p.size, px = Math.round(p.x - sz / 2), py = Math.round(p.y - sz / 2);
        if (p.shadow) { g.fillStyle = 'rgba(7,6,10,0.45)'; g.fillRect(px, py + 1, sz, sz); }
        g.fillStyle = cssRgb(col);
        g.fillRect(px, py, sz, sz);
      });
      g.globalAlpha = 1;
    }
    function run() {
      if (running) return;
      running = true;
      S.loop(function (dt) {
        var now = BE.clock.t, alive = 0;
        list.forEach(function (p) {
          if (p.dead) return;
          alive++;
          if (now < p.born || now < holdUntil) return;
          p.age += dt;
          if (p.age >= p.life) { p.dead = true; return; }
          p.vy += p.g * dt;
          var d = Math.pow(p.drag, dt); p.vx *= d; p.vy *= d;
          p.x += (p.vx + (p.sway ? p.sway * Math.cos(p.age * 5 + p.ph) : 0)) * dt; p.y += p.vy * dt;
        });
        draw();
        if (!alive) { running = false; list = []; g.clearRect(0, 0, W, H); return false; }
      });
    }
    return {
      canvas: c,
      hold: function (t) { holdUntil = t; },
      add: function (p) {
        p.age = 0; p.drag = p.drag != null ? p.drag : 1; p.g = p.g || 0; p.fade = p.fade != null ? p.fade : 0.6; p.size = p.size || 2;
        list.push(p); run();
      },
      clear: function () { list.forEach(function (p) { p.dead = true; }); g.clearRect(0, 0, W, H); }
    };
  }
  // a burst: n particles from (x, y), speed range, up-biased angles, in a palette (canvas px, §16.4 scaled ×2 → ×0.5)
  function burst(P, x, y, n, o) {
    for (var i = 0; i < n; i++) {
      var th = -Math.PI / 2 + (BE.rand() - 0.5) * (o.spread || Math.PI * 2), sp = BE.randRange(o.v0, o.v1), r0 = BE.randRange(o.r0 || 0, o.r1 || 4);
      var c = o.colors[i % o.colors.length];
      P.add({ x: x + Math.cos(th) * r0, y: y + Math.sin(th) * r0 * 0.7, vx: Math.cos(th) * sp, vy: Math.sin(th) * sp, g: o.g || 0,
        life: BE.randRange(o.l0, o.l1), size: BE.pick(o.sizes || [2]), c0: rgbOf(c), c1: o.to ? rgbOf(o.to) : null, born: o.born || BE.clock.t,
        drag: o.drag, fade: o.fade, shadow: true });
    }
  }

  // DD's 0.30-s Bayer dissolve: a 4 × 4 ordered-dither mask (one canvas px per cell, drawn 2× for crisp edges at ×2)
  var maskCache = {};
  function bayerMask(n) {
    if (maskCache[n]) return maskCache[n];
    var c = document.createElement('canvas'); c.width = 8; c.height = 8;
    var g = c.getContext('2d'); g.fillStyle = '#000';
    for (var y = 0; y < 4; y++) for (var x = 0; x < 4; x++) if (BAYER[y * 4 + x] >= n) g.fillRect(x * 2, y * 2, 2, 2);
    maskCache[n] = 'url(' + c.toDataURL() + ')';
    return maskCache[n];
  }
  function setMask(el, n) {
    if (n <= 0) { el.style.webkitMaskImage = el.style.maskImage = ''; el.style.visibility = ''; return; }
    if (n >= 16) { el.style.visibility = 'hidden'; return; }
    var m = bayerMask(n);
    el.style.webkitMaskImage = m; el.style.maskImage = m;
    el.style.webkitMaskSize = el.style.maskSize = '4px 4px';
    el.style.visibility = '';
  }
  function dissolve(S, el, delay, dur) {
    S.tween({ from: 0, to: 16, delay: delay, dur: dur, update: function (v) { setMask(el, Math.floor(v)); }, done: function () { setMask(el, 16); } });
  }


  /* ================================================================== the sidebar at the moment of the win */
  function patchSidebar(hud) {
    var R = hud.rows, sb = hud.layers.sidebar, m = hud.model;
    // H1 corruption 963/1200, stage 5 (from 75 %: warning text and the 1.6-s pulse)
    var cb = BE.at(U.corruptionBar({ turn: V.turn, maxTurns: V.max, stage: V.stage }), 8, 8);
    var pulse = h('div.hud-corr-pulse.warning'); cb.appendChild(pulse);
    BE.idle(function (t) { pulse.style.opacity = BE.off() ? 0.6 : (0.5 + 0.5 * Math.cos(2 * Math.PI * t / 1.6)).toFixed(3); }, pulse);
    sb.replaceChild(cb, R.H1); R.H1 = cb;
    // H2 tracker: obelisks 3/3, the gate open
    var cnt = hud.bossTracker.el.querySelector('.hud-bt-l2 .BodyLabel'); if (cnt) cnt.textContent = '3/3';
    // H3 level, H5 gold and turn
    R.H3.lastChild.textContent = 'Level ' + V.level;
    var g5 = R.H5.querySelector('.GoldLabel'), t5 = R.H5.querySelector('.MutedLabel');
    if (g5) g5.textContent = BE.fmt(V.gold); if (t5) t5.textContent = ' · Turn ' + BE.fmt(V.turn);
    // H7 HP, H8 Energy, H10 XP (rebuilt as hud.js builds them)
    var hp = U.bar({ kind: 'hp', value: V.hp, max: V.maxHp, text: 'HP', align: 'left' });
    hp.appendChild(h('div.text.right', h('span', { text: V.hp + '/' + V.maxHp })));
    BE.at(hp, 8, 120); sb.replaceChild(hp, R.H7); R.H7 = hp;
    var pool = U.bar({ kind: 'energy', value: V.pool, max: V.maxPool, text: 'ENERGY', align: 'left', right: V.pool + '/' + V.maxPool });
    BE.at(pool, 8, 138); sb.replaceChild(pool, R.H8); R.H8 = pool;
    var xp = U.bar({ kind: 'xp', value: V.xp, max: V.xpNext, text: 'XP ' + V.xp + '/' + V.xpNext });
    BE.at(xp, 8, 159); sb.replaceChild(xp, R.H10); R.H10 = xp;
    // H12: at L13 the Warden's hotbar holds Cleave in 3 (§8.8: later actives from slot 2)
    var s3 = BE.at(U.slot({ kind: 'hotbar', ability: 'cleave', key: 3, cost: 3, costKind: 'energy' }), 8 + 46 * 2, 196);
    sb.replaceChild(s3, hud.slots[3]); hud.slots[3] = s3;
    // H15 In view: Glacius now beside the hero (Rimefang 22)
    if (R.H15) {
      var dist = R.H15.querySelector('.hud-iv-dist'); if (dist) dist.textContent = '1';
      var chip = R.H15.querySelector('.hud-iv-chip'); if (chip) chip.textContent = 'ATK 22';
      var mini = R.H15.querySelector('.bar.mini .fill'); if (mini) mini.style.setProperty('--v', V.bossHp / V.bossMax);
    }
  }
  // the corruption bar at n turns (the drain): fill, text, passed stage ticks, 75 % warning, pulse (max: the hunt's
  // length, A's 1,200 by default)
  function setCorruption(bar, n, max) {
    max = max || V.max;
    var fill = bar.querySelector('.fill'), k = n / max;
    if (fill) { fill.style.setProperty('--v', k); fill.style.display = n > 0 ? '' : 'none'; }
    var left = bar.querySelector('.text.left'); if (left) left.textContent = 'CORRUPTION ' + Math.round(n) + '/' + max;
    var warn = n >= 0.75 * max;
    Array.prototype.forEach.call(bar.querySelectorAll('.corr-text'), function (t) { t.classList.toggle('warning', warn); });
    Array.prototype.forEach.call(bar.querySelectorAll('.stage-tick'), function (t, i) { t.classList.toggle('passed', n >= max * (i + 1) / 6); });
    var p = bar.querySelector('.hud-corr-pulse'); if (p) p.style.display = warn ? '' : 'none';
  }
  // the boss bar while Glacius is in view (§15.3): name, GUARD 7 (stage 5, the gate open), HP with the phase tick
  function bossBar(hud, hp) {
    var F = hud.layout.free, bw = Math.min(320, F.w - 16), bx = Math.round(F.x + (F.w - bw) / 2);
    var el = BE.at(h('div.hud-bossbar.vi-bossbar'), bx, 8, bw, 26);
    el.appendChild(h('div.hud-bb-top', h('span.MicroBoldLabel.hud-bb-name', { text: hud.model.boss.name }), h('span.hud-bb-chips', U.chip('GUARD ' + V.guard, { kind: 'keycap' }))));
    var bar = U.bar({ kind: 'hunt', value: hp, max: V.bossMax, text: hp + '/' + V.bossMax, h13: true, w: bw });
    bar.classList.add('hud-bb-bar');
    bar.appendChild(h('div.hud-bb-tick', { style: { left: Math.round(1 + (bw - 2) * 0.5) + 'px' } }));
    el.appendChild(bar);
    el.bar = bar;
    hud.layers.maphud.appendChild(el);
    return el;
  }

  /* ================================================================== the live flow: the player's own hunt */
  // F7 (the live flow's debug key) ends the hunt the player picked (BE.liveRun, as screen 5 draws it): A's run gets the
  // Glacius win below; any other run (scenario B or C, or another boss and hero at their turn-0 camp) gets this ending
  // over its own run view: the boss's victory_banner, the VICTORY stamp and the turns to spare (the hunt's length minus
  // the run's turn), the tint washing away and the bar draining; then the curtain to that hunt's Run Summary.
  function liveRunOf(ctx) { return ctx.live && !ctx.underlaid && BE.liveRun ? BE.liveRun() : null; }
  function runView(run, ctx) {
    var o = run.scenario ? { scenario: run.scenario } : { scenario: 'A', variant: 'start', boss: run.boss, character: run.character, expert: run.expert };
    o.size = ctx.W + 'x' + ctx.H;
    return o;
  }
  function buildLive(root, ctx, run) {
    var b = D.bosses[run.boss], sc = run.scenario ? D.scenarios[run.scenario] : null;
    var turn = sc ? sc.turn : 0, max = sc ? sc.maxTurns : (run.expert ? 2400 : 1200), spare = max - turn;
    root.classList.add('vi-screen', b.hunt);
    var o = runView(run, ctx);
    o.quiet = true; o.toasts = []; o.feature = null; o.bossBar = false;
    o.tracker = [{ kind: 'hunt', text: '◆ ' + b.objectiveLines[1] }];
    o.log = [{ t: b.shortName + ' falls.', tone: 'gain' }, { t: b.victoryBanner[1] + ' ' + BE.fmt(spare) + ' turns to spare.', tone: 'hunt' }];
    var hud = BE.hud.render(root, o), m = hud.model;
    if (BE.session) BE.session.ending = { result: 'victory', turn: m.turn, level: m.level, stage: m.stage, maxTurns: m.maxTurns };
    var F = hud.layout.free, bw = Math.min(480, F.w - 16);
    var banner = BE.at(h('div.FloorBannerPanel.be-banner.vi-banner'), Math.round(F.x + (F.w - bw) / 2), 72, bw, 112);
    var title = h('div.TitleLabel.vi-title', { text: b.victoryBanner[0] }), sub = h('div.MutedLabel.vi-sub', { text: b.victoryBanner[1] });
    var stampWord = h('span.vi-stamp-word', { text: 'VICTORY' }), stamp = h('div.vi-stamp', stampWord);
    var spareN = h('span.vi-spare-n', { text: BE.fmt(spare) });
    var spareEl = h('div.vi-spare', spareN, h('span.vi-spare-l', h('span.MicroBoldLabel', { text: 'TURNS' }), h('span.MicroBoldLabel', { text: 'TO SPARE' })));
    var row = h('div.vi-row', stamp, spareEl);
    banner.appendChild(title); banner.appendChild(sub); banner.appendChild(row);
    hud.layers.maphud.appendChild(banner);
    M.paintFill(stampWord);
    var fx = particles(sched(BE.scope), hud.layers.overlays, hud.layout.mapW, hud.layout.H);
    // the settled end: the tint washed away, the bar drained, the objective done
    var bt = biomeTint(hud);
    hud.tintEl.style.background = cssRgb(bt);
    setCorruption(hud.rows.H1, 0, max);
    var tr = hud.maphud.tracker; if (tr) tr.style.visibility = 'hidden';
    ctx.v = { generic: true, hud: hud, banner: banner, title: title, sub: sub, stamp: stamp, stampWord: stampWord, spare: spareEl, spareN: spareN, row: row,
      fx: fx, bt: bt, boss: b, turn: m.turn, max: max, spareTurns: spare, stage: m.stage };
    wireLive(ctx);
  }
  // §16.10's timeline without the boss on screen: 0.00 the tint washes away (1.2 s, QUAD out) as 3 waves of motes in
  // the boss colour turn gold around the hero, who hops twice; 0.45 the banner; 0.50 VICTORY; 0.80 the bar drains while
  // the turns to spare count up; 3.00 the curtain
  function enterLive(ctx) {
    var v = ctx.v, hud = v.hud, hero = hud.entities.hero, S = sched(BE.scope), full = BE.motionMode === 'full';
    v.t0 = BE.clock.t;
    var start = corruptTint(v.bt, v.boss.color, 0.05 * (v.stage - 1));
    hud.tintEl.style.background = cssRgb(start);
    setCorruption(hud.rows.H1, v.turn, v.max);
    var tr = hud.maphud.tracker; if (tr) tr.style.visibility = '';
    [v.banner, v.stamp, v.spare].forEach(function (el) { el.style.visibility = 'hidden'; });
    v.spareN.textContent = '0';
    var hc = hud.cell(0, 0), cx = hc.x + 32, cy = hc.y + 34;
    S.tween({ from: 0, to: 1, dur: 1.2, ease: BE.ease.outQuad, update: function (k) { hud.tintEl.style.background = cssRgb(mix(start, v.bt, k)); } });
    [0.0, 0.4, 0.8].forEach(function (t, w) {
      S.at(t, function () {
        for (var i = 0; i < 30; i++) {
          var a = BE.rand() * Math.PI * 2, rr = Math.sqrt(BE.rand()) * (90 + 50 * w);
          v.fx.add({ x: cx + Math.cos(a) * rr, y: cy + 10 + Math.sin(a) * rr * 0.6, vx: Math.cos(a) * BE.randRange(10, 40), vy: -BE.randRange(30, 80),
            g: -12, drag: 0.6, life: BE.randRange(1.3, 2.1), size: BE.pick([2, 2, 2, 3]), sway: BE.randRange(6, 14), ph: BE.rand() * 6.28,
            c0: rgbOf(v.boss.color), c1: rgbOf('#FFE27A'), born: BE.clock.t, fade: 0.55, shadow: true });
        }
      });
    });
    if (full && hero) [0.35, 0.80].forEach(function (t) { S.at(t, function () { BE.body(hero.sprite).spring('hopY', 'y', BE.DD.HOP).kick(-440); }); });
    S.at(0.45, function () {
      v.banner.style.visibility = '';
      M.bannerIn(v.banner, [v.title, v.sub]);
      if (full) BE.body(v.banner).spring('drop', 'y', BE.DD.BOUNCE).snap(-6).setTarget(0, true);
      var row = tr && tr.firstChild;
      if (row) { var rb = BE.body(row); S.tween({ from: 1, to: 0, delay: 0.2, dur: 1.0, update: function (k) { rb.set('opacity', k); }, done: function () { tr.style.visibility = 'hidden'; rb.set('opacity', 1); } }); }
    });
    S.at(0.50, function () { v.stamp.style.visibility = ''; S.at(0.08, function () { dust(S, v.row, v.stamp); }); });
    S.at(0.60, function () { shineOnce(S, v.stampWord, 0.6); });
    S.at(0.80, function () {
      v.spare.style.visibility = '';
      M.countUp(v.spareN, 0, v.spareTurns, 0.5);
      S.tween({ from: v.turn, to: 0, dur: 0.5, ease: BE.ease.outQuad, update: function (n) { setCorruption(hud.rows.H1, n, v.max); } });
    });
    v.playing = true;
    S.at(1.9, function () { v.playing = false; });
    S.at(T_CURTAIN, function () { toSummary(ctx); });
  }

  /* ================================================================== build: the settled end of the sequence */
  function build(root, ctx) {
    if (!BE.hud) { BE.reportError('screen 19: js/hud.js is not loaded'); return; }
    var run = liveRunOf(ctx);
    if (run && run.scenario !== 'A') { buildLive(root, ctx, run); return; }
    if (run && BE.session) BE.session.ending = null;   // A's own win: the summary's win_a as drawn
    var A = ctx.scenario('A'), b = D.bosses[A.boss];
    root.classList.add('vi-screen', b.hunt);
    var log = [
      { t: 'The last Frost Obelisk shatters. Glacius is vulnerable!', tone: 'hunt', old: true },
      { t: 'Glacius\'s scales crack!', tone: 'hunt', old: true },
      { t: 'Glacius\'s Frost Breath hits you for 31.', tone: 'hurt', old: true },
      { t: 'You drink the Health Potion. (+63 HP)', old: true },
      { t: 'Your Sword Strike hits Glacius for 70! Glacius falls.', tone: 'gain' },
      { t: 'The thaw begins: ' + V.spare + ' turns to spare.', tone: 'hunt' }
    ];
    var opts = { scenario: 'A', variant: 'boss', size: ctx.W + 'x' + ctx.H, turn: V.turn, gateChip: 'OPEN', bossBar: false, toasts: [], feature: null, log: log,
      tracker: [{ kind: 'hunt', text: '◆ Slay Glacius' }] };
    if (ctx.underlaid) { opts.quiet = true; opts.passive = true; }
    var hud = BE.hud.render(root, opts);
    patchSidebar(hud);
    // the world at the kill: Glacius beside the hero (NE), its ward gone (3/3 obelisks), no telegraph
    var gl = hud.entities.glacius, r = hud.cell(V.at[0], V.at[1]);
    BE.at(gl.el, r.x, r.y); gl.rect = r;
    if (gl.hpBar) { BE.at(gl.hpBar, r.x + 2, r.y + 54); gl.hpBar.firstChild.style.width = Math.max(1, Math.round(58 * V.bossHp / V.bossMax)) + 'px'; }
    if (gl.extra.shell) gl.extra.shell.remove();
    ['telegraphEl', 'wardRing', 'wardWord'].forEach(function (k) { if (hud[k]) hud[k].remove(); });
    Array.prototype.forEach.call(hud.layers.overlays.querySelectorAll('.hud-shard'), function (el) { el.remove(); });

    // the fanfare banner (§15.3 banner rect: top-centre y 72, min(480, free - 16) wide; taller for the ending's 3 rows)
    var F = hud.layout.free, bw = Math.min(480, F.w - 16);
    var banner = BE.at(h('div.FloorBannerPanel.be-banner.vi-banner'), Math.round(F.x + (F.w - bw) / 2), 72, bw, 112);
    var title = h('div.TitleLabel.vi-title', { text: b.victoryBanner[0] });
    var sub = h('div.MutedLabel.vi-sub', { text: b.victoryBanner[1] });
    var stampWord = h('span.vi-stamp-word', { text: 'VICTORY' });
    var stamp = h('div.vi-stamp', stampWord);
    var spareN = h('span.vi-spare-n', { text: String(V.spare) });
    var spare = h('div.vi-spare', spareN, h('span.vi-spare-l', h('span.MicroBoldLabel', { text: 'TURNS' }), h('span.MicroBoldLabel', { text: 'TO SPARE' })));
    var row = h('div.vi-row', stamp, spare);
    banner.appendChild(title); banner.appendChild(sub); banner.appendChild(row);
    hud.layers.maphud.appendChild(banner);
    M.paintFill(stampWord);
    var fx = particles(sched(BE.scope), hud.layers.overlays, hud.layout.mapW, hud.layout.H);

    // the settled end: Glacius gone, the tint washed away, the bar drained, the objective done
    var bt = biomeTint(hud);
    hud.tintEl.style.background = cssRgb(bt);
    gl.el.style.visibility = 'hidden';
    if (gl.hpBar) gl.hpBar.style.visibility = 'hidden';
    setCorruption(hud.rows.H1, 0);
    var tr = hud.maphud.tracker; if (tr) tr.style.visibility = 'hidden';
    var iv = hud.rows.H15, logEl = hud.rows.H16, logTop = logEl ? logEl.offsetTop : 0, logH = logEl ? logEl.offsetHeight : 0;
    function ivGone(gone) {
      if (!iv || !logEl) return;
      iv.style.visibility = gone ? 'hidden' : '';
      var top = gone ? iv.offsetTop : logTop;
      logEl.style.top = top + 'px'; logEl.style.height = (logH + logTop - top) + 'px';
      var win = logEl.querySelector('.hud-log-win'); if (win) win.style.top = (logH + logTop - top - 3 - win.offsetHeight) + 'px';
    }
    ivGone(true);

    ctx.v = { hud: hud, gl: gl, banner: banner, title: title, sub: sub, stamp: stamp, stampWord: stampWord, spare: spare, spareN: spareN, row: row,
      fx: fx, bt: bt, ivGone: ivGone, boss: b };
    if (ctx.live && !ctx.underlaid) wireLive(ctx);
  }

  /* ================================================================== enter: the §16.10 timeline */
  function enter(ctx) {
    var v = ctx.v; if (!v) return;
    if (v.generic) { enterLive(ctx); return; }
    var hud = v.hud, gl = v.gl, hero = hud.entities.hero, S = sched(BE.scope), t0 = BE.clock.t;
    var full = BE.motionMode === 'full', off = BE.off();
    v.t0 = t0;
    // ---- the start pose: the instant of the killing blow ----
    var start = corruptTint(v.bt, v.boss.color, 0.05 * (V.stage - 1));
    hud.tintEl.style.background = cssRgb(start);
    gl.el.style.visibility = ''; setMask(gl.el, 0);
    if (gl.hpBar) gl.hpBar.style.visibility = '';
    setCorruption(hud.rows.H1, V.turn);
    v.ivGone(false);
    var tr = hud.maphud.tracker; if (tr) tr.style.visibility = '';
    var bb = bossBar(hud, V.bossHp);
    var lines = hud.logBody ? Array.prototype.slice.call(hud.logBody.children) : [];
    var kill = lines[lines.length - 2], thaw = lines[lines.length - 1];
    [kill, thaw].forEach(function (l) { if (l) l.style.visibility = 'hidden'; });
    [v.banner, v.stamp, v.spare].forEach(function (el) { el.style.visibility = 'hidden'; });
    v.spareN.textContent = '0';

    var cx = gl.rect.x + 32, cy = gl.rect.y + 34, hx = hud.cell(0, 0);
    var blowAngle = Math.atan2(gl.rect.y - hx.y, gl.rect.x - hx.x);
    // ---- 0.00 the killing blow: hit-stop 0.30 s, kill flash, trauma 0.90, a double burst of Cold ----
    var heroB = BE.body(hero.sprite), plateB = BE.body(hero.plate), lx = Math.round(Math.cos(blowAngle) * 16), ly = Math.round(Math.sin(blowAngle) * 16);
    if (!off) { heroB.set('x', lx); heroB.set('y', ly); plateB.set('x', lx); plateB.set('y', ly); }
    if (kill) kill.style.visibility = '';
    gl.sprite.classList.add('hud-flash');
    S.at(0.06, function () { gl.sprite.classList.remove('hud-flash'); });
    trauma(S, [hud.layers.world, hud.layers.overlays, hud.layers.fx], 0.90, blowAngle);
    v.fx.hold(t0 + 0.30);
    var cold = ['#FFFFFF', '#DFF7FF', '#8FD3FF', '#8FE6FF'];
    burst(v.fx, cx, cy, 22, { v0: 140, v1: 260, g: 1400, l0: 0.35, l1: 0.65, r0: 6, r1: 14, sizes: [2, 2, 3, 4], colors: cold, drag: 0.4, fade: 0.55 });
    burst(v.fx, cx, cy, 18, { v0: 100, v1: 220, g: 1400, l0: 0.35, l1: 0.6, r0: 3, r1: 10, sizes: [2, 3], colors: cold, born: t0 + 0.08, drag: 0.4, fade: 0.55 });
    // the crit number (texts are never held by the hit-stop): Jersey 37, rises 64 canvas px over 0.70 s, hop 600
    var num = h('div.hud-num.crit.outline.vi-num', { text: V.crit + '!' });
    hud.layers.overlays.appendChild(num);
    BE.at(num, Math.round(cx - (num.offsetWidth || 40) / 2), gl.rect.y - 30);
    var nb = BE.body(num);
    if (!off) nb.spring('hop', 'y', BE.DD.HOP).kick(-600);
    S.tween({ from: 0, to: 1, dur: 0.70, ease: BE.ease.outCubic, update: function (k) { nb.set('y', -64 * k); } });
    S.tween({ from: 1, to: 0, delay: 0.85, dur: 0.25, update: function (k) { nb.set('opacity', k); }, done: function () { num.remove(); } });
    // the boss bar: 38 → 0 with its loss ghost (holds 0.15 s, drains 0.30 s), then it leaves at 0.30
    var bfill = bb.bar.querySelector('.fill'), btext = bb.bar.querySelector('.text');
    var ghost = h('div.ghost', { style: { '--v': V.bossHp / V.bossMax } }); bb.bar.insertBefore(ghost, bfill);
    bfill.style.display = 'none'; if (btext) btext.textContent = '0/' + V.bossMax;
    if (gl.hpBar) gl.hpBar.firstChild.style.width = '0px';
    S.at(0.15, function () { S.tween({ from: V.bossHp / V.bossMax, to: 0, dur: 0.15, update: function (k) { ghost.style.setProperty('--v', k); } }); });
    var bbB = BE.body(bb);
    S.tween({ from: 0, to: 1, delay: 0.30, dur: 0.12, update: function (k) { bbB.set('opacity', 1 - k); bbB.set('y', -Math.round(8 * k)); }, done: function () { bb.remove(); } });

    // ---- 0.30 the hit-stop ends: the lunge returns; Glacius dissolves with its family burst; the tint washes ----
    S.at(0.30, function () {
      S.tween({ from: 1, to: 0, dur: 0.08, ease: BE.ease.inQuad, update: function (k) { [heroB, plateB].forEach(function (b) { b.set('x', Math.round(lx * k)); b.set('y', Math.round(ly * k)); }); } });
      dissolve(S, gl.el, 0, 0.30);
      if (gl.hpBar) gl.hpBar.style.visibility = 'hidden';
      burst(v.fx, cx, cy + 6, 20, { v0: 60, v1: 180, g: 1400, l0: 0.4, l1: 0.8, r0: 2, r1: 16, sizes: [2, 2, 4], colors: ['#DFF7FF', '#8FE6FF', '#4D6E73', '#9AAEBD'], spread: Math.PI * 1.4, drag: 0.5 });
      // the corruption tint washes away to 0 over 1.2 s (QUAD out)
      S.tween({ from: 0, to: 1, dur: 1.2, ease: BE.ease.outQuad, update: function (k) { hud.tintEl.style.background = cssRgb(mix(start, v.bt, k)); } });
      // In view loses its row; the log takes the room (DD re-lays the sidebar)
      if (hud.rows.H15) { var ivB = BE.body(hud.rows.H15); S.tween({ from: 1, to: 0, dur: 0.15, update: function (k) { ivB.set('opacity', k); }, done: function () { ivB.set('opacity', 1); v.ivGone(true); } }); }
    });
    // 3 waves of 30 motes, 0.4 s apart: the boss colour turning gold, rising from where it fell
    [0.30, 0.70, 1.10].forEach(function (t, w) {
      S.at(t, function () {
        for (var i = 0; i < 30; i++) {
          var a = BE.rand() * Math.PI * 2, rr = Math.sqrt(BE.rand()) * (90 + 50 * w);
          v.fx.add({ x: cx + Math.cos(a) * rr, y: cy + 10 + Math.sin(a) * rr * 0.6, vx: Math.cos(a) * BE.randRange(10, 40), vy: -BE.randRange(30, 80),
            g: -12, drag: 0.6, life: BE.randRange(1.3, 2.1), size: BE.pick([2, 2, 2, 3]), sway: BE.randRange(6, 14), ph: BE.rand() * 6.28,
            c0: rgbOf(v.boss.color), c1: rgbOf('#FFE27A'), born: BE.clock.t, fade: 0.55, shadow: true });
        }
      });
    });
    // ---- 0.35 the hero hops 12 world px (6 canvas px) twice, 0.45 s apart (DD cheer hop; Full motion only) ----
    if (full) [0.35, 0.80].forEach(function (t) { S.at(t, function () { heroB.spring('hopY', 'y', BE.DD.HOP).kick(-440); }); });

    // ---- 0.45 the banner drops 6 px (BOUNCE) as it fades in; its letters reveal over 0.3 s ----
    S.at(0.45, function () {
      v.banner.style.visibility = '';
      M.bannerIn(v.banner, [v.title, v.sub]);
      if (full) BE.body(v.banner).spring('drop', 'y', BE.DD.BOUNCE).snap(-6).setTarget(0, true);
      if (thaw) thaw.style.visibility = '';
      // the objective completes: a 0.2-s flash, then DONE fades over 1.0 s (§16.11)
      var row = tr && tr.firstChild;
      if (row) {
        row.classList.add('vi-done');
        var rb = BE.body(row);
        S.tween({ from: 1, to: 0, delay: 0.2, dur: 1.0, update: function (k) { rb.set('opacity', k); }, done: function () { tr.style.visibility = 'hidden'; rb.set('opacity', 1); row.classList.remove('vi-done'); } });
      }
    });
    // ---- 0.50 VICTORY stamps in: shown 2 px high, drops over 0.08 s (QUAD in), then 3 dust puffs at its foot ----
    S.at(0.50, function () {
      v.stamp.style.visibility = '';
      var sb = BE.body(v.stamp);
      if (!off) { sb.set('y', -2); S.tween({ from: -2, to: 0, dur: 0.08, ease: BE.ease.inQuad, update: function (y) { sb.set('y', Math.round(y)); } }); }
      S.at(0.08, function () { dust(S, v.row, v.stamp); });
    });
    // 0.60 DD's logo shine crosses VICTORY over 0.6 s (gold letters: a white edge)
    S.at(0.60, function () { shineOnce(S, v.stampWord, 0.6); });
    // ---- 0.80 the corruption bar drains to 0 over 0.5 s while "237 turns to spare" counts up ----
    S.at(0.80, function () {
      v.spare.style.visibility = '';
      M.countUp(v.spareN, 0, V.spare, 0.5);
      S.tween({ from: V.turn, to: 0, dur: 0.5, ease: BE.ease.outQuad, update: function (n) { setCorruption(hud.rows.H1, n); } });
    });
    ctx.v.playing = true;
    S.at(1.9, function () { ctx.v.playing = false; });
    // ---- 3.00 the curtain to the Run Summary (live flow only; the navigator holds the last pose) ----
    if (ctx.live && !ctx.underlaid) S.at(T_CURTAIN, function () { toSummary(ctx); });
  }

  // three dust puffs along the stamp's foot (DD: the stamp's dust)
  function dust(S, row, stamp) {
    if (BE.off()) return;
    var foot = stamp.offsetTop + stamp.offsetHeight - 2, x0 = stamp.offsetLeft;
    [0.15, 0.5, 0.85].forEach(function (k, i) {
      for (var j = 0; j < 3; j++) {
        var px = h('div.vi-dust'); BE.at(px, Math.round(x0 + stamp.offsetWidth * k + (j - 1) * 3), foot, 2, 2);
        row.appendChild(px);
        var pb = BE.body(px), dx = (j - 1) * BE.randRange(2, 5), dy = -BE.randRange(3, 7);
        S.tween({ from: 0, to: 1, dur: 0.35 + 0.05 * i, ease: BE.ease.outQuad, update: function (u) { pb.set('x', Math.round(dx * u)); pb.set('y', Math.round(dy * u)); pb.set('opacity', 1 - u); }, done: (function (el) { return function () { el.remove(); }; })(px) });
      }
    });
  }
  // one sweep of DD's logo shine over a word painted with BE.motion.paintFill (a 6-px band at 85 %)
  function shineOnce(S, el, dur) {
    if (BE.off()) return;
    var letters = el._letters || [], w = el.offsetWidth || 120, hh = el.offsetHeight || 40, width = 6, col = 'rgba(255,255,255,0.85)';
    function paint(front) {
      letters.forEach(function (sp) {
        var base = 'linear-gradient(currentColor,currentColor)', img = base;
        if (front != null) { var p = front / Math.SQRT2, a = Math.max(0, p - width / Math.SQRT2); img = 'linear-gradient(45deg, transparent ' + a.toFixed(2) + 'px, ' + col + ' ' + a.toFixed(2) + 'px, ' + col + ' ' + p.toFixed(2) + 'px, transparent ' + p.toFixed(2) + 'px), ' + base; }
        sp.style.setProperty('--fill-img', img);
      });
    }
    S.tween({ from: -width, to: w + hh + width, dur: dur, update: function (f) { paint(f); }, done: function () { paint(null); } });
  }

  /* ================================================================== the live flow: skip and curtain */
  function toSummary(ctx) {
    if (ctx.v.left) return;
    ctx.v.left = true;
    // the held curtain shows the result word (§16.12); screen 21 owns that emblem (BE.screens[21].emblem)
    var sum = BE.screenBySlug('run_summary');
    ctx.go('run_summary', { via: 'curtain', state: 'win_a', emblem: sum && sum.emblem ? sum.emblem('win_a', ctx.live) : 'VICTORY' });
  }
  function wireLive(ctx) {
    function skip() { if (ctx.v.t0 != null && BE.clock.t - ctx.v.t0 >= T_SKIP) toSummary(ctx); }
    ctx.onKey(function (e) { if (/^(Shift|Control|Alt|Meta)$/.test(e.key)) return false; skip(); return true; });
    ctx.root.addEventListener('pointerdown', skip);
  }
  // the navigator: any key from 0.6 s finishes the sequence at once (the curtain only plays in the live flow)
  function navKeys(ctx) {
    ctx.onKey(function (e) {
      if (ctx.live || !ctx.v || !ctx.v.playing || /^(Shift|Control|Alt|Meta|Escape)$/.test(e.key)) return false;
      if (BE.clock.t - ctx.v.t0 < T_SKIP) return true;
      BE.settle(2.5); ctx.v.playing = false; return true;
    });
  }

  var CAP = 'Scenario A won at turn 963/1,200 (stage 5): the Warden (L13) kills Glacius beside her in the Frozen Wastes. ' +
    'The banner (§15.3 rect, top-centre y 72, 480 wide) shows the BossDef victory_banner "GLACIUS FALLS" · "The thaw begins." (§3, §12.8), the VICTORY stamp and "237 turns to spare" (the big number). ' +
    'Timeline (§16.10): 0.00 finale hit-stop 0.30 s, kill flash, trauma 0.90, a double burst of Cold, the crit number, the boss bar to 0 · 0.30 Glacius dissolves, the corruption tint washes away over 1.2 s (QUAD out), 3 waves of 30 motes turning gold · 0.35 the hero hops twice · 0.45 the banner drops 6 px (BOUNCE) with its letters revealing · 0.50 VICTORY stamps in (2-px drop, dust) and the shine crosses it from 0.60 · 0.80 the corruption bar drains to 0 while "237 turns to spare" counts up · 3.00 (live flow) the Hunter\'s Curtain holds the result word, then the Run Summary; any key skips from 0.6 s. R replays.';
  BE.screen({
    num: 19, slug: 'victory', title: 'Victory (S10)', arrive: 'none', live: 'victory',
    states: [
      { id: 'victory', label: 'Glacius falls (settled)', caption: 'The settled end of the sequence: the world untinted (biome colour only), Glacius gone, the corruption bar drained to 0, the objective done, the log\'s victory lines. ' + CAP,
        build: function (root, ctx) { build(root, ctx); navKeys(ctx); }, enter: enter },
      { id: 'thaw', label: 'Mid-sequence: the thaw (1.0 s)', at: 1.0,
        caption: '1.0 s into the sequence: Glacius dissolved, the tint mostly washed away (stage 5\'s 20 % toward frost cyan, 1.2 s QUAD out from 0.30 s: 82 % gone by now; subtle, since Glacius\'s cyan multiplies an icy biome), two waves of motes turning from cyan to gold, the hero in her second hop, the banner landed, VICTORY stamped with the shine crossing it, the bar draining while the turns to spare count up. ' + CAP,
        build: function (root, ctx) { build(root, ctx); navKeys(ctx); }, enter: enter },
      { id: 'finale', label: 'The killing blow (hit-stop)', at: 0.03,
        caption: 'The finale hit-stop (0.03 s in): the frame holds the Warden\'s lunge and the burst of Cold shards around Glacius, the white kill flash, trauma 0.90 shaking the world (never the HUD), the crit "70!" rising, the boss bar at 0/484 with its loss ghost. ' + CAP,
        build: function (root, ctx) { build(root, ctx); navKeys(ctx); }, enter: enter }
    ]
  });
})();
