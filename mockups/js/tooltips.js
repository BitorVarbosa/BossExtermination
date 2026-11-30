/* =====================================================================================================================
   Boss Extermination mockups: the tooltip templates of GDD §15.5-§15.6 (one shared library, BE.tips).
   DD's single presenter as DOM: T.build(content) lays out one TooltipContent like DD's TooltipView (TipPanel > header
   [32-px icon, title in its colour + suffix, uppercase subtitle, level badge] > sections [brass-diamond groove,
   optional SectionHeader, rows] > description > footer), 96-248 px wide, wrapping at 232. Every template returns that
   DOM; place it with T.show (DD's side orders per placement kind, the S11 pop from the anchor-facing edge) or let
   T.attach present it live (0.40-s delay, warm sweep, keyboard instant, Shift compare, hidden on exit or any press).
   Templates: creature, boss, structure, rubble, item (+ the Shift comparison panel), consumable, food, pile, ability,
   condition, stat, the POIs (trader, quest giver, fountain, clue site, campfire, chest / big chest), quest, and the
   HUD tooltips (corruption bar, boss tracker, HP, XP, Wait). T.lines holds the creature-dependent wording of §11.11
   that the Inspect window shares. T.models / T.sample give the GDD's own examples and scenario A's numbers.
   Load after js/ui.js and js/data.js. SHARED FILE (owned by the tooltip library): screens use it, never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui;
  var T = BE.tips = {};
  var DOT = ' · ', SEP = '·', MINUS = '−';

  /* ------------------------------------------------------------------ styles (scoped .tt-*, injected once) */
  var CSS = [
    '.be-tip.tt { width: max-content; min-width: 96px; max-width: 248px; }',
    '.be-tip.tt.tt-fixed { max-width: none; }',
    '.tt-head { display: flex; gap: 4px; align-items: flex-start; }',
    '.tt-icon { flex: none; width: 32px; height: 32px; position: relative; }',
    '.tt-titles { flex: 1 1 auto; min-width: 0; align-self: center; }',
    '.tt-title-line { display: block; }',
    '.tt-title-line > .TipTitle { white-space: normal; }',
    '.tt-suffix { color: var(--text-muted); }',
    '.tt-head > .tt-badge { flex: none; margin-top: 4px; }',
    '.tt-badge > .glyph { margin: -1px 2px 0 0; }',
    '.tt-dim > .tt-head { opacity: 0.5; }',
    '.tt-dim > .tt-head .TipTitle { color: var(--text-dim) !important; }',
    '.tt-compare-head { margin: 0 0 4px 0; }',
    '.tt-sec-head { margin: 0 0 1px 0; }',
    '.tt-row { font-family: "Pixeloid Sans"; font-size: 9px; line-height: 15px; color: var(--text); white-space: pre-wrap; }',
    '.tt-row > .tt-ic { display: inline-block; width: 14px; height: 14px; vertical-align: -3px; margin-right: 3px; }',
    '.tt-indent { padding-left: 6px; }',
    '.tt-desc { color: var(--text-muted); }',
    '.tt-bar-row { display: flex; align-items: center; gap: 4px; white-space: nowrap; }',
    '.tt-bar-row > .bar.mini { flex: none; }',
    '.tt-bar-row > .bar.mini.tt-hunt { --fill: var(--hunt); }',
    '.tt-chips { display: flex; flex-wrap: wrap; gap: 2px 4px; padding: 1px 0 2px 0; }',
    '.tt-footer > div { white-space: normal; }'
  ].join('\n');
  (function injectCss() {
    if (document.getElementById('be-tips-css')) return;
    var st = document.createElement('style');
    st.id = 'be-tips-css';
    st.textContent = CSS;
    (document.head || document.documentElement).appendChild(st);
  })();

  /* ------------------------------------------------------------------ colours, stats, elements */
  var ALIAS = { muted: 'text-muted', dim: 'text-dim', text: 'text', common: 'r-common', uncommon: 'r-uncommon', rare: 'r-rare',
    epic: 'r-epic', legendary: 'r-legendary', hostile: 'disp-hostile', passive: 'disp-passive', flee: 'disp-flee' };
  // 'danger' -> var(--danger); '#fff', 'var(--x)', 'rgb(...)' pass through
  T.color = function (c) {
    if (!c) return null;
    if (/^(#|var\(|rgb|hsl|color-mix)/.test(c)) return c;
    return 'var(--' + (ALIAS[c] || c) + ')';
  };
  var col = T.color;
  // stat -> [DD stat icon (assets/skin/stats), UiPalette.STATS colour token]
  var STATS = {
    attack: ['attack', 'st-attack'], strength: ['strength', 'st-str'], dexterity: ['dexterity', 'st-dex'],
    intelligence: ['intellect', 'st-int'], willpower: ['willpower', 'st-wil'], vitality: ['vitality', 'st-vit'],
    max_health: ['max_health', 'st-maxhp'], max_mana: ['max_mana', 'st-maxmana'], spell_power: ['spell_power', 'st-spell-power'],
    armor: ['armour', 'st-armour'], evasion: ['evasion', 'st-evasion'], crit: ['crit', 'st-crit'], crit_damage: ['crit_damage', 'st-crit-damage'],
    mana_regen: ['mana_regen', 'st-mana-regen'], hp_regen: ['hp_regen', 'st-hp-regen'], gold_find: ['gold_find', 'st-gold-find'],
    gold: ['gold', 'gold'], resist_all: ['resist_all', 'text']
  };
  var STAT_NAMES = { 'Attack': 'attack', 'Strength': 'strength', 'Dexterity': 'dexterity', 'Intelligence': 'intelligence',
    'Willpower': 'willpower', 'Vitality': 'vitality', 'Max Health': 'max_health', 'Max Mana': 'max_mana', 'Spell Power': 'spell_power',
    'Armor': 'armor', 'Evasion': 'evasion', 'Crit Chance': 'crit', 'Crit Damage': 'crit_damage', 'Mana Regen': 'mana_regen',
    'Health Regen': 'hp_regen', 'Gold Find': 'gold_find' };
  var ELEMENTS = { slashing: 'el-slashing', fire: 'el-fire', cold: 'el-cold', lightning: 'el-lightning', poison: 'el-poison',
    shadow: 'el-shadow', holy: 'el-holy' };
  T.STATS = STATS; T.ELEMENTS = ELEMENTS;
  T.statOf = function (name) { return STAT_NAMES[name] || null; };
  function elKey(word) { var k = String(word || '').toLowerCase().split(/\s+/)[0]; return ELEMENTS[k] ? k : null; }
  // +9 / −4 (U+2212) / 0
  T.signed = function (n) { return n > 0 ? '+' + n : n < 0 ? MINUS + Math.abs(n) : '0'; };
  function compact(a) { return a.filter(function (x) { return x != null && x !== false && x !== ''; }); }
  function cells(n) { return n + (n === 1 ? ' CELL' : ' CELLS'); }
  function levels(n) { return n + (n === 1 ? ' level' : ' levels'); }
  function copy(o) { var r = {}; for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) r[k] = o[k]; return r; }
  function merge(a, b) { var r = copy(a || {}); if (b) for (var k in b) if (Object.prototype.hasOwnProperty.call(b, k)) r[k] = b[k]; return r; }
  T.merge = merge;

  /* ------------------------------------------------------------------ level badge (DD level_badge.gd, §6.10) */
  // the gap tone of a creature of `level` for a hero of `hero`: trivial (<= -10), easy (-9..-4), even (-3..+3),
  // hard (+4..+6), deadly (+7..+10), unknown (> +10: "Lv ??" with a skull)
  T.gapTone = function (level, hero) {
    if (hero == null) return 'even';
    var g = level - hero;
    if (g <= -10) return 'trivial';
    if (g <= -4) return 'easy';
    if (g <= 3) return 'even';
    if (g <= 6) return 'hard';
    if (g <= 10) return 'deadly';
    return 'unknown';
  };
  T.levelBadge = function (level, tone) {
    var el = U.chip(tone === 'unknown' ? 'Lv ??' : 'Lv ' + level, { kind: 'level', tone: tone || 'even' });
    if (tone === 'unknown') el.insertBefore(U.glyph('skull'), el.firstChild);
    el.classList.add('tt-badge');
    return el;
  };

  /* ------------------------------------------------------------------ the builder (DD TooltipContent -> TooltipView) */
  // T.build({title, titleColor, titleSuffix, titleSuffixColor, icon: Node | art id | 'ability:<id>', iconOpts, level: {level,
  //   hero} | {text, tone}, subtitle, subtitleColor, sections: [[row...] | {header, headerColor, rows}], description,
  //   footer: 'a\nb' | [first, rest...] (DD footer_lines) | {lines: [...]}, compareHeader, shift, dim, hunt, w, cls})
  // row: 'text' | Node | {text, color, stat, el, icon, indent, cls, shift} | {parts: [part...], color, indent, shift} |
  //   {bar: {value, max, w, hunt}, text} | {chips: [{text, kind: 'condition'|'champion'|'boss'|'summoned'|'tint', id, color}]}
  T.build = function (c) {
    c = c || {};
    var tip = h('div.' + (c.compareHeader ? 'TipComparePanel' : 'TipPanel') + '.be-tip.tt');
    if (c.hunt) tip.classList.add('hunt-' + c.hunt);
    if (c.dim) tip.classList.add('tt-dim');
    if (c.cls) String(c.cls).split(/\s+/).forEach(function (k) { if (k) tip.classList.add(k); });
    if (c.w) { tip.style.width = c.w + 'px'; tip.classList.add('tt-fixed'); }
    var blocks = 0;
    function sep() { if (blocks > 0) tip.appendChild(U.separator('tip')); blocks++; }
    if (c.compareHeader) { tip.appendChild(h('div.SectionHeader.tt-compare-head', { text: c.compareHeader })); }
    if (c.title != null || c.subtitle || c.icon) { tip.appendChild(header(c)); blocks++; }
    (c.sections || []).forEach(function (s) {
      if (!s) return;
      if (Array.isArray(s)) s = { rows: s };
      var rows = (s.rows || []).filter(function (r) { return r != null && r !== false && !(r.shift && !c.shift); });
      if (!rows.length && !s.header) return;
      sep();
      var box = h('div.tt-sec');
      if (s.header) box.appendChild(h('div.SectionHeader.tt-sec-head', { text: s.header, style: s.headerColor ? { color: col(s.headerColor) } : null }));
      rows.forEach(function (r) { box.appendChild(T.row(r)); });
      tip.appendChild(box);
    });
    if (c.description) { sep(); tip.appendChild(h('div.tt-row.tt-desc', { text: c.description })); }
    var foot = T.footerLines(c.footer);
    if (foot.length) {
      sep();
      var f = h('div.TipFooter.tt-footer');
      foot.forEach(function (l) { f.appendChild(h('div', { text: T.keepParts(l) })); });
      tip.appendChild(f);
    }
    tip.content = c;
    return tip;
  };
  function header(c) {
    var row = h('div.tt-head');
    if (c.icon) row.appendChild(iconBox(c.icon, c.iconOpts));
    var titles = h('div.tt-titles');
    if (c.title != null) {
      var line = h('div.tt-title-line', h('span.TipTitle', { text: c.title, style: c.titleColor ? { color: col(c.titleColor) } : null }));
      if (c.titleSuffix) line.appendChild(h('span.TipTitle.tt-suffix', { text: c.titleSuffix, style: c.titleSuffixColor ? { color: col(c.titleSuffixColor) } : null }));
      titles.appendChild(line);
    }
    if (c.subtitle) titles.appendChild(h('div.TipSubtitle', { text: T.keepParts(c.subtitle), style: c.subtitleColor ? { color: col(c.subtitleColor) } : null }));
    row.appendChild(titles);
    if (c.level) {
      var lv = c.level;
      var tone = lv.tone || T.gapTone(lv.level, lv.hero);
      row.appendChild(T.levelBadge(lv.level, tone));
    }
    return row;
  }
  // a 32-px header icon: an art id (BE.art at 32, texel-exact), 'ability:<id>' (the School Plate), or a Node
  function iconBox(icon, opts) {
    var el;
    if (icon.nodeType) el = icon;
    else if (/^ability:/.test(icon)) el = BE.abilityIcon(icon.slice(8), opts || {});
    else el = BE.art(icon, merge({ size: 32 }, opts));
    return h('div.tt-icon', el);
  }
  T.row = function (r) {
    if (r && r.nodeType) return r;
    if (typeof r === 'string') r = { text: r };
    var el;
    if (r.bar) {
      el = h('div.tt-row.tt-bar-row');
      var b = U.bar({ kind: 'mini', value: r.bar.value, max: r.bar.max, w: r.bar.w || 120 });
      if (r.bar.hunt) b.classList.add('tt-hunt');
      el.appendChild(b);
      if (r.text != null) el.appendChild(h('span', { text: r.text, style: r.color ? { color: col(r.color) } : null }));
      return el;
    }
    if (r.chips) {
      el = h('div.tt-chips');
      r.chips.forEach(function (ch) { el.appendChild(chip(ch)); });
      return el;
    }
    el = h('div.tt-row' + (r.indent ? '.tt-indent' : ''));
    if (r.cls) String(r.cls).split(/\s+/).forEach(function (k) { if (k) el.classList.add(k); });
    if (r.parts) {
      if (r.color) el.style.color = col(r.color);
      r.parts.forEach(function (p) { part(el, p); });
    } else part(el, r);
    return el;
  };
  function styleOf(p) {
    var icon = p.icon || null, color = p.color ? col(p.color) : null;
    if (p.stat && STATS[p.stat]) { icon = icon || STATS[p.stat][0]; color = color || col(STATS[p.stat][1]); }
    if (p.el && ELEMENTS[p.el]) { icon = icon || p.el; color = color || col(ELEMENTS[p.el]); }
    if (p.noIcon) icon = null;
    return { icon: icon, color: color };
  }
  function part(el, p) {
    if (p == null) return;
    if (p.nodeType) { el.appendChild(p); return; }
    if (typeof p === 'string') p = { text: p };
    var st = styleOf(p);
    if (st.icon) el.appendChild(h('img.stat-icon.tt-ic', { src: 'assets/skin/stats/' + st.icon + '.png', alt: '', draggable: 'false' }));
    if (p.text != null) el.appendChild(h('span', { text: p.text, style: st.color ? { color: st.color } : null }));
  }
  function chip(ch) {
    if (ch.nodeType) return ch;
    var k = ch.kind || 'condition', el;
    if (k === 'champion') el = h('span.BadgeChampion', { text: ch.text });
    else if (k === 'boss') el = h('span.BossBadge', { text: ch.text });
    else if (k === 'summoned') el = h('span.BadgeSummoned', { text: ch.text });
    else if (k === 'tint') el = U.chip(ch.text, { kind: 'tint', color: col(ch.color) });
    else el = U.chip(ch.text, { kind: k, id: ch.id, color: ch.color ? col(ch.color) : null });
    return el;
  }
  // micro lines (subtitles, footers) wrap after a " · " separator, never inside a short part such as "ITEM LEVEL 7"
  T.keepParts = function (s) {
    return String(s).split(DOT).map(function (p) {
      if (p.length <= 28) return p.replace(/ /g, ' ');
      return p.replace(/\([^)]*\)/g, function (g) { return g.replace(/ /g, ' '); });   // "(1 TURN ON ARRIVAL)" stays whole
    }).join(' · ');
  };
  // DD footer_lines: the first part (the click or key that acts) on line 1, the others joined with " · " on line 2
  T.footerLines = function (f) {
    if (!f) return [];
    if (typeof f === 'string') return f.split('\n');
    if (f.lines) return compact(f.lines);
    f = compact(f);
    if (f.length <= 1) return f;
    return [f[0], f.slice(1).join(DOT)];
  };

  /* ------------------------------------------------------------------ placement (§15.5, DD TooltipPlacement) */
  var ORDERS = {
    world: ['right', 'left', 'above', 'below'], menu: ['right', 'left', 'below', 'above'],
    sidebar: ['left', 'below', 'above'], hotbar: ['left', 'above', 'below'],
    rightDock: ['left', 'right', 'below', 'above'], leftDock: ['right', 'left', 'below', 'above']
  };
  var GAP = 4;
  function spot(side, a, tw, th) {
    if (side === 'below') return { x: a.x, y: a.y + a.h + GAP };
    if (side === 'above') return { x: a.x, y: a.y - th - GAP };
    if (side === 'right') return { x: a.x + a.w + GAP, y: a.y };
    return { x: a.x - tw - GAP, y: a.y };
  }
  function fitsSide(side, a, tw, th) {
    var W = BE.stage.W, H = BE.stage.H, p = spot(side, a, tw, th);
    if (side === 'left' || side === 'right') return p.x >= GAP && p.x + tw <= W - GAP;
    return p.y >= GAP && p.y + th <= H - GAP;
  }
  // pick the side for a placement kind ('world' | 'menu' | 'sidebar' | 'hotbar' | 'rightDock' | 'leftDock') or keep a side
  T.pickSide = function (tip, anchor, placement) {
    var order = ORDERS[placement];
    if (!order) return placement || 'below';
    var tw = tip.offsetWidth || 200, th = tip.offsetHeight || 120;
    for (var i = 0; i < order.length; i++) if (fitsSide(order[i], anchor, tw, th)) return order[i];
    return order[0];
  };
  // T.place(tip, anchorRect, placement, {pop, frame}) -> the side used. The tip must already be in the document.
  // `frame` (the sidebar or the window, DD frame_rect): left/right sides go beside it, top-aligned with the anchor.
  T.place = function (tip, anchor, placement, opts) {
    opts = opts || {};
    var a = anchor;
    if (opts.frame) a = { x: opts.frame.x, y: anchor.y, w: opts.frame.w, h: anchor.h };
    var side = T.pickSide(tip, a, placement);
    if ((side === 'below' || side === 'above') && opts.frame) a = anchor;
    U.placeTooltip(tip, a, side, { pop: opts.pop !== false });
    tip.side = side;
    return side;
  };
  // the Shift comparison beside the main panel, on the side away from the anchor (DD place_pair), top-aligned;
  // else on the other side; else stacked below or above. It pops from the edge that faces the main panel.
  T.placeCompare = function (cmp, main, anchor, opts) {
    opts = opts || {};
    var W = BE.stage.W, H = BE.stage.H;
    var m = { x: main.offsetLeft, y: main.offsetTop, w: main.offsetWidth, h: main.offsetHeight };
    var cw = cmp.offsetWidth, ch = cmp.offsetHeight;
    // DD place_pair: the side AWAY from the anchor -> below -> above -> slide the main panel the least distance so the
    // comparison fits on the away side. Never the side toward the anchor (it would cover the anchor or a docked window).
    // Without an anchor either side will do.
    var awayLeft = anchor ? (m.x + m.w / 2 < anchor.x + anchor.w / 2) : false;
    var tries = anchor ? [awayLeft ? 'left' : 'right'] : ['right', 'left'], x = null, y = m.y, side = 'right';
    for (var i = 0; i < tries.length && x == null; i++) {
      var tx = tries[i] === 'left' ? m.x - GAP - cw : m.x + m.w + GAP;
      if (tx >= GAP && tx + cw <= W - GAP) { x = tx; side = tries[i]; }
    }
    if (x == null) {
      var bx = Math.max(GAP, Math.min(W - cw - GAP, m.x));
      if (m.y + m.h + GAP + ch <= H - GAP) { x = bx; y = m.y + m.h + GAP; side = 'below'; }
      else if (m.y - GAP - ch >= GAP) { x = bx; y = m.y - GAP - ch; side = 'above'; }
      else {
        var away = tries[0], nx = away === 'right' ? Math.min(m.x, W - GAP - cw - GAP - m.w) : Math.max(m.x, GAP + cw + GAP);
        main.style.left = Math.round(nx) + 'px'; m.x = nx;
        x = away === 'right' ? m.x + m.w + GAP : m.x - GAP - cw; side = away;
      }
    }
    y = Math.max(GAP, Math.min(H - ch - GAP, y));
    BE.at(cmp, Math.round(x), Math.round(y));
    cmp.side = side;
    if (opts.pop !== false) T.popCompare(cmp, opts.withMain ? main : null);
    return side;
  };
  var PIVOT = { below: [0.5, 0], above: [0.5, 1], right: [0, 0.5], left: [1, 0.5] };
  // S11 on the comparison panel. Popping with its main panel (withMain), it scales about the main panel's pivot, so the
  // pair grows as one picture from the anchor-facing edge and never overlaps; alone (Shift pressed later), about the edge
  // that faces the main panel.
  T.popCompare = function (cmp, withMain) {
    if (BE.off()) return;
    if (!withMain) { BE.motion.pop(cmp, cmp.side || 'center'); return; }
    var k = PIVOT[withMain.side] || [0.5, 0.5];
    var px = withMain.offsetLeft + withMain.offsetWidth * k[0] - cmp.offsetLeft, py = withMain.offsetTop + withMain.offsetHeight * k[1] - cmp.offsetTop;
    BE.body(cmp).pivot(Math.round(px) + 'px ' + Math.round(py) + 'px').spring('popS', 's', BE.K.DEFAULT).kick(3);
  };
  // S11 for a shown tip or pair (its sides come from T.place / T.placeCompare)
  T.pop = function (t) {
    if (!t || BE.off()) return;
    var main = t.main || t;
    BE.motion.pop(main, main.side || 'center');
    if (t.compare) T.popCompare(t.compare, main);
  };
  // T.show(root, tip | {main, compare}, anchorRect, placement, opts) -> the tip (or the pair)
  T.show = function (root, t, anchor, placement, opts) {
    opts = opts || {};
    var main = t && t.main ? t.main : t;
    root.appendChild(main);
    T.place(main, anchor, placement, opts);
    if (t && t.compare) { root.appendChild(t.compare); T.placeCompare(t.compare, main, anchor, merge(opts, { withMain: true })); }
    return t;
  };
  T.hide = function (t) {
    if (!t) return;
    var list = t.main ? [t.main, t.compare] : [t];
    list.forEach(function (el) { if (el && el.parentNode) el.parentNode.removeChild(el); });
  };

  /* ------------------------------------------------------------------ the live presenter (§15.5) */
  // T.attach(owner, make(shift) -> tip | {main, compare}, {placement, anchor: rect | fn, frame, root, delay})
  // Delay 0.40 s (T.delay; the setting is 0.20 / 0.80); warm sweep: 0 s within 0.30 s of the last hide; keyboard focus
  // instant. Shift rebuilds in place (formula rows, the comparison panel): a refresh never re-pops the main panel.
  // Hidden on pointer exit, blur, any press. Timers run on the motion clock in the owner's screen scope.
  T.delay = 0.40;
  var P = { cur: null, lastHide: -1e9, shift: false };
  T.presenter = P;
  T.attach = function (owner, make, opts) {
    opts = opts || {};
    var scope = BE.scope, timer = null;
    var st = { owner: owner, tips: null };
    function rootEl() { return opts.root || owner.closest('.be-screen') || BE.stage.el; }
    function anchor() { var a = opts.anchor; if (typeof a === 'function') return a(); return a || BE.rectIn(owner, rootEl()); }
    function render(pop) {
      var hadCompare = !!(st.tips && st.tips.compare);
      T.hide(st.tips);
      var made = make(P.shift);
      if (!made) { st.tips = null; return; }
      var pair = made.main ? made : { main: made, compare: null };
      var root = rootEl(), a = anchor();
      root.appendChild(pair.main);
      T.place(pair.main, a, opts.placement || 'world', { pop: pop, frame: opts.frame });
      if (pair.compare) { root.appendChild(pair.compare); T.placeCompare(pair.compare, pair.main, a, { pop: pop || !hadCompare, withMain: pop }); }
      st.tips = pair;
    }
    function present() { timer = null; if (P.cur && P.cur !== st) P.cur.close(); P.cur = st; render(true); }
    st.open = function (instant) {
      if (timer) { timer.cancel(); timer = null; }
      if (P.cur === st && st.tips) return;
      var warm = BE.clock.t - P.lastHide < 0.30;
      var d = instant || warm ? 0 : (opts.delay != null ? opts.delay : T.delay);
      if (d <= 0) present(); else timer = BE.after(d, present, { scope: scope });
    };
    st.refresh = function () { if (st.tips) render(false); };
    st.close = function () {
      if (timer) { timer.cancel(); timer = null; }
      if (st.tips) { T.hide(st.tips); st.tips = null; P.lastHide = BE.clock.t; }
      if (P.cur === st) P.cur = null;
    };
    owner.addEventListener('pointerenter', function () { st.open(false); });
    owner.addEventListener('pointerleave', function () { st.close(); });
    owner.addEventListener('focus', function () { st.open(true); });
    owner.addEventListener('blur', function () { st.close(); });
    owner.tooltip = st;
    return st;
  };
  document.addEventListener('pointerdown', function () { if (P.cur) P.cur.close(); }, true);
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Shift') { if (!P.shift) { P.shift = true; if (P.cur) P.cur.refresh(); } return; }
    if (P.cur && !/^(Control|Alt|Meta)$/.test(e.key)) P.cur.close();
  }, true);
  document.addEventListener('keyup', function (e) { if (e.key === 'Shift' && P.shift) { P.shift = false; if (P.cur) P.cur.refresh(); } }, true);
  window.addEventListener('blur', function () { if (P.shift) { P.shift = false; if (P.cur) P.cur.refresh(); } });

  /* =================================================================== §11.11: creature wording (tooltip + Inspect) */
  var L = T.lines = {};
  var DISP = {
    hostile: { word: 'HOSTILE', line: 'Hostile: hunts you once it notices you.', color: 'disp-hostile' },
    passive: { word: 'PASSIVE', line: 'Passive: fights back if attacked.', color: 'disp-passive' },
    timid: { word: 'TIMID', line: 'Timid: flees if attacked; bites when cornered.', color: 'disp-flee' },
    skittish: { word: 'SKITTISH', line: 'Skittish: flees when you come within 4 cells.', color: 'disp-flee' }
  };
  var STATE_WORD = { hunting: 'HUNTING YOU', provoked: 'PROVOKED', unaware: 'UNAWARE', searching: 'SEARCHING', evading: 'EVADING',
    fleeing: 'FLEEING', cornered: 'CORNERED', asleep: 'ASLEEP' };
  var RANK_WORD = { strong: 'STRONG', boss: 'BOSS' };
  L.DISPOSITIONS = DISP;
  // {text, color}: the disposition line in its colour (§11.11)
  L.disposition = function (m) { var d = DISP[m.disposition || 'hostile']; return { text: d.line, color: d.color }; };
  // the header word: the state's, or the disposition word when calm (Passive / Timid / Skittish)
  L.stateWord = function (m) {
    var s = m.state || 'calm';
    if (STATE_WORD[s]) return STATE_WORD[s];
    return m.disposition && m.disposition !== 'hostile' ? DISP[m.disposition].word : '';
  };
  L.rankWord = function (m) { return RANK_WORD[m.rank] || ''; };
  // the header line: "STRONG · HUNTING YOU · 3 CELLS" (rank word from Strong up, §6.10; none for Standard and Minion)
  L.headerWords = function (m) {
    return compact([L.rankWord(m), L.stateWord(m), m.distance != null ? cells(m.distance) : null, m.summoned ? 'SUMMONED' : null]).join(DOT);
  };
  // {text, color}: the state's threat line (§11.11, §7.17)
  L.threat = function (m) {
    if (m.threat != null) return typeof m.threat === 'string' ? { text: m.threat, color: /^(Can hit|Cornered)/.test(m.threat) ? 'danger' : 'text-muted' } : m.threat;
    switch (m.state || 'calm') {
      case 'hunting': case 'provoked':
        return m.hit != null ? { text: 'Can hit you for ' + m.hit + ' next turn (' + m.hitWith + ').', color: 'danger' } : { text: 'Can\'t reach you next turn.', color: 'text-muted' };
      case 'unaware': return { text: 'Hasn\'t noticed you · notices you within ' + (m.aggro || 7) + ' cells.', color: 'text-muted' };
      case 'searching': return { text: 'Has lost track of you.', color: 'text-muted' };
      case 'evading': return { text: 'Evading: returning home, healing 10% a turn; it can\'t be hurt until it gets there.', color: 'text-muted' };
      case 'fleeing': return { text: 'Fleeing: it bites only when cornered.', color: 'text-muted' };
      case 'cornered': return { text: 'Cornered! Can bite you for ' + (m.hit || '3-8') + ' next turn.', color: 'danger' };
      case 'asleep': return { text: m.asleepLine || 'ASLEEP.', color: 'hunt' };
      default: return { text: m.disposition === 'skittish' ? 'Flees if you come within 4 cells.' : 'Won\'t attack unless provoked.', color: 'text-muted' };
    }
  };
  // §8.9's line, predicted against the hero: "Frost Breath · cone 3 · hits you for 36 Cold + Chilled ×2 · winding up"
  // a: string | {name, range: 'melee'|'range 4'|'cone 3'..., dmg, element, extra: 'Chilled ×2', effect (no damage), ready: 2 | 'winding up'}
  L.attack = function (a) {
    if (typeof a === 'string') return { text: a };
    var parts = [a.name + DOT + (a.range || 'melee') + DOT];
    if (a.dmg != null) {
      parts.push('hits you for ');
      parts.push({ text: a.dmg + ' ' + a.element, el: elKey(a.element), noIcon: true });
      if (a.extra) parts.push(' + ' + a.extra);
    } else parts.push(a.effect || '');
    if (a.ready != null) parts.push(DOT + (typeof a.ready === 'number' ? 'ready in ' + a.ready : a.ready));
    return { parts: parts };
  };
  // "Resists: Cold 100% · Fire −30%" (element colours) or "Resists nothing." (muted)
  L.resists = function (list) {
    if (!list || !list.length) return { text: 'Resists nothing.', color: 'text-muted' };
    var parts = ['Resists: '];
    list.forEach(function (r, i) {
      if (i) parts.push(DOT);
      var text = typeof r === 'string' ? r : r.text;
      parts.push({ text: text, el: (r && r.el) || elKey(text), noIcon: true });
    });
    return { parts: parts };
  };
  // "Drops: Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%" (§11 Table C)
  L.drops = function (m) { return m.drops ? { text: 'Drops: ' + m.drops, color: 'text-muted' } : null; };
  // Inspect REWARD (§15.4): the XP as granted, then the drop line: "7 XP · Drops: Raw Meat 90% · ..."
  L.reward = function (m) {
    var parts = [];
    if (m.xp != null) parts.push({ text: m.xp + ' XP' + (m.xpNote ? ' (' + m.xpNote + ')' : ''), color: 'xp' });
    if (m.drops) parts.push((parts.length ? DOT : '') + 'Drops: ' + m.drops);
    return { parts: parts };
  };
  // the footer: "CLICK: ATTACK · PROVOKES (1 TURN)" for an unprovoked non-hostile, "· WARDED" for a warded boss
  L.footer = function (m) {
    if (m.footer) return m.footer;
    var calm = m.disposition && m.disposition !== 'hostile' && /^(calm|asleep)$/.test(m.state || 'calm');
    var note = m.clickNote || (calm ? 'PROVOKES' : null);
    return compact(['CLICK: ATTACK' + (note ? DOT + note : '') + ' (1 TURN)', 'V: DETAILS', m.champion ? 'ITS LOOT DROPS WHEN IT DIES' : null]);
  };

  /* =================================================================== creature (§15.6, DD EntityTooltips._enemy) */
  // m: {name, level, heroLevel, rank: 'minion'|'standard'|'strong'|'boss', disposition: 'hostile'|'passive'|'timid'|
  //   'skittish', state: 'calm'|'unaware'|'hunting'|'provoked'|'searching'|'evading'|'fleeing'|'cornered'|'asleep',
  //   distance, summoned, hp, maxHp, defense ('Armor 1 · Guard 3'), guards ('Guards the Frost Obelisk.'), huntLines,
  //   hit, hitWith, threat (override), aggro, asleepLine, attacks, passives, resists, conditions [{text, id}],
  //   champion: {powers: [{name, line}]}, illuminated, lines, drops, dropNote, xp, footer, clickNote, hunt, art}
  T.creature = function (m) {
    m = m || {};
    var tone = m.level ? T.gapTone(m.level, m.heroLevel) : null;
    var rows = [], badges = [];
    if (m.champion) badges.push({ text: ['CHAMPION'].concat((m.champion.powers || []).map(function (p) { return p.name.toUpperCase(); })).join(DOT), kind: 'champion' });
    if (m.illuminated) badges.push({ text: 'ILLUMINATED', kind: 'condition', id: 'illuminated' });
    if (badges.length) rows.push({ chips: badges });
    if (m.illuminated) rows.push({ text: 'Turned by The Gleaming One: +1 level, ×1.3 HP, Holy strikes.', color: 'illuminated' });
    if (m.champion) (m.champion.powers || []).forEach(function (p) { rows.push({ text: p.name + ': ' + p.line, color: 'warning' }); });
    if (m.maxHp != null) rows.push({ bar: { value: m.hp != null ? m.hp : m.maxHp, max: m.maxHp }, text: (m.hp != null ? m.hp : m.maxHp) + '/' + m.maxHp });
    if (tone === 'unknown') rows.push({ text: 'Far beyond you.', color: 'danger' });
    if (m.defense) rows.push({ text: m.defense, color: 'text-muted' });
    if (m.disposition) rows.push(L.disposition(m));
    if (m.guards) rows.push({ text: m.guards, color: DISP[m.disposition || 'hostile'].color });
    (m.huntLines || []).forEach(function (l) { rows.push(typeof l === 'string' ? { text: l, color: 'hunt' } : l); });
    rows.push(L.threat(m));
    (m.attacks || []).forEach(function (a) { rows.push(L.attack(a)); });
    (m.passives || []).forEach(function (p) { rows.push(typeof p === 'string' ? { text: p, color: 'warning' } : p); });
    if (m.resists !== false) rows.push(L.resists(m.resists));
    if (m.conditions && m.conditions.length) rows.push({ chips: m.conditions.map(function (c) { return { text: c.text, kind: 'condition', id: c.id, color: c.color }; }) });
    (m.lines || []).forEach(function (l) { rows.push(l); });
    if (m.drops) rows.push(L.drops(m));
    if (m.dropNote) rows.push({ text: m.dropNote, color: 'text-muted' });
    return T.build({
      title: m.name, titleColor: m.titleColor, level: m.level ? { level: m.level, tone: tone } : null, subtitle: L.headerWords(m),
      sections: [rows], footer: L.footer(m), hunt: m.hunt, shift: m.shift
    });
  };
  // Boss: the creature template with the boss's state line (§12.2) plus gate, Intel and stage lines in `hunt`
  T.boss = function (m) { return T.creature(merge({ rank: 'boss', disposition: 'hostile' }, m)); };

  /* =================================================================== structure, rubble (§15.6, §12.3) */
  // m: {name, level, heroLevel, hp, maxHp, shield ('Shields Glacius while it stands (1/3 destroyed).'), aura, guards,
  //   xp, intel (true), footer, hunt}
  T.structure = function (m) {
    var rows = [{ bar: { value: m.hp != null ? m.hp : m.maxHp, max: m.maxHp }, text: (m.hp != null ? m.hp : m.maxHp) + '/' + m.maxHp }];
    if (m.shield) rows.push({ text: m.shield, color: 'hunt' });
    if (m.aura) rows.push({ text: m.aura, color: 'warning' });
    if (m.guards) rows.push({ text: m.guards, color: 'disp-passive' });
    (m.lines || []).forEach(function (l) { rows.push(l); });
    var reward = ['Reward: ', { text: m.xp + ' XP', color: 'xp' }];
    if (m.intel !== false) { reward.push(DOT); reward.push({ text: '+1 Lair Intel', color: 'hunt' }); }
    rows.push({ parts: reward });
    return T.build({
      title: m.name, level: { level: m.level, hero: m.heroLevel }, subtitle: m.subtitle || 'STRUCTURE · STRONG', sections: [rows],
      footer: m.footer || ['CLICK: ATTACK · PROVOKES GUARDS (1 TURN)'], hunt: m.hunt
    });
  };
  // "Rubble of a Frost Obelisk · destroyed on turn 520."
  T.rubble = function (m) {
    return T.build({ title: 'Rubble of a ' + m.name, sections: [[{ text: 'Destroyed on turn ' + m.turn + '.', color: 'text-muted' }]], hunt: m.hunt });
  };

  /* =================================================================== items (§15.6, DD ItemTooltips) */
  // m: {name, rarity, type, slot, itemLevel, art, icon (false: none), subtitle, stats: [{stat, text} | '+3 Attack'],
  //   weapon: 'Dexterity weapon · grade A', basic: {name, range, detail}, lines, properties: [{name, text, stat, special}],
  //   legendary: [lines], ifEquipped: [{stat, label, before, after, delta, formula} | {label, from, to}], requires, heroLevel,
  //   price, carry, sells, buyback, alsoHere: [{text, rarity}], context: 'bag'|'hotbar'|'equipped'|'trade'|'sell'|
  //   'buyback'|'pile'|'kit'|'compare', key, verb, compareTo: (the worn item's model), compareSlot, shift, footer}
  var RARITY_WORD = { common: 'Common', uncommon: 'Uncommon', rare: 'Rare', epic: 'Epic', legendary: 'Legendary' };
  function statRow(s) {
    if (typeof s === 'string') {
      var mm = /^([+−-]?[\d.,]+%?)\s+(.+)$/.exec(s), stat = mm ? STAT_NAMES[mm[2]] : null;
      s = { text: s, stat: stat };
    }
    var loss = /^[−-]/.test(s.text);
    return { text: s.text, stat: s.stat, color: loss ? 'danger' : s.color, icon: s.icon };
  }
  function propRow(p) {
    if (typeof p === 'string') return { text: p, color: 'tip-stat' };
    var icon = p.stat && STATS[p.stat] ? STATS[p.stat][0] : (p.el || null);
    var tint = p.stat && STATS[p.stat] ? STATS[p.stat][1] : (p.el && ELEMENTS[p.el]) || 'tip-stat';
    return { parts: [{ text: p.name, color: p.special ? 'tip-passive' : 'tip-stat', icon: icon }, ': ', { text: p.text, color: p.color || tint }] };
  }
  function equipRows(list) {
    var rows = [];
    (list || []).forEach(function (e) {
      if (e.from != null) { rows.push({ text: e.label + ': ' + e.from + ' » ' + e.to }); return; }
      if (e.text) { rows.push(e); return; }
      var delta = e.delta != null ? e.delta : e.after - e.before;
      var icon = e.stat && STATS[e.stat] ? STATS[e.stat][0] : null;
      var parts = [{ text: e.label + '  ' + e.before + ' » ' + e.after + '  ', icon: icon }, { text: T.signed(delta) + (e.unit || ''), color: delta > 0 ? 'success' : delta < 0 ? 'danger' : 'text-muted' }];
      if (e.heal) parts.push({ text: '  (heals ' + e.heal + ')', color: 'success' });
      rows.push({ parts: parts });
      if (e.formula) rows.push({ text: e.formula, color: 'text-dim', shift: true, indent: true });
    });
    return rows;
  }
  T.itemSubtitle = function (m) {
    if (m.subtitle) return m.subtitle;
    var r = RARITY_WORD[m.rarity || 'common'];
    var kw = m.kindWord || (/^(potion|tonic|scroll|food|valuable)$/.test(m.kind || '') ? m.kind : 'potion');
    if (m.stack) return (r + ' ' + kw).toUpperCase() + DOT + 'STACK ' + (m.count || 1) + '/' + m.stack;
    return compact([(r + ' ' + (m.type || m.name)).toUpperCase(), m.slot ? m.slot.toUpperCase() : null, m.itemLevel != null ? 'ITEM LEVEL ' + m.itemLevel : null]).join(DOT);
  };
  function tradeRows(m) {
    var rows = [];
    if (m.price != null) {
      var short = m.carry != null && m.price > m.carry;
      rows.push({ parts: [{ text: 'PRICE ' + BE.fmt(m.price), color: short ? 'danger' : 'gold' }, { text: m.carry != null ? DOT + 'you carry ' + BE.fmt(m.carry) : '', color: 'text-muted' }] });
    }
    if (m.sells != null) rows.push({ text: 'SELLS FOR ' + BE.fmt(m.sells), color: 'gold' });
    if (m.buyback != null) rows.push({ text: 'BUY BACK FOR ' + BE.fmt(m.buyback), color: 'gold' });
    (m.tradeLines || []).forEach(function (l) { rows.push(l); });
    return rows;
  }
  // the footer of the surface it shows on (DD ItemTooltips.footer); a refused equip drops its verb
  T.itemFooter = function (m, refused) {
    if (m.footer !== undefined) return m.footer;
    var verb = refused ? null : (m.verb || 'EQUIP');
    var cmp = m.compareTo ? 'SHIFT: COMPARE' : null;
    switch (m.context || 'bag') {
      case 'bag': return compact([verb && 'DOUBLE-CLICK/ENTER: ' + verb + ' (1 TURN)', 'RIGHT-CLICK: MORE', cmp]);
      case 'hotbar': return compact([verb && (m.key != null ? m.key : 'CLICK') + ': ' + verb + ' (1 TURN)', 'DRAG OFF THE BAR: REMOVE', cmp]);
      case 'equipped': return ['DOUBLE-CLICK/ENTER: TAKE OFF (1 TURN)', 'DRAG: MOVE'];
      case 'trade': return compact(['DOUBLE-CLICK: BUY (FREE)', cmp]);
      case 'sell': return compact(['DOUBLE-CLICK: SELL (FREE)', 'RIGHT-CLICK: MORE', cmp]);
      case 'buyback': return ['CLICK: BUY BACK (FREE)'];
      case 'pile': {
        var go = m.standing ? 'CLICK: PICK UP (1 TURN)' : 'CLICK: GO THERE AND PICK UP' + (m.steps ? DOT + m.steps + ' STEPS' : '');
        return { lines: compact([go, m.standing ? null : 'SHIFT+CLICK: GO NEXT TO IT', cmp]) };
      }
      default: return null;   // kit card, the comparison panel
    }
  };
  T.item = function (m) {
    m = m || {};
    var s1 = [];
    (m.stats || []).forEach(function (s) { s1.push(statRow(s)); });
    if (m.weapon) s1.push({ text: m.weapon, color: 'text-muted' });
    if (m.basic) {
      s1.push({ text: 'Basic attack: ' + m.basic.name + DOT + m.basic.range, color: 'tip-skill' });
      if (m.basic.detail) s1.push({ text: m.basic.detail, color: 'text-muted', indent: true });
    }
    (m.lines || []).forEach(function (l) { s1.push(l); });
    var sections = [s1];
    if (m.properties && m.properties.length) sections.push({ header: 'PROPERTIES', rows: m.properties.map(propRow) });
    if (m.legendary && m.legendary.length) sections.push({ header: 'LEGENDARY', headerColor: 'gold', rows: m.legendary.map(function (l) { return { text: l, color: 'gold' }; }) });
    var refused = m.requires != null && m.heroLevel != null && m.heroLevel < m.requires;
    // a pile shows its rarest item's full tooltip, IF EQUIPPED included (§15.6, DD UL17)
    if (m.ifEquipped && !refused && !/^(compare|kit|equipped)$/.test(m.context || 'bag')) sections.push({ header: 'IF EQUIPPED', rows: equipRows(m.ifEquipped) });
    if (m.requires != null && m.context !== 'compare') {
      sections.push([refused ? { text: 'Requires level ' + m.requires + ' (you are ' + m.heroLevel + ')', color: 'danger' } : { text: 'Requires level ' + m.requires, color: 'text-muted' }]);
    }
    if (m.alsoHere && m.alsoHere.length) {
      sections.push({ header: 'ALSO HERE', rows: m.alsoHere.map(function (a) {
        return typeof a === 'string' ? a : { text: a.text, color: a.rarity === 'gold' ? 'gold' : 'r-' + (a.rarity || 'common') };
      }).concat([{ text: 'Step on it to pick everything up.', color: 'text-muted' }]) });
    }
    sections.push(tradeRows(m));
    return T.build({
      title: m.name, titleColor: 'r-' + (m.rarity || 'common'), titleSuffix: m.count > 1 ? ' ×' + m.count : null,
      icon: m.icon === false ? null : (m.icon || m.art || null), subtitle: T.itemSubtitle(m), sections: sections,
      description: m.description, footer: m.context === 'compare' ? null : T.itemFooter(m, refused), shift: m.shift,
      compareHeader: m.compareHeader
    });
  };
  // the comparison panel (Shift): the worn item's tooltip under "EQUIPPED · RIGHT HAND"; no IF EQUIPPED, no footer
  T.itemCompare = function (m) {
    if (!m || !m.compareTo) return null;
    var w = m.compareTo;
    return T.item(merge(w, { context: 'compare', compareHeader: 'EQUIPPED' + DOT + String(m.compareSlot || w.slot || '').toUpperCase(), shift: m.shift }));
  };
  // {main, compare}: compare only while Shift is held (m.shift)
  T.itemPair = function (m) { return { main: T.item(m), compare: m.shift ? T.itemCompare(m) : null }; };
  // a kit item of BE.data.items as a model (Common, item level 1, its data lines): T.kitItem('sword', {context: 'equipped'})
  T.kitItem = function (id, extra) {
    var d = BE.data.items[id];
    if (!d) return null;
    var m = { name: d.name, rarity: d.rarity || 'common', type: d.type, slot: d.slot, itemLevel: d.itemLevel || 1, art: d.art || id, stats: [] };
    var lines = d.lines || [];
    for (var i = 0; i < lines.length; i++) {
      var ln = lines[i];
      if (/^Basic attack: /.test(ln)) {
        var bits = ln.replace(/^Basic attack: /, '').split(' · ');
        m.basic = { name: bits[0], range: bits[1] || 'melee', detail: lines[i + 1] && !/^[+−-]/.test(lines[i + 1]) ? lines[++i] : null };
      } else if (/ weapon · grade /.test(ln)) m.weapon = ln;
      else m.stats.push(ln);
    }
    return merge(m, extra);
  };

  /* =================================================================== consumables and food (§15.6, §9.9, §9.10) */
  // m: {name, art, rarity, kind: 'potion'|'tonic'|'scroll'|'food'|'valuable', kindWord, count, stack, use, lines, refusal,
  //   context, key, verb, price, carry, sells, buyback, description}
  T.consumable = function (m) {
    m = merge({ rarity: 'common', kind: 'potion', verb: 'DRINK' }, m);
    var rows = [{ text: m.use, color: 'tip-use' }];
    (m.lines || []).forEach(function (l) { rows.push(typeof l === 'string' ? { text: l, color: 'text-muted' } : l); });
    if (m.refusal) rows.push({ text: m.refusal, color: 'danger' });
    return T.build({
      title: m.name, titleColor: 'r-' + m.rarity, titleSuffix: m.count > 1 ? ' ×' + m.count : null, icon: m.icon === false ? null : (m.icon || m.art),
      subtitle: T.itemSubtitle(m), sections: [rows, tradeRows(m)], description: m.description,
      footer: T.itemFooter(merge(m, { compareTo: null }), false)
    });
  };
  // "Eat: heals 15% of Max HP (16) over 5 turns." + "Eating again adds the new heal to what remains and restarts the 5 turns."
  T.food = function (m) {
    m = merge({ kind: 'food', verb: 'EAT' }, m);
    if (!m.use && m.heal != null) m.use = 'Eat: heals ' + m.heal + '% of Max HP (' + m.amount + ') over 5 turns.';
    if (!m.lines) m.lines = ['Eating again adds the new heal to what remains and restarts the 5 turns.'];
    return T.consumable(m);
  };

  /* =================================================================== item pile (DD UL17, §9.14) */
  // the rarest item's full tooltip, ALSO HERE in rarity colours, the step line and the travel footer; Shift compares.
  // m: the best item's model + {alsoHere, steps, standing}
  T.pile = function (m) { return T.item(merge(m, { context: 'pile' })); };
  T.pilePair = function (m) { return T.itemPair(merge(m, { context: 'pile' })); };

  /* =================================================================== ability (§8.11, DD SkillTooltips) */
  // m: {id, name, passive, school, band, shape, character, level (unlock), heroLevel, titleColor, effects: [rows],
  //   scales, crit, formula (Shift), cost, los, area, state: {text, color} | 'ready', description, footer, shift}
  T.ability = function (m) {
    m = m || {};
    var a = BE.data.abilityIndex ? BE.data.abilityIndex[m.id] : null;
    var passive = m.passive != null ? m.passive : (a ? a.type === 'passive' : false);
    var locked = m.level != null && m.heroLevel != null && m.heroLevel < m.level;
    var sub = passive ? ['PASSIVE', (m.character || (a && a.character) || '').toUpperCase(), 'LEVEL ' + (m.level != null ? m.level : a && a.level)]
      : ['ACTIVE', (m.school || (a && a.school) || '').toUpperCase(), (m.band || (a && a.band) || '').toUpperCase(), (m.shape || '').toUpperCase()];
    var s1 = (m.effects || []).map(function (e) { return e; });
    if (m.scales) s1.push({ text: m.scales, color: 'text-muted' });
    if (m.crit) s1.push({ text: m.crit });
    if (m.formula) s1.push({ text: m.formula, color: 'text-dim', shift: true });
    var s2 = [];
    if (m.cost) s2.push({ text: m.cost, color: 'text-muted' });
    if (m.area) s2.push({ text: m.area, color: 'warning' });
    var state = m.state;
    if (locked) { var left = m.level - m.heroLevel; state = { text: 'Unlocks at level ' + m.level + ' — ' + levels(left) + ' to go.', color: 'accent' }; }
    else if (state === 'ready') state = { text: 'Ready.', color: 'success' };
    else if (typeof state === 'string') state = { text: state, color: /^(Not enough)/.test(state) ? 'danger' : /^Cooldown/.test(state) ? 'warning' : 'text' };
    if (state) s2.push(state);
    return T.build({
      title: m.name || (a && a.name), titleColor: m.titleColor, icon: m.icon === false ? null : 'ability:' + (m.id || ''),
      iconOpts: { locked: locked, passive: passive }, subtitle: compact(sub).join(DOT), dim: locked, sections: [s1, s2],
      description: m.description, footer: locked ? null : m.footer, shift: m.shift
    });
  };

  /* =================================================================== condition, stat (§15.6) */
  // m: {name, value (shown after the name: stacks), id (cond-<id> colour), color, subtitle, lines: [rows], source}
  T.condition = function (m) {
    var rows = (m.lines || []).slice();
    if (m.source) rows.push({ text: 'From: ' + m.source, color: 'text-muted' });
    return T.build({ title: m.name + (m.value != null ? ' ' + m.value : ''), titleColor: m.color || (m.id ? 'cond-' + m.id : null), subtitle: m.subtitle, sections: [rows] });
  };
  // m: {name, value, stat, subtitle ('DERIVED' by default), breakdown, rule, now, footer}
  T.stat = function (m) {
    var rows = [];
    if (m.breakdown) rows.push({ text: m.breakdown });
    if (m.rule) rows.push({ text: m.rule, color: 'text-muted' });
    if (m.now) rows.push({ text: m.now, stat: m.stat });
    (m.lines || []).forEach(function (l) { rows.push(l); });
    return T.build({ title: m.name + ' ' + m.value, subtitle: m.subtitle || 'DERIVED', sections: [rows], footer: m.footer });
  };

  /* =================================================================== POIs (§15.6 table; consequence first) */
  // the footer from here or from afar (§4.5): far = "CLICK: GO THERE AND ‹verb› · N STEPS · SHIFT+CLICK: GO THERE"
  function poiFooter(m, near, farVerb) {
    if (m.footer) return m.footer;
    if (m.steps) return ['CLICK: GO THERE AND ' + farVerb, m.steps + ' STEPS', 'SHIFT+CLICK: GO THERE'];
    return [near];
  }
  T.poi = function (m) {
    return T.build({ title: m.title, subtitle: m.subtitle, subtitleColor: m.subtitleColor, icon: m.icon, sections: [m.rows || []], footer: m.footer, hunt: m.hunt });
  };
  // "Marta · TRADER · FERNHOLLOW WOOD"
  T.trader = function (m) {
    m = merge({ name: 'Marta', her: 'her', region: 'Fernhollow Wood', wares: 6, rumor: true }, m);
    var rows = [{ text: 'Opening ' + m.her + ' stall takes 1 turn; then buying, selling and reopening it are free while you stay.' }];
    var w = [m.wares + ' wares' + DOT + 'supplies'];
    if (m.rumor) { w.push(DOT + 'a rumor (40 g, '); w.push({ text: '+1 Lair Intel', color: 'hunt' }); w.push(')'); }
    rows.push({ parts: w });
    if (m.restockStage) rows.push({ text: 'New wares since stage ' + m.restockStage + '.', color: 'accent' });
    return T.poi({ title: m.name, subtitle: 'TRADER' + DOT + m.region.toUpperCase(), rows: rows, hunt: m.hunt,
      footer: poiFooter(m, 'CLICK: TRADE (1 TURN)', 'TRADE (1 TURN ON ARRIVAL)') });
  };
  // "Huntmaster Kessa · QUEST GIVER": status 'offer' (!), 'active' (… 2/3), 'ready' (?), 'done'
  T.questGiver = function (m) {
    m = merge({ status: 'offer' }, m);
    var rows = [];
    if (m.status === 'offer') rows.push({ parts: [{ text: '! ', color: 'gold' }, m.quest + ': ' + m.task] });
    else if (m.status === 'active') rows.push({ parts: [{ text: '… ', color: 'text-muted' }, m.quest + ': ' + m.progress] });
    else if (m.status === 'ready') rows.push({ parts: [{ text: '? ', color: 'gold' }, m.quest + ': ready to turn in.'] });
    else rows.push({ text: m.closing || 'Thank you, hunter.', color: 'text-muted' });
    if (m.status !== 'done') {
      rows.push(T.rewardRow(m.reward));
      rows.push({ text: m.status === 'ready' ? 'Talking is free; turning it in costs 1 turn.' : 'Talking is free; accepting costs 1 turn.', color: 'text-muted' });
    }
    return T.poi({ title: m.name, subtitle: 'QUEST GIVER', rows: rows, hunt: m.hunt, footer: poiFooter(m, 'CLICK: TALK', 'TALK') });
  };
  // "Reward: 34 XP · 48 gold · a Rare or better item" (XP as granted, §13.3) + "+1 Lair Intel" in hunt for clue quests
  T.rewardRow = function (r) {
    r = r || {};
    var parts = ['Reward: '];
    var bits = [];
    if (r.xp != null) bits.push({ text: r.xp + ' XP', color: 'xp' });
    if (r.gold != null) bits.push({ text: r.gold + ' gold', color: 'gold' });
    if (r.item) bits.push(r.item);
    if (r.intel) bits.push({ text: '+1 Lair Intel', color: 'hunt' });
    bits.forEach(function (b, i) { if (i) parts.push(DOT); parts.push(b); });
    return { parts: parts };
  };
  // "Elmbrook Spring · FOUNTAIN · READY" | COOLING (turns) | SCORCHED
  T.fountain = function (m) {
    m = merge({ name: 'Elmbrook Spring', state: 'ready', resource: 'Energy' }, m);
    var rows = [{ text: 'Restores health and ' + m.resource + ' in full and cleanses harmful conditions.', color: m.state === 'scorched' ? 'text-dim' : null }];
    if (m.state === 'ready') rows.push({ text: 'Drinking takes 1 turn; then it cools for 150 turns.', color: 'text-muted' });
    else if (m.state === 'cooling') rows.push({ text: 'Flows again in ' + m.turns + ' turns.', color: 'warning' });
    else rows.push({ text: 'Scorched by Pyraxis: dry for good. No Scroll of Recall can reach it.', color: 'danger' });
    var word = { ready: 'READY', cooling: 'COOLING', scorched: 'SCORCHED' }[m.state];
    return T.poi({ title: m.name, subtitle: 'FOUNTAIN' + DOT + word, subtitleColor: m.state === 'ready' ? 'info' : m.state === 'scorched' ? 'danger' : null,
      rows: rows, footer: poiFooter(m, 'CLICK: DRINK', 'DRINK') });
  };
  // "Open Grave · SIGN OF MORVATH": "Inspect (1 turn): +1 Lair Intel, +6 XP." or "Inspected."
  T.clueSite = function (m) {
    m = merge({ boss: 'morvath', xp: 6 }, m);
    var bo = BE.data.bosses[m.boss] || {};
    var rows = m.inspected ? [{ text: 'Inspected.', color: 'text-muted' }]
      : [{ parts: ['Inspect (1 turn): ', { text: '+1 Lair Intel', color: 'hunt' }, ', ', { text: '+' + m.xp + ' XP', color: 'xp' }, '.'] }];
    return T.poi({ title: m.name, subtitle: 'SIGN OF ' + (bo.shortName || m.boss).toUpperCase(), subtitleColor: 'hunt', rows: rows, hunt: m.boss,
      footer: poiFooter(m, 'CLICK: INSPECT', 'INSPECT') });
  };
  // "Hunter's Camp": the rest line and Recall
  T.campfire = function (m) {
    m = m || {};
    return T.poi({ title: 'Hunter\'s Camp', subtitle: 'CAMPFIRE', rows: [{ text: 'Rest within 2 cells: +2% Max HP per round. A Recall destination.' }],
      footer: poiFooter(m, 'CLICK: CAMP SUMMARY', 'OPEN THE CAMP SUMMARY') });
  };
  // "Chest. Opening it takes 1 turn and grants 7 XP." · big: "2 rolls · 29 XP"; a disguised mimic shows the same
  T.chest = function (m) {
    m = merge({ xp: 7 }, m);
    var line = m.big ? 'Opening it takes 1 turn: ' + (m.rolls || 2) + ' rolls · ' + m.xp + ' XP.' : 'Opening it takes 1 turn and grants ' + m.xp + ' XP.';
    return T.poi({ title: m.big ? 'Big Chest' : 'Chest', rows: [{ text: line }], footer: poiFooter(m, 'CLICK: OPEN (1 TURN)', 'OPEN (1 TURN ON ARRIVAL)') });
  };

  /* =================================================================== quest (tracker rows, log entries, map glyphs) */
  // m: {title, giver, region, progress: {label, n, of} | 'text', hint, reward: {xp, gold, item, intel}, ready: {giver, steps}, hunt}
  T.quest = function (m) {
    var rows = [];
    if (m.progress) {
      var p = m.progress, done = typeof p === 'object' && p.n >= p.of;
      rows.push(typeof p === 'string' ? { text: p } : { text: p.label + ' ' + p.n + '/' + p.of, color: done ? 'success' : null });
    }
    if (m.hint) rows.push({ text: m.hint, color: 'text-muted' });
    if (m.reward) rows.push(T.rewardRow(m.reward));
    if (m.ready) rows.push({ text: 'Ready: return to ' + m.ready.giver + DOT + m.ready.steps + ' steps.', color: 'gold' });
    return T.build({ title: m.title, subtitle: 'QUEST' + DOT + m.giver.toUpperCase() + DOT + m.region.toUpperCase(), sections: [rows],
      footer: m.footer || ['CLICK: QUEST LOG', 'RIGHT-CLICK: SHOW ON MAP'], hunt: m.hunt });
  };

  /* =================================================================== HUD (§15.6 HUD; DD's HUD tooltips) */
  var HUD = T.hud = {};
  // "Corruption 412/1200 · Stage 3/6" + the turn rule, the next stage, the warnings, what is free
  HUD.corruption = function (m) {
    var rows = [{ text: 'Every accepted action is 1 turn. ' + m.left + ' turns left.' }];
    if (m.next) rows.push({ text: m.next, color: 'hunt' });
    rows.push({ text: 'Warnings at turns ' + (m.warnings || '900 and 1,080') + '.', color: 'warning' });
    rows.push({ text: 'Free: windows, the map, your bag, trading at an open stall.', color: 'text-muted' });
    return T.build({ title: 'Corruption ' + m.turn + '/' + m.max, subtitle: 'STAGE ' + m.stage + '/' + (m.stages || 6), sections: [rows], hunt: m.hunt });
  };
  // the boss tracker: full name, "BOSS · FROZEN WASTES · STANDARD HUNT", gate, Intel, Next, stage effect, the Intel-3 note
  HUD.bossTracker = function (m) {
    var rows = [];
    if (m.gate) rows.push({ text: m.gate, color: 'hunt' });
    if (m.intel) rows.push({ text: m.intel, color: 'hunt' });
    if (m.next) rows.push({ text: m.next });
    if (m.stage) rows.push({ text: m.stage, color: 'hunt' });
    if (!m.revealed) rows.push({ text: 'Lair Intel 3 reveals its abilities.', color: 'text-muted' });
    return T.build({ title: m.name, titleColor: 'hunt', subtitle: m.subtitle, sections: [rows], hunt: m.hunt,
      footer: compact(['CLICK: WORLD MAP', 'RIGHT-CLICK: QUEST LOG', m.revealed ? 'SHIFT+CLICK: DETAILS' : null]) });
  };
  // HP: "If you wait: Ogre Brute 9, Burn 2 = up to 11."
  HUD.hp = function (m) {
    var rows = [];
    if (m.threats && m.threats.length) {
      var sum = m.threats.reduce(function (s, t) { return s + t.dmg; }, 0);
      rows.push({ text: 'If you wait: ' + m.threats.map(function (t) { return t.name + ' ' + t.dmg; }).join(', ') + ' = up to ' + sum + '.', color: sum >= m.hp ? 'danger' : 'warning' });
    } else rows.push({ text: 'Nothing can hit you next turn.', color: 'text-muted' });
    (m.lines || []).forEach(function (l) { rows.push(l); });
    return T.build({ title: 'Health ' + m.hp + '/' + m.max, sections: [rows] });
  };
  // XP: "45 of 75 XP to level 8."
  HUD.xp = function (m) {
    return T.build({ title: 'Level ' + m.level, titleColor: 'xp', subtitle: 'XP ' + m.xp + '/' + m.next, sections: [[{ text: m.xp + ' of ' + m.next + ' XP to level ' + (m.level + 1) + '.' }]] });
  };
  // the Wait slot: "Shift+click: rest until full (≈ 24 turns)"
  HUD.wait = function (m) {
    return T.build({ title: 'Wait', subtitle: '1 TURN', sections: [[{ text: 'Pass one turn.' }, { text: 'Rest until full: ≈ ' + m.rest + ' turns.', color: 'text-muted' }]],
      footer: ['SPACE OR CLICK: WAIT (1 TURN)', 'SHIFT+CLICK: REST UNTIL FULL (≈ ' + m.rest + ' TURNS)'] });
  };

  /* =================================================================== the GDD's examples and scenario A (T.models) */
  // Fresh copies per call (screens may tweak them): T.model('owlbear') / T.sample('owlbear', {shift: true}).
  // Numbers marked "illustrative" are not fixed by the GDD; everything else is §15.6's (or §8.11, §11.8-11.9).
  var A = function () { return BE.data.scenarios.A; };
  var MODELS = {
    /* --- creatures (scenario A: Warden L7, Armor 3, in Stonewatch Fells) --- */
    owlbear: function () {   // §15.6 verbatim, §15.9 A: Lv 7, 101 HP, Maul 9 against Armor 3 -> 8, 7 XP as granted
      return { kind: 'creature', name: 'Owlbear', art: 'owlbear', level: 7, heroLevel: A().level, rank: 'standard', disposition: 'passive', state: 'calm',
        distance: 3, hp: 101, maxHp: 101, attacks: [{ name: 'Maul', range: 'melee', dmg: 8, element: 'Slashing' }],
        passives: ['Enrage: at half health, +4 Attack for good'], resists: [], drops: 'Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%', xp: 7 };
    },
    owlbear_provoked: function () {
      return merge(MODELS.owlbear(), { state: 'provoked', distance: 1, hp: 64, hit: 8, hitWith: 'Maul' });
    },
    ogre_brute: function () {   // A: Hostile, Lv 8, Strong, ATK 9; 206 HP = round(hit(8) × k(8) × 2 × 1.2) (§6.10, §11); distance illustrative
      return { kind: 'creature', name: 'Ogre Brute', art: 'ogre_brute', level: 8, heroLevel: A().level, rank: 'strong', disposition: 'hostile', state: 'hunting',
        distance: 2, hp: 206, maxHp: 206, hit: 9, hitWith: 'Slam', attacks: [{ name: 'Slam', range: 'melee', dmg: 9, element: 'Slashing' }],
        passives: ['Enrage: at half health, +4 Attack for good'], resists: [], drops: 'Meat Ration 25% · gold 60% · gear 25%', xp: 14 };
    },
    skull_spider: function () {   // A: searching; level, HP and hits illustrative (L6 Standard ×0.8 = 48 HP)
      return { kind: 'creature', name: 'Skull Spider', art: 'skull_spider', level: 6, heroLevel: A().level, rank: 'standard', disposition: 'hostile', state: 'searching',
        distance: 6, hp: 31, maxHp: 48,
        attacks: [{ name: 'Venom Fang', range: 'melee', dmg: 4, element: 'Slashing', extra: 'Poisoned ×1' },
          { name: 'Throw Net', range: 'range 4', effect: 'Slowed ×2', ready: 2 }, { name: 'Venom Spit', range: 'range 4', dmg: 7, element: 'Poison', extra: 'Poisoned ×1' }],
        resists: ['Poison 30%'], drops: 'Potion of Curing 5% · gold 60% · gear 8%', xp: 6 };
    },
    illuminated_owlbear: function () {   // §11.9's example: L10, 215 HP, Maul 15.7 Holy (no Armor cut: not physical), 12 XP
      return { kind: 'creature', name: 'Illuminated Owlbear', art: 'owlbear', level: 10, heroLevel: A().level, rank: 'standard', disposition: 'hostile', state: 'hunting',
        distance: 4, hp: 215, maxHp: 215, illuminated: true, hit: 16, hitWith: 'Maul', attacks: [{ name: 'Maul', range: 'melee', dmg: 16, element: 'Holy' }],
        passives: ['Enrage: at half health, +4 Attack for good'], resists: ['Holy 50%'], drops: 'Raw Meat 90% · Honeycomb 15% · Radiant Shard 50% · gold 60% · gear 8%', xp: 12, hunt: 'gleaming' };
    },
    champion_ogre: function () {   // §11.8's example: Grishna the Thorned, R3 Ogre Brute L11, Thorny + Stoneskin, 606 HP, Slam 18.2 (+10% gap, −15% Armor -> 17)
      return { kind: 'creature', name: 'Grishna the Thorned', art: 'ogre_brute', level: 11, heroLevel: A().level, rank: 'strong', disposition: 'hostile', state: 'hunting',
        distance: 4, hp: 606, maxHp: 606, hit: 17, hitWith: 'Slam',
        champion: { powers: [{ name: 'Thorny', line: 'hurts an attacker beside it 3 for each hit that draws blood.' }, { name: 'Stoneskin', line: 'every hit it takes is 3 lower.' }] },
        attacks: [{ name: 'Slam', range: 'melee', dmg: 17, element: 'Slashing' }], passives: ['Enrage: at half health, +4 Attack for good'], resists: [],
        drops: 'Meat Ration 25% · gold 60% · an elite item', xp: 50 };
    },
    coin_goblin: function () {   // Timid, fleeing (§11.11); level and HP illustrative
      return { kind: 'creature', name: 'Coin Goblin', art: 'coin_goblin', level: 6, heroLevel: A().level, rank: 'minion', disposition: 'timid', state: 'fleeing',
        distance: 5, hp: 12, maxHp: 24, attacks: [{ name: 'Strike', range: 'melee', dmg: 4, element: 'Slashing' }], resists: [],
        drops: 'Coin Sack 100% · Bread or Cheese 40%', dropNote: 'Carries a Coin Sack.' };
    },
    stag_cornered: function () {   // Skittish, cornered: §11.11's line; level and HP illustrative
      return { kind: 'creature', name: 'Stag', art: 'stag', level: 6, heroLevel: A().level, rank: 'minion', disposition: 'skittish', state: 'cornered',
        distance: 1, hp: 29, maxHp: 29, hit: '3-8', attacks: [{ name: 'Horn Charge', range: 'melee', dmg: 5, element: 'Slashing' }], resists: [], drops: 'Raw Meat 95% ×2' };
    },
    stag_calm: function () {   // calm Skittish: "Flees if you come within 4 cells."
      return merge(MODELS.stag_cornered(), { state: 'calm', distance: 7 });
    },
    red_wizard_unaware: function () {   // Hostile unaware, aggro 8 (§11 Table B); L8 sample: 60 HP, Burst 10.5, Bolt 7.9 (fire: no Armor cut)
      return { kind: 'creature', name: 'Red Wizard', art: 'red_wizard', level: 8, heroLevel: A().level, rank: 'standard', disposition: 'hostile', state: 'unaware',
        distance: 9, hp: 60, maxHp: 60, aggro: 8,
        attacks: [{ name: 'Strike', range: 'melee', dmg: 4, element: 'Slashing' }, { name: 'Flame Burst', range: '3×3 at range 5', dmg: 11, element: 'Fire', ready: 'winds up 1 turn' },
          { name: 'Flame Bolt', range: 'range 6', dmg: 8, element: 'Fire' }],
        resists: ['Fire 30%'], drops: 'Mana/Energy Tonic 15% · Scroll of Magic Mapping 5% · gold 60% · gear 8%' };
    },
    shadow_wraith_evading: function () {   // Evading (§11.3); numbers illustrative
      return { kind: 'creature', name: 'Shadow Wraith', art: 'shadow_wraith', level: 8, heroLevel: A().level, rank: 'standard', disposition: 'hostile', state: 'evading',
        distance: 8, hp: 52, maxHp: 86, attacks: [{ name: 'Draining Touch', range: 'melee', dmg: 10, element: 'Shadow', extra: 'heals it half' }],
        resists: ['Poison 100%', 'Shadow 80%', 'Holy −50%'], drops: 'Mana/Energy Tonic 10% · gold 60% · gear 8%' };
    },
    /* --- bosses --- */
    glacius: function () {   // §15.6 verbatim: stage 5, against an L13 hero without Cold resistance
      return { kind: 'boss', name: 'Glacius, the Rimeback', art: 'glacius', hunt: 'glacius', level: 15, heroLevel: 13, state: 'hunting', distance: 3,
        hp: 484, maxHp: 484, huntLines: ['Warded: immune while 2 Frost Obelisks stand.', 'Lair Intel 3/3 · Hardened Scales: Guard 7 (stage 5).'],
        hit: 36, hitWith: 'Frost Breath', attacks: [{ name: 'Frost Breath', range: 'cone 3', dmg: 36, element: 'Cold', extra: 'Chilled ×2', ready: 'winding up' }],
        passives: ['Cold Presence: within 3 cells you gain Chilled ×1 each turn; 3 Cold if adjacent.'], resists: ['Cold 100%', 'Fire −30%'], clickNote: 'WARDED' };
    },
    glacius_a: function () {   // scenario A's boss fight (the HUD's boss variant, screens 5 and 7: stage 3, 2 cells, Warden L7 with
      // Chilled 3): gap 8 → ×1.4 (§7.7 cap), Chilled 3 → −15 % Cold res (×1.15): Frost Breath 36.0 → 58, Glacial Grip 19.4 → 31
      return merge(MODELS.glacius(), { heroLevel: A().level, distance: 2,
        huntLines: ['Warded: immune while 2 Frost Obelisks stand.', 'Lair Intel 3/3 · Hardened Scales: Guard 5 (stage 3).'],
        hit: 58, attacks: [{ name: 'Frost Breath', range: 'cone 3', dmg: 58, element: 'Cold', extra: 'Chilled ×2', ready: 'winding up' }, { name: 'Glacial Grip', range: 'range 2-5', dmg: 31, element: 'Cold', extra: 'Chilled ×3', ready: 1 }] });
    },
    pyraxis_asleep: function () {   // §15.6 / §12.9: a sleeping Pyraxis is Passive and unprovoked; the ASLEEP line replaces the threat line
      return { kind: 'boss', name: 'Pyraxis, the Hoard Tyrant', art: 'pyraxis', hunt: 'pyraxis', level: 15, heroLevel: 10, state: 'asleep', disposition: 'passive',
        hp: 1286, maxHp: 1286,
        asleepLine: 'ASLEEP: wakes if hit, if a hoard chest opens within 6 cells, or at stage 5. Greed 8 and 16 send it on raids; Greed 24 brings it for good. Greed 11: next raid at 16.',
        attacks: [{ name: 'Talon Rake', range: 'melee', dmg: 28, element: 'Slashing' }, { name: 'Flame Breath', range: 'cone 3', dmg: 47, element: 'Fire', extra: 'Burn ×2' }],
        resists: ['Fire 100%', 'Cold −30%'] };
    },
    /* --- structures --- */
    frost_obelisk: function () {   // §15.6 verbatim; A: 1/3 destroyed; Lv 13 against the L7 Warden (gap +6: hard)
      return { kind: 'structure', name: 'Frost Obelisk', art: 'frost_obelisk', hunt: 'glacius', level: 13, heroLevel: A().level, hp: 573, maxHp: 573,
        shield: 'Shields Glacius while it stands (1/3 destroyed).', aura: 'Aura: Chilled ×1 within 2 cells each turn.',
        guards: 'Guarded by 2 Frost Owlbears: striking it provokes them.', xp: 19 };
    },
    frost_obelisk_rubble: function () { return { kind: 'rubble', name: 'Frost Obelisk', turn: 520, hunt: 'glacius' }; },   // §15.6's turn (later than A's 412)
    /* --- items (scenario A's Warden: Attack 11, STR 12, DEX 7 (5 under Chilled 2), VIT 13, Max HP 108, Armor 3) --- */
    keen_short_bow: function () {   // §15.6 verbatim: BAG, IF EQUIPPED (DEX 5 » 13 under A's Chilled 2), Shift compares with the kit Sword
      return { kind: 'item', name: 'Keen Short Bow', rarity: 'rare', type: 'Short Bow', slot: 'Right hand', itemLevel: 7, art: 'short_bow',
        stats: [{ stat: 'attack', text: '+10 Attack' }, { stat: 'dexterity', text: '+3 Dexterity' }], weapon: 'Dexterity weapon · grade A',
        basic: { name: 'Shoot', range: 'range 5', detail: '5 Slashing · crit 5%' },
        properties: [{ name: 'Keen', text: '+2 Attack, +2 Dexterity', stat: 'attack' }, { name: 'of the Fox', text: '+3 Dexterity', stat: 'dexterity' }],
        ifEquipped: [{ stat: 'attack', label: 'Attack', before: 11, after: 20 }, { stat: 'dexterity', label: 'Dexterity', before: 5, after: 13 },
          { stat: 'max_health', label: 'Max Health', before: 108, after: 104 }, { stat: 'armor', label: 'Armor', before: 3, after: 2 },
          { label: 'Basic attack', from: 'Sword Strike', to: 'Shoot' },
          { label: 'Basic hit', before: 25, after: 41, formula: '(6 + 11) × 1.48 » (5 + 20) × 1.65' }],
        requires: 5, heroLevel: A().level, context: 'bag', compareTo: T.kitItem('sword'), compareSlot: 'Right hand' };
    },
    kit_sword: function () { return merge(T.kitItem('sword'), { kind: 'item', context: 'equipped' }); },
    trader_sword: function () {   // §13.6's worked example: a Common Sword of value 24, IL 5, jitter 104% -> 31 g; Attack round(7 × 1.0) = 7
      return { kind: 'item', name: 'Sword', rarity: 'common', type: 'Sword', slot: 'Right hand', itemLevel: 5, art: 'sword',
        stats: [{ stat: 'attack', text: '+7 Attack' }], weapon: 'Strength weapon · grade B', basic: { name: 'Sword Strike', range: 'melee', detail: '6 Slashing · crit 5%' },
        ifEquipped: [{ stat: 'attack', label: 'Attack', before: 11, after: 15 }, { label: 'Basic hit', before: 25, after: 31, formula: '(6 + 11) × 1.48 » (6 + 15) × 1.48' }],
        requires: 3, heroLevel: A().level, context: 'trade', price: 31, carry: A().gold, compareTo: T.kitItem('sword'), compareSlot: 'Right hand' };
    },
    trader_mace_unaffordable: function () {   // a Rare IL 7 ware: value 285, ×125% (jitter 100) = 356 g > 137
      return merge(MODELS.sharp_mace(), { context: 'trade', price: 356, carry: A().gold, alsoHere: null });
    },
    bag_sword_sell: function () {   // the same Common Sword in the bag at an open stall: floor(24 × 40%) = 9
      return merge(MODELS.trader_sword(), { context: 'sell', price: null, carry: null, sells: 9 });
    },
    buyback_sword: function () { return merge(MODELS.trader_sword(), { context: 'buyback', price: null, carry: null, buyback: 9, ifEquipped: null, compareTo: null }); },
    sharp_mace: function () {   // a Rare Mace of item level 7 (an L7 creature's drop): Attack round(9 × 1.10) = 10, Sharp T3 +2, of the Bear T3 STR +3
      return { kind: 'item', name: 'Sharp Mace of the Bear', rarity: 'rare', type: 'Mace', slot: 'Right hand', itemLevel: 7, art: 'mace',
        stats: [{ stat: 'attack', text: '+10 Attack' }], weapon: 'Strength weapon · grade B', basic: { name: 'Smash', range: 'melee', detail: '8 Slashing · crit 0%' },
        properties: [{ name: 'Sharp', text: '+2 Attack', stat: 'attack' }, { name: 'of the Bear', text: '+3 Strength', stat: 'strength' }],
        // A's Warden: STR 12 + 3 also gives +3 Max Health (§6.1: 108 » 111)
        ifEquipped: [{ stat: 'attack', label: 'Attack', before: 11, after: 20 }, { stat: 'strength', label: 'Strength', before: 12, after: 15 },
          { stat: 'max_health', label: 'Max Health', before: 108, after: 111 },
          { label: 'Basic attack', from: 'Sword Strike', to: 'Smash' }, { label: 'Basic hit', before: 25, after: 45, formula: '(6 + 11) × 1.48 » (8 + 20) × 1.60' }],
        requires: 5, heroLevel: A().level, context: 'bag', compareTo: T.kitItem('sword'), compareSlot: 'Right hand' };
    },
    pile_rare: function () {   // §15.9 screen 13: a Rare pile with ALSO HERE and the comparison (3 steps away)
      return merge(MODELS.sharp_mace(), { context: 'pile', steps: 3,
        alsoHere: [{ text: 'Frostproof Boots · item level 7', rarity: 'uncommon' }, { text: 'Raw Meat ×2', rarity: 'common' }, { text: 'Gold ×9', rarity: 'gold' }] });
    },
    frostward_aegis: function () {   // §9.8 at IL 13: Max HP round(4 × 1.25 × 18/6) = 15, Armor 2, Attack +3; 3 T5 affixes; requires 11 (A: you are 7)
      return { kind: 'item', name: 'Frostward Aegis', rarity: 'legendary', type: 'Round Shield', slot: 'Left hand', itemLevel: 13, art: 'round_shield',
        stats: [{ stat: 'attack', text: '+3 Attack' }, { stat: 'max_health', text: '+15 Max Health' }, { stat: 'armor', text: '+2 Armor' }],
        properties: [{ name: 'Sturdy', text: '+5 Max Health', stat: 'max_health' }, { name: 'Guarding', text: '+3 Armor', stat: 'armor' }, { name: 'of the Ox', text: '+5 Vitality', stat: 'vitality' }],
        legendary: ['Cold resistance +40%.', 'Guard 2: every hit you take is 2 lower.', 'Rime: an adjacent attacker whose basic hit hurts you takes 3 damage back and gains Chilled ×2.'],
        requires: 11, heroLevel: A().level, context: 'sell', sells: 1102, compareTo: T.kitItem('round_shield'), compareSlot: 'Left hand' };
    },
    /* --- consumables and food --- */
    raw_meat: function () {   // §15.6 verbatim: 15% of the Warden's 108 = 16.2 -> 16
      return { kind: 'food', name: 'Raw Meat', art: 'raw_meat', count: 3, stack: 9, heal: 15, amount: 16, context: 'bag' };
    },
    bread_hotbar: function () {   // A: hotbar 8, Bread ×2: 10% of 108 = 10.8 -> 11
      return { kind: 'food', name: 'Bread', art: 'bread', count: 2, stack: 9, heal: 10, amount: 11, context: 'hotbar', key: 8 };
    },
    health_potion: function () {   // §15.6: "Drink: heals 30% of Max HP (32)." (30% of 108 = 32.4); A: hotbar 9, ×3
      return { kind: 'consumable', name: 'Health Potion', art: 'health_potion', count: 3, stack: 5, use: 'Drink: heals 30% of Max HP (32).', context: 'hotbar', key: 9 };
    },
    health_potion_full: function () { return merge(MODELS.health_potion(), { context: 'bag', refusal: 'Already at full health.' }); },
    scroll_of_recall: function () {   // A: the Ogre Brute is hunting you, so it is refused (§9.9)
      return { kind: 'consumable', name: 'Scroll of Recall', art: 'scroll_of_recall', kindWord: 'scroll', count: 1, stack: 5, verb: 'READ',
        use: 'Read: teleports you to the Hunter\'s Camp or a fountain that is not scorched, picked on the World Map.', refusal: 'You can\'t focus with enemies watching.', context: 'bag' };
    },
    /* --- abilities (A's Warden L7: basic hit 25.2 = (6 + 11) × 1.48; crit = the ability's own + DEX 5 (7, Chilled 2), §7.5) --- */
    shield_bash: function () {
      return { kind: 'ability', id: 'shield_bash', name: 'Shield Bash', titleColor: 'el-slashing', school: 'martial', band: 'Standard', shape: 'melee', level: 1, heroLevel: A().level,
        effects: [{ text: '25 Slashing to one adjacent enemy.', el: 'slashing' }, { text: 'Applies Stunned ×1: it skips its next turn.', color: 'cond-stunned' },
          { text: 'Boss-rank enemies are immune ("Unaffected").', color: 'text-muted' }],
        scales: 'Weapon strike ×1.0 (Sword Strike 25)', crit: 'Crit 10%: 50.', formula: '(6 + 11) × 1.48 × 1.0 = 25.2 · crit 5% + 5% DEX',
        cost: '2 Energy · cooldown 2 turns · range 1', state: 'ready', footer: ['1: CAST', 'CTRL+1: BIND'] };
    },
    charge: function () {   // A: slot 2, READY IN 2 (§15.9 screen 6); crit 10% + DEX 5 = 15% (§7.5)
      return { kind: 'ability', id: 'charge', name: 'Charge', titleColor: 'el-slashing', school: 'martial', band: 'Standard', shape: 'dash', level: 5, heroLevel: A().level,
        effects: [{ text: 'Dash up to 4 cells, then 38 Slashing to the enemy you reach.', el: 'slashing' }],
        scales: 'Weapon strike ×1.5 (Sword Strike 25)', crit: 'Crit 15%: 75.', formula: '(6 + 11) × 1.48 × 1.5 = 37.7 · crit 10% + 5% DEX',
        cost: '3 Energy · cooldown 4 turns · range 1-4 · needs line of sight', state: 'Cooldown: 2 turns left.', footer: ['2: CAST', 'CTRL+2: BIND'] };
    },
    cleave_locked: function () {
      return { kind: 'ability', id: 'cleave', name: 'Cleave', titleColor: 'el-slashing', school: 'martial', band: 'Standard', shape: 'all adjacent', level: 11, heroLevel: A().level,
        effects: [{ text: '20 Slashing to every adjacent enemy.', el: 'slashing' }], scales: 'Weapon strike ×0.8 (Sword Strike 25)', crit: 'Crit 10%: 40.',
        cost: '3 Energy · cooldown 3 turns · range self', area: 'Hits every creature in reach; passive creatures will fight back.' };
    },
    fireball: function () {   // §8.11's example, verbatim numbers
      return { kind: 'ability', id: 'fireball', name: 'Fireball', titleColor: 'el-fire', school: 'fire', band: 'Standard', shape: '3×3 blast', level: 4,
        effects: [{ text: '39 Fire to each enemy in a 3×3 area.', el: 'fire' }, { text: 'Applies Burn ×2 (+1 Kindling).', color: 'cond-burn' }],
        scales: 'Scales with Intelligence (+140%) · Spell Power +15', crit: 'Crit 15%: 77.', formula: '(8 + 15 SP) × 2.40 × 70% area = 38.6',
        cost: '5 Mana · cooldown 2 turns · range 6 · needs line of sight', area: 'Hits every creature in the area; passive creatures will fight back.',
        state: 'Not enough mana: 3 of 5 (+1 in 4 turns).', description: 'A ball of fire that bursts where it lands.', footer: ['2: CAST', 'CTRL+2: BIND'] };
    },
    second_wind_locked: function () {   // §8.11's passive example; A's L7 Warden: locked (LEVEL 8)
      return { kind: 'ability', id: 'second_wind', name: 'Second Wind', passive: true, character: 'Warden', level: 8, heroLevel: A().level,
        effects: [{ text: 'The first hit that would kill you leaves you at 1 HP; until the round ends you cannot drop below 1 HP.' }, { text: 'Recharges when you drink from a fountain.', color: 'text-muted' }] };
    },
    second_wind_ready: function () { return merge(MODELS.second_wind_locked(), { heroLevel: 8, state: 'ready' }); },
    bloodthirst: function () {
      return { kind: 'ability', id: 'bloodthirst', name: 'Bloodthirst', passive: true, character: 'Warden', level: 3, heroLevel: A().level,
        effects: [{ text: 'Each basic hit that removes HP heals you 15% of the HP it removed (at least 1).', color: 'heal' }, { text: 'Abilities, damage-over-time and reactions do not count.', color: 'text-muted' }] };
    },
    /* --- conditions, stats --- */
    chilled: function () {   // §15.6 verbatim
      return { kind: 'condition', name: 'Chilled', value: 3, id: 'chilled', subtitle: '3 STACKS · LOSES 1 PER TURN · MAX 5',
        lines: [{ parts: [{ text: '−3 Dexterity', stat: 'dexterity', color: 'danger' }, DOT, { text: '−15% Cold resistance.', el: 'cold', color: 'danger' }] }],
        source: 'Glacius\'s Cold Presence.' };
    },
    chilled_a: function () {   // scenario A's chip: CHILLED 2 (its source illustrative)
      return merge(MODELS.chilled(), { value: 2, subtitle: '2 STACKS · LOSES 1 PER TURN · MAX 5',
        lines: [{ parts: [{ text: '−2 Dexterity', stat: 'dexterity', color: 'danger' }, DOT, { text: '−10% Cold resistance.', el: 'cold', color: 'danger' }] }],
        source: 'a Frost Obelisk\'s Rime Field.' });
    },
    nourished: function () {   // §15.6 verbatim
      return { kind: 'condition', name: 'Nourished', id: 'nourished', subtitle: '4 TURNS LEFT',
        lines: [{ text: 'Heals 13 more HP over 4 turns.', color: 'heal' }, { text: 'Eating again adds to it and restarts 5 turns.', color: 'text-muted' }] };
    },
    second_wind_chip: function () {
      return { kind: 'condition', name: 'Second Wind', id: 'second-wind', subtitle: 'READY', lines: [{ text: 'Ready: the first hit that would kill you leaves you at 1 HP. Recharges at fountains.' }] };
    },
    armor_stat: function () {   // §15.6 verbatim (DD breakdown)
      return { kind: 'stat', name: 'Armor', value: 3, stat: 'armor', breakdown: '1 from Round Shield + 2 from Scale Mail = 3',
        rule: 'Each point cuts physical hits by 5%, up to 50%.', now: 'Now: −15% physical damage.' };
    },
    /* --- POIs (§15.6 table) --- */
    trader: function () { return { kind: 'trader', name: 'Marta', her: 'her', region: 'Fernhollow Wood', restockStage: 3 }; },
    trader_far: function () { return merge(MODELS.trader(), { steps: 12 }); },
    quest_giver: function () {
      return { kind: 'questGiver', name: 'Huntmaster Kessa', status: 'offer', quest: 'Thin the Owlbears', task: 'kill 3 Owlbears.', progress: '2/3',
        reward: { xp: 34, gold: 48, item: 'a Rare or better item' } };
    },
    quest_giver_ready: function () { return merge(MODELS.quest_giver(), { status: 'ready' }); },   // A: "? Return to Huntmaster Kessa"
    fountain_ready: function () { return { kind: 'fountain', name: 'Elmbrook Spring', state: 'ready', resource: 'Energy' }; },
    fountain_cooling: function () { return merge(MODELS.fountain_ready(), { state: 'cooling', turns: 87 }); },
    fountain_scorched: function () { return merge(MODELS.fountain_ready(), { state: 'scorched' }); },
    clue_site: function () { return { kind: 'clueSite', name: 'Open Grave', boss: 'morvath', xp: 6 }; },   // §15.6 (an R2 site, XP as granted)
    clue_site_inspected: function () { return merge(MODELS.clue_site(), { inspected: true }); },
    clue_site_a: function () { return { kind: 'clueSite', name: 'Shattered Ice Totem', boss: 'glacius', xp: 6 }; },   // Glacius's R2 site
    campfire: function () { return { kind: 'campfire' }; },
    chest: function () { return { kind: 'chest', xp: 7 }; },
    chest_far: function () { return { kind: 'chest', xp: 7, steps: 6 }; },
    big_chest: function () { return { kind: 'chest', big: true, rolls: 2, xp: 29 }; },
    /* --- quests --- */
    quest_owlbears: function () {   // §15.6 sample (in progress)
      return { kind: 'quest', title: 'Thin the Owlbears', giver: 'Huntmaster Kessa', region: 'Fernhollow Wood', progress: { label: 'Owlbears slain', n: 2, of: 3 },
        hint: 'Owlbears roam the woods south of the camp.' /* §13.3's in-progress hint */, reward: { xp: 34, gold: 48, item: 'a Rare or better item' } };
    },
    quest_owlbears_ready: function () {   // A: READY
      return merge(MODELS.quest_owlbears(), { progress: { label: 'Owlbears slain', n: 3, of: 3 }, hint: null, ready: { giver: 'Huntmaster Kessa', steps: 14 } });
    },
    quest_ore: function () {   // A: "Iron Ore 2/4" (Old Miner Bram, Stonewatch Fells; R2 rewards §13.3)
      return { kind: 'quest', title: 'Ore for the Forge', giver: 'Old Miner Bram', region: 'Stonewatch Fells', progress: { label: 'Iron Ore', n: 2, of: 4 },
        hint: 'Troglodyte Miners carry it (50%); Miner Brutes always do.', reward: { xp: 43, gold: 60, item: 'choose 1 of 3' } };
    },
    quest_clue: function () {   // a clue quest (Proof of the Shadow, R3: §13.4's example rewards), Glacius's relic
      return { kind: 'quest', title: 'Proof of the Shadow', giver: 'Priestess Ilse', region: 'Harrowgate Heights', progress: { label: 'Rime Shards', n: 1, of: 3 },
        hint: 'Hostile creatures in R2 or deeper may carry one (35%).', reward: { xp: 53, gold: 72, item: 'choose 1 of 3', intel: true }, hunt: 'glacius' };
    },
    /* --- HUD (scenario A) --- */
    hud_corruption: function () {
      return { kind: 'corruption', turn: 412, max: 1200, stage: 3, left: 788, next: 'Stage 4 in 188 turns: Glacius\'s scales harden (Guard 6).', hunt: 'glacius' };
    },
    hud_boss_tracker: function () {
      return { kind: 'bossTracker', name: 'Glacius, the Rimeback', subtitle: 'BOSS · FROZEN WASTES · STANDARD HUNT', hunt: 'glacius',
        gate: 'Warded: immune while 2 Frost Obelisks stand.', intel: 'Lair Intel 2/3: its obelisks are circled on your map.',
        next: 'Next: search the circles. Intel 3 marks the lair.', stage: 'Hardened Scales: Guard 5 (stage 3).' };
    },
    hud_hp: function () { return { kind: 'hp', hp: 71, max: 108, threats: [{ name: 'Ogre Brute', dmg: 9 }] }; },
    hud_xp: function () { return { kind: 'xp', level: 7, xp: 45, next: 75 }; },
    hud_wait: function () { return { kind: 'wait', rest: 24 }; }
  };
  T.MODELS = MODELS;
  T.modelIds = Object.keys(MODELS);
  T.model = function (id, extra) { var f = MODELS[id]; if (!f) { BE.warn('tips: no model ' + id); return null; } return merge(f(), extra); };
  // build any model by its kind
  var BY_KIND = {
    creature: function (m) { return T.creature(m); }, boss: function (m) { return T.boss(m); }, structure: function (m) { return T.structure(m); },
    rubble: function (m) { return T.rubble(m); }, item: function (m) { return m.shift && m.compareTo ? T.itemPair(m) : T.item(m); },
    consumable: function (m) { return T.consumable(m); }, food: function (m) { return T.food(m); }, ability: function (m) { return T.ability(m); },
    condition: function (m) { return T.condition(m); }, stat: function (m) { return T.stat(m); }, trader: function (m) { return T.trader(m); },
    questGiver: function (m) { return T.questGiver(m); }, fountain: function (m) { return T.fountain(m); }, clueSite: function (m) { return T.clueSite(m); },
    campfire: function (m) { return T.campfire(m); }, chest: function (m) { return T.chest(m); }, quest: function (m) { return T.quest(m); },
    corruption: function (m) { return HUD.corruption(m); }, bossTracker: function (m) { return HUD.bossTracker(m); }, hp: function (m) { return HUD.hp(m); },
    xp: function (m) { return HUD.xp(m); }, wait: function (m) { return HUD.wait(m); }
  };
  T.fromModel = function (m) { var f = m && BY_KIND[m.kind]; if (!f) { BE.warn('tips: unknown kind ' + (m && m.kind)); return null; } return f(m); };
  // T.sample('owlbear') -> the tooltip element; T.sample('keen_short_bow', {shift: true}) -> {main, compare}
  T.sample = function (id, extra) { var m = T.model(id, extra); return m ? T.fromModel(m) : null; };
})();
