/* =====================================================================================================================
   Screen 16 · Boss raid and entrance — GDD §12.9 (Pyraxis's raid sequence), §15.3 (banners by priority, boss bar,
   feature chip), §15.9 row 16, §16.4 (trauma), §16.9 (boss moments), §17.7 (the raid shadow).
   B, the raid warning: "PYRAXIS IS COMING" / "It lands in 5 turns." (priority-2 banner, 2.0 s), a distant roar from the
   lair's side (east; trauma 0.30), the boss tracker's gate chip flipping ASLEEP -> RAID, the danger chip "Raid in 5 turns"
   counting down, and each warning turn a winged shadow (boss_1's silhouette ×3, `void` at 35 %, Bayer-dithered) crossing
   the free rect from the lair's side in 0.8 s with `wing_beat` and trauma 0.30. Turns are compressed so the banner, the
   shadow and "Raid in 3 turns" share one frame.
   B, the landing: on the last warning turn the shadow circles the hero (0.6 s), then DD's boss entrance on the landing
   cell (Chebyshev 2 from the hero): Pyraxis fades in over 0.55 s while dropping 72 world px (36 canvas px), its shadow
   gathering under it; touchdown: red flash, a ring of 24 dust and ember motes, trauma 0.75, its roar; the boss bar slides
   in (8-px SNAP), its In-view row joins at the top.
   A, first sight of Glacius: travel stops, a 0.10-s hit-stop, the banner "BOSS" / "Glacius, the Rimeback" /
   "Lv 15 · WARDED", its roar (trauma 0.75, the sprite swelling on its scale spring), the ki aura and rim glow start, the
   boss bar slides in (8-px SNAP). Uses screen 14's in-run moment kit (BE.screens[14].kit).
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  function kit() { return BE.screens[14] && BE.screens[14].kit; }

  /* ---------------------------------------------------------------- the raid shadow (§16.9, §17.7) */
  // boss_1's silhouette scaled ×3 (384 world px = 192 canvas px), `void` at 35 % ordered-dither density, drawn once and
  // turned a quarter so its head leads (lossless); motion turns it further on its path
  var SH = 192;
  function bayerMask(size, density, KIT) {
    var c = document.createElement('canvas'); c.width = size; c.height = size;
    var g = c.getContext('2d'); g.fillStyle = '#000';
    for (var y = 0; y < size; y++) for (var x = 0; x < size; x++) if (KIT.bayer(x, y) < density) g.fillRect(x, y, 1, 1);
    return c;
  }
  function wingShape(g) {   // a stand-in winged silhouette if the art is missing
    g.fillStyle = '#000'; g.beginPath();
    g.moveTo(96, 20); g.lineTo(110, 70); g.lineTo(186, 40); g.lineTo(150, 110); g.lineTo(118, 112); g.lineTo(104, 176); g.lineTo(96, 150);
    g.lineTo(88, 176); g.lineTo(74, 112); g.lineTo(42, 110); g.lineTo(6, 40); g.lineTo(82, 70); g.closePath(); g.fill();
  }
  function raidShadow(hud, KIT) {
    var c = document.createElement('canvas'); c.width = SH; c.height = SH; c.className = 'br-shadow';
    BE.at(c, -SH / 2, -SH / 2, SH, SH);
    c.style.visibility = 'hidden';
    hud.layers.fx.appendChild(c);
    var g = c.getContext('2d'); g.imageSmoothingEnabled = false;
    BE.loadArt('pyraxis', function (img) {
      g.save(); g.translate(SH / 2, SH / 2); g.rotate(-Math.PI / 2); g.translate(-SH / 2, -SH / 2);
      if (img) g.drawImage(img, 0, 0, SH, SH); else wingShape(g);
      g.restore();
      g.globalCompositeOperation = 'source-in'; g.fillStyle = '#0C0B10'; g.fillRect(0, 0, SH, SH);
      g.globalCompositeOperation = 'destination-in'; g.drawImage(bayerMask(SH, 0.35, KIT), 0, 0);
      g.globalCompositeOperation = 'source-over';
    });
    return c;
  }
  // a crossing from the lair's side (east) across the free rect in 0.8 s, wings beating (scale 1 <-> 0.84, 0.4 s)
  function crossing(hud, KIT, sh, delay, o) {
    o = o || {};
    var F = hud.layout.free, x0 = F.x + F.w + SH * 0.6, x1 = F.x - SH * 0.6, y0 = o.y0 != null ? o.y0 : 150, y1 = o.y1 != null ? o.y1 : 330;
    var b = BE.body(sh, { pivot: '50% 50%' }), ang = Math.atan2(y1 - y0, x1 - x0) * 180 / Math.PI - 180;
    BE.after(delay, function () {
      sh.style.visibility = '';
      b.set('r', ang);
      KIT.shake(hud, 0.30, 0);                       // wing_beat
      BE.tween({ dur: 0.8, update: function (k) {
        b.set('x', x0 + (x1 - x0) * k); b.set('y', y0 + (y1 - y0) * k + 6 * Math.sin(k * Math.PI * 2));
        b.set('sx', BE.off() ? 1 : 1 - 0.16 * (0.5 + 0.5 * Math.sin(2 * Math.PI * k * 0.8 / 0.4)));
      }, done: function () { sh.style.visibility = 'hidden'; } });
    });
  }

  /* ---------------------------------------------------------------- B: the raid warning */
  var LOG_B = [
    { t: 'You open the chest. Greed 15. (+12 XP)', tone: 'hunt', old: true },
    { t: 'You pick up 31 gold.', old: true },
    { t: 'You pick up a Health Potion.' }
  ];
  function buildWarning(root, ctx) {
    var KIT = kit(); if (!KIT) { BE.reportError('screen 16 needs screen 14\'s kit'); return; }
    root.classList.add('br-screen');
    var hud = KIT.hud(root, ctx, { scenario: 'B', toasts: [], log: LOG_B.slice(), feature: { text: 'Raid in 5 turns', danger: true } });
    if (!hud) return;
    var gate = hud.bossTracker.gate; if (gate && gate.firstChild) gate.firstChild.textContent = 'ASLEEP';
    var fc = hud.maphud.feature; if (fc) fc.style.visibility = 'hidden';
    ctx.parts = { hud: hud, KIT: KIT, shadow: raidShadow(hud, KIT) };
  }
  var TW = { roar: 0.0, chip: 0.15, cross: [0.10, 0.95, 1.85], ticks: [0.95, 1.80] };
  function enterWarning(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT;
    ctx.after(TW.roar, function () {
      KIT.banner(hud, [{ text: 'PYRAXIS IS COMING', cls: 'TitleLabel lu-hunt' }, { text: 'It lands in 5 turns.', cls: 'BodyLabel' }], 2.0);
      KIT.shake(hud, 0.30, 0);                         // a distant roar, from the lair's side
      KIT.newRound(hud);
      KIT.log(hud, 'A great shadow passes overhead. Pyraxis is coming for its gold.', 'hunt');
    });
    // the tracker's gate chip flips ASLEEP -> RAID (S20 flip)
    ctx.after(0.05, function () { var g = hud.bossTracker.gate; if (g) M.flip(g, function () { g.firstChild.textContent = 'RAID'; }); });
    // the danger chip springs up (8-px SNAP + fade) and counts down with a number hop each warning turn
    ctx.after(TW.chip, function () {
      var fc = hud.maphud.feature; if (!fc) return;
      fc.style.visibility = '';
      if (!BE.off()) { var b = BE.body(fc, { pivot: '50% 100%' }); b.set('opacity', 0); BE.tween({ dur: 0.12, update: function (v) { b.set('opacity', v); } }); b.spring('fcY', 'y', BE.DD.SNAP).snap(10).setTarget(0, true); }
    });
    TW.ticks.forEach(function (t, i) {
      ctx.after(t, function () {
        var fc = hud.maphud.feature; if (!fc) return;
        fc.querySelector('.label').textContent = 'Raid in ' + (4 - i) + ' turns';
        M.hop(fc.querySelector('.label'));
      });
    });
    TW.cross.forEach(function (t, i) { crossing(hud, KIT, p.shadow, t, { y0: [140, 170, 120][i], y1: [330, 300, 350][i] }); });
  }

  /* ---------------------------------------------------------------- B: the landing */
  var LOG_LAND = [
    { t: 'You open the chest. Greed 15. (+12 XP)', tone: 'hunt', old: true },
    { t: 'A great shadow passes overhead. Pyraxis is coming for its gold.', tone: 'hunt', old: true },
    { t: 'You drink the Health Potion. (+29 HP)', old: true },
    { t: 'The shadow circles overhead.', tone: 'hunt' }
  ];
  function buildLanding(root, ctx) {
    var KIT = kit(); if (!KIT) { BE.reportError('screen 16 needs screen 14\'s kit'); return; }
    root.classList.add('br-screen');
    var hud = KIT.hud(root, ctx, { scenario: 'B', variant: 'raid', toasts: [], log: LOG_LAND.slice(), feature: { text: 'Raid in 1 turn', danger: true } });
    if (!hud) return;
    var pyr = hud.entities.pyraxis;
    if (pyr) {
      pyr.el.style.visibility = 'hidden';
      if (pyr.hpBar) pyr.hpBar.style.visibility = 'hidden';
    }
    if (hud.maphud.bossBar) hud.maphud.bossBar.style.visibility = 'hidden';
    var row = KIT.ivRow(hud, 'pyraxis');
    if (row) { row.classList.add('lu-gone'); row.style.display = 'none'; KIT.ivRelayout(hud, false); }
    // the minimap's 5 x 5 boss square waits for the landing (repaint the ground under it)
    var mm = KIT.mmCanvas(hud), q = KIT.mmP(2, -2);
    if (mm) { var g = mm.getContext('2d'); g.fillStyle = '#857762'; g.fillRect(q[0] - 1, q[1] - 1, 5, 5); g.fillStyle = '#9C978A'; g.fillRect(q[0] + 3, q[1], 1, 3); }
    KIT.fx(hud, 'world');
    ctx.parts = { hud: hud, KIT: KIT, shadow: raidShadow(hud, KIT), pyr: pyr, row: row };
  }
  var TL = { circle: 0.0, circleDur: 0.6, drop: 0.62, dropDur: 0.55 };
  TL.touch = TL.drop + TL.dropDur;
  function enterLanding(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT, pyr = p.pyr, sh = p.shadow, world = KIT.fx(hud, 'world');
    if (!pyr) return;
    var Hc = KIT.anchor(hud, 'hero'), P = KIT.anchor(hud, 'pyraxis');
    var sb = BE.body(sh, { pivot: '50% 50%' });
    // the last warning turn: the shadow circles the hero once (0.6 s), ending over the landing cell
    var dx = P.x - Hc.x, dy = P.y - Hc.y, R0 = Math.sqrt(dx * dx + dy * dy), a1 = Math.atan2(dy, dx), a0 = a1 + Math.PI * 2;
    ctx.after(TL.circle, function () {
      sh.style.visibility = '';
      KIT.shake(hud, 0.30, 0);
      BE.tween({ dur: TL.circleDur, ease: BE.ease.inOutSine, update: function (k) {
        var a = a0 + (a1 - a0) * k, r = R0 * (1.25 - 0.25 * k);
        sb.set('x', Hc.x + Math.cos(a) * r); sb.set('y', Hc.y + Math.sin(a) * r);
        sb.set('r', a * 180 / Math.PI - 90 - 180);         // the head (drawn pointing left) leads along the circle
        sb.set('sx', BE.off() ? 1 : 1 - 0.16 * (0.5 + 0.5 * Math.sin(2 * Math.PI * k * 0.6 / 0.4)));
        sb.set('opacity', Math.min(1, k * 6));
      } });
    });
    // DD's boss entrance: fade in over 0.55 s while dropping 36 canvas px; the shadow gathers under it
    ctx.after(TL.drop, function () {
      pyr.el.style.visibility = '';
      var b = BE.body(pyr.el);
      b.set('opacity', 0); b.set('y', -36);
      BE.tween({ dur: TL.dropDur, update: function (k) { b.set('opacity', k); b.set('y', Math.round(-36 * (1 - BE.ease.inQuad(k)))); } });
      // the shadow gathers under the falling body: it turns head-up (like the sprite), shrinks to its foot and fades
      var r0 = a1 * 180 / Math.PI - 270, r1 = 90 + 360 * Math.round((r0 - 90) / 360);
      BE.tween({ dur: TL.dropDur, ease: BE.ease.inQuad, update: function (k) {
        sb.set('x', P.x); sb.set('y', P.foot - 6); sb.set('s', 1 - 0.6 * k); sb.set('sx', 1); sb.set('opacity', (1 - k) * (1 - k));
        sb.set('r', r0 + (r1 - r0) * BE.ease.outCubic(Math.min(1, k * 2)));
      }, done: function () { sh.style.visibility = 'hidden'; } });
    });
    ctx.after(TL.touch, function () {
      // touchdown: red flash, 24 dust and ember motes, trauma 0.75, the roar
      var flash = BE.at(h('div.br-redflash'), 0, 0, hud.layout.mapW, hud.layout.H); hud.layers.fx.appendChild(flash);
      BE.tween({ from: 0.30, to: 0, dur: 0.16, update: function (v) { flash.style.opacity = v; }, done: function () { flash.remove(); } });
      KIT.flash(pyr, 0.06);
      BE.body(pyr.sprite).spring('land', 'sy', K.SQUASH, { ui: false }).kick(-25);
      KIT.burst(world, { x: P.x, y: P.foot - 2, n: 14, even: true, angle: 0, r0: 18, speed: [170, 250], flat: 0.42, drag: 3.2, life: [0.55, 0.85],
        size: [4, 5], colors: ['#E8DFCF', '#CFC3AE', '#B8AC98', '#F4ECD8'], shadow: true });
      KIT.burst(world, { x: P.x, y: P.foot - 4, n: 10, even: true, angle: 12, r0: 14, speed: [130, 210], flat: 0.42, drag: 3.0, gravity: -110, life: [0.6, 0.95],
        size: [3, 4], colors: ['#FF7A1F', '#FFB36B', '#FFE27A'], twinkle: true, shadow: true });
      KIT.shake(hud, 0.75, -90);
      if (pyr.hpBar) { pyr.hpBar.style.visibility = ''; pyr.hpBar.style.opacity = 0; BE.tween({ dur: 0.15, update: function (v) { pyr.hpBar.style.opacity = v; } }); }
      var fc = hud.maphud.feature;
      if (fc) BE.tween({ from: 1, to: 0, dur: 0.15, update: function (v) { fc.style.opacity = v; }, done: function () { fc.remove(); } });
      KIT.newRound(hud);
      KIT.log(hud, 'Pyraxis lands!', 'hunt');
      var mm = KIT.mmCanvas(hud), q = KIT.mmP(2, -2);
      if (mm) { var g = mm.getContext('2d'); g.fillStyle = D.bosses.pyraxis.color; g.fillRect(q[0] - 1, q[1] - 1, 5, 5); }
    });
    // the boss bar slides in (8-px SNAP + 0.12-s fade); its In-view row joins at the top
    ctx.after(TL.touch + 0.10, function () {
      var bb = hud.maphud.bossBar;
      if (bb) {
        bb.style.visibility = '';
        if (!BE.off()) { var b = BE.body(bb); b.set('opacity', 0); BE.tween({ dur: 0.12, update: function (v) { b.set('opacity', v); } }); b.spring('bbY', 'y', BE.DD.SNAP).snap(-8).setTarget(0, true); }
      }
      var row = p.row;
      if (row) {
        row.classList.remove('lu-gone'); row.style.display = '';
        KIT.ivRelayout(hud, true);
        if (!BE.off()) { var rb = BE.body(row); rb.spring('ivX', 'x', BE.DD.SNAP).snap(-8).setTarget(0, true); rb.set('opacity', 0); BE.tween({ dur: 0.12, update: function (v) { rb.set('opacity', v); } }); }
      }
    });
  }

  /* ---------------------------------------------------------------- A: Glacius's first sight */
  var LOG_A = [
    { t: 'You enter The Frozen Wastes.', tone: 'hunt', old: true },
    { t: 'The cold bites. (Chilled ×3)', old: true },
    { t: 'You pick up a Rime Shard.' }
  ];
  // first sight happens at the edge of sight, not 2 cells away: Glacius (on its lair) is placed 4 cells north-east, with
  // its HP bar, its Cold Presence shards, its In-view distance and its minimap square and lair ring
  var SIGHT = [4, -1];
  function relocate(hud, KIT, ctx, id, at) {
    var e = hud.entities[id]; if (!e) return;
    var old = e.rect, r = hud.cell(at[0], at[1]), dx = r.x - old.x, dy = r.y - old.y;
    var oldAt = e.def.at.slice();
    BE.at(e.el, r.x, r.y); e.rect = r; e.def.at = at.slice();
    if (e.hpBar) BE.at(e.hpBar, r.x + 2, r.y + 54);
    var shards = BE.$$('.hud-shard', hud.layers.overlays);
    if (shards.length) { var box = BE.at(h('div.br-carry'), dx, dy, 0, 0); hud.layers.overlays.appendChild(box); shards.forEach(function (s) { box.appendChild(s); }); }
    var row = KIT.ivRow(hud, id), dist = row && row.querySelector('.hud-iv-dist');
    if (dist) dist.textContent = String(Math.max(Math.abs(at[0]), Math.abs(at[1])));
    // 4 cells away, Frost Breath (cone 3, 1-turn windup) cannot reach next turn: no threat stripe, its chip reads MOVE
    var chip = row && row.querySelector('.hud-iv-chip');
    if (chip) { chip.textContent = 'MOVE'; chip.classList.remove('ThreatChip'); chip.classList.add('ThreatChipMuted'); }
    BE.$$('.threat, .hud-threat-n', hud.rows.H7).forEach(function (el) { el.remove(); });
    // the minimap: repaint the ground under the old square, draw the new one; redraw the pulsing Hunt rings (lair, circles)
    var mm = KIT.mmCanvas(hud); if (!mm) return;
    var g = mm.getContext('2d'), q0 = KIT.mmP(oldAt[0], oldAt[1]), q1 = KIT.mmP(at[0], at[1]), col = D.bosses.glacius.color;
    g.fillStyle = '#9AAEBD'; g.fillRect(q0[0] - 1, q0[1] - 1, 5, 5);
    g.fillStyle = col; g.fillRect(q1[0] - 1, q1[1] - 1, 5, 5);
    var cvs = hud.minimap.querySelectorAll('canvas'); if (cvs[1]) cvs[1].style.display = 'none';
    var mk = document.createElement('canvas'); mk.width = 84; mk.height = 84; mk.className = 'hud-mm-cv'; BE.at(mk, 1, 1, 84, 84);
    hud.minimap.appendChild(mk);
    var mg = mk.getContext('2d'), marks = [at, [-10, -9]];
    ctx.idle(function (t) {
      mg.clearRect(0, 0, 84, 84);
      var a = BE.off() ? 1 : 0.7 + 0.3 * Math.cos(2 * Math.PI * t / 1.2);
      marks.forEach(function (m) {
        var p = KIT.mmP(m[0], m[1]); if (p[0] < 1 || p[0] > 80 || p[1] < 1 || p[1] > 80) return;
        mg.globalAlpha = a; mg.fillStyle = col;
        mg.fillRect(p[0] - 1, p[1] - 1, 5, 1); mg.fillRect(p[0] - 1, p[1] + 3, 5, 1); mg.fillRect(p[0] - 1, p[1], 1, 3); mg.fillRect(p[0] + 3, p[1], 1, 3);
        mg.globalAlpha = 1; mg.fillRect(p[0] + 1, p[1] + 1, 1, 1);
      });
    }, mk);
  }
  function buildFirstSight(root, ctx) {
    var KIT = kit(); if (!KIT) { BE.reportError('screen 16 needs screen 14\'s kit'); return; }
    root.classList.add('br-screen');
    var hud = KIT.hud(root, ctx, { scenario: 'A', variant: 'boss', toasts: [], log: LOG_A.slice() });
    if (!hud) return;
    relocate(hud, KIT, ctx, 'glacius', SIGHT);
    // no breath wound up and no ward struck yet
    [hud.telegraphEl, hud.wardRing, hud.wardWord].forEach(function (el) { if (el) el.style.display = 'none'; });
    var gl = hud.entities.glacius;
    if (gl) {
      gl.el.style.visibility = 'hidden';
      if (gl.extra.ki) gl.extra.ki.style.opacity = 0;
      gl.sprite.classList.remove('hud-rim');
      if (gl.hpBar) gl.hpBar.style.visibility = 'hidden';
    }
    if (hud.maphud.bossBar) hud.maphud.bossBar.style.visibility = 'hidden';
    ctx.parts = { hud: hud, KIT: KIT, gl: gl };
  }
  function enterFirstSight(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, KIT = p.KIT, gl = p.gl, b = D.bosses.glacius;
    if (!gl) return;
    // it comes into view (DD spawn: fade 0.15 s + an 8-world-px drop) and travel stops
    ctx.after(0.0, function () {
      gl.el.style.visibility = '';
      var eb = BE.body(gl.el); eb.set('opacity', 0); eb.set('y', -4);
      BE.tween({ dur: 0.15, update: function (k) { eb.set('opacity', k); eb.set('y', Math.round(-4 * (1 - k))); } });
      if (gl.hpBar) { gl.hpBar.style.visibility = ''; }
      KIT.newRound(hud);
      KIT.log(hud, 'You stop: Glacius comes into view.', 'hunt');
    });
    // after the 0.10-s hit-stop: the banner, the roar (trauma 0.75, the sprite swells), the ki aura and rim glow
    ctx.after(0.10, function () {
      KIT.banner(hud, [{ text: 'BOSS', cls: 'MicroBold2xLabel lu-hunt' }, { text: b.name, cls: 'TitleLabel lu-hunt' }, { text: 'Lv ' + b.level + ' · WARDED', cls: 'BodyLabel' }], 2.0);
      KIT.shake(hud, 0.75, 90);
      if (!BE.off()) BE.body(gl.sprite).spring('roar', 's', K.DEFAULT, { ui: false }).kick(2.4);
      gl.sprite.classList.add('hud-rim');
      if (gl.extra.ki) BE.tween({ dur: 0.3, update: function (v) { gl.extra.ki.style.opacity = v; } });
    });
    ctx.after(0.25, function () {
      var bb = hud.maphud.bossBar; if (!bb) return;
      bb.style.visibility = '';
      if (!BE.off()) { var bd = BE.body(bb); bd.set('opacity', 0); BE.tween({ dur: 0.12, update: function (v) { bd.set('opacity', v); } }); bd.spring('bbY', 'y', BE.DD.SNAP).snap(-8).setTarget(0, true); }
    });
  }

  BE.screen({
    num: 16, slug: 'boss_raid_entrance', title: 'Boss raid and entrance', arrive: 'none', live: 'b_warning',
    states: [
      { id: 'b_warning', label: 'B: raid warning', at: 2.12, build: buildWarning, enter: enterWarning,
        caption: 'Scenario B (Ranger L10, Greed 15/16, turn 690): the raid warning (§12.9, §16.9). The priority-2 banner "PYRAXIS IS COMING" / "It lands in 5 turns." (held 2.0 s), a roar from the lair\'s side (east, trauma 0.30), the tracker\'s gate chip flipping ASLEEP → RAID, the danger chip "Raid in 5 turns" springing up and counting down with a number hop, and each warning turn the winged shadow (boss_1\'s silhouette ×3, void at 35 %, Bayer-dithered) crossing the free rect from the east in 0.8 s (wing_beat, trauma 0.30). Turns are compressed (0.9 s apart) so the frame, frozen at 2.12 s, shows the banner, the third crossing and "Raid in 3 turns". R replays.' },
      { id: 'b_landing', label: 'B: raid landing', at: TL.touch + 0.28, build: buildLanding, enter: enterLanding,
        caption: 'The landing (§12.9, §16.9): on the last warning turn the shadow circles the hero (0.6 s) and comes to rest over the landing cell (Chebyshev 2); DD\'s boss entrance: Pyraxis fades in over 0.55 s while dropping 36 canvas px (72 world px) as its shadow gathers under it; touchdown: red flash, a landing squash, a ring of 24 dust and ember motes, trauma 0.75, the roar; "Raid in 1 turn" leaves, the boss bar slides in (8-px SNAP) and its In-view row joins at the top (the others slide down). Frozen 0.28 s after touchdown (the ring spreading); R replays.' },
      { id: 'a_first_sight', label: 'A: Glacius first sight', at: 1.0, build: buildFirstSight, enter: enterFirstSight,
        caption: 'Scenario A in the Frozen Wastes: Glacius, on its lair 4 cells north-east, comes into view and travel stops ("You stop: Glacius comes into view."); after the 0.10-s hit-stop the priority-2 banner "BOSS" / "Glacius, the Rimeback" / "Lv 15 · WARDED" (held 2.0 s, letters over 0.3 s), its roar (trauma 0.75; the sprite swells on its 150/10 scale spring), the ki aura and rim glow start, the boss bar slides in with WARDED pulsing and GUARD 5. Frozen at 1.0 s; R replays.' }
    ]
  });
})();
