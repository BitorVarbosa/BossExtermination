/* =====================================================================================================================
   Screen 8 · World Map (GDD §14; §15.1 exclusive windows; §15.4; §15.9 row 8; §16.2 S6 S9-S11; §16.11; §17.4 colours).
   An exclusive window over the map area only (the sidebar stays visible): DD's window frame inset 8 px, the title bar
   "WORLD MAP" + key cap M + the zoom step, the map viewport (528 x 472 at 960 x 540) on the left, the 148-px legend
   column on the right (the HUNT block of §14.5, then the six category filters with their counts and keys, then the
   zoom step), and a footer of key hints. The island is generated here (a 96 x 96 Standard island built with §10's
   rules: coast noise, rings R0-R3 with noisy borders, sectors, regions, biome looks, obstacles and ponds, the boss's
   exclusive region, the lair and the structures' biome patches), explored along the hunt's route; markers are §14.3's
   12 x 12 icons (../assets/icons/map, tinted in code: the boss colour for The Hunt, gold "!" / "?", muted "…").
   States: A at Island zoom with Lair Intel 2 ("?" circles, the HUNT block, an Intel-circle tooltip); A at Local zoom
   with the travel path to Huntmaster Kessa and her marker tooltip (the corruption bar's cost ghost); B later in the
   hunt (turn 812, stage 5) in Recall mode: the Hunter's Camp and the unscorched fountains selectable, the fountain
   Pyraxis scorched at turn 800 dimmed. The sidebar minimap is redrawn from the same island.
   Motion: the frame opens with DD's window motion (fade 0.08 s + SNAP from 4 px), the scrim fades in 0.10 s, the map
   unrolls from the hero's cell with DD's Bayer wipe in 0.25 s (markers pop as the wipe reaches them; Calm / Off: no
   unroll), the legend stages in (sections 0.03 s, rows 0.02 s apart, the portrait well BOUNCEs from 6 px above), new
   Hunt markers ping twice (12 -> 36 px), Hunt rings pulse 100 <-> 40 % on a 1.2-s sine, the exclusive outline 70 <-> 30
   %, the hero's ring breathes every 2 s. Every icon springs on hover like a world entity (S1-S3, §16.2 S6), legend rows
   and keys like small controls (S10), buttons S9, tooltips pop (S11). Live: wheel or + / - zoom one step about the
   pointer on a 150/10 spring, drag pans, Tab / H Q T F C R jump, Shift+letter or a legend click filters, Space
   recentres, Esc / M closes (DD's window close).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  function need(src, ok) {
    if (!ok() && !document.querySelector('script[src="' + src + '"]')) { var s = document.createElement('script'); s.src = src; s.async = false; document.head.appendChild(s); }
  }
  need('js/hud.js', function () { return !!BE.hud; });
  need('js/tooltips.js', function () { return !!BE.tips; });
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K;

  /* =================================================================== constants */
  var N = 96, CX = 48, CY = 48;
  var COL = { void: '#0C0B10', silhouette: '#24202A', fogCoast: '#3A3443', borderHi: '#5B5363', coast: '#A89A78', sea: '#20406A',
    accent: '#F2C14E', gold: '#FFE27A', success: '#7BD66A', mana: '#4A86E8', title: '#E9C97E', muted: '#A89F92', dim: '#6E665F',
    danger: '#E25544', white: '#FFFFFF', ink: '#07060A', text: '#EDE4D0' };
  var TREE = 1, ROCK = 2, BUSH = 3, WATER = 4;
  // §17.4 looks and World Map colours [GROUND, TREE, ROCK, BUSH, WATER]; §10.4 obstacle share and TREE/ROCK/BUSH mix
  var BIOMES = {
    heartland_meadow: { name: 'Heartland Meadow', c: ['#6F8A3E', '#3E5A2B', '#7E7B69', '#58783A', '#4F86B8'], share: 0.06, mix: [45, 15, 40] },
    whispering_woods: { name: 'Whispering Woods', c: ['#4E6634', '#2B4325', '#6A695A', '#46683C', '#3F7396'], share: 0.22, mix: [75, 5, 20] },
    stonebarrow_highlands: { name: 'Stonebarrow Highlands', c: ['#857762', '#3F5634', '#9C978A', '#7A5B72', '#456E8C'], share: 0.15, mix: [15, 70, 15] },
    necropolis: { name: 'Necropolis', c: ['#57535F', '#3A3138', '#7A7684', '#9893A0', '#24272D'], share: 0.12, mix: [15, 25, 60] },
    frozen_wastes: { name: 'Frozen Wastes', c: ['#9AAEBD', '#4D6E73', '#8EA2AE', '#A3D7E8', '#6AA8CC'], share: 0.06, mix: [25, 15, 60] },
    ember_peaks: { name: 'Ember Peaks', c: ['#423838', '#2C2323', '#5C4B49', '#6E625C', '#E8692A'], share: 0.12, mix: [10, 75, 15] },
    gleaming_rift: { name: 'The Gleaming Rift', c: ['#4B3F6E', '#4B3F6E', '#8F6EDB', '#B8A0EE', '#F4D47C'], share: 0.10, mix: [0, 60, 40] }
  };
  var BANDS = ['1-2', '1-5', '5-9', '9-13'];          // §10.2 Standard level bands per ring
  var STEPS = ['Island', 'Region', 'Local'];          // §14.2 zoom steps: Fit, 2 x Fit, 4 x Fit
  // §14.2 legend categories (key, colour, legend icon)
  var CATS = [
    { key: 'H', id: 'hunt', name: 'The Hunt', color: null, icon: 'rumored_structure' },
    { key: 'Q', id: 'quests', name: 'Quests', color: COL.accent, icon: 'quest_offered' },
    { key: 'T', id: 'traders', name: 'Traders', color: COL.success, icon: 'trader' },
    { key: 'F', id: 'fountains', name: 'Fountains', color: COL.mana, icon: 'fountain_ready' },
    { key: 'C', id: 'chests', name: 'Chests & loot', color: COL.gold, icon: 'chest' },
    { key: 'R', id: 'regions', name: 'Regions', color: COL.title, icon: null }
  ];

  /* =================================================================== noise (the same hash family as js/hud.js) */
  function hashf(i, j, s) { var x = Math.imul((i | 0) ^ 0x27d4eb2d, 0x165667b1) ^ Math.imul((j | 0) + 0x3c6ef372, 0x27d4eb2f) ^ Math.imul((s | 0) + 0x61c88647, 0x85ebca6b); x ^= x >>> 15; x = Math.imul(x, 0x2c1b3c6d); x ^= x >>> 12; x = Math.imul(x, 0x297a2d39); x ^= x >>> 15; return (x >>> 0) / 4294967296; }
  function smooth(i, j, s, sc) {
    var x = i / sc, y = j / sc, x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0;
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
    var a = hashf(x0, y0, s), b = hashf(x0 + 1, y0, s), c = hashf(x0, y0 + 1, s), d = hashf(x0 + 1, y0 + 1, s);
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
  }
  function periodic(pts, th) { var n = pts.length, t = (((th % 360) + 360) % 360) / 360 * n, i0 = Math.floor(t) % n, f = t - Math.floor(t); f = f * f * (3 - 2 * f); return pts[i0] * (1 - f) + pts[(i0 + 1) % n] * f; }
  function bearing(dx, dy) { return ((Math.atan2(dx, -dy) * 180 / Math.PI) + 360) % 360; }   // 0 = north, clockwise (§10.1)
  function rgb(hex) { hex = String(hex).replace('#', ''); return [parseInt(hex.substr(0, 2), 16), parseInt(hex.substr(2, 2), 16), parseInt(hex.substr(4, 2), 16)]; }
  function css(c, a) { return 'rgba(' + Math.round(c[0]) + ',' + Math.round(c[1]) + ',' + Math.round(c[2]) + ',' + (a == null ? 1 : a) + ')'; }
  function dim75(hex) { var c = rgb(hex); return css([c[0] * 0.75, c[1] * 0.75, c[2] * 0.75]); }
  function cv(w, hh, cls) { var c = document.createElement('canvas'); c.width = w; c.height = hh; if (cls) c.className = cls; return c; }
  function dist(a, b) { return Math.sqrt((a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1])); }

  /* =================================================================== the two islands (scenario A, scenario B later) */
  // Coordinates are cells of the 96 x 96 grid (the campfire on (48, 48), §10.9). Values here are illustrative (seeded
  // layouts the GDD does not fix); every rule they follow is §10's.
  var WORLDS = {
    A: {
      key: 'A', boss: 'glacius', hero: [45, 23], heading: 'ne', fovSeed: 3,
      // ring borders R0/R1 (10 +- 2), R1/R2 (22 +- 3), R2/R3 (34 +- 3): 12 control points from 0 deg, clockwise
      ringCtrl: [[0.5, -1, 1, 1.5, -0.5, 0, 1, -1.5, 0.5, 1, -1, 0], [-1, 0, 1, -1, 2, 0, -2, 1, 0, 2, 2.5, 1], [1, -1, 0, 2, -2, 1, 0, -1, 2, 0, -1, 1]],
      rings: [
        { start: 0, list: [['The Heartland', 'heartland_meadow']] },
        { start: -100, list: [['Fernhollow Wood', 'whispering_woods'], ['Elmbrook Meadow', 'heartland_meadow'], ['Ashford Fields', 'heartland_meadow']] },
        { start: -60, list: [['Stonewatch Fells', 'stonebarrow_highlands'], ['Greywater Woods', 'whispering_woods'], ['Blackthorn Forest', 'whispering_woods'], ['Rookhill Highlands', 'stonebarrow_highlands']] },
        { start: -105, list: [['Harrowgate Heights', 'stonebarrow_highlands'], ['The Frozen Wastes', 'frozen_wastes', true], ['Coldwell Crags', 'stonebarrow_highlands'], ['Duskmoor Thicket', 'whispering_woods']] }
      ],
      lair: [75, 21],
      structures: [[61, 13], [26, 17], [85, 55]],    // inside the Wastes; Harrowgate Heights (destroyed); Coldwell Crags
      anchors: { 'The Heartland': [48.5, 53.5], 'Fernhollow Wood': [40, 37.5], 'Stonewatch Fells': [36, 20], 'Rookhill Highlands': [15, 47.5],
        'Harrowgate Heights': [24, 12.5], 'The Frozen Wastes': [75, 27] },
      route: [[48, 48], [48, 38], [48, 31], [40, 33], [33, 33], [28, 42], [22, 40], [19, 33], [17, 30], [21, 23], [26, 17], [34, 14],
        [44, 14], [54, 18], [50, 25], [41, 28], [33, 34], [27, 37], [36, 30], [45, 23]],
      intel: 2,
      pois: [
        { kind: 'camp', id: 'camp', at: [48, 48], name: 'Hunter\'s Camp' },
        { kind: 'trader', id: 'camp_trader', at: [46, 46], name: 'Trader' },
        { kind: 'fountain', id: 'hunters_spring', at: [50, 46], name: 'Hunter\'s Spring', state: 'ready' },
        { kind: 'giver', id: 'elder', at: [46, 50], name: 'Elder Maren', quest: 'Meat for the Camp', status: 'done' },
        { kind: 'trader', id: 'marta', at: [28, 42], name: 'Marta', newWares: true },
        { kind: 'giver', id: 'kessa', at: [33, 33], name: 'Huntmaster Kessa', quest: 'Thin the Owlbears', status: 'ready', progress: '3/3' },
        { kind: 'giver', id: 'bram', at: [54, 18], name: 'Old Miner Bram', quest: 'Ore for the Forge', status: 'active', progress: '2/4' },
        { kind: 'giver', id: 'ilse', at: [17, 30], name: 'Priestess Ilse', quest: 'Proof of the Shadow', status: 'active', progress: '1/3', clue: true },
        { kind: 'clue', id: 'caravan', at: [48, 31], name: 'Frozen Caravan', inspected: true },
        { kind: 'fountain', id: 'fern_spring', at: [37, 29], state: 'ready' },
        { kind: 'fountain', id: 'harrow_spring', at: [16, 22], state: 'cooling', turns: 42 },
        { kind: 'structure', id: 'obelisk_harrow', at: [26, 17], name: 'Frost Obelisk', destroyed: true, turn: 298 },
        { kind: 'intel', id: 'circle_wastes', at: [60, 11], r: 4, name: 'Rumored Frost Obelisk', isNew: true },
        { kind: 'intel', id: 'circle_coldwell', at: [83, 57], r: 4, name: 'Rumored Frost Obelisk', isNew: true },
        { kind: 'chest', id: 'chest_a', at: [22, 26] }, { kind: 'chest', id: 'chest_b', at: [44, 34] },
        { kind: 'shrine', id: 'shrine', at: [21, 44], opened: true },
        { kind: 'pile', id: 'pile', at: [42, 27] },
        { kind: 'flag', id: 'flag', at: [63, 8] }
      ],
      creatures: [{ at: [1, 0], threat: true }, { at: [-3, 2], threat: false }, { at: [2, 5], threat: true }],
      hunt: { clueSites: '1/3', clueQuests: '0/2', rumors: 0 }
    },
    B: {
      key: 'B', boss: 'pyraxis', hero: [30, 16], heading: 'nw', fovSeed: 5,
      ringCtrl: [[-0.5, 1, 0, -1, 1.5, 0, -1, 0.5, 1, 0, -1.5, 0.5], [1, -1, 0, 2, -1, 1, 0, -2, 1, 0, 1, -1], [0, 1, -1, 2, 0, -1, 1, 0, -2, 1, 0, -1]],
      rings: [
        { start: 0, list: [['The Heartland', 'heartland_meadow']] },
        { start: 10, list: [['Elmbrook Meadow', 'heartland_meadow'], ['Ashford Fields', 'heartland_meadow'], ['Mossbank Wood', 'whispering_woods']] },
        { start: 15, list: [['Greywater Woods', 'whispering_woods'], ['Redfern Fells', 'stonebarrow_highlands'], ['Rookhill Highlands', 'stonebarrow_highlands'], ['Kestrel Forest', 'whispering_woods']] },
        { start: -90, list: [['Coldwell Crags', 'stonebarrow_highlands'], ['The Ember Peaks', 'ember_peaks', true], ['Wolfden Heights', 'stonebarrow_highlands'], ['Yarrow Thicket', 'whispering_woods']] }
      ],
      lair: [72, 19],
      structures: [],
      anchors: { 'The Heartland': [48.5, 53.5], 'Coldwell Crags': [38, 12.5], 'Kestrel Forest': [26, 34], 'Greywater Woods': [64, 39], 'Elmbrook Meadow': [64, 51.5],
        'Rookhill Highlands': [20, 50.5], 'Ashford Fields': [42, 64], 'Redfern Fells': [58, 74], 'The Ember Peaks': [86, 26.5] },
      route: [[48, 48], [58, 46], [64, 46], [70, 40], [70, 34], [62, 29], [52, 24], [42, 21], [34, 18], [30, 16]],
      routes2: [[[48, 48], [42, 56], [40, 60], [30, 59], [22, 56], [18, 47], [21, 36], [24, 27], [24, 20], [30, 16]], [[48, 48], [51, 58], [55, 70]]],
      intel: 3,
      pois: [
        { kind: 'camp', id: 'camp', at: [48, 48], name: 'Hunter\'s Camp' },
        { kind: 'trader', id: 'camp_trader', at: [46, 46], name: 'Trader' },
        { kind: 'fountain', id: 'hunters_spring', at: [50, 46], name: 'Hunter\'s Spring', state: 'ready' },
        { kind: 'giver', id: 'elder', at: [46, 50], name: 'Elder Maren', quest: 'Meat for the Camp', status: 'done' },
        { kind: 'fountain', id: 'elm_spring', at: [64, 46], state: 'cooling', turns: 42 },
        { kind: 'fountain', id: 'ash_spring', at: [40, 60], state: 'ready' },
        { kind: 'fountain', id: 'grey_spring', at: [70, 34], state: 'cooling', turns: 87 },
        { kind: 'fountain', id: 'rook_spring', at: [22, 56], state: 'ready' },
        { kind: 'fountain', id: 'cold_spring', at: [24, 20], state: 'scorched' },
        { kind: 'trader', id: 'tobin', at: [58, 28], name: 'Tobin' },
        { kind: 'giver', id: 'ardo', at: [33, 58], name: 'Huntmaster Ardo', quest: 'The Rat King\'s Court', status: 'done' },
        { kind: 'giver', id: 'wenna', at: [60, 42], name: 'Priestess Wenna', quest: 'Goblin Purses', status: 'offer' },
        { kind: 'chest', id: 'chest_a', at: [28, 18] }, { kind: 'chest', id: 'chest_b', at: [20, 41] }, { kind: 'chest', id: 'chest_c', at: [66, 30] },
        { kind: 'intel', id: 'hoard_circle', at: [68, 22], r: 10, name: 'Rumored hoard' },
        { kind: 'lair', id: 'lair', at: [72, 19], name: 'Pyraxis\'s lair' }
      ],
      creatures: [{ at: [-3, -1], threat: false }, { at: [3, 2], threat: false }],
      hunt: { clueSites: '1/3', clueQuests: '0/2', rumors: 1 }
    }
  };

  /* =================================================================== world generation (§10) */
  function genWorld(cfg) {
    if (cfg._w) return cfg._w;
    var rng = BE.rng(BE.hash('worldmap:' + cfg.key)), seedN = BE.hash('wm-terrain:' + cfg.key) % 100000;
    var coastPts = []; for (var c = 0; c < 10; c++) coastPts.push((rng() * 2 - 1) * 1.5);
    var base = [10, 22, 34];
    var NN = N * N;
    var W = { cfg: cfg, land: new Uint8Array(NN), ring: new Uint8Array(NN), region: new Int16Array(NN), biome: new Array(NN), terr: new Uint8Array(NN),
      explored: new Uint8Array(NN), visible: new Uint8Array(NN), reserved: new Uint8Array(NN), col: new Array(NN), regions: [], pois: [], hero: cfg.hero, boss: BE.data.bosses[cfg.boss] };
    W.huntColor = W.boss.color; W.pulseColor = W.boss.accent || W.boss.color;
    cfg.rings.forEach(function (rg, r) { rg.list.forEach(function (e, k) { W.regions.push({ id: W.regions.length, name: e[0], biome: e[1], exclusive: !!e[2], ring: r, sector: k, cells: 0, sx: 0, sy: 0, discovered: r === 0 }); }); });
    var offs = []; (function () { var o = 0; cfg.rings.forEach(function (rg) { offs.push(o); o += rg.list.length; }); })();
    var x, y, i;
    for (y = 0; y < N; y++) for (x = 0; x < N; x++) {
      i = y * N + x;
      var dx = x - CX, dy = y - CY, d = Math.sqrt(dx * dx + dy * dy), th = bearing(dx, dy);
      if (d > 46 + periodic(coastPts, th)) { W.region[i] = -1; continue; }
      W.land[i] = 1;
      var ring = 0; for (var k = 0; k < 3; k++) if (d >= base[k] + periodic(cfg.ringCtrl[k], th)) ring = k + 1;
      W.ring[i] = ring;
      var rg = cfg.rings[ring], n = rg.list.length, sec = 0;
      if (n > 1) { var tb = th + 6 * Math.sin(d / 5 + ring); sec = Math.floor(((((tb - rg.start) % 360) + 360) % 360) / (360 / n)) % n; }
      W.region[i] = offs[ring] + sec;
    }
    var excl = W.regions.filter(function (r) { return r.exclusive; })[0];
    W.excl = excl;
    // the lair footprint joins the exclusive region (§10.8); structures outside it turn a radius-5 patch to its biome
    function disc(cx0, cy0, r, fn) { for (var yy = Math.floor(cy0 - r); yy <= Math.ceil(cy0 + r); yy++) for (var xx = Math.floor(cx0 - r); xx <= Math.ceil(cx0 + r); xx++) { if (xx < 0 || yy < 0 || xx >= N || yy >= N) continue; if ((xx - cx0) * (xx - cx0) + (yy - cy0) * (yy - cy0) <= r * r) fn(yy * N + xx, xx, yy); } }
    disc(cfg.lair[0], cfg.lair[1], 7, function (j) { if (W.land[j]) W.region[j] = excl.id; });
    for (i = 0; i < NN; i++) if (W.land[i]) W.biome[i] = W.regions[W.region[i]].biome;
    cfg.structures.forEach(function (s) { disc(s[0], s[1], 5, function (j) { if (W.land[j]) W.biome[j] = excl.biome; }); });
    // reserved footprints: the camp disc, the lair clearing, structures, every POI and its 8 neighbours
    disc(CX, CY, 5, function (j) { W.reserved[j] = 1; });
    disc(cfg.lair[0], cfg.lair[1], 5, function (j) { W.reserved[j] = 1; });
    cfg.structures.forEach(function (s) { disc(s[0], s[1], 2, function (j) { W.reserved[j] = 1; }); });
    cfg.pois.forEach(function (p) { if (p.kind === 'intel' || p.kind === 'flag') return; disc(p.at[0], p.at[1], 1.5, function (j) { W.reserved[j] = 1; }); });
    // the cells the hero walked stay open ground (the route was walkable: travel paths follow it)
    [cfg.route].concat(cfg.routes2 || []).forEach(function (pts) {
      for (var s = 0; s < pts.length - 1; s++) {
        var a = pts[s], b = pts[s + 1], n = Math.ceil(Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1])) * 2);
        for (var q = 0; q <= n; q++) { var px = Math.round(a[0] + (b[0] - a[0]) * q / n), py = Math.round(a[1] + (b[1] - a[1]) * q / n); W.reserved[py * N + px] = 1; }
      }
    });
    // obstacles: clumps by the biome's share and TREE/ROCK/BUSH mix; the lair's wall ring at radius 6-7 with 3 gaps
    for (y = 0; y < N; y++) for (x = 0; x < N; x++) {
      i = y * N + x;
      if (!W.land[i] || W.reserved[i]) continue;
      var B = BIOMES[W.biome[i]];
      var clump = smooth(x, y, seedN, 3.2), rr = hashf(x, y, seedN + 3);
      if (clump < 1 - B.share * 2.4 || rr > 0.62) continue;
      var t = hashf(x, y, seedN + 5) * 100;
      W.terr[i] = t < B.mix[0] ? TREE : t < B.mix[0] + B.mix[1] ? ROCK : BUSH;
      if (W.biome[i] === 'gleaming_rift' && W.terr[i] === TREE) W.terr[i] = ROCK;
    }
    var lairGaps = [20, 140, 260];
    disc(cfg.lair[0], cfg.lair[1], 7.5, function (j, xx, yy) {
      var dd = Math.sqrt((xx - cfg.lair[0]) * (xx - cfg.lair[0]) + (yy - cfg.lair[1]) * (yy - cfg.lair[1]));
      if (dd < 6 || !W.land[j]) return;
      var b = bearing(xx - cfg.lair[0], yy - cfg.lair[1]);
      if (lairGaps.some(function (g) { var dg = Math.abs(((b - g + 540) % 360) - 180); return dg < 14; })) return;
      W.terr[j] = ROCK;
    });
    // one pond per shared region, two pools in the exclusive one (§10.4)
    W.regions.forEach(function (reg, ri) {
      var cells = [];
      for (var j = 0; j < NN; j++) if (W.region[j] === ri && !W.reserved[j] && W.land[j]) cells.push(j);
      if (!cells.length) return;
      var pools = reg.exclusive ? 2 : (reg.ring === 0 ? 0 : 1);
      for (var p = 0; p < pools; p++) {
        var size = 6 + Math.floor(rng() * 9), seed = cells[Math.floor(rng() * cells.length)], grown = [seed], k2 = 0;
        W.terr[seed] = WATER;
        while (grown.length < size && k2++ < 200) {
          var from = grown[Math.floor(rng() * grown.length)], fx = from % N, fy = Math.floor(from / N);
          var nb = [[1, 0], [-1, 0], [0, 1], [0, -1]][Math.floor(rng() * 4)], nx = fx + nb[0], ny = fy + nb[1];
          if (nx < 1 || ny < 1 || nx >= N - 1 || ny >= N - 1) continue;
          var nj = ny * N + nx;
          if (!W.land[nj] || W.reserved[nj] || W.region[nj] !== ri || W.terr[nj] === WATER) continue;
          W.terr[nj] = WATER; grown.push(nj);
        }
      }
    });
    // explored memory: the cells the hero saw along the route (FOV radius 6.5, ragged by cover), plus every known POI
    var routes = [cfg.route].concat(cfg.routes2 || []);
    routes.forEach(function (pts) {
      for (var s = 0; s < pts.length - 1; s++) {
        var a = pts[s], b = pts[s + 1];
        var minx = Math.min(a[0], b[0]) - 9, maxx = Math.max(a[0], b[0]) + 9, miny = Math.min(a[1], b[1]) - 9, maxy = Math.max(a[1], b[1]) + 9;
        var ex = b[0] - a[0], ey = b[1] - a[1], L2 = ex * ex + ey * ey || 1;
        for (var yy = Math.max(0, miny); yy <= Math.min(N - 1, maxy); yy++) for (var xx = Math.max(0, minx); xx <= Math.min(N - 1, maxx); xx++) {
          var tt = Math.max(0, Math.min(1, ((xx - a[0]) * ex + (yy - a[1]) * ey) / L2));
          var px = a[0] + ex * tt - xx, py = a[1] + ey * tt - yy, dd = Math.sqrt(px * px + py * py);
          var r = 6.3 + 1.8 * (smooth(xx, yy, seedN + 11, 2.6) - 0.5);
          if (dd <= r) W.explored[yy * N + xx] = 1;
          if (dd <= 0.75 && W.land[yy * N + xx]) W.regions[W.region[yy * N + xx]].discovered = true;
        }
      }
    });
    cfg.pois.forEach(function (p) { if (p.kind === 'intel' || p.kind === 'flag' || p.kind === 'lair') return; disc(p.at[0], p.at[1], 2.5, function (j) { W.explored[j] = 1; }); });
    // in view this round: the hero's FOV (r(r+1) = 42, §4.9)
    disc(cfg.hero[0], cfg.hero[1], 6.5, function (j, xx, yy) { var dx2 = xx - cfg.hero[0], dy2 = yy - cfg.hero[1]; if (dx2 * dx2 + dy2 * dy2 <= 42) { W.visible[j] = 1; W.explored[j] = 1; } });
    // colours (explored: the biome look, 75 % out of view; unexplored land: the silhouette; sea)
    for (i = 0; i < NN; i++) {
      if (!W.explored[i]) { W.col[i] = W.land[i] ? COL.silhouette : COL.void; continue; }
      var hex = W.land[i] ? BIOMES[W.biome[i]].c[W.terr[i]] : COL.sea;
      W.col[i] = W.visible[i] ? hex : dim75(hex);
    }
    // region stats and label anchors (the centroid of the land cells)
    for (i = 0; i < NN; i++) if (W.land[i]) { var R = W.regions[W.region[i]]; R.cells++; R.sx += i % N; R.sy += Math.floor(i / N); }
    W.regions.forEach(function (R) {
      R.ax = R.cells ? R.sx / R.cells : CX; R.ay = R.cells ? R.sy / R.cells : CY; R.prefix = R.name.replace(/^The /, '').split(' ')[0];
      var an = cfg.anchors && cfg.anchors[R.name]; if (an) { R.ax = an[0]; R.ay = an[1]; }   // §10: one precomputed label anchor per region
    });
    // POIs: names from their region, categories, the Hunt
    cfg.pois.forEach(function (p0) {
      var p = {}; for (var kk in p0) p[kk] = p0[kk];
      var ri = W.region[p.at[1] * N + p.at[0]];
      p.region = ri >= 0 ? W.regions[ri] : null;
      if (p.kind === 'fountain' && !p.name) p.name = p.region.prefix + ' Spring';
      p.cat = { camp: 'traders', trader: 'traders', fountain: 'fountains', giver: p.clue ? 'hunt' : 'quests', clue: 'hunt', structure: 'hunt', intel: 'hunt', lair: 'hunt',
        chest: 'chests', bigchest: 'chests', shrine: 'chests', pile: 'chests', flag: 'always' }[p.kind] || 'always';
      p.pulse = p.kind === 'intel' || p.kind === 'lair' || (p.kind === 'structure' && !p.destroyed) || (p.kind === 'clue' && !p.inspected) || (p.kind === 'giver' && p.clue && p.status !== 'done');
      W.pois.push(p);
    });
    W.regionsDiscovered = W.regions.filter(function (r) { return r.discovered && !r.exclusive; }).length;
    W.regionsTotal = W.regions.length;
    cfg._w = W;
    return W;
  }
  function at(W, x, y) { return x >= 0 && y >= 0 && x < N && y < N ? y * N + x : -1; }
  function walkable(W, x, y) { var i = at(W, x, y); return i >= 0 && W.land[i] && W.explored[i] && W.terr[i] === 0 && !W.blocking(x, y); }
  // 8-way BFS over explored GROUND, no corner cutting (DD G13); goal(x, y) -> true; returns the steps (cells) or null
  function findPath(W, goal) {
    var hx = W.hero[0], hy = W.hero[1], start = hy * N + hx, prev = new Int32Array(N * N).fill(-2), q = [start], qi = 0;
    prev[start] = -1;
    while (qi < q.length) {
      var c = q[qi++], cx0 = c % N, cy0 = Math.floor(c / N);
      if (c !== start && goal(cx0, cy0)) { var path = []; while (c !== start) { path.unshift([c % N, Math.floor(c / N)]); c = prev[c]; } return path; }
      for (var dy = -1; dy <= 1; dy++) for (var dx = -1; dx <= 1; dx++) {
        if (!dx && !dy) continue;
        var nx = cx0 + dx, ny = cy0 + dy, ni = at(W, nx, ny);
        if (ni < 0 || prev[ni] !== -2 || !walkable(W, nx, ny)) continue;
        if (dx && dy && (!walkable(W, cx0 + dx, cy0) || !walkable(W, cx0, cy0 + dy))) continue;
        prev[ni] = c; q.push(ni);
      }
    }
    return null;
  }

  /* =================================================================== icons (§14.3: 12 x 12 UI pixel art, tinted in code) */
  var IMG = {};
  function withImg(name, fn) {
    var e = IMG[name];
    if (!e) { e = IMG[name] = { img: undefined, wait: [] }; BE.loadArt('map:' + name, function (img) { e.img = img || null; var w = e.wait; e.wait = []; w.forEach(function (f) { f(e.img); }); }); }
    if (e.img !== undefined) fn(e.img); else e.wait.push(fn);
  }
  // a 12 x 12 (14 x 14 for the boss skull) icon box: the PNG, multiplied by `tint` (white glyphs take the colour; the
  // dark outline stays), or a labelled placeholder when the file is missing
  function icon(name, tint, opts) {
    opts = opts || {};
    var size = opts.size || (name === 'boss_skull' ? 14 : 12);
    var box = h('span.wm-ic', { style: { width: size + 'px', height: size + 'px' } });
    var c = cv(size, size); box.appendChild(c);
    if (opts.flip) c.style.transform = 'scaleX(-1)';
    withImg(name, function (img) {
      if (!img) { box.innerHTML = ''; box.appendChild(BE.placeholder(name, size, size, { short: (name[0] || '?').toUpperCase() })); return; }
      var g = c.getContext('2d'); g.imageSmoothingEnabled = false;
      g.clearRect(0, 0, size, size); g.drawImage(img, 0, 0, size, size);
      if (tint) {
        g.globalCompositeOperation = 'multiply'; g.fillStyle = tint; g.fillRect(0, 0, size, size);
        g.globalCompositeOperation = 'destination-in'; g.drawImage(img, 0, 0, size, size);
        g.globalCompositeOperation = 'source-over';
      }
    });
    return box;
  }
  // a pixel ring (midpoint circle), 1 px, optionally dashed
  function ring(g, cx0, cy0, r, color, dash) {
    g.fillStyle = color;
    var x = r, y = 0, err = 1 - r, pts = [];
    while (x >= y) {
      pts.push([x, y], [y, x], [-y, x], [-x, y], [-x, -y], [-y, -x], [y, -x], [x, -y]);
      y++; if (err < 0) err += 2 * y + 1; else { x--; err += 2 * (y - x) + 1; }
    }
    pts.forEach(function (p) {
      if (dash && ((Math.round(Math.atan2(p[1], p[0]) * r / 2.2) % 2) + 2) % 2) return;
      g.fillRect(cx0 + p[0], cy0 + p[1], 1, 1);
    });
  }
  function brackets(w, hh, color) {   // DD's travel cursor: 3-px corner brackets
    var c = cv(w, hh, 'wm-cursor'), g = c.getContext('2d'), a = 3;
    g.fillStyle = COL.ink;
    [[0, 0, 1, 1], [w - 1, 0, -1, 1], [0, hh - 1, 1, -1], [w - 1, hh - 1, -1, -1]].forEach(function (k) {
      g.fillStyle = color;
      for (var t = 0; t < a; t++) { g.fillRect(k[0] + k[2] * t, k[1], 1, 1); g.fillRect(k[0], k[1] + k[3] * t, 1, 1); }
    });
    return c;
  }

  /* =================================================================== the marker model -> DOM */
  function poiIcon(W, p) {
    var hc = W.huntColor, box;
    switch (p.kind) {
      case 'camp': return icon('hunters_camp');
      case 'trader': box = icon('trader'); if (p.newWares) box.appendChild(h('span.wm-dot')); return box;
      case 'fountain': return icon(p.state === 'cooling' ? 'fountain_cooling' : p.state === 'scorched' ? 'fountain_scorched' : 'fountain_ready');
      case 'giver':
        box = h('span.wm-giver', icon('quest_giver'));
        if (p.status === 'done') { box.classList.add('done'); return box; }
        var glyph = { offer: 'quest_offered', active: 'quest_accepted', ready: 'quest_ready' }[p.status];
        var tint = p.clue ? hc : p.status === 'active' ? COL.muted : COL.accent;
        var gl = icon(glyph, tint); gl.classList.add('wm-glyph'); box.appendChild(gl);
        return box;
      case 'clue': box = icon(p.inspected ? 'clue_inspected' : 'clue_site', p.inspected ? null : hc); if (p.inspected) box.classList.add('wm-dimmed'); return box;
      case 'structure': return p.destroyed ? icon('structure_destroyed') : icon({ glacius: 'structure_obelisk', morvath: 'structure_grave', gleaming: 'structure_eye' }[W.cfg.boss] || 'structure_obelisk', hc);
      case 'intel': return icon('rumored_structure', hc);
      case 'lair': return icon('boss_lair', hc);
      case 'chest': return icon('chest');
      case 'bigchest': return icon('big_chest');
      case 'shrine': box = icon('guarded_shrine'); if (p.opened) box.classList.add('wm-dimmed'); return box;
      case 'pile': return icon('item_pile');
      case 'flag': return icon('travel_flag');
      default: return icon('item_pile');
    }
  }
  // draw priority (§14.3): item piles, chests, traders, fountains, quest givers, Hunt markers, (creatures), flag, you
  function prio(p) {
    if (p.cat === 'hunt') return 6;
    return { pile: 1, chest: 2, bigchest: 2, shrine: 2, camp: 3, trader: 3, fountain: 4, giver: 5, flag: 8 }[p.kind] || 1;
  }

  /* =================================================================== tooltips (§14.2 table; DD presenter) */
  var FOOT = ['CLICK: TRAVEL', 'SHIFT+CLICK: TRAVEL ONLY', 'RIGHT-CLICK: MORE'];
  function steps(n) { return n + (n === 1 ? ' step' : ' steps'); }
  function regionLine(W, x, y) {
    var i = at(W, x, y); if (i < 0 || !W.land[i]) return null;
    var R = W.regions[W.region[i]];
    return { R: R, biome: BIOMES[W.biome[i]].name, band: R.exclusive ? '9-13' : BANDS[R.ring] };
  }
  function poiTip(W, p, st) {
    var T = BE.tips, hunt = W.cfg.boss, rows, title = p.name, sub = null, titleColor = null, foot = FOOT;
    var reg = p.region ? (p.region.exclusive && W.cfg.intel < 1 ? null : p.region.name) : null;
    var stepRow = st && st.steps != null ? { text: st.steps > 0 ? steps(st.steps) : 'No known path.', color: 'text-muted' } : null;
    switch (p.kind) {
      case 'camp': title = 'Hunter\'s Camp'; rows = [{ text: 'Rest within 2 cells: +2% Max HP per round. A Recall destination.' }, stepRow]; break;
      case 'trader': title = p.name === 'Trader' ? 'Trader' : p.name; sub = 'TRADER · ' + (reg || '').toUpperCase();
        rows = [p.newWares ? { text: 'New wares since your last visit.', color: 'accent' } : null, stepRow]; break;
      case 'giver':
        title = p.name; sub = 'QUEST GIVER · ' + (reg || '').toUpperCase(); titleColor = p.clue ? 'hunt' : null;
        var glyphCol = p.clue ? 'hunt' : p.status === 'active' ? 'text-muted' : 'gold';
        rows = [p.status === 'offer' ? { parts: [{ text: '! New quest', color: glyphCol }] }
          : p.status === 'active' ? { parts: [{ text: '… ', color: glyphCol }, p.quest + ' ' + p.progress] }
          : p.status === 'ready' ? { parts: [{ text: '? Ready to turn in', color: glyphCol }, ': ' + p.quest] }
          : { text: 'Done: ' + p.quest + '.', color: 'text-muted' }, p.clue ? { text: '+1 Lair Intel at turn-in.', color: 'hunt' } : null, stepRow]; break;
      case 'fountain': title = p.name; sub = 'FOUNTAIN · ' + (reg || '').toUpperCase();
        rows = [p.state === 'ready' ? { text: 'Ready: restores health and ' + (W.cfg.boss === 'pyraxis' ? 'Energy' : 'Energy') + ' in full.' }
          : p.state === 'cooling' ? { text: 'Cooling: ' + p.turns + ' turns.', color: 'warning' } : { text: 'Scorched by Pyraxis: dry for good.', color: 'danger' }, stepRow]; break;
      case 'chest': title = 'Chest'; rows = [{ text: 'Unopened.' }, stepRow]; break;
      case 'shrine': title = 'Guarded Shrine'; rows = [{ text: p.opened ? 'Opened.' : 'A chest between pillars, guarded.', color: p.opened ? 'text-muted' : null }, stepRow]; break;
      case 'pile': title = 'Item pile'; rows = [{ text: 'Seen here.' }, stepRow]; break;
      case 'clue': title = p.name; titleColor = 'hunt'; sub = 'SIGN OF ' + W.boss.shortName.toUpperCase();
        rows = [p.inspected ? { text: 'Inspected.', color: 'text-muted' } : { parts: ['Inspect (1 turn): ', { text: '+1 Lair Intel', color: 'hunt' }, '.'] }, stepRow]; break;
      case 'structure': title = p.destroyed ? 'Rubble of a ' + p.name : p.name; titleColor = p.destroyed ? null : 'hunt';
        rows = [p.destroyed ? { text: 'Destroyed on turn ' + p.turn + '.', color: 'text-muted' } : { text: 'Intact: shields ' + W.boss.shortName + ' while it stands.', color: 'hunt' }, stepRow]; break;
      case 'intel': title = p.name; titleColor = 'hunt'; rows = [{ text: 'It lies somewhere inside this circle.' }]; foot = FOOT; break;
      case 'lair': title = W.boss.shortName + '\'s lair'; titleColor = 'hunt'; rows = [{ text: 'Marked by Lair Intel.', color: 'hunt' }]; break;
      case 'flag': title = 'Travel flag'; rows = [{ text: '> resumes travel here.' }, stepRow]; foot = ['CLICK: TRAVEL TO THE FLAG', 'RIGHT-CLICK: CLEAR FLAG']; break;
      default: rows = [];
    }
    var sections = [rows.filter(Boolean)];
    if (st && st.fog) sections.push([{ text: 'Unexplored' + (st.fogRegion ? ' · ' + st.fogRegion : ''), color: 'text-muted' },
      { text: 'Travel toward it: ' + steps(st.fog) + ' to the edge of the known map.' }]);
    if (st && st.recall) { foot = ['ENTER / CLICK: RECALL HERE (1 TURN)', 'TAB: NEXT', 'ESC: CANCEL (FREE)']; sections[0] = sections[0].filter(function (r) { return r !== stepRow; }); sections[0].push({ text: 'You land on the free cell nearest it.', color: 'text-muted' }); }
    if (!T) return U.tooltip({ title: title, subtitle: sub, sections: sections.map(function (s) { return s.map(function (r) { return r.text || (r.parts ? r.parts.map(function (q) { return q.text || q; }).join('') : ''); }); }), footer: foot.join(' · ') });
    return T.build({ title: title, titleColor: titleColor, subtitle: sub, sections: sections, footer: foot, hunt: hunt });
  }

  /* =================================================================== the window */
  function huntCls(W) { return W.boss.hunt; }
  // DD's window shell with the title row's key cap and counter (DD GameWindow: title, key cap, counter)
  function shell(o) {
    var win = U.gameWindow({ x: o.x, y: o.y, w: o.w, h: o.h, title: o.title, focused: o.focused !== false });
    win.classList.add('wm-win');
    var bar = win.bar, lab = bar.firstChild;
    if (o.key) lab.parentNode.insertBefore(U.keycap(o.key), lab.nextSibling);
    if (o.counter) { var cnt = h('span.MicroLabel.wm-counter'); if (o.counter.nodeType) cnt.appendChild(o.counter); else cnt.textContent = o.counter; bar.insertBefore(cnt, bar.querySelector('.bar-close')); win.counter = cnt; }
    var content = BE.at(h('div.wm-content'), 5, 5, o.w - 20, o.h - 36);
    win.body.appendChild(content);
    win.content = content;
    return win;
  }

  // build one World Map state. o: {world: 'A'|'B', step: 0|1|2, recall, hover: {id}, select: id, ghost}
  function buildMap(root, ctx, o) {
    var cfg = WORLDS[o.world], W = genWorld(cfg);
    W.blocking = function (x, y) { for (var k = 0; k < W.pois.length; k++) { var p = W.pois[k]; if (p.at[0] === x && p.at[1] === y && /camp|trader|fountain|giver|clue|structure|chest|shrine/.test(p.kind)) return true; } return false; };
    root.classList.add('wm-screen', huntCls(W));
    var hud = null;
    if (BE.hud) {
      var hopts = { scenario: o.world, size: ctx.W + 'x' + ctx.H, quiet: true, passive: true, hideMapHud: true, toasts: [] };
      if (o.hudOpts) for (var hk in o.hudOpts) hopts[hk] = o.hudOpts[hk];
      hud = BE.hud.render(root, hopts);
      if (o.patch) o.patch(hud);
      redrawMinimap(hud, W);
    } else BE.warn('world map: js/hud.js is not loaded (no sidebar under the map)');
    var mapW = ctx.W - 240;
    var winR = { x: 8, y: 8, w: mapW - 16, h: ctx.H - 16 };
    var layerWin = hud ? hud.layers.windows : root, layerTip = hud ? hud.layers.tips : root, layerCur = hud ? hud.layers.cursor : root;
    // the map-area scrim (DD ModalScrimDark, void 85 %)
    var scrim = BE.at(h('div.wm-scrim'), 0, 0, mapW, ctx.H);
    layerWin.appendChild(scrim);
    var stepLab = h('span.wm-step');
    var win = shell({ x: winR.x, y: winR.y, w: winR.w, h: winR.h, title: o.recall ? 'Recall · choose a destination' : 'World Map', key: o.recall ? null : 'M', counter: stepLab });
    win.style.pointerEvents = 'auto';
    layerWin.appendChild(win);
    var cw = winR.w - 20, ch = winR.h - 36;
    var VW = cw - 148 - 8, VH = ch - 16;
    var fit = Math.max(2, Math.floor(Math.min(VW, VH) / N));
    var PITCHES = [fit, fit * 2, fit * 4];
    // viewport
    var vp = BE.at(h('div.wm-vp'), 0, 0, VW, VH);
    var stack = BE.at(h('div.wm-stack'), 0, 0, VW, VH);
    var terrCv = cv(VW, VH, 'wm-cv'), outCv = cv(VW, VH, 'wm-cv'), fillCv = cv(VW, VH, 'wm-cv'), pulseCv = cv(VW, VH, 'wm-cv'), pathCv = cv(VW, VH, 'wm-cv'), crCv = cv(VW, VH, 'wm-cv');
    var labels = h('div.wm-labels'), marks = h('div.wm-marks');
    [terrCv, outCv, fillCv, pulseCv, labels, pathCv, marks].forEach(function (el) { BE.at(el, 0, 0, VW, VH); stack.appendChild(el); });
    vp.appendChild(stack);
    vp.appendChild(BE.at(h('div.wm-vp-frame'), 0, 0, VW, VH));
    win.content.appendChild(vp);
    // the legend column
    var leg = BE.at(h('div.wm-legend'), VW + 8, 0, 148, VH);
    win.content.appendChild(leg);
    var foot = BE.at(h('div.MicroLabel.wm-foot', { text: o.recall ? 'TAB / ARROWS CHOOSE · ENTER RECALL (1 TURN) · ESC CANCEL: THE SCROLL IS KEPT'
      : 'ARROWS MOVE · + − ZOOM · TAB NEXT · H Q T F C R JUMP · SHIFT+KEY FILTER · ENTER TRAVEL · M CLOSE' }), 0, ch - 11, cw, 11);
    win.content.appendChild(foot);

    var S = { W: W, view: { step: o.step, p: PITCHES[o.step], cx: W.hero[0] + 0.5, cy: W.hero[1] + 0.5 }, VW: VW, VH: VH, PITCHES: PITCHES, off: {}, els: [], cursor: null,
      root: root, hud: hud, win: win, vp: vp, stack: stack, leg: leg, scrim: scrim, recall: !!o.recall, layerTip: layerTip, layerCur: layerCur, stepLab: stepLab, ctx: ctx,
      cvs: { terr: terrCv, out: outCv, fill: fillCv, pulse: pulseCv, path: pathCv, cr: crCv }, origin: [winR.x + 10, winR.y + 26] };
    ctx.wm = S;
    if (o.step === 0) { S.view.cx = CX; S.view.cy = CY; }
    if (o.center) { S.view.cx = o.center[0]; S.view.cy = o.center[1]; }

    /* ---- markers (DOM, in draw order) ---- */
    var list = W.pois.slice().sort(function (a, b) { return prio(a) - prio(b); });
    list.forEach(function (p) {
      var el = h('div.wm-mk.cat-' + p.cat, { data: { id: p.id } });
      el.appendChild(poiIcon(W, p));
      if (p.kind === 'fountain' && p.state === 'cooling' && o.recall) el.appendChild(h('span.MicroLabel.outline.wm-turns', { text: String(p.turns) }));
      if (p.kind === 'fountain' && p.state === 'scorched' && o.recall) el.appendChild(h('span.MicroLabel.outline.wm-scorch', { text: 'Scorched' }));
      marks.appendChild(el);
      S.els.push({ p: p, el: el });
    });
    // creatures (always shown, only in view) are drawn on crCv between the Hunt markers and the flag
    marks.appendChild(BE.at(crCv, 0, 0, VW, VH));
    crCv.classList.add('wm-cv');
    // the flag above the creatures, then you
    S.els.filter(function (e) { return e.p.kind === 'flag'; }).forEach(function (e) { marks.appendChild(e.el); });
    var you = h('div.wm-mk.wm-you.cat-always', h('span.wm-you-ring'), icon(cfg.heading === 'n' ? 'you' : 'you_diagonal', null, { flip: cfg.heading === 'nw' }));
    var youRing = cv(20, 20, 'wm-ring');
    you.replaceChild(youRing, you.firstChild);
    marks.appendChild(you);
    S.you = { p: { id: 'you', kind: 'you', at: W.hero, cat: 'always' }, el: you };
    // the hero's accent ring breathes every 2 s (§14.3)
    BE.idle(function (t) {
      var g = youRing.getContext('2d'); g.clearRect(0, 0, 20, 20);
      var k = BE.off() ? 1 : 0.5 + 0.5 * Math.cos(2 * Math.PI * t / 2);
      ring(g, 10, 10, 8 + Math.round(k), css(rgb(COL.accent), 0.45 + 0.45 * k));
    }, youRing);
    // labels: discovered regions (title_text), the exclusive region from Lair Intel 1 (hunt)
    W.regions.forEach(function (R) {
      if (R.exclusive ? cfg.intel < 1 : !R.discovered) return;
      var lab = h('div.MicroBoldLabel.outline.wm-label' + (R.exclusive ? '.excl' : ''), { text: R.name });
      labels.appendChild(lab); R.label = lab;
    });

    /* ---- render the view ---- */
    function cellPx(x, y) { return [S.ox + x * S.view.p + S.view.p / 2, S.oy + y * S.view.p + S.view.p / 2]; }
    S.cellPx = cellPx;
    function clampView() {
      var v = S.view, half = VW / 2 / v.p, halfY = VH / 2 / v.p;
      if (N * v.p <= VW) v.cx = N / 2; else v.cx = Math.max(Math.min(v.cx, N), 0);
      if (N * v.p <= VH) v.cy = N / 2; else v.cy = Math.max(Math.min(v.cy, N), 0);
      void half; void halfY;
    }
    function render() {
      clampView();
      var v = S.view, p = v.p;
      S.ox = Math.round(VW / 2 - v.cx * p); S.oy = Math.round(VH / 2 - v.cy * p);
      drawTerrain(terrCv, W, p, S.ox, S.oy, VW, VH);
      if (S.off.hunt) outCv.getContext('2d').clearRect(0, 0, VW, VH); else drawOutline(outCv, W, p, S.ox, S.oy, VW, VH);
      drawCircles(fillCv, pulseCv, W, S, p);
      drawCreatures(crCv, W, S, p);
      W.regions.forEach(function (R) {
        if (!R.label) return;
        var px = S.ox + R.ax * p, py = S.oy + R.ay * p, lw = R.label.offsetWidth || 80;
        BE.at(R.label, Math.round(px - lw / 2), Math.round(py - 6));
        R.label.style.display = (R.exclusive ? S.off.hunt : S.off.regions) ? 'none' : '';
      });
      S.els.concat([S.you]).forEach(function (e) {
        var c = cellPx(e.p.at[0], e.p.at[1]);
        BE.at(e.el, Math.round(c[0] - 6), Math.round(c[1] - 6));
        e.cx = c[0]; e.cy = c[1];
        var hidden = S.off[e.p.cat] || c[0] < -20 || c[1] < -20 || c[0] > VW + 20 || c[1] > VH + 20;
        e.el.style.display = hidden ? 'none' : '';
      });
      youRing.style.left = '-4px'; youRing.style.top = '-4px';
      if (S.pathCells) drawPath(pathCv, S, S.pathCells); else pathCv.getContext('2d').clearRect(0, 0, VW, VH);
      if (S.cellEl && S.cellCur) { var cp = cellPx(S.cellCur[0], S.cellCur[1]), csz = parseInt(S.cellEl.width, 10); S.cellEl.style.left = Math.round(cp[0] - csz / 2) + 'px'; S.cellEl.style.top = Math.round(cp[1] - csz / 2) + 'px'; }
      stepLab.textContent = '';
      stepLab.appendChild(h('span.MicroLabel', { text: 'ZOOM ' }));
      stepLab.appendChild(h('span.MicroAccentLabel', { text: STEPS[v.step].toUpperCase() }));
      stepLab.appendChild(h('span.MicroDimLabel', { text: ' · ×' + [1, 2, 4][v.step] }));
    }
    S.render = render;

    /* ---- the legend column ---- */
    if (o.recall) buildRecallLegend(S, ctx); else buildLegend(S, ctx);
    render();

    /* ---- recall: selectable vs dimmed ---- */
    if (o.recall) {
      S.els.forEach(function (e) {
        var sel = e.p.kind === 'camp' || (e.p.kind === 'fountain' && e.p.state !== 'scorched');
        e.selectable = sel;
        e.el.classList.toggle('wm-dim', !sel);
        if (sel) { var rr = cv(20, 20, 'wm-selring'); ring(rr.getContext('2d'), 10, 10, 8, COL.accent); BE.at(rr, -4, -4); e.el.insertBefore(rr, e.el.firstChild); }
      });
      outCv.classList.add('wm-dim'); fillCv.classList.add('wm-dim'); labels.classList.add('wm-dim-soft');
    }

    /* ---- hover springs (S6 = S1-S3 on map icons) and the live presenter ---- */
    S.els.concat([S.you]).forEach(function (e) {
      e.rig = BE.hover.entity(e.el, { kind: e.p.kind === 'you' ? 'hero' : 'creature', pivot: '50% 100%' });
      var topts = { placement: 'right', root: root };
      if (BE.tips && e.p.kind !== 'you') {
        BE.tips.attach(e.el, function () {
          var st = tipState(S, e.p);
          S.pathCells = st.path || null; drawPath(S.cvs.path, S, S.pathCells); if (S.hud && !S.recall) ghost(S.hud, st.path ? st.path.length : 0);
          return poiTip(W, e.p, st);
        }, topts);
      }
      e.el.addEventListener('pointerenter', function () { if (S.forced) finishOpening(S); topts.placement = sideFor(S, e); setCursor(S, e); });
      e.el.addEventListener('pointerleave', function () { S.pathCells = null; drawPath(S.cvs.path, S, null); if (S.hud && !S.recall) ghost(S.hud, 0); });
      e.el.addEventListener('click', function (ev) { if (S.recall && !e.selectable) { M.shake(e.el, 2); return; } closeMap(S, ctx, ev.shiftKey ? 'travel only' : 'travel'); });
    });
    wireLive(S, ctx);
    return S;
  }
  // the presenter's side for a map icon: away from the legend, never over the icon (right half: left, else right)
  function sideFor(S, e) {
    // DD presenter: never over its anchor or the hero's cell; prefer the side away from the legend column
    var ax = S.origin[0] + e.cx - 6, ay = S.origin[1] + e.cy - 6, tw = 240, th = 120, G = 4, W = BE.stage.W, H = BE.stage.H;
    var hero = S.you ? { x: S.origin[0] + S.you.cx - 10, y: S.origin[1] + S.you.cy - 10, w: 20, h: 20 } : null;
    var order = e.cx > S.VW * 0.55 ? ['left', 'right', 'above', 'below'] : ['right', 'left', 'above', 'below'];
    for (var k = 0; k < order.length; k++) {
      var s = order[k], x = s === 'left' ? ax - G - tw : s === 'right' ? ax + 12 + G : ax, y = s === 'above' ? ay - G - th : s === 'below' ? ay + 12 + G : ay;
      if ((s === 'left' || s === 'right') && (x < G || x + tw > W - G)) continue;
      if ((s === 'above' || s === 'below') && (y < G || y + th > H - G)) continue;
      x = Math.max(G, Math.min(W - tw - G, x)); y = Math.max(G, Math.min(H - th - G, y));
      if (hero && e.p.kind !== 'you' && x < hero.x + hero.w && hero.x < x + tw && y < hero.y + hero.h && hero.y < y + th) continue;
      return s;
    }
    return order[0];
  }
  // tooltip state: steps of the path from the hero (or the fog edge), recall
  function tipState(S, p) {
    var W = S.W;
    if (S.recall) return { recall: true };
    if (p.kind === 'intel') {
      var fe = fogEdge(W, p.at);
      var rl = regionLine(W, p.at[0], p.at[1]);
      return { fog: fe ? fe.length : 0, fogRegion: rl && (rl.R.exclusive ? (W.cfg.intel >= 1 ? rl.R.name : null) : null) };
    }
    if (p.kind === 'lair') return {};
    var path = findPath(W, function (x, y) { return Math.max(Math.abs(x - p.at[0]), Math.abs(y - p.at[1])) <= (p.kind === 'flag' || p.kind === 'pile' ? 0 : 1); });
    return { steps: path ? path.length : 0, path: path };
  }
  // a click in the fog walks to the reachable explored cell closest to it (§14.2)
  function fogEdge(W, target) {
    var best = null, bestD = 1e9;
    var hx = W.hero[0], hy = W.hero[1];
    var prev = new Int32Array(N * N).fill(-2), start = hy * N + hx, q = [start], qi = 0; prev[start] = -1;
    while (qi < q.length) {
      var c = q[qi++], x = c % N, y = Math.floor(c / N), d = dist([x, y], target);
      if (d < bestD - 1e-9) { bestD = d; best = c; }
      for (var dy = -1; dy <= 1; dy++) for (var dx = -1; dx <= 1; dx++) {
        if (!dx && !dy) continue;
        var nx = x + dx, ny = y + dy, ni = at(W, nx, ny);
        if (ni < 0 || prev[ni] !== -2 || !walkable(W, nx, ny)) continue;
        if (dx && dy && (!walkable(W, x + dx, y) || !walkable(W, x, y + dy))) continue;
        prev[ni] = c; q.push(ni);
      }
    }
    if (best == null) return null;
    var path = []; var cc = best; while (cc !== start && cc >= 0) { path.unshift([cc % N, Math.floor(cc / N)]); cc = prev[cc]; }
    return path;
  }

  /* =================================================================== drawing */
  function drawTerrain(c, W, p, ox, oy, VW, VH) {
    var g = c.getContext('2d');
    g.fillStyle = COL.void; g.fillRect(0, 0, VW, VH);
    var x0 = Math.max(0, Math.floor(-ox / p)), x1 = Math.min(N - 1, Math.floor((VW - ox) / p)), y0 = Math.max(0, Math.floor(-oy / p)), y1 = Math.min(N - 1, Math.floor((VH - oy) / p));
    var x, y, i;
    for (y = y0; y <= y1; y++) for (x = x0; x <= x1; x++) { i = y * N + x; if (W.col[i] === COL.void) continue; g.fillStyle = W.col[i]; g.fillRect(ox + x * p, oy + y * p, p, p); }
    // the coast: 1 px on the land side, border (#3A3443) in the fog, the coast colour (#A89A78) once explored
    for (y = y0; y <= y1; y++) for (x = x0; x <= x1; x++) {
      i = y * N + x; if (!W.land[i]) continue;
      var px = ox + x * p, py = oy + y * p;
      g.fillStyle = W.explored[i] ? COL.coast : COL.fogCoast;
      if (!isLand(W, x, y - 1)) g.fillRect(px, py, p, 1);
      if (!isLand(W, x, y + 1)) g.fillRect(px, py + p - 1, p, 1);
      if (!isLand(W, x - 1, y)) g.fillRect(px, py, 1, p);
      if (!isLand(W, x + 1, y)) g.fillRect(px + p - 1, py, 1, p);
    }
    // region borders: 1-px dotted border_hi where a discovered region meets another (the exclusive outline is its own)
    g.fillStyle = COL.borderHi;
    for (y = y0; y <= y1; y++) for (x = x0; x <= x1; x++) {
      i = y * N + x; if (!W.land[i]) continue;
      var r0 = W.region[i], R0 = W.regions[r0];
      [[1, 0], [0, 1]].forEach(function (d) {
        var j = at(W, x + d[0], y + d[1]); if (j < 0 || !W.land[j]) return;
        var r1 = W.region[j]; if (r1 === r0) return;
        var R1 = W.regions[r1];
        if (!(R0.discovered || R1.discovered) || R0.exclusive || R1.exclusive) return;
        var k;
        if (d[0]) { var bx = ox + (x + 1) * p; for (k = 0; k < p; k++) if (((bx + oy + y * p + k) & 1) === 0) g.fillRect(bx, oy + y * p + k, 1, 1); }
        else { var by = oy + (y + 1) * p; for (k = 0; k < p; k++) if (((ox + x * p + k + by) & 1) === 0) g.fillRect(ox + x * p + k, by, 1, 1); }
      });
    }
  }
  function isLand(W, x, y) { var i = at(W, x, y); return i >= 0 && !!W.land[i]; }
  // the exclusive region's dashed outline in the boss colour (Lair Intel 1), even over unexplored ground
  function drawOutline(c, W, p, ox, oy, VW, VH) {
    var g = c.getContext('2d'); g.clearRect(0, 0, VW, VH);
    if (W.cfg.intel < 1) return;
    var ex = W.excl.id; g.fillStyle = W.huntColor;
    function inEx(x, y) { var i = at(W, x, y); return i >= 0 && W.land[i] && W.region[i] === ex; }
    function dash(px, py) { if (((px + py) % 6 + 6) % 6 < 4) g.fillRect(px, py, 1, 1); }
    for (var y = 0; y < N; y++) for (var x = 0; x < N; x++) {
      if (!inEx(x, y)) continue;
      var px = ox + x * p, py = oy + y * p, k;
      if (px > VW || py > VH || px + p < 0 || py + p < 0) continue;
      if (!inEx(x, y - 1)) for (k = 0; k < p; k++) dash(px + k, py);
      if (!inEx(x, y + 1)) for (k = 0; k < p; k++) dash(px + k, py + p - 1);
      if (!inEx(x - 1, y)) for (k = 0; k < p; k++) dash(px, py + k);
      if (!inEx(x + 1, y)) for (k = 0; k < p; k++) dash(px + p - 1, py + k);
    }
  }
  // Intel circles (radius in cells, scaled with the map) on the fill canvas; their outlines and the 1-px rings around
  // pulsing Hunt markers on the pulse canvas (100 <-> 40 % alpha, 1.2-s sine)
  function drawCircles(fc, pc, W, S, p) {
    var g = fc.getContext('2d'), q = pc.getContext('2d');
    g.clearRect(0, 0, S.VW, S.VH); q.clearRect(0, 0, S.VW, S.VH);
    var hc = rgb(W.huntColor);
    W.pois.forEach(function (o) {
      if (S.off[o.cat]) return;
      var c = S.cellPx(o.at[0], o.at[1]), cx0 = Math.round(c[0]), cy0 = Math.round(c[1]);
      if (o.kind === 'intel') {
        var R = o.r * p;
        g.fillStyle = css(hc, 0.13);
        for (var yy = -R; yy <= R; yy++) { var w2 = Math.floor(Math.sqrt(R * R - yy * yy)); g.fillRect(cx0 - w2, cy0 + yy, 2 * w2 + 1, 1); }
        ring(q, cx0, cy0, R, W.pulseColor);
      } else if (o.pulse) ring(q, cx0, cy0, 8, W.pulseColor);
    });
  }
  function drawCreatures(c, W, S, p) {
    var g = c.getContext('2d'); g.clearRect(0, 0, S.VW, S.VH);
    var sz = Math.max(4, Math.round(p / 2));   // dots grow with the zoom step (icons stay 12 x 12)
    (W.cfg.creatures || []).forEach(function (cr) {
      var cc = S.cellPx(W.hero[0] + cr.at[0], W.hero[1] + cr.at[1]), x = Math.round(cc[0] - sz / 2), y = Math.round(cc[1] - sz / 2);
      g.fillStyle = COL.ink; g.fillRect(x - 1, y - 1, sz + 2, sz + 2);
      g.fillStyle = cr.threat ? COL.danger : COL.muted; g.fillRect(x, y, sz, sz);
      if (sz >= 6) { g.fillStyle = 'rgba(255,255,255,0.35)'; g.fillRect(x, y, sz - 1, 1); g.fillRect(x, y, 1, sz - 1); }
    });
  }
  // the travel path: a dotted line from the hero, a diamond on the last cell (DD path style)
  function drawPath(c, S, cells) {
    var g = c.getContext('2d'); g.clearRect(0, 0, S.VW, S.VH);
    if (!cells || !cells.length) return;
    var pts = [S.W.hero].concat(cells);
    g.fillStyle = COL.accent;
    for (var k = 0; k < pts.length - 1; k++) {
      var a = S.cellPx(pts[k][0], pts[k][1]), b = S.cellPx(pts[k + 1][0], pts[k + 1][1]);
      var n = Math.max(1, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 4));
      for (var s = k === 0 ? 2 : 0; s < n; s++) { var x = Math.round(a[0] + (b[0] - a[0]) * s / n), y = Math.round(a[1] + (b[1] - a[1]) * s / n); g.fillStyle = COL.ink; g.fillRect(x - 1, y - 1, 3, 3); g.fillStyle = COL.accent; g.fillRect(x - 1, y - 1, 2, 2); }
    }
    var e = S.cellPx(pts[pts.length - 1][0], pts[pts.length - 1][1]), ex = Math.round(e[0]), ey = Math.round(e[1]), big = 3;
    g.fillStyle = COL.ink; for (var d = -big - 1; d <= big + 1; d++) { var w = big + 1 - Math.abs(d); g.fillRect(ex - w, ey + d, 2 * w, 1); }
    g.fillStyle = COL.accent; for (var d2 = -big; d2 <= big; d2++) { var w2 = big - Math.abs(d2); g.fillRect(ex - w2, ey + d2, Math.max(1, 2 * w2), 1); }
  }
  // the minimap (§14.6) redrawn from the same island: 28 x 28 cells at 3 px, 13 cells west / north of the hero
  function redrawMinimap(hud, W) {
    var frame = hud.minimap; if (!frame) return;
    frame.innerHTML = '';
    var c = cv(84, 84, 'hud-mm-cv'), mk = cv(84, 84, 'hud-mm-cv'); BE.at(c, 1, 1, 84, 84); BE.at(mk, 1, 1, 84, 84);
    frame.appendChild(c); frame.appendChild(mk);
    var g = c.getContext('2d'), hx = W.hero[0], hy = W.hero[1];
    function P(x, y) { return [(x - hx + 13) * 3, (y - hy + 13) * 3]; }
    for (var mj = 0; mj < 28; mj++) for (var mi = 0; mi < 28; mi++) {
      var x = hx - 13 + mi, y = hy - 13 + mj, i = at(W, x, y);
      g.fillStyle = i < 0 ? COL.void : W.col[i]; g.fillRect(mi * 3, mj * 3, 3, 3);
    }
    // the camera box: the map area's world rect (about 11 x 8 cells)
    var bw = Math.round((BE.stage.W - 240) / 64 * 3), bh = Math.round(BE.stage.H / 64 * 3), bx = Math.round(13 * 3 + 1.5 - bw / 2), by = Math.round(13 * 3 + 1.5 - bh / 2);
    g.fillStyle = COL.borderHi; g.fillRect(bx, by, bw, 1); g.fillRect(bx, by + bh - 1, bw, 1); g.fillRect(bx, by, 1, bh); g.fillRect(bx + bw - 1, by, 1, bh);
    var huntMarks = [];
    W.pois.forEach(function (p) {
      var q = P(p.at[0], p.at[1]);
      if (p.kind === 'intel') { ring(g, q[0] + 1, q[1] + 1, p.r * 3, W.huntColor); huntMarks.push(q); return; }
      if (q[0] < 0 || q[0] > 81 || q[1] < 0 || q[1] > 81) return;
      if (p.kind === 'flag') { g.fillStyle = '#EDE4D0'; g.fillRect(q[0], q[1], 1, 3); g.fillRect(q[0] + 1, q[1], 2, 1); g.fillRect(q[0] + 1, q[1] + 1, 1, 1); return; }
      if (p.kind === 'pile') { g.fillStyle = COL.gold; g.fillRect(q[0] + 1, q[1] + 1, 1, 1); return; }
      var col = { hunt: W.huntColor, quests: COL.accent, traders: COL.success, fountains: COL.mana, chests: COL.gold }[p.cat] || COL.text;
      if (p.kind === 'giver' && p.status === 'active' && !p.clue) col = COL.muted;
      if (p.kind === 'giver' && p.status === 'done') col = COL.dim;
      if (p.kind === 'structure' && p.destroyed) { g.fillStyle = '#6E665F'; g.fillRect(q[0], q[1] + 1, 3, 1); g.fillRect(q[0] + 1, q[1], 1, 3); return; }
      if (p.kind === 'fountain' && p.state !== 'ready') col = p.state === 'scorched' ? '#3A2A26' : '#6D7F99';
      g.fillStyle = col; g.fillRect(q[0], q[1], 3, 3);
      if (p.pulse) huntMarks.push(q);
    });
    (W.cfg.creatures || []).forEach(function (cr) { var q = P(hx + cr.at[0], hy + cr.at[1]); g.fillStyle = cr.threat ? COL.danger : COL.muted; g.fillRect(q[0], q[1], 3, 3); });
    var y0 = P(hx, hy); g.fillStyle = COL.accent; g.fillRect(y0[0] - 1, y0[1] - 1, 5, 5); g.fillStyle = COL.white; g.fillRect(y0[0], y0[1], 3, 3);
    // the flag outside the window: a 3-px tick on the frame's edge pointing at it
    W.pois.forEach(function (p) {
      if (p.kind !== 'flag') return;
      var fp = P(p.at[0], p.at[1]); if (fp[0] >= 0 && fp[0] <= 81 && fp[1] >= 0 && fp[1] <= 81) return;
      var dx = fp[0] + 1 - 41.5, dy = fp[1] + 1 - 41.5, t = Math.min(41 / Math.abs(dx || 1e-6), 41 / Math.abs(dy || 1e-6));
      var tx = Math.max(1, Math.min(82, Math.round(41.5 + dx * t))), ty = Math.max(1, Math.min(82, Math.round(41.5 + dy * t)));
      g.fillStyle = '#EDE4D0';
      if (Math.abs(dx * t) >= 40.5) g.fillRect(dx > 0 ? 81 : 0, ty - 1, 3, 3); else g.fillRect(tx - 1, dy > 0 ? 81 : 0, 3, 3);
    });
    var mg = mk.getContext('2d');
    BE.idle(function (t) {
      mg.clearRect(0, 0, 84, 84);
      var a = BE.off() ? 1 : 0.7 + 0.3 * Math.cos(2 * Math.PI * t / 1.2);
      mg.globalAlpha = a; mg.fillStyle = W.pulseColor;
      huntMarks.forEach(function (q) {
        if (q[0] < 1 || q[0] > 80 || q[1] < 1 || q[1] > 80) return;
        mg.fillRect(q[0] - 1, q[1] - 1, 5, 1); mg.fillRect(q[0] - 1, q[1] + 3, 5, 1); mg.fillRect(q[0] - 1, q[1], 1, 3); mg.fillRect(q[0] + 3, q[1], 1, 3);
      });
      mg.globalAlpha = 1;
    }, mk);
  }

  /* =================================================================== the legend column */
  function legendIcon(cat, W) {
    if (cat.id === 'regions') {   // a dotted border swatch in title_text
      var c = cv(12, 12), g = c.getContext('2d'); g.fillStyle = COL.title;
      for (var k = 1; k < 11; k += 2) { g.fillRect(k, 1, 1, 1); g.fillRect(k + 1, 10, 1, 1); g.fillRect(1, k + 1, 1, 1); g.fillRect(10, k, 1, 1); }
      g.fillRect(4, 5, 4, 1); g.fillRect(4, 7, 3, 1);
      return h('span.wm-ic', { style: { width: '12px', height: '12px' } }, c);
    }
    return icon(cat.icon, cat.id === 'hunt' ? W.huntColor : cat.id === 'quests' ? COL.accent : null);
  }
  function legendCounts(W) {
    var cnt = { hunt: 0, quests: 0, traders: 0, fountains: [0, 0], chests: 0 };
    W.pois.forEach(function (p) {
      if (p.cat === 'hunt') cnt.hunt++;
      if (p.kind === 'giver' && !p.clue && (p.status === 'offer' || p.status === 'ready')) cnt.quests++;
      if (p.kind === 'trader') cnt.traders++;
      if (p.kind === 'fountain') { cnt.fountains[1]++; if (p.state === 'ready') cnt.fountains[0]++; }
      if ((p.kind === 'chest' || p.kind === 'bigchest' || p.kind === 'shrine') && !p.opened) cnt.chests++;
    });
    if (W.cfg.intel >= 1) cnt.hunt++;   // the exclusive region's outline and name
    return { hunt: String(cnt.hunt), quests: String(cnt.quests), traders: String(cnt.traders), fountains: cnt.fountains[0] + '/' + cnt.fountains[1],
      chests: String(cnt.chests), regions: W.regionsDiscovered + '/' + W.regionsTotal };
  }
  function buildLegend(S, ctx) {
    var W = S.W, b = W.boss, leg = S.leg, A = ctx.scenario('A'), stage = [];
    // THE HUNT block (§14.5): portrait 64 x 64, name in the boss colour, LAIR INTEL, the objective with the gate chip,
    // the Next line, the sources
    var head = h('div.SectionHeader.wm-sec', { text: 'The Hunt' });
    var well = h('div.InsetPanel.wm-well', BE.art(b.art, { size: 64, label: b.shortName }));
    var names = h('div.wm-names', h('div.HeadingLabel.c-hunt', { text: b.shortName }), h('div.MicroLabel', { text: b.title }), h('div.MicroHuntLabel.wm-biome', { text: b.biome }));
    var top = h('div.wm-hunt-top', well, names);
    var intel = h('div.wm-intel', h('span.MicroBoldLabel', { text: 'Lair Intel ' }), U.intelPips(W.cfg.intel, 3, b.color), h('span.MicroBoldLabel.c-hunt', { text: ' ' + W.cfg.intel + '/3' }));
    var objText = b.id === 'glacius' ? '◆ ' + b.objectiveLines[0].replace('n/3', A.structures.done + '/3') : '◆ ' + b.objectiveLines[0];
    var obj = h('div.HuntLabel.wm-obj', h('span', { text: objText + ' ' }), U.chip(A.gateChip, { kind: 'hunt' }));
    var nextLines = { 0: 'Find clues: clue sites, clue quests, rumors from traders, or ' + b.shortName + '\'s land.', 1: 'Its land is known. Intel 2 marks its structures.', 2: 'Search the circles. Intel 3 marks the lair.', 3: 'The lair is marked.' };
    var next = h('div.MutedLabel.wm-next', { text: 'Next: ' + nextLines[W.cfg.intel] });
    var hs = W.cfg.hunt;
    var src = h('div.MicroLabel.wm-src', { text: 'Clue sites ' + hs.clueSites + ' · clue quests ' + hs.clueQuests + ' · rumors bought ' + hs.rumors });
    [head, top, intel, obj, next, src].forEach(function (el) { leg.appendChild(el); });
    stage.push({ el: head, kind: 'section' }, { el: well, kind: 'well' }, { el: names, kind: 'row' }, { el: intel, kind: 'row' }, { el: obj, kind: 'row' }, { el: next, kind: 'row' }, { el: src, kind: 'row' });
    S.huntBlock = { well: well, intel: intel };
    // LEGEND: the six filters (click toggles; Shift + key toggles; the key alone jumps)
    var lh = h('div.SectionHeader.wm-sec', { text: 'Legend' });
    leg.appendChild(lh); stage.push({ el: lh, kind: 'section' });
    var counts = legendCounts(W);
    S.rows = {};
    CATS.forEach(function (cat) {
      var on = !S.off[cat.id];
      var box = U.glyph('checkbox_' + (on ? 'on' : 'off'), on ? 'var(--accent)' : 'var(--border-hi)');
      var row = h('div.wm-row', { attrs: { tabindex: '0', title: '' } },
        h('span.wm-check', box), legendIcon(cat, W), h('span.BodyLabel.wm-rname', { text: cat.name }),
        h('span.BodyLabel.wm-rcount', { text: counts[cat.id], style: { color: cat.color || 'var(--hunt)' } }), U.keycap(cat.key, 'dim'));
      row.rig = BE.hover.small(row, { content: '.wm-check, .wm-ic' });
      row.addEventListener('click', function () { finishOpening(S); toggleCat(S, cat.id); });
      leg.appendChild(row);
      S.rows[cat.id] = row;
      stage.push({ el: row, kind: 'row' });
    });
    var always = h('div.MicroDimLabel.wm-always', { text: 'Always shown: you, the flag, creatures in view' });
    leg.appendChild(always); stage.push({ el: always, kind: 'row' });
    // ZOOM: the three steps as a tab bar (the plate slides with S21 on a zoom change)
    var zh = h('div.SectionHeader.wm-sec', { text: 'Zoom · wheel, + −' });
    var tabs = U.tabs(STEPS, S.view.step, { kind: 'tabbar' });
    tabs.classList.add('wm-zoom');
    Array.prototype.forEach.call(tabs.children, function (t, k) { t.addEventListener('click', function () { setStep(S, k, null); }); });
    leg.appendChild(zh); leg.appendChild(tabs);
    stage.push({ el: zh, kind: 'section' }, { el: tabs, kind: 'row' });
    S.zoomTabs = tabs;
    S.stage = stage;
  }
  // Recall mode: the destinations (the camp, every discovered fountain that is not scorched; the scorched one dimmed)
  function buildRecallLegend(S, ctx) {
    var W = S.W, leg = S.leg, stage = [];
    var head = h('div.SectionHeader.wm-sec', { text: 'Destinations' });
    leg.appendChild(head); stage.push({ el: head, kind: 'section' });
    var dests = W.pois.filter(function (p) { return p.kind === 'camp' || p.kind === 'fountain'; });
    dests.sort(function (a, b) { return (a.kind === 'camp' ? -1 : 0) - (b.kind === 'camp' ? -1 : 0) || (a.state === 'scorched') - (b.state === 'scorched') || dist(a.at, [CX, CY]) - dist(b.at, [CX, CY]); });
    S.destRows = {};
    dests.forEach(function (p) {
      var scorched = p.state === 'scorched';
      var state = p.kind === 'camp' ? { t: 'Rest by the fire', c: 'MicroLabel' } : p.state === 'ready' ? { t: 'Ready', c: 'MicroInfoLabel' }
        : p.state === 'cooling' ? { t: 'Cooling · ' + p.turns + ' turns', c: 'MicroWarningLabel' } : { t: 'Scorched · dry for good', c: 'MicroDangerLabel' };
      var row = h('div.ListRowCompact.wm-dest' + (scorched ? '.disabled' : ''), { data: { id: p.id } }, poiIcon(W, p),
        h('span.wm-dcol', h('span.BodyLabel.wm-dname', { text: p.name }), h('span.' + state.c, { text: state.t })));
      if (scorched) row.classList.add('wm-dim');
      if (!scorched) { row.rig = BE.hover.small(row, { content: '.wm-ic' }); row.addEventListener('click', function () { var e = S.els.filter(function (x) { return x.p === p; })[0]; setCursor(S, e, true); }); }
      leg.appendChild(row); S.destRows[p.id] = row; stage.push({ el: row, kind: 'row' });
    });
    var sep = h('div.TipSeparator.wm-rsep'); leg.appendChild(sep); stage.push({ el: sep, kind: 'row' });
    var slot = U.slot({ kind: 'bag', art: 'scroll_of_recall', count: 1, rarity: 'common', short: 'RECALL' });
    var scroll = h('div.wm-scroll', slot, h('span.wm-dcol', h('span.BodyLabel', { text: 'Scroll of Recall' }), h('span.MicroLabel', { text: 'Used on confirm' }), h('span.MicroLabel', { text: 'Esc keeps it' })));
    leg.appendChild(scroll); stage.push({ el: scroll, kind: 'row' });
    var go = U.button('Recall here', { kind: 'primary', chip: '1 TURN', w: 148 }), cancel = U.button('Cancel', { kind: 'action', w: 148 });
    cancel.appendChild(h('span.KeyCapDim.wm-bkey', { text: 'ESC' }));
    go.addEventListener('click', function () { closeMap(S, ctx, 'recall'); });
    cancel.addEventListener('click', function () { closeMap(S, ctx, 'cancel'); });
    var btns = h('div.wm-rbtns', go, cancel);
    leg.appendChild(btns); stage.push({ el: btns, kind: 'buttons' });
    S.stage = stage;
  }

  /* =================================================================== interaction */
  function setCursor(S, e, instantTip) {
    if (!e) return;
    if (S.cursor && S.cursor.el) S.cursor.el.remove();
    if (S.cellEl) { S.cellEl.remove(); S.cellEl = null; }
    if (S.cellTip) { S.cellTip.remove(); S.cellTip = null; }
    S.cellCur = null;
    var c = brackets(18, 18, COL.accent);
    BE.at(c, -3, -3);
    e.el.appendChild(c);
    S.cursor = { e: e, el: c };
    if (S.destRows) Object.keys(S.destRows).forEach(function (id) { S.destRows[id].classList.toggle('selected', id === e.p.id); });
    if (instantTip && e.el.tooltip) e.el.tooltip.open(true);
  }
  function toggleCat(S, id, quiet) {
    S.off[id] = !S.off[id];
    var row = S.rows && S.rows[id];
    if (row) {
      row.classList.toggle('off', !!S.off[id]);
      var g = row.querySelector('.glyph');
      g.className = 'glyph g-checkbox_' + (S.off[id] ? 'off' : 'on') + ' box'; g.style.color = S.off[id] ? 'var(--border-hi)' : 'var(--accent)';
      if (!quiet && row.rig) row.rig.press();
    }
    S.render();
    if (!quiet) S.els.forEach(function (e) { if (e.p.cat === id && !S.off[id]) popIn(e.el, 0); });
  }
  function popIn(el, delay) {
    if (BE.off()) return;
    var s = BE.body(el).spring('wmPop', 's', K.SLOT);
    s.hold(0.6);
    if (delay) { el.style.visibility = 'hidden'; BE.after(delay, function () { el.style.visibility = ''; s.setTarget(1, true); }); } else s.setTarget(1, true);
  }
  // zoom one step about a point (stage px in the viewport), on a 150/10 spring (the drawing scales, then rests crisp)
  function setStep(S, step, about) {
    step = Math.max(0, Math.min(2, step));
    if (S.cellTip) { S.cellTip.remove(); S.cellTip = null; }
    var v = S.view; if (step === v.step) { if (!BE.off()) BE.body(S.stack).spring('zoomS', 's', K.DEFAULT).kick(step === 2 ? 1.5 : -1.5); return; }
    var oldP = v.p, newP = S.PITCHES[step];
    var ax = about ? about[0] : S.VW / 2, ay = about ? about[1] : S.VH / 2;
    var cellX = (ax - S.ox) / oldP, cellY = (ay - S.oy) / oldP;
    var oldStep = v.step;
    v.step = step; v.p = newP;
    v.cx = cellX - (ax - S.VW / 2) / newP; v.cy = cellY - (ay - S.VH / 2) / newP;
    S.render();
    if (!BE.off()) { var b = BE.body(S.stack, { pivot: Math.round(ax) + 'px ' + Math.round(ay) + 'px', round: false }); b.pivot(Math.round(ax) + 'px ' + Math.round(ay) + 'px'); b.spring('zoomS', 's', K.DEFAULT).snap(oldP / newP).setTarget(1, true); }
    if (S.zoomTabs) {
      var tabs = S.zoomTabs.children, from = tabs[oldStep], to = tabs[step];
      Array.prototype.forEach.call(tabs, function (t, k) { t.classList.toggle('selected', k === step); });
      M.tabSlide(null, step > oldStep ? 1 : -1, to, from.offsetLeft - to.offsetLeft);
    }
  }
  function closeMap(S, ctx, why) {
    if (S.closing) return; S.closing = true;
    if (BE.tips && BE.tips.presenter.cur) BE.tips.presenter.cur.close();
    BE.tween({ from: 0.85, to: 0, dur: 0.10, update: function (v) { S.scrim.style.opacity = v; } });
    M.windowClose(S.win, function () {
      S.win.style.visibility = 'hidden';
      if (ctx.live) ctx.go('in_run_hud', { via: 'cut' });
    });
    void why;
  }
  function wireLive(S, ctx) {
    var vp = S.vp, drag = null;
    vp.addEventListener('wheel', function (e) {
      e.preventDefault(); finishOpening(S);
      var br = vp.getBoundingClientRect(), z = BE.stage.scale || 1;
      setStep(S, S.view.step + (e.deltaY < 0 ? 1 : -1), [(e.clientX - br.left) / z, (e.clientY - br.top) / z]);
    }, { passive: false });
    vp.addEventListener('pointerdown', function (e) { finishOpening(S); if (S.cellTip) { S.cellTip.remove(); S.cellTip = null; } drag = { x: e.clientX, y: e.clientY, cx: S.view.cx, cy: S.view.cy, moved: false }; });
    window.addEventListener('pointermove', function (e) {
      if (!drag || !vp.isConnected) return;
      var dx = (e.clientX - drag.x) / BE.stage.scale, dy = (e.clientY - drag.y) / BE.stage.scale;
      if (!drag.moved && Math.hypot(dx, dy) < 4) return;
      drag.moved = true;
      if (S.cellTip) { S.cellTip.remove(); S.cellTip = null; }
      S.view.cx = drag.cx - dx / S.view.p; S.view.cy = drag.cy - dy / S.view.p; S.render();
    });
    window.addEventListener('pointerup', function () { drag = null; });
    // the map's cursor moves diagonally with PageUp / PageDown (§14.2): claim them so they reach the handler below before
    // the navigator (Shift+PgUp / Shift+PgDn still page the navigator; an unhandled page key still does)
    ctx.wantsPageKeys = true;
    ctx.onKey(function (e) {
      if (!S.win.isConnected || S.closing) return false;
      finishOpening(S);
      var k = e.key;
      if (k === 'Escape') { closeMap(S, ctx, 'close'); return true; }
      if (k === 'm' || k === 'M') { if (!ctx.live) return false; closeMap(S, ctx, 'close'); return true; }
      if (k === '+' || k === '=') { setStep(S, S.view.step + 1, cursorPx(S)); return true; }
      if (k === '-' || k === '_') { setStep(S, S.view.step - 1, cursorPx(S)); return true; }
      if (k === ' ') { S.view.cx = S.W.hero[0] + 0.5; S.view.cy = S.W.hero[1] + 0.5; S.render(); return true; }
      if (k === 'Enter') { closeMap(S, ctx, S.recall ? 'recall' : 'travel'); return true; }
      if (k === 'Tab') { jump(S, null, e.shiftKey ? -1 : 1); return true; }
      var arrows = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1], Home: [-1, -1], PageUp: [1, -1], End: [-1, 1], PageDown: [1, 1] };
      if (arrows[k] && !S.recall) { var st = e.shiftKey ? 8 : 1; moveCell(S, arrows[k][0] * st, arrows[k][1] * st); return true; }
      if (arrows[k] && S.recall) { jump(S, null, arrows[k][0] + arrows[k][1] >= 0 ? 1 : -1); return true; }
      var cat = CATS.filter(function (c) { return c.key === k.toUpperCase(); })[0];
      if (cat && !S.recall) { if (e.shiftKey) toggleCat(S, cat.id); else jump(S, cat.id, 1); return true; }
      return false;
    });
  }
  function cursorPx(S) { var e = S.cursor && S.cursor.e; return e ? [e.cx, e.cy] : S.cellCur ? S.cellPx(S.cellCur[0], S.cellCur[1]) : null; }
  // the keyboard map cursor (§14.2): arrows move it 1 cell (Shift: 8), the view pans to keep it >= 4 cells inside, and
  // its cell's tooltip shows at once (keyboard), with the travel path and the cost ghost
  function moveCell(S, dx, dy) {
    var W = S.W, c = S.cellCur || (S.cursor ? S.cursor.e.p.at.slice() : W.hero.slice());
    c = [Math.max(0, Math.min(N - 1, c[0] + dx)), Math.max(0, Math.min(N - 1, c[1] + dy))];
    S.cellCur = c;
    if (S.cursor && S.cursor.el) { S.cursor.el.remove(); S.cursor = null; }
    var p = S.view.p, m = 4 * p, px = S.cellPx(c[0], c[1]);
    if (px[0] < m || px[0] > S.VW - m || px[1] < m || px[1] > S.VH - m) {
      S.view.cx += px[0] < m ? (px[0] - m) / p : px[0] > S.VW - m ? (px[0] - S.VW + m) / p : 0;
      S.view.cy += px[1] < m ? (px[1] - m) / p : px[1] > S.VH - m ? (px[1] - S.VH + m) / p : 0;
      S.render(); px = S.cellPx(c[0], c[1]);
    }
    if (S.cellEl) S.cellEl.remove();
    var sz = Math.max(10, p + 6), br = brackets(sz, sz, COL.accent);
    BE.at(br, Math.round(px[0] - sz / 2), Math.round(px[1] - sz / 2));
    S.stack.appendChild(br); S.cellEl = br;
    if (BE.tips && BE.tips.presenter.cur) BE.tips.presenter.cur.close();
    if (S.cellTip) S.cellTip.remove();
    var marker = S.els.filter(function (e) { return e.p.at[0] === c[0] && e.p.at[1] === c[1] && !S.off[e.p.cat]; })[0];
    var st = marker ? tipState(S, marker.p) : cellState(S, c);
    S.pathCells = st.path || null; drawPath(S.cvs.path, S, S.pathCells);
    if (S.hud && !S.recall) ghost(S.hud, st.path ? st.path.length : 0);
    var tip = marker ? poiTip(W, marker.p, st) : cellTip(S, c, st);
    S.layerTip.appendChild(tip);
    var r = { x: Math.round(S.origin[0] + px[0] - sz / 2), y: Math.round(S.origin[1] + px[1] - sz / 2), w: sz, h: sz };
    var e0 = { cx: px[0], cy: px[1], p: { kind: 'cell' } };
    if (BE.tips) { BE.tips.place(tip, r, sideFor(S, e0), { pop: true }); } else U.placeTooltip(tip, r, sideFor(S, e0));
    S.cellTip = tip;
  }
  function cellState(S, c) {
    var W = S.W, i = at(W, c[0], c[1]);
    if (i < 0 || !W.explored[i]) { var fe = fogEdge(W, c); return { fog: fe ? fe.length : 0, path: fe }; }
    var path = findPath(W, function (x, y) { return x === c[0] && y === c[1]; });
    return { steps: path ? path.length : 0, path: path };
  }
  // §14.2 cell tooltips: explored "Greywater Woods" · "Whispering Woods · Lv 5-9 · 14 steps" (the biome as the title
  // before the region is named); unexplored "Unexplored" (+ the region Intel names) · "Travel toward it: …"
  function cellTip(S, c, st) {
    var W = S.W, i = at(W, c[0], c[1]), foot = FOOT;
    if (i < 0 || !W.land[i]) return BE.tips ? BE.tips.build({ title: W.explored[i] ? 'The sea' : 'Unexplored', sections: [[{ text: 'No known path.', color: 'text-muted' }]] }) : U.tooltip({ title: 'The sea' });
    var R = W.regions[W.region[i]], biome = BIOMES[W.biome[i]].name, band = 'Lv ' + (R.exclusive ? '9-13' : BANDS[R.ring]);
    var named = R.exclusive ? W.cfg.intel >= 1 : R.discovered;
    if (!W.explored[i]) {
      return BE.tips.build({ title: 'Unexplored' + (R.exclusive && named ? ' · ' + R.name : ''), titleColor: R.exclusive && named ? 'hunt' : null,
        sections: [[{ text: 'Travel toward it: ' + steps(st.fog) + ' to the edge of the known map.' }]], footer: foot, hunt: W.cfg.boss });
    }
    var stepTxt = st.steps ? steps(st.steps) : 'No known path.';
    return BE.tips.build({ title: named ? R.name : biome, titleColor: R.exclusive ? 'hunt' : null,
      sections: [[{ text: (named ? biome + ' · ' : '') + band + ' · ' + stepTxt }]], footer: foot, hunt: W.cfg.boss });
  }
  // Tab / H Q T F C R: the next marker among the shown categories, nearest to the hero first (Hunt first for Tab)
  function jump(S, cat, dir) {
    var W = S.W;
    var cands = S.els.filter(function (e) { return !S.off[e.p.cat] && (!S.recall || e.selectable) && (cat ? e.p.cat === cat : true) && e.p.kind !== 'flag'; });
    if (!cands.length) return;
    cands.sort(function (a, b) { return (cat || S.recall ? 0 : (a.p.cat === 'hunt' ? -1 : 0) - (b.p.cat === 'hunt' ? -1 : 0)) || dist(a.p.at, W.hero) - dist(b.p.at, W.hero); });
    var cur = S.cursor ? cands.indexOf(S.cursor.e) : -1;
    var next = cands[(cur + (dir || 1) + cands.length) % cands.length];
    if (next.cx < 0 || next.cy < 0 || next.cx > S.VW || next.cy > S.VH) { S.view.cx = next.p.at[0] + 0.5; S.view.cy = next.p.at[1] + 0.5; S.render(); }
    setCursor(S, next, true);
    if (next.rig) next.rig.enter(1);
  }

  /* =================================================================== motion: open, unroll, staged legend, pings */
  function finishOpening(S) {
    if (S.unroll && S.unroll.finish) S.unroll.finish();
    // the state's forced look (a scripted hover for the screenshot) leaves at the first real input
    if (S.forced) { S.forced.forEach(function (el) { if (el && el.parentNode) el.parentNode.removeChild(el); }); S.forced = null; S.pathCells = null; drawPath(S.cvs.path, S, null); if (S.hud && !S.recall) ghost(S.hud, 0); }
  }
  // DD's staged opening (UiOpening, the dungeon window cap): sections from 0.04 s, 0.03 s apart, rows 0.02 s apart,
  // nothing starts after 0.10 s; each part fades 0.08 s while a SNAP spring lifts it 4 px; the picture well BOUNCEs
  // from 6 px above
  function ddStage(list, t0) {
    if (BE.off()) return;
    var t = (t0 || 0) + 0.04, first = true;
    list.forEach(function (it) {
      if (!first) t += it.kind === 'section' ? 0.03 : 0.02;
      first = false;
      var d = Math.min(t, (t0 || 0) + 0.10), el = it.el, b = BE.body(el);
      el.style.visibility = 'hidden';
      var sp = it.kind === 'buttons' ? b.spring('stY', 'y', K.MENU_BUTTONS).hold(24) : it.kind === 'well' ? b.spring('stY', 'y', BE.DD.BOUNCE).hold(-6) : b.spring('stY', 'y', BE.DD.SNAP).hold(4);   // held until its start time
      b.set('opacity', 0);
      BE.after(d, function () {
        el.style.visibility = '';
        sp.setTarget(0, true);
        BE.tween({ from: 0, to: 1, dur: 0.08, update: function (v) { b.set('opacity', v); } });
      });
    });
  }
  // the 0.25-s Bayer unroll from the hero's cell (DD screen_wipe): markers pop as the wipe reaches them
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function unroll(S, t0) {
    if (BE.calm() || BE.off()) return;
    var VW = S.VW, VH = S.VH, hero = S.cellPx(S.W.hero[0], S.W.hero[1]), hx = hero[0], hy = hero[1];
    var cover = cv(VW, VH, 'wm-cover'); BE.at(cover, 0, 0, VW, VH);
    S.vp.insertBefore(cover, S.vp.lastChild);
    var g = cover.getContext('2d'), img = g.createImageData(VW, VH), data = img.data, spread = 0.22;
    var maxD = Math.max(Math.hypot(hx, hy), Math.hypot(VW - hx, hy), Math.hypot(hx, VH - hy), Math.hypot(VW - hx, VH - hy));
    var thr = new Float32Array(VW * VH);
    var vc = rgb(COL.void);
    for (var y = 0; y < VH; y++) for (var x = 0; x < VW; x++) {
      var i = y * VW + x;
      thr[i] = Math.hypot(x - hx, y - hy) / maxD + spread * (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16;
      data[i * 4] = vc[0]; data[i * 4 + 1] = vc[1]; data[i * 4 + 2] = vc[2]; data[i * 4 + 3] = 255;
    }
    g.putImageData(img, 0, 0);
    var items = S.els.concat([S.you]).filter(function (e) { return e.el.style.display !== 'none'; }).map(function (e) { return { e: e, k: Math.hypot(e.cx - hx, e.cy - hy) / maxD + spread * 0.5, shown: false }; });
    var labs = S.W.regions.filter(function (R) { return R.label; }).map(function (R) { var lx = parseFloat(R.label.style.left) + (R.label.offsetWidth || 0) / 2, ly = parseFloat(R.label.style.top) + 6; return { el: R.label, k: Math.hypot(lx - hx, ly - hy) / maxD + spread * 0.5, shown: false }; });
    items.forEach(function (it) { it.e.el.style.visibility = 'hidden'; });
    labs.forEach(function (it) { it.el.style.visibility = 'hidden'; });
    var dur = 0.25, start = null, done = false;
    function step(k) {
      var lim = k * (1 + spread);
      for (var j = 0; j < thr.length; j++) data[j * 4 + 3] = thr[j] <= lim ? 0 : 255;
      g.putImageData(img, 0, 0);
      items.forEach(function (it) { if (!it.shown && it.k <= lim) { it.shown = true; it.e.el.style.visibility = ''; popIn(it.e.el, 0); if (it.e.p.isNew) ping(S, it.e); } });
      labs.forEach(function (it) { if (!it.shown && it.k <= lim) { it.shown = true; it.el.style.visibility = ''; } });
    }
    var ctl = { finish: function () { if (done) return; done = true; step(1); cover.remove(); } };
    BE.after(t0 || 0, function () {
      start = BE.clock.t;
      BE.loop(function () {
        if (done) return false;
        var k = Math.min(1, (BE.clock.t - start) / dur);
        if (k >= 1) { ctl.finish(); return false; }
        step(k);
      });
    });
    S.unroll = ctl;
    return ctl;
  }
  // a new Hunt marker pings twice: a ring 12 -> 36 px over 0.6 s (§14.4)
  function ping(S, e) {
    if (BE.off()) return;
    var c = cv(40, 40, 'wm-ping'); BE.at(c, Math.round(e.cx) - 20, Math.round(e.cy) - 20, 40, 40);
    S.stack.appendChild(c);
    var g = c.getContext('2d');
    [0, 0.6].forEach(function (d, n) {
      BE.tween({ from: 0, to: 1, delay: 0.05 + d, dur: 0.6, ease: BE.ease.outQuad, update: function (k) {
        g.clearRect(0, 0, 40, 40);
        ring(g, 20, 20, Math.round(6 + 12 * k), css(rgb(S.W.pulseColor), 1 - k));
      }, done: function () { if (n === 1) c.remove(); } });
    });
  }
  function pulses(S) {
    var out = S.cvs.out, pul = S.cvs.pulse;
    BE.idle(function (t) {
      var k = BE.off() ? 1 : 0.5 + 0.5 * Math.cos(2 * Math.PI * t / 1.2);
      if (pul) pul.style.opacity = ((S.recall ? 0.35 : 1) * (0.4 + 0.6 * k)).toFixed(3);
      if (out) out.style.opacity = ((S.recall ? 0.35 : 1) * (0.3 + 0.4 * k)).toFixed(3);
    }, pul || S.root);
  }
  function enterMap(ctx, o) {
    var S = ctx.wm; if (!S) return;
    pulses(S);
    if (!BE.off()) {
      S.scrim.style.opacity = 0;
      BE.tween({ from: 0, to: 0.85, dur: 0.10, update: function (v) { S.scrim.style.opacity = v; } });
      M.windowOpen(S.win);
    }
    unroll(S, 0.02);
    ddStage(S.stage, 0);
    if (S.huntBlock && !BE.off()) {   // the Intel pips ping one after another once the block has landed
      Array.prototype.forEach.call(S.huntBlock.intel.querySelectorAll('.pip'), function (pip, k) {
        var b = BE.body(pip, { pivot: '50% 50%' });
        BE.after(0.22 + 0.06 * k, function () { b.spring('pipS', 's', K.SLOT).kick(4); });
      });
    }
    // the forced look of the state: a hovered or keyboard-selected marker, its path, tooltip and the cost ghost
    var tAt = 0.30;
    if (o.hover || o.select) {
      var id = o.hover || o.select, e = S.els.filter(function (x) { return x.p.id === id; })[0];
      if (e) {
        var st = tipState(S, e.p);
        setCursor(S, e);
        var pathCv = S.cvs.path;
        if (st.path && !S.recall) { S.pathCells = st.path; drawPath(pathCv, S, st.path); }
        if (!BE.off()) { pathCv.style.visibility = 'hidden'; BE.after(tAt, function () { pathCv.style.visibility = ''; }); }
        if (st.path && S.hud && !S.recall) ghost(S.hud, st.path.length);
        BE.after(tAt, function () { if (e.rig) e.rig.enter(-1); });
        var tip = poiTip(S.W, e.p, st);
        S.forced = [tip];
        S.layerTip.appendChild(tip);
        var r = { x: Math.round(S.origin[0] + e.cx - 6), y: Math.round(S.origin[1] + e.cy - 6), w: 12, h: 12 };
        var side = o.side || sideFor(S, e);
        if (BE.tips) BE.tips.place(tip, r, side, { pop: false }); else { U.placeTooltip(tip, r, side, { pop: false }); tip.side = side; }
        tip.style.visibility = 'hidden';
        BE.after(tAt + (o.select ? 0 : 0.40), function () { tip.style.visibility = ''; if (BE.tips) BE.tips.pop(tip); else M.pop(tip, tip.side); });
        if (o.hover) { var fc = U.cursor('hand', r.x + 7, r.y + 6); S.layerCur.appendChild(fc); S.forced.push(fc); }
      }
    }
  }
  // the corruption bar's cost ghost while a travel path is previewed (§15.2 H1: "412 » 426")
  function ghost(hud, turns) {
    var m = hud.model, old = hud.rows.H1;
    var nb = BE.at(U.corruptionBar({ turn: m.turn, maxTurns: m.maxTurns, stage: m.stage, ghostTo: turns ? m.turn + turns : null }), 8, 8);
    old.parentNode.replaceChild(nb, old); hud.rows.H1 = nb;
  }

  /* =================================================================== scenario B later in the hunt (Recall) */
  // B's sidebar at turn 812: stage 5 began at turn 800 (Pyraxis woke and scorched Coldwell Spring), Greed 17 of the
  // final threshold 24, Lair Intel 3 after the Greed-16 raid flew home (illustrative moment of scenario B)
  function patchB(hud) {
    var m = hud.model;
    var nb = BE.at(U.corruptionBar({ turn: 812, maxTurns: 1200, stage: 5 }), 8, 8);
    hud.rows.H1.parentNode.replaceChild(nb, hud.rows.H1); hud.rows.H1 = nb;
    var l2 = hud.bossTracker.el.querySelector('.hud-bt-l2');
    if (l2) {
      var lab = l2.querySelector('.BodyLabel'); if (lab) lab.textContent = '17/24';
      var pips = hud.bossTracker.pips; if (pips) pips.parentNode.replaceChild(U.intelPips(3, 3, m.boss.color), pips);
    }
  }
  var LOG_B = [
    { t: 'Stage 5 of 6: Pyraxis wakes. The springs begin to boil.', tone: 'warn', old: true },
    { t: 'Far away, Pyraxis scorches Coldwell Spring.', tone: 'hunt', old: true },
    { t: 'You open the chest: Greed 17. (+9 XP)', tone: 'hunt', old: true },
    { t: 'You pick up 31 gold.', old: true },
    { t: 'The Coin Goblin flees from you.' }
  ];

  /* =================================================================== the states */
  var CAP = ' Exclusive window over the map area only (the sidebar stays live; the minimap is the same island): DD frame inset 8 px, "WORLD MAP · M" with the zoom step, the 528 × 472 viewport, the 148-px legend column, the footer of key hints. Unexplored land #24202A with its coast in #3A3443, explored cells in §17.4\'s biome colours (75 % out of view), dotted borders between discovered regions, 12 × 12 icons (§14.3). R replays: the frame opens (fade 0.08 s + SNAP 4 px), the map unrolls from the hero (Bayer wipe 0.25 s) with markers popping as it passes, the legend stages in, new Hunt markers ping twice; hover any icon for its spring and tooltip, wheel to zoom on the spring, drag to pan, Tab / H Q T F C R to jump, Shift+key or a click on a legend row to filter.';
  BE.screen({
    num: 8, slug: 'world_map', title: 'World Map (§14)', arrive: 'none', live: 'island_intel2',
    states: [
      { id: 'island_intel2', label: 'Island zoom, Lair Intel 2',
        caption: 'Scenario A, turn 412, Island zoom (4 px per cell: the whole island). Lair Intel 2: the Frozen Wastes\' dashed frost-cyan outline and name (Intel 1), two "?" circles of radius 4 for the obelisks not yet seen (pinging: new since the map was last open), the Harrowgate obelisk\'s rubble (destroyed on turn 298), the inspected Frozen Caravan, Priestess Ilse\'s clue-quest "…" in the boss colour; Kessa\'s gold "?", Bram\'s muted "…", the done Elder, traders (Marta\'s new-wares dot), fountains (Harrowgate Spring cooling), chests, a pile, the flag, you and the creatures in view. The HUNT block: portrait, LAIR INTEL ◆◆◇ 2/3, "◆ Shatter the Frost Obelisks 1/3" with WARDED, the Next line, the sources. The pointer on the Coldwell Crags circle: "Rumored Frost Obelisk · It lies somewhere inside this circle." with the unexplored-cell lines ("Unexplored · Travel toward it: 27 steps to the edge of the known map.").' + CAP,
        build: function (root, ctx) { buildMap(root, ctx, { world: 'A', step: 0 }); },
        enter: function (ctx) { enterMap(ctx, { hover: 'circle_coldwell', side: 'left' }); } },
      { id: 'local_path', label: 'Local zoom: path + marker tooltip',
        caption: 'Scenario A at Local zoom (16 px per cell, 33 × 29 cells around the hero). The pointer on Huntmaster Kessa\'s gold "?": the dotted travel path from the hero along explored ground (8-way, no corner cutting) ending in DD\'s diamond, the keyboard cursor\'s brackets, the marker tooltip ("Huntmaster Kessa · QUEST GIVER · FERNHOLLOW WOOD · ? Ready to turn in: Thin the Owlbears · 14 steps", footer "CLICK: TRAVEL · SHIFT+CLICK: TRAVEL ONLY · RIGHT-CLICK: MORE") and the corruption bar\'s cost ghost "412 » 426". Bram\'s "…", Fernhollow Spring, the pile, the creatures in view (red threats, the muted Owlbear), the hero\'s breathing accent ring, the edge of the "?" circle and the flag.' + CAP,
        build: function (root, ctx) { buildMap(root, ctx, { world: 'A', step: 2 }); },
        enter: function (ctx) { enterMap(ctx, { hover: 'kessa' }); } },
      { id: 'recall', label: 'Recall mode (B, turn 812)',
        caption: 'Scenario B later in the hunt (turn 812, stage 5; illustrative): the Ranger reads a Scroll of Recall and the map opens titled "RECALL · CHOOSE A DESTINATION". Only the Hunter\'s Camp and the discovered fountains that are not scorched are selectable (accent rings; cooling ones show their turns left: Elmbrook 42, Greywater 87); everything else is dimmed, including Coldwell Spring ("SCORCHED"), which Pyraxis scorched at turn 800 (the sidebar\'s log says so; the sidebar is patched to turn 812, stage 5, AWAKE, Greed 17/24, Lair Intel 3). The legend lists the destinations (the scorched one disabled), the scroll and [Recall here · 1 TURN] [Cancel · Esc]. The keyboard cursor sits on Elmbrook Spring with its tooltip at once ("Cooling: 42 turns."). The Ember Peaks outline, the wide hoard circle (radius 10) and the lair (Intel 3) stay dimmed.' + CAP,
        build: function (root, ctx) { buildMap(root, ctx, { world: 'B', step: 0, recall: true, hudOpts: { turn: 812, gateChip: 'AWAKE', log: LOG_B }, patch: patchB }); },
        enter: function (ctx) { enterMap(ctx, { select: 'elm_spring', side: 'below' }); } }
    ]
  });
})();
