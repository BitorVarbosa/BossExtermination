/* =====================================================================================================================
   Screen 13 · Chest and pile tooltips — GDD §15.6 (Chest / big chest, Item pile), §9.14 (piles, chests, loot beams),
   §16.6 (pile glow, first sight of a Rare+ pile), §16.2 S1-S3 + S11, §15.5 (world placement), §4.5 (travel and its
   footer), §17.3 (shadows: no plate on POIs or piles), §15.9 row 13, scenario A (Stonewatch Fells, turn 412).
   The in-run HUD (js/hud.js) with this screen's world occupants the HUD model lacks: a closed chest, item piles with
   DD's "Diablo" glow ×4 (Uncommon still 80 × 24 world px; Rare 96 × 32 breathing 2.4 s, 1-3 motes every 2 s; Epic
   112 × 40, 2.0 s, 2-4 every 1.2 s; Legendary 120 × 48 + a 192-world-px beam, 1.6 s, 3-5 every 0.8 s; centred 104
   world px under the cell's top), drawn at world-texel resolution with ordered dither.
   Hover (§15.5): the cell's occupant takes the DH kick (S1 tilt ±120 °/s on 150/10, S2 rotation on 600/16, S3 squash
   −3 /s), the bracket and the hint chip pop, the travel path and its cost ghost on the corruption bar, then after
   0.40 s the tooltip pops from the edge facing its anchor (S11, +3 /s on 150/10) with the Shift comparison under it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui, M = BE.motion;
  function need(src) { if (document.querySelector('script[src="' + src + '"]')) return; var s = document.createElement('script'); s.src = src; s.async = false; document.head.appendChild(s); }
  if (!BE.hud) need('js/hud.js');
  if (!BE.tips) need('js/tooltips.js');

  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function bayer(x, y) { return (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16; }
  function rgb(hex) { hex = hex.replace('#', ''); return [parseInt(hex.substr(0, 2), 16), parseInt(hex.substr(2, 2), 16), parseInt(hex.substr(4, 2), 16)]; }
  function hashf(a, b) { var x = Math.imul((a | 0) ^ 0x27d4eb2d, 0x165667b1) ^ Math.imul((b | 0) + 0x3c6ef372, 0x27d4eb2f); x ^= x >>> 15; x = Math.imul(x, 0x2c1b3c6d); x ^= x >>> 12; return (x >>> 0) / 4294967296; }

  /* =================================================================== the glow (§16.6, DD "Diablo" aura × 4) */
  var RARITY = { common: '#B3B3B3', uncommon: '#4DCC4D', rare: '#4D8CF2', epic: '#B359E6', legendary: '#FF991A' };
  var GLOW = {
    uncommon: { w: 80, h: 24, period: 0, motes: null },
    rare: { w: 96, h: 32, period: 2.4, motes: [1, 3, 2.0] },
    epic: { w: 112, h: 40, period: 2.0, motes: [2, 4, 1.2] },
    legendary: { w: 120, h: 48, period: 1.6, motes: [3, 5, 0.8], beam: 192 }
  };
  // The glow canvas covers the cell (128 world px wide) and 112 px above it for the beam and motes: 128 x 240 texels
  // shown at 64 x 120 canvas px at (0, −56) of the cell. The ellipse centre is texel (64, 104 + 112).
  var GW = 128, GH = 240, TOP = 112, CY = 104 + TOP;
  function glowCanvas(rarity) {
    var c = document.createElement('canvas'); c.width = GW; c.height = GH;
    c.className = 'pt-glow';
    c.style.width = GW / 2 + 'px'; c.style.height = GH / 2 + 'px';
    return c;
  }
  // draw one frame (DD loot_aura: every pixel opaque or clear, lit where its world texel's 4x4 Bayer threshold is under
  // the density there). Density by tier, the Rare+ breath one level (4/16) up and back; a lighter core; remembered piles
  // glow still (the breath held at its middle, no beam drift, no motes). o: {still, beam: 0..1 of its height}
  var BASE_DENS = { uncommon: 0.25, rare: 0.375, epic: 0.4375, legendary: 0.5 };
  function lighter(col, k) { return [Math.round(col[0] + (255 - col[0]) * k), Math.round(col[1] + (255 - col[1]) * k), Math.round(col[2] + (255 - col[2]) * k)]; }
  function drawGlow(c, rarity, t, o) {
    o = o || {};
    var G = GLOW[rarity], col = rgb(RARITY[rarity]), g = c.getContext('2d');
    g.clearRect(0, 0, GW, GH);
    if (!G) return;
    var still = !!o.still;
    var br = G.period && !still ? 0.5 - 0.5 * Math.cos(2 * Math.PI * t / G.period) : 0.5;
    var a = G.w / 2, b = G.h / 2, dens0 = BASE_DENS[rarity] + (G.period ? 0.25 * br : 0);
    var css = 'rgb(' + col.join(',') + ')', cssHi = 'rgb(' + lighter(col, 0.45).join(',') + ')';
    // the ground ellipse: densest in the middle, thinning to its rim
    for (var y = Math.floor(CY - b); y <= Math.ceil(CY + b); y++) for (var x = Math.floor(64 - a); x <= Math.ceil(64 + a); x++) {
      var dx = (x + 0.5 - 64) / a, dy = (y + 0.5 - CY) / b, d2 = dx * dx + dy * dy;
      if (d2 > 1) continue;
      var dens = dens0 * (1.25 - d2);
      if (dens <= bayer(x, y)) continue;
      g.fillStyle = d2 < 0.12 + 0.08 * br ? cssHi : css;
      g.fillRect(x, y, 1, 1);
    }
    // the Legendary beam (DD's beacon shading, at §16.6's 192 world px): a column on the glow's middle, its density
    // 0.8 × rise × (0.25 + 0.75 × side), its middle drawn 45 % toward white, its pattern drifting up a texel every 0.1 s
    if (G.beam) {
      var bh = G.beam * (o.beam != null ? o.beam : 1), half = 24, drift = still ? 2 : Math.floor(t / 0.1) % 4;
      for (var up = 0; up < bh; up++) {
        var by = CY - 1 - up, rise = 1 - up / G.beam;
        for (var bx = 64 - half; bx < 64 + half; bx++) {
          var side = 1 - Math.abs(bx + 0.5 - 64) / half;
          var dn = 0.8 * rise * (0.25 + 0.75 * side);
          if (dn <= bayer(bx, by + drift)) continue;
          g.fillStyle = 'rgb(' + lighter(col, 0.45 * side).join(',') + ')';
          g.fillRect(bx, by, 1, 1);
        }
      }
    }
    // motes thrown from the glow's rim: `n` per burst every `every` s, 4-texel squares rising 40-64 texels over
    // 1.0-1.4 s and dithering out
    if (G.motes && !still) {
      var every = G.motes[2], tt = t + 0.7;   // a still frame (t = 0) catches motes mid-flight
      var n0 = Math.floor(tt / every);
      for (var n = n0 - 2; n <= n0; n++) {
        var cnt = G.motes[0] + Math.floor(hashf(n, 11) * (G.motes[1] - G.motes[0] + 1));
        for (var j = 0; j < cnt; j++) {
          var life = 1.0 + 0.4 * hashf(n, j * 7 + 1), age = tt - n * every - 0.15 * j;
          if (age < 0 || age > life) continue;
          var k = age / life, ang = hashf(n, j * 7 + 2) * Math.PI * 2, rr = 0.75 + 0.25 * hashf(n, j * 7 + 3);
          var mx = Math.round(64 + Math.cos(ang) * a * rr + Math.sin(age * 5 + j) * 3), my = Math.round(CY + Math.sin(ang) * b * rr - (40 + 24 * hashf(n, j * 7 + 4)) * k);
          if ((1 - k * k) * 1.1 <= bayer(n + j, j)) continue;
          g.fillStyle = cssHi;
          g.fillRect(mx & ~1, my & ~1, 4, 4);
        }
      }
    }
  }
  // first sight of a Rare+ pile (§16.6): the glow springs in (DD BOUNCE), 12 motes ring out, the Legendary beam rises
  // over 0.3 s (the chime is audio)
  function firstSight(p, delay) {
    if (BE.off()) return;
    var s = BE.body(p.glow, { pivot: '50% ' + Math.round(CY / GH * 100) + '%' }).spring('glowS', 's', BE.DD.BOUNCE);
    s.hold(0.15);   // held small while hidden, until the BOUNCE starts
    p.flare = { beam: GLOW[p.rarity].beam ? 0 : 1 };
    p.glow.style.visibility = 'hidden';
    BE.after(delay || 0, function () {
      p.glow.style.visibility = '';
      s.setTarget(1, true);
      if (GLOW[p.rarity].beam) BE.tween({ from: 0, to: 1, dur: 0.3, ease: BE.ease.outCubic, update: function (v) { p.flare.beam = v; } });
      ring(p);
    });
  }
  function ring(p) {
    var c = document.createElement('canvas'); c.width = 192; c.height = 160; c.className = 'pt-ring';
    BE.at(c, p.rect.x - 16, p.rect.y, 96, 80);   // texel (96, 104) = the glow's centre (32, 52) of the cell
    p.hud.layers.fx.appendChild(c);
    var g = c.getContext('2d'), col = rgb(RARITY[p.rarity]), t = 0;
    BE.loop(function (dt) {
      t += dt;
      g.clearRect(0, 0, 192, 160);
      var k = Math.min(1, t / 0.55), r = 8 + 70 * BE.ease.outCubic(k);
      for (var i = 0; i < 12; i++) {
        var ang = i / 12 * Math.PI * 2, x = Math.round(96 + Math.cos(ang) * r), y = Math.round(104 + Math.sin(ang) * r * 0.55 - 14 * k);
        if ((1 - k) * 1.3 <= bayer(i, i * 3)) continue;
        g.fillStyle = 'rgb(' + col.join(',') + ')'; g.fillRect(x & ~1, y & ~1, 4, 4);
        g.fillStyle = '#FFFFFF'; g.fillRect(x & ~1, y & ~1, 2, 2);
      }
      if (k >= 1) { c.remove(); return false; }
    });
  }

  /* =================================================================== world occupants (chest, piles) */
  function shadowCanvas(size) {
    var c = document.createElement('canvas'); c.width = 128; c.height = 144;
    var g = c.getContext('2d'); g.fillStyle = '#000';
    for (var y = 0; y < 144; y++) for (var x = 0; x < 128; x++) {
      var dx = (x + 0.5 - 64) / (size[0] / 2), dy = (y + 0.5 - 118) / (size[1] / 2);
      if (dx * dx + dy * dy <= 1 && bayer(x, y) < 0.5) g.fillRect(x, y, 1, 1);
    }
    c.style.width = '64px'; c.style.height = '72px';
    return c;
  }
  // o: {id, kind: 'chest' | 'pile', art, name, short, at, rarity (piles), still (remembered), size: shadow}
  function addOccupant(hud, o) {
    var entLayer = hud.layers.cam.querySelector('.hud-entities');
    var r = hud.cell(o.at[0], o.at[1]);
    var wrap = BE.at(h('div.hud-ent.pt-ent.pt-' + o.kind, { data: { ent: o.id } }), r.x, r.y, 64, 64);
    wrap.style.zIndex = 2;
    var p = { def: o, el: wrap, rect: r, hud: hud, rarity: o.rarity, flare: null };
    if (o.rarity && GLOW[o.rarity]) {
      var gl = glowCanvas(o.rarity);
      BE.at(gl, 0, -TOP / 2);
      wrap.appendChild(gl);
      p.glow = gl;
      drawGlow(gl, o.rarity, 0, { still: o.still });
      BE.idle(function (t) {
        var f = p.flare;
        drawGlow(gl, o.rarity, t, { still: o.still || BE.off(), beam: f ? f.beam : 1 });
      }, wrap);
    }
    var plate = BE.at(h('div.hud-plate'), 0, 0, 64, 72);
    plate.appendChild(shadowCanvas(o.size || [84, 18]));
    wrap.appendChild(plate);
    var sprite = BE.art(o.art, { size: 64, label: o.name, short: o.short });
    sprite.classList.add('hud-sprite');
    if (o.kind === 'pile') sprite.classList.add('pt-item');
    wrap.appendChild(sprite);
    entLayer.appendChild(wrap);
    var rig = BE.hover.entity(sprite, { kind: 'creature', bind: false });
    BE.body(plate, { pivot: '50% 79.2%' }).attach('entTilt', 'r', rig.tilt);
    if (p.glow) BE.body(p.glow, { pivot: '50% ' + Math.round(CY / GH * 100) + '%' }).attach('entTilt', 'r', rig.tilt);
    p.sprite = sprite; p.plate = plate; p.rig = rig;
    hud.entities[o.id] = p;
    return p;
  }

  /* =================================================================== travel (§4.5): BFS, 8 ways, the corner rule */
  function pathTo(hud, target, adjacent) {
    var m = hud.model;
    function blocked(i, j) { return !!hud.obstacles[i + ',' + j] || !m.explored(i, j); }
    function occupied(i, j) {
      for (var k = 0; k < m.entities.length; k++) { var a = m.entities[k].at; if (a[0] === i && a[1] === j) return true; }
      for (var id in hud.entities) { var d = hud.entities[id].def; if (d && d.at && d.at[0] === i && d.at[1] === j && d.kind === 'chest') return true; }
      return false;
    }
    function goal(i, j) { return adjacent ? Math.max(Math.abs(i - target[0]), Math.abs(j - target[1])) === 1 : i === target[0] && j === target[1]; }
    var prev = {}, seen = { '0,0': 1 }, level = [[0, 0]];
    while (level.length) {
      var next = [];
      level.forEach(function (c) {
        for (var dj = -1; dj <= 1; dj++) for (var di = -1; di <= 1; di++) {
          if (!di && !dj) continue;
          var ni = c[0] + di, nj = c[1] + dj, key = ni + ',' + nj;
          if (seen[key] || Math.abs(ni) > 12 || Math.abs(nj) > 12 || blocked(ni, nj)) continue;
          if (occupied(ni, nj) && !(goal(ni, nj) && !adjacent)) continue;
          if (di && dj && (hud.obstacles[(c[0] + di) + ',' + c[1]] || hud.obstacles[c[0] + ',' + (c[1] + dj)])) continue;
          seen[key] = 1; prev[key] = c[0] + ',' + c[1]; next.push([ni, nj]);
        }
      });
      var goals = next.filter(function (c) { return goal(c[0], c[1]); });
      if (goals.length) {
        goals.sort(function (a, b) { return Math.hypot(a[0] - target[0], a[1] - target[1]) - Math.hypot(b[0] - target[0], b[1] - target[1]); });
        var path = [], k = goals[0][0] + ',' + goals[0][1];
        while (k !== '0,0') { path.unshift(k.split(',').map(Number)); k = prev[k]; }
        return path;
      }
      level = next;
    }
    return null;
  }

  /* =================================================================== the hover moment */
  // the travel hover on a chest or pile: path + ghost (+1 turn for a chest's open on arrival), bracket (info), hint
  // chip at the pointer + (12, 12), the interact cursor, the DH kick, then the tooltip pair after 0.40 s
  function hoverOccupant(hud, p, o) {
    var at = p.def.at, chest = p.def.kind === 'chest';
    var path = pathTo(hud, at, chest) || [];
    var steps = path.length;
    var end = steps ? path[steps - 1] : at;
    var r = p.rect, px = r.x + (o.px != null ? o.px : 38), py = r.y + (o.py != null ? o.py : 30);
    // the HUD draws the walk to `end` with its cost ghost; the bracket and hint then move onto the occupant
    hud.showHover(null, { at: end, hint: o.hint, tooltip: false, cursor: false, px: px - hud.cell(end[0], end[1]).x, py: py - hud.cell(end[0], end[1]).y });
    if (hud.bracket) { BE.at(hud.bracket, r.x, r.y); hud.bracket.style.setProperty('--bc', 'var(--info)'); }
    if (chest) {   // the open on arrival is 1 more turn: 412 » 412 + steps + 1
      var m = hud.model, old = hud.rows.H1;
      var nb = BE.at(U.corruptionBar({ turn: m.turn, maxTurns: m.maxTurns, stage: m.stage, ghostTo: m.turn + steps + 1 }), 8, 8);
      var pulse = old.querySelector('.hud-corr-pulse'); if (pulse) nb.appendChild(pulse);
      old.parentNode.replaceChild(nb, old); hud.rows.H1 = nb;
    }
    if (hud.hint) {
      var hw = hud.hint.offsetWidth || 60, hx = px + 12, hy = py + 12;
      if (hx + hw > hud.layout.mapW - 2) hx = px - 12 - hw;
      BE.at(hud.hint, hx, hy);
    }
    var cur = null;
    if (BE.isStatic || o.cursor) { cur = U.cursor('interact', px, py); hud.layers.cursor.appendChild(cur); }
    return { steps: steps, cursor: cur };
  }
  // DD world placement for the main panel (hud.placeWorldTip: beside the cell away from the hero, never over the
  // anchor, the hero's cell or the hint chip); the comparison beside it away from the anchor, else below, else above,
  // else the main panel slides (DD place_pair)
  function placeTips(hud, p, main, cmp) {
    hud.layers.tips.appendChild(main);
    if (cmp) hud.layers.tips.appendChild(cmp);
    var avoid = hud.hint ? [BE.rectIn(hud.hint, hud.root)] : [];
    hud.placeWorldTip(main, p.def.id, avoid);
    main.side = main._side;
    if (!cmp) return;
    // DD place_pair inside the canvas (tooltips sit on layer 30, over the sidebar too, as BE.tips.placeCompare): the side
    // away from the anchor, else below, else above, else the main panel slides the least distance so the pair fits
    var W = hud.layout.W, H = hud.layout.H, g = 4, a = p.rect;
    var mx = main.offsetLeft, my = main.offsetTop, mw = main.offsetWidth, mh = main.offsetHeight, cw = cmp.offsetWidth, ch = cmp.offsetHeight;
    var away = mx + mw / 2 >= a.x + a.w / 2 ? 1 : -1, cx = null, cy = my, side;
    var tx = away > 0 ? mx + mw + g : mx - g - cw;
    if (tx >= g && tx + cw <= W - g) { cx = tx; side = away > 0 ? 'right' : 'left'; }
    if (cx == null) {
      cx = away > 0 ? mx : mx + mw - cw;
      if (my + mh + g + ch <= H - g) { cy = my + mh + g; side = 'below'; }
      else if (my - g - ch >= g) { cy = my - g - ch; side = 'above'; }
      else {
        mx = away > 0 ? Math.min(mx, W - g - cw - g - mw) : Math.max(mx, g + cw + g);
        BE.at(main, Math.round(mx), my);
        cx = away > 0 ? mx + mw + g : mx - g - cw; side = away > 0 ? 'right' : 'left';
      }
    }
    BE.at(cmp, Math.round(cx), Math.round(cy));
    cmp.side = side;
  }
  function popTips(main, cmp) {
    if (BE.off()) return;
    M.pop(main, main._side);
    if (cmp && BE.tips) BE.tips.popCompare(cmp, main);
  }

  /* =================================================================== states */
  function hudFor(root, ctx) {
    var hud = BE.hud.render(root, { scenario: 'A', size: ctx.W + 'x' + ctx.H, toasts: [], feature: null });
    ctx.hud = hud;
    return hud;
  }
  function buildChest(root, ctx) {
    var hud = hudFor(root, ctx);
    ctx.p = addOccupant(hud, { id: 'chest', kind: 'chest', art: 'chest', name: 'Chest', at: [-4, -1], size: [84, 18] });
  }
  function enterChest(ctx) {
    var hud = ctx.hud, p = ctx.p; if (!p) return;
    var hv = hoverOccupant(hud, p, { hint: 'OPEN', px: 40, py: 28 });
    // XP as granted (§6.6): A's chest is in Stonewatch Fells, an R2 region, so round(1.5 × K(5) 8) = 12 × 0.8 = 10;
    // §15.6's "7 XP" is an R1 chest's (9 × 0.8)
    var tip = BE.tips.chest({ xp: 10, steps: hv.steps });
    tip.classList.add('hud-tip');
    reveal(hud, p, tip, null, hv);
  }
  function buildPile(root, ctx) {
    var hud = hudFor(root, ctx);
    ctx.p = addOccupant(hud, { id: 'pile', kind: 'pile', art: 'loot_sack', short: 'LOOT SACK', name: 'Loot sack', at: [1, -3], rarity: 'rare', size: [56, 14] });
  }
  function enterPile(ctx) {
    var hud = ctx.hud, p = ctx.p; if (!p) return;
    var hv = hoverOccupant(hud, p, { hint: 'PICK UP', px: 4, py: 56 });   // the pointer low on the cell's left: the hint chip clears the tooltip
    var shift = !ctx.state.cfg || ctx.state.cfg.shift !== false;
    var pair = BE.tips.pilePair(BE.tips.model('pile_rare', { steps: hv.steps, shift: shift }));
    pair.main.classList.add('hud-tip');
    if (pair.compare) pair.compare.classList.add('hud-tip');
    reveal(hud, p, pair.main, pair.compare, hv);
    // live: Shift adds or removes the comparison (formula rows too) without re-popping the main panel
    if (!ctx.static) wireShift(ctx, hud, p, hv);
  }
  function reveal(hud, p, main, cmp, hv) {
    [hud.bracket, hud.hint, hud.pathCv, hv.cursor].forEach(function (el) { if (el) el.style.visibility = 'hidden'; });
    main.style.visibility = 'hidden'; if (cmp) cmp.style.visibility = 'hidden';
    placeTips(hud, p, main, cmp);
    var t0 = 0.15;
    BE.after(t0, function () {
      [hud.bracket, hud.hint, hud.pathCv, hv.cursor].forEach(function (el) { if (el) el.style.visibility = ''; });
      if (hud.bracket) M.pop(hud.bracket, 'center', 2);
      if (hud.hint) M.pop(hud.hint, 'center', 2);
      p.rig.enter(1);
    });
    BE.after(t0 + 0.40, function () { main.style.visibility = ''; if (cmp) cmp.style.visibility = ''; popTips(main, cmp); });
    p.tips = { main: main, compare: cmp };
  }
  function wireShift(ctx, hud, p, hv) {
    function onKey(e) {
      if (!hud.root.isConnected) { document.removeEventListener('keydown', onKey, true); document.removeEventListener('keyup', onKey, true); return; }
      if (e.key !== 'Shift' || e.repeat) return;
      var on = e.type === 'keydown';
      [p.tips.main, p.tips.compare].forEach(function (el) { if (el) el.remove(); });
      var pair = BE.tips.pilePair(BE.tips.model('pile_rare', { steps: hv.steps, shift: on }));
      pair.main.classList.add('hud-tip'); if (pair.compare) pair.compare.classList.add('hud-tip');
      placeTips(hud, p, pair.main, pair.compare);
      if (pair.compare) M.pop(pair.compare, pair.compare.side || 'below');
      p.tips = pair;
    }
    document.addEventListener('keydown', onKey, true);
    document.addEventListener('keyup', onKey, true);
  }
  // the glow in the world: the four tiers around the hero (an Uncommon Cloak, a mixed Rare pile, an Epic Magic Staff,
  // the Legendary Frostward Aegis with its beam)
  var PILES = [
    { kind: 'pile', id: 'pile_u', art: 'cloak', name: 'Cloak', at: [-2, 1], rarity: 'uncommon', size: [56, 14] },
    { kind: 'pile', id: 'pile_r', art: 'loot_sack', short: 'LOOT SACK', name: 'Loot sack', at: [1, -2], rarity: 'rare', size: [56, 14] },
    { kind: 'pile', id: 'pile_e', art: 'magic_staff', name: 'Magic Staff', at: [-1, -2], rarity: 'epic', size: [56, 14] },
    { kind: 'pile', id: 'pile_l', art: 'round_shield', name: 'Frostward Aegis', at: [3, 1], rarity: 'legendary', size: [56, 14] }
  ];
  function buildGlow(root, ctx) {
    var hud = hudFor(root, ctx);
    ctx.piles = PILES.map(function (o) { return addOccupant(hud, o); });
    // the tier labels (mockup annotation, not game UI)
    if (!ctx.live) ctx.piles.forEach(function (p) {
      var lab = BE.at(h('div.pt-note', h('span.HintChip', { text: p.rarity.toUpperCase() })), p.rect.x - 16, p.rect.y + 66, 96);
      hud.layers.overlays.appendChild(lab);
    });
  }
  function enterGlow(ctx) {
    // first sight (§16.6): the Rare+ glows spring in (BOUNCE), 12 motes ring out, the Legendary beam rises in 0.3 s
    (ctx.piles || []).forEach(function (p, i) { if (p.rarity !== 'uncommon') firstSight(p, 0.02 + 0.04 * (i - 1)); });
  }

  BE.screen({
    num: 13, slug: 'chest_pile_tooltips', title: 'Chest and pile tooltips',
    arrive: 'none',
    live: 'rare_pile',
    states: [
      { id: 'closed_chest', label: 'Closed chest',
        caption: 'Scenario A: a closed chest 4 cells away (no plate, §17.3\'s M shadow). Hovered from afar: the chest takes the DH kick (S1-S3), the info bracket and the hint chip "OPEN" pop, the travel path to the cell beside it and the cost ghost "412 » 416" (3 steps + the open on arrival), then §15.6\'s tooltip "Chest. Opening it takes 1 turn and grants 10 XP." (an R2 chest in Stonewatch Fells: 12 base XP at the hunt XP rate; §15.6\'s 7 is an R1 chest\'s) with the far footer "CLICK: GO THERE AND OPEN (1 TURN ON ARRIVAL) · 3 STEPS · SHIFT+CLICK: GO THERE"; loot never revealed (a disguised mimic shows the same).',
        build: buildChest, enter: enterChest },
      { id: 'rare_pile', label: 'Rare pile: ALSO HERE + comparison', cfg: { shift: true },
        caption: 'A mixed Rare pile (the loot sack, its breathing Rare glow and motes) 3 steps away, hovered with Shift held: the rarest item\'s full tooltip (Sharp Mace of the Bear, RARE MACE · RIGHT HAND · ITEM LEVEL 7, with its IF EQUIPPED lines for A\'s Warden: Attack 11 » 20, Strength 12 » 15, Max Health 108 » 111, Sword Strike » Smash, Basic hit 25 » 45 and, with Shift, its formula), ALSO HERE in rarity colours (Frostproof Boots, Raw Meat ×2, Gold ×9), "Step on it to pick everything up.", the footer "CLICK: GO THERE AND PICK UP · 3 STEPS / SHIFT+CLICK: GO NEXT TO IT · SHIFT: COMPARE", and the comparison "EQUIPPED · RIGHT HAND" (the kit Sword) stacked under it (DD place_pair). The path ends on the pile (the pickup is part of the last step): ghost "412 » 415". Live: release Shift to drop the comparison.',
        build: buildPile, enter: enterPile },
      { id: 'glow', label: 'Pile glow in the world',
        caption: 'The four glows of §16.6 around the hero, centred 104 world px under each cell\'s top, ordered dither at world-texel size: Uncommon (Cloak) a still 80 × 24 ellipse; Rare (mixed loot sack) 96 × 32 breathing over 2.4 s with 1-3 motes every 2 s; Epic (Magic Staff) 112 × 40, 2.0 s, 2-4 motes every 1.2 s; Legendary (Frostward Aegis) 120 × 48 with the 192-world-px beam, 1.6 s, 3-5 motes every 0.8 s. R replays the first sight: the Rare+ glows spring in (DD BOUNCE), 12 motes ring out, the beam rises over 0.3 s. Tier labels are mockup notes.',
        build: buildGlow, enter: enterGlow },
      { id: 'first_sight', label: 'First sight of Rare+ piles (0.22 s)', at: 0.22,
        caption: 'The first-sight flare frozen at 0.22 s: the Rare, Epic and Legendary glows mid-BOUNCE, their 12 motes ringing out, the Legendary beam rising (0.3 s). Travel would stop here (§4.5); the chimes are audio.',
        build: buildGlow, enter: enterGlow }
    ]
  });
})();
