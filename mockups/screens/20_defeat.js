/* =====================================================================================================================
   Screen 20 · Defeat (S11) — GDD §2 S11a/S11b, §3 End sequences and Win and loss, §12.7 (Morvath's loss_line),
   §15.1 (the tint is the world's CanvasModulate, never the UI), §15.9 row 20, §16.4 (hit-stop, trauma, kill flash),
   §16.8 (the corruption vignette), §16.10 (both timelines), §16.12 (then the Hunter's Curtain to the Run Summary).
   Both use the Morvath hunt of scenario C (the Pyromancer in the Necropolis), drawn by BE.hud (js/hud.js).
   S11a YOU DIED (turn 612, Pyromancer L7): 0.00 the Skeleton Spearman's Thrust lands (DD lunge, the hero's kill flash,
        hit squash, HP to 0 with its loss ghost, the crit "14!") under a 0.30-s hit-stop and trauma 0.90 · 0.30 the
        sprite grays (0.15 s), the screen darkens to 50 % over 0.8 s · 0.80 "YOU DIED" (Jersey 56, danger) and the cause
        line "Slain by a Skeleton Spearman's Thrust on turn 612." fade in over 0.3 s · 2.50 the curtain (live flow);
        any key skips from 0.4 s.
   S11b CORRUPTED (C reaches turn 1,200): 0.00 the corruption bar flashes full · 0.10 the world tint goes from 25 % to
        100 % of the boss colour over 1.5 s (QUAD in), the vignette closes in (48 → 160 canvas px), the toll three times
        0.6 s apart (each with a dark pulse as its visual twin), trauma 0.40 · 1.60 the boss portrait (128 × 128) rises
        24 px while fading in over 0.8 s over the darkened world · 2.00 §3's three lines fade in over 0.3 s, 0.2 s apart:
        "THE WORLD IS CORRUPTED" (Jersey 56, hunt), Morvath's loss_line, "Too late! The world is already lost." · 4.00
        the curtain (live flow); any key skips from 0.6 s.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  if (!BE.hud && !document.querySelector('script[src="js/hud.js"]')) {   // same guard as screen 5 (index.html lacks it)
    var s = document.createElement('script'); s.src = 'js/hud.js'; s.async = false; document.head.appendChild(s);
  }
  var h = BE.h, U = BE.ui, M = BE.motion, D = BE.data;
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function bayer(x, y) { return (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16; }

  // S11a: an earlier, fatal Morvath hunt of the same Pyromancer (illustrative numbers; the cause line is §2 S11a's)
  var DIED = { turn: 612, max: 1200, stage: 4, level: 7, xp: 31, xpNext: 75, maxHp: 61, pool: 9, maxPool: 45, gold: 96, intel: 2,
    hpBefore: 14, killer: 'skeleton_b', killerAt: [1, -1], cause: 'Slain by a Skeleton Spearman\'s Thrust on turn 612.' };
  var CORR = { turn: 1200, max: 1200 };

  /* ================================================================== helpers (scoped scheduling, colour, shake) */
  function rgbOf(hex) { hex = String(hex).replace('#', ''); return [parseInt(hex.substr(0, 2), 16) / 255, parseInt(hex.substr(2, 2), 16) / 255, parseInt(hex.substr(4, 2), 16) / 255]; }
  function cssRgb(c) { return 'rgb(' + Math.round(c[0] * 255) + ',' + Math.round(c[1] * 255) + ',' + Math.round(c[2] * 255) + ')'; }
  function biomeTint(hud) {   // hud.js gives the tint at the model's stage: recover the biome's (§16.8)
    var m = hud.model, bc = rgbOf(m.boss.color), k = 0.05 * (m.stage - 1);
    return [0, 1, 2].map(function (c) { return m.tint[c] / (1 + (bc[c] - 1) * k); });
  }
  function corruptTint(bt, bossHex, k) { var bc = rgbOf(bossHex); return [0, 1, 2].map(function (c) { return bt[c] * (1 + (bc[c] - 1) * k); }); }
  function sched(scope) {
    function wrap(fn) { return function () { var a = arguments; return BE.withScope(scope, function () { return fn.apply(null, a); }); }; }
    return {
      at: function (t, fn) { return BE.after(t, wrap(fn), { scope: scope }); },
      tween: function (o) { o.scope = scope; if (o.update) o.update = wrap(o.update); if (o.done) o.done = wrap(o.done); return BE.tween(o); },
      loop: function (fn) { return BE.loop(fn, { scope: scope }); }
    };
  }
  // DD trauma shake (§16.4): trauma² × 8 canvas px, decay 1.8 /s, resampled every 1/30 s; world-anchored layers only
  function trauma(S, els, amount, angle) {
    if (BE.off()) return;
    var bodies = els.filter(Boolean).map(function (el) { return BE.body(el); }), tr = amount, acc = 1;
    S.loop(function (dt) {
      tr = Math.max(0, tr - 1.8 * dt); acc += dt;
      if (acc >= 1 / 30) {
        acc = 0;
        var mag = tr * tr * 8 * BE.rand(), th = angle == null ? BE.rand() * Math.PI * 2 : angle + (BE.rand() - 0.5) * Math.PI / 2;
        var x = Math.round(Math.cos(th) * mag), y = Math.round(Math.sin(th) * mag);
        bodies.forEach(function (b) { b.set('x', x); b.set('y', y); });
      }
      if (tr <= 0) { bodies.forEach(function (b) { b.set('x', 0); b.set('y', 0); }); return false; }
    });
  }
  function fade(S, el, from, to, delay, dur, ease) {
    var b = BE.body(el); b.set('opacity', from);
    S.tween({ from: from, to: to, delay: delay, dur: dur, ease: ease, update: function (v) { b.set('opacity', v); } });
  }
  // sidebar rows brought to the moment (hud.js builds them from scenario C)
  function setCorrBar(hud, turn, stage) {
    var R = hud.rows, sb = hud.layers.sidebar;
    var cb = BE.at(U.corruptionBar({ turn: turn, maxTurns: 1200, stage: stage }), 8, 8);
    var frac = turn / 1200;
    if (frac >= 0.75) {
      var pulse = h('div.hud-corr-pulse' + (frac >= 0.9 ? '.danger' : '.warning')); cb.appendChild(pulse);
      var per = frac >= 0.9 ? 0.8 : 1.6;
      BE.idle(function (t) { pulse.style.opacity = BE.off() ? 0.6 : (0.5 + 0.5 * Math.cos(2 * Math.PI * t / per)).toFixed(3); }, pulse);
    }
    sb.replaceChild(cb, R.H1); R.H1 = cb;
    return cb;
  }
  function moveEntity(hud, id, at) {
    var e = hud.entities[id]; if (!e) return null;
    var r = hud.cell(at[0], at[1]);
    BE.at(e.el, r.x, r.y); e.rect = r;
    if (e.hpBar) BE.at(e.hpBar, r.x + 2, r.y + 54);
    return e;
  }
  function emblemFor(state, fallback, live) {
    var sum = BE.screenBySlug('run_summary');
    return sum && sum.emblem ? sum.emblem(state, live) : fallback;
  }
  // the live flow: the curtain to the Run Summary; any key (or click) skips once the skip time has passed
  function wireLive(ctx, state, word, skipAfter, at) {
    function go() { if (ctx.d.left) return; ctx.d.left = true; ctx.go('run_summary', { via: 'curtain', state: state, emblem: emblemFor(state, word, ctx.live) }); }
    function skip() { if (ctx.d.t0 != null && BE.clock.t - ctx.d.t0 >= skipAfter) go(); }
    ctx.onKey(function (e) { if (/^(Shift|Control|Alt|Meta)$/.test(e.key)) return false; skip(); return true; });
    ctx.root.addEventListener('pointerdown', skip);
    ctx.d.go = go; ctx.d.curtainAt = at;
  }
  // the navigator: any key after the skip time finishes the sequence at once
  function navKeys(ctx, skipAfter) {
    ctx.onKey(function (e) {
      if (ctx.live || !ctx.d || !ctx.d.playing || /^(Shift|Control|Alt|Meta|Escape)$/.test(e.key)) return false;
      if (BE.clock.t - ctx.d.t0 < skipAfter) return true;
      BE.settle(4.5); ctx.d.playing = false; return true;
    });
  }
  function renderC(root, ctx, o) {
    if (!BE.hud) { BE.reportError('screen 20: js/hud.js is not loaded'); return null; }
    o.scenario = 'C'; o.size = ctx.W + 'x' + ctx.H; o.toasts = []; o.feature = null;
    if (ctx.underlaid) { o.quiet = true; o.passive = true; }
    return BE.hud.render(root, o);
  }

  /* ================================================================== the live flow: the player's own hunt */
  // F8 / F9 (the live flow's debug keys) end the hunt the player picked (BE.liveRun, as screen 5 draws it). C's run gets
  // the Morvath endings below; any other run (A, B, or another boss and hero at their turn-0 camp) gets the same ending
  // over its own run view, with its own boss: YOU DIED with the blow of the nearest hostile in view (or none), CORRUPTED
  // in the boss's colour with its portrait and loss_line. BE.session.ending tells the Run Summary what was drawn.
  function liveRunOf(ctx) { return ctx.live && !ctx.underlaid && BE.liveRun ? BE.liveRun() : null; }
  function renderRun(root, ctx, run, o) {
    if (!BE.hud) { BE.reportError('screen 20: js/hud.js is not loaded'); return null; }
    var v = run.scenario ? { scenario: run.scenario } : { scenario: 'A', variant: 'start', boss: run.boss, character: run.character, expert: run.expert };
    for (var k in o) v[k] = o[k];
    v.size = ctx.W + 'x' + ctx.H; v.toasts = []; v.feature = null; v.quiet = true;
    return BE.hud.render(root, v);
  }
  function article(name) { return /^[AEIOU]/i.test(name) ? 'an' : 'a'; }
  function buildDiedLive(root, ctx, run) {
    var b = D.bosses[run.boss];
    root.classList.add('de-screen', b.hunt);
    var hud = renderRun(root, ctx, run, { hp: 0 });
    if (!hud) return;
    var m = hud.model, killer = null;
    m.entities.forEach(function (e) { if (!killer && e.kind === 'creature' && e.disp === 'hostile' && e.state !== 'SEARCHING') killer = e; });
    var atk = null;
    if (killer && killer.tip) killer.tip.lines.forEach(function (l) { var t = typeof l === 'string' ? l : null, mm = t && /^([A-Z][\w' ]+) · (melee|range)/.exec(t); if (!atk && mm) atk = mm[1]; });
    var dmg = killer ? (killer.threat || 9) : 0, turn = m.turn;
    var causeText = killer ? 'Slain by ' + article(killer.name) + ' ' + killer.name + (atk ? '\'s ' + atk : '') + ' on turn ' + turn + '.' : 'Slain on turn ' + turn + '.';
    if (BE.session) BE.session.ending = { result: 'died', turn: turn, level: m.level, stage: m.stage, maxTurns: m.maxTurns, cause: causeText,
      blow: killer ? [killer.name, atk || 'hit', dmg + ' (crit)'] : null, hits: killer ? [[killer.name, atk || 'hit', String(dmg)], [killer.name, atk || 'hit', String(dmg)], [killer.name, atk || 'hit', String(dmg)]] : [] };
    if (hud.vignette) { hud.vignette.remove(); hud.vignette = null; }
    if (hud.heartbeat) { hud.heartbeat.remove(); hud.heartbeat = null; }
    hud.model.hpBefore = dmg || 1;
    var L = hud.layout;
    var dark = BE.at(h('div.de-dark'), 0, 0, L.W, L.H); hud.layers.modal.appendChild(dark);
    var words = BE.at(h('div.de-words.de-died'), 0, 0, L.mapW, L.H); words.style.zIndex = 55; hud.root.appendChild(words);
    var head = h('div.DisplayLabel.de-youdied', { text: 'YOU DIED' });
    var cause = h('div.HeadingLabel.de-cause', { text: causeText });
    words.appendChild(BE.at(h('div.de-block', head, cause), 0, 104, L.mapW));
    var hero = hud.entities.hero;
    hero.sprite.style.filter = 'grayscale(1) brightness(0.85)';
    dark.style.opacity = 0.5;
    BE.body(hud.layers.maphud).set('opacity', 0);
    ctx.d = { hud: hud, dark: dark, head: head, cause: cause, hero: hero, killer: killer ? hud.entities[killer.id] : null, killerId: killer ? killer.id : null };
    wireLive(ctx, 'died', 'YOU DIED', 0.4, 2.5);
  }

  /* ================================================================== S11a YOU DIED */
  function buildDied(root, ctx) {
    var run = liveRunOf(ctx);
    if (run && run.scenario !== 'C') { buildDiedLive(root, ctx, run); return; }
    if (run && BE.session) BE.session.ending = null;   // C's own death (its Pyromancer): the summary's died as drawn
    var C = ctx.scenario('C'), b = D.bosses[C.boss];
    root.classList.add('de-screen', b.hunt);
    var hud = renderC(root, ctx, {
      turn: DIED.turn, hp: 0, gateChip: 'UNSEEN', tracker: [{ kind: 'hunt', text: '◆ Find Morvath\'s lair (Intel 2/3)' }, { kind: 'quest', text: 'Grave Dust 1/3' }],
      log: [
        { t: 'Morvath\'s shadow spreads (stage 4/6): the dead hunt you now.', tone: 'hunt', old: true },
        { t: 'The dead rise around you: 6 undead.', tone: 'hunt', old: true },
        { t: 'Your Fireball hits 3 undead for 17.', old: true },
        { t: 'The Zombie\'s Rend hits you for 11.', tone: 'hurt', old: true },
        { t: 'The Shadow Wraith\'s Draining Touch hits you for 10.', tone: 'hurt', old: true },
        { t: 'The Skeleton Spearman\'s Thrust hits you for 14! You die.', tone: 'hurt' }
      ] });
    if (!hud) return;
    // the sidebar at turn 612: stage 4, Level 7, Intel 2/3, HP 0/61, Mana 9/45
    setCorrBar(hud, DIED.turn, DIED.stage);
    var R = hud.rows, sb = hud.layers.sidebar;
    R.H3.lastChild.textContent = 'Level ' + DIED.level;
    var g5 = R.H5.querySelector('.GoldLabel'), t5 = R.H5.querySelector('.MutedLabel');
    if (g5) g5.textContent = BE.fmt(DIED.gold); if (t5) t5.textContent = ' · Turn ' + DIED.turn;
    // L7 vitals from §5.6's power arc: Max HP 58 + 6 x 0.5 = 61 (C's 62 is L9's); Mana 45 (L8's 46 less one level's +1;
    // L8's points both go to INT)
    hud.model.maxHp = DIED.maxHp;
    BE.$$('*', R.H7).forEach(function (n) { if (n.children.length === 0 && /\/\d+$/.test(n.textContent)) n.textContent = n.textContent.replace(/\/\d+$/, '/' + DIED.maxHp); });
    var pool = BE.at(U.bar({ kind: 'mana', value: DIED.pool, max: DIED.maxPool, text: 'MANA', align: 'left', right: DIED.pool + '/' + DIED.maxPool }), 8, 138);
    sb.replaceChild(pool, R.H8); R.H8 = pool;
    var xp = BE.at(U.bar({ kind: 'xp', value: DIED.xp, max: DIED.xpNext, text: 'XP ' + DIED.xp + '/' + DIED.xpNext }), 8, 159);
    sb.replaceChild(xp, R.H10); R.H10 = xp;
    var pips = hud.bossTracker.pips; if (pips) { var np = U.intelPips(DIED.intel, 3, b.color); pips.parentNode.replaceChild(np, pips); hud.bossTracker.pips = np; }
    // below 90 %: no corruption vignette; the heartbeat stops with the hero
    if (hud.vignette) { hud.vignette.remove(); hud.vignette = null; }
    if (hud.heartbeat) { hud.heartbeat.remove(); hud.heartbeat = null; }
    hud.model.hpBefore = DIED.hpBefore;
    var killer = moveEntity(hud, DIED.killer, DIED.killerAt);
    // the darkening (the whole screen, §2 S11a) and the words over it
    var L = hud.layout;
    var dark = BE.at(h('div.de-dark'), 0, 0, L.W, L.H); hud.layers.modal.appendChild(dark);
    var words = BE.at(h('div.de-words.de-died'), 0, 0, L.mapW, L.H); words.style.zIndex = 55; hud.root.appendChild(words);
    var head = h('div.DisplayLabel.de-youdied', { text: 'YOU DIED' });
    var cause = h('div.HeadingLabel.de-cause', { text: DIED.cause });
    var block = BE.at(h('div.de-block', head, cause), 0, 104, L.mapW);
    words.appendChild(block);
    // the settled end: the hero gray, the screen at 50 %, the words shown
    var hero = hud.entities.hero;
    hero.sprite.style.filter = 'grayscale(1) brightness(0.85)';
    dark.style.opacity = 0.5;
    BE.body(hud.layers.maphud).set('opacity', 0);
    ctx.d = { hud: hud, dark: dark, head: head, cause: cause, hero: hero, killer: killer };
    if (ctx.live && !ctx.underlaid) wireLive(ctx, 'died', 'YOU DIED', 0.4, 2.5);
  }
  function enterDied(ctx) {
    var d = ctx.d; if (!d) return;
    var hud = d.hud, S = sched(BE.scope), H = 0.16;   // the Thrust lands at 0.16 (its 0.06-s lunge starts at 0.10)
    d.t0 = BE.clock.t + H; d.playing = true;
    d.hero.sprite.style.filter = '';
    var db = BE.body(d.dark); db.set('opacity', 0);
    [d.head, d.cause].forEach(function (el) { BE.body(el).set('opacity', 0); });
    // the blow: DD lunge, the hero's kill flash, squash, HP knock and ghost, "14!", the damage band (BE.hud.hitMoment);
    // the live flow's own run uses its nearest hostile (none in view: no lunge, the hero just falls)
    var killerId = d.killerId !== undefined ? d.killerId : DIED.killer;
    if (killerId) BE.hud.hitMoment(hud, { attacker: killerId, delay: H - 0.06 });
    // hit-stop 0.30 s (the frame holds) with trauma 0.90 on the world
    S.at(H, function () {
      var a = d.killer ? Math.atan2(hud.cell(0, 0).y - d.killer.rect.y, hud.cell(0, 0).x - d.killer.rect.x) : null;
      trauma(S, [hud.layers.world, hud.layers.overlays, hud.layers.fx], 0.90, a);
    });
    // 0.30: the sprite grays over 0.15 s; the screen darkens to 50 % over 0.8 s
    S.tween({ from: 0, to: 1, delay: H + 0.30, dur: 0.15, update: function (k) { d.hero.sprite.style.filter = 'grayscale(' + k.toFixed(3) + ') brightness(' + (1 - 0.15 * k).toFixed(3) + ')'; } });
    S.tween({ from: 0, to: 0.5, delay: H + 0.30, dur: 0.8, update: function (v) { db.set('opacity', v); } });
    // the map-area HUD steps aside for the ending (§15.3: endings take the banner slot; nothing else over the words)
    var mh = hud.layers.maphud; mh.style.visibility = '';
    fade(S, mh, 1, 0, H + 0.30, 0.25);
    // 0.80: "YOU DIED" and its cause line fade in over 0.3 s
    fade(S, d.head, 0, 1, H + 0.80, 0.3);
    fade(S, d.cause, 0, 1, H + 0.80, 0.3);
    S.at(H + 1.2, function () { d.playing = false; });
    if (d.go) S.at(H + d.curtainAt, d.go);
  }

  /* ================================================================== S11b CORRUPTED */
  // the corruption vignette closing in (DD vignette.gdshader: Bayer-dithered, `hunt`): frames per 16-px depth step
  function vignetteFrames(W, H, hex) {
    var cache = {}, col = rgbOf(hex).map(function (x) { return Math.round(x * 255); });
    return function (depth) {
      depth = Math.max(16, Math.round(depth / 16) * 16);
      if (cache[depth]) return cache[depth];
      var c = document.createElement('canvas'); c.width = W; c.height = H;
      var g = c.getContext('2d'), img = g.createImageData(W, H), px = img.data, lv = 0.35;
      for (var y = 0; y < H; y++) {
        var dy = Math.min(y, H - 1 - y);
        for (var x = 0; x < W; x++) {
          var dx = Math.min(x, W - 1 - x);
          if (dx >= depth && dy >= depth) { x = W - depth - 1; continue; }
          var dd = Math.min(dx, dy), dens = lv * Math.pow(1 - dd / depth, 1.2) * 1.9;
          if (dens <= bayer(x, y)) continue;
          var o = (y * W + x) * 4; px[o] = col[0]; px[o + 1] = col[1]; px[o + 2] = col[2]; px[o + 3] = 255;
        }
      }
      g.putImageData(img, 0, 0);
      cache[depth] = c;
      return c;
    };
  }
  function buildCorrupted(root, ctx) {
    var C = ctx.scenario('C'), run = liveRunOf(ctx), live = run && run.scenario !== 'C', b = D.bosses[live ? run.boss : C.boss];
    root.classList.add('de-screen', b.hunt);
    var hud;
    if (live) {   // the player's own run reaches its last turn (stage 6), in its boss's colour
      var max = run.scenario ? D.scenarios[run.scenario].maxTurns : (run.expert ? 2400 : 1200);
      hud = renderRun(root, ctx, run, { turn: max, stage: 6,
        log: [{ t: b.stageLines[5], tone: 'hunt', old: true }, { t: 'The last turn ends. The world is corrupted.', tone: 'hurt' }] });
      if (hud && BE.session) BE.session.ending = { result: 'corrupted', turn: max, level: hud.model.level, stage: 6, maxTurns: max };
    } else {
      if (run && BE.session) BE.session.ending = null;
      hud = renderC(root, ctx, {
        turn: CORR.turn,
        log: [
          { t: 'The Necropolis swallows the sky (stage 6/6): 200 turns left.', tone: 'hunt', old: true },
          { t: 'Only 120 turns remain before Morvath claims the world.', tone: 'hurt', old: true },
          { t: 'You rest. (+31 Mana, 96 turns)', old: true },
          { t: 'The dead rise around you: 8 undead.', tone: 'hunt', old: true },
          { t: 'Your Throw Flame hits a Zombie for 14.' },
          { t: 'The last turn ends. The world is corrupted.', tone: 'hurt' }
        ] });
    }
    if (!hud) return;
    var L = hud.layout;
    var bt = biomeTint(hud);
    // the HUD's pulsing vignette gives way to the closing one
    if (hud.vignette) hud.vignette.style.display = 'none';
    var frames = vignetteFrames(L.mapW, L.H, b.color);
    var vig = BE.at(h('canvas.de-vig', { width: L.mapW, height: L.H }), 0, 0, L.mapW, L.H);
    hud.layers.fx.appendChild(vig);
    var vg = vig.getContext('2d');
    function setVig(depth) { vg.clearRect(0, 0, L.mapW, L.H); vg.drawImage(frames(depth), 0, 0); }
    var dark = BE.at(h('div.de-dark'), 0, 0, L.mapW, L.H); hud.layers.fx.appendChild(dark);
    var pulse = BE.at(h('div.de-dark.de-toll'), 0, 0, L.mapW, L.H); hud.layers.fx.appendChild(pulse);
    // the boss portrait and §3's three lines, centred in the map area
    var words = BE.at(h('div.de-words.de-corr'), 0, 0, L.mapW, L.H); words.style.zIndex = 15; hud.root.appendChild(words);
    var port = BE.art(b.art, { size: 128, label: b.shortName });
    port.classList.add('de-portrait');
    var portBox = BE.at(h('div.de-portbox', port), Math.round((L.mapW - 128) / 2), 142, 128, 128);
    var l1 = h('div.DisplayLabel.de-l1', { text: C.corruptedLines[0] });
    var l2 = h('div.HeadingLabel.de-l2', { text: b.lossLine });
    var l3 = h('div.MicroBold2xLabel.de-l3', { text: C.corruptedLines[2] });
    var block = BE.at(h('div.de-block', l1, l2, l3), 0, 278, L.mapW);
    words.appendChild(portBox); words.appendChild(block);
    // the bar's full flash
    var flash = h('div.de-barflash'); hud.rows.H1.appendChild(flash); flash.style.opacity = 0;
    // the settled end: 100 % boss colour, vignette 160 px, the world darkened, the portrait and the lines
    hud.tintEl.style.background = cssRgb(corruptTint(bt, b.color, 1));
    setVig(160);
    dark.style.opacity = 0.5; pulse.style.opacity = 0;
    BE.body(hud.layers.maphud).set('opacity', 0);
    ctx.d = { hud: hud, bt: bt, boss: b, setVig: setVig, dark: dark, pulse: pulse, portBox: portBox, lines: [l1, l2, l3], flash: flash };
    if (ctx.live && !ctx.underlaid) wireLive(ctx, 'corrupted_c', 'CORRUPTED', 0.6, 4.0);
  }
  function enterCorrupted(ctx) {
    var d = ctx.d; if (!d) return;
    var hud = d.hud, S = sched(BE.scope), b = d.boss;
    d.t0 = BE.clock.t; d.playing = true;
    // the start pose: turn 1,200 has just been reached (stage 6: 25 % tint, the 48-px vignette)
    var t25 = corruptTint(d.bt, b.color, 0.25), t100 = corruptTint(d.bt, b.color, 1);
    hud.tintEl.style.background = cssRgb(t25);
    d.setVig(48);
    var dk = BE.body(d.dark); dk.set('opacity', 0);
    var pb = BE.body(d.portBox); pb.set('opacity', 0); pb.set('y', 24);
    d.lines.forEach(function (l) { BE.body(l).set('opacity', 0); });
    // the map-area HUD (tracker, edge arrows) steps aside for the ending
    var mh = hud.layers.maphud; mh.style.visibility = '';
    fade(S, mh, 1, 0, 0, 0.2);
    // 0.00 the corruption bar flashes full (2 × 0.10 s)
    [[0, 1], [0.10, 0], [0.20, 1], [0.30, 0]].forEach(function (s) { S.at(s[0], function () { d.flash.style.opacity = BE.off() ? 0 : s[1]; }); });
    // 0.10 the tint 25 % → 100 % over 1.5 s (QUAD in), the vignette 48 → 160, the toll × 3 (0.6 s apart), trauma 0.40
    S.tween({ from: 0, to: 1, delay: 0.10, dur: 1.5, ease: BE.ease.inQuad, update: function (k) {
      hud.tintEl.style.background = cssRgb([0, 1, 2].map(function (c) { return t25[c] + (t100[c] - t25[c]) * k; }));
      d.setVig(48 + 112 * k);
    } });
    S.at(0.10, function () { trauma(S, [hud.layers.world, hud.layers.overlays, hud.layers.fx], 0.40, null); });
    var tb = BE.body(d.pulse);
    [0.10, 0.70, 1.30].forEach(function (t) {
      S.tween({ from: 0, to: 1, delay: t, dur: 0.5, update: function (k) { tb.set('opacity', BE.off() ? 0 : (k < 0.1 ? k / 0.1 : 1 - BE.ease.outQuad((k - 0.1) / 0.9)) * 0.22); } });
    });
    // 1.60 the world darkens; the boss portrait rises 24 px while fading in over 0.8 s
    S.tween({ from: 0, to: 0.5, delay: 1.60, dur: 0.8, update: function (v) { dk.set('opacity', v); } });
    S.tween({ from: 0, to: 1, delay: 1.60, dur: 0.8, ease: BE.ease.outCubic, update: function (k) { pb.set('opacity', k); pb.set('y', Math.round(24 * (1 - k))); } });
    // 2.00 the three lines, 0.3 s each, 0.2 s apart
    d.lines.forEach(function (l, i) { fade(S, l, 0, 1, 2.0 + 0.2 * i, 0.3); });
    S.at(2.8, function () { d.playing = false; });
    if (d.go) S.at(d.curtainAt, d.go);
  }

  var CAPD = 'S11a (§2, §16.10): the Morvath hunt\'s Pyromancer (L7) at turn 612. The Skeleton Spearman\'s Thrust lands (lunge, the hero\'s kill flash, hit squash, HP 14 → 0 with its loss ghost, the crit "14!", the damage band, the sidebar jolt) under a 0.30-s hit-stop and trauma 0.90; at 0.30 the sprite grays (0.15 s) and the screen darkens to 50 % over 0.8 s; at 0.80 "YOU DIED" (Jersey 56, danger) and the cause line fade in over 0.3 s; 2.50 the Hunter\'s Curtain (live flow); any key skips from 0.4 s. R replays.';
  var CAPC = 'S11b (§2, §3, §16.10): scenario C reaches turn 1,200. The corruption bar flashes full; from 0.10 the world tint goes from 25 % to 100 % of Morvath\'s teal over 1.5 s (QUAD in; the world only, never the UI) while the Bayer vignette closes in from 48 to 160 px and the toll rings three times (a dark pulse each); at 1.60 the 128-px portrait rises 24 px as it fades in over the darkened world; at 2.00 §3\'s three lines fade in 0.2 s apart: "THE WORLD IS CORRUPTED" (Jersey 56, hunt), Morvath\'s loss_line "The dead outnumber the living. Morvath rules a silent island." and "Too late! The world is already lost."; 4.00 the Hunter\'s Curtain (live flow); any key skips from 0.6 s. R replays.';
  BE.screen({
    num: 20, slug: 'defeat', title: 'Defeat (S11)', arrive: 'none', live: 'corrupted',
    states: [
      { id: 'died', label: 'YOU DIED (settled)', caption: 'YOU DIED with its cause line, "Slain by a Skeleton Spearman\'s Thrust on turn 612.", over the darkened screen and the grayed hero. ' + CAPD,
        build: function (root, ctx) { buildDied(root, ctx); navKeys(ctx, 0.4); }, enter: enterDied },
      { id: 'died_blow', label: 'YOU DIED: the killing blow', at: 0.2,
        caption: 'The killing blow, 0.04 s after it lands: the Spearman\'s lunge, the hero\'s white kill flash and squash, the crit "14!", the HP bar at 0 with its loss ghost and knock, the damage band, trauma shaking the world. ' + CAPD,
        build: function (root, ctx) { buildDied(root, ctx); navKeys(ctx, 0.4); }, enter: enterDied },
      { id: 'corrupted', label: 'CORRUPTED (settled)', caption: 'CORRUPTED: the boss-colour world (100 % Morvath teal), the 160-px vignette, the boss portrait (128 × 128) and §3\'s three lines. ' + CAPC,
        build: function (root, ctx) { buildCorrupted(root, ctx); navKeys(ctx, 0.6); }, enter: enterCorrupted },
      { id: 'corrupted_rise', label: 'CORRUPTED: the tint rising (1.2 s)', at: 1.2,
        caption: '1.2 s in: the tint most of the way from 25 % to 100 %, the vignette closing in past 120 px, the bar full (CORRUPTION 1200/1200, danger), the tracker gone; the portrait not yet risen. ' + CAPC,
        build: function (root, ctx) { buildCorrupted(root, ctx); navKeys(ctx, 0.6); }, enter: enterCorrupted }
    ]
  });
})();
