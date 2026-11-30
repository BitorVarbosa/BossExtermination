/* =====================================================================================================================
   Boss Extermination mockups: UI components on DD's Torchlit Stone skin (css/skin.css).
   Every function returns a DOM element (some also attach el.rig: the hover spring rig, see motion.js BE.hover).
   Sizes are DD's (UI_DESIGN 9.7): buttons 21 tall, chips 13, bars 224 x 15 / 13, slots 36 / 40, title bar 16,
   tab bar 20. Position with BE.at(el, x, y, w, h). States: pass {state: 'hover' | 'focus' | 'pressed' | 'disabled' |
   'selected'} to force a look for a screenshot (the spring settles there in ?static=1).
   SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h;
  var U = BE.ui = {};

  function applyState(el, state) {
    if (!state) return el;
    String(state).split(/\s+/).forEach(function (c) { if (c && c !== 'normal') el.classList.add(c); });
    if (/disabled/.test(state)) el.disabled = true;
    return el;
  }
  function addRig(el, rig, state, side) { el.rig = rig; if (state && /hover|focus|pressed/.test(state)) rig.show(state, side); return el; }

  /* ------------------------------------------------------------------ text, glyphs, icons */
  // BE.ui.text('MutedLabel', 'Turn 412') -> span; any DD label class or t-* token
  U.text = function (cls, text, opts) { var el = h('span.' + cls.split(/\s+/).join('.'), { text: text }); if (opts && opts.style) h(el, opts); return el; };
  // UiGlyphs (8 x 8, 11 x 11 for boxes): BE.ui.glyph('coin', 'var(--gold)')
  U.glyph = function (name, color, opts) {
    var el = h('span.glyph.g-' + name + (/^(checkbox|radio)/.test(name) ? '.box' : ''));
    if (color) el.style.color = color;
    if (opts && opts.x2) el.classList.add('x2');
    return el;
  };
  // DD stat icons (14 px): BE.ui.statIcon('armour')
  U.statIcon = function (name) { return h('img.stat-icon', { src: 'assets/skin/stats/' + name + '.png', alt: '', draggable: 'false' }); };
  // a pixel diamond row for Lair Intel (§15.2: 3 diamonds), drawn in code: BE.ui.intelPips(2, 3)
  var pipCache = {};
  function pipURL(color, filled) {
    var key = color + filled;
    if (pipCache[key]) return pipCache[key];
    var c = document.createElement('canvas'); c.width = 7; c.height = 7;
    var g = c.getContext('2d');
    var rows = [[3, 3], [2, 4], [1, 5], [0, 6], [1, 5], [2, 4], [3, 3]];
    rows.forEach(function (r, y) {
      for (var x = r[0]; x <= r[1]; x++) {
        var edge = x === r[0] || x === r[1];
        g.fillStyle = edge ? '#07060A' : (filled ? color : '#24202A');
        if (edge && !filled) g.fillStyle = color;
        g.fillRect(x, y, 1, 1);
      }
    });
    if (filled) { g.fillStyle = 'rgba(255,255,255,0.45)'; g.fillRect(3, 1, 1, 1); g.fillRect(2, 2, 1, 1); }
    pipCache[key] = c.toDataURL();
    return pipCache[key];
  }
  U.intelPips = function (n, max, color) {
    var col = color || getComputedStyle(document.documentElement).getPropertyValue('--boss-glacius').trim() || '#8FE6FF';
    var row = h('span.intel-pips');
    for (var i = 0; i < (max || 3); i++) row.appendChild(h('img.pip', { src: pipURL(col, i < n), alt: '' }));
    return row;
  };
  // DD's busy spinner (UiSpinner): three 2 x 2 squares lit in turn every 0.15 s (text_muted lit, border unlit)
  U.spinner = function () {
    var el = h('span.be-spinner', h('i'), h('i'), h('i'));
    var dots = el.children;
    BE.idle(function (t) {
      var step = Math.floor(t / 0.15) % 3;
      for (var i = 0; i < 3; i++) dots[i].classList.toggle('lit', i === step);
    }, el);
    return el;
  };
  // a fake pointer for screenshots of hover states: BE.ui.cursor('hand', x, y) (x, y = the hotspot, stage px)
  var HOT = { arrow: [0, 0], arrow_pressed: [0, 0], hand: [5, 0], move: [8, 14], attack: [2, 2], attack_kill: [2, 2], interact: [6, 1], look: [6, 6], text: [4, 8] };
  U.cursor = function (kind, x, y) {
    var hs = HOT[kind] || [8, 8];
    return BE.at(h('img.be-fake-cursor', { src: 'assets/skin/cursors/x1/' + kind + '.png', alt: '' }), x - hs[0], y - hs[1], 16, 16);
  };

  /* ------------------------------------------------------------------ chips, badges, key caps */
  var CHIP = {
    keycap: 'KeyCap', 'keycap-accent': 'KeyCapAccent', 'keycap-dim': 'KeyCapDim', threat: 'ThreatChip', 'threat-muted': 'ThreatChipMuted',
    lethal: 'LethalChip', 'lethal-crit': 'LethalChipCrit', boss: 'BossBadge', count: 'CountBadge', danger: 'DangerBadge', new: 'BadgeNew',
    done: 'BadgeDone', random: 'BadgeRandom', sold: 'BadgeSold', epic: 'BadgeEpic', summoned: 'BadgeSummoned', practice: 'BadgePractice',
    champion: 'BadgeChampion', quiet: 'BadgeQuiet', daily: 'BadgeDaily', hint: 'HintChip'
  };
  // BE.ui.chip('ATK 9', {kind: 'threat'}) · {kind: 'condition', id: 'chilled'} · {kind: 'hunt'} (WARDED, gate chips) ·
  // {kind: 'disposition', disp: 'passive'} · {kind: 'level', tone: 'even'|'easy'|'hard'|'deadly'|'trivial'|'unknown'}
  U.chip = function (text, opts) {
    opts = opts || {};
    var kind = opts.kind || 'keycap', el;
    if (kind === 'condition' || kind === 'hunt' || kind === 'disposition' || kind === 'tint') {
      el = h('span.ConditionChip', h('span', { text: text }));
      if (kind === 'condition' && opts.id) el.classList.add(opts.id);
      if (kind === 'hunt') el.classList.add('hunt');
      if (kind === 'disposition') { el.classList.add('DispositionChip'); el.classList.add(opts.disp || 'hostile'); }
      if (opts.color) el.style.setProperty('--tint', opts.color);
    } else if (kind === 'level') {
      var tones = { even: 'LevelBadge', trivial: 'LevelBadgeTrivial', easy: 'LevelBadgeEasy', hard: 'LevelBadgeHard', deadly: 'LevelBadgeDeadly', unknown: 'LevelBadgeUnknown' };
      el = h('span.' + (tones[opts.tone || 'even'] || 'LevelBadge'), { text: text });
    } else {
      el = h('span.' + (CHIP[kind] || kind), { text: text });
    }
    if (opts.dim) el.style.opacity = 0.6;
    return el;
  };
  U.keycap = function (text, variant) { return U.chip(text, { kind: variant ? 'keycap-' + variant : 'keycap' }); };

  /* ------------------------------------------------------------------ buttons */
  // BE.ui.button('Begin Hunt', {kind: 'primary'|'action'|'danger'|'hold'|'feature'|'menu'|'command'|'stepper'|'icon',
  //   state, chip: '1 TURN', key: 'I' (command), glyph: 'plus', icon: Node (menu well), progress: 0..1 (hold), w,
  //   onClick, spring: true|false})
  U.button = function (label, opts) {
    opts = opts || {};
    var kind = opts.kind || 'action', el;
    var cls = { action: 'ActionButton', primary: 'PrimaryButton', danger: 'DangerButton', hold: 'HoldButton', feature: 'FeatureChip',
      menu: 'MainMenuButton', command: 'CommandButton', stepper: 'StepperButton', icon: 'IconButtonSmall', option: 'PixelOptionButton' }[kind] || kind;
    el = h('button.' + cls, { type: 'button' });
    if (kind === 'menu') {
      el.appendChild(h('span.well', opts.icon || null));
      el.appendChild(h('span.label', { text: label }));
    } else if (kind === 'command') {
      el.appendChild(h('span.label', { text: label }));
      if (opts.key) el.appendChild(h('span.key', { text: opts.key }));
    } else if (kind === 'stepper' || kind === 'icon') {
      el.appendChild(U.glyph(opts.glyph || label || 'plus'));
    } else if (kind === 'hold') {
      el.appendChild(h('span.hold-fill'));
      el.style.setProperty('--hold', opts.progress || 0);
      el.appendChild(h('span.label', { text: label }));
    } else {
      el.appendChild(h('span.label', { text: label }));
      if (opts.chip) el.appendChild(h('span.btn-chip', { text: opts.chip }));
      if (kind === 'option') el.appendChild(U.glyph('tri_down'));
    }
    if (opts.w) el.style.width = opts.w + 'px';
    if (opts.onClick) el.addEventListener('click', opts.onClick);
    applyState(el, opts.state);
    if (opts.spring !== false) {
      var small = /^(command|stepper|icon|option)$/.test(kind);
      var rig = small ? BE.hover.small(el) : BE.hover.button(el, { tilt: opts.tilt !== false });
      addRig(el, rig, opts.state, opts.side);
    }
    return el;
  };
  // Hold-to-confirm (DD HoldButton, §15.8: 1.0 s): `progress` (0..1) draws a frozen fill for a screenshot; live, holding
  // the pointer or Enter fills it over opts.seconds (1.0) and calls opts.onConfirm; letting go empties it.
  U.holdButton = function (label, progress, opts) {
    opts = opts || {}; opts.kind = 'hold'; opts.progress = progress;
    var el = U.button(label, opts), secs = opts.seconds || 1.0, k = progress || 0, loop = null, holding = false;
    function set(v) { k = v; el.style.setProperty('--hold', v.toFixed(3)); }
    function start() {
      if (holding || el.disabled) return; holding = true;
      if (loop) loop.stop();
      loop = BE.loop(function (dt) {
        if (holding) { set(Math.min(1, k + dt / secs)); if (k >= 1) { holding = false; if (opts.onConfirm) opts.onConfirm(); return false; } }
        else { set(Math.max(0, k - dt / 0.25)); if (k <= 0) return false; }
      });
    }
    function stop() { if (!holding) return; holding = false; if (loop) loop.stop(); loop = BE.loop(function (dt) { set(Math.max(0, k - dt / 0.25)); return k > 0; }); }
    el.addEventListener('pointerdown', start);
    el.addEventListener('pointerup', stop); el.addEventListener('pointerleave', stop);
    // Enter holds; Space never confirms (§15.8)
    el.addEventListener('keydown', function (e) { if (!e.repeat && e.key === 'Enter') start(); });
    el.addEventListener('keyup', function (e) { if (e.key === 'Enter') stop(); });
    return el;
  };
  // the close button (12 x 12) with the UiGlyphs cross
  U.closeButton = function (opts) {
    opts = opts || {};
    var el = h('button.WindowCloseButton', { type: 'button' }, U.glyph('cross'));
    applyState(el, opts.state);
    addRig(el, BE.hover.small(el, { content: '.glyph' }), opts.state);
    return el;
  };
  // PixelCheckBox: BE.ui.toggle('Auto-assign attribute points', true, {state})
  U.toggle = function (label, on, opts) {
    opts = opts || {};
    var dis = opts.state && /disabled/.test(opts.state);
    var el = h('span.PixelCheckBox', U.glyph('checkbox_' + (on ? 'on' : 'off') + (dis ? '_disabled' : ''), on ? 'var(--accent)' : 'var(--border-hi)'), label != null ? h('span.label', { text: label }) : null);
    applyState(el, opts.state);
    addRig(el, BE.hover.small(el, { content: '.glyph' }), opts.state);
    el.setAttribute('tabindex', '0');
    return el;
  };
  // [-] value [+]
  U.stepper = function (value, opts) {
    opts = opts || {};
    return h('span.be-stepper', U.button('', { kind: 'stepper', glyph: 'minus', state: opts.minus }), h('span.t-body.value', { text: String(value) }), U.button('', { kind: 'stepper', glyph: 'plus', state: opts.plus }));
  };

  /* ------------------------------------------------------------------ panels, headers, separators */
  var PANEL = { window: 'WindowPanel', dialog: 'DialogPanel', dialogDanger: 'DialogPanelDanger', prompt: 'PromptPanel', card: 'CardPanel',
    inset: 'InsetPanel', tip: 'TipPanel', tipCompare: 'TipComparePanel', menu: 'MenuPanel', toast: 'ToastPanel', cast: 'CastPanel',
    target: 'TargetCard', banner: 'FloorBannerPanel', minimap: 'MinimapFrame', sidebar: 'SidebarPanel', hint: 'HintChip', stripe: 'StripeBox' };
  // BE.ui.panel('card', children, {x, y, w, h, cls})
  U.panel = function (kind, children, opts) {
    opts = opts || {};
    var el = h('div.' + (PANEL[kind] || kind) + (opts.cls ? '.' + opts.cls.split(/\s+/).join('.') : ''), null, children);
    if (opts.x != null || opts.y != null) BE.at(el, opts.x, opts.y, opts.w, opts.h);
    else { if (opts.w) el.style.width = opts.w + 'px'; if (opts.h) el.style.height = opts.h + 'px'; }
    return el;
  };
  U.sectionHeader = function (text) { return h('div.SectionHeader', { text: text }); };
  // the 7-px groove with its brass diamond: 'tip' | 'menu' | 'h'
  U.separator = function (kind) { return h('div.' + ({ tip: 'TipSeparator', menu: 'MenuSeparator', h: 'HSeparator' }[kind || 'tip'] || 'TipSeparator')); };
  U.scrim = function (alpha, opts) {
    opts = opts || {};
    var el = h('div.be-scrim', { data: { scrim: '' } });
    el.style.opacity = alpha != null ? alpha : 0.7;
    if (opts.rect) BE.at(el, opts.rect.x, opts.rect.y, opts.rect.w, opts.rect.h);
    return el;
  };

  /* ------------------------------------------------------------------ bars */
  // BE.ui.bar({kind: 'hp'|'mana'|'energy'|'xp'|'hunt'|'mini', value, max, text, w, low, ghost: oldValue, cost: n, threat: n, align})
  U.bar = function (o) {
    o = o || {};
    var kind = o.kind || 'hp', max = o.max || 1, v = Math.max(0, Math.min(1, (o.value != null ? o.value : max) / max));
    var el = h('div.bar.' + kind);
    if (kind === 'xp' || o.h13) el.classList.add('h13');
    if (kind === 'mini') el.classList.add('mini');
    if (o.low) el.classList.add('low');
    if (o.w) el.style.width = o.w + 'px';
    el.appendChild(h('div.back'));
    if (o.ghost != null && o.ghost > o.value) el.appendChild(h('div.ghost', { style: { '--v': Math.min(1, o.ghost / max) } }));
    var fill = h('div.fill', { style: { '--v': v } });
    if (v <= 0) fill.style.display = 'none';
    el.appendChild(fill);
    if (o.cost) el.appendChild(h('div.cost', { style: { '--from': Math.max(0, (o.value - o.cost) / max), '--w': Math.min(o.cost, o.value) / max } }));
    if (o.threat) el.appendChild(h('div.threat', { style: { '--from': Math.max(0, (o.value - o.threat) / max), '--w': Math.min(o.threat, o.value) / max } }));
    if (o.text != null && kind !== 'mini') el.appendChild(h('div.text' + (o.align ? '.' + o.align : ''), { text: o.text }));
    if (o.right != null) el.appendChild(h('div.text.right', { text: o.right }));
    return el;
  };
  // §15.2 H1: the corruption bar: fill = turns spent in `hunt`, 6 ticks at the stage ends, danger notches under the bar at
  // 75 % and 90 %; texts "CORRUPTION 412/1200" left, "STAGE 3/6" right; cost ghost to `ghostTo` (striped, "412 » 435").
  U.corruptionBar = function (o) {
    o = o || {};
    var max = o.maxTurns || 1200, turn = o.turn || 0, stages = o.stages || 6, w = o.w || 224;
    var el = U.bar({ kind: 'hunt', value: turn, max: max, w: w });
    el.classList.add('corruption');
    if (o.ghostTo) el.appendChild(h('div.cost', { style: { '--from': turn / max, '--w': (o.ghostTo - turn) / max } }));
    for (var i = 1; i <= stages; i++) {
      var x = Math.round(1 + (w - 2) * i / stages) - 1;
      el.appendChild(h('div.stage-tick' + (turn >= max * i / stages ? '.passed' : ''), { style: { left: x + 'px' } }));
    }
    [0.75, 0.9].forEach(function (k) { el.appendChild(h('div.notch', { style: { left: (Math.round(1 + (w - 2) * k) - 1) + 'px' } })); });
    var warn = turn >= 0.9 * max ? 'danger' : turn >= 0.75 * max ? 'warning' : '';
    var left = o.left || ('CORRUPTION ' + (o.ghostTo ? turn + ' » ' + o.ghostTo : turn + '/' + max));
    el.appendChild(h('div.text.left.corr-text' + (warn ? '.' + warn : ''), { text: left }));
    el.appendChild(h('div.text.right.corr-text' + (warn ? '.' + warn : ''), { text: o.right || ('STAGE ' + (o.stage || BE.data.stageOf(turn, max > 1200)) + '/' + stages) }));
    return el;
  };
  // the regeneration strip (224 x 2): lit segments
  U.regenStrip = function (lit, total, opts) {
    opts = opts || {};
    var el = h('div.regen' + (opts.kind === 'energy' ? '.energy' : ''));
    if (opts.w) el.style.width = opts.w + 'px';
    for (var i = 0; i < (total || 4); i++) el.appendChild(h('i' + (i < lit ? '.lit' : '')));
    return el;
  };

  /* ------------------------------------------------------------------ slots */
  // BE.ui.slot({kind: 'bag'|'equip'|'hotbar', art: id | ability: id | icon: Node, count, key, rarity, cooldown: {turns, done},
  //   cost: 3, costKind: 'energy'|'mana', noResource, state: 'hover'|'focus'|'selected'|'active'|'queued'|'disabled'|
  //   'drop-valid'|'drop-invalid'|'empty', isNew, caption, blocked, spring: true})
  U.slot = function (o) {
    o = o || {};
    var kind = o.kind || 'bag';
    var cls = kind === 'hotbar' ? 'HotbarSlot' : kind === 'equip' ? 'EquipSlot' : 'ItemSlot';
    var el = h('div.' + cls);
    var hasIcon = !!(o.art || o.ability || o.icon);
    if (!hasIcon && kind === 'hotbar') el.classList.add('empty');
    if (o.rarity && kind !== 'hotbar') el.classList.add('r-' + o.rarity);
    if (o.blocked) el.classList.add('blocked');
    if (hasIcon) {
      var icon = o.icon || (o.ability ? BE.abilityIcon(o.ability, { locked: o.locked }) : BE.art(o.art, { size: 32, short: o.short }));
      icon.classList.add('icon');
      el.appendChild(icon);
    }
    if (kind !== 'hotbar' && hasIcon && o.rarity) el.appendChild(h('div.frame'));
    if (kind === 'hotbar') el.appendChild(h('div.frame'));
    if (o.noResource) el.appendChild(h('div.slot-veil.mana'));
    if (o.cooldown) {
      el.appendChild(h('div.slot-sweep', { style: { '--done': o.cooldown.done != null ? o.cooldown.done : 0.25 } }));
      el.appendChild(h('div.slot-cd.outline', { text: String(o.cooldown.turns) }));
    }
    el.appendChild(h('div.ring'));
    if (o.key != null) el.appendChild(h('span.slot-key', { text: String(o.key) }));
    if (o.count != null) el.appendChild(h('span.slot-count', { text: String(o.count) }));
    if (o.cost != null) el.appendChild(h('span.slot-cost' + (o.costKind === 'energy' ? '.energy' : '') + (o.noResource ? '.bad' : ''), { text: String(o.cost) }));
    if (o.isNew) el.appendChild(h('span.slot-new'));
    if (o.caption) el.appendChild(h('span.slot-caption', { text: o.caption }));
    applyState(el, o.state);
    if (hasIcon && o.spring !== false) addRig(el, BE.hover.slot(el), o.state);
    return el;
  };
  U.waitButton = function (opts) {
    opts = opts || {};
    var el = h('button.HotbarWaitButton', { type: 'button' }, h('span.label', { text: 'WAIT' }));
    applyState(el, opts.state);
    addRig(el, BE.hover.small(el), opts.state);
    return el;
  };

  /* ------------------------------------------------------------------ tabs, title bars, windows */
  // BE.ui.tabs(['BAG · I', 'STATS · C (2)'], 0, {kind: 'window'|'windowFocused'|'settings'|'tabbar', hover: 2, focus: 1})
  U.tabs = function (labels, selected, opts) {
    opts = opts || {};
    var cls = { window: 'WindowTabs', windowFocused: 'WindowTabsFocused', settings: 'SettingsTabs', tabbar: 'TabBar' }[opts.kind || 'window'];
    var bar = h('div.' + cls);
    labels.forEach(function (lab, i) {
      var t = h('button.tab' + (i === selected ? '.selected' : ''), { type: 'button' }, h('span.label', { text: lab }));
      if (opts.hover === i) t.classList.add('hover');
      if (opts.focus === i) t.classList.add('focus');
      if (opts.disabled && opts.disabled.indexOf(i) >= 0) t.classList.add('disabled');
      if (opts.springs !== false) t.rig = BE.hover.small(t);
      bar.appendChild(t);
    });
    return bar;
  };
  U.titleBar = function (title, opts) {
    opts = opts || {};
    var bar = h('div.' + (opts.focused ? 'WindowTitleBarFocused' : 'WindowTitleBar'), h('span.' + (opts.focused ? 'WindowTitleLabelFocused' : 'WindowTitleLabel'), { text: title }));
    if (opts.close !== false) { var c = U.closeButton(); c.classList.add('bar-close'); bar.appendChild(c); }
    return bar;
  };
  // §15.4 docks: RIGHT (beside the 240-px sidebar, 8-px gutters) and LEFT
  U.dockRect = function (dock, w, hh) {
    var W = BE.stage.W, H = BE.stage.H;
    hh = Math.min(hh || 412, H - 16);
    if (dock === 'left') return { x: 8, y: 8, w: w, h: hh };
    return { x: W - 240 - 8 - w, y: 8, w: w, h: hh };
  };
  // BE.ui.gameWindow({title | tabs: [...], selectedTab, focused, dock: 'right'|'left', x, y, w, h, footer: 'I CLOSE · ...', body: Node})
  //   -> the WindowPanel element; .body is its content box (WindowBody: the frame 5 + 5), .bar the title or tab bar.
  U.gameWindow = function (o) {
    o = o || {};
    var r = o.dock ? U.dockRect(o.dock, o.w || 396, o.h || 412) : { x: o.x || 0, y: o.y || 0, w: o.w || 396, h: o.h || 412 };
    var win = BE.at(h('div.WindowPanel.be-window', { data: { window: o.title || (o.tabs && o.tabs[0]) || '' } }), r.x, r.y, r.w, r.h);
    var bar;
    if (o.tabs) {
      bar = U.tabs(o.tabs, o.selectedTab || 0, { kind: o.focused ? 'windowFocused' : 'window', hover: o.hoverTab });
      bar.classList.add('win-tabs');
      var close = U.closeButton(); close.classList.add('tab-close');
      win.appendChild(close);
    } else {
      bar = U.titleBar(o.title || '', { focused: o.focused, close: o.close });
      bar.classList.add('win-title');
    }
    win.appendChild(bar);
    var barH = o.tabs ? 20 : 16;
    var body = BE.at(h('div.WindowBody.win-body'), 5, 5 + barH, r.w - 10, r.h - 10 - barH);
    if (o.body) body.appendChild(o.body);
    win.appendChild(body);
    if (o.footer) {
      var foot = h('div.win-footer.MicroLabel', { text: o.footer });
      body.appendChild(foot);
    }
    win.body = body; win.bar = bar; win.rect = r;
    return win;
  };

  /* ------------------------------------------------------------------ dialogs (POI shell, modal) */
  // §15.4 POI dialog (DD EncounterWindow shell): a 68 x 68 portrait well, name, micro subtitle, body, buttons right-aligned
  // (primary last; 1-turn buttons carry a "1 TURN" chip), refusals inline in danger. Centered in the free rect over a
  // map-area scrim (void 70 %). Returns the scrim+dialog group; .dialog is the panel. data-popup marks the panel.
  U.poiDialog = function (o) {
    o = o || {};
    var w = o.w || 320, free = o.free || { x: 0, y: 0, w: BE.stage.W - 240, h: BE.stage.H };
    var group = h('div.be-dialog-group');
    var scrim = U.scrim(0.7, { rect: free });
    group.appendChild(scrim);
    var dlg = h('div.DialogPanel.poi-dialog', { data: { popup: '' }, style: { width: w + 'px' } });
    var head = h('div.poi-head',
      h('div.InsetPanel.poi-well', o.portrait ? (o.portrait.nodeType ? o.portrait : BE.art(o.portrait, { size: 64 })) : null),
      h('div.poi-names', h('div.HeadingLabel', { text: o.name || '' }), h('div.' + (o.subtitleHunt ? 'MicroHuntLabel' : 'MicroLabel'), { text: o.subtitle || '' })));
    dlg.appendChild(head);
    var body = h('div.poi-body.t-body', null, o.body || null);
    dlg.appendChild(body);
    if (o.refusal) dlg.appendChild(h('div.DangerLabel.poi-refusal', { text: o.refusal }));
    var row = h('div.poi-buttons');
    (o.buttons || []).forEach(function (b) { row.appendChild(b.nodeType ? b : U.button(b.label, b)); });
    dlg.appendChild(row);
    group.appendChild(dlg);
    group.dialog = dlg; group.scrim = scrim; group.body = body;
    // centred in the free rect (after layout)
    dlg.style.left = Math.round(free.x + (free.w - w) / 2) + 'px';
    dlg.style.top = (o.y != null ? o.y : Math.round(free.y + free.h / 2 - (o.estH || 120))) + 'px';
    if (o.y == null) BE.after(0, function () { if (dlg.offsetHeight) dlg.style.top = Math.round(free.y + (free.h - dlg.offsetHeight) / 2) + 'px'; });
    return group;
  };
  // A modal dialog (Pause confirmations, quit): DialogPanel (or DialogPanelDanger) centred on the canvas over a full scrim.
  // BE.ui.modal({title, body: Node|string, buttons: [{label, kind, state}], danger, w, scrim: 0.6}) -> group (.dialog, .scrim)
  U.modal = function (o) {
    o = o || {};
    var w = o.w || 320;
    var group = h('div.be-dialog-group');
    var scrim = U.scrim(o.scrim != null ? o.scrim : 0.6);
    group.appendChild(scrim);
    var dlg = h('div.' + (o.danger ? 'DialogPanelDanger' : 'DialogPanel') + '.modal-dialog', { data: { popup: '' }, style: { width: w + 'px' } });
    if (o.title) dlg.appendChild(h('div.HeadingLabel.modal-title', { text: o.title }));
    if (o.body) dlg.appendChild(typeof o.body === 'string' ? h('div.BodyLabel.modal-body', { text: o.body }) : o.body);
    var row = h('div.poi-buttons');
    (o.buttons || []).forEach(function (b) { row.appendChild(b.nodeType ? b : U.button(b.label, b)); });
    dlg.appendChild(row);
    group.appendChild(dlg);
    dlg.style.left = Math.round((BE.stage.W - w) / 2) + 'px';
    dlg.style.top = (o.y != null ? o.y : Math.round(BE.stage.H / 2 - 60)) + 'px';
    if (o.y == null) BE.after(0, function () { if (dlg.offsetHeight) dlg.style.top = Math.round((BE.stage.H - dlg.offsetHeight) / 2) + 'px'; });
    group.dialog = dlg; group.scrim = scrim;
    return group;
  };

  /* ------------------------------------------------------------------ toasts, banners */
  // BE.ui.toast('You learned Charge! — slot 2', {kind: 'info'|'success'|'warning'|'danger'|'tip'|'hunt', merge: 2})
  U.toast = function (text, opts) {
    opts = opts || {};
    var k = { info: 'ToastInfo', success: 'ToastSuccess', warning: 'ToastWarning', danger: 'ToastDanger', tip: 'ToastTip', hunt: 'ToastHunt' }[opts.kind || 'info'];
    var el = h('div.ToastPanel.' + k + '.be-toast', h('span.BodyLabel', { text: text }));
    if (opts.merge) el.appendChild(h('span.MicroLabel.toast-merge', { text: '×' + opts.merge }));
    return el;
  };
  // a stack (DD: <= 3, newest at the bottom, above the feature chip): BE.ui.toastStack([...], {x, bottom, w})
  U.toastStack = function (toasts, opts) {
    opts = opts || {};
    var col = h('div.be-toast-stack');
    toasts.forEach(function (t) { col.appendChild(t.nodeType ? t : U.toast(t.text, t)); });
    if (opts.x != null) col.style.left = opts.x + 'px';
    if (opts.bottom != null) col.style.bottom = opts.bottom + 'px';
    if (opts.centerX != null) { col.style.left = opts.centerX + 'px'; col.style.transform = 'translateX(-50%)'; }
    return col;
  };
  // §15.3 banners (DD floor banner): BE.ui.banner([{text: 'STAGE 3 OF 6', cls: 'MicroBold2xLabel c-hunt'}, {text: '...', cls: 'BodyLabel'}], {w})
  U.banner = function (lines, opts) {
    opts = opts || {};
    var el = h('div.FloorBannerPanel.be-banner');
    if (opts.w) el.style.width = opts.w + 'px';
    lines.forEach(function (l) { el.appendChild(h('div.' + (l.cls || 'BodyLabel').split(/\s+/).join('.'), { text: l.text })); });
    return el;
  };

  /* ------------------------------------------------------------------ tooltips (§15.5, §15.6) */
  // BE.ui.tooltip({title, titleColor, level: {text, tone}, subtitle, sections: [[line, ...], ...], footer, w, compare})
  // line: 'text' | {text, cls: 'MutedLabel'|..., color, icon: 'armour' (DD stat icon), right: 'value', bar: {value, max, kind}}
  // Sections are separated by the brass-diamond groove. Width 96-248, wraps at 232 (§15.5).
  U.tooltip = function (o) {
    o = o || {};
    var tip = h('div.' + (o.compare ? 'TipComparePanel' : 'TipPanel') + '.be-tip');
    if (o.w) tip.style.width = o.w + 'px';
    if (o.compareHeader) tip.appendChild(h('div.SectionHeader.tip-compare-head', { text: o.compareHeader }));
    if (o.title != null) {
      var head = h('div.tip-head', h('span.TipTitle', { text: o.title, style: o.titleColor ? { color: o.titleColor } : null }));
      if (o.level) head.appendChild(U.chip(o.level.text, { kind: 'level', tone: o.level.tone }));
      tip.appendChild(head);
    }
    if (o.subtitle) tip.appendChild(h('div.TipSubtitle', { text: o.subtitle }));
    (o.sections || []).forEach(function (sec, i) {
      if (i > 0 || o.title != null) tip.appendChild(U.separator('tip'));
      var box = h('div.tip-section');
      (sec.header ? [sec.header] : []).forEach(function (hd) { box.appendChild(h('div.MicroLabel.tip-sec-head', { text: hd })); });
      (sec.lines || sec).forEach(function (ln) { box.appendChild(U.tipLine(ln)); });
      tip.appendChild(box);
    });
    if (o.footer) { tip.appendChild(U.separator('tip')); tip.appendChild(h('div.TipFooter', { text: o.footer })); }
    return tip;
  };
  U.tipLine = function (ln) {
    if (ln && ln.nodeType) return ln;
    if (typeof ln === 'string') return h('div.BodyLabel.tip-line', { text: ln });
    var row = h('div.tip-line.' + (ln.cls || 'BodyLabel').split(/\s+/).join('.'));
    if (ln.color) row.style.color = ln.color;
    if (ln.icon) row.appendChild(U.statIcon(ln.icon));
    if (ln.bar) row.appendChild(U.bar(ln.bar));
    if (ln.text != null) row.appendChild(h('span', { text: ln.text }));
    if (ln.right != null) row.appendChild(h('span.tip-right', { text: ln.right }));
    return row;
  };
  // Anchor a tooltip to a rect (never the pointer): 4-px gap, kept 4 px inside the canvas; side 'below'|'above'|'left'|
  // 'right' (DD side order: below, above, right, left). Pops with S11 from the anchor-facing edge.
  U.placeTooltip = function (tip, anchor, side, opts) {
    opts = opts || {};
    var W = BE.stage.W, H = BE.stage.H, g = 4;
    var tw = tip.offsetWidth || opts.w || 200, th = tip.offsetHeight || opts.h || 120;
    var x, y;
    side = side || 'below';
    if (side === 'below') { x = anchor.x; y = anchor.y + anchor.h + g; }
    else if (side === 'above') { x = anchor.x; y = anchor.y - th - g; }
    else if (side === 'right') { x = anchor.x + anchor.w + g; y = anchor.y; }
    else { x = anchor.x - tw - g; y = anchor.y; }
    x = Math.max(g, Math.min(W - tw - g, Math.round(x)));
    y = Math.max(g, Math.min(H - th - g, Math.round(y)));
    BE.at(tip, x, y);
    if (opts.pop !== false) BE.motion.pop(tip, side);
    return tip;
  };

  /* ------------------------------------------------------------------ the game title (text, never a logo asset) */
  // "BOSS EXTERMINATION" in Jersey 10 display size (§2 S1-S2, §17.6), styled like DD's wordmark (UI_DESIGN 31.5):
  // "BOSS" in DD's gold ramp, "EXTERMINATION" in its stone ramp, a 3-px extrusion and a 1-px border_lo outline.
  // Letters are pre-split (.ltr) for the letter flight (S18), the bob and DD's logo shine (BE.motion.shine).
  // Call BE.motion.paintFill(el) (or shine) once it is in the document.
  var RAMP = {
    gold: 'linear-gradient(to bottom, #FFF3B8 0 25px, #F6C64A 25px 35px, #D8802A 35px)',
    stone: 'linear-gradient(to bottom, #FFFFFF 0 25px, #E6DFD0 25px 35px, #A99F90 35px)'
  };
  U.gameTitle = function (opts) {
    opts = opts || {};
    var el = h('div.be-title.t-display');
    var letters = [];
    ['BOSS', ' ', 'EXTERMINATION'].forEach(function (word, wi) {
      var tone = wi === 0 ? 'gold' : 'stone';
      for (var i = 0; i < word.length; i++) {
        var ch = word[i], sp = h('span.ltr.' + (ch === ' ' ? 'space' : tone), { text: ch === ' ' ? ' ' : ch, data: { ch: ch === ' ' ? ' ' : ch, base: ch === ' ' ? '' : RAMP[tone] } });
        el.appendChild(sp); letters.push(sp);
      }
    });
    el._letters = letters;
    if (opts.static !== false) BE.after(0, function () { if (el.isConnected) BE.motion.paintFill(el); });
    return el;
  };

  /* ------------------------------------------------------------------ the TODO stub (screens not built yet) */
  U.todo = function (root, ctx) {
    root.classList.add('be-todo');
    var st = ctx.state, sc = ctx.screen;
    var card = h('div.CardPanel.todo-card', { data: { stage: 'card' } },
      h('div.MicroLabel', { text: 'SCREEN ' + sc.num + ' · TODO' }),
      h('div.HeadingLabel', { text: sc.title }),
      h('div.AccentLabel', { text: st.label }),
      U.separator('tip'),
      h('div.BodyLabel.todo-caption', { text: st.caption || '' }),
      h('div.MicroDimLabel.todo-note', { text: 'Placeholder: screens/' + String(sc.num).padStart(2, '0') + '_' + sc.slug + '.js builds this state.' }));
    root.appendChild(card);
    if (ctx.live) {
      var f = BE.flowMap[sc.slug] || {};
      var row = h('div.todo-flow', { data: { stage: 'buttons' } });
      if (f.back) row.appendChild(U.button('Back', { kind: 'action', onClick: function () { ctx.go(f.back[0], f.back[1]); } }));
      if (f.next) row.appendChild(U.button(f.nextLabel || 'Continue', { kind: 'primary', onClick: function () { ctx.go(f.next[0], f.next[1]); } }));
      if (f.esc) row.appendChild(h('div.MicroLabel', { text: 'ESC: ' + f.esc[0].replace(/_/g, ' ') }));
      root.appendChild(row);
    }
  };
})();
