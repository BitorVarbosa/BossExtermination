/* =====================================================================================================================
   Screen 7 · Inspect — GDD §15.4 (Inspect), §11.11 (the creature-dependent wording, shared with the tooltip through
   BE.tips.lines), §12.2-12.3 and §12.8 (Glacius, the Frost Obelisk), §7.7 (level gap), §7.17 (threat), §15.9 row 7,
   §16.11 (DD's fast window motion), §17.3 (plates and shadows).
   The LEFT-docked window (200 x min(H − 16, 412) at (8, 8); the 16-px title bar; content 180 x 376 at (18, 34): a
   172-px text column that scrolls behind a 6-px scroll bar, 15 px a wheel line) over the in-run HUD with its free rect
   narrowed by the dock. Content, top to bottom (DD inspect_window.gd, BE lines): the portrait row (68 x 68 well, the
   64-px sprite, name, level badge in the gap tone, rank word, state word, distance), the disposition line, the threat
   line, the HP bar and defence line, the level-gap line, then BOSS / STRUCTURE, ATTACKS (§8.9's format, predicted
   against the hero), PASSIVES, RESISTS, CONDITIONS, BEHAVIOR (§11.11's sentences), REWARD (XP as granted), LORE.
   Motion: DD's in-run window (fade 0.08 s + SNAP from 4 px; the portrait well BOUNCEs; sections 0.03 s apart, rows
   0.02 s apart, nothing after 0.10 s); the inspected entity takes the DH hover kick (S1-S4) as the look bracket pops;
   Tab inspects the next hostile in In-view order (the page SNAPs from 6 px); the wheel scrolls on DD's SNAP spring.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui, M = BE.motion;
  function need(src) { if (document.querySelector('script[src="' + src + '"]')) return; var s = document.createElement('script'); s.src = src; s.async = false; document.head.appendChild(s); }
  if (!BE.hud) need('js/hud.js');
  if (!BE.tips) need('js/tooltips.js');

  var WIN_W = 200, TEXT_W = 172, DOT = ' · ';
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function bayer(x, y) { return (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16; }

  /* =================================================================== what each page shows */
  // Creature pages start from BE.tips' scenario-A models (the tooltip's own numbers) and add Inspect's extra lines.
  var BEHAVIOR = {
    brute: 'Brute: closes in and uses its special attacks; enrages below half health.',
    skirmisher: 'Skirmisher: keeps its distance, nets and spits from 4 cells; bites when cornered.',
    perception: 'Notices you within 7 cells, or 2 through cover; forgets you after 10 turns.',
    home: 'Roams within 6 cells of its home; gives up a chase 14 cells from home.'
  };
  var PAGES = {
    owlbear: function () {
      var m = BE.tips.model('owlbear');
      return { kind: 'creature', m: m, art: 'owlbear', ent: 'owlbear', defense: 'Armor 0 · Guard 0 · Evasion 0%',
        behavior: [BE.tips.lines.disposition(m).text + ' ' + BEHAVIOR.brute, BEHAVIOR.perception, BEHAVIOR.home],
        lore: 'It doesn\'t start fights. It finishes them.' };
    },
    ogre_brute: function () {
      var m = BE.tips.model('ogre_brute', { distance: 1 });
      return { kind: 'creature', m: m, art: 'ogre_brute', ent: 'ogre_brute', defense: 'Armor 1 (5%) · Guard 0 · Evasion 0%',
        behavior: [BE.tips.lines.disposition(m).text + ' ' + BEHAVIOR.brute, BEHAVIOR.perception, BEHAVIOR.home],
        lore: 'It smells you before it sees you, and it is always hungry.' };
    },
    skull_spider: function () {
      var m = BE.tips.model('skull_spider', { distance: 5 });
      return { kind: 'creature', m: m, art: 'skull_spider', ent: 'skull_spider', defense: 'Armor 0 · Guard 0 · Evasion 5%',
        behavior: [BE.tips.lines.disposition(m).text + ' ' + BEHAVIOR.skirmisher, BEHAVIOR.perception, BEHAVIOR.home],
        lore: 'It webs you first and bites later.' };
    },
    // Glacius at A's boss fight (the HUD's boss variant: stage 3, Lair Intel 3/3, 2 cells, the hero L7 with Chilled 3).
    // Predictions (§7.17): L7 vs L15 is gap 8, capped at ×1.4; Chilled 3 is −15 % Cold resistance (×1.15); Armor 3
    // cuts physical hits 15 %. Frost Breath 36.0 → 58 · Glacial Grip 19.4 → 31 · Rimefang 22.2 → 36 · Tail Sweep 16.6 → 20.
    glacius: function () {
      return { kind: 'boss', art: 'glacius', ent: 'glacius', name: 'Glacius, the Rimeback', level: 15, tone: 'deadly', rank: 'Boss', chips: [['WARDED', 'hunt']],
        state: ['HUNTING YOU', 'danger'], distance: 2, hp: 484, maxHp: 484, bar: 'hunt',
        lines: [{ text: 'Hostile: hunts you once it notices you.', color: 'disp-hostile' }, { text: 'Can hit you for 58 next turn (Frost Breath).', color: 'danger' }],
        defense: 'Armor 10 (50%) · Guard 5 · Evasion 0%', gap: { text: 'Its level: −40% to your hits, +40% to its own.', color: 'gap-deadly' },
        sections: [
          { header: 'BOSS', hunt: true, rows: [
            { text: 'Warded: immune while 2 Frost Obelisks stand.', color: 'hunt' },
            { text: 'Every hit and harmful condition is cancelled: shatter the obelisks first (1/3).', color: 'text-muted' },
            { text: 'Hardened Scales: Guard 5 (stage 3); 6 at stage 4.', color: 'hunt' },
            { text: 'Lair Intel 3/3: its lair is marked on your map.', color: 'hunt' },
            { text: 'At half health, ITS SCALES CRACK: Armor 5, Cold Presence reaches 4 cells and burns 6, Frost Breath every 3 turns.', color: 'text-muted' },
            { text: 'Expert rule (Rime Shell): not in a Standard hunt.', color: 'text-dim' }] },
          { header: 'ATTACKS', rows: [
            { parts: ['Glaciate · self · ', { text: 'Guard +5, −1 a turn', color: 'guard' }, ' · when you close in'] },
            { parts: ['Frost Breath · cone 3 · hits you for ', { text: '58 Cold', el: 'cold', noIcon: true }, ' + Chilled ×2 · ', { text: 'winding up', color: 'danger' }] },
            { parts: ['Glacial Grip · range 2-5 · hits you for ', { text: '31 Cold', el: 'cold', noIcon: true }, ' + Chilled ×3'] },
            { parts: ['Tail Sweep · around it · hits you for ', { text: '20 Slashing', el: 'slashing', noIcon: true }, ' + push 2'] },
            { parts: ['Rimefang · melee · hits you for ', { text: '36 Cold', el: 'cold', noIcon: true }] }] },
          { header: 'PASSIVES', rows: [
            { text: 'Cold Presence: within 3 cells you gain Chilled ×1 each turn; 3 Cold if adjacent.', color: 'warning' },
            { text: 'Thorny 2: an adjacent attacker\'s basic hit that draws blood takes 2 back.', color: 'warning' }] },
          { header: 'RESISTS', rows: [{ parts: [{ text: 'Cold 100%', el: 'cold', noIcon: true }, DOT, { text: 'Fire −30%', el: 'fire', noIcon: true }] }] },
          { header: 'CONDITIONS', rows: [{ text: 'none: the ward refuses them.', color: 'text-muted' }] },
          { header: 'BEHAVIOR', rows: [
            { text: 'Hostile: hunts you once it notices you. Boss: guards itself when you close in, then breathes, grips and sweeps.' },
            { text: 'Notices you within 7 cells; never leaves the Frozen Wastes; after 10 turns without you it walks back to its lair.', color: 'text-muted' }] },
          { header: 'REWARD', rows: [{ text: 'Its death wins the hunt (no XP, no drop).', color: 'gold' }] },
          { header: 'LORE', rows: [{ text: 'Little blood under a great deal of ice. The cold walks a step ahead of it.', color: 'text-muted' }] }
        ] };
    },
    // a Frost Obelisk of scenario A (§12.3, §12.8, §15.6): L13 Strong structure, 573 HP, Armor 2, 1/3 destroyed
    frost_obelisk: function () {
      return { kind: 'structure', art: 'frost_obelisk', ent: 'frost_obelisk', name: 'Frost Obelisk', level: 13, tone: 'hard', rank: 'Strong', chips: [['STRUCTURE', 'hunt']],
        state: null, distance: 3, hp: 573, maxHp: 573, bar: 'hunt',
        lines: [{ text: 'Shields Glacius while it stands (1/3 destroyed).', color: 'hunt' }, { text: 'Aura: Chilled ×1 within 2 cells each turn.', color: 'warning' },
          { text: 'Guarded by 2 Frost Owlbears: striking it provokes them.', color: 'disp-passive' }],
        defense: 'Armor 2 (10%) · Guard 0 · Evasion 0%', gap: { text: 'Its level: −30% to your hits, +30% to its own.', color: 'gap-hard' },
        sections: [
          { header: 'STRUCTURE', hunt: true, rows: [
            { text: 'One of 3 Frost Obelisks: Glacius stays WARDED until all of them fall.', color: 'hunt' },
            { text: 'Blocks movement, not sight. Damage stays: it never heals.', color: 'text-muted' }] },
          { header: 'PASSIVES', rows: [{ text: 'Rime Field (aura, 2 cells): Chilled ×1 each turn: Dexterity −1 and Cold resistance −5% a stack, up to 5.', color: 'warning' }] },
          { header: 'RESISTS', rows: [{ parts: [{ text: 'Cold 100%', el: 'cold', noIcon: true }, DOT, { text: 'Fire −30%', el: 'fire', noIcon: true }] }] },
          { header: 'BEHAVIOR', rows: [
            { text: 'Never moves or attacks: it ticks its aura and waits.' },
            { text: 'Hitting it alerts and provokes both Frost Owlbears, wherever they are; they stay within 2 cells of it.', color: 'text-muted' }] },
          { header: 'REWARD', rows: [{ parts: [{ text: '19 XP', color: 'xp' }, DOT, { text: '+1 Lair Intel', color: 'hunt' }, DOT, 'Drops: gold ×2 · an elite item (item level 13)'] }] },
          { header: 'LORE', rows: [{ text: 'A rune-cut pillar of blue ice. Three stones of frost keep Glacius from harm.', color: 'text-muted' }] }
        ] };
    }
  };
  // In-view order (Tab / Shift+Tab inspect the next / previous hostile, DD)
  var CYCLE = { A: ['ogre_brute', 'skull_spider', 'owlbear'] };

  // a creature page from a BE.tips model (§11.11 wording, shared with the world tooltip)
  function creaturePage(p) {
    var T = BE.tips, L = T.lines, m = p.m;
    var tone = T.gapTone(m.level, m.heroLevel);
    var stateWord = L.stateWord(m), disp = L.DISPOSITIONS[m.disposition || 'hostile'];
    var stateColor = /HUNTING|PROVOKED|CORNERED/.test(stateWord) ? 'danger' : /SEARCHING|EVADING/.test(stateWord) ? 'warning' : /UNAWARE/.test(stateWord) ? 'text-muted' : disp.color;
    var gap = m.level - m.heroLevel, gapLine = null;
    if (Math.abs(gap) > 3) { var k = Math.min(40, 10 * (Math.abs(gap) - 3)); gapLine = gap > 0 ? { text: 'Its level: −' + k + '% to your hits, +' + k + '% to its own.', color: 'gap-' + tone } : { text: 'Its level: +' + k + '% to your hits, −' + k + '% to its own.', color: 'gap-' + tone }; }
    var sections = [];
    if (m.attacks && m.attacks.length) sections.push({ header: 'ATTACKS', rows: m.attacks.map(L.attack) });
    if (m.passives && m.passives.length) sections.push({ header: 'PASSIVES', rows: m.passives.map(function (x) { return { text: x, color: 'warning' }; }) });
    sections.push({ header: 'RESISTS', rows: [m.resists && m.resists.length ? { parts: L.resists(m.resists).parts.slice(1) } : { text: 'none', color: 'text-muted' }] });
    sections.push({ header: 'BEHAVIOR', rows: p.behavior.map(function (b, i) { return { text: b, color: i ? 'text-muted' : null }; }) });
    sections.push({ header: 'REWARD', rows: [L.reward(m)] });
    sections.push({ header: 'LORE', rows: [{ text: p.lore, color: 'text-muted' }] });
    return { kind: 'creature', art: p.art, ent: p.ent, name: m.name, level: m.level, tone: tone, rank: L.rankWord(m) ? L.rankWord(m).charAt(0) + L.rankWord(m).slice(1).toLowerCase() : null,
      chips: [], state: stateWord ? [stateWord, stateColor] : null, distance: m.distance, hp: m.hp, maxHp: m.maxHp, bar: 'hp',
      lines: [L.disposition(m), L.threat(m)], defense: p.defense, gap: gapLine, sections: sections };
  }
  function page(id) { var p = PAGES[id](); return p.kind === 'creature' && p.m ? creaturePage(p) : p; }

  /* =================================================================== the window content */
  function col(c) { return BE.tips.color(c); }
  function buildContent(P) {
    var T = BE.tips, wrap = h('div.ins-content'), parts = [];
    // portrait row: the 68 x 68 well with the 64-px sprite, then name / level / state / distance
    var row = h('div.ins-portrait');
    var well = h('div.InsetPanel.ins-well', BE.art(P.art, { size: 64, label: P.name }));
    row.appendChild(well);
    var names = h('div.ins-names');
    names.appendChild(h('div.HeadingLabel.ins-name', { text: P.name }));
    var lv = h('div.ins-lvrow', T.levelBadge(P.level, P.tone));
    if (P.rank) lv.appendChild(h('span.BodyLabel.ins-rank', { text: P.rank }));
    names.appendChild(lv);
    if (P.chips && P.chips.length) {
      var chips = h('div.ins-chips');
      P.chips.forEach(function (c) { chips.appendChild(U.chip(c[0], { kind: c[1] === 'hunt' ? 'hunt' : 'tint', color: c[1] === 'hunt' ? null : col(c[1]) })); });
      names.appendChild(chips);
    }
    if (P.state) names.appendChild(h('div.MicroBoldLabel.ins-state', { text: P.state[0], style: { color: col(P.state[1]) } }));
    if (P.distance != null) names.appendChild(h('div.MutedLabel.ins-dist', { text: P.distance + (P.distance === 1 ? ' cell away' : ' cells away') }));
    row.appendChild(names);
    wrap.appendChild(row);
    parts.push([well, names]);
    // lines, HP bar, defence, level gap
    var top = h('div.ins-block');
    (P.lines || []).forEach(function (l) { top.appendChild(T.row(l)); });
    var bar = U.bar({ kind: P.bar === 'hunt' ? 'hunt' : 'hp', value: P.hp, max: P.maxHp, w: TEXT_W, text: 'HP ' + P.hp + '/' + P.maxHp });
    bar.classList.add('ins-hp');
    top.appendChild(bar);
    top.appendChild(T.row({ text: P.defense, color: 'text-muted' }));
    if (P.gap) top.appendChild(T.row(P.gap));
    wrap.appendChild(top);
    parts.push(Array.prototype.slice.call(top.children));
    // sections
    (P.sections || []).forEach(function (s) {
      var sec = h('div.ins-sec');
      var hd = h('div.SectionHeader.ins-sh', { text: s.header });
      if (s.hunt) hd.style.color = 'var(--hunt)';
      sec.appendChild(hd);
      s.rows.forEach(function (r) { sec.appendChild(T.row(r)); });
      wrap.appendChild(sec);
      parts.push([sec]);
    });
    wrap._parts = parts;
    return wrap;
  }

  /* =================================================================== the HUD world additions */
  // A Frost Obelisk is not in the HUD's scenario-A model: this screen draws it on its cell with §17.3's dashed plate in
  // the boss colour and its L shadow, its world HP bar, the 2 Frost Owlbear guards (amber plates) and the structure's
  // radius-5 Frozen Wastes patch (ground and obstacle looks swapped), under the HUD's fog and tint.
  function plateCanvas(kind, col, dashed, shadow) {
    var c = document.createElement('canvas'); c.width = 128; c.height = 144;
    var g = c.getContext('2d');
    var sh = shadow || [84, 18];
    g.fillStyle = '#000';
    for (var y = 0; y < 144; y++) for (var x = 0; x < 128; x++) {
      var dx = (x + 0.5 - 64) / (sh[0] / 2), dy = (y + 0.5 - 118) / (sh[1] / 2);
      if (dx * dx + dy * dy <= 1 && bayer(x, y) < 0.5) g.fillRect(x, y, 1, 1);
    }
    if (kind) {
      var a = 52, b = 15, per = Math.PI * (3 * (a + b) - Math.sqrt((3 * a + b) * (a + 3 * b)));
      g.fillStyle = col;
      for (var yy = 0; yy < 144; yy++) for (var xx = 0; xx < 128; xx++) {
        var px = xx + 0.5 - 64, py = yy + 0.5 - 114;
        var o = (px * px) / (a * a) + (py * py) / (b * b), n = (px * px) / ((a - 4) * (a - 4)) + (py * py) / ((b - 4) * (b - 4));
        if (o > 1 || n <= 1) continue;
        if (dashed) { var ang = Math.atan2(py / b, px / a); if (ang < 0) ang += 2 * Math.PI; if (Math.floor(ang / (2 * Math.PI) * per / 12) % 2) continue; }
        g.fillRect(xx, yy, 1, 1);
      }
    }
    c.style.width = '64px'; c.style.height = '72px';
    return c;
  }
  function addOccupant(hud, o) {
    var cam = hud.layers.cam, entLayer = cam.querySelector('.hud-entities');
    var r = hud.cell(o.at[0], o.at[1]);
    var wrap = BE.at(h('div.hud-ent.hud-ent-' + o.kind, { data: { ent: o.id } }), r.x, r.y, 64, 64);
    wrap.style.zIndex = o.kind === 'structure' ? 3 : 4;
    var plate = BE.at(h('div.hud-plate'), 0, 0, 64, 72);
    plate.appendChild(plateCanvas(o.plate, o.plateColor, o.dashed, o.shadow));
    wrap.appendChild(plate);
    var sprite = BE.art(o.art, { size: 64, label: o.name, short: o.short, flip: o.flip });
    sprite.classList.add('hud-sprite');
    wrap.appendChild(sprite);
    entLayer.appendChild(wrap);
    var rig = BE.hover.entity(sprite, { kind: o.kind === 'structure' ? 'creature' : 'creature', bind: false });
    BE.body(plate, { pivot: '50% 79.2%' }).attach('entTilt', 'r', rig.tilt);
    if (o.hpBar) {
      var bar = BE.at(h('div.hud-whp' + (o.kind === 'structure' ? '.boss' : '')), r.x + 2, r.y + 54, 60, 6);
      bar.appendChild(h('div.fill', { style: { width: '58px' } }));
      hud.layers.overlays.appendChild(bar);
    }
    if (o.bob) {
      var ph = (o.at[0] * 0.37 + o.at[1] * 0.71) % 2.4;
      BE.idle(function (t) { if (BE.off()) return; BE.body(sprite).set('y', -Math.round(0.5 - 0.5 * Math.cos(2 * Math.PI * (t + ph) / 2.4))); }, wrap);
    }
    hud.entities[o.id] = { def: o, el: wrap, sprite: sprite, plate: plate, rig: rig, rect: r };
    return hud.entities[o.id];
  }
  // the structure's radius-5 patch of the Frozen Wastes (§10, §12.4): ground drawn over the HUD's terrain with a Bayer
  // edge, fog kept on explored cells out of view, obstacle looks swapped (the Frozen Wastes have no bushes)
  function frozenPatch(hud, at, radius) {
    var m = hud.model, cam = hud.layers.cam, terr = hud.terrain;
    var R = hud.range, x0 = parseFloat(terr.style.left), y0 = parseFloat(terr.style.top);
    var c = document.createElement('canvas'); c.width = terr.width; c.height = terr.height; c.className = 'hud-terrain ins-patch';
    BE.at(c, x0, y0, parseFloat(terr.style.width), parseFloat(terr.style.height));
    cam.insertBefore(c, terr.nextSibling);
    var g = c.getContext('2d'); g.imageSmoothingEnabled = false;
    var imgs = {}, left = 2;
    function inFov(i, j) { return i * i + j * j <= 42; }
    function paint() {
      for (var j = R.j0; j <= R.j1; j++) for (var i = R.i0; i <= R.i1; i++) {
        if (!m.explored(i, j)) continue;
        var d = Math.sqrt((i - at[0]) * (i - at[0]) + (j - at[1]) * (j - at[1]));
        if (d > radius + 1) continue;
        var tx = (i - R.i0) * 128, ty = (j - R.j0) * 128;
        var img = ((i * 7 + j * 13) & 1) ? imgs.a : imgs.b;
        // the patch fades over its last cell with a 2-texel Bayer dither
        for (var py = 0; py < 128; py += 2) for (var px = 0; px < 128; px += 2) {
          var cx = i + (px + 1) / 128 - 0.5 - at[0], cy = j + (py + 1) / 128 - 0.5 - at[1], dd = Math.sqrt(cx * cx + cy * cy);
          var k = Math.max(0, Math.min(1, radius + 0.5 - dd));
          if (k <= bayer(px >> 1, py >> 1)) continue;
          if (img) g.drawImage(img, px, py, 2, 2, tx + px, ty + py, 2, 2);
          else { g.fillStyle = '#9AAEBD'; g.fillRect(tx + px, ty + py, 2, 2); }
          if (!inFov(i, j)) { g.fillStyle = 'rgba(12,11,16,0.46)'; g.fillRect(tx + px, ty + py, 2, 2); }
        }
      }
      // obstacle looks inside the patch
      Object.keys(hud.obstacles).forEach(function (key) {
        var p = key.split(',').map(Number), ob = hud.obstacles[key];
        if (Math.sqrt((p[0] - at[0]) * (p[0] - at[0]) + (p[1] - at[1]) * (p[1] - at[1])) > radius) return;
        var look = ob.look === 'bush' ? 'rock' : ob.look;
        if (/^camp_/.test(look)) return;
        var art = BE.art('terrain:frozen_wastes_' + look, { size: 64, short: look.toUpperCase() });
        ob.el.replaceChild(art, ob.sprite); ob.sprite = art; ob.rig = null;
      });
    }
    function done() { if (--left === 0) paint(); }
    BE.loadArt('terrain:frozen_wastes_ground_a', function (img) { imgs.a = img; done(); });
    BE.loadArt('terrain:frozen_wastes_ground_b', function (img) { imgs.b = img; done(); });
    return c;
  }
  // the look bracket on the inspected entity (DD look mode: info colour, 10-px arms, 2 px)
  function lookBracket(hud, rect) {
    var el = BE.at(h('div.hud-bracket.hud-hover.ins-look', { style: { '--bc': 'var(--info)' } }), rect.x, rect.y, 64, 64);
    ['tl', 'tr', 'bl', 'br'].forEach(function (k) { var c = h('i.' + k); c.style.width = '10px'; c.style.height = '10px'; c.style.borderWidth = '2px'; el.appendChild(c); });
    hud.layers.overlays.appendChild(el);
    return el;
  }

  /* =================================================================== the window */
  function buildInspect(root, ctx, cfg) {
    var hud = BE.hud.render(root, { scenario: 'A', variant: cfg.variant || null, size: ctx.W + 'x' + ctx.H, docks: { left: WIN_W }, toasts: [] });
    ctx.hud = hud;
    if (cfg.obelisk) {
      frozenPatch(hud, [3, -2], 5);
      addOccupant(hud, { id: 'frost_obelisk', kind: 'structure', art: 'frost_obelisk', short: 'OBELISK', name: 'Frost Obelisk', at: [3, -2], plate: true, plateColor: '#8FE6FF', dashed: true, shadow: [112, 22], hpBar: true });
      addOccupant(hud, { id: 'guard_a', kind: 'creature', art: 'frost_owlbear', name: 'Frost Owlbear', at: [2, -3], plate: true, plateColor: '#E8DC3C', bob: true });
      addOccupant(hud, { id: 'guard_b', kind: 'creature', art: 'frost_owlbear', name: 'Frost Owlbear', at: [3, 0], plate: true, plateColor: '#E8DC3C', bob: true, flip: true });
    }
    var hh = Math.min(ctx.H - 16, 412);
    var win = U.gameWindow({ dock: 'left', w: WIN_W, h: hh, title: 'Inspect', focused: true, footer: 'TAB NEXT · ESC CLOSE' });
    win.classList.add('ins-window');
    // "INSPECT · V": the title and its key cap, like the Quest Log (L), Messages (P) and World Map (M) title bars
    var lab = win.bar.firstChild;
    if (lab) lab.parentNode.insertBefore(U.keycap('V'), lab.nextSibling);
    hud.layers.windows.appendChild(win);
    var contentH = hh - 36;
    var view = BE.at(h('div.ins-view'), 5, 5, 180, contentH - 15);
    win.body.insertBefore(view, win.body.firstChild);
    var sb = BE.at(h('div.ListScrollBar.ins-sb', h('div.grabber')), 174, 0, 6, contentH - 15);
    view.appendChild(sb);
    var I = { hud: hud, win: win, view: view, sb: sb, ctx: ctx, cfg: cfg, id: cfg.target, scroll: 0, content: null, open: true };
    setPage(I, cfg.target, 0);
    // a state scrolled to the end of the page (BEHAVIOR, REWARD, LORE in view), on whole 15-px wheel lines
    if (cfg.scrollEnd) {
      var max = Math.max(0, I.content.offsetHeight - I.view.offsetHeight);
      I.scroll = Math.min(max, Math.ceil(max / 15) * 15);
      BE.body(I.content).spring('scrollY', 'y', BE.DD.SNAP).hold(-I.scroll);
      updateBar(I);
    }
    if (!ctx.static || ctx.live) wire(I);
    return I;
  }
  function setPage(I, id, side) {
    I.id = id;
    if (I.content) I.content.remove();
    var P = page(id);
    var c = buildContent(P);
    c.style.width = TEXT_W + 'px';
    I.view.insertBefore(c, I.sb);
    I.content = c;
    I.P = P;
    I.scroll = 0;
    var sp = BE.body(c).spring('scrollY', 'y', BE.DD.SNAP); sp.snap(0); sp.setTarget(0, true);
    updateBar(I);
    if (side) {
      if (!BE.off()) { var b = BE.body(c); b.set('opacity', 0); BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } }); b.spring('tabX', 'x', BE.DD.SNAP).snap(6 * side).setTarget(0, true); }
      look(I, true);
    }
  }
  function updateBar(I) {
    var vh = I.view.offsetHeight, ch = I.content.offsetHeight, g = I.sb.firstChild;
    var frac = Math.min(1, vh / Math.max(1, ch));
    I.sb.style.visibility = frac >= 1 ? 'hidden' : '';
    var gh = Math.max(16, Math.round(vh * frac));
    g.style.height = gh + 'px';
    g.style.top = Math.round((vh - gh) * (I.scroll / Math.max(1, ch - vh))) + 'px';
  }
  function scrollBy(I, dy) {
    var max = Math.max(0, I.content.offsetHeight - I.view.offsetHeight);
    I.scroll = Math.max(0, Math.min(max, I.scroll + dy));
    BE.body(I.content).spring('scrollY', 'y', BE.DD.SNAP).setTarget(-I.scroll, true);
    updateBar(I);
  }
  // the inspected entity: the look bracket pops (S11) and its sprite takes the DH hover kick (S1-S4)
  function look(I, kick) {
    var hud = I.hud, e = hud.entities[I.P.ent];
    if (I.bracket) { I.bracket.remove(); I.bracket = null; }
    // the In-view row of the inspected creature lights
    Array.prototype.forEach.call(hud.layers.sidebar.querySelectorAll('.hud-iv-row'), function (r) { r.classList.toggle('hover', r.getAttribute('data-ent') === I.P.ent); });
    if (!e) return;
    I.bracket = lookBracket(hud, e.rect);
    if (kick) { M.pop(I.bracket, 'center', 2); if (e.rig) e.rig.enter(1); }
  }
  function wire(I) {
    I.view.addEventListener('wheel', function (e) { e.preventDefault(); scrollBy(I, (e.deltaY > 0 ? 1 : -1) * 15 * 3); }, { passive: false });
    I.ctx.onKey(function (e) {
      if (e.key === 'Tab') {
        var list = CYCLE.A, i = list.indexOf(I.id);
        if (i < 0) return true;
        var n = list[(i + (e.shiftKey ? list.length - 1 : 1)) % list.length];
        setPage(I, n, e.shiftKey ? -1 : 1);
        if (e.preventDefault) e.preventDefault();
        return true;
      }
      if (e.key === 'ArrowDown' || e.key === 'PageDown') { scrollBy(I, e.key === 'PageDown' ? 150 : 15); return true; }
      if (e.key === 'ArrowUp' || e.key === 'PageUp') { scrollBy(I, e.key === 'PageUp' ? -150 : -15); return true; }
      if (e.key === 'Escape' || (e.key || '').toLowerCase() === 'v') {
        if (I.open) { I.open = false; M.windowClose(I.win, function () { I.win.style.visibility = 'hidden'; }); if (I.bracket) I.bracket.remove(); }
        else { I.open = true; I.win.style.visibility = ''; BE.body(I.win).set('y', 0); M.windowOpen(I.win); look(I, true); }
        return true;
      }
      return false;
    });
    var close = I.win.querySelector('.bar-close');
    if (close) close.addEventListener('click', function () { if (!I.open) return; I.open = false; M.windowClose(I.win, function () { I.win.style.visibility = 'hidden'; }); if (I.bracket) I.bracket.remove(); });
  }
  // DD staged opening: the frame, the portrait well BOUNCEs from 6 px above, then the sections 0.03 s apart (rows 0.02),
  // nothing after 0.10 s
  function enterInspect(I) {
    M.windowOpen(I.win);
    if (BE.off()) { look(I, false); return; }
    var parts = I.content._parts || [];
    parts.forEach(function (g, k) {
      var ts = Math.min(0.10, 0.04 + 0.03 * k);
      g.forEach(function (el, i) {
        var t = Math.min(0.10, ts + 0.02 * i), b = BE.body(el);
        b.set('opacity', 0);
        var isWell = el.classList.contains('ins-well');
        var y = b.spring('stgY', 'y', isWell ? BE.DD.BOUNCE : BE.DD.SNAP);
        y.hold(isWell ? -6 : 4);   // held until its start time (snap alone flies home while hidden)
        BE.after(t, function () { BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } }); y.setTarget(0, true); });
      });
    });
    BE.after(0.12, function () { look(I, true); });
  }

  BE.screen({
    num: 7, slug: 'inspect', title: 'Inspect',
    arrive: 'none',
    live: 'owlbear',
    states: [
      { id: 'owlbear', label: 'Owlbear', cfg: { target: 'owlbear' },
        caption: 'Inspect (V) on scenario A\'s Owlbear, LEFT dock 200 wide: the 68-px well with the 64-px sprite, "Lv 7" in the even tone, no rank word (Standard), PASSIVE, 3 cells; "Passive: fights back if attacked." and "Won\'t attack unless provoked."; HP 101/101; ATTACKS "Maul · melee · hits you for 8 Slashing"; PASSIVES Enrage; RESISTS none; BEHAVIOR (§11.11\'s Brute, perception and home sentences); REWARD "7 XP · Drops: Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%"; LORE. The look bracket pops on the Owlbear as it takes the DH hover kick; its In-view row lights. Live: Tab cycles Ogre Brute, Skull Spider, Owlbear; the wheel scrolls.' },
      { id: 'owlbear_reward', label: 'Owlbear, scrolled to REWARD', cfg: { target: 'owlbear', scrollEnd: true },
        caption: 'The same Owlbear page wheeled to its end (DD scroll, whole 15-px lines; the scroll bar\'s grabber at the bottom): BEHAVIOR (§11.11\'s "Passive: fights back if attacked. Brute: closes in and uses its special attacks; enrages below half health." then its perception and home sentences), REWARD with the XP as granted at the hunt XP rate "7 XP · Drops: Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%" (§15.4, §6.6), and LORE.' },
      { id: 'glacius', label: 'Glacius (WARDED)', cfg: { target: 'glacius', variant: 'boss' },
        caption: 'Inspect on Glacius at A\'s boss fight (the Frozen Wastes, stage 3, Lair Intel 3/3, 2 cells): the name on two lines, "Lv 15" deadly, Boss, the WARDED chip, HUNTING YOU; the threat "Can hit you for 58 next turn (Frost Breath)." (36 × 1.4 level gap × 1.15 for Chilled 3); HP 484/484 in the boss colour; "Armor 10 (50%) · Guard 5 · Evasion 0%"; the level-gap line; BOSS (the ward, Hardened Scales, Lair Intel, its phase 2, the Expert rule); ATTACKS in AI order; PASSIVES; RESISTS; BEHAVIOR; REWARD; LORE (scroll for the rest).' },
      { id: 'frost_obelisk', label: 'Frost Obelisk', cfg: { target: 'frost_obelisk', obelisk: true },
        caption: 'Inspect on a Frost Obelisk seen in Stonewatch Fells (its radius-5 Frozen Wastes patch, §17.3\'s dashed plate in the boss colour, its world HP bar, the 2 Frost Owlbear guards on amber plates): "Lv 13" hard, Strong, STRUCTURE, 3 cells; the shield, aura and guardian lines (§15.6); HP 573/573; "Armor 2 (10%) · Guard 0 · Evasion 0%"; the level-gap line; STRUCTURE, PASSIVES (Rime Field), RESISTS, BEHAVIOR, REWARD "19 XP · +1 Lair Intel …", LORE.' }
    ].map(function (st) {
      st.build = function (root, ctx) {
        if (!BE.hud || !BE.tips) { BE.reportError('screen 7: js/hud.js or js/tooltips.js is not loaded'); return; }
        root.classList.add('ins-screen');
        ctx.ins = buildInspect(root, ctx, st.cfg);
      };
      st.enter = function (ctx) { if (ctx.ins) enterInspect(ctx.ins); };
      return st;
    })
  });
})();
