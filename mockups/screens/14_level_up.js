/* =====================================================================================================================
   Screen 14 · Level-up moment — GDD §6.7, §8.7, §15.2 (H3, H10, H11, H17), §15.3 (toasts), §15.9 row 14, §16.4 (kill
   feedback), §16.7 (level-up and ability unlock), §16.11 (toasts, counters).
   Scenario A's run view (BE.hud). The moment, replayed live (R): the Warden finishes the Ogre Brute (lunge 22 canvas px,
   kill flash, hit squash, "22", hit-stop, 0.30-s Bayer dissolve with a family burst, "+14 XP" and 6 orbs flying into the
   XP bar), then Level 8: a 40-particle golden pillar over 0.8 s with its 16-dot ring, "Level 8!" (Jersey 37, `xp`)
   rising 48 canvas px over 1.4 s; the XP bar fills to 100 % (0.30 s), flashes white twice (2 x 0.10 s) and drops to the
   new progress; the level row flashes 0.4 s and hops 3 px; HP and Energy grow by the growth (0.20 s); the toast
   "Level 8! (Dexterity +1, Strength +1)" and the §8.7 log line. 0.4 s later the level-8 passive, Second Wind: its toast,
   24 martial motes around the hero, its icon flying to the SKILL button (0.45 s), which knocks 2 px and takes a NEW
   badge; the SECOND WIND chip pops into H11. The auto-off variant: "Level 8! 2 attribute points to spend (C)" and the
   STATS "+2" badge. Nothing pauses; HP and Energy are not refilled.

   This file also hosts the in-run moment kit (BE.screens[14].kit) reused by screens 15, 16 and 27: world and flight FX
   canvases with deterministic particle systems (bursts, the pillar, rings, orbs), camera trauma shake, the Bayer
   dissolve, floating texts, icon flights with a mote trail, the hotbar "New" sparkle, bar and log helpers, and the
   In-view re-layout. Everything runs on the motion clock, so ?static=1 plays it in fixed steps and `at` freezes it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;

  /* ==================================================================================================================
     THE IN-RUN MOMENT KIT
     ================================================================================================================== */
  var KIT = {};
  var BAYER4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  KIT.bayer = function (x, y) { return (BAYER4[(y & 3) * 4 + (x & 3)] + 0.5) / 16; };
  KIT.rgb = function (hex) { hex = String(hex).replace('#', ''); return [parseInt(hex.substr(0, 2), 16), parseInt(hex.substr(2, 2), 16), parseInt(hex.substr(4, 2), 16)]; };
  KIT.cssVar = function (name, el) { return getComputedStyle(el || document.documentElement).getPropertyValue(name).trim(); };

  // the run view (BE.hud, shared with screen 5)
  KIT.hud = function (root, ctx, opts) {
    if (!BE.hud) { BE.reportError('screen ' + ctx.screen.num + ': js/hud.js is not loaded'); return null; }
    opts = opts || {};
    opts.size = ctx.W + 'x' + ctx.H;
    var hud = BE.hud.render(root, opts);
    ctx.hud = hud;
    return hud;
  };
  // a layer of the HUD root (DD numbering: 11 flights sit above the sidebar, under the windows)
  KIT.layer = function (hud, name, z) {
    var key = 'lu_layer_' + name;
    if (hud[key]) return hud[key];
    var el = BE.at(h('div.hud-layer.lu-layer'), 0, 0, hud.layout.W, hud.layout.H);
    el.style.zIndex = z;
    hud.root.appendChild(el);
    hud[key] = el;
    return el;
  };
  // the centre of an element in HUD coordinates
  KIT.centre = function (hud, el) { var r = BE.rectIn(el, hud.root); return { x: r.x + r.w / 2, y: r.y + r.h / 2, w: r.w, h: r.h, r: r }; };
  // world anchors of an entity: centre of its cell, the sprite's foot (texel 112 of 128) and its head
  KIT.anchor = function (hud, id) {
    var e = hud.entities[id], r = e ? e.rect : hud.cell(0, 0);
    return { x: r.x + 32, y: r.y + 32, foot: r.y + 56, head: r.y + 4, rect: r };
  };

  /* ---------------------------------------------------------------- FX canvases + systems (pure functions of t) */
  // KIT.fx(hud, 'world' | 'flight'): 'world' = layer 1 world overlays (map area, follows the camera shake);
  // 'flight' = layer 11 over the whole canvas (orbs and trails crossing onto the sidebar).
  KIT.fx = function (hud, where) {
    var key = 'lu_fx_' + where;
    if (hud[key]) return hud[key];
    var L = hud.layout, w = where === 'world' ? L.mapW : L.W;
    var c = document.createElement('canvas');
    c.width = w; c.height = L.H; c.className = 'lu-fx';
    BE.at(c, 0, 0, w, L.H);
    var host = where === 'world' ? hud.layers.overlays : KIT.layer(hud, 'flights', 15);
    host.appendChild(c);
    var g = c.getContext('2d');
    g.imageSmoothingEnabled = false;
    var fx = { canvas: c, g: g, systems: [], loop: null, scope: BE.scope };
    fx.add = function (sys) {
      sys.t0 = BE.clock.t + (sys.delay || 0);
      fx.systems.push(sys);
      if (!fx.loop) { fx.loop = BE.loop(frame, { scope: fx.scope }); frame(); }
      return sys;
    };
    function frame() {
      g.clearRect(0, 0, c.width, c.height);
      var now = BE.clock.t, alive = [];
      for (var i = 0; i < fx.systems.length; i++) {
        var s = fx.systems[i], t = now - s.t0;
        if (t > s.end) continue;
        alive.push(s);
        if (t >= 0) { try { s.draw(g, t); } catch (e) { BE.reportError(e.stack || e); } }
      }
      fx.systems = alive;
      g.globalAlpha = 1;
      if (!alive.length) { fx.loop = null; return false; }
      return true;
    }
    hud[key] = fx;
    return fx;
  };
  function px(g, x, y, s, col, a) { g.globalAlpha = a == null ? 1 : Math.max(0, Math.min(1, a)); g.fillStyle = col; g.fillRect(Math.round(x - s / 2), Math.round(y - s / 2), s, s); }
  KIT.px = px;

  // a burst of square particles (DD pixel_burst, ×2 canvas sizes): closed-form linear drag + gravity, optional floor
  // o: {x, y, n, angle (deg, -90 = up), spread (+-deg), speed [a, b], flat (y squash: a ground ring), drag, gravity,
  //     life [a, b], stagger, size [a, b], colors [...], floor, floorJ, jx, jy, delay, twinkle}
  KIT.burst = function (fx, o) {
    var ps = [], n = o.n || 12, spread = o.spread != null ? o.spread : 180, base = o.angle != null ? o.angle : -90;
    for (var i = 0; i < n; i++) {
      var a = (o.even ? base + 360 * i / n + BE.randRange(-6, 6) : base + BE.randRange(-spread, spread)) * Math.PI / 180;
      var sp = BE.randRange(o.speed[0], o.speed[1]), r0 = o.r0 || 0;
      ps.push({ x: o.x + Math.cos(a) * r0 + BE.randRange(-(o.jx || 0), o.jx || 0), y: o.y + Math.sin(a) * r0 * (o.flat || 1) + BE.randRange(-(o.jy || 0), o.jy || 0),
        vx: Math.cos(a) * sp, vy: Math.sin(a) * sp * (o.flat || 1), life: BE.randRange(o.life[0], o.life[1]),
        delay: BE.randRange(0, o.stagger || 0), size: BE.randInt(o.size[0], o.size[1]), color: BE.pick(o.colors),
        floor: o.floor != null ? o.floor + BE.randRange(0, o.floorJ || 0) : null, ph: BE.randRange(0, 6.28) });
    }
    var d = o.drag || 0, gy = o.gravity || 0, end = 0;
    ps.forEach(function (p) { end = Math.max(end, p.delay + p.life); });
    return fx.add({ delay: o.delay, end: end, draw: function (g, t) {
      for (var i = 0; i < ps.length; i++) {
        var p = ps[i], a = t - p.delay;
        if (a < 0 || a > p.life) continue;
        var x, y;
        if (d > 0) { var e = (1 - Math.exp(-d * a)) / d; x = p.x + p.vx * e; y = p.y + (p.vy + gy / d) * e - gy * a / d; }
        else { x = p.x + p.vx * a; y = p.y + p.vy * a + 0.5 * gy * a * a; }
        if (p.floor != null && y > p.floor) y = p.floor;
        var k = a / p.life, alpha = k < 0.55 ? 1 : 1 - (k - 0.55) / 0.45;
        if (o.twinkle) alpha *= 0.55 + 0.45 * Math.abs(Math.sin(a * 18 + p.ph));
        var s = o.shrink ? Math.max(1, Math.round(p.size * (1 - 0.6 * k))) : p.size;
        if (o.shadow) px(g, x + 1, y + 1, s, '#07060A', alpha * 0.6);   // a 1-px drop so pale motes read on pale ground
        px(g, x, y, s, p.color, alpha);
      }
    } });
  };

  // §16.7 level-up: a golden pillar of 40 particles over 0.8 s (a Bayer-dithered light column under them) and a 16-dot
  // ring (×4 sizes) spreading on the ground from the hero's foot
  KIT.pillar = function (fx, x, foot, o) {
    o = o || {};
    var cols = o.colors || ['#FFF3B8', '#FFE27A', '#F6C64A', '#F0CF7C', '#FFFFFF'];
    var ps = [];
    for (var i = 0; i < 40; i++) {
      var side = BE.randRange(-1, 1);
      ps.push({ x: x + side * 17, y: foot - BE.randRange(0, 12), vy: -BE.randRange(120, 250), life: BE.randRange(0.30, 0.48),
        delay: (i / 40) * 0.34 + BE.randRange(0, 0.03), size: BE.randInt(2, 4), color: BE.pick(cols), drift: -side * BE.randRange(4, 14), ph: BE.randRange(0, 6.28) });
    }
    var BW = 26, BH = 200;
    var beam = document.createElement('canvas'); beam.width = BW; beam.height = BH;
    var bg = beam.getContext('2d'), img = bg.createImageData(BW, BH), core = KIT.rgb('#FFF3B8'), edge = KIT.rgb('#F6C64A');
    var dots = 16;
    return fx.add({ delay: o.delay, end: 0.9, draw: function (g, t) {
      // the light column: up in 0.06 s, held, gone by 0.8 s; dithered, densest at its core and its foot
      var env = t < 0.06 ? t / 0.06 : t < 0.32 ? 1 : Math.max(0, 1 - (t - 0.32) / 0.48);
      if (env > 0) {
        var d = img.data, top = Math.round(BH * (1 - Math.min(1, t / 0.16)));
        for (var yy = 0; yy < BH; yy++) for (var xx = 0; xx < BW; xx++) {
          var o4 = (yy * BW + xx) * 4, dx = Math.abs(xx + 0.5 - BW / 2) / (BW / 2), vy = yy / BH;
          var dens = yy < top ? 0 : env * Math.pow(Math.max(0, 1 - dx), 0.8) * (0.25 + 0.75 * vy) * 0.95;
          if (dens > KIT.bayer(xx, yy)) { var c = dx < 0.3 ? core : edge; d[o4] = c[0]; d[o4 + 1] = c[1]; d[o4 + 2] = c[2]; d[o4 + 3] = dx < 0.3 ? 235 : 190; }
          else d[o4 + 3] = 0;
        }
        bg.putImageData(img, 0, 0);
        g.globalAlpha = 1;
        g.drawImage(beam, Math.round(x - BW / 2), Math.round(foot - BH + 4));
      }
      // the 40 particles
      for (var i = 0; i < ps.length; i++) {
        var p = ps[i], a = t - p.delay;
        if (a < 0 || a > p.life) continue;
        var k = a / p.life;
        px(g, p.x + p.drift * k + Math.sin(a * 14 + p.ph) * 1.2, p.y + p.vy * a - 40 * a * a, p.size, p.color, k < 0.6 ? 1 : 1 - (k - 0.6) / 0.4);
      }
      // the 16-dot ring on the ground (ellipse 0.45), 0.55 s
      if (t < 0.55) {
        var rk = BE.ease.outCubic(t / 0.55), R = 6 + 52 * rk, rot = 0.7 * t, al = rk < 0.55 ? 1 : 1 - (rk - 0.55) / 0.45;
        for (var j = 0; j < dots; j++) {
          var an = rot + j * Math.PI * 2 / dots;
          px(g, x + Math.cos(an) * R, foot + Math.sin(an) * R * 0.45, rk < 0.5 ? 4 : rk < 0.8 ? 3 : 2, j % 2 ? '#FFE27A' : '#FFF3B8', al);
        }
      }
    } });
  };

  // XP orbs: burst out of a kill, then home in on the XP bar (n orbs, 0.035 s apart). Returns the landing times.
  KIT.orbs = function (fx, from, to, o) {
    o = o || {};
    var n = o.n || 6, burst = o.burst || 0.14, fly = o.fly || 0.42, gap = o.gap || 0.035, col = o.color || '#B693FF';
    var ps = [], lands = [];
    for (var i = 0; i < n; i++) {
      var an = BE.randRange(-170, -10) * Math.PI / 180, r = BE.randRange(16, 30);
      var p = { bx: Math.cos(an) * r, by: Math.sin(an) * r, delay: i * gap, cx: BE.randRange(-40, 40), cy: BE.randRange(-90, -50) };
      ps.push(p); lands.push((o.delay || 0) + p.delay + burst + fly);
    }
    function pos(p, a) {
      if (a < burst) { var k = BE.ease.outQuad(a / burst); return { x: from.x + p.bx * k, y: from.y + p.by * k }; }
      var u = BE.ease.inQuad(Math.min(1, (a - burst) / fly)), sx = from.x + p.bx, sy = from.y + p.by;
      var mx = (sx + to.x) / 2 + p.cx, my = Math.min(sy, to.y) + p.cy;
      return { x: (1 - u) * (1 - u) * sx + 2 * (1 - u) * u * mx + u * u * to.x, y: (1 - u) * (1 - u) * sy + 2 * (1 - u) * u * my + u * u * to.y };
    }
    fx.add({ delay: o.delay, end: (n - 1) * gap + burst + fly, draw: function (g, t) {
      ps.forEach(function (p) {
        var a = t - p.delay; if (a < 0 || a > burst + fly) return;
        for (var j = 3; j >= 1; j--) { var q = pos(p, Math.max(0, a - j * 0.025)); px(g, q.x, q.y, 2, col, 0.25 * (4 - j)); }
        var c = pos(p, a);
        px(g, c.x, c.y, 4, col, 1); px(g, c.x, c.y, 2, '#FFFFFF', 1);
      });
    } });
    return lands;
  };

  /* ---------------------------------------------------------------- camera trauma (§16.4: DD values, ×2 canvas) */
  // trauma 0-1 decays 1.8 /s; offset = trauma² × 8 canvas px (Full), resampled every 1/30 s within 90° of the blow.
  // Interface motion Calm halves the maximum (Gentle), Off removes it (the Screen shake setting's stand-in).
  KIT.shake = function (hud, trauma, dirDeg) {
    if (BE.off()) return;
    var st = hud.lu_shake || (hud.lu_shake = { trauma: 0, loop: null, ox: 0, oy: 0, next: 0, dir: null });
    st.trauma = Math.min(1, st.trauma + trauma);
    st.dir = dirDeg != null ? dirDeg : null;
    if (st.loop) return;
    var cam = BE.body(hud.layers.cam), ov = BE.body(hud.layers.overlays);
    st.next = 0;
    st.loop = BE.loop(function (dt) {
      st.trauma = Math.max(0, st.trauma - 1.8 * dt);
      st.next -= dt;
      if (st.next <= 0) {
        st.next = 1 / 30;
        var amp = st.trauma * st.trauma * (BE.calm() ? 4 : 8);
        var a = (st.dir != null ? st.dir + BE.randRange(-90, 90) : BE.randRange(0, 360)) * Math.PI / 180, r = amp * BE.randRange(0.55, 1);
        st.ox = Math.round(Math.cos(a) * r); st.oy = Math.round(Math.sin(a) * r);
      }
      if (st.trauma <= 0) st.ox = st.oy = 0;
      cam.set('x', st.ox); cam.set('y', st.oy); ov.set('x', st.ox); ov.set('y', st.oy);
      if (st.trauma <= 0) { st.loop = null; return false; }
    });
  };

  /* ---------------------------------------------------------------- entity effects */
  // §16.4 death: a 0.30-s Bayer dissolve (2-texel cells) of the sprite on a canvas inside its art box (so it keeps the
  // squash and bob), the plate and shadow fading with it
  KIT.dissolve = function (ent, dur, done) {
    dur = dur || 0.30;
    var box = ent.sprite, img = box.querySelector('img');
    var c = document.createElement('canvas'); c.width = 128; c.height = 128; c.className = 'lu-dissolve';
    box.appendChild(c);
    var g = c.getContext('2d'); g.imageSmoothingEnabled = false;
    var level = 0;
    function draw() {
      g.globalCompositeOperation = 'source-over';
      g.clearRect(0, 0, 128, 128);
      if (img && img.complete && img.naturalWidth) g.drawImage(img, 0, 0, 128, 128);
      g.globalCompositeOperation = 'destination-out'; g.fillStyle = '#000';
      for (var y = 0; y < 64; y++) for (var x = 0; x < 64; x++) if (KIT.bayer(x, y) < level) g.fillRect(x * 2, y * 2, 2, 2);
      g.globalCompositeOperation = 'source-over';
    }
    if (img) { img.style.opacity = '0'; img.addEventListener('load', draw); }   // (BE.art owns the img's visibility)
    var ph = box.querySelector('.art-ph');
    draw();
    BE.tween({ from: 0, to: 1, dur: dur, update: function (v) { level = v; draw(); if (ph) ph.style.opacity = 1 - v; BE.body(ent.plate).set('opacity', 1 - v); },
      done: function () { ent.el.style.visibility = 'hidden'; if (done) done(); } });
  };
  // the kill / hit flash (0.06-0.08 s white, §16.4)
  KIT.flash = function (ent, secs) { ent.sprite.classList.add('hud-flash'); BE.after(secs || 0.06, function () { ent.sprite.classList.remove('hud-flash'); }); };
  // a lunge toward a target: out 0.06 s QUAD out, back 0.08 s QUAD in (§16.5: 44 world px = 22 canvas px)
  KIT.lunge = function (ent, dx, dy) {
    var b = BE.body(ent.sprite);
    BE.tween({ from: 0, to: 1, dur: 0.06, ease: BE.ease.outQuad, update: function (v) { b.set('x', dx * v); b.set('y', dy * v); } });
    BE.after(0.06, function () { BE.tween({ from: 1, to: 0, dur: 0.08, ease: BE.ease.inQuad, update: function (v) { b.set('x', dx * v); b.set('y', dy * v); } }); });
  };

  /* ---------------------------------------------------------------- floating texts, flights, sparkles */
  // DD floating text in the world overlays: hop kick (DD HOP), rise over `dur` CUBIC out, hold, fade (§16.4)
  KIT.floatText = function (hud, text, cls, cx, y, o) {
    o = o || {};
    var el = h('div.lu-float.' + cls.split(/\s+/).join('.'), { text: text });
    (o.layer || hud.layers.overlays).appendChild(el);
    var w = el.offsetWidth || 40;
    BE.at(el, Math.round(cx - w / 2), Math.round(y));
    var b = BE.body(el), rise = o.rise != null ? o.rise : 32, dur = o.dur || 0.60, hold = o.hold != null ? o.hold : 0.10, fade = o.fade || 0.25;
    b.spring('hop', 'y', BE.DD.HOP, { ui: false }).kick(-(o.hop || 300));
    BE.tween({ from: 0, to: 1, dur: dur, ease: BE.ease.outCubic, update: function (v) { b.set('y', -rise * v); } });
    if (fade > 0) BE.tween({ from: 1, to: 0, delay: dur + hold, dur: fade, update: function (v) { b.set('opacity', v); }, done: function () { el.remove(); } });
    return el;
  };
  // an icon flight (§16.6-16.7): pops on its source, flies to the target centre in `dur` (lifting `lift` canvas px), a
  // trail of motes in `color` behind it; onLand at the end. Interface motion Off: no flight (it lands at once).
  KIT.flyIcon = function (hud, icon, from, to, o) {
    o = o || {};
    var dur = o.dur || 0.45, lift = o.lift != null ? o.lift : 20, delay = o.delay || 0, popT = o.pop != null ? o.pop : 0.10;
    if (BE.off()) { BE.after(delay, function () { if (o.onLand) o.onLand(); }); return null; }
    var layer = KIT.layer(hud, 'flights', 15);
    icon.classList.add('lu-flyer');
    BE.at(icon, Math.round(from.x - 16), Math.round(from.y - 16), 32, 32);
    icon.style.visibility = 'hidden';
    layer.appendChild(icon);
    var b = BE.body(icon, { pivot: '50% 50%' }), s = b.spring('popS', 's', K.SLOT);
    function path(k) {
      var e = BE.ease.inOutQuad(Math.max(0, Math.min(1, k)));
      return { x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e - lift * Math.sin(Math.PI * Math.max(0, Math.min(1, k))) };
    }
    BE.after(delay, function () {
      icon.style.visibility = '';
      s.snap(0.4); s.setTarget(1, true);
      b.spring('popR', 'r', K.DEFAULT).kick(BE.sign() * 120);
    });
    BE.after(delay + popT, function () {
      BE.tween({ dur: dur, update: function (k) { var p = path(k); b.set('x', Math.round(p.x - from.x)); b.set('y', Math.round(p.y - from.y)); if (k > 0.75 && o.shrink) b.set('s', 1 - (1 - o.shrink) * (k - 0.75) / 0.25); },
        done: function () { icon.remove(); if (o.onLand) o.onLand(); } });
      if (o.trail) {
        var fx = KIT.fx(hud, 'flight'), col = o.trail;
        fx.add({ end: dur + 0.25, draw: function (g, t) {
          for (var j = 1; j <= 12; j++) {
            var k = t / dur - j * 0.026; if (k < 0 || k > 1) continue;
            var p = path(k), wob = Math.sin((k * 40) + j) * 5, a = (1 - j / 13) * (t < dur ? 1 : 1 - (t - dur) / 0.25), s = j < 4 ? 3 : 2;
            var mx = p.x + wob, my = p.y + (j % 2 ? 7 : -7);
            if (j % 4 === 2) {   // a little four-point twinkle in the trail
              px(g, mx + 1, my + 1, 1, '#07060A', a * 0.5);
              g.globalAlpha = a; g.fillStyle = '#FFF3B8'; g.fillRect(Math.round(mx) - 2, Math.round(my), 5, 1); g.fillRect(Math.round(mx), Math.round(my) - 2, 1, 5);
              continue;
            }
            px(g, mx + 1, my + 1, s, '#07060A', a * 0.5);
            px(g, mx, my, s, j % 3 === 0 ? '#FFFFFF' : j % 3 === 1 ? col : '#F2C14E', a);
          }
        } });
      }
    });
    return icon;
  };
  // DD's hotbar "New" state (§8.8, §16.7): the slot sparkles for `secs` (3 s): four-point stars twinkling around and
  // over the slot, plus the 3-px accent dot
  KIT.sparkle = function (slot, secs, o) {
    o = o || {};
    secs = secs || 3;
    var host = slot.parentNode, c = document.createElement('canvas');
    c.width = 60; c.height = 60; c.className = 'lu-sparkle';
    BE.at(c, slot.offsetLeft - 10, slot.offsetTop - 10, 60, 60);
    host.appendChild(c);
    // the accent dot (bottom-left on hotbar slots, whose top-right holds the cost chip)
    var dot = h('span.slot-new' + (slot.classList.contains('HotbarSlot') ? '.lu-new-hb' : '')); slot.appendChild(dot);
    var g = c.getContext('2d');
    var stars = [[7, 8, 0.00], [51, 12, 0.22], [12, 49, 0.40], [48, 47, 0.12], [30, 5, 0.31], [54, 31, 0.50], [6, 30, 0.07], [31, 54, 0.27]];
    function star(x, y, r, a) {
      if (r < 0.5) return;
      g.globalAlpha = a * 0.6; g.fillStyle = '#07060A';
      g.fillRect(x - r + 1, y + 1, 2 * r + 1, 1); g.fillRect(x + 1, y - r + 1, 1, 2 * r + 1);
      g.globalAlpha = a;
      g.fillStyle = '#F2C14E'; g.fillRect(x - r, y, 2 * r + 1, 1); g.fillRect(x, y - r, 1, 2 * r + 1);
      if (r >= 2) { g.fillStyle = '#FFF3B8'; g.fillRect(x - 1, y, 3, 1); g.fillRect(x, y - 1, 1, 3); }
      g.fillStyle = '#FFFFFF'; g.fillRect(x, y, 1, 1);
    }
    var t0 = BE.clock.t;
    function draw() {
      var t = BE.clock.t - t0;
      g.clearRect(0, 0, 60, 60);
      if (t >= secs) return false;
      var fade = t > secs - 0.4 ? (secs - t) / 0.4 : 1;
      // the landing flash (white frame, 0.25 s), then the accent frame breathing (0.7 s) inside the slot's border
      var fl = t < 0.25 ? 1 - t / 0.25 : 0, br = 0.45 + 0.4 * (0.5 + 0.5 * Math.cos(2 * Math.PI * t / 0.7));
      g.globalAlpha = fade * Math.max(br, fl);
      g.fillStyle = fl > 0.5 ? '#FFFFFF' : '#F2C14E';
      g.fillRect(11, 11, 38, 2); g.fillRect(11, 47, 38, 2); g.fillRect(11, 13, 2, 34); g.fillRect(47, 13, 2, 34);
      stars.forEach(function (s) {
        var k = ((t + s[2] * 1.4) % 0.7) / 0.7, r = Math.round(4 * Math.sin(Math.PI * k));
        star(s[0], s[1], r, fade);
      });
      g.globalAlpha = 1;
      return true;
    }
    draw();
    BE.loop(function () { if (draw() === false) { c.remove(); dot.remove(); return false; } }, o.scope ? { scope: o.scope } : null);
    return c;
  };

  /* ---------------------------------------------------------------- HUD rows */
  // set a bar: v (0..1), text (the right text, else the centre text), fill colour override (null restores)
  KIT.bar = function (bar, o) {
    var fill = bar.querySelector('.fill');
    if (o.v != null && fill) { fill.style.display = o.v > 0 ? '' : 'none'; fill.style.setProperty('--v', Math.max(0, Math.min(1, o.v))); }
    if (o.text != null) { var t = bar.querySelector('.text.right') || bar.querySelector('.text'); if (t) t.textContent = o.text; }
    if (o.fill !== undefined) { if (o.fill) bar.style.setProperty('--fill', o.fill); else bar.style.removeProperty('--fill'); }
  };
  // grow a bar's value and max over `dur` (§16.7: 0.20 s); fmt(value, max) -> text
  KIT.growBar = function (bar, from, to, dur, fmt) {
    BE.tween({ dur: dur || 0.2, ease: BE.ease.outQuad, update: function (k) {
      var v = from[0] + (to[0] - from[0]) * k, m = from[1] + (to[1] - from[1]) * k;
      KIT.bar(bar, { v: v / m, text: fmt(k < 1 ? Math.round(v) : to[0], k < 1 ? Math.round(m) : to[1]) });
    } });
  };
  // the level row "Warden · Level 8": flash 0.4 s + a 3-px hop (DD HOP)
  KIT.levelRow = function (hud, level) {
    var row = hud.rows.H3, span = row.querySelector('.XpLabel') || row.lastChild;
    span.textContent = 'Level ' + level;
    var xp = KIT.rgb(KIT.cssVar('--xp') || '#B693FF');
    BE.tween({ dur: 0.4, update: function (k) {
      var w = k < 0.5 ? 1 : 1 - (k - 0.5) / 0.5;   // white, then back to `xp`
      span.style.color = 'rgb(' + xp.map(function (c) { return Math.round(c + (255 - c) * w); }).join(',') + ')';
    }, done: function () { span.style.color = ''; } });
    if (!BE.off()) BE.body(row).spring('hop', 'y', BE.DD.HOP).kick(-220);
  };
  // a command-button badge (H17: BAG "FULL", STATS "+2", SKILL "NEW", QUEST "?") popping in (S10 content pop)
  KIT.badge = function (hud, label, text, cls) {
    var b = hud.commands[label]; if (!b) return null;
    var old = b.querySelector('.hud-cmd-badge'); if (old) old.remove();
    var el = h('span.' + cls + '.hud-cmd-badge', { text: text });
    b.appendChild(el);
    if (!BE.off()) { var s = BE.body(el, { pivot: '50% 50%' }).spring('popS', 's', K.SLOT); s.snap(0.2); s.setTarget(1, true); }
    return el;
  };
  // a condition chip popping into H11 (newest first)
  KIT.condChip = function (hud, text, id) {
    var ch = U.chip(text, { kind: 'condition', id: id });
    ch.rig = BE.hover.small(ch, { content: 'span' });
    hud.rows.H11.insertBefore(ch, hud.rows.H11.firstChild);
    KIT.fitChips(hud.rows.H11, 224);
    if (!BE.off()) { var s = BE.body(ch, { pivot: '0% 50%' }).spring('popS', 's', K.SLOT); s.snap(0.4); s.setTarget(1, true); }
    return ch;
  };
  // H11 holds what fits in 224 px, newest first, then "+N" (§15.2)
  KIT.fitChips = function (row, maxW) {
    var old = row.querySelector('.lu-more'); if (old) old.remove();
    var chips = Array.prototype.slice.call(row.children), gap = 4, i, total = 0, fit = chips.length;
    chips.forEach(function (c) { c.style.display = ''; });
    var widths = chips.map(function (c) { return c.offsetWidth; });
    for (i = 0; i < chips.length; i++) { total += widths[i] + (i ? gap : 0); if (total > maxW) { fit = i; break; } }
    if (fit >= chips.length) return;
    var more = U.chip('+1', { kind: 'condition' }); more.classList.add('lu-more'); row.appendChild(more);
    var mw = more.offsetWidth;
    total = 0; fit = 0;
    for (i = 0; i < chips.length; i++) { var w = widths[i] + (i ? gap : 0); if (total + w + gap + mw > maxW) break; total += w; fit++; }
    more.firstChild.textContent = '+' + (chips.length - fit);
    chips.forEach(function (c, k) { if (k >= fit) c.style.display = 'none'; });
  };
  // log: a new round dims the earlier lines (DD 4.14: older rounds at 65 %)
  KIT.newRound = function (hud) { BE.$$('.hud-log-line', hud.logBody).forEach(function (l) { l.classList.add('old'); }); };
  KIT.log = function (hud, text, tone, cls) {
    var el = hud.addLog({ t: text, tone: tone });
    if (cls) { el.className = 'hud-log-line ' + cls; }
    return el;
  };
  // a toast that leaves after its DD time (live only: the screenshot keeps it)
  KIT.toast = function (hud, ctx, text, kind, life) {
    var el = hud.toast(text, { kind: kind });
    if (!ctx.static && life) BE.after(life, function () { M.toastOut(el, function () { el.remove(); }); });
    return el;
  };
  // In-view (H15) re-layout after a row left or came back (rows with .lu-gone are hidden): rows slide on SNAP, the
  // header counts, the log (H16) takes the rest (§15.2: y = In-view bottom + 4)
  KIT.ivRelayout = function (hud, animate) {
    var iv = hud.rows.H15; if (!iv) return;
    var head = iv.querySelector('.hud-iv-head');
    if (iv._luTotal == null) iv._luTotal = parseInt(head.textContent.replace(/\D+/g, ''), 10) || 0;
    var all = BE.$$('.hud-iv-row', iv), gone = all.filter(function (r) { return r.classList.contains('lu-gone'); }).length;
    var total = iv._luTotal - gone;
    // a capped list (2 rows at 800 × 450) keeps its "+N more · Tab" row counting the hidden ones
    var more = iv.querySelector('.hud-iv-more'), shown = all.filter(function (r) { return !r.classList.contains('lu-gone') && r.getAttribute('data-ent'); }).length;
    if (more) more.textContent = '+' + Math.max(0, total - shown) + ' more · Tab';
    var rows = all.filter(function (r) { return !r.classList.contains('lu-gone'); });
    rows.forEach(function (row, k) {
      var top = 13 + 16 * k, old = parseInt(row.style.top, 10);
      row.style.top = top + 'px';
      if (animate && !isNaN(old) && old !== top && !BE.off()) BE.body(row).spring('ivY', 'y', BE.DD.SNAP).snap(old - top).setTarget(0, true);
    });
    head.textContent = 'IN VIEW ' + total;
    var hh = 13 + 16 * rows.length; iv.style.height = hh + 'px';
    var log = hud.rows.H16; if (!log) return;
    var y = parseInt(iv.style.top, 10) + hh + 4, lh = hud.layout.H - 42 - y;
    log.style.top = y + 'px'; log.style.height = lh + 'px';
    var win = log.querySelector('.hud-log-win'), lines = Math.floor((lh - 6) / 15);
    if (win) { win.style.top = (lh - 3 - lines * 15) + 'px'; win.style.height = (lines * 15) + 'px'; }
  };
  KIT.ivRow = function (hud, id) { return hud.rows.H15 ? hud.rows.H15.querySelector('.hud-iv-row[data-ent="' + id + '"]') : null; };
  // the minimap base canvas (§14.6: 3 px per cell, 13 west/north of the hero) and a cell's top-left pixel
  KIT.mmCanvas = function (hud) { return hud.minimap ? hud.minimap.querySelector('canvas') : null; };
  KIT.mmP = function (i, j) { return [(i + 13) * 3, (j + 13) * 3]; };
  // the map area's free-rect centre
  KIT.free = function (hud) { var F = hud.layout.free; return { x: F.x + F.w / 2, y: F.y + F.h / 2, F: F }; };
  // centre a banner's lines vertically (2-line banners in the 90-px DD floor banner)
  KIT.banner = function (hud, lines, hold) {
    var el = hud.banner(lines, { hold: hold });
    el.classList.add('lu-banner');
    return el;
  };

  /* ==================================================================================================================
     SCREEN 14
     ================================================================================================================== */
  var W8 = D.characters.warden;
  // scenario A, a few rounds later: the Ogre Brute at 14 HP, XP 63/75 (illustrative), the kill worth 14 XP as granted
  // (a Strong L8 kill in R2: 18 × 0.8, §6.6)
  var PRE = { xp: 63, xpNext: 75, gain: 14, xpAfter: 2, xpNextAfter: D.xpToNext[8] };
  // the moment's turn: a few rounds after turn 412 (illustrative), so the sidebar never claims turn 412's XP 45/75
  var TURN = 421;
  // a stunned Ogre skips its next turn (§5 Shield Bash), so its Slam comes after the Charge round, not the Bash round
  var LOG = [
    { t: 'You stop: an Ogre Brute comes into view.', old: true },
    { t: 'The Ogre Brute notices you!', tone: 'warn', old: true },
    { t: 'Your Shield Bash hits the Ogre Brute for 22. (Stunned ×1)', old: true },
    { t: 'Your Charge hits the Ogre Brute for 44.', old: true },
    { t: 'The Ogre Brute\'s Slam hits you for 9.', tone: 'hurt' }
  ];

  function build(variant) {
    return function (root, ctx) {
      root.classList.add('lu-screen');
      var hud = KIT.hud(root, ctx, { scenario: 'A', turn: TURN, toasts: [], log: LOG.map(function (l) { return { t: l.t, tone: l.tone, old: l.old }; }) });
      if (!hud) return;
      var R = hud.rows;
      KIT.bar(R.H10, { v: PRE.xp / PRE.xpNext, text: 'XP ' + PRE.xp + '/' + PRE.xpNext });
      // the Ogre Brute at 14/206 HP: its world HP bar (§16.4: 60 × 6 at (2, 54)) and its In-view mini bar
      var og = hud.entities.ogre_brute, ogHp = 14, ogMax = 206;
      if (og) {
        var wb = BE.at(h('div.hud-whp', h('div.fill', { style: { width: Math.max(1, Math.round(58 * ogHp / ogMax)) + 'px' } })), og.rect.x + 2, og.rect.y + 54, 60, 6);
        hud.layers.overlays.appendChild(wb);
        og.hpBar = wb;
        var ivr = KIT.ivRow(hud, 'ogre_brute'), mb = ivr && ivr.querySelector('.bar.mini');
        if (mb) KIT.bar(mb, { v: ogHp / ogMax });
      }
      KIT.fx(hud, 'world'); KIT.fx(hud, 'flight');
      ctx.parts = { hud: hud, variant: variant };
    };
  }

  // the timeline (t from the state's entrance): the kill, then Level 8 at L
  var T = { lunge: 0.25, hit: 0.31, death: 0.41, orbs: 0.56 };
  T.L = T.orbs + 0.14 + 0.42;   // the first orb lands: 1.12 s

  function enter(ctx) {
    var p = ctx.parts; if (!p || !p.hud) return;
    var hud = p.hud, auto = !p.variant.manual, R = hud.rows;
    var world = KIT.fx(hud, 'world'), flight = KIT.fx(hud, 'flight');
    var hero = hud.entities.hero, og = hud.entities.ogre_brute;
    var H = KIT.anchor(hud, 'hero'), O = KIT.anchor(hud, 'ogre_brute');
    var at = function (t, fn) { return ctx.after(t, fn); };

    /* ---- the kill (§16.4, §16.5) ---- */
    if (og && hero) {
      at(T.lunge, function () { KIT.lunge(hero, 22, 0); });
      at(T.hit, function () {
        KIT.flash(og, 0.06);
        BE.body(og.sprite).spring('sq', 'sx', K.SQUASH, { ui: false }).kick(-40);
        KIT.floatText(hud, '22', 'lu-num lu-el-slashing outline', O.x, O.rect.y - 6, { rise: 32, dur: 0.6, hop: 300 });
        KIT.shake(hud, 0.30, 0);
        KIT.newRound(hud);
        KIT.log(hud, 'You hit the Ogre Brute for 22.');
        if (og.hpBar) og.hpBar.firstChild.style.width = '0px';
      });
      at(T.death, function () {
        KIT.dissolve(og, 0.30);
        if (og.hpBar) BE.tween({ from: 1, to: 0, dur: 0.15, update: function (v) { og.hpBar.style.opacity = v; } });
        // DD family burst (brute: blood and hide), 18 particles, ×2 canvas speeds, a floor at the cell's foot
        KIT.burst(world, { x: O.x, y: O.rect.y + 34, n: 18, angle: -90, spread: 80, speed: [110, 280], gravity: 1400, life: [0.45, 0.8],
          size: [2, 4], colors: ['#A3262A', '#6E1414', '#C0392B', '#7C9A3E', '#4E6A2A', '#5B4A3A'], floor: O.foot - 4, floorJ: 10, stagger: 0.04 });
        KIT.log(hud, 'You slay the Ogre Brute. (+' + PRE.gain + ' XP)');
        // the Ogre leaves the In-view list, its threat leaves the HP bar, its minimap dot goes
        var row = KIT.ivRow(hud, 'ogre_brute');
        if (row) BE.tween({ from: 1, to: 0, dur: 0.15, update: function (v) { row.style.opacity = v; }, done: function () { row.classList.add('lu-gone'); row.style.display = 'none'; KIT.ivRelayout(hud, true); } });
        var thr = R.H7.querySelector('.threat'), tn = R.H7.querySelector('.hud-threat-n');
        [thr, tn].forEach(function (el) { if (el) BE.tween({ from: 1, to: 0, dur: 0.2, update: function (v) { el.style.opacity = v; }, done: function () { el.remove(); } }); });
        var mm = KIT.mmCanvas(hud);
        if (mm) { var g = mm.getContext('2d'), q = KIT.mmP(1, 0); g.fillStyle = '#857762'; g.fillRect(q[0], q[1], 3, 3); }
      });
      at(T.orbs, function () {
        KIT.floatText(hud, '+' + PRE.gain + ' XP', 'lu-num lu-xp outline', O.x + 18, O.rect.y + 2, { rise: 32, dur: 0.6, hop: 150 });
        var xb = KIT.centre(hud, R.H10);
        KIT.orbs(flight, { x: O.x, y: O.y + 4 }, { x: xb.r.x + 2 + (xb.r.w - 4) * (PRE.xp / PRE.xpNext), y: xb.y }, { n: 6 });
      });
    }

    /* ---- Level 8 (§16.7, §6.7) ---- */
    var L = T.L;
    at(L, function () {
      KIT.pillar(world, H.x, H.foot);
      KIT.floatText(hud, 'Level 8!', 'lu-levelup outline', H.x, H.head - 40, { rise: 48, dur: 1.4, hold: 0.10, fade: 0.25, hop: 300 });
      // the XP bar fills to 100 % (0.30 s)
      BE.tween({ dur: 0.30, ease: BE.ease.outQuad, update: function (k) {
        var v = PRE.xp + (PRE.xpNext - PRE.xp) * k;
        KIT.bar(R.H10, { v: v / PRE.xpNext, text: 'XP ' + Math.round(v) + '/' + PRE.xpNext });
      } });
    });
    // flashes white twice (2 × 0.10 s), then drops to the new progress
    at(L + 0.30, function () { KIT.bar(R.H10, { fill: '#FFFFFF' }); });
    at(L + 0.40, function () { KIT.bar(R.H10, { fill: null }); });
    at(L + 0.45, function () { KIT.bar(R.H10, { fill: '#FFFFFF' }); });
    at(L + 0.55, function () {
      KIT.bar(R.H10, { fill: null, v: 0, text: 'XP 0/' + PRE.xpNextAfter });
      BE.tween({ dur: 0.12, ease: BE.ease.outQuad, update: function (k) { KIT.bar(R.H10, { v: (PRE.xpAfter * k) / PRE.xpNextAfter, text: 'XP ' + Math.round(PRE.xpAfter * k) + '/' + PRE.xpNextAfter }); } });
    });
    at(L + 0.30, function () {
      KIT.levelRow(hud, 8);
      // growth (§6.7): Warden +2.5 HP and +0.5 Energy a level; auto-assigned DEX +1 (no HP) and STR +1 (+1 HP; §6.8: L8 = DEX STR) heal their
      // own increase: HP 71/108 -> 74.5/111.5 (shown 75/112, §5.6's L8 111.5); auto off: 73.5/110.5 (74/111). Energy 9/18 -> 9.5/18.5 (10/19).
      var hp = auto ? [75, 112] : [74, 111];
      KIT.growBar(R.H7, [71, 108], hp, 0.2, function (v, m) { return v + '/' + m; });
      KIT.growBar(R.H8, [9, 18], [10, 19], 0.2, function (v, m) { return v + '/' + m; });
      if (auto) KIT.toast(hud, ctx, 'Level 8! (Dexterity +1, Strength +1)', 'success', 2.5);
      else {
        KIT.toast(hud, ctx, 'Level 8! 2 attribute points to spend (C)', 'success', 2.5);
        KIT.badge(hud, 'STATS', '+2', 'CountBadge');
      }
      KIT.newRound(hud);
      KIT.log(hud, auto ? 'You reach level 8. (Dexterity +1, Strength +1) You learned Second Wind!' : 'You reach level 8. You learned Second Wind!', null, 'XpLabel');
    });

    /* ---- the level-8 passive, Second Wind (§8.7, §16.7): 0.4 s later ---- */
    var S = L + 0.70;
    at(S, function () {
      KIT.toast(hud, ctx, 'You learned Second Wind!', 'success', 3.5);
      var school = D.schools.martial;
      KIT.burst(world, { x: H.x, y: H.y - 2, n: 24, even: true, angle: 0, r0: 10, speed: [150, 260], drag: 4.5, gravity: -50, life: [0.40, 0.60],
        size: [2, 4], colors: [school, '#E8E3DA', '#FFFFFF', school], twinkle: true, shadow: true });
      KIT.condChip(hud, 'SECOND WIND', 'second-wind');
      var icon = BE.abilityIcon('second_wind');
      var sk = KIT.centre(hud, hud.commands.SKILL);
      KIT.flyIcon(hud, icon, { x: H.x, y: H.y - 6 }, { x: sk.x, y: sk.y - 2 }, { dur: 0.45, lift: 20, delay: 0, pop: 0.08, shrink: 0.6, trail: school,
        onLand: function () { M.knock(hud.commands.SKILL, 2, 0, 1); KIT.badge(hud, 'SKILL', 'NEW', 'BadgeNew'); } });
    });
  }

  var FRAMES = 'The moment, frozen for the strip (R replays the whole moment): ';
  var MOMENT = 'Scenario A a few rounds on (turn 421, XP 63/75 and the Ogre Brute at 14 HP, illustrative):the kill (lunge, kill flash, DH hit squash, "22", the 0.30-s Bayer dissolve with a family burst, "+14 XP" and 6 orbs into the XP bar), then Level 8 (§16.7): the 40-particle golden pillar with its 16-dot ring, "Level 8!" rising 48 px over 1.4 s, the XP bar filling to 100 % in 0.30 s, two white flashes and the drop to 2/80, the level row\'s 0.4-s flash and 3-px hop, HP 71/108 → 75/112 and Energy 9/18 → 10/19 growing in 0.20 s (no refill), the toast and the §8.7 log line; 0.4 s later Second Wind (level 8): its toast, 24 martial motes, the icon flying to SKILL (knock 2 px, NEW badge) and the SECOND WIND chip in H11.';
  BE.screen({
    num: 14, slug: 'level_up', title: 'Level-up moment', arrive: 'none', live: 'live',
    kit: KIT,
    states: [
      { id: 'live', label: 'The moment, live (R replays)', caption: MOMENT + ' The screenshot is its settled end (toasts kept).', build: build({}), enter: enter },
      { id: 'strip1', label: 'Strip 1/3: pillar and "Level 8!"', at: T.L + 0.22,
        caption: FRAMES + 'frame 1 at L + 0.22 s: the golden pillar (40 particles over 0.8 s, the dithered light column), the 16-dot ring spreading on the ground, "Level 8!" (Jersey 37, xp) hopping in and rising 48 px over 1.4 s; the XP bar filling toward 100 %. ' + MOMENT,
        build: build({}), enter: enter },
      { id: 'strip2', label: 'Strip 2/3: the XP flash', at: T.L + 0.33,
        caption: FRAMES + 'frame 2 at L + 0.33 s: the full XP bar flashing white (the first of two 0.10-s flashes), the level row reading "Level 8" in its 0.4-s flash and 3-px hop, HP and Energy growing by the growth (0.20 s), the toast rising 6 px (BACK out). ' + MOMENT,
        build: build({}), enter: enter },
      { id: 'strip3', label: 'Strip 3/3: toast and log', at: T.L + 1.30,
        caption: FRAMES + 'frame 3 at L + 1.30 s: the toasts "Level 8! (Dexterity +1, Strength +1)" (success, 2.5 s) and "You learned Second Wind!" (3.5 s), the log line "You reach level 8. (Dexterity +1, Strength +1) You learned Second Wind!" in the progress tone, XP 2/80, Warden · Level 8, HP 75/112, the SECOND WIND chip, SKILL\'s NEW badge after the icon flight, "Level 8!" near the top of its rise. ' + MOMENT,
        build: build({}), enter: enter },
      { id: 'auto_off', label: 'Auto-assign off: STATS "+2"',
        caption: 'The same moment with Auto-assign off (§6.7, §6.8): the toast "Level 8! 2 attribute points to spend (C)", the "+2" badge springing onto the STATS button (H17), the log "You reach level 8. You learned Second Wind!"; only the growth applies (HP 71/108 → 73.5/110.5, shown 74/111; Energy 10/19). The Stats tab\'s [+] buttons pulse once when it opens. Settled end (toasts kept); R replays the moment.',
        build: build({ manual: true }), enter: enter }
    ]
  });
})();
