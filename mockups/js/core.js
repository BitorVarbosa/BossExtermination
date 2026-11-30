/* =====================================================================================================================
   Boss Extermination mockups: core.
   The BE namespace, URL params, the error collector, the DOM builder, seeded randomness, the motion clock (timers,
   tweens, loops, idle loops, scopes), static settling, the stage and its integer scale, and the screen registry.
   Classic script, no modules: everything hangs off window.BE. SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE = window.BE || {};
  BE.version = 'v0.2.0 (M2 mockups)';

  /* ------------------------------------------------------------------ errors: collected for tools/shot.ps1 */
  BE.errors = [];
  BE.warnings = [];
  function errorBox() { return document.getElementById('be-errors'); }
  BE.reportError = function (msg) {
    BE.errors.push(String(msg));
    var box = errorBox();
    if (box) box.textContent = BE.errors.join('\n');
    if (BE.nav && BE.nav.refreshErrors) BE.nav.refreshErrors();
  };
  window.addEventListener('error', function (e) {
    if (e && e.target && e.target !== window && (e.target.tagName === 'IMG' || e.target.tagName === 'SCRIPT' || e.target.tagName === 'LINK')) return;
    var where = e && e.filename ? ' @ ' + String(e.filename).split('/').pop() + ':' + e.lineno : '';
    BE.reportError('Error: ' + (e && e.message ? e.message : e) + where);
  }, true);
  window.addEventListener('unhandledrejection', function (e) { BE.reportError('Unhandled rejection: ' + (e.reason && e.reason.message || e.reason)); });
  var nativeConsoleError = console.error.bind(console);
  console.error = function () {
    var parts = [];
    for (var i = 0; i < arguments.length; i++) parts.push(arguments[i] && arguments[i].stack ? arguments[i].stack : String(arguments[i]));
    BE.reportError('console.error: ' + parts.join(' '));
    nativeConsoleError.apply(null, arguments);
  };
  BE.warn = function (msg) { BE.warnings.push(String(msg)); if (window.console) console.warn('[BE] ' + msg); };

  /* ------------------------------------------------------------------ params */
  var q = new URLSearchParams(location.search);
  BE.params = {
    scale: parseInt(q.get('scale') || '0', 10) || 0,     // ?scale=N forces the integer scale
    static: q.get('static') === '1',                      // ?static=1 settles every animation, freezes idle loops
    shot: q.get('shot') === '1',                          // ?shot=1 hides the navigator, stage at (0,0)
    motion: (q.get('motion') || '').toLowerCase(),        // ?motion=full|calm|off
    seed: parseInt(q.get('seed') || '0', 10) || 0,
    at: q.get('at') != null ? parseFloat(q.get('at')) : null,  // ?at=0.35 freezes the entrance at 0.35 s (static)
    play: q.get('play') === '1',                                // ?play=1 starts the live flow at Boot (with static + at: a flow snapshot)
    selftest: q.get('selftest') === '1',
    flowshot: q.get('fs') || null,                              // ?fs=<moment>&fsat=<s>: tools/flowshot.js drives the live flow there (static)
    fsat: q.get('fsat') != null ? parseFloat(q.get('fsat')) : null,
    size: /^(960x540|800x450)$/.test(q.get('size') || '') ? q.get('size') : null   // ?size=800x450 forces the canvas                         // ?selftest=1 runs tools/selftest.js (with static=1)
  };
  BE.isStatic = BE.params.static;
  BE.isShot = BE.params.shot;

  /* ------------------------------------------------------------------ DOM builder */
  // BE.h('div.WindowPanel#id', {style: {...}|'css', text, html, on: {click}, data: {stage: 'card'}, attrs: {...}, ...}, children...)
  BE.h = function (tag, props) {
    var m = /^([a-z0-9]+)?((?:[.#][^.#]+)*)$/i.exec(tag || 'div');
    var el = document.createElement((m && m[1]) || 'div');
    if (m && m[2]) {
      m[2].replace(/([.#])([^.#]+)/g, function (_, k, v) { if (k === '.') el.classList.add(v); else el.id = v; return ''; });
    }
    var start = 1;
    if (props && typeof props === 'object' && !(props instanceof Node) && !Array.isArray(props)) {
      start = 2;
      for (var key in props) {
        if (!Object.prototype.hasOwnProperty.call(props, key)) continue;
        var val = props[key];
        if (val == null || val === false) continue;
        if (key === 'class' || key === 'className') { String(val).split(/\s+/).forEach(function (c) { if (c) el.classList.add(c); }); }
        else if (key === 'style') {
          if (typeof val === 'string') el.style.cssText += ';' + val;
          else for (var sk in val) { if (val[sk] == null) continue; if (sk.indexOf('--') === 0) el.style.setProperty(sk, val[sk]); else el.style[sk] = typeof val[sk] === 'number' && !/^(opacity|zIndex|zoom|flex|fontWeight|lineHeight)$/.test(sk) ? val[sk] + 'px' : val[sk]; }
        }
        else if (key === 'text') el.textContent = val;
        else if (key === 'html') el.innerHTML = val;
        else if (key === 'on') { for (var ev in val) el.addEventListener(ev, val[ev]); }
        else if (key === 'data') { for (var dk in val) el.setAttribute('data-' + dk, val[dk]); }
        else if (key === 'attrs') { for (var ak in val) el.setAttribute(ak, val[ak]); }
        else if (key === 'ref') { val(el); }
        else if (key in el && typeof val !== 'string') { el[key] = val; }
        else el.setAttribute(key, val === true ? '' : val);
      }
    } else if (props == null) start = 2;
    for (var i = start; i < arguments.length; i++) BE.append(el, arguments[i]);
    return el;
  };
  BE.append = function (el, c) {
    if (c == null || c === false) return el;
    if (Array.isArray(c)) { c.forEach(function (x) { BE.append(el, x); }); return el; }
    el.appendChild(c instanceof Node ? c : document.createTextNode(String(c)));
    return el;
  };
  // Absolute placement in logical px: BE.at(el, x, y, w, h). Any argument may be null.
  BE.at = function (el, x, y, w, h) {
    el.style.position = 'absolute';
    if (x != null) el.style.left = x + 'px';
    if (y != null) el.style.top = y + 'px';
    if (w != null) el.style.width = w + 'px';
    if (h != null) el.style.height = h + 'px';
    return el;
  };
  BE.$ = function (sel, root) { return (root || document).querySelector(sel); };
  BE.$$ = function (sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); };
  // the element's rect in stage (logical) coordinates, whatever the zoom
  BE.rectIn = function (el, ref) {
    ref = ref || BE.stage.el;
    var a = el.getBoundingClientRect(), b = ref.getBoundingClientRect();
    var z = BE.stage.scale || 1;
    return { x: (a.left - b.left) / z, y: (a.top - b.top) / z, w: a.width / z, h: a.height / z };
  };
  BE.fmt = function (n) { return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ','); }; // 1200 -> "1,200"

  /* ------------------------------------------------------------------ seeded randomness (mulberry32) */
  BE.rng = function (seed) {
    var a = (seed >>> 0) || 0x9E3779B9;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      var t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  };
  BE.hash = function (str) { var h = 2166136261 >>> 0; str = String(str); for (var i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619) >>> 0; } return h; };
  BE.rand = BE.rng(BE.params.seed || 12345);
  BE.reseed = function (key) { BE.rand = BE.rng(BE.hash(key) ^ (BE.params.seed || 0)); };
  BE.randRange = function (a, b) { return a + (b - a) * BE.rand(); };
  BE.randInt = function (a, b) { return Math.floor(a + (b - a + 1) * BE.rand()); };
  BE.pick = function (arr) { return arr[Math.floor(BE.rand() * arr.length)]; };
  BE.sign = function () { return BE.rand() < 0.5 ? -1 : 1; };

  /* ------------------------------------------------------------------ motion settings (§15.8 Interface motion) */
  var savedMotion = null;
  try { savedMotion = localStorage.getItem('be.motion'); } catch (e) { /* private mode */ }
  BE.motionMode = /^(full|calm|off)$/.test(BE.params.motion) ? BE.params.motion : (savedMotion && /^(full|calm|off)$/.test(savedMotion) ? savedMotion : 'full');
  BE.setMotion = function (mode) {
    BE.motionMode = mode;
    try { localStorage.setItem('be.motion', mode); } catch (e) { /* ignore */ }
    if (BE.nav && BE.nav.refresh) BE.nav.refresh();
  };
  BE.calm = function () { return BE.motionMode === 'calm'; };
  BE.off = function () { return BE.motionMode === 'off'; };

  /* ------------------------------------------------------------------ the motion clock */
  // One virtual clock drives every timer, tween, spring and loop, so ?static=1 can run the whole timeline in fixed
  // 1/60-s steps (deterministic) and freeze it. Live, requestAnimationFrame feeds it real time.
  BE.clock = { t: 0, idleT: 0, frame: 0 };

  // Scopes: everything a screen schedules dies with it (a screen swap disposes the old screen's scope).
  function Scope(name) { this.name = name; this.items = []; this.dead = false; }
  Scope.prototype.add = function (item) { if (this.dead) { if (item.cancel) item.cancel(); return item; } this.items.push(item); return item; };
  Scope.prototype.dispose = function () {
    this.dead = true;
    for (var i = 0; i < this.items.length; i++) { var it = this.items[i]; if (it && it.cancel) it.cancel(); }
    this.items.length = 0;
  };
  BE.Scope = Scope;
  BE.globalScope = new Scope('global');
  BE.scope = BE.globalScope;               // the current scope (the flow sets it while a screen builds)
  BE.withScope = function (scope, fn) { var prev = BE.scope; BE.scope = scope; try { return fn(); } finally { BE.scope = prev; } };

  var timers = [], tweens = [], loops = [], idles = [];

  // BE.after(seconds, fn) -> {cancel()}: fn runs once on the motion clock.
  BE.after = function (sec, fn, opts) {
    var h = { at: BE.clock.t + Math.max(0, sec || 0), fn: fn, dead: false };
    h.cancel = function () { h.dead = true; };
    timers.push(h);
    ((opts && opts.scope) || BE.scope).add(h);
    return h;
  };
  // BE.tween({from, to, dur, delay, ease, update(v, k), done()}) -> {cancel(), finish()}
  BE.tween = function (o) {
    var tw = { t0: BE.clock.t + (o.delay || 0), dur: Math.max(0, o.dur || 0), from: o.from == null ? 0 : o.from, to: o.to == null ? 1 : o.to,
      ease: o.ease || BE.ease.linear, update: o.update, done: o.done, dead: false, started: false };
    tw.cancel = function () { tw.dead = true; };
    tw.finish = function () { if (tw.dead) return; tw.dead = true; if (tw.update) tw.update(tw.to, 1); if (tw.done) tw.done(); };
    tweens.push(tw);
    (o.scope || BE.scope).add(tw);
    return tw;
  };
  // BE.loop(fn(dt, t)) -> {stop()}: every frame until fn returns false. Counts as "busy" for static settling.
  BE.loop = function (fn, opts) {
    var l = { fn: fn, dead: false };
    l.stop = l.cancel = function () { l.dead = true; };
    loops.push(l);
    ((opts && opts.scope) || BE.scope).add(l);
    return l;
  };
  // BE.idle(fn(idleT, dt)) -> {stop()}: ambient motion (bobs, flicker, embers, breathing, shine). Never "busy";
  // in static mode it is drawn once at idleT = 0 (frozen). Stops by itself when `owner` leaves the document.
  BE.idle = function (fn, owner, opts) {
    var l = { fn: fn, owner: owner || null, dead: false };
    l.stop = l.cancel = function () { l.dead = true; };
    idles.push(l);
    ((opts && opts.scope) || BE.scope).add(l);
    if (BE.isStatic) { try { fn(0, 0); } catch (e) { BE.reportError(e.stack || e); } }
    return l;
  };

  // DH/DD easings (dh_ui_juice.md 2.5: MMTween; smoothstep = the zero-slope AnimationCurve)
  BE.ease = {
    linear: function (t) { return t; },
    smoothstep: function (t) { return t * t * (3 - 2 * t); },
    inOverhead: function (t) { return t * t * (2.6 * t - 1.6); },             // EaseIn_Overhead (back 1.6)
    outOverhead: function (t) { t = 1 - t; return 1 - t * t * (2.6 * t - 1.6); }, // EaseOut_Overhead: overshoots ~10 %
    inQuad: function (t) { return t * t; }, outQuad: function (t) { return 1 - (1 - t) * (1 - t); },
    inOutQuad: function (t) { return t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2; },
    inCubic: function (t) { return t * t * t; }, outCubic: function (t) { return 1 - Math.pow(1 - t, 3); },
    inQuint: function (t) { return t * t * t * t * t; }, outQuint: function (t) { return 1 - Math.pow(1 - t, 5); },
    inOutSine: function (t) { return -(Math.cos(Math.PI * t) - 1) / 2; },
    outBack: function (t) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2); }
  };

  BE.onTick = [];          // springs.js registers its integrator here: fn(dt)
  BE.onApply = [];         // springs.js registers its transform writer here: fn(alpha)
  BE.tick = function (dt) {
    BE.clock.t += dt;
    if (!BE.isStatic) BE.clock.idleT += dt;
    BE.clock.frame++;
    var t = BE.clock.t, i;
    // timers (in time order; a timer may schedule more)
    var due = [];
    for (i = 0; i < timers.length; i++) if (!timers[i].dead && timers[i].at <= t + 1e-9) due.push(timers[i]);
    due.sort(function (a, b) { return a.at - b.at; });
    for (i = 0; i < due.length; i++) { var h = due[i]; if (h.dead) continue; h.dead = true; try { h.fn(); } catch (e) { BE.reportError(e.stack || e); } }
    timers = timers.filter(function (x) { return !x.dead; });
    // tweens
    for (i = 0; i < tweens.length; i++) {
      var tw = tweens[i];
      if (tw.dead || t < tw.t0) continue;
      var k = tw.dur > 0 ? Math.min(1, (t - tw.t0) / tw.dur) : 1;
      var v = tw.from + (tw.to - tw.from) * tw.ease(k);
      try { if (tw.update) tw.update(v, k); } catch (e) { BE.reportError(e.stack || e); }
      if (k >= 1) { tw.dead = true; try { if (tw.done) tw.done(); } catch (e2) { BE.reportError(e2.stack || e2); } }
    }
    tweens = tweens.filter(function (x) { return !x.dead; });
    // springs (fixed steps)
    for (i = 0; i < BE.onTick.length; i++) BE.onTick[i](dt);
    // loops
    for (i = 0; i < loops.length; i++) {
      var l = loops[i];
      if (l.dead) continue;
      try { if (l.fn(dt, t) === false) l.dead = true; } catch (e3) { l.dead = true; BE.reportError(e3.stack || e3); }
    }
    loops = loops.filter(function (x) { return !x.dead; });
    for (i = 0; i < BE.onApply.length; i++) BE.onApply[i]();
    // idle loops (frozen in static mode)
    if (!BE.isStatic) BE.runIdles(dt);
  };
  BE.runIdles = function (dt) {
    for (var i = 0; i < idles.length; i++) {
      var l = idles[i];
      if (l.dead) continue;
      if (l.owner && !l.owner.isConnected && l.ownerSeen) { l.dead = true; continue; }
      if (l.owner && l.owner.isConnected) l.ownerSeen = true;
      try { l.fn(BE.isStatic ? 0 : BE.clock.idleT, dt || 0); } catch (e) { l.dead = true; BE.reportError(e.stack || e); }
    }
    idles = idles.filter(function (x) { return !x.dead; });
  };
  BE.springsBusy = function () { return false; }; // replaced by springs.js
  BE.quiet = function () {
    return !timers.some(function (x) { return !x.dead; }) && !tweens.some(function (x) { return !x.dead; }) &&
      !loops.some(function (x) { return !x.dead; }) && !BE.springsBusy();
  };
  // Static mode: run the timeline in 1/60-s steps until everything rests (or `until` seconds), then freeze.
  BE.settle = function (until) {
    var h = 1 / 60, t0 = BE.clock.t, limit = until != null ? until : 30, guard = 0;
    while (BE.clock.t - t0 < limit - 1e-9 && guard++ < 6000) {
      if (until == null && BE.quiet()) break;
      BE.tick(Math.min(h, limit - (BE.clock.t - t0)));
    }
    for (var i = 0; i < BE.onApply.length; i++) BE.onApply[i](true);
    BE.runIdles(0);
  };

  var lastFrame = 0;
  function frame(now) {
    if (!lastFrame) lastFrame = now;
    var dt = Math.min(0.1, Math.max(0, (now - lastFrame) / 1000));
    lastFrame = now;
    BE.tick(dt);
    requestAnimationFrame(frame);
  }
  BE.startClock = function () { if (!BE.isStatic) requestAnimationFrame(frame); };

  /* ------------------------------------------------------------------ the stage (960 x 540 logical, integer scale) */
  BE.stage = { el: null, W: 960, H: 540, scale: 1 };
  BE.SIZES = { '960x540': [960, 540], '800x450': [800, 450] };
  BE.computeScale = function () {
    if (BE.params.scale) return BE.params.scale;
    var vw = window.innerWidth, vh = window.innerHeight;
    var f = Math.floor(Math.min(vw / BE.stage.W, vh / BE.stage.H));
    return Math.max(1, f);
  };
  BE.layout = function () {
    var s = BE.stage, el = s.el;
    if (!el) return;
    s.scale = BE.computeScale();
    el.style.width = s.W + 'px';
    el.style.height = s.H + 'px';
    el.style.zoom = s.scale;
    var host = document.getElementById('be-host');
    if (host) {
      host.style.width = (s.W * s.scale) + 'px';
      host.style.height = (s.H * s.scale) + 'px';
      if (!BE.isShot) {
        host.style.left = Math.max(0, Math.floor((window.innerWidth - s.W * s.scale) / 2)) + 'px';
        host.style.top = Math.max(0, Math.floor((window.innerHeight - s.H * s.scale) / 2)) + 'px';
      }
    }
    var k = Math.min(4, Math.max(1, s.scale));
    el.style.setProperty('--cur-arrow', 'url("assets/skin/cursors/x' + k + '/arrow.png") 0 0');
    el.style.setProperty('--cur-hand', 'url("assets/skin/cursors/x' + k + '/hand.png") ' + (5 * k) + ' 0');
    el.style.setProperty('--scale', s.scale);
    if (BE.nav && BE.nav.refresh) BE.nav.refresh();
  };
  BE.setSize = function (W, H) { BE.stage.W = W; BE.stage.H = H; BE.layout(); };

  /* ------------------------------------------------------------------ the screen registry */
  // BE.screen({num, slug, title, arrive?, live?, states: [{id, label, caption, size?, backdrop?, at?, build(root, ctx), enter?(ctx)}]})
  BE.screens = {};
  BE.screenList = [];
  BE.screen = function (def) {
    if (!def || def.num == null || !def.slug) { BE.reportError('BE.screen: needs num and slug'); return; }
    def.states = def.states || [];
    def.states.forEach(function (st, i) { st.index = i; if (!st.id) st.id = 's' + i; });
    var existing = BE.screens[def.num];
    if (existing) { var idx = BE.screenList.indexOf(existing); if (idx >= 0) BE.screenList.splice(idx, 1); }
    BE.screens[def.num] = def;
    BE.screenList.push(def);
    BE.screenList.sort(function (a, b) { return a.num - b.num; });
    if (BE.nav && BE.nav.refresh) BE.nav.refresh();
    return def;
  };
  BE.screenBySlug = function (slug) {
    for (var i = 0; i < BE.screenList.length; i++) if (BE.screenList[i].slug === slug || String(BE.screenList[i].num) === String(slug)) return BE.screenList[i];
    return null;
  };
  BE.stateIndex = function (screen, id) {
    if (typeof id === 'number') return Math.max(0, Math.min(screen.states.length - 1, id));
    for (var i = 0; i < screen.states.length; i++) if (screen.states[i].id === id) return i;
    return 0;
  };
  // A TODO placeholder screen (the stubs): every listed state shows its caption until the screen is built.
  BE.todoScreen = function (num, slug, title, states, extra) {
    var def = { num: num, slug: slug, title: title, todo: true, states: states.map(function (s) {
      return { id: s[0], label: s[1], caption: s[2], todo: true, size: s[3], build: function (root, ctx) { BE.ui.todo(root, ctx); } };
    }) };
    if (extra) for (var k in extra) def[k] = extra[k];
    return BE.screen(def);
  };
})();
