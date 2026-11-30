/* =====================================================================================================================
   Boss Extermination mockups: motion (§16.2 S1-S23, §16.11, §16.12).
   BE.motion.*  transitions and sequences: the Hunter's Curtain, panel swaps (S16), staged children (S17), letter
                flight (S18) and bob, the logo shine, popups (S19), detail flip (S20), tab slide (S21), stamps (S22),
                shared-card flight (S23), tumble-away, tooltip pop (S11), DD window/toast/banner motion, count-ups.
   BE.hover.*   pointer and keyboard-focus springs: entity (S1-S5), slot (S7-S8), card and button (S9), small (S10).
   Everything runs on the motion clock (core.js), so ?static=1 plays it to the end in fixed steps.
   SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h;
  var M = BE.motion = {};
  var K = BE.K;

  function layer(id) { return document.getElementById(id); }
  function W() { return BE.stage.W; } function H() { return BE.stage.H; }

  /* =================================================================== The Hunter's Curtain (§16.12) */
  var CUR = { A: 32, STAIR: 8, COLORS: ['#3A3443', '#24202A', '#0C0B10'] };
  // tooth(y): the stepped leading edge, 8-px stairs in a 4-step zigzag (0..32 px)
  function tooth(y) { var r = Math.floor(y / CUR.STAIR), t = ((r % 8) + 8) % 8; return (t < 4 ? t : 8 - t) * CUR.STAIR; }
  function edgeX(y, side, off) {
    // side 'r': the right edge in layer coords; 'l': the left edge. off: an outward offset (the brass rim)
    var A = CUR.A, best = side === 'r' ? -1e9 : 1e9;
    for (var dy = -off; dy <= off; dy++) {
      var yy = Math.max(0, Math.min(H() - 1, y + dy));
      var x = side === 'r' ? W() + A + tooth(yy) : A - tooth(yy);
      best = side === 'r' ? Math.max(best, x) : Math.min(best, x);
    }
    return side === 'r' ? best + off : best - off;
  }
  function curtainPolygon(off, bothEdges) {
    var pts = [], step = off ? 2 : CUR.STAIR, y;
    for (y = 0; y < H(); y += step) { var xr = edgeX(y, 'r', off); pts.push(xr + 'px ' + y + 'px', xr + 'px ' + Math.min(H(), y + step) + 'px'); }
    if (bothEdges) {
      for (y = Math.ceil(H() / step) * step - step; y >= 0; y -= step) { var xl = edgeX(y, 'l', off); pts.push(xl + 'px ' + Math.min(H(), y + step) + 'px', xl + 'px ' + y + 'px'); }
    } else { pts.push('0px ' + H() + 'px', '0px 0px'); }
    return 'polygon(' + pts.join(',') + ')';
  }
  function curtainLayer(color, front) {
    var LW = W() + 2 * CUR.A;
    var wrap = h('div.be-curtain-layer', { style: { left: -CUR.A + 'px', top: '0px', width: LW + 'px', height: H() + 'px' } });
    if (front) {
      wrap.appendChild(h('div', { style: { position: 'absolute', inset: '0', background: 'var(--brass)', clipPath: curtainPolygon(2, true) } }));
      wrap.appendChild(h('div', { style: { position: 'absolute', inset: '0', background: 'var(--brass-hi)', clipPath: curtainPolygon(1, true) } }));
    }
    wrap.appendChild(h('div', { style: { position: 'absolute', inset: '0', background: color, clipPath: curtainPolygon(0, front) } }));
    return wrap;
  }
  // BE.motion.curtain({emblem: Node, hold: 0.25, covered(), out(), done(), onEmblem(node)}) -> {cancel}
  // In: 3 layers sweep left to right (smoothstep): 0.25 s; +0.10 s 0.25 s; +0.15 s 0.45 s (covered at 0.60 s).
  // Hold >= 0.25 s with the emblem. Out: the front layer sweeps on to the right in 0.25 s; the others snap back.
  // Calm: one 0.25-s sweep, 0.10-s hold, 0.25-s out (0.6 s). Off: a 0.15-s fade to void and back.
  M.curtain = function (o) {
    o = o || {};
    var host = layer('be-curtain');
    host.innerHTML = '';
    host.style.pointerEvents = 'auto';
    var scope = BE.globalScope, mode = BE.motionMode;
    function cleanup() { host.innerHTML = ''; host.style.pointerEvents = 'none'; if (o.done) o.done(); }
    function covered() { if (o.covered) o.covered(); if (o.onEmblem && emblemNode) o.onEmblem(emblemNode); }
    var emblemNode = null;
    if (mode === 'off') {
      var fade = h('div.be-curtain-fade', { style: { opacity: 0 } });
      host.appendChild(fade);
      BE.tween({ from: 0, to: 1, dur: 0.15, scope: scope, update: function (v) { fade.style.opacity = v; }, done: function () {
        covered();
        if (o.out) o.out();
        BE.tween({ from: 1, to: 0, dur: 0.15, scope: scope, update: function (v) { fade.style.opacity = v; }, done: cleanup });
      } });
      return { coveredAt: 0.15, total: 0.3 };
    }
    var LW = W() + 2 * CUR.A + 4, left = -LW, right = LW;
    var colors = mode === 'calm' ? [CUR.COLORS[2]] : CUR.COLORS;
    var layers = colors.map(function (c, i) { var el = curtainLayer(c, i === colors.length - 1); host.appendChild(el); return el; });
    var front = layers[layers.length - 1];
    if (o.emblem) {
      emblemNode = o.emblem;
      var box = h('div.be-curtain-emblem', { style: { left: CUR.A + 'px', width: W() + 'px', height: H() + 'px' } }, emblemNode);
      front.appendChild(box);
    }
    layers.forEach(function (el) { BE.body(el).set('x', left); });
    function sweep(el, from, to, delay, dur, done) {
      var b = BE.body(el);
      return BE.tween({ from: from, to: to, delay: delay, dur: dur, ease: BE.ease.smoothstep, scope: scope, update: function (v) { b.set('x', v); }, done: done });
    }
    var tCovered, hold = Math.max(o.hold != null ? o.hold : 0.25, 0);
    if (mode === 'calm') { sweep(front, left, 0, 0, 0.25); tCovered = 0.25; hold = Math.min(hold, 0.10); }
    else { sweep(layers[0], left, 0, 0, 0.25); sweep(layers[1], left, 0, 0.10, 0.25); sweep(front, left, 0, 0.15, 0.45); tCovered = 0.60; }
    BE.after(tCovered, function () {
      covered();
      BE.after(hold, function () {
        layers.forEach(function (el) { if (el !== front) BE.body(el).set('x', left); });
        if (o.out) o.out();
        sweep(front, 0, right, 0, 0.25, cleanup);
      }, { scope: scope });
    }, { scope: scope });
    return { coveredAt: tCovered, total: tCovered + hold + 0.25 };
  };

  /* =================================================================== S16 panel swap */
  // forward: out flies up (target to -620 px in 0.10 s, OUT overhead), in springs up from 346 px below (target to rest in
  // 0.20 s). back: out sinks 193 px in 0.40 s, in drops from 615 px above. The panel follows its target on 150/10.
  M.swapOut = function (el, dir, done) {
    if (BE.off()) { if (done) done(); return; }
    var b = BE.body(el), y = b.spring('swapY', 'y', K.DEFAULT);
    el.style.pointerEvents = 'none';
    if (dir === 'back') {
      BE.tweenTarget(y, 0, 193, 0.40, BE.ease.outOverhead);
      BE.tween({ from: 1, to: 0, delay: 0.25, dur: 0.15, scope: BE.globalScope, update: function (v) { b.set('opacity', v); } });
      BE.after(0.42, function () { if (done) done(); }, { scope: BE.globalScope });
    } else {
      BE.tweenTarget(y, 0, -620, 0.10, BE.ease.outOverhead);
      BE.after(0.6, function () { if (done) done(); }, { scope: BE.globalScope });
    }
  };
  M.swapIn = function (el, dir) {
    if (BE.off()) return;
    var y = BE.body(el).spring('swapY', 'y', K.DEFAULT);
    if (dir === 'back') { y.snap(-615); y.setTarget(0, true); }
    else { y.snap(346); BE.tweenTarget(y, 346, 0, 0.20, BE.ease.outOverhead); }
  };
  M.swap = function (outEl, inEl, dir, outDone) { if (outEl) M.swapOut(outEl, dir, outDone); else if (outDone) outDone(); if (inEl) M.swapIn(inEl, dir); };

  /* =================================================================== S17 staged children */
  // Marks: data-stage="header" (drops from 24 px above), "card" (24 px below, scale 0.6 -> 1 on 300/10, tilt kick
  // +-120 deg/s), "row" (24 px below + pop), "pop" (scale only), "fade", "buttons" (60 px below on 70/6, 0.10 s after the
  // last staged child). 0.05 s apart, starting 0.08 s after the panel. data-stage-delay="0.3" overrides one element.
  M.stageChildren = function (root, opts) {
    opts = opts || {};
    var start = opts.start != null ? opts.start : 0.08, gap = opts.gap != null ? opts.gap : 0.05;
    var els = BE.$$('[data-stage]', root), t = start, last = start, buttons = [];
    els.forEach(function (el) {
      var kind = el.getAttribute('data-stage');
      if (kind === 'buttons') { buttons.push(el); return; }
      var d = el.hasAttribute('data-stage-delay') ? +el.getAttribute('data-stage-delay') : t;
      M.stageOne(el, kind, d);
      last = Math.max(last, d);
      if (!el.hasAttribute('data-stage-delay')) t += gap;
    });
    buttons.forEach(function (el) { M.stageOne(el, 'buttons', el.hasAttribute('data-stage-delay') ? +el.getAttribute('data-stage-delay') : last + 0.10); });
    return last + 0.10;
  };
  M.stageOne = function (el, kind, delay) {
    if (BE.off()) return;
    var b = BE.body(el, { pivot: el.style.transformOrigin || '50% 50%' });
    var y = null, s = null, r = null;
    if (kind === 'buttons') { y = b.spring('stY', 'y', K.MENU_BUTTONS); y.hold(60); }
    else if (kind === 'header') { y = b.spring('stY', 'y', K.DEFAULT); y.hold(-24); }
    else if (kind === 'card' || kind === 'row') { y = b.spring('stY', 'y', K.DEFAULT); y.hold(24); s = b.spring('stS', 's', K.SLOT); s.hold(0.6); }
    else if (kind === 'pop') { s = b.spring('stS', 's', K.SLOT); s.hold(0.6); }
    if (kind === 'card') r = b.spring('stR', 'r', K.DEFAULT);
    // unseen until its turn, but never unclickable (§16.12: clicks and keys work from the first frame): opacity 0, not
    // visibility hidden, which would also remove the hit target
    b.set('opacity', 0);
    BE.after(delay, function () {
      if (kind !== 'fade') b.set('opacity', 1);
      if (y) y.setTarget(0, true);
      if (s) s.setTarget(1, true);
      if (r) r.kick(BE.sign() * 120);
      if (kind === 'fade') BE.tween({ from: 0, to: 1, dur: 0.2, update: function (v) { b.set('opacity', v); } });
    });
  };

  /* =================================================================== S18 letter flight, bob, logo shine */
  // Splits el's text into .ltr spans (once) and returns them.
  M.splitLetters = function (el) {
    if (el._letters) return el._letters;
    var text = el.textContent; el.textContent = '';
    var out = [];
    for (var i = 0; i < text.length; i++) {
      var ch = text[i];
      var sp = h('span.ltr' + (ch === ' ' ? '.space' : ''), { text: ch === ' ' ? ' ' : ch, data: { ch: ch === ' ' ? ' ' : ch } });
      el.appendChild(sp);
      out.push(sp);
    }
    el._letters = out;
    return out;
  };
  // One letter every 0.06 s from 5 letter widths away in a random direction, offset and rotation (+-200 deg/s) on
  // 150/10; a 0.2-s pause at spaces. Calm: the text fades in over 0.3 s. Off: at once. Returns the time the last lands.
  M.letters = function (el, opts) {
    opts = opts || {};
    var letters = M.splitLetters(el), start = opts.start || 0, gap = opts.gap || 0.06, pause = opts.pause != null ? opts.pause : 0.2;
    var dist = opts.dist || 5;
    if (BE.off()) return 0;
    if (BE.calm()) {
      var b0 = BE.body(el); b0.set('opacity', 0);
      BE.tween({ from: 0, to: 1, delay: start, dur: 0.3, update: function (v) { b0.set('opacity', v); } });
      return start + 0.3;
    }
    var t = start;
    letters.forEach(function (sp, i) {
      if (sp.classList.contains('space')) { t += pause; return; }
      var b = BE.body(sp, { pivot: '50% 60%' });
      var x = b.spring('lfX', 'x', K.DEFAULT), y = b.spring('lfY', 'y', K.DEFAULT), r = b.spring('lfR', 'r', K.DEFAULT);
      var w = sp.offsetWidth || (parseFloat(getComputedStyle(el).fontSize) * 0.45) || 20;
      var th = BE.rand() * Math.PI * 2, d = dist * w;
      x.hold(Math.cos(th) * d); y.hold(Math.sin(th) * d);   // held until its turn (snap alone would fly home at once)
      sp.style.visibility = 'hidden';
      BE.after(t, function () {
        sp.style.visibility = '';
        x.setTarget(0, true); y.setTarget(0, true); r.kick(BE.sign() * 200);
      });
      t += gap;
    });
    return t + 0.6;
  };
  // Idle bob: +-1 px on a 2.4-s sine, letters 0.15 s apart in phase (whole pixels). Starts at `from` (idle time).
  M.letterBob = function (el, opts) {
    opts = opts || {};
    var letters = M.splitLetters(el), amp = opts.amp || 1, period = opts.period || 2.4, lag = opts.lag || 0.15;
    var from = opts.from || 0;
    return BE.idle(function (t) {
      if (BE.off()) return;
      var k = BE.isStatic ? 1 : Math.max(0, Math.min(1, (t - from) / 0.6));
      letters.forEach(function (sp, i) { BE.body(sp).set('y', Math.round(k * amp * Math.sin(2 * Math.PI * (t - i * lag) / period))); });
    }, el);
  };
  // DD's logo shine (home_screen.gd; rarity_glint.gdshader): a 3-px diagonal of warm light (1, 0.97, 0.86) at 55 %
  // crossing the drawing in 0.9 s every 8 s, top-left to bottom-right line travelling left to right. Applied per
  // letter (a background-clip: text overlay, .ltr.clip-text::after in app.css) so it follows each letter's own motion
  // and keeps the letter's text-shadows (outline, extrusion) underneath. `base` (or a letter's data-base) is the
  // letter's own fill: a gradient such as 'linear-gradient(#fff, #fff)' or a ramp. opts.first = idle time of the
  // first sweep. Held still in static mode and with Interface motion Off.
  M.paintFill = function (el, base) {
    var letters = el._letters || M.splitLetters(el);
    var rect = { w: el.offsetWidth || 400, h: el.offsetHeight || 60 };
    letters.forEach(function (sp) {
      sp.classList.add('clip-text');
      if (base) sp.setAttribute('data-base', base);
      sp.style.setProperty('--fill-img', sp.getAttribute('data-base') || 'linear-gradient(currentColor,currentColor)');
      sp.style.setProperty('--fill-size', rect.w + 'px ' + rect.h + 'px');
      sp.style.setProperty('--fill-pos', (-sp.offsetLeft) + 'px ' + (-sp.offsetTop) + 'px');
    });
    return letters;
  };
  M.shine = function (el, opts) {
    opts = opts || {};
    var letters = M.paintFill(el, opts.base), period = opts.period || 8, sweepT = opts.sweep || 0.9, width = opts.width || 3;
    var col = opts.color || 'rgba(255,247,219,0.55)', first = opts.first || 0;
    var rect = { w: el.offsetWidth || 400, h: el.offsetHeight || 60 };
    function paint(front) {
      letters.forEach(function (sp) {
        var base = sp.getAttribute('data-base') || 'linear-gradient(currentColor,currentColor)';
        var img = base;
        if (front != null) {
          var p = front / Math.SQRT2, a = Math.max(0, p - width / Math.SQRT2);
          img = 'linear-gradient(45deg, transparent ' + a.toFixed(2) + 'px, ' + col + ' ' + a.toFixed(2) + 'px, ' + col + ' ' + p.toFixed(2) + 'px, transparent ' + p.toFixed(2) + 'px), ' + base;
        }
        sp.style.setProperty('--fill-img', img);
      });
    }
    paint(null);
    var showing = false;
    return BE.idle(function (t) {
      if (BE.isStatic || BE.off()) { if (showing) { paint(null); showing = false; } return; }
      var into = t - first;
      if (into < 0) { if (showing) { paint(null); showing = false; } return; }
      into = into % period;
      if (into < sweepT) { var k = into / sweepT; paint(-width + (rect.w + rect.h + 2 * width) * k); showing = true; }
      else if (showing) { paint(null); showing = false; }
    }, el);
  };

  /* =================================================================== S19 popups and modals */
  // open: the panel rises from 159 px below in 0.45 s (OUT overhead), then a +3 /s scale pop (150/10); the scrim fades
  // 0 -> 60 % void in 0.35 s (CUBIC in). close: sinks 193 px in 0.45 s (IN overhead), scrim out (QUINT in); never blocks.
  M.popupOpen = function (panel, scrim, opts) {
    opts = opts || {};
    var to = opts.scrim != null ? opts.scrim : 0.6;
    if (scrim) scrim.style.opacity = BE.off() ? to : 0;
    if (BE.off()) return;
    var b = BE.body(panel, { pivot: '50% 50%' });
    b.set('y', 159);
    BE.tween({ from: 159, to: 0, dur: 0.45, ease: BE.calm() ? BE.ease.outCubic : BE.ease.outOverhead, update: function (v) { b.set('y', v); },
      done: function () { b.spring('popS', 's', K.DEFAULT).kick(3); } });
    if (scrim) BE.tween({ from: 0, to: to, dur: 0.35, ease: BE.ease.inCubic, update: function (v) { scrim.style.opacity = v; } });
  };
  M.popupClose = function (panel, scrim, done) {
    if (BE.off()) { if (done) done(); return; }
    var b = BE.body(panel, { pivot: '50% 50%' });
    panel.style.pointerEvents = 'none'; if (scrim) scrim.style.pointerEvents = 'none';
    var s0 = scrim ? parseFloat(scrim.style.opacity || '0.6') : 0;
    BE.tween({ from: 0, to: 193, dur: 0.45, ease: BE.ease.inOverhead, scope: BE.globalScope, update: function (v) { b.set('y', v); }, done: done });
    BE.tween({ from: 1, to: 0, delay: 0.30, dur: 0.15, scope: BE.globalScope, update: function (v) { b.set('opacity', v); } });
    if (scrim) BE.tween({ from: s0, to: 0, dur: 0.45, ease: BE.ease.inQuint, scope: BE.globalScope, update: function (v) { scrim.style.opacity = v; } });
  };

  /* =================================================================== S20 detail flip, S11 pop */
  // A -8 /s kick on scale x (300/10); swap() runs at the narrowest point (~0.73), when the spring turns back.
  M.flip = function (el, swap) {
    if (BE.off()) { if (swap) swap(); return; }
    var sx = BE.body(el, { pivot: '50% 50%' }).spring('flipX', 'sx', K.SLOT);
    var done = false;
    sx.kick(-8);
    BE.loop(function () {
      if (!done && sx.v >= 0) { done = true; if (swap) swap(); }
      return !done;
    });
  };
  // Tooltip / panel pop: +3 /s on 150/10 (x1.126 at 0.10 s), pivoting on the edge that faces the anchor.
  // side: where the panel sits relative to its anchor: 'below' | 'above' | 'left' | 'right' | 'center'.
  M.pop = function (el, side, kick) {
    var piv = { below: '50% 0%', above: '50% 100%', right: '0% 50%', left: '100% 50%', center: '50% 50%' }[side || 'center'] || '50% 50%';
    if (BE.off()) return;
    BE.body(el).pivot(piv).spring('popS', 's', K.DEFAULT).kick(kick || 3);
  };

  /* =================================================================== S21 tab slide */
  // The page springs from 40 px on the new tab's side (150/10, overshoots ~9 px); the selected-tab plate slides from the
  // old tab to the new one (300/10). side: +1 when the new tab is to the right of the old one.
  M.tabSlide = function (page, side, plate, plateFromDx) {
    if (BE.off()) return;
    if (page) BE.body(page).spring('tabX', 'x', K.DEFAULT).snap(40 * (side || 1)).setTarget(0, true);
    if (plate && plateFromDx) BE.body(plate).spring('plateX', 'x', K.SLOT).snap(plateFromDx).setTarget(0, true);
  };

  /* =================================================================== S22 summary stamps */
  // blocks slam in from scale 1.6, 0.12 s apart (300/10); the stamp lands last from 2.0, then a 4-px panel shake.
  M.stamps = function (blocks, stamp, opts) {
    opts = opts || {};
    var t = opts.start || 0, gap = opts.gap || 0.12;
    (blocks || []).forEach(function (el) { slam(el, 1.6, t); t += gap; });
    if (stamp) {
      slam(stamp, 2.0, t);
      if (opts.shake) BE.after(t + 0.12, function () { M.shake(opts.shake, 4, 'y'); });
      t += 0.3;
    }
    return t;
  };
  function slam(el, from, delay) {
    if (BE.off()) return;
    var s = BE.body(el, { pivot: '50% 50%' }).spring('stampS', 's', K.SLOT);
    s.hold(from); el.style.visibility = 'hidden';
    BE.after(delay, function () { el.style.visibility = ''; s.setTarget(1, true); });
  }
  M.slam = slam;

  /* =================================================================== S23 shared-card flight, tumble-away */
  // Lift an element into the overlay layer at the same visual rect (so it can fly across a screen change).
  M.lift = function (el) {
    var r = BE.rectIn(el), clone = el.cloneNode(true);
    clone.style.position = 'absolute'; clone.style.left = r.x + 'px'; clone.style.top = r.y + 'px';
    clone.style.width = r.w + 'px'; clone.style.height = r.h + 'px'; clone.style.margin = '0'; clone.style.transform = '';
    clone._beBody = null;
    layer('be-flight').appendChild(clone);
    el.style.visibility = 'hidden';
    return clone;
  };
  // Fly el (positioned) by its center to `to` ({x, y} stage px or an element) with scale `scale`, on 150/10.
  M.fly = function (el, to, opts) {
    opts = opts || {};
    var from = BE.rectIn(el), dest = to.nodeType ? BE.rectIn(to) : to;
    var dx = (dest.x + (dest.w || 0) / 2) - (from.x + from.w / 2), dy = (dest.y + (dest.h || 0) / 2) - (from.y + from.h / 2);
    var b = BE.body(el, { pivot: '50% 50%' });
    if (BE.off()) { b.set('x', dx); b.set('y', dy); b.set('s', opts.scale || 1); return; }
    b.spring('flyX', 'x', K.DEFAULT).setTarget(dx, true);
    b.spring('flyY', 'y', K.DEFAULT).setTarget(dy, true);
    if (opts.scale) b.spring('flyS', 's', K.DEFAULT).setTarget(opts.scale, true);
    if (opts.press) BE.after(opts.press, function () { b.spring('flyS', 's', K.DEFAULT).kick(-10); });
  };
  // Tumble away: a small hop, then gravity 1600 px/s^2 with a +-240 deg/s spin, 0.03 s apart. Calm/Off: none (fade).
  M.tumble = function (els, opts) {
    opts = opts || {};
    (els || []).forEach(function (el, i) {
      var b = BE.body(el, { pivot: '50% 50%' });
      if (BE.calm() || BE.off()) { BE.tween({ from: 1, to: 0, dur: 0.2, update: function (v) { b.set('opacity', v); } }); return; }
      var vx = (opts.dir || BE.sign()) * BE.randRange(40, 120), vy = -BE.randRange(160, 260), spin = BE.sign() * 240;
      var x = 0, y = 0, r = 0;
      BE.after(i * 0.03, function () {
        BE.loop(function (dt) {
          vy += 1600 * dt; x += vx * dt; y += vy * dt; r += spin * dt;
          b.set('x', x); b.set('y', y); b.set('r', r);
          if (y > BE.stage.H + 300) { el.style.visibility = 'hidden'; return false; }
        });
      });
    });
  };

  /* =================================================================== DD's UI motion (§16.11) */
  // In-run windows: open = fade 0.08 s + SNAP from 4 px; close = fade 0.06 s while sinking 2 px.
  M.windowOpen = function (el) {
    if (BE.off()) return;
    var b = BE.body(el);
    b.set('opacity', 0);
    BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } });
    b.spring('winY', 'y', BE.DD.SNAP).snap(4).setTarget(0, true);
  };
  M.windowClose = function (el, done) {
    var b = BE.body(el);
    if (BE.off()) { if (done) done(); return; }
    BE.tween({ from: 0, to: 1, dur: 0.06, scope: BE.globalScope, update: function (v) { b.set('opacity', 1 - v); b.set('y', Math.round(2 * v)); }, done: done });
  };
  // Toast: rises 6 px with BACK out in 0.12 s; out: fades 0.30 s.
  M.toastIn = function (el, delay) {
    if (BE.off()) return;
    var b = BE.body(el); b.set('y', 6); b.set('opacity', 0);
    BE.tween({ from: 0, to: 1, delay: delay || 0, dur: 0.12, ease: BE.ease.outBack, update: function (v) { b.set('y', 6 * (1 - v)); b.set('opacity', Math.min(1, v * 2)); } });
  };
  M.toastOut = function (el, done) { var b = BE.body(el); BE.tween({ from: 1, to: 0, dur: 0.30, update: function (v) { b.set('opacity', v); }, done: done }); };
  // Banner: in 0.20 s with its letters over 0.3 s; out 0.40 s (cut by a higher priority: 0.10 s).
  M.bannerIn = function (el, textEls) {
    if (BE.off()) return;
    var b = BE.body(el); b.set('opacity', 0);
    BE.tween({ from: 0, to: 1, dur: 0.20, update: function (v) { b.set('opacity', v); } });
    (textEls || []).forEach(function (t) {
      var letters = M.splitLetters(t), n = letters.length;
      letters.forEach(function (sp, i) { sp.style.visibility = 'hidden'; BE.after(0.3 * i / Math.max(1, n), function () { sp.style.visibility = ''; }); });
    });
  };
  M.bannerOut = function (el, cut, done) { var b = BE.body(el); BE.tween({ from: 1, to: 0, dur: cut ? 0.10 : 0.40, update: function (v) { b.set('opacity', v); }, done: done }); };
  // Count-up (0.3-0.8 s QUAD out): writes fmt(value) into el.
  M.countUp = function (el, from, to, dur, fmt) {
    fmt = fmt || function (v) { return BE.fmt(v); };
    if (BE.off()) { el.textContent = fmt(to); return; }
    el.textContent = fmt(from);
    BE.tween({ from: from, to: to, dur: dur || 0.5, ease: BE.ease.outQuad, update: function (v) { el.textContent = fmt(v); } });
  };
  // Rejection shake: +-px, 4 x 0.04 s (DD); axis 'x' or 'y'.
  M.shake = function (el, px, axis) {
    if (BE.off()) return;
    var b = BE.body(el), seq = [px || 2, -(px || 2), (px || 2) / 2, -(px || 2) / 2, 0], key = axis === 'y' ? 'y' : 'x';
    seq.forEach(function (v, i) { BE.after(i * 0.04, function () { b.set(key, Math.round(v)); }); });
  };
  // DD HOP (a number, the gold row): a 150 px/s kick up on the HOP preset; KNOCK: kicks 90/180/300 for 1/2/3 px.
  M.hop = function (el, strong) { BE.body(el).spring('hopY', 'y', BE.DD.HOP).kick(-(strong ? 300 : 150)); };
  M.knock = function (el, px, dirX, dirY) {
    var k = [0, 90, 180, 300][Math.max(0, Math.min(3, px || 1))];
    var b = BE.body(el);
    if (dirX) b.spring('knX', 'x', BE.DD.KNOCK).kick(k * dirX);
    if (dirY || !dirX) b.spring('knY', 'y', BE.DD.KNOCK).kick(k * (dirY || 1));
  };
  // Selected cards bob 2 px on a 1.6-s sine (§16.12).
  M.selectedBob = function (el) {
    return BE.idle(function (t) { if (BE.off()) return; BE.body(el).set('y', Math.round(-2 * (0.5 + 0.5 * Math.sin(2 * Math.PI * t / 1.6)))); }, el);
  };
  // A looping breath of opacity between a and b over `period` seconds (the menu's boss silhouette: 0.25 <-> 0.40, 4 s).
  M.breathe = function (el, a, b, period) {
    return BE.idle(function (t) { var k = 0.5 - 0.5 * Math.cos(2 * Math.PI * t / (period || 4)); el.style.opacity = a + (b - a) * (BE.off() ? 0.5 : k); }, el);
  };

  /* =================================================================== hover springs (§16.2) */
  var HV = BE.hover = {};
  function pointerSide(el, e) {
    if (!e || e.clientX == null) return 1;
    var r = el.getBoundingClientRect();
    return e.clientX < r.left + r.width / 2 ? -1 : 1;
  }
  function raise(el, on) { if (on) { if (el._beZ == null) el._beZ = el.style.zIndex; el.style.zIndex = 20; } else if (el._beZ != null) { el.style.zIndex = el._beZ; el._beZ = null; } }
  // generic wiring: pointer + keyboard focus (focus acts like hover) + press + keyboard submit "pressed" 0.07 s
  function wire(rig, el, hit) {
    hit = hit || el;
    var hovered = false, focused = false;
    hit.addEventListener('pointerenter', function (e) { hovered = true; if (!focused) rig.enter(pointerSide(hit, e)); });
    hit.addEventListener('pointerleave', function () { hovered = false; if (!focused) rig.exit(); });
    hit.addEventListener('focus', function () { focused = true; if (!hovered) rig.enter(1); });
    hit.addEventListener('blur', function () { focused = false; if (!hovered) rig.exit(); });
    hit.addEventListener('pointerdown', function () { rig.press(); });
    hit.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' || e.key === ' ') { rig.press(); hit.classList.add('pressed'); BE.after(0.07, function () { hit.classList.remove('pressed'); }); }
    });
    return rig;
  }
  function forceState(rig, el, state, side) {
    ['hover', 'focus', 'pressed', 'selected', 'disabled'].forEach(function (c) { if (c !== 'selected') el.classList.remove(c); });
    if (!state || state === 'normal') { rig.exit(); return rig; }
    String(state).split(/\s+/).forEach(function (c) { el.classList.add(c); });
    if (/hover|focus|pressed/.test(state)) rig.enter(side || 1);
    return rig;
  }
  // S9 buttons: target 1.1 on 150/10 + a +-75 deg/s tilt kick toward the pointer side; press -10 /s.
  HV.button = function (el, opts) {
    opts = opts || {};
    var b = BE.body(el, { pivot: opts.pivot || '50% 50%' });
    var s = b.spring('hvS', 's', K.DEFAULT), r = opts.tilt === false ? null : b.spring('hvR', 'r', K.DEFAULT);
    var rig = {
      el: el, scale: s, tilt: r,
      enter: function (side) { if (el.classList.contains('disabled') || el.disabled) return; raise(el, true); s.setTarget(opts.scale || 1.1); if (r) r.kick((side < 0 ? -1 : 1) * 75); },
      exit: function () { raise(el, false); s.setTarget(1); },
      press: function () { if (el.classList.contains('disabled') || el.disabled) return; s.kick(-10); },
      show: function (state, side) { return forceState(rig, el, state, side); }
    };
    return opts.bind === false ? rig : wire(rig, el);
  };
  // S9 cards: target 1.2 on 150/10 (no tilt); press -10 /s.
  HV.card = function (el, opts) {
    opts = opts || {};
    return HV.button(el, { scale: opts.scale || 1.2, tilt: false, bind: opts.bind, pivot: opts.pivot });
  };
  // S10 small controls: the CONTENT scales (frame fixed): content = el.querySelector(opts.content || '.label, .glyph, img').
  HV.small = function (el, opts) {
    opts = opts || {};
    var content = opts.contentEl || el.querySelector(opts.content || '.label, .glyph, .icon, img') || el;
    var b = BE.body(content, { pivot: '50% 50%' });
    var s = b.spring('hvS', 's', K.DEFAULT);
    var rig = {
      el: el, scale: s,
      enter: function () { s.setTarget(opts.scale || 1.1); },
      exit: function () { s.setTarget(1); },
      press: function () { s.kick(-10); },
      show: function (state, side) { return forceState(rig, el, state, side); }
    };
    return opts.bind === false ? rig : wire(rig, el);
  };
  // S7-S8 slot icons: the icon (not the frame) targets 1.2 on 300/10 and takes a +75 deg/s counter-clockwise kick on
  // enter (150/10); exit targets 1.0 (dips to 0.925).
  HV.slot = function (slotEl, opts) {
    opts = opts || {};
    var icon = opts.icon || slotEl.querySelector('.icon') || slotEl;
    var b = BE.body(icon, { pivot: '50% 50%' });
    var s = b.spring('hvS', 's', K.SLOT), r = b.spring('hvR', 'r', K.DEFAULT);
    var rig = {
      el: slotEl, scale: s, tilt: r,
      enter: function () { raise(slotEl, true); s.setTarget(1.2); r.kick(-75); },
      exit: function () { raise(slotEl, false); s.setTarget(1); },
      press: function () { s.kick(-10); },
      show: function (state, side) { return forceState(rig, slotEl, state, side); }
    };
    return opts.bind === false ? rig : wire(rig, slotEl);
  };
  // S1-S5 world entities: a hidden tilt driver (150/10) kicked +-120 deg/s with the top leaning toward the pointer's
  // side, the sprite's rotation following it on 600/16, a -3 /s scale kick on 150/10; pivot at the foot (texel 112 of
  // 128). Boss x1.5, obstacle x0.5, the hero never. Not re-kicked within 0.15 s. Leaving does nothing (DH).
  // opts.plate: an element (shadow/plate) that tilts with the hidden driver.
  HV.entity = function (el, opts) {
    opts = opts || {};
    var mult = { boss: 1.5, obstacle: 0.5, hero: 0 }[opts.kind] != null ? { boss: 1.5, obstacle: 0.5, hero: 0 }[opts.kind] : 1;
    var b = BE.body(el, { pivot: opts.pivot || '50% 87.5%' });
    var tilt = new BE.Spring(K.DEFAULT, { kind: 'deg' });
    var rot = b.spring('entR', 'r', K.FOLLOW_ROT), sc = b.spring('entS', 's', K.DEFAULT);
    rot.follow = tilt;
    if (opts.plate) BE.body(opts.plate, { pivot: '50% 50%' }).attach('entTilt', 'r', tilt);
    var last = -1;
    var rig = {
      el: el, tilt: tilt, rotation: rot, scale: sc,
      enter: function (side) {
        if (!mult) return;
        if (last >= 0 && BE.clock.t - last < 0.15) return;
        last = BE.clock.t;
        tilt.kick((side < 0 ? -1 : 1) * 120 * mult);
        rot.wake();
        sc.kick(-3 * mult);
      },
      exit: function () {},
      press: function () {},
      show: function (state, side) { return forceState(rig, el, state, side); }
    };
    return opts.bind === false ? rig : wire(rig, el, opts.hit);
  };
})();
