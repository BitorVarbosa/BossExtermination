/* =====================================================================================================================
   Screen 4 · Hunt start (S5) — GDD §2 S5, §3 (opening moment), §15.9 row 4, §16.2 S12 S13, §16.11 (Random reveal),
   §16.12 (run start).
   The run at turn 0 at the Hunter's Camp: the world, DD's sidebar and the map-area HUD. When js/hud.js provides
   BE.hud.build(root, scenario) it draws them; until then this screen draws a stand-in world (the camp in 64-px cells:
   campfire, tent, crates, trader, fountain, Elder Maren, the hero just south of the fire) and a stand-in sidebar from
   BE.ui components (every row H1-H17 at §15.2's rects, turn-0 values), marked STAND-IN.
   Beats: (Random only) the face-down card over the dimmed world cycles the four boss colours (0.25 s each), flips
   (scale x 1 -> 0 in 0.15 s QUAD in, face swap with 24 motes in the boss colour, 0 -> 1 in 0.15 s QUAD out with an
   8-px BOUNCE), the Hunter's Gamble chip stamps in at 0.9 s, then the card flies into the boss tracker; the intro zoom
   (S12: the view springs from 2x to 1x on 150/10 about the hero); the sidebar slides in from +240 px and slams (S13:
   300/1 clamped at rest, target tweened over 1.2 s QUINT out); "THE HUNT BEGINS" (DD floor banner, letters over
   0.3 s, held 2.0 s); §3's run-start log line; the objective tracker row snaps in from the left; the minimap pops (S11).
   Live: any key or click skips the reveal (first press) or goes on to the in-run HUD; after the banner it goes on.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  var MAP_W = 720, SB_X = 720, CELL = 64;
  var HERO = { x: MAP_W / 2, y: 270 };              // the camera centres the hero in the map area

  function sessionOf(variant, ctx) {
    if (variant.session && !ctx.live) return variant.session;
    if (ctx.live) return { boss: BE.session.boss || 'glacius', character: BE.session.character || 'warden', expert: !!BE.session.expert, random: !!BE.session.random };
    return { boss: 'glacius', character: 'warden', expert: false, random: false };
  }
  // the turn-0 scenario (§3 opening moment) handed to BE.hud when it exists
  function startScenario(s) {
    var b = D.bosses[s.boss], c = D.characters[s.character], max = s.expert ? 2400 : 1200;
    var hot = [];
    Object.keys(c.hotbar).forEach(function (k) {
      var v = c.hotbar[k];
      if (D.abilityIndex[v]) hot.push({ slot: +k, ability: v });
      else { var n = 0; c.kit.bag.forEach(function (it) { if (it.id === v) n = it.n; }); hot.push({ slot: +k, item: v, count: n }); }
    });
    return {
      id: 'start', boss: s.boss, mode: s.expert ? 'expert' : 'standard', expert: s.expert, random: s.random, turn: 0, maxTurns: max,
      stage: 1, stages: 6, lairIntel: 0, character: s.character, level: 1, xp: 0, xpNext: D.xpToNext[1],
      hp: c.l1.maxHp, maxHp: c.l1.maxHp, pool: c.l1.pool, maxPool: c.l1.pool, resource: c.resource, gold: 0,
      attributes: c.attributes, region: { name: 'The Heartland', ring: 'R0', biome: 'Heartland Meadow', exclusive: false },
      hotbar: hot, conditions: [], inView: [], trackerCounter: counter(b, s.expert), gateChip: b.tracker.chips[0],
      tracker: [{ kind: 'hunt', text: '◆ ' + huntLine(b, s.expert) }],
      log: [b.arrival + ' ' + BE.fmt(max) + ' turns remain.']
    };
  }
  function huntLine(b, expert) {
    var s = b.objectiveLines[0];
    return /Intel n\/3/.test(s) ? s.replace('Intel n/3', 'Intel 0/3') : s.replace('n/3', '0/' + (expert ? 4 : 3));
  }
  function counter(b, expert) { return b.id === 'pyraxis' ? '0/8' : '0/' + (expert ? 4 : 3); }

  /* ------------------------------------------------------------------ the stand-in world (the camp, 64-px cells) */
  var PROPS = [
    ['prop:campfire', 0, -1], ['terrain:camp_tent', -2, -2], ['terrain:camp_crates', 2, -2], ['npc:trader', 3, -1],
    ['prop:fountain_ready', -3, 1], ['npc:elder_maren', -2, 2],
    ['terrain:heartland_meadow_tree', -5, -3], ['terrain:heartland_meadow_tree', 5, -4], ['terrain:heartland_meadow_tree', -6, 2],
    ['terrain:heartland_meadow_tree', 6, 2], ['terrain:heartland_meadow_tree', 3, 5], ['terrain:heartland_meadow_tree', -4, -6],
    ['terrain:heartland_meadow_tree', 8, -1], ['terrain:heartland_meadow_tree', -9, -1], ['terrain:heartland_meadow_tree', 1, -7],
    ['terrain:heartland_meadow_tree', -1, 7], ['terrain:heartland_meadow_tree', 9, 5], ['terrain:heartland_meadow_tree', -8, 6],
    ['terrain:heartland_meadow_bush', -4, -1], ['terrain:heartland_meadow_bush', 4, 2], ['terrain:heartland_meadow_bush', 1, 4],
    ['terrain:heartland_meadow_bush', -7, -4], ['terrain:heartland_meadow_bush', 7, -6], ['terrain:heartland_meadow_bush', -2, -5],
    ['terrain:heartland_meadow_rock', -3, 4], ['terrain:heartland_meadow_rock', 5, -2], ['terrain:heartland_meadow_rock', 7, 7],
    ['terrain:heartland_meadow_rock', -9, 3], ['terrain:heartland_meadow_rock', 2, -5],
    ['terrain:heartland_meadow_tree', 12, -3], ['terrain:heartland_meadow_tree', 14, 2], ['terrain:heartland_meadow_tree', 11, 6],
    ['terrain:heartland_meadow_tree', 16, -6], ['terrain:heartland_meadow_tree', 17, 4], ['terrain:heartland_meadow_bush', 13, 0],
    ['terrain:heartland_meadow_rock', 15, -1], ['terrain:heartland_meadow_bush', 12, 8], ['terrain:heartland_meadow_tree', 10, -7]
  ];
  function cellXY(i, j) { return { x: HERO.x - CELL / 2 + CELL * i, y: HERO.y - CELL / 2 + CELL * j }; }
  function standInWorld(root, s) {
    var world = BE.at(h('div.hs-world'), 0, 0, 960, 540);
    var inner = BE.at(h('div.hs-wscale'), 0, 0, 960, 540);
    inner.style.transformOrigin = HERO.x + 'px ' + HERO.y + 'px';
    world.appendChild(inner);
    var NX = 32, NY = 19, ox = HERO.x - CELL / 2 - 12 * CELL, oy = HERO.y - CELL / 2 - 9 * CELL;
    var cv = BE.at(h('canvas.hs-ground', { width: NX * 64, height: NY * 64 }), ox, oy, NX * 64, NY * 64);
    inner.appendChild(cv);
    var g = cv.getContext('2d');
    g.imageSmoothingEnabled = false;
    g.fillStyle = '#2F4527'; g.fillRect(0, 0, cv.width, cv.height);
    var imgs = {}, waiting = 2;
    function paint() {
      for (var j = 0; j < NY; j++) for (var i = 0; i < NX; i++) {
        var hsh = BE.hash(i + ':' + j) % 100, img = hsh < 70 ? imgs.a : imgs.b;
        if (img) g.drawImage(img, i * 64, j * 64, 64, 64);
      }
      // the camp's trodden ring around the fire
      var cx = HERO.x - ox, cy = HERO.y - CELL - oy;
      g.globalAlpha = 0.18; g.fillStyle = '#C8A060';
      for (var r = 0; r < 3; r++) { g.beginPath(); g.arc(cx, cy, 150 - r * 40, 0, Math.PI * 2); g.fill(); }
      g.globalAlpha = 1;
    }
    ['a', 'b'].forEach(function (k) {
      BE.loadArt('terrain:heartland_meadow_ground_' + k, function (img) { imgs[k] = img; if (--waiting === 0) paint(); });
    });
    // props, drawn in row order (south over north)
    var list = PROPS.slice().sort(function (p, q) { return p[2] - q[2]; });
    var heroAt = null;
    list.forEach(function (p) {
      if (heroAt === null && p[2] > 0) heroAt = true;
      var c = cellXY(p[1], p[2]);
      inner.appendChild(BE.at(h('div.hs-shadow'), c.x + 14, c.y + 50, 36, 10));
      inner.appendChild(BE.at(BE.art(p[0], { size: 64 }), c.x, c.y));
      if (p[0] === 'npc:elder_maren') inner.appendChild(BE.at(h('div.hs-quest', { text: '!' }), c.x + 28, c.y - 8));
    });
    // the hero, just south of the campfire
    var hc = cellXY(0, 0);
    inner.appendChild(BE.at(h('div.hs-shadow.hero'), hc.x + 12, hc.y + 50, 40, 10));
    var hero = BE.at(BE.art(D.characters[s.character].art, { size: 64 }), hc.x, hc.y);
    inner.appendChild(hero);
    // the fire's glow
    var fc = cellXY(0, -1);
    inner.appendChild(BE.at(h('div.hs-glow'), fc.x - 160, fc.y - 140, 384, 340));
    root.appendChild(world);
    return { world: world, inner: inner, hero: hero };
  }

  /* ------------------------------------------------------------------ the stand-in sidebar (§15.2 rows, turn 0) */
  function standInSidebar(root, sc, ctx) {
    var b = D.bosses[sc.boss], c = D.characters[sc.character], H = ctx.H;
    var sb = BE.at(h('div.SidebarPanel.hs-sidebar.' + b.hunt), SB_X, 0, 240, H);
    function at(el, x, y, w, hh) { sb.appendChild(BE.at(el, x, y, w, hh)); return el; }
    at(U.corruptionBar({ turn: 0, maxTurns: sc.maxTurns, stage: 1, w: 224 }), 8, 8);
    // H2 boss tracker
    var well = at(h('div.InsetPanel.hs-well'), 8, 28, 34, 34);
    var head = BE.art(b.art, { size: 32, crop: 'head' });
    well.appendChild(head);
    var l1 = at(h('div.hs-trk1', h('span.HuntLabel', { text: b.shortName }), U.chip(sc.gateChip, { kind: 'hunt' })), 46, 29);
    var l2 = at(h('div.hs-trk2', U.intelPips(0, 3, b.color), h('span.MicroHuntLabel', { text: sc.trackerCounter })), 46, 47);
    void l1; void l2;
    at(h('div.BodyLabel', h('span', { text: c.name + ' · ' }), h('span.XpLabel', { text: 'Level 1' })), 8, 66);
    at(h('div.BodyLabel', { text: sc.region.name }), 8, 81);
    at(h('div.hs-gold', U.glyph('coin', 'var(--gold)'), h('span.BodyLabel', { text: '0 · Turn 0' })), 8, 96);
    // H6 minimap
    var mm = at(h('div.MinimapFrame.hs-minimap'), 146, 28, 86, 86);
    mm.appendChild(minimapCanvas(b));
    var pool = sc.resource === 'Mana' ? 'mana' : 'energy';
    at(U.bar({ kind: 'hp', value: sc.hp, max: sc.maxHp, text: 'HP ' + sc.hp + '/' + sc.maxHp }), 8, 120);
    at(U.bar({ kind: pool, value: sc.pool, max: sc.maxPool, text: sc.resource.toUpperCase() + ' ' + sc.pool + '/' + sc.maxPool }), 8, 138);
    at(U.regenStrip(0, 4, { kind: pool, w: 224 }), 8, 154);
    at(U.bar({ kind: 'xp', value: 0, max: sc.xpNext, text: 'XP 0/' + sc.xpNext }), 8, 159);
    // H12-13 hotbar
    var hot = {};
    sc.hotbar.forEach(function (o) { hot[o.slot] = o; });
    for (var k = 1; k <= 9; k++) {
      var o = hot[k], opts = { kind: 'hotbar', key: k };
      if (o && o.ability) { var a = D.abilityIndex[o.ability]; opts.ability = o.ability; opts.cost = a.cost; opts.costKind = pool === 'energy' ? 'energy' : 'mana'; }
      else if (o && o.item) { opts.art = D.items[o.item].art || o.item; opts.count = o.count; }
      var x = k <= 5 ? 8 + 46 * (k - 1) : 8 + 46 * (k - 6), y = k <= 5 ? 196 : 242;
      at(U.slot(opts), x, y);
    }
    at(U.waitButton(), 192, 242);
    at(h('div.MicroDimLabel.hs-caption', { text: 'HOVER A SLOT FOR ITS CAPTION' }), 8, 290);
    at(h('div.MicroLabel', { text: 'IN VIEW 0' }), 8, 305);
    var logY = 305 + 13 + 4;
    var log = at(h('div.InsetPanel.hs-log'), 8, logY, 224, H - 42 - logY);
    var line = h('div.HuntLabel.hs-logline', { text: sc.log[0] });
    log.appendChild(line);
    D.commands.forEach(function (cmd, i) {
      var bt = U.button(cmd.label, { kind: 'command', key: cmd.key });
      bt.style.width = '34px';
      at(bt, 8 + 38 * i, H - 36);
    });
    root.appendChild(sb);
    return { sidebar: sb, minimap: mm, log: line, trackerWell: well };
  }
  function minimapCanvas(b) {
    var cv = h('canvas.hs-mm', { width: 84, height: 84 });
    var g = cv.getContext('2d');
    g.fillStyle = '#0C0B10'; g.fillRect(0, 0, 84, 84);
    for (var y = 0; y < 84; y++) for (var x = 0; x < 84; x++) {
      var dx = x - 42, dy = y - 42, d = Math.sqrt(dx * dx + dy * dy) + 4 * Math.sin(x * 0.4) + 3 * Math.cos(y * 0.3);
      if (d < 36) { g.fillStyle = d < 7 ? '#5E7A4A' : '#24202A'; g.fillRect(x, y, 1, 1); }
    }
    g.fillStyle = b.color; g.globalAlpha = 0.45; g.fillRect(60, 14, 12, 10); g.globalAlpha = 1;
    g.fillStyle = '#FFFFFF'; g.fillRect(41, 41, 2, 2);
    return cv;
  }

  /* ------------------------------------------------------------------ the map-area HUD: tracker, banner */
  function mapHud(root, sc, s) {
    var b = D.bosses[sc.boss];
    var trk = BE.at(h('div.hs-tracker.' + b.hunt), 8, 8, 184);
    var row = h('div.hs-trkrow.HuntLabel', { text: sc.tracker[0].text });
    trk.appendChild(row);
    root.appendChild(trk);
    var bw = 480, bx = Math.round((MAP_W - bw) / 2);
    var banner = U.banner([
      { text: 'THE HUNT BEGINS', cls: 'MicroBold2xLabel c-hunt' },
      { text: b.name, cls: 'HeadingLabel' },
      { text: BE.fmt(sc.maxTurns) + ' turns before the world is lost', cls: 'MicroLabel' }
    ], { w: bw });
    banner.classList.add(b.hunt, 'hs-banner');
    if (s.expert || s.random) {
      var chips = h('div.hs-bchips');
      if (s.expert) chips.appendChild(U.chip('EXPERT HUNT', { kind: 'danger' }));
      if (s.random) chips.appendChild(U.chip('HUNTER\'S GAMBLE +10 % XP AND GOLD', { kind: 'tint', color: 'var(--gold)' }));
      banner.appendChild(chips);
    }
    BE.at(banner, bx, 72);
    banner.style.visibility = 'hidden';
    root.appendChild(banner);
    return { tracker: row, banner: banner };
  }

  /* ------------------------------------------------------------------ the Random reveal card */
  function revealCard(root, s) {
    var b = D.bosses[s.boss];
    var card = BE.at(h('div.hs-rev.' + b.hunt), MAP_W / 2 - 88, 262 - 112, 176, 224);
    card.style.transformOrigin = '50% 50%';
    card.appendChild(h('div.ProfileCard.hs-revframe'));
    // the back
    var back = h('div.hs-back');
    var bport = BE.at(h('div.hs-port.hs-cycle'), 22, 8, 132, 132);
    bport.appendChild(BE.at(BE.art('random_card_back', { w: 96, h: 128 }), 16, 0));
    back.appendChild(bport);
    back.appendChild(BE.at(h('div.HeadingLabel.hs-center', { text: 'Random' }), 0, 144, 176));
    back.appendChild(BE.at(h('div.MicroLabel.hs-center', { text: 'LET FATE PICK YOUR QUARRY.' }), 0, 166, 176));
    back.appendChild(BE.at(h('div.MicroDimLabel.hs-center', { text: 'THE BOSS IS DRAWN…' }), 0, 186, 176));
    card.appendChild(back);
    // the face
    var face = h('div.hs-face');
    var fport = BE.at(h('div.hs-port'), 22, 8, 132, 132);
    fport.appendChild(BE.art(b.art, { size: 128 }));
    face.appendChild(fport);
    face.appendChild(BE.at(h('div.HeadingLabel.hs-center', { text: b.name.split(',')[0] }), 0, 144, 176));
    face.appendChild(BE.at(h('div.MicroLabel.hs-center', { text: (b.title || b.biome).toUpperCase() }), 0, 166, 176));
    var chip = BE.at(h('div.hs-gamble', U.chip('HUNTER\'S GAMBLE +10 %', { kind: 'tint', color: 'var(--gold)' })), 0, 186, 176);
    face.appendChild(chip);
    face.style.display = 'none';
    card.appendChild(face);
    var motes = BE.at(h('div.hs-motes'), 88, 74, 0, 0);
    card.appendChild(motes);
    root.appendChild(card);
    return { card: card, back: back, face: face, chip: chip, motes: motes, cycle: bport, boss: b };
  }

  /* ------------------------------------------------------------------ the screen */
  function build(variant) {
    return function (root, ctx) {
      root.classList.add('hs-screen');
      var s = sessionOf(variant, ctx);
      var sc = startScenario(s);
      var parts = null, mark = null;
      // the shared in-run HUD (js/hud.js, screen 5): turn 0 at the Hunter's Camp with the session's boss and hero
      if (BE.hud && typeof BE.hud.render === 'function') {
        try {
          var hud = BE.hud.render(root, { variant: 'start', boss: s.boss, character: s.character, expert: s.expert, size: ctx.W + 'x' + ctx.H });
          parts = { hud: hud };
        } catch (e) { BE.warn('hunt start: BE.hud.render failed (' + (e.message || e) + '); using the stand-in'); parts = null; root.innerHTML = ''; }
      }
      if (!parts) {
        var w = standInWorld(root, s);
        var m = mapHud(root, sc, s);
        var sbp = standInSidebar(root, sc, ctx);
        parts = { world: w.inner, sidebar: sbp.sidebar, minimap: sbp.minimap, log: sbp.log, trackerWell: sbp.trackerWell, tracker: m.tracker, banner: m.banner };
        mark = BE.at(h('div.hs-mark', { text: 'STAND-IN WORLD AND SIDEBAR · js/hud.js (BE.hud) not loaded' }), 8, ctx.H - 22);
        root.appendChild(mark);
      }
      var dim = BE.at(h('div.hs-dim'), 0, 0, 960, ctx.H);
      dim.style.opacity = 0;
      root.appendChild(dim);
      parts.dim = dim;
      // the Random reveal: in the live flow whenever the hunt is Random; in the navigator, its own state
      if (ctx.live ? s.random : variant.reveal) parts.reveal = revealCard(root, s);
      // the run starts with the sidebar off to the right and the view at 2x, so the first frame under the lifting
      // curtain (and the Random reveal) already matches the arrival's first frame
      if (!BE.off()) {
        if (parts.hud) {
          var L = parts.hud.layout;
          BE.body(parts.hud.layers.cam, { pivot: L.ax + 'px ' + L.ay + 'px', round: false }).set('s', 0.5);
          parts.hud.sidebarSpring.snap(240).setTarget(240, true);
          if (parts.hud.maphud.tracker) parts.hud.maphud.tracker.style.visibility = 'hidden';
          if (parts.hud.logBody) parts.hud.logBody.style.visibility = 'hidden';
        } else {
          if (parts.sidebar) BE.body(parts.sidebar).set('x', 240);
          if (parts.world) BE.body(parts.world, { round: false }).set('s', 0.5);
          if (parts.tracker) parts.tracker.style.visibility = 'hidden';
          if (parts.log) parts.log.style.visibility = 'hidden';
        }
      }
      if (parts.reveal) dim.style.opacity = 0.55;
      ctx.parts = parts;
      ctx.sess = s;
    };
  }

  // S12 + S13 + banner + log + tracker + minimap; t0 = now
  function arrival(ctx, p, onDone) {
    var off = BE.off(), calm = BE.calm();
    if (p.hud) {
      // the shared HUD plays the run-start arrival (§16.12): S12 zoom, S13 slam, banner, log line, tracker, minimap
      var hud = p.hud;
      if (hud.logBody) hud.logBody.style.visibility = '';
      if (hud.maphud.tracker) hud.maphud.tracker.style.visibility = '';
      var r = BE.hud.arrive(hud, { delay: 0 }) || {};
      // §3: the opening banner's chips, only when they apply
      var ban = hud.maphud.banner, s = ctx.sess;
      if (ban && (s.expert || s.random)) {
        var chips = h('div.hs-bchips');
        if (s.expert) chips.appendChild(U.chip('EXPERT HUNT', { kind: 'danger' }));
        if (s.random) chips.appendChild(U.chip('HUNTER\'S GAMBLE +10 % XP AND GOLD', { kind: 'tint', color: 'var(--gold)' }));
        ban.appendChild(chips);
        ban.style.height = '';
      }
      ctx.after((r.duration || 2.9) + 0.05, function () { if (onDone) onDone(); });
      return;
    }
    // S12: the view size springs 2 -> 1 (k150 c10) about the hero; the world's scale is 1 / view
    if (p.world) {
      var wb = BE.body(p.world, { round: false });
      if (off) wb.set('s', 1);
      else if (calm) ctx.tween({ from: 2, to: 1, dur: 0.6, ease: BE.ease.smoothstep, update: function (v) { wb.set('s', 1 / v); } });
      else {
        var view = new BE.Spring(K.DEFAULT, { kind: 'value', rest: 1, value: 2 });
        view.setTarget(1, true);
        BE.loop(function () { var v = Math.max(0.2, view.value()); wb.set('s', 1 / v); if (!view.isLive) { wb.set('s', 1); return false; } });
      }
    }
    // S13: the sidebar's target tweens +240 -> 0 over 1.2 s (QUINT out); it follows on 300/1, clamped at rest, stopping
    // dead on the clamp (DH HUD intro: it slides in and slams)
    if (p.sidebar) {
      var sb = BE.body(p.sidebar);
      sb.set('x', 0);
      if (!off) {
        if (calm) { sb.set('x', 240); ctx.tween({ from: 240, to: 0, dur: 0.3, ease: BE.ease.outCubic, update: function (v) { sb.set('x', Math.round(v)); } }); }
        else {
          var sx = sb.spring('s13', 'x', K.HUD, { lo: 0, hi: 240, stopOnClamp: true });
          sx.hold(240);   // held out until the tween starts moving its target
          ctx.after(0.05, function () { BE.tweenTarget(sx, 240, 0, 1.2, BE.ease.outQuint); });
        }
      }
    }
    // the opening banner (DD floor banner: in 0.20 s, letters over 0.3 s, held 2.0 s, out 0.40 s), with S11's pop
    if (p.banner) {
      ctx.after(0.35, function () {
        p.banner.style.visibility = '';
        M.bannerIn(p.banner, [p.banner.firstChild]);
        if (!off) BE.body(p.banner, { pivot: '50% 0%' }).spring('popS', 's', K.DEFAULT).kick(2);
        ctx.after(0.20 + 2.0, function () {
          M.bannerOut(p.banner, false, function () { p.banner.style.visibility = 'hidden'; if (onDone) onDone(); });
        });
      });
    }
    // §3's run-start log line, then the tracker row from the left (SNAP 8 px, 0.08-s fade) and the minimap's pop
    if (p.log) ctx.after(0.55, function () { p.log.style.visibility = ''; M.toastIn(p.log); });
    if (p.tracker) ctx.after(0.65, function () {
      p.tracker.style.visibility = '';
      if (off) return;
      var tb = BE.body(p.tracker); tb.set('opacity', 0);
      ctx.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { tb.set('opacity', v); } });
      tb.spring('snapX', 'x', BE.DD.SNAP).snap(-8).setTarget(0, true);
    });
    if (p.minimap) ctx.after(0.9, function () { M.pop(p.minimap, 'center'); });
  }

  // the Random reveal (≈ 1.5 s), then the card flies into the boss tracker and the arrival starts
  function reveal(ctx, p, then) {
    var r = p.reveal, card = r.card, cb = BE.body(card, { pivot: '50% 50%', round: false });
    var cyc = D.random.cycle, done = false, timers = [], t0 = BE.clock.t;
    function T(t, fn) { var hnd = ctx.after(t, fn); timers.push(hnd); return hnd; }
    // the card back cycles the four boss colours, 0.25 s each (§16.11)
    var cycler = BE.loop(function () {
      if (done) return false;
      var k = Math.floor((BE.clock.t - t0) / 0.25) % 4;
      r.cycle.style.setProperty('--hunt', cyc[k]);
    });
    if (!BE.off()) { cb.spring('inS', 's', K.SLOT).snap(0.6).setTarget(1, true); cb.spring('inR', 'r', K.DEFAULT).kick(BE.sign() * 120); }
    function swap() {
      r.back.style.display = 'none'; r.face.style.display = '';
      motes(r);
    }
    // the flip: scale x 1 -> 0 (0.15 s QUAD in), the face, 0 -> 1 (0.15 s QUAD out) with an 8-px BOUNCE
    T(0.60, function () {
      if (BE.off()) return;
      ctx.tween({ from: 1, to: 0, dur: 0.15, ease: BE.ease.inQuad, update: function (v) { cb.set('sx', Math.max(0.001, v)); } });
    });
    T(0.75, function () {
      swap();
      if (BE.off()) { cb.set('sx', 1); return; }
      ctx.tween({ from: 0, to: 1, dur: 0.15, ease: BE.ease.outQuad, update: function (v) { cb.set('sx', Math.max(0.001, v)); } });
      cb.spring('bounceY', 'y', BE.DD.BOUNCE).kick(-554);
    });
    r.chip.style.visibility = 'hidden';
    T(0.90, function () { r.chip.style.visibility = ''; M.slam(r.chip, 1.6, 0); });
    function finish() {
      if (done) return; done = true;
      cycler.stop();
      timers.forEach(function (x) { x.cancel(); });
      // shown as it ends: face up, the chip in
      r.back.style.display = 'none'; r.face.style.display = ''; r.chip.style.visibility = '';
      cb.set('sx', 1);
      // the card flies into the boss tracker's well (its final place, as the sidebar slams in) and fades
      var to = { x: SB_X + 8 + 17, y: 28 + 17 };
      var cx = parseInt(card.style.left, 10) + 88, cy = parseInt(card.style.top, 10) + 112;
      if (!BE.off()) {
        cb.spring('flyX', 'x', K.DEFAULT).setTarget(to.x - cx, true);
        cb.spring('flyY', 'y', K.DEFAULT).setTarget(to.y - cy, true);
        cb.spring('flyS', 's', K.DEFAULT).setTarget(34 / 132, true);
      }
      ctx.tween({ from: 1, to: 0, delay: 0.25, dur: 0.3, update: function (v) { cb.set('opacity', v); }, done: function () { card.remove(); } });
      ctx.tween({ from: +p.dim.style.opacity || 0.55, to: 0, dur: 0.3, update: function (v) { p.dim.style.opacity = v; } });
      if (then) then();
    }
    T(1.5, finish);
    return finish;
  }
  function motes(r) {
    if (BE.off()) return;
    var box = r.motes, col = r.boss.color, list = [];
    for (var i = 0; i < 24; i++) {
      var a = (i / 24) * Math.PI * 2 + BE.randRange(-0.12, 0.12), sp = BE.randRange(120, 260);
      var el = h('i', { style: { background: col } });
      box.appendChild(el);
      list.push({ el: el, x: 0, y: 0, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp - 60, life: BE.randRange(0.45, 0.75), t: 0 });
    }
    BE.loop(function (dt) {
      var alive = false;
      list.forEach(function (m) {
        if (m.t >= m.life) return;
        alive = true;
        m.t += dt; m.vy += 500 * dt; m.x += m.vx * dt; m.y += m.vy * dt;
        m.el.style.transform = 'translate(' + Math.round(m.x) + 'px,' + Math.round(m.y) + 'px)';
        m.el.style.opacity = Math.max(0, 1 - m.t / m.life).toFixed(2);
      });
      if (!alive) { box.innerHTML = ''; return false; }
    });
  }

  function enter(ctx) {
    var p = ctx.parts;
    if (!p) return;
    var finished = false, leaving = false;
    function goOn() {
      if (!ctx.live || leaving) return;
      leaving = true;
      ctx.go('in_run_hud', { via: 'cut' });
    }
    function startArrival() { arrival(ctx, p, function () { finished = true; ctx.after(0.3, goOn); }); }
    var skipReveal = null;
    if (p.reveal) skipReveal = reveal(ctx, p, function () { skipReveal = null; startArrival(); });
    else startArrival();
    // input: the first key or click skips the reveal; after it, the mockup goes on to the in-run HUD
    function press() {
      if (skipReveal) { skipReveal(); return true; }
      if (ctx.live) { goOn(); return true; }
      return false;
    }
    ctx.onKey(function (e) { if (/^(Shift|Control|Alt|Meta)$/.test(e.key)) return false; return press(); });
    ctx.root.addEventListener('pointerdown', press);
    void finished;
  }

  var CAP = ' The run at turn 0 at the Hunter\'s Camp (stand-in world and sidebar until js/hud.js provides BE.hud; every §15.2 row at turn-0 values: CORRUPTION 0/1200 · STAGE 1/6, the boss tracker, Level 1, full HP and pool, the seeded hotbar).';
  BE.screen({
    num: 4, slug: 'hunt_start', title: 'Hunt start (S5)', live: 'arrival', arrive: 'none',
    states: [
      { id: 'random_flip', label: 'Random card mid-flip', at: 0.73,
        caption: 'The Random reveal (§16.11): the face-down card over the dimmed world, its frame cycling the four boss colours (0.25 s each), frozen at 0.73 s with scale x passing 0 (1 -> 0 in 0.15 s, QUAD in); then the face (Pyraxis here), 24 motes, the 8-px bounce, the Hunter\'s Gamble chip stamping in at 0.9 s, and the card flies into the boss tracker. Replay (R) plays the whole beat into the arrival.' + CAP,
        build: build({ reveal: true, session: { boss: 'pyraxis', character: 'ranger', expert: false, random: true } }), enter: enter },
      { id: 'arrival_zoom', label: 'Arrival: zoomed-out view (0.15 s)', at: 0.15,
        caption: 'The first beat of the arrival, frozen at 0.15 s: the view still zoomed out (S12: the view size springs 2x -> 1x on 150/10 about the hero; the fog edge of the explored camp shows) and the sidebar sliding in from +240 px (S13). The banner and the log line follow.' + CAP,
        build: build({ noReveal: true }), enter: enter },
      { id: 'arrival_slide', label: 'Arrival: sidebar sliding, banner typing (0.45 s)', at: 0.45,
        caption: 'Mid-arrival, frozen at 0.45 s: the view has sprung in, the sidebar is still sliding in (its target tweened over 1.2 s, QUINT out; it slams on the clamp), "THE HUNT BEGINS" types in (DD floor banner: in 0.20 s, letters over 0.3 s) and §3\'s run-start log line has appeared.' + CAP,
        build: build({ noReveal: true }), enter: enter },
      { id: 'arrival', label: 'Arrival', at: 1.9,
        caption: 'Arrival, frozen at 1.9 s: the zoomed-out view has sprung in (S12: 2x -> 1x on 150/10 about the hero, 0.77x at 0.27 s), the sidebar slid in from +240 px and slammed (S13: 300/1 clamped, QUINT-out target over 1.2 s), "THE HUNT BEGINS" (Glacius, the Rimeback · 1,200 turns before the world is lost), §3\'s run-start log line (the arrival line + "1,200 turns remain."), the objective tracker row and the minimap pop. Replay (R) to watch it.' + CAP,
        build: build({ noReveal: true }), enter: enter }
    ]
  });
})();
