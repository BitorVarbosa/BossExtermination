/* =====================================================================================================================
   Screen 3 · Character Selection (S4) — GDD §2 S4, §5, §8.11, §12 (matchups), §15.9 row 3, §16.2 S9 S16 S17 S20 S23.
   Top-left: the boss strip (the 64-px boss chip carried from S3, its name, style, mode chips, the hunt's numbers);
   left: the three character cards in a column (128-px art, name, fantasy, difficulty skulls in DD's gap tones); right:
   the detail panel (name and fantasy, difficulty 1-3 skulls with its word and line, attributes with DD stat icons and
   extras, vitals, basic attack, the matchup chip against the chosen boss, every ability row in §5's unlock order with
   its icon, unlock-level chip, ACTIVE / PASSIVE chip and one-line effect, the level-1 ability marked START; focus and
   the Auto-assign toggle; the starting kit as thumbnails). Footer: key hints, Back, Begin Hunt.
   Motion: arriving from S3, the chosen boss card flies into the chip (S23, 150/10, scale 0.5) while the cards land
   one after another (S17); hover / Up / Down select a character (S9 1.2, press -10 /s), the detail panel flips (S20);
   ability rows and kit thumbs open tooltips with S11's pop; Back flies the chip home; Begin Hunt flies the chosen card
   to the canvas centre (1.5, a press kick as the curtain sweeps in) and the Hunter's Curtain drops the boss emblem.
   Keys: Up/Down choose, Tab walks the ability rows, Space flips Auto-assign, Enter Begin Hunt, Esc Back.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  var ORDER = D.characterOrder;
  var CHIP = { x: 24, y: 8, s: 68 };
  var CARD = { x: 24, y: 90, w: 228, h: 132, gap: 3 };
  var DETAIL = { x: 276, y: 84, w: 660, h: 411 };
  var IN = { x: 10, y: 8, w: 640 };                 // the detail panel's content box
  var ROW_Y = 124, ROW_H = 32, KIT_Y = 356;
  var FOOT_Y = 503;
  var mem = { character: null, auto: true };
  var SKULL = { 1: 'var(--gap-easy)', 2: 'var(--gap-even)', 3: 'var(--gap-deadly)' };
  var SCHOOL_TITLE = { fire: 'var(--el-fire)', martial: 'var(--el-slashing)', arcane: 'var(--text)' };
  var STATS = [['str', 'STR', 'strength', '--st-str'], ['dex', 'DEX', 'dexterity', '--st-dex'], ['int', 'INT', 'intellect', '--st-int'],
    ['wil', 'WIL', 'willpower', '--st-wil'], ['vit', 'VIT', 'vitality', '--st-vit']];

  function isStage(el, kind) { el.setAttribute('data-stage', kind); return el; }
  // a row's anchor for its tooltip: the icon-to-type-chip cell, in layout coordinates (the tooltip goes to its right,
  // never over the row's name, §15.5)
  function rowAnchor(row) { return { x: DETAIL.x + parseInt(row.style.left, 10), y: DETAIL.y + parseInt(row.style.top, 10), w: 230, h: ROW_H }; }
  function flightLayer() { return document.getElementById('be-flight'); }
  function cardY(i) { return CARD.y + i * (CARD.h + CARD.gap); }
  function keyed(label, key, kind) {
    var b = U.button(label, { kind: kind });
    if (key) b.appendChild(h('span.KeyCapDim.cs-btnkey', { text: key }));
    return b;
  }
  function skulls(n) {
    var row = h('span.cs-skulls');
    for (var i = 1; i <= 3; i++) { var g = U.glyph('skull', i <= n ? SKULL[n] : 'var(--border-hi)', { x2: true }); row.appendChild(g); }
    return row;
  }
  // the matchup against the chosen boss (§12): hard (red), recommended (green) or none; Random: none
  function matchup(bossId, random, charId) {
    if (random) return null;
    var b = D.bosses[bossId];
    if (!b) return null;
    if (b.hardMatchup && b.hardMatchup.character === charId) return { kind: 'hard', reason: b.hardMatchup.reason, boss: b };
    for (var i = 0; i < b.recommended.length; i++) {
      if (b.recommended[i].character === charId) return { kind: 'rec', reason: b.matchupReasons[charId] || b.recommended[i].reason, boss: b };
    }
    return null;
  }

  /* ------------------------------------------------------------------ the boss strip */
  function bossStrip(root, sess, flying) {
    var b = sess.random ? null : D.bosses[sess.boss] || D.bosses.glacius;
    var chip = BE.at(h('div.cs-chip' + (b ? '.' + b.hunt : '.cs-random')), CHIP.x, CHIP.y, CHIP.s, CHIP.s);
    chip.appendChild(b ? BE.art(b.art, { size: 64 }) : BE.art('random_card_back', { w: 48, h: 64 }));
    chip.style.transformOrigin = '50% 50%';
    if (flying) chip.style.visibility = 'hidden'; else isStage(chip, 'pop');
    root.appendChild(chip);
    var hunt = b ? b.hunt : 'hunt-gleaming';
    var name = isStage(BE.at(h('div.HeadingLabel.cs-bossname', { text: b ? b.name : 'Random' }), 102, 6), 'header');
    var chips = isStage(BE.at(h('div.cs-bosschips.' + hunt), 102, 31), 'header');
    if (b) chips.appendChild(U.chip(b.style, { kind: 'tint', color: 'var(--hunt)' }));
    else { chips.appendChild(U.chip('RANDOM', { kind: 'random' })); chips.appendChild(U.chip('HUNTER\'S GAMBLE +10 %', { kind: 'tint', color: 'var(--gold)' })); }
    chips.appendChild(sess.expert ? U.chip('EXPERT', { kind: 'danger' }) : U.chip('STANDARD', { kind: 'quiet' }));
    var line = isStage(BE.at(h('div.MicroLabel.cs-bossline', {
      text: (b ? b.biome.toUpperCase() + ' · ' : 'LET FATE PICK YOUR QUARRY · ') + (sess.expert ? '2,400' : '1,200') + ' TURNS · BOSS LV ' + (sess.expert ? 20 : 15) + ' · ' + (sess.expert ? '60-90' : '30-45') + ' MIN' }), 102, 50), 'header');
    root.appendChild(name); root.appendChild(chips); root.appendChild(line);
    return { chip: chip, boss: b };
  }

  /* ------------------------------------------------------------------ a character card */
  function buildCard(id, i) {
    var c = D.characters[id];
    var card = BE.at(h('div.cs-card', { data: { character: id } }), CARD.x, cardY(i), CARD.w, CARD.h);
    card.style.transformOrigin = '50% 50%';
    var frame = h('div.ProfileCard.cs-frame');
    card.appendChild(frame);
    var port = BE.at(h('div.cs-port'), 2, 2, 128, 128);
    var art = BE.art(c.art, { size: 128 });
    port.appendChild(art);
    card.appendChild(port);
    card.appendChild(BE.at(h('div.HeadingLabel', { text: c.name }), 136, 8));
    card.appendChild(BE.at(h('div.MutedLabel.cs-fantasy', { text: c.fantasy }), 136, 32, 86));
    var diff = BE.at(h('div.cs-carddiff', skulls(c.difficulty)), 136, 92);
    card.appendChild(diff);
    card.appendChild(BE.at(h('div.MicroLabel', { text: c.difficultyWord.toUpperCase(), style: { color: SKULL[c.difficulty] } }), 136, 112));
    card.appendChild(h('div.cs-selframe'));
    card._parts = { frame: frame, art: art };
    card.rig = BE.hover.card(card, { bind: false });
    var ab = BE.body(art, { pivot: '50% 100%', round: false });
    BE.idle(function (t) { if (BE.off()) { ab.set('sy', 1); return; } ab.set('sy', 1 + 0.016 * (0.5 + 0.5 * Math.sin(2 * Math.PI * (t + i * 0.51) / 2.4))); }, art);
    return card;
  }
  function setLook(card, cls, on) { card.classList.toggle(cls, !!on); card._parts.frame.classList.toggle(cls, !!on); }

  /* ------------------------------------------------------------------ tooltips */
  function abilityTip(c, a) {
    if (a.id === 'disengage') return disengageTip();
    var locked = a.level > 1;
    var sections = [], lines = [];
    String(a.effect).split(/(?<=\.)\s+/).forEach(function (s) { if (s) lines.push(s); });
    if (a.example && a.example !== '—') lines.push({ text: 'Example at level ' + a.level + ': ' + a.example, cls: 'InfoLabel' });
    sections.push(lines);
    if (a.type === 'active') sections.push([{ text: a.costText + ' · cooldown ' + a.cd + (a.cd === 1 ? ' turn' : ' turns') + ' · range ' + a.range, cls: 'MutedLabel' }]);
    sections.push([locked ? { text: 'Unlocks at level ' + a.level + ' — ' + (a.level - 1) + ' levels to go.', cls: 'AccentLabel' } : { text: 'Ready: your first ability, on hotbar slot 1.', cls: 'SuccessLabel' }]);
    return U.tooltip({ title: a.name, titleColor: locked ? 'var(--text-muted)' : SCHOOL_TITLE[a.school],
      subtitle: a.type === 'active' ? 'ACTIVE · ' + a.school.toUpperCase() + ' · ' + a.band.toUpperCase() : 'PASSIVE · ' + c.name.toUpperCase() + ' · LEVEL ' + a.level,
      sections: sections, footer: locked ? 'LEARNED AT LEVEL ' + a.level : 'START · LEVEL 1', w: 248 });
  }
  // §8.11 for the Ranger's Disengage at level 1 (live numbers: a shot is (5 + 7) x 1.45 = 17.4; Agility x4 adds 4 DEX:
  // x 1.65 = 19.8; basic crit 14 % -> 18 %, §5.4)
  function disengageTip() {
    return U.tooltip({ title: 'Disengage', titleColor: 'var(--text-muted)', subtitle: 'ACTIVE · ARCANE · MINOR · LEAP', w: 248,
      sections: [
        ['Leap onto a free cell 2-3 cells away, in view and in line of sight. The leap passes over creatures, not walls.',
          'Then Agility ×4: +4 Dexterity, losing 1 per turn.',
          { text: 'Your next shot: 17.4 » 19.8 · crit 14% » 18%', color: 'var(--tip-stat)' },
          { text: 'Scales with Dexterity (grade A, +5% per point).', cls: 'MutedLabel' }],
        [{ text: '2 Energy · cooldown 5 turns · range 2-3 · needs an enemy next to you', cls: 'MutedLabel' },
          { text: 'No enemy adjacent: refused for free ("No enemy close enough.").', cls: 'MutedLabel' }],
        [{ text: 'Unlocks at level 3 — 2 levels to go.', cls: 'AccentLabel' },
          'The Ranger\'s escape: leap clear, then take two empowered shots.']
      ],
      footer: 'LEARNED AT LEVEL 3 · GOES TO HOTBAR SLOT 2' });
  }
  function autoTip(c) {
    return U.tooltip({ title: 'Auto-assign attribute points', subtitle: 'ON BY DEFAULT · CARRIES INTO THE HUNT', w: 236,
      sections: [['On: each level\'s 2 points follow your focus (' + c.focus.name + ' · ' + c.focus.text + ').',
        'Off: you spend them yourself in the Stats tab (C).',
        { text: 'You can switch it in the Stats tab at any time.', cls: 'MutedLabel' }]],
      footer: 'CLICK OR SPACE: TOGGLE' });
  }
  function itemTip(id, n) {
    var it = D.items[id];
    if (!it) return null;
    var lines = it.lines ? it.lines.slice() : [it.effect.charAt(0).toUpperCase() + it.effect.slice(1) + (it.effect.slice(-1) === '.' ? '' : '.')];
    return U.tooltip({ title: it.name + (n > 1 ? ' ×' + n : ''), titleColor: 'var(--r-common)',
      subtitle: 'COMMON ' + (it.type || (it.kind === 'food' ? 'FOOD' : 'POTION')).toUpperCase() + (it.slot ? ' · ' + it.slot.toUpperCase() : '') + ' · ITEM LEVEL 1',
      sections: [lines], footer: 'STARTING KIT', w: 220 });
  }

  /* ------------------------------------------------------------------ the detail panel */
  function renderDetail(box, c, sess, auto, hooks) {
    box.innerHTML = '';
    function at(el, x, y, w) { box.appendChild(BE.at(el, IN.x + x, IN.y + y, w)); return el; }
    at(h('div.cs-namerow', h('span.HeadingLabel', { text: c.name.toUpperCase() }), h('span.MutedLabel', { text: c.fantasy })), 0, 0);
    var dr = at(h('div.cs-diff', h('span.MicroLabel', { text: 'DIFFICULTY' }), skulls(c.difficulty),
      h('span.BodyLabel', { text: c.difficulty + '/3 (' + c.difficultyWord + ')', style: { color: SKULL[c.difficulty] } })), 0, 2);
    dr.style.left = 'auto'; dr.style.right = '10px';
    at(h('div.BodyLabel', { text: c.difficultyLine }), 0, 22);
    var attrs = at(h('div.cs-attrs'), 0, 40);
    STATS.forEach(function (s) {
      attrs.appendChild(h('span.cs-attr', U.statIcon(s[2]), h('span', { text: s[1] + ' ', style: { color: 'var(' + s[3] + ')' } }), h('span.BodyLabel', { text: String(c.attributes[s[0]]) })));
    });
    if (c.extra) attrs.appendChild(h('span.cs-attr', U.statIcon('attack'), h('span', { text: c.extra, style: { color: 'var(--st-attack)' } })));
    at(h('div.BodyLabel', { text: c.vitalsLine }), 0, 57);
    at(h('div.cs-basic', h('span.MutedLabel', { text: 'Basic attack: ' }), h('span.BodyLabel', { text: c.basicAttack.short })), 0, 73);
    var m = matchup(sess.boss, sess.random, c.id);
    var mrow = at(h('div.cs-match'), 0, 90, IN.w);
    if (m) {
      mrow.appendChild(h('span.MutedLabel', { text: 'vs ' + m.boss.shortName + ':' }));
      mrow.appendChild(m.kind === 'hard' ? U.chip('HARD MATCHUP', { kind: 'danger' }) : U.chip('RECOMMENDED', { kind: 'done' }));
      mrow.appendChild(h('span.' + (m.kind === 'hard' ? 'DangerLabel' : 'SuccessLabel'), { text: m.reason }));
    }
    var sh = at(U.sectionHeader('ABILITIES · IN UNLOCK ORDER'), 0, 108, IN.w);
    sh.classList.add('cs-sec');
    var rows = [];
    c.abilities.forEach(function (a, k) {
      var row = at(h('div.cs-abrow', { attrs: { tabindex: '-1' }, data: { ability: a.id } }), 0, ROW_Y + k * ROW_H, IN.w);
      row.appendChild(BE.abilityIcon(a.id));
      row.appendChild(h('span.cs-lv', U.chip('Lv ' + a.level, { kind: 'level', tone: a.level === 1 ? 'even' : 'trivial' })));
      row.appendChild(h('span.BodyLabel.cs-abname', { text: a.name }));
      row.appendChild(h('span.cs-type', a.type === 'active' ? U.chip('ACTIVE', { kind: 'tint', color: D.schools[a.school] }) : U.chip('PASSIVE', { kind: 'tint', color: 'var(--tip-passive)' })));
      row.appendChild(h('span.MutedLabel.cs-short', { text: a.short }));
      if (a.start) row.appendChild(U.chip('START', { kind: 'new' }));
      row._ability = a;
      rows.push(row);
    });
    // focus, Auto-assign and the kit
    var kitLab = at(h('div.MicroLabel', { text: 'KIT' }), 0, KIT_Y + 12);
    void kitLab;
    var kit = at(h('div.cs-kit'), 26, KIT_Y);
    var thumbs = [];
    c.kit.worn.forEach(function (id) { var s = U.slot({ kind: 'bag', art: id, rarity: 'common' }); s._item = [id, 1]; kit.appendChild(s); thumbs.push(s); });
    c.kit.bag.forEach(function (it) { var s = U.slot({ kind: 'bag', art: D.items[it.id].art || it.id, count: it.n }); s._item = [it.id, it.n]; kit.appendChild(s); thumbs.push(s); });
    at(h('div.cs-focus', h('span.MutedLabel', { text: 'Focus:' }), h('span.BodyLabel', { text: c.focus.name + ' · ' + c.focus.text })), 276, KIT_Y);
    var toggle = U.toggle('Auto-assign attribute points', auto);
    at(h('div.cs-autorow', toggle), 276, KIT_Y + 20);
    if (hooks) hooks(rows, thumbs, toggle);
    return { rows: rows, thumbs: thumbs, toggle: toggle };
  }

  /* ------------------------------------------------------------------ flights (S23) */
  function liftCard(el) {
    var r = BE.rectIn(el), w = el.offsetWidth, hh = el.offsetHeight;
    var sc = r.w / w || 1, cx = r.x + r.w / 2, cy = r.y + r.h / 2;
    var clone = el.cloneNode(true);
    clone.style.left = Math.round(cx - w / 2) + 'px'; clone.style.top = Math.round(cy - hh / 2) + 'px';
    clone.style.transform = ''; clone.style.visibility = ''; clone.style.zIndex = '';
    flightLayer().appendChild(clone);
    el.style.visibility = 'hidden';
    BE.body(clone, { pivot: '50% 50%' }).spring('flyS', 's', K.DEFAULT).snap(sc);
    return clone;
  }
  // the Hunter's Curtain emblem for a Random hunt: the card back drops in (the drawn boss stays secret until the flip)
  function randomEmblem() {
    var art = BE.art('random_card_back', { w: 96, h: 128 });
    var box = h('div.curtain-boss.cs-emblem', art, h('div.MicroLabel', { text: 'Raising the island…', style: { marginTop: '8px', textAlign: 'center' } }));
    art.style.visibility = 'hidden';
    box._onCovered = function () {
      art.style.visibility = '';
      var b = BE.body(art, { pivot: '50% 100%' });
      b.spring('emY', 'y', K.DEFAULT).snap(-40).setTarget(0, true);
      b.spring('emR', 'r', K.DEFAULT).kick(BE.sign() * 120);
    };
    return box;
  }

  /* ------------------------------------------------------------------ the screen */
  function build(variant) {
    return function (root, ctx) {
      var live = ctx.live;
      root.classList.add('cs-screen');
      var flyer = BE.$('[data-flight="boss"]', flightLayer());
      BE.$$('[data-flight="boss-home"]', flightLayer()).forEach(function (n) { n.remove(); });
      // the live flow follows the session (the boss chosen on S3); the navigator's states show their own matchup
      var sess = live ? { boss: BE.session.boss || 'glacius', random: !!BE.session.random, expert: !!BE.session.expert }
        : (variant.session || { boss: 'glacius', random: false, expert: false });
      var st = {
        selected: live ? (mem.character || BE.session.character || 'warden') : (variant.character || 'warden'),
        auto: live ? mem.auto : (variant.auto != null ? variant.auto : true), leaving: false, rowFocus: -1, shown: null
      };
      var strip = bossStrip(root, sess, !!flyer);
      var title = isStage(BE.at(h('div.TitleLabel.cs-title', { text: 'CHOOSE YOUR HUNTER' }), null, 6), 'header');
      title.style.right = '24px';
      root.appendChild(title);

      var cards = {};
      ORDER.forEach(function (id, i) { var c = buildCard(id, i); cards[id] = c; root.appendChild(isStage(c, 'card')); });

      var detail = isStage(BE.at(h('div.CardPanel.cs-detail'), DETAIL.x, DETAIL.y, DETAIL.w, DETAIL.h), 'row');
      var body = h('div.cs-detail-body');
      detail.appendChild(body);
      root.appendChild(detail);

      var foot = isStage(BE.at(h('div.cs-footer'), 0, FOOT_Y, ctx.W, 21), 'buttons');
      foot.appendChild(BE.at(h('div.MicroLabel.cs-hints', { text: 'UP/DOWN CHOOSE · TAB ABILITIES · SPACE AUTO-ASSIGN' }), 24, 5));
      var back = keyed('Back', 'ESC', 'action');
      var begin = keyed('Begin Hunt', 'ENTER', 'primary');
      var btns = BE.at(h('div.cs-btns', back, begin), null, 0);
      btns.style.right = '24px';
      foot.appendChild(btns);
      root.appendChild(foot);

      /* --- behaviour --- */
      var parts = null, tip = null, tipWait = null;
      function hideTip() { if (tipWait) { tipWait.cancel(); tipWait = null; } if (tip) { tip.remove(); tip = null; } }
      function showTip(node, anchorEl, side, now) {
        hideTip();
        var go = function () {
          tipWait = null;
          if (!node) return;
          tip = node; root.appendChild(tip);
          var r = anchorEl.nodeType ? BE.rectIn(anchorEl) : anchorEl;
          var s = side;
          if (side === 'below' && r.y + r.h + 4 + tip.offsetHeight > ctx.H - 4) s = 'above';
          U.placeTooltip(tip, r, s);
        };
        if (now) go(); else tipWait = ctx.after(0.4, go);
      }
      function hooks(rows, thumbs, toggle) {
        rows.forEach(function (row, k) {
          row.addEventListener('pointerenter', function () { row.classList.add('hover'); showTip(abilityTip(D.characters[st.shown], row._ability), rowAnchor(row), 'right'); });
          row.addEventListener('pointerleave', function () { row.classList.remove('hover'); hideTip(); });
          void k;
        });
        thumbs.forEach(function (s) {
          s.addEventListener('pointerenter', function () { showTip(itemTip(s._item[0], s._item[1]), s, 'above'); });
          s.addEventListener('pointerleave', hideTip);
        });
        toggle.addEventListener('pointerenter', function () { showTip(autoTip(D.characters[st.shown]), toggle, 'above'); });
        toggle.addEventListener('pointerleave', hideTip);
        toggle.addEventListener('click', function () { flipAuto(); });
      }
      function paint(id) {
        st.shown = id;
        st.rowFocus = -1;
        parts = renderDetail(body, D.characters[id], sess, st.auto, hooks);
      }
      function flipAuto() {
        st.auto = !st.auto;
        if (live) mem.auto = st.auto;
        BE.session.auto = st.auto;
        var g = parts.toggle.querySelector('.glyph');
        g.className = 'glyph g-checkbox_' + (st.auto ? 'on' : 'off') + ' box';
        g.style.color = st.auto ? 'var(--accent)' : 'var(--border-hi)';
        parts.toggle.rig.press();
      }
      var bob = null, breath = null;
      function select(id, quiet) {
        if (st.selected && cards[st.selected] && st.selected !== id) {
          var old = cards[st.selected];
          setLook(old, 'selected', false); old.rig.exit(); old.style.zIndex = '';
          if (bob) { bob.stop(); bob = null; BE.body(old).set('y', 0); }
        }
        var same = st.selected === id && st.shown === id;
        st.selected = id;
        if (live) mem.character = id;
        var c = cards[id];
        setLook(c, 'selected', true); c.rig.enter(1); c.style.zIndex = 15;
        // the selected card stays lifted at 1.1 (hovered: S9's 1.2), so it never hides its neighbours' words in the 3-px gaps
        if (!c.classList.contains('hover')) c.rig.scale.setTarget(1.1);
        if (!bob) bob = M.selectedBob(c);
        if (breath) breath.stop();
        breath = M.breathe(c.querySelector('.cs-selframe'), 0.35, 1, 1.2);
        if (same) return;
        hideTip();
        if (quiet || BE.isStatic) paint(id); else M.flip(detail, function () { paint(st.selected); });
      }
      function focusRow(k) {
        var rows = parts.rows;
        rows.forEach(function (r) { r.classList.remove('focus'); });
        st.rowFocus = (k + rows.length) % rows.length;
        var row = rows[st.rowFocus];
        row.classList.add('focus');
        showTip(abilityTip(D.characters[st.shown], row._ability), rowAnchor(row), 'right', true);   // keyboard: at once
      }
      function goBack() {
        if (st.leaving) return; st.leaving = true;
        hideTip();
        back.rig.press();
        // S23 mirrored: the chip flies home onto its card in Boss Selection
        var clone = strip.chip.cloneNode(true);
        var r = BE.rectIn(strip.chip);
        clone.style.left = r.x + 'px'; clone.style.top = r.y + 'px'; clone.style.transform = ''; clone.style.visibility = '';
        clone.setAttribute('data-flight', 'boss-home');
        clone.setAttribute('data-boss', sess.random ? 'random' : sess.boss);
        flightLayer().appendChild(clone);
        strip.chip.style.visibility = 'hidden';
        ctx.go('boss_selection', { via: 'swap', dir: 'back' });
      }
      function begin_() {
        if (st.leaving) return; st.leaving = true;
        hideTip();
        BE.session.character = st.selected; BE.session.auto = st.auto;
        begin.rig.press();
        var card = cards[st.selected];
        card.rig.press();
        ctx.after(0.07, function () {
          var clone = liftCard(card);
          var others = ORDER.filter(function (k) { return k !== st.selected; }).map(function (k) { return liftCard(cards[k]); });
          M.tumble(others);
          others.forEach(function (n, k) {
            var nb = BE.body(n);
            BE.tween({ from: 1, to: 0, delay: 0.3 + 0.03 * k, dur: 0.3, scope: BE.globalScope, update: function (v) { nb.set('opacity', v); } });
          });
          // S23: to the canvas centre, growing to 1.5, a press kick as the curtain arrives (covered at 0.60 s)
          var cr = BE.rectIn(clone), b = BE.body(clone);
          b.spring('flyX', 'x', K.DEFAULT).setTarget(ctx.W / 2 - (parseInt(clone.style.left, 10) + clone.offsetWidth / 2), true);
          b.spring('flyY', 'y', K.DEFAULT).setTarget(ctx.H / 2 - (parseInt(clone.style.top, 10) + clone.offsetHeight / 2), true);
          b.spring('flyS', 's', K.DEFAULT).setTarget(1.5, true);
          void cr;
          BE.after(0.36, function () { b.spring('flyS', 's', K.DEFAULT).kick(-10); }, { scope: BE.globalScope });
          BE.after(0.12, function () {
            ctx.go('hunt_start', { via: 'curtain', emblem: sess.random ? randomEmblem() : 'boss' });
          }, { scope: BE.globalScope });
        });
      }

      ORDER.forEach(function (id) {
        var c = cards[id];
        c.addEventListener('pointerenter', function (e) {
          if (st.leaving) return;
          var r = c.getBoundingClientRect();
          setLook(c, 'hover', true);
          c.rig.enter(e.clientX < r.left + r.width / 2 ? -1 : 1);
          if (st.selected !== id) select(id);   // hover selects (§2 S4)
        });
        c.addEventListener('pointerleave', function () { setLook(c, 'hover', false); if (st.selected === id) c.rig.scale.setTarget(1.1); else c.rig.exit(); });
        c.addEventListener('pointerdown', function () { if (!st.leaving) c.rig.press(); });
        c.addEventListener('click', function () { if (!st.leaving) select(id); });
        c.addEventListener('dblclick', function () { if (!st.leaving) begin_(); });
      });
      back.addEventListener('click', goBack);
      begin.addEventListener('click', begin_);
      ctx.onKey(function (e) {
        if (st.leaving) return false;
        var k = e.key;
        if (k === 'ArrowUp' || k === 'ArrowDown') {
          var i = ORDER.indexOf(st.selected);
          select(ORDER[(i + (k === 'ArrowDown' ? 1 : -1) + ORDER.length) % ORDER.length]);
          return true;
        }
        if (k === 'Tab') { focusRow(st.rowFocus + (e.shiftKey ? -1 : 1)); return true; }
        if (k === ' ') { flipAuto(); return true; }
        if (k === 'Enter') { begin_(); return true; }
        if (k === 'Escape') { goBack(); return true; }
        return false;
      });

      select(st.selected, true);
      // forced looks
      if (variant.abilityTip) {
        var row = parts.rows.filter(function (r) { return r._ability.id === variant.abilityTip; })[0];
        if (row) {
          row.classList.add('hover');
          var rr = rowAnchor(row);
          ctx.after(0.8, function () { tip = abilityTip(D.characters[st.shown], row._ability); root.appendChild(tip); U.placeTooltip(tip, rr, 'right'); });
          root.appendChild(U.cursor('hand', rr.x + 150, rr.y + 18));
        }
      }
      if (variant.autoTip) {
        var tg = parts.toggle;
        tg.classList.add('hover'); tg.rig.enter(1);
        var tr = { x: DETAIL.x + IN.x + 276, y: DETAIL.y + IN.y + KIT_Y + 20, w: tg.offsetWidth, h: 15 };
        ctx.after(0.8, function () { tip = autoTip(D.characters[st.shown]); root.appendChild(tip); U.placeTooltip(tip, tr, 'above'); });
        root.appendChild(U.cursor('hand', tr.x + 6, tr.y + 8));
      }
      ctx.parts = { flyer: flyer, chip: strip.chip, cards: cards };
    };
  }

  function enter(ctx) {
    var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(0.55, 0.35);
    var p = ctx.parts;
    if (!p || !p.flyer) return;
    // S23: the boss card from S3 flies into the chip (its portrait frame's centre onto the chip's centre, scale 0.5)
    var clone = p.flyer, px = +clone.getAttribute('data-px'), py = +clone.getAttribute('data-py');
    var left = parseInt(clone.style.left, 10), top = parseInt(clone.style.top, 10);
    var b = BE.body(clone);
    b.pivot(px + 'px ' + py + 'px');
    b.spring('flyX', 'x', K.DEFAULT).setTarget(CHIP.x + CHIP.s / 2 - (left + px), true);
    b.spring('flyY', 'y', K.DEFAULT).setTarget(CHIP.y + CHIP.s / 2 - (top + py), true);
    b.spring('flyS', 's', K.DEFAULT).setTarget(0.5, true);
    clone.removeAttribute('data-flight');
    ctx.after(BE.off() ? 0 : 0.6, function () {
      clone.remove();
      p.chip.style.visibility = '';
      M.pop(p.chip, 'center', 4);
    });
  }

  var CAP = ' The boss strip (chip carried from S3, name, style and mode chips, the hunt\'s numbers); three cards (128-px art, name, fantasy, difficulty skulls); the §2 detail panel: difficulty 1-3 skulls with its word and line, attributes with DD stat icons and extras, vitals with regen and growth, basic attack, the matchup chip, every ability in §5\'s unlock order (icon, Lv chip, ACTIVE / PASSIVE, one-line effect, START), focus and the Auto-assign toggle, the starting kit as thumbnails. Motion: S16 + S17, S9 card springs, S20 flips, S23 flights (chip in, chip home, chosen card to the centre before the curtain).';
  function S(boss, random, expert) { return { boss: boss, random: !!random, expert: !!expert }; }
  BE.screen({
    num: 3, slug: 'character_selection', title: 'Character Selection (S4)', arrive: 'swap', live: 'warden_vs_glacius', backdrop: 'camp',
    states: [
      { id: 'warden_vs_glacius', label: 'Warden vs Glacius', caption: 'Warden against Glacius: the red "Hard matchup" chip with §12\'s reason (all-physical damage into Armor 10 + Guard).' + CAP,
        build: build({ session: S('glacius'), character: 'warden' }), enter: enter },
      { id: 'pyromancer_vs_pyraxis', label: 'Pyromancer vs Pyraxis', caption: 'Pyromancer against Pyraxis: red "Hard matchup" (Pyraxis resists fire: Kindling lets half through until it turns Molten at 50 % HP); 7 abilities in unlock order.' + CAP,
        build: build({ session: S('pyraxis'), character: 'pyromancer' }), enter: enter },
      { id: 'pyromancer_vs_glacius', label: 'Pyromancer vs Glacius', caption: 'Pyromancer against Glacius: green "Recommended" (fire ignores Armor and hits its weakness).' + CAP,
        build: build({ session: S('glacius'), character: 'pyromancer' }), enter: enter },
      { id: 'random', label: 'Random boss (no chip)', caption: 'A Random hunt: the strip shows the card back, RANDOM and "Hunter\'s Gamble +10 %"; no matchup chip.' + CAP,
        build: build({ session: S('glacius', true), character: 'warden' }), enter: enter },
      { id: 'ability_tooltip', label: 'Ability tooltip (Ranger)', caption: 'Ranger against Glacius: the rows in §5\'s unlock order (Aimed Shot Lv 1 START, Disengage Lv 3, Poison Arrow Lv 5, Keen Eye Lv 7, Fleet-footed Lv 9, Volley Lv 12); Disengage hovered: §8.11\'s full tooltip with live level-1 numbers (next shot 17.4 » 19.8), locked: dimmed header and the unlock line in accent.' + CAP,
        build: build({ session: S('glacius'), character: 'ranger', abilityTip: 'disengage' }), enter: enter },
      { id: 'auto_off', label: 'Auto-assign off', caption: 'The "Auto-assign attribute points" toggle switched off and hovered: its tooltip (auto can be switched in the Stats tab at any time). Warden against Morvath: "Recommended" (Cleave holds the undead waves).' + CAP,
        build: build({ session: S('morvath'), character: 'warden', auto: false, autoTip: true }), enter: enter }
    ]
  });
})();
