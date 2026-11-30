/* =====================================================================================================================
   Boss Extermination mockups: menu backdrops.
   BE.backdrops.camp: the Main Menu's night diorama of the Hunter's Camp (§2 S2, §17.6, §16.12), built from game tiles
   (heartland meadow ground, sea, camp tent and crates, trees, rocks, bushes), the campfire with code flames, embers and
   DD-style Bayer-banded light (UI_DESIGN 31.6), the last hunted boss as a dim breathing silhouette on the horizon
   (alpha 0.25 <-> 0.40 over 4 s), stars, a slow camera drift, and DD's veil behind the button column.
   Missing terrain tiles draw quiet procedural stand-ins; missing props draw labelled dashed placeholders.
   Used by every menu-scene state ({backdrop: 'camp'} or {backdrop: {id: 'camp', dim: 0.35, boss: 'pyraxis'}}).
   SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h;
  BE.backdrops = BE.backdrops || {};

  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function bayer(x, y) { return (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16; }
  function canvas(w, h2, cls) { var c = h('canvas.' + (cls || 'bd'), { width: w, height: h2 }); return c; }
  function hex(c) { c = c.replace('#', ''); return [parseInt(c.substr(0, 2), 16), parseInt(c.substr(2, 2), 16), parseInt(c.substr(4, 2), 16)]; }

  // procedural stand-ins (128 x 128 texels) for missing ground tiles: quiet grass with seeded specks
  function grassTile(seed) {
    var rnd = BE.rng(seed), c = document.createElement('canvas'); c.width = 128; c.height = 128;
    var g = c.getContext('2d');
    g.fillStyle = '#5B7634'; g.fillRect(0, 0, 128, 128);
    var cols = ['#6F8A3E', '#4E6634', '#668238', '#53702F', '#7A9447'];
    for (var i = 0; i < 520; i++) { g.fillStyle = cols[Math.floor(rnd() * cols.length)]; var x = Math.floor(rnd() * 64) * 2, y = Math.floor(rnd() * 64) * 2; g.fillRect(x, y, 2, rnd() < 0.5 ? 2 : 4); }
    for (var j = 0; j < 7; j++) { g.fillStyle = rnd() < 0.5 ? '#C9B85A' : '#B07A9A'; g.fillRect(Math.floor(rnd() * 62) * 2, Math.floor(rnd() * 62) * 2, 2, 2); }
    return c;
  }
  function seaTile(seed) {
    var rnd = BE.rng(seed), c = document.createElement('canvas'); c.width = 128; c.height = 128;
    var g = c.getContext('2d');
    g.fillStyle = '#20406A'; g.fillRect(0, 0, 128, 128);
    for (var i = 0; i < 40; i++) { g.fillStyle = rnd() < 0.6 ? '#1A3558' : '#2B5080'; var x = Math.floor(rnd() * 56) * 2, y = Math.floor(rnd() * 64) * 2; g.fillRect(x, y, 8 + Math.floor(rnd() * 8) * 2, 2); }
    return c;
  }
  function standIn(kind, seed) {
    var rnd = BE.rng(seed), c = document.createElement('canvas'); c.width = 128; c.height = 128;
    var g = c.getContext('2d');
    function blob(cx, cy, r, col, dens) { for (var y = -r; y <= r; y += 2) for (var x = -r; x <= r; x += 2) { var d = Math.sqrt(x * x + y * y * 1.1); if (d <= r && (d < r - 6 || rnd() < (dens || 0.7))) { g.fillStyle = col; g.fillRect(cx + x, cy + y, 2, 2); } } }
    g.fillStyle = 'rgba(0,0,0,0.5)';
    for (var sx = -24; sx <= 24; sx += 2) for (var sy = -4; sy <= 4; sy += 2) if ((sx * sx) / 576 + (sy * sy) / 16 <= 1 && ((sx + sy) / 2) % 2 === 0) g.fillRect(64 + sx, 118 + sy, 2, 2);
    if (kind === 'tree') { g.fillStyle = '#3A2A1C'; g.fillRect(58, 78, 12, 40); blob(64, 54, 34, '#2F4A25', 0.8); blob(56, 44, 20, '#3E5A2B', 0.7); blob(72, 60, 16, '#26401F', 0.7); }
    else if (kind === 'rock') { blob(64, 98, 22, '#6A6758', 0.9); blob(58, 92, 12, '#7E7B69', 0.8); }
    else if (kind === 'bush') { blob(64, 102, 18, '#46682F', 0.8); blob(56, 98, 10, '#58783A', 0.7); }
    return c;
  }

  BE.backdrops.camp = function (host, ctx, opts) {
    opts = opts || {};
    var W = BE.stage.W, H = BE.stage.H, PAD = 8, VW = W + 2 * PAD, VH = H + 2 * PAD;
    var bossId = opts.boss || (BE.data.mainMenu && BE.data.mainMenu.lastHunted) || 'glacius';
    var boss = BE.data.bosses[bossId] || BE.data.bosses.glacius;
    var sx = W / 960, sy = H / 540;   // the composition follows the canvas
    var root = h('div.bd-camp', { style: { position: 'absolute', inset: '0', overflow: 'hidden', background: '#0C0B10' } });
    var world = h('div.bd-world', { style: { position: 'absolute', left: -PAD + 'px', top: -PAD + 'px', width: VW + 'px', height: VH + 'px', isolation: 'isolate' } });
    root.appendChild(world);
    function layerCanvas(scale, extra) {
      var c = canvas(VW * scale, VH * scale);
      c.style.cssText = 'position:absolute;left:0;top:0;width:' + VW + 'px;height:' + VH + 'px;image-rendering:pixelated;' + (extra || '');
      world.appendChild(c);
      return c;
    }
    var far = layerCanvas(2), near = layerCanvas(2);
    var lights = [0, 1, 2].map(function () { return layerCanvas(1, 'mix-blend-mode:multiply;display:none;'); });
    var glow = layerCanvas(1, 'mix-blend-mode:screen;');
    var bossC = layerCanvas(2), stars = layerCanvas(1), fire = layerCanvas(1);
    var veil = canvas(W, H); veil.style.cssText = 'position:absolute;left:0;top:0;width:' + W + 'px;height:' + H + 'px;image-rendering:pixelated;';
    root.appendChild(veil);
    var dimEl = h('div', { style: { position: 'absolute', inset: '0', background: '#0C0B10', opacity: opts.dim || 0 } });
    root.appendChild(dimEl);
    host.appendChild(root);

    // ---- composition (view coords; canvases are offset by PAD) ----
    function X(v) { return Math.round(v * sx); } function Y(v) { return Math.round(v * sy); }
    var fireAt = { x: X(616), y: Y(356) };
    function coastY(x) { return Y(186) + Math.round(7 * Math.sin(x / 53) + 4 * Math.sin(x / 23 + 1)); }
    var props = [
      { id: 'terrain:camp_tent', x: X(452), y: Y(238), label: 'camp tent' },
      { id: 'terrain:camp_crates', x: X(704), y: Y(250), label: 'camp crates' },
      { id: 'npc:trader', x: X(764), y: Y(300), label: 'trader' },
      { id: 'prop:campfire', x: fireAt.x - 32, y: fireAt.y - 44, label: 'campfire' },
      { id: 'prop:fountain_ready', x: X(380), y: Y(404), label: 'fountain' }
    ];
    var obstacles = [
      { k: 'tree', x: X(-6), y: Y(196) }, { k: 'tree', x: X(52), y: Y(232) }, { k: 'tree', x: X(-14), y: Y(320) },
      { k: 'tree', x: X(842), y: Y(188) }, { k: 'tree', x: X(900), y: Y(250) }, { k: 'tree', x: X(880), y: Y(392) },
      { k: 'tree', x: X(820), y: Y(470) }, { k: 'tree', x: X(230), y: Y(486) }, { k: 'tree', x: X(120), y: Y(470) },
      { k: 'rock', x: X(526), y: Y(434) }, { k: 'rock', x: X(300), y: Y(214) }, { k: 'rock', x: X(940), y: Y(330) },
      { k: 'bush', x: X(372), y: Y(250) }, { k: 'bush', x: X(664), y: Y(450) }, { k: 'bush', x: X(452), y: Y(332) },
      { k: 'bush', x: X(780), y: Y(400) }, { k: 'bush', x: X(196), y: Y(300) }
    ];

    // ---- far: the night sea (tile or stand-in) under a dithered sky ----
    function drawFar(seaImg) {
      var g = far.getContext('2d'); g.imageSmoothingEnabled = false;
      var tile = seaImg || seaTile(7);
      for (var ty = 0; ty < VH * 2; ty += 128) for (var tx = 0; tx < VW * 2; tx += 128) g.drawImage(tile, tx, ty, 128, 128);
      // night: darken the sea (pre-lit; the light layer then multiplies it as well)
      g.fillStyle = 'rgba(12,11,16,0.35)'; g.fillRect(0, 0, VW * 2, VH * 2);
      // the sky: void fading into the sea toward the horizon, in Bayer-dithered 2x2-device steps
      var hz = Y(118) + PAD;
      for (var y = 0; y < hz + PAD; y++) for (var x = 0; x < VW; x++) {
        var k = 1 - y / (hz + PAD);
        if (k > bayer(x, y)) { g.fillStyle = '#0C0B10'; g.fillRect(x * 2, y * 2, 2, 2); }
        else if (k * 1.6 > bayer(x, y)) { g.fillStyle = '#13182A'; g.fillRect(x * 2, y * 2, 2, 2); }
      }
    }
    // ---- near: the island (ground tiles under a waving coast), obstacles, props ----
    var tiles = { a: null, b: null, tent: null }, pending = 0;
    function drawNear(groundA, groundB, propImgs, obsImgs) {
      var g = near.getContext('2d'); g.imageSmoothingEnabled = false;
      g.clearRect(0, 0, VW * 2, VH * 2);
      var ga = groundA || grassTile(11), gb = groundB || grassTile(23);
      for (var ty = 0; ty < VH * 2; ty += 128) for (var tx = 0; tx < VW * 2; tx += 128) {
        var hsh = BE.hash(tx + ':' + ty) % 2;
        g.drawImage(hsh ? ga : gb, tx, ty, 128, 128);
      }
      // cut the sea out above the coast, with sand and a line of foam
      for (var x = 0; x < VW; x++) {
        var cy = coastY(x - PAD) + PAD;
        g.clearRect(x * 2, 0, 2, cy * 2);
        g.fillStyle = '#A89A78'; g.fillRect(x * 2, cy * 2, 2, 6);
        g.fillStyle = '#8E8262'; g.fillRect(x * 2, cy * 2 + 6, 2, 2);
        g.fillStyle = '#C9D6E0'; if ((x >> 1) % 3) g.fillRect(x * 2, cy * 2 - 2, 2, 2);
      }
      obstacles.forEach(function (o, i) {
        var img = obsImgs[o.k] || standIn(o.k, 100 + i);
        g.drawImage(img, (o.x + PAD) * 2, (o.y + PAD) * 2, 128, 128);
      });
      props.forEach(function (p) {
        var img = propImgs[p.id];
        var px = (p.x + PAD) * 2, py = (p.y + PAD) * 2;
        if (img) { g.drawImage(img, px, py, 128, 128); return; }
        // labelled placeholder (dashed), quiet so it reads as a stand-in
        g.strokeStyle = 'rgba(232,220,200,0.55)'; g.lineWidth = 2; g.setLineDash([6, 4]);
        g.strokeRect(px + 9, py + 9, 110, 110); g.setLineDash([]);
        g.fillStyle = 'rgba(12,11,16,0.45)'; g.fillRect(px + 10, py + 10, 108, 108);
        g.fillStyle = '#E8DCC8'; g.font = '16px Silkscreen'; g.textAlign = 'center'; g.textBaseline = 'middle';
        g.fillText(p.label.toUpperCase(), px + 64, py + 64);
      });
    }
    // ---- light: ambient moonlight + the campfire (radius 230, (1.0, 0.62, 0.32)), banded in 0.25 steps with Bayer ----
    function drawLights() {
      var amb = [0.30, 0.33, 0.50], fc = [1.0, 0.62, 0.32], R = 236 * Math.min(sx, sy);
      [0.90, 1.00, 1.08].forEach(function (flick, li) {
        var g = lights[li].getContext('2d'), img = g.createImageData(VW, VH), gimg = li === 1 ? glow.getContext('2d').createImageData(VW, VH) : null;
        for (var y = 0; y < VH; y++) for (var x = 0; x < VW; x++) {
          var dx = x - PAD - fireAt.x, dy = (y - PAD - fireAt.y) * 1.3, d = Math.sqrt(dx * dx + dy * dy);
          var f = d < R ? Math.pow(1 - d / R, 1.6) * 1.7 * flick : 0;
          // the sea and sky stay cooler and darker
          var sea = y - PAD < coastY(x - PAD) ? 0.82 : 1;
          var L = [amb[0] * sea + fc[0] * f, amb[1] * sea + fc[1] * f, amb[2] * sea + fc[2] * f];
          var m = Math.max(L[0], L[1], L[2]);
          var q = Math.floor(m / 0.25 + bayer(x, y)) * 0.25, k = m > 0 ? q / m : 0;
          var o = (y * VW + x) * 4;
          img.data[o] = Math.min(255, L[0] * k * 255); img.data[o + 1] = Math.min(255, L[1] * k * 255); img.data[o + 2] = Math.min(255, L[2] * k * 255); img.data[o + 3] = 255;
          if (gimg) { var ex = Math.max(0, q - 1) * 0.55; gimg.data[o] = 255 * ex * fc[0]; gimg.data[o + 1] = 255 * ex * fc[1]; gimg.data[o + 2] = 255 * ex * fc[2]; gimg.data[o + 3] = 255; }
        }
        g.putImageData(img, 0, 0);
        if (gimg) glow.getContext('2d').putImageData(gimg, 0, 0);
      });
      lights[1].style.display = '';
    }
    // ---- the boss on the horizon: its sprite x2 as a hunt-coloured silhouette, clipped above the coast ----
    function drawBoss(img) {
      var g = bossC.getContext('2d'); g.imageSmoothingEnabled = false;
      g.clearRect(0, 0, bossC.width, bossC.height);
      if (!img) return;
      var size = 256 * Math.min(sx, sy), bx = X(660) - size / 2 + PAD, by = Y(-2) + PAD;
      g.drawImage(img, Math.round(bx) * 2, Math.round(by) * 2, Math.round(size) * 2, Math.round(size) * 2);
      // tinted in the hunt colour, keeping a fifth of the drawing so its shapes (spines, eyes, maw) still read
      g.globalCompositeOperation = 'source-atop';
      g.globalAlpha = 0.8; g.fillStyle = boss.color; g.fillRect(0, 0, bossC.width, bossC.height); g.globalAlpha = 1;
      // fading into the horizon haze
      g.globalCompositeOperation = 'destination-out';
      var grad = g.createLinearGradient(0, (by + size * 0.45) * 2, 0, (by + size * 0.78) * 2);
      grad.addColorStop(0, 'rgba(0,0,0,0)'); grad.addColorStop(1, 'rgba(0,0,0,0.85)');
      g.fillStyle = grad; g.fillRect(0, 0, bossC.width, bossC.height);
      for (var x = 0; x < VW; x++) { var cy = coastY(x - PAD) + PAD; g.fillRect(x * 2, (cy - 2) * 2, 2, bossC.height); }
      g.globalCompositeOperation = 'source-over';
    }
    // ---- stars and the moon (emissive; idle twinkle) ----
    var starList = [], rs = BE.rng(4242);
    for (var i = 0; i < 46; i++) {
      var stx = Math.floor(rs() * VW), sty = Math.floor(rs() * (Y(110) + PAD));
      if (stx < X(470) + PAD && sty < Y(170) && rs() < 0.6) continue;   // fewer behind the title
      starList.push({ x: stx, y: sty, w: rs() * 2 + 0.6, p: rs() * 6.28, big: rs() < 0.12 });
    }
    // the moon fades as the backdrop dims (a menu panel sits over the top right on every screen but the Main Menu)
    var dimNow = opts.dim || 0, starsT = 1.3;
    function drawStars(t) {
      starsT = t;
      var g = stars.getContext('2d');
      g.clearRect(0, 0, VW, VH);
      starList.forEach(function (s) {
        var b = 0.35 + 0.65 * Math.abs(Math.sin(t * s.w + s.p));
        var a = b > 0.75 ? 0.95 : b > 0.5 ? 0.6 : 0.3;
        g.fillStyle = 'rgba(237,228,208,' + a + ')';
        g.fillRect(s.x, s.y, 1, 1);
        if (s.big && a > 0.5) { g.fillStyle = 'rgba(237,228,208,0.35)'; g.fillRect(s.x - 1, s.y, 1, 1); g.fillRect(s.x + 1, s.y, 1, 1); g.fillRect(s.x, s.y - 1, 1, 1); g.fillRect(s.x, s.y + 1, 1, 1); }
      });
      // the moon, top right (faded out by the dim, so it never crowds a dimmed screen's top-right UI)
      g.globalAlpha = Math.max(0, 1 - 1.7 * dimNow);
      var mx = X(898) + PAD, my = Y(40) + PAD, r = 11;
      for (var yy = -r; yy <= r; yy++) for (var xx = -r; xx <= r; xx++) {
        var d = Math.sqrt(xx * xx + yy * yy);
        if (d > r) continue;
        var shade = (xx + yy) > 6 ? '#B8B0A0' : '#EDE4D0';
        if ((xx === 3 && yy === -2) || (xx === -4 && yy === 3) || (xx === -3 && yy === 4) || (xx === 2 && yy === 5)) shade = '#A89F92';
        g.fillStyle = shade; g.fillRect(mx + xx, my + yy, 1, 1);
      }
      g.globalAlpha = 1;
    }
    // ---- the campfire: code flames (static frame per 0.1 s) and embers rising (deterministic in idle time) ----
    var embers = [], re = BE.rng(9001);
    for (var e = 0; e < 16; e++) embers.push({ life: 1.4 + re() * 1.6, phase: re(), dx: (re() - 0.5) * 18, sway: 2 + re() * 4, sp: 14 + re() * 16, ph2: re() * 6.28 });
    var FLAME = [['#7A1E0E', 0, 0], ['#D8462A', 0, 0], ['#FF801A', 0, 0], ['#F2C14E', 0, 0], ['#FFF3C4', 0, 0]];
    function drawFire(t) {
      var g = fire.getContext('2d');
      g.clearRect(0, 0, VW, VH);
      var fx = fireAt.x + PAD, fy = fireAt.y + PAD;
      var frame = Math.floor(t / 0.1), rf = BE.rng(1000 + (frame % 12));
      // flame columns (only when the campfire art is missing: the art carries its own flame; §17.5)
      for (var c = -4; c <= 4 && !loaded.props['prop:campfire']; c++) {
        var hgt = Math.round((12 - Math.abs(c) * 2.2) * (0.75 + rf() * 0.5));
        for (var y = 0; y < hgt; y++) {
          var band = y / Math.max(1, hgt);
          var col = Math.abs(c) <= 1 && band < 0.45 ? FLAME[4][0] : band < 0.35 ? FLAME[3][0] : band < 0.7 ? FLAME[2][0] : FLAME[1][0];
          if (y === hgt - 1 && rf() < 0.5) continue;
          g.fillStyle = col; g.fillRect(fx + c, fy - y, 1, 1);
        }
      }
      // embers
      embers.forEach(function (m) {
        var k = ((t / m.life) + m.phase) % 1;
        var ex = fx + m.dx * (0.3 + k) + Math.sin(t * 2 + m.ph2) * m.sway * k, ey = fy - (loaded.props['prop:campfire'] ? 22 : 6) - k * m.sp * m.life;
        var a = k < 0.15 ? k / 0.15 : 1 - (k - 0.15) / 0.85;
        g.fillStyle = k < 0.4 ? 'rgba(255,243,196,' + a + ')' : 'rgba(255,128,26,' + a + ')';
        g.fillRect(Math.round(ex), Math.round(ey), 1, 1);
      });
    }
    // ---- the veil: DD's darkening toward void behind the UI column (4 dithered steps, at most 60 %) ----
    function drawVeil() {
      var g = veil.getContext('2d'), img = g.createImageData(W, H), x0 = X(opts.veilFrom || 330), x1 = X(opts.veilTo || 520);
      if (opts.veil === 'none') return;
      for (var y = 0; y < H; y++) for (var x = 0; x < W; x++) {
        var k = x <= x0 ? 1 : x >= x1 ? 0 : 1 - (x - x0) / (x1 - x0);
        var a = Math.floor(k * 4 + bayer(x, y)) / 4 * 0.6;
        var o = (y * W + x) * 4; img.data[o] = 12; img.data[o + 1] = 11; img.data[o + 2] = 16; img.data[o + 3] = Math.round(a * 255);
      }
      g.putImageData(img, 0, 0);
    }

    // ---- load the art, then draw (fonts first: placeholders use Silkscreen) ----
    var loaded = { props: {}, obs: {} };
    var jobs = [
      ['terrain:sea', function (i) { loaded.sea = i; }],
      ['terrain:heartland_meadow_ground_a', function (i) { loaded.ga = i; }],
      ['terrain:heartland_meadow_ground_b', function (i) { loaded.gb = i; }],
      ['terrain:heartland_meadow_tree', function (i) { loaded.obs.tree = i; }],
      ['terrain:heartland_meadow_rock', function (i) { loaded.obs.rock = i; }],
      ['terrain:heartland_meadow_bush', function (i) { loaded.obs.bush = i; }],
      ['boss:' + boss.art, function (i) { loaded.boss = i; }]
    ];
    props.forEach(function (p) { jobs.push([p.id, function (i) { loaded.props[p.id] = i; }]); });
    var left = jobs.length;
    function done() {
      if (--left > 0) return;
      var go = function () {
        drawFar(loaded.sea); drawNear(loaded.ga, loaded.gb, loaded.props, loaded.obs); drawBoss(loaded.boss);
        root.setAttribute('data-ready', '1');
      };
      if (document.fonts && document.fonts.load) document.fonts.load('8px Silkscreen').then(go, go); else go();
    }
    jobs.forEach(function (j) { BE.loadArt(j[0], function (img) { j[1](img); done(); }); });
    drawLights();
    drawVeil();

    // ---- idle life: flicker (90/100/108 % every 0.10-0.25 s), embers, stars, boss breath, camera drift ----
    var flickAt = 0, flickIdx = 1, rflick = BE.rng(77);
    BE.idle(function (t) {
      if (!BE.isStatic && t >= flickAt) {
        flickIdx = [0, 1, 2][Math.floor(rflick() * 3)];
        lights.forEach(function (c, i) { c.style.display = i === flickIdx ? '' : 'none'; });
        glow.style.opacity = [0.75, 1, 1.15][flickIdx];
        flickAt = t + 0.10 + rflick() * 0.15;
      }
      drawFire(BE.isStatic ? 0.35 : t);
      drawStars(BE.isStatic ? 1.3 : t);
      var k = 0.5 - 0.5 * Math.cos(2 * Math.PI * t / 4);
      bossC.style.opacity = (0.25 + 0.15 * (BE.off() ? 0.5 : k)).toFixed(3);
      var drift = BE.off() ? 0 : Math.round(6 * Math.sin(2 * Math.PI * t / 48));
      world.style.transform = drift ? 'translateX(' + drift + 'px)' : '';
    }, root);

    return {
      el: root,
      dim: function (v, dur) {
        function set(x) { dimEl.style.opacity = x; dimNow = x; drawStars(starsT); }
        if (!dur || BE.off()) { set(v); return; }
        var from = +dimEl.style.opacity || 0;
        BE.tween({ from: from, to: v, dur: dur, update: set });
      }
    };
  };
})();
