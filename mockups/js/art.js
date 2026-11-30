/* =====================================================================================================================
   Boss Extermination mockups: game art.
   BE.art(id, opts) -> an element showing the game art `id` from ../assets (being generated), falling back to the
   docs/sprites originals (§17.2's mapping) and finally to a dashed placeholder labelled with the id: never a broken
   image. Sizes are texel-exact only (§15.1): 128 (2x2 device px per texel at x2), 64 (1:1 at x2), 32 (the icon size).
   Ids: bare ('owlbear', 'glacius', 'sword') or kind-prefixed ('creature:owlbear', 'ability:shield_bash',
   'map:fountain', 'glyph:chilled', 'terrain:frozen_wastes_ground_a', 'prop:campfire', 'npc:trader').
   SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h;
  var A = '../assets/', DOCS = '../docs/sprites/';

  var CHARACTERS = ['warden', 'ranger', 'pyromancer'];
  var NPCS = ['elder_maren', 'trader', 'huntmaster', 'old_miner', 'priestess'];
  // §17.2: creature -> docs/sprites original
  var CREATURE_DOC = {
    coin_goblin: 'Monster_1', skeleton_spearman: 'Monster_2', ogre_brute: 'Monster_3', living_armor: 'Monster_4', owlbear: 'Monster_5',
    fire_imp: 'Monster_6', rat_king: 'Monster_7', troglodyte_miner: 'Monster_8', zombie: 'Monster_9', skull_spider: 'Monster_10',
    red_wizard: 'Monster_11', miner_brute: 'Monster_12', shadow_wraith: 'Monster_13', porcelain_marionette: 'Monster_14',
    pixie_flask: 'Monster_15', mimic: 'Monster_16', frost_owlbear: 'Monster_21', rat_king_illuminated: 'Monster_22',
    troglodyte_miner_illuminated: 'Monster_23', zombie_illuminated: 'Monster_24', red_wizard_illuminated: 'Monster_25',
    miner_brute_illuminated: 'Monster_26'
  };
  var NEW_CREATURES = ['wild_boar', 'stag', 'giant_rat'];
  var BOSS_DOC = { morvath: 'boss_3', glacius: 'boss_2', pyraxis: 'boss_1', gleaming_one: 'boss_4' };
  var BOSS_ALIAS = { gleaming: 'gleaming_one', the_gleaming_one: 'gleaming_one' };
  var PROPS = ['chest', 'big_chest', 'chest_open', 'big_chest_open', 'fountain_ready', 'fountain_cooling', 'fountain_scorched', 'campfire',
    'mimic_tell', 'loot_sack', 'coin_pile_s', 'coin_pile_m', 'coin_pile_l', 'old_watchstone', 'tamsins_camp',
    // §13.8's 12 clue sites (+ the 4 Expert ones), boss-themed NEUTRAL props
    'desecrated_shrine', 'open_grave', 'bone_cairn', 'shattered_phylactery', 'frozen_caravan', 'shattered_ice_totem', 'frost_bitten_corpse',
    'shed_rime_scale', 'scorched_wagon', 'melted_coins', 'burnt_watchtower', 'charred_knight', 'glowing_fissure', 'fallen_star',
    'mind_touched_hermit', 'gilded_idol'];
  var PROP_DOC = { chest: 'Monster_19', big_chest: 'Monster_20' };
  // §17.4's boss structures (+ the rubble each leaves): ../assets/sprites/structures/<id>.png
  var STRUCTURES = ['cursed_graveyard', 'frost_obelisk', 'anchor_eye', 'radiant_tendril', 'dragons_hoard', 'rubble',
    'cursed_graveyard_rubble', 'frost_obelisk_rubble', 'anchor_eye_rubble'];
  var ITEMS = ['sword', 'round_shield', 'scale_mail', 'short_bow', 'leather_armor', 'cloak', 'magic_staff', 'robe', 'wizard_hat',
    'health_potion', 'energy_tonic', 'mana_tonic', 'bread', 'raw_meat', 'axe', 'mace', 'dagger', 'spear', 'long_bow', 'buckler',
    'plate_armor', 'helmet', 'gloves', 'boots', 'ring', 'amulet', 'apple', 'cheese', 'honeycomb', 'meat_ration', 'scroll_of_recall',
    'scroll_of_magic_mapping', 'coin_sack', 'radiant_shard', 'iron_ore', 'grave_dust', 'rime_shard', 'scorched_scale', 'gleaming_mote',
    // §9.9's potions (recolours of the health potion)
    'greater_health_potion', 'restoration_draught', 'potion_of_might', 'potion_of_agility', 'potion_of_curing',
    'potion_of_cold_resistance', 'potion_of_fire_resistance', 'respec_potion'];
  var ITEM_DOC = { health_potion: 'Monster_17', energy_tonic: 'Monster_18', mana_tonic: 'Monster_18' };
  var ITEM_ALIAS = { mana_tonic: 'energy_tonic' };   // one tonic drawing, named after the resource (§9.9)
  var BIOMES = ['heartland_meadow', 'whispering_woods', 'stonebarrow_highlands', 'necropolis', 'frozen_wastes', 'ember_peaks', 'gleaming_rift'];

  // BE.artPaths(id) -> {kind, id, paths: [primary, fallback...], label}
  BE.artPaths = function (id) {
    var kind = null, key = String(id);
    var m = /^([a-z_]+):(.+)$/.exec(key);
    if (m) { kind = m[1]; key = m[2]; }
    key = key.replace(/\.png$/i, '');
    if (!kind) {
      if (BOSS_ALIAS[key]) key = BOSS_ALIAS[key];
      if (CHARACTERS.indexOf(key) >= 0) kind = 'character';
      else if (NPCS.indexOf(key) >= 0) kind = 'npc';
      else if (BOSS_DOC[key]) kind = 'boss';
      else if (CREATURE_DOC[key] || NEW_CREATURES.indexOf(key) >= 0) kind = 'creature';
      else if (PROPS.indexOf(key) >= 0) kind = 'prop';
      else if (STRUCTURES.indexOf(key) >= 0) kind = 'structure';
      else if (ITEMS.indexOf(key) >= 0) kind = 'item';
      else if (key === 'random_card_back') kind = 'ui';
      else if (/^(water_fresh|sea|camp_tent|camp_crates|shore_\d+)$/.test(key) || BIOMES.some(function (b) { return key.indexOf(b + '_') === 0; })) kind = 'terrain';
      else kind = 'unknown';
    }
    if (kind === 'boss' && BOSS_ALIAS[key]) key = BOSS_ALIAS[key];
    var paths = [];
    switch (kind) {
      case 'character': paths.push(A + 'sprites/characters/' + key + '.png'); break;
      case 'npc': paths.push(A + 'sprites/npcs/' + key + '.png'); break;
      case 'boss': paths.push(A + 'sprites/bosses/' + key + '.png'); if (BOSS_DOC[key]) paths.push(DOCS + BOSS_DOC[key] + '.png'); break;
      case 'creature': paths.push(A + 'sprites/creatures/' + key + '.png'); if (CREATURE_DOC[key]) paths.push(DOCS + CREATURE_DOC[key] + '.PNG'); break;
      case 'prop': paths.push(A + 'sprites/props/' + key + '.png'); if (PROP_DOC[key]) paths.push(DOCS + PROP_DOC[key] + '.PNG'); break;
      case 'structure': paths.push(A + 'sprites/structures/' + key + '.png'); paths.push(A + 'sprites/props/' + key + '.png'); break;
      case 'item':
        paths.push(A + 'sprites/items/' + key + '.png');
        if (ITEM_ALIAS[key]) paths.push(A + 'sprites/items/' + ITEM_ALIAS[key] + '.png');
        if (ITEM_DOC[key]) paths.push(DOCS + ITEM_DOC[key] + '.PNG');
        break;
      case 'terrain': paths.push(A + 'sprites/terrain/' + key + '.png'); break;
      case 'ability': paths.push(A + 'icons/abilities/' + key + '.png'); break;
      case 'map': paths.push(A + 'icons/map/' + key + '.png'); break;
      case 'glyph': paths.push(A + 'icons/glyphs/' + key + '.png'); break;
      case 'ui': paths.push(A + 'ui/' + key + '.png'); break;
      case 'stat': paths.push('assets/skin/stats/' + key + '.png'); break;
      default: if (key.indexOf('/') >= 0) paths.push(key);
    }
    return { kind: kind, id: key, paths: paths, label: key.replace(/_/g, ' ') };
  };

  // remembered load results, so a missing file is tried once per page
  var known = {};   // path -> true (ok) | false (missing)

  // BE.placeholder(label, w, h, opts) -> the dashed labelled box
  BE.placeholder = function (label, w, hh, opts) {
    opts = opts || {};
    var ph = h('div.art-ph' + (opts.cls ? '.' + opts.cls : ''), { title: 'missing art: ' + label, style: { width: w + 'px', height: hh + 'px' } },
      h('span', { text: opts.short || label }));
    if (w < 40 || hh < 24) ph.classList.add('small');
    return ph;
  };

  // BE.art(id, {size: 128|64|32, w, h, cls, label, short, crop: 'head' | [cx, cy] (texels), flip: true})
  //  -> a .art box of the size holding an <img> (pixelated) or the placeholder.
  BE.art = function (id, opts) {
    opts = opts || {};
    var info = BE.artPaths(id);
    var size = opts.size || 128, w = opts.w || size, hh = opts.h || size;
    var box = h('div.art' + (opts.cls ? '.' + opts.cls : ''), { style: { width: w + 'px', height: hh + 'px' }, data: { art: info.kind + ':' + info.id } });
    if (opts.flip) box.classList.add('flip');
    var crop = opts.crop === 'head' ? BE.headCrop(info.id) : opts.crop;
    var img = h('img', { alt: '', draggable: 'false' });
    if (crop) {
      // show a 64 x 64-texel window of the 128 sprite at `size` (32: the boss chip, §15.1)
      var texel = w / 64;
      img.style.width = (128 * texel) + 'px'; img.style.height = (128 * texel) + 'px';
      img.style.left = (-(Math.max(32, Math.min(96, crop[0])) - 32) * texel) + 'px';
      img.style.top = (-(Math.max(32, Math.min(96, crop[1])) - 32) * texel) + 'px';
      box.classList.add('crop');
    } else { img.style.width = w + 'px'; img.style.height = hh + 'px'; }
    var paths = info.paths.filter(function (p) { return known[p] !== false; });
    var i = 0;
    function fail() {
      if (img.src) known[paths[i]] = false;
      i++;
      if (i < paths.length) { img.src = paths[i]; return; }
      if (img.parentNode) img.remove();
      box.classList.add('missing');
      box.appendChild(BE.placeholder(opts.label || info.label, w, hh, { short: opts.short }));
    }
    img.onload = function () { known[paths[i]] = true; img.style.visibility = ''; };
    img.onerror = fail;
    img.style.visibility = 'hidden';
    box.appendChild(img);
    if (!paths.length) { i = -1; fail(); } else img.src = paths[0];
    return box;
  };
  // Head-crop centres (texels of the 128 sprite) for the 32-px boss chips (§15.1: a 64 x 64-texel head crop).
  BE.HEADS = { morvath: [62, 58], glacius: [64, 78], pyraxis: [64, 70], gleaming_one: [66, 38] };
  BE.headCrop = function (id) { return BE.HEADS[BOSS_ALIAS[id] || id] || [64, 48]; };

  // Load an image for canvas drawing: BE.loadArt(id, cb(img|null)) tries the same paths.
  BE.loadArt = function (id, cb) {
    var info = BE.artPaths(id), paths = info.paths.slice(), i = 0;
    var img = new Image();
    img.onload = function () { known[paths[i]] = true; cb(img, info); };
    img.onerror = function () { known[paths[i]] = false; i++; if (i < paths.length) img.src = paths[i]; else cb(null, info); };
    if (!paths.length) cb(null, info); else img.src = paths[0];
  };

  /* ------------------------------------------------------------------ ability icons on DD's School Plate (§17.6) */
  // A 32 x 32 plate drawn in code (DD tools/content/skill_icons.gd): a 30 x 30 tile a pixel in from the edge, its bevel
  // lit top-left (tint +25 % white) and shaded bottom-right (tint 60 % black), the well = tint at 12 % with a stepped
  // glow (radii 13, 9, 5; shares 0.10, 0.18, 0.27). BE adds a round plate for passives. The 26-px symbol sits at (3, 3).
  var plateCache = {};
  function mix(a, b, s) { return [Math.round(a[0] + (b[0] - a[0]) * s), Math.round(a[1] + (b[1] - a[1]) * s), Math.round(a[2] + (b[2] - a[2]) * s)]; }
  function rgb(hex) { hex = hex.replace('#', ''); return [parseInt(hex.substr(0, 2), 16), parseInt(hex.substr(2, 2), 16), parseInt(hex.substr(4, 2), 16)]; }
  BE.plateURL = function (tint, round) {
    var key = tint + (round ? 'r' : 's');
    if (plateCache[key]) return plateCache[key];
    var c = document.createElement('canvas'); c.width = 32; c.height = 32;
    var g = c.getContext('2d'), img = g.createImageData(32, 32), t = rgb(tint), black = [0, 0, 0], white = [255, 255, 255];
    var base = mix(t, black, 0.88), lit = mix(t, white, 0.25), shade = mix(t, black, 0.6), corner = mix(t, black, 0.25);
    function put(x, y, col) { var o = (y * 32 + x) * 4; img.data[o] = col[0]; img.data[o + 1] = col[1]; img.data[o + 2] = col[2]; img.data[o + 3] = 255; }
    for (var y = 0; y < 32; y++) for (var x = 0; x < 32; x++) {
      var dx = x - 15.5, dy = y - 15.5, d = Math.sqrt(dx * dx + dy * dy);
      if (round) {
        if (d > 15) continue;
        if (d > 14) { put(x, y, (dx + dy) < 0 ? lit : shade); continue; }
      } else {
        if (x < 1 || y < 1 || x > 30 || y > 30) continue;
        if (y === 1 || x === 1) { put(x, y, lit); continue; }
        if (y === 30 || x === 30) { put(x, y, shade); continue; }
      }
      var col = base;
      if (d <= 13) col = mix(base, t, 0.10);
      if (d <= 9) col = mix(base, t, 0.18);
      if (d <= 5) col = mix(base, t, 0.27);
      put(x, y, col);
    }
    if (!round) { put(30, 1, corner); put(1, 30, corner); }
    g.putImageData(img, 0, 0);
    plateCache[key] = c.toDataURL('image/png');
    return plateCache[key];
  };
  // BE.abilityIcon(id, {passive, school, locked, size}) -> 32-px plate + 26-px symbol (placeholder: the initials)
  BE.abilityIcon = function (id, opts) {
    opts = opts || {};
    var a = BE.data && BE.data.abilityIndex ? BE.data.abilityIndex[id] : null;
    var passive = opts.passive != null ? opts.passive : (a ? a.type === 'passive' : false);
    var school = opts.school || (a ? a.school : 'martial');
    var tint = BE.data.schools[school] || school || '#C8C2B8';
    var box = h('div.ability-icon' + (passive ? '.passive' : ''), { style: { backgroundImage: 'url(' + BE.plateURL(tint, passive) + ')' }, data: { ability: id } });
    var initials = (a ? a.name : id).split(/[\s_-]+/).map(function (w) { return w[0]; }).join('').slice(0, 2).toUpperCase();
    var sym = BE.art('ability:' + id, { size: 26, short: initials, label: a ? a.name : id });
    sym.classList.add('symbol');
    box.appendChild(sym);
    if (opts.locked) box.classList.add('locked');
    return box;
  };
})();
