/* =====================================================================================================================
   Boss Extermination mockups: springs (§16.2, §16.3; dh_ui_juice.md 2.1, 5.2).
   DH's exact spring (AllIn1 SpringLogic): a = k (target - x) - c v, semi-implicit Euler (v += a h; x += v h) at DH's
   FIXED h = 1/60 s with an accumulator, drawn interpolated between the last two steps. DD presets (SNAP, HOP, KNOCK,
   BOUNCE: f Hz and damping ratio) integrate the same way at DD's 1/240 s.
   Interface motion (§16.3): Full as specified; Calm = critically damped (c = 2 sqrt(k); DD presets zeta 1), kicks x0.5,
   target deltas x0.5 (from the channel's rest); Off = no motion (targets snap, kicks are ignored).
   A Body composes every channel of one element into one transform about a pivot (transform-origin):
     translate(sum x, sum y) rotate(sum r deg) scale(prod s * prod sx, prod s * prod sy)
   Offsets are drawn on whole logical pixels (DD), scale and rotation unrounded (§16.3).
   SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;

  // DH channels [k, c] (§16.2 table; dh_ui_juice.md 2.2)
  BE.K = {
    DEFAULT: [150, 10],        // S1, S3, S9, S11, S16, S17 offset/tilt, S18, S20?, S21 page, S23: f_eff 2.04 Hz, zeta 0.43
    SLOT: [300, 10],           // S7 slot icon scale, S17 pop, S20 flip, S21 plate, S22 stamps: 2.89 Hz, zeta 0.30
    FOLLOW_ROT: [600, 16],     // S2 sprite rotation following the hidden tilt: 4.24 Hz, zeta 0.35
    FOLLOW_POS: [800, 40],     // DH sprite following its card's moves
    MENU_PANEL: [100, 8.21],   // S15 Main Menu panel
    MENU_BUTTONS: [70, 6],     // S15 buttons, the staged button rows
    HUD: [300, 1],             // S13/S14 sidebar slide and jolt (clamped, stop on clamp)
    SQUASH: [1421, 30.2]       // §16.4 hit squash (Feel 6 Hz, zeta 0.4 at 1/60)
  };
  // DD UiSpring presets [f Hz, zeta] at 1/240 s
  BE.DD = { SNAP: { f: 10, zeta: 0.45, dd: true }, HOP: { f: 7, zeta: 0.40, dd: true },
    KNOCK: { f: 9, zeta: 0.35, dd: true }, BOUNCE: { f: 7, zeta: 0.35, dd: true } };

  var DH_STEP = 1 / 60, DD_STEP = 1 / 240;
  var REST = { px: [0.05, 0.5], deg: [0.05, 0.5], scale: [0.002, 0.01], value: [0.001, 0.01] };
  var CAP = { px: 1200, deg: 360, scale: 12, value: 1e9 };   // kick caps (§16.3)
  var live = [];             // springs being integrated
  var activeBodies = [];     // bodies to recompose this frame
  var acc = { 60: 0, 240: 0 };
  var alphaOf = { 60: 0, 240: 0 };

  /* ------------------------------------------------------------------ Spring */
  // new BE.Spring({k, c} | {f, zeta, dd: true}, {kind: 'px'|'deg'|'scale'|'value', rest, ui: true, lo, hi, stopOnClamp})
  function Spring(params, opts) {
    opts = opts || {};
    this.kind = opts.kind || 'px';
    this.rest = opts.rest != null ? opts.rest : (this.kind === 'scale' ? 1 : 0);
    this.x = this.prev = this.target = opts.value != null ? opts.value : this.rest;
    this.v = 0;
    this.ui = opts.ui !== false;              // follows Interface motion (all menu/HUD springs do)
    this.lo = opts.lo != null ? opts.lo : -Infinity;
    this.hi = opts.hi != null ? opts.hi : Infinity;
    this.stopOnClamp = !!opts.stopOnClamp;
    this.bodies = [];
    this.follow = null;                       // another Spring whose value is this one's target every step (S2)
    this.isLive = false;
    this.setParams(params);
  }
  Spring.prototype.setParams = function (p) {
    if (Array.isArray(p)) p = { k: p[0], c: p[1] };   // DH [k, c]; DD presets are {f, zeta, dd: true} (BE.DD)
    if (p.dd) { var w = 2 * Math.PI * p.f; this.k = w * w; this.c = 2 * p.zeta * w; this.zeta = p.zeta; this.step = 240; }
    else { this.k = p.k; this.c = p.c; this.zeta = p.c / (2 * Math.sqrt(p.k)); this.step = 60; }
    return this;
  };
  Spring.prototype.damping = function () {
    if (this.ui && BE.calm()) return 2 * Math.sqrt(this.k);   // critically damped (DD presets: zeta 1 too)
    return this.c;
  };
  Spring.prototype.kick = function (dv) {
    if (this.ui && BE.off()) return this;
    if (this.ui && BE.calm()) dv *= 0.5;
    var cap = CAP[this.kind] || 1e9;
    this.v = Math.max(-cap, Math.min(cap, this.v + dv));
    this.wake();
    return this;
  };
  Spring.prototype.setVelocity = function (v) { this.v = v; this.wake(); return this; };
  // setTarget(t): Calm halves the delta from rest (slots and cards 1.1); pass raw=true for positions/follow targets.
  Spring.prototype.setTarget = function (t, raw) {
    if (this.ui && BE.calm() && !raw) t = this.rest + (t - this.rest) * 0.5;
    this.target = Math.max(this.lo, Math.min(this.hi, t));
    if (this.ui && BE.off()) { this.settle(); return this; }
    this.wake();
    return this;
  };
  Spring.prototype.snap = function (x) { this.x = this.prev = x; this.v = 0; this.wake(); return this; };
  // hold(x): snap AND keep the target there, so the spring waits at x (a start pose held through a delay) until the
  // next setTarget. snap() alone leaves the target at rest, so the spring flies home at once.
  Spring.prototype.hold = function (x) { this.x = this.prev = this.target = x; this.v = 0; this.touch(); return this; };
  Spring.prototype.settle = function () { this.x = this.prev = this.target; this.v = 0; this.touch(); return this; };
  Spring.prototype.value = function () {
    var a = this.isLive ? alphaOf[this.step] : 1;
    return this.prev + (this.x - this.prev) * a;
  };
  Spring.prototype.atRest = function () {
    var r = REST[this.kind] || REST.value;
    var tgt = this.follow ? this.follow.x : this.target;
    return Math.abs(this.v) <= r[1] && Math.abs(this.x - tgt) <= r[0] && (!this.follow || !this.follow.isLive);
  };
  Spring.prototype.wake = function () {
    if (!this.isLive) { this.isLive = true; this.prev = this.x; live.push(this); }
    this.touch();
    return this;
  };
  Spring.prototype.touch = function () { for (var i = 0; i < this.bodies.length; i++) this.bodies[i].markActive(); };
  Spring.prototype.stepOnce = function (h) {
    this.prev = this.x;
    if (this.follow) this.target = this.follow.x;
    var c = this.damping();
    this.v += (this.k * (this.target - this.x) - c * this.v) * h;
    this.x += this.v * h;
    if (this.x < this.lo || this.x > this.hi) {
      this.x = Math.max(this.lo, Math.min(this.hi, this.x));
      if (this.stopOnClamp) this.v = 0;
    }
  };
  BE.Spring = Spring;
  BE.spring = function (params, opts) { return new Spring(params, opts); };

  function integrate(dt) {
    acc[60] += dt; acc[240] += dt;
    var n60 = 0, n240 = 0;
    while (acc[60] >= DH_STEP - 1e-9) { acc[60] -= DH_STEP; n60++; }
    while (acc[240] >= DD_STEP - 1e-9) { acc[240] -= DD_STEP; n240++; }
    if (n60 > 12) n60 = 12;           // never spiral after a stall
    if (n240 > 48) n240 = 48;
    alphaOf[60] = Math.max(0, Math.min(1, acc[60] / DH_STEP));
    alphaOf[240] = Math.max(0, Math.min(1, acc[240] / DD_STEP));
    if (!live.length) return;
    var still = [];
    for (var i = 0; i < live.length; i++) {
      var s = live[i];
      var n = s.step === 240 ? n240 : n60, h = s.step === 240 ? DD_STEP : DH_STEP;
      var moved = n > 0;
      for (var j = 0; j < n; j++) s.stepOnce(h);
      s.touch();
      if (moved && s.atRest()) { s.x = s.prev = s.follow ? s.follow.x : s.target; s.v = 0; s.isLive = false; }
      else still.push(s);
    }
    live = still;
  }
  BE.onTick.push(integrate);
  BE.springsBusy = function () { return live.length > 0; };
  BE.liveSprings = function () { return live.length; };

  /* ------------------------------------------------------------------ Body: per-element transform composition */
  function Body(el, opts) {
    opts = opts || {};
    this.el = el;
    this.ch = {};
    this.fixed = { x: 0, y: 0, r: 0, s: 1, sx: 1, sy: 1 };
    this.opacity = null;
    this.round = opts.round !== false;
    this.active = false;
    this.lastTf = null;
    if (opts.pivot) el.style.transformOrigin = opts.pivot;
    el._beBody = this;
  }
  // body.spring(name, kind, params, opts) -> Spring. kind: 'x' | 'y' (px), 'r' (deg), 's' (uniform scale), 'sx' | 'sy',
  // or 'none' (a hidden driver). Reuses the channel when it exists.
  Body.prototype.spring = function (name, kind, params, opts) {
    var c = this.ch[name];
    if (c) { if (params) c.spring.setParams(params); return c.spring; }
    opts = opts || {};
    var unit = kind === 'r' ? 'deg' : (kind === 's' || kind === 'sx' || kind === 'sy') ? 'scale' : kind === 'none' ? 'value' : 'px';
    var sp = new Spring(params || BE.K.DEFAULT, { kind: opts.unit || unit, rest: opts.rest, value: opts.value, ui: opts.ui, lo: opts.lo, hi: opts.hi, stopOnClamp: opts.stopOnClamp });
    this.attach(name, kind, sp);
    return sp;
  };
  // attach an existing spring (shared between bodies, e.g. a plate tilting with its sprite)
  Body.prototype.attach = function (name, kind, sp) {
    this.ch[name] = { kind: kind, spring: sp };
    if (sp.bodies.indexOf(this) < 0) sp.bodies.push(this);
    this.markActive();
    return sp;
  };
  Body.prototype.get = function (name) { return this.ch[name] ? this.ch[name].spring : null; };
  // fixed (tween-driven) additive values: x, y, r, s, sx, sy; and opacity
  Body.prototype.set = function (key, v) {
    if (key === 'opacity') this.opacity = v; else this.fixed[key] = v;
    this.markActive();
    return this;
  };
  Body.prototype.pivot = function (p) { this.el.style.transformOrigin = p; return this; };
  Body.prototype.markActive = function () { if (!this.active) { this.active = true; activeBodies.push(this); } };
  Body.prototype.compose = function () {
    var x = this.fixed.x, y = this.fixed.y, r = this.fixed.r, s = this.fixed.s, sx = this.fixed.sx, sy = this.fixed.sy;
    var busy = false;
    for (var name in this.ch) {
      var c = this.ch[name], sp = c.spring, v = sp.value();
      if (sp.isLive) busy = true;
      switch (c.kind) {
        case 'x': x += v; break; case 'y': y += v; break; case 'r': r += v; break;
        case 's': s *= v; break; case 'sx': sx *= v; break; case 'sy': sy *= v; break;
      }
    }
    if (this.round) { x = Math.round(x); y = Math.round(y); }
    var tf = '';
    if (x || y) tf += 'translate(' + x + 'px,' + y + 'px) ';
    if (Math.abs(r) > 1e-4) tf += 'rotate(' + r.toFixed(3) + 'deg) ';
    if (Math.abs(s * sx - 1) > 1e-5 || Math.abs(s * sy - 1) > 1e-5) tf += 'scale(' + (s * sx).toFixed(4) + ',' + (s * sy).toFixed(4) + ')';
    tf = tf.trim();
    if (tf !== this.lastTf) { this.el.style.transform = tf || ''; this.lastTf = tf; }
    if (this.opacity != null) this.el.style.opacity = this.opacity;
    return busy;
  };
  BE.Body = Body;
  // BE.body(el, {pivot: '50% 50%', round: true}) -> the element's Body (one per element)
  BE.body = function (el, opts) {
    if (el._beBody) { if (opts && opts.pivot) el._beBody.pivot(opts.pivot); if (opts && opts.round === false) el._beBody.round = false; return el._beBody; }
    return new Body(el, opts);
  };

  function apply() {
    if (!activeBodies.length) return;
    var keep = [];
    for (var i = 0; i < activeBodies.length; i++) {
      var b = activeBodies[i];
      var busy = b.compose();
      if (busy) keep.push(b); else b.active = false;
    }
    activeBodies = keep;
  }
  BE.onApply.push(apply);

  /* ------------------------------------------------------------------ helpers */
  // Move a spring's target along a tween while the spring follows it (DH: an AnchoredPositionSpring following a target
  // rect that an MMF feedback moves; S16).
  BE.tweenTarget = function (spring, from, to, dur, ease, done) {
    spring.target = from;
    if (BE.off()) { spring.target = to; spring.settle(); if (done) done(); return null; }
    return BE.tween({ from: from, to: to, dur: dur, ease: ease || BE.ease.outOverhead,
      update: function (v) { spring.target = v; spring.wake(); }, done: done });
  };
  // Simulate a spring response offline (for docs/tests): returns values every 1/60 s.
  BE.simulate = function (params, kick, target, seconds) {
    var s = new Spring(params, { kind: 'value', ui: false, rest: 0 });
    s.v = kick || 0; s.target = target || 0;
    var out = [];
    for (var t = 0; t < (seconds || 1); t += DH_STEP) { s.stepOnce(s.step === 240 ? DD_STEP : DH_STEP); out.push(+s.x.toFixed(4)); }
    return out;
  };
})();
