/* =====================================================================================================================
   Screen 2 · Boss Selection (S3) — GDD §2 S3, §15.9 row 2, §16.2 S9 S16 S17 S20 S23, §16.12, §12 (card copy).
   Five cards in a row (4 bosses + Random) on DD ProfileCard frames: the 128-px boss art (2 x 2 texels at 1080p) in a
   2-px frame of the boss colour with its idle breathing, the hunt-style tag, name and title, the gate chip, the
   corruption timer with its 6-tick bar in the boss colour, the lore line (Expert on: the Expert rule and an EXPERT
   ribbon). Below: the detail panel of the hovered / focused / selected card (lore, map rule, boss level, expected
   length, timer, recommended heroes with their reasons and the red hard-matchup line, Expert rule); it flips on every
   change (S20). Footer: EXPERT HUNT toggle (key X, its tooltip), the collapsed seed field, Back, Choose Character
   (disabled "Choose a boss" until a card is selected).
   Motion: S16 panel swap + S17 staging on arrival; S9 card springs (1.2, press -10 /s); selected cards stay lifted,
   bob 2 px on a 1.6-s sine and wear a pulsing focus frame; Expert flips every card (S20, 0.035 s apart);
   Choose Character: the chosen card flies into Character Selection's boss chip while the others tumble away (S23);
   Back from Character Selection flies the chip home onto its card.
   Keys: Left/Right focus, Enter select (again: go on), X Expert, Esc Back.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, K = BE.K, D = BE.data;
  var ORDER = ['morvath', 'glacius', 'pyraxis', 'gleaming', 'random'];
  var CARD = { x0: 24, y: 48, w: 176, h: 268, gap: 8 };
  var PORT = { x: 22, y: 6, s: 132 };              // the 128-px art inside a 2-px boss-colour frame
  var DETAIL = { x: 24, y: 346, w: 912, h: 132 };
  var FOOT_Y = 503;
  var DIM = 0.55;                                  // the camp backdrop behind the menu screens
  // the session's choices, kept while the page lives (S4 Back keeps the selection; New Hunt pre-selects)
  var mem = { chosen: null, expert: false };

  function cardX(i) { return CARD.x0 + i * (CARD.w + CARD.gap); }
  function bossOf(id) { return id === 'random' ? null : D.bosses[id]; }
  function expertize(text, on) { return on ? String(text).replace(/\b3 (Frost Obelisks|Anchor Eyes|Cursed Graveyards)/g, '4 $1') : String(text); }
  function timerText(on) { return on ? '2,400 turns · 6 stages' : '1,200 turns · 6 stages'; }
  function isStage(el, kind) { el.setAttribute('data-stage', kind); return el; }
  function flightLayer() { return document.getElementById('be-flight'); }

  /* ------------------------------------------------------------------ pieces */
  function ticks(w) {
    var bar = h('div.bs-ticks', { style: { width: w + 'px' } });
    for (var i = 0; i < 6; i++) bar.appendChild(h('i'));
    return bar;
  }
  function gateBox(text, cls) { return h('div.bs-gate' + (cls ? '.' + cls : ''), h('span', { text: text })); }
  function keyed(label, key, kind, opts) {
    var b = U.button(label, Object.assign({ kind: kind }, opts || {}));
    if (key) b.appendChild(h('span.KeyCapDim.bs-btnkey', { text: key }));
    return b;
  }

  /* ------------------------------------------------------------------ a card */
  function buildCard(id, i, expert) {
    var b = bossOf(id), isR = !b;
    var card = BE.at(h('div.bs-card' + (isR ? '.bs-random' : '.' + b.hunt), { data: { boss: id } }), cardX(i), CARD.y, CARD.w, CARD.h);
    card.style.transformOrigin = '50% 50%';
    var frame = h('div.ProfileCard.bs-frame.bs-fade');
    card.appendChild(frame);
    var port = BE.at(h('div.bs-port'), PORT.x, PORT.y, PORT.s, PORT.s);
    var art = isR ? BE.art('random_card_back', { w: 96, h: 128 }) : BE.art(b.art, { size: 128 });
    art.classList.add('bs-art');
    port.appendChild(art);
    card.appendChild(port);
    // the hunt-style tag (or the gamble die) over the frame's top-left corner; the EXPERT ribbon top-right
    card.appendChild(BE.at(U.chip(isR ? '? RANDOM' : b.style, { kind: 'tint', color: 'var(--hunt)' }), 10, 0)).classList.add('bs-style');
    var ribbon = U.chip('EXPERT', { kind: 'danger' });
    ribbon.classList.add('bs-ribbon');
    BE.at(ribbon, null, 0).style.right = '10px';
    card.appendChild(ribbon);
    var name = BE.at(h('div.HeadingLabel.bs-name.bs-fade', { text: isR ? 'Random' : b.shortName === 'Gleaming' ? 'The Gleaming One' : b.shortName }), 0, 139, CARD.w);
    var title = BE.at(h('div.MicroLabel.bs-title.bs-fade', { text: isR ? 'Let fate pick your quarry.' : (b.title || b.biome) }), 4, 160, CARD.w - 8);
    var gate = BE.at(isR ? gateBox('Hunter\'s Gamble: +10 % XP and gold', 'gold') : gateBox(''), 8, 174, CARD.w - 16);
    gate.classList.add('bs-fade');
    var timer = BE.at(h('div.MicroLabel.bs-timer.bs-fade'), 8, 202, CARD.w - 16);
    var bar = BE.at(ticks(CARD.w - 16), 8, 214);
    bar.classList.add('bs-fade');
    var lore = BE.at(h('div.bs-lore.bs-fade'), 8, 222, CARD.w - 16);
    [name, title, gate, timer, bar, lore].forEach(function (el) { card.appendChild(el); });
    // the pulsing focus frame of a selected card
    var sel = h('div.bs-selframe');
    card.appendChild(sel);
    card._parts = { frame: frame, port: port, art: art, gate: gate, timer: timer, lore: lore, ribbon: ribbon, sel: sel, boss: b };
    setMode(card, expert);
    card.rig = BE.hover.card(card, { bind: false });
    // idle life: the portrait breathes (scale y about its feet, 2.6-s sine, cards out of phase); Random cycles the four
    // boss colours, 1 s each (§2 S3; The Gleaming One's gold)
    var artBody = BE.body(art, { pivot: '50% 100%', round: false });
    BE.idle(function (t) {
      if (BE.off()) { artBody.set('sy', 1); return; }
      artBody.set('sy', 1 + 0.016 * (0.5 + 0.5 * Math.sin(2 * Math.PI * (t + i * 0.43) / 2.6)));
    }, art);
    if (isR) BE.idle(function (t) { card.style.setProperty('--hunt', D.random.cycle[Math.floor(t / D.random.cycleSeconds) % 4]); }, card);
    return card;
  }
  // the mode-dependent fields: gate counts, timer, lore line or Expert rule, ribbon
  function setMode(card, expert) {
    var p = card._parts, b = p.boss;
    if (b) p.gate.firstChild.textContent = expertize(b.gateChip, expert);
    p.timer.textContent = timerText(expert);
    p.ribbon.style.display = expert ? '' : 'none';
    p.lore.innerHTML = '';
    if (!b) p.lore.appendChild(h('div.BodyLabel.bs-lore-text', { text: D.random.rule }));
    else if (expert) {
      p.lore.appendChild(h('span.MicroWarningLabel', { text: 'EXPERT · ' }));
      p.lore.appendChild(h('span.WarningLabel', { text: b.expertRule }));
    } else p.lore.appendChild(h('span.MutedLabel', { text: b.lore }));
  }
  function setLook(card, cls, on) { card.classList.toggle(cls, !!on); card._parts.frame.classList.toggle(cls, !!on); }

  /* ------------------------------------------------------------------ the detail panel */
  function col(x, w) { return BE.at(h('div.bs-col'), x, 6, w, DETAIL.h - 12); }
  function kv(label, value, color) {
    return h('div.bs-kv', h('span.MutedLabel', { text: label }), h('span.BodyLabel', { text: value, style: color ? { color: color } : null }));
  }
  function renderDetail(box, id, expert) {
    box.innerHTML = '';
    var b = id && id !== 'random' ? D.bosses[id] : null;
    box.className = 'bs-detail-body' + (b ? ' ' + b.hunt : id === 'random' ? ' bs-random' : '');
    var c1 = col(12, 318), c2 = col(344, 240), c3 = col(598, 302);
    [c1, c2, c3].forEach(function (c) { box.appendChild(c); });
    c2.appendChild(U.sectionHeader('THE HUNT'));
    c3.appendChild(U.sectionHeader('RECOMMENDED'));
    if (!id) {
      c1.appendChild(h('div.HeadingLabel', { text: 'Choose your quarry' }));
      c1.appendChild(h('div.BodyLabel.bs-wrap', { text: 'Hover or focus a card to read its hunt. Click or Enter selects it; Enter again, a double-click or Choose Character goes on.' }));
      c1.appendChild(h('div.MicroLabel.bs-keys', { text: 'LEFT/RIGHT CHOOSE · ENTER SELECT · X EXPERT · ESC BACK' }));
      c2.appendChild(h('div.BodyLabel.bs-wrap', { text: 'Every boss: ' + (expert ? '2,400' : '1,200') + ' turns in 6 stages, boss level ' + (expert ? 20 : 15) + ', about ' + (expert ? '60-90' : '30-45') + ' minutes.' }));
      c3.appendChild(h('div.MutedLabel.bs-wrap', { text: 'Each boss names the heroes that suit it, and warns of a hard matchup.' }));
      return;
    }
    var name = b ? b.name : 'Random';
    var head = h('div.bs-headrow', h('span.HeadingLabel', { text: name }));
    head.appendChild(U.chip(b ? b.style : '? RANDOM', { kind: 'tint', color: 'var(--hunt)' }));
    c1.appendChild(head);
    if (b) {
      c1.appendChild(h('div.MutedLabel.bs-wrap.bs-quote', { text: '"' + b.lore + '"' }));
      c1.appendChild(h('div.MicroLabel.bs-sub', { text: 'THE MAP' }));
      c1.appendChild(h('div.BodyLabel.bs-wrap', { text: expertize(b.mapRule, expert) }));
    } else {
      c1.appendChild(h('div.MutedLabel.bs-wrap.bs-quote', { text: D.random.line }));
      c1.appendChild(h('div.BodyLabel.bs-wrap', { text: D.random.rule }));
      c1.appendChild(h('div.bs-gamble', U.glyph('dice', 'var(--gold)'), h('span.GoldLabel', { text: D.random.bonus })));
    }
    c2.appendChild(kv('Boss level', expert ? '20' : '15'));
    c2.appendChild(kv('Expected length', (expert ? (b ? b.lengthExpert : '60-90 min') : (b ? b.length : '30-45 min'))));
    c2.appendChild(kv('Corruption', timerText(expert)));
    c2.appendChild(ticks(240));
    if (expert && b) {
      c2.appendChild(h('div.MicroWarningLabel.bs-sub', { text: 'EXPERT RULE · ' + b.expertName.toUpperCase() }));
      c2.appendChild(h('div.WarningLabel.bs-wrap', { text: b.expertRule }));
    } else if (expert) {
      c2.appendChild(h('div.MicroWarningLabel.bs-sub', { text: 'EXPERT RULE' }));
      c2.appendChild(h('div.WarningLabel.bs-wrap', { text: 'The drawn boss brings its own Expert rule.' }));
    }
    if (!b) { c3.appendChild(h('div.BodyLabel', { text: D.random.recommended })); return; }
    b.recommended.forEach(function (r) {
      var c = D.characters[r.character];
      var row = h('div.bs-rec', h('div.BodyThumb.bs-thumb', BE.art(c.art, { size: 32 })),
        h('div.bs-rec-text', h('span.BodyLabel', { text: c.name + ': ' }), h('span.MutedLabel', { text: b.matchupReasons[r.character] || r.reason })));
      c3.appendChild(row);
    });
    if (b.hardMatchup) {
      var hc = D.characters[b.hardMatchup.character];
      c3.appendChild(h('div.bs-hard', h('span.MicroDangerLabel', { text: 'HARD MATCHUP: ' + hc.name.toUpperCase() + ' ' }), h('span.DangerLabel', { text: b.hardMatchup.reason })));
    } else if (b.recommendedNote) c3.appendChild(h('div.MutedLabel.bs-wrap.bs-note', { text: b.recommendedNote }));
  }

  /* ------------------------------------------------------------------ flights (S23) */
  // a card's clone in the flight layer at its layout rect, carrying its current scale (the hover lift)
  function liftCard(card) {
    var r = BE.rectIn(card), w = card.offsetWidth, hh = card.offsetHeight;
    var sc = r.w / w || 1, cx = r.x + r.w / 2, cy = r.y + r.h / 2;
    var clone = card.cloneNode(true);
    clone.style.left = Math.round(cx - w / 2) + 'px'; clone.style.top = Math.round(cy - hh / 2) + 'px';
    clone.style.transform = ''; clone.style.visibility = ''; clone.style.zIndex = '';
    flightLayer().appendChild(clone);
    card.style.visibility = 'hidden';
    BE.body(clone, { pivot: '50% 50%' }).spring('flyS', 's', K.DEFAULT).snap(sc);
    return clone;
  }

  /* ------------------------------------------------------------------ the screen */
  function build(variant) {
    return function (root, ctx) {
      var live = ctx.live;
      root.classList.add('bs-screen');
      // the chip flying home from Character Selection; leftovers of an interrupted forward flight
      var home = BE.$('[data-flight="boss-home"]', flightLayer());
      BE.$$('[data-flight="boss"]', flightLayer()).forEach(function (n) { n.remove(); });
      var st = {
        expert: variant.expert != null ? variant.expert : (live ? mem.expert : false),
        selected: variant.selected !== undefined ? variant.selected : (live ? mem.chosen : null),
        hovered: null, focused: null, shown: undefined, leaving: false
      };
      if (home) st.selected = home.getAttribute('data-boss');

      // header
      root.appendChild(isStage(BE.at(h('div.TitleLabel.bs-titlebar', { text: 'CHOOSE YOUR QUARRY' }), 24, 8), 'header'));
      var modeChip = isStage(BE.at(h('div.bs-mode'), null, 22), 'header');
      modeChip.style.right = '24px';
      root.appendChild(modeChip);
      function paintMode() {
        modeChip.innerHTML = '';
        modeChip.appendChild(st.expert ? U.chip('EXPERT HUNT · 2,400 TURNS', { kind: 'danger' }) : U.chip('STANDARD HUNT · 1,200 TURNS', { kind: 'quiet' }));
      }
      paintMode();

      // cards
      var cards = {};
      ORDER.forEach(function (id, i) {
        var c = buildCard(id, i, st.expert);
        cards[id] = c;
        root.appendChild(c);
        if (home && id === st.selected) c.style.visibility = 'hidden';   // its chip flies home onto it
        else isStage(c, 'card');
      });

      // detail panel
      var detail = isStage(BE.at(h('div.CardPanel.bs-detail'), DETAIL.x, DETAIL.y, DETAIL.w, DETAIL.h), 'row');
      var detailBody = h('div.bs-detail-body');
      detail.appendChild(detailBody);
      root.appendChild(detail);

      // first-hunt hint
      root.appendChild(isStage(BE.at(h('div.bs-hint', U.glyph('star', 'var(--accent)'), h('span.AccentLabel', { text: D.firstHuntHint })), 24, 483), 'fade'));

      // footer: Expert toggle (X), seed, Back, Choose Character
      var foot = isStage(BE.at(h('div.bs-footer'), 0, FOOT_Y, ctx.W, 21), 'buttons');
      var toggle = U.toggle('EXPERT HUNT', st.expert);
      toggle.classList.add('bs-expert');
      var xcap = U.keycap('X', 'accent');
      var tgWrap = BE.at(h('div.bs-toggle', toggle, xcap), 24, 3);
      foot.appendChild(tgWrap);
      var seed = buildSeed(ctx);
      BE.at(seed, 168, 0);
      foot.appendChild(seed);
      var back = keyed('Back', 'ESC', 'action');
      var choose = keyed('Choose a boss', 'ENTER', 'primary');
      var btns = BE.at(h('div.bs-btns', back, choose), null, 0);
      btns.style.right = '24px';
      foot.appendChild(btns);
      root.appendChild(foot);

      /* --- behaviour --- */
      function want() { return st.hovered || st.focused || st.selected || null; }
      function syncDetail(animate) {
        var id = want();
        if (id === st.shown) return;
        st.shown = id;
        if (animate && !BE.isStatic) M.flip(detail, function () { renderDetail(detailBody, st.shown, st.expert); });
        else renderDetail(detailBody, id, st.expert);
      }
      function setChoose() {
        var on = !!st.selected;
        var was = !choose.classList.contains('disabled');
        choose.classList.toggle('disabled', !on);
        if (on !== was || choose._init == null) {
          var set = function () { choose.querySelector('.label').textContent = on ? 'Choose Character' : 'Choose a boss'; };
          if (choose._init == null || BE.isStatic) set(); else M.flip(choose, set);
          choose._init = true;
        }
      }
      var bobs = {};
      function lift(id, on) {
        var c = cards[id];
        if (on) { c.rig.enter(1); c.style.zIndex = 15; }
        else if (st.selected !== id && st.hovered !== id && st.focused !== id) { c.rig.exit(); c.style.zIndex = ''; }
      }
      function select(id, quiet) {
        if (st.selected && st.selected !== id) {
          var old = cards[st.selected], prev = st.selected;
          setLook(old, 'selected', false);
          if (bobs[prev]) { bobs[prev].stop(); bobs[prev] = null; BE.body(old).set('y', 0); }
          st.selected = null; lift(prev, false);
        }
        st.selected = id;
        if (!id) { setChoose(); syncDetail(!quiet); return; }
        var c = cards[id];
        setLook(c, 'selected', true);
        lift(id, true);
        if (!quiet) c.rig.press();
        bobs[id] = M.selectedBob(c);
        if (c._breath) c._breath.stop();
        c._breath = M.breathe(c._parts.sel, 0.35, 1, 1.2);
        if (live) mem.chosen = id;
        setChoose();
        syncDetail(!quiet);
      }
      function focus(id, quiet) {
        if (st.focused && st.focused !== id) { var f = st.focused; st.focused = null; setLook(cards[f], 'focus', false); lift(f, false); }
        st.focused = id;
        if (id) { setLook(cards[id], 'focus', true); cards[id].rig.enter(1); cards[id].style.zIndex = 16; }
        syncDetail(!quiet);
      }
      function toggleExpert(quiet) {
        st.expert = !st.expert;
        if (live) mem.expert = st.expert;
        var g = toggle.querySelector('.glyph');
        g.className = 'glyph g-checkbox_' + (st.expert ? 'on' : 'off') + ' box';
        g.style.color = st.expert ? 'var(--accent)' : 'var(--border-hi)';
        if (!quiet) toggle.rig.press();
        paintMode();
        if (!quiet && !BE.isStatic) M.pop(modeChip, 'center');
        // every card flips to its new mode (S20), 0.035 s apart, then the detail panel
        ORDER.forEach(function (id, i) {
          var c = cards[id];
          if (quiet || BE.isStatic) { setMode(c, st.expert); return; }
          ctx.after(i * 0.035, function () { M.flip(c, function () { setMode(c, st.expert); }); });
        });
        st.shown = undefined;
        if (quiet || BE.isStatic) syncDetail(false); else ctx.after(0.12, function () { syncDetail(true); });
      }
      function goBack() {
        if (st.leaving) return; st.leaving = true;
        back.rig.press();
        var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(0, 0.35);
        ctx.after(0.06, function () { ctx.go('main_menu', { via: 'swap', dir: 'back' }); });
      }
      function choose_() {
        if (st.leaving) return;
        if (!st.selected) { M.shake(choose, 2); return; }
        st.leaving = true;
        var id = st.selected, c = cards[id];
        BE.session.expert = st.expert;
        BE.session.random = id === 'random';
        // Random: the boss is drawn when the hunt begins (seed fixed first, §3); the mockup draws it now, unseen
        BE.session.boss = id === 'random' ? D.bossOrder[Math.floor(BE.rand() * 4)] : id;
        mem.chosen = id; mem.expert = st.expert;
        c.rig.press();
        choose.rig.press();
        ctx.after(0.09, function () {
          // S23: every card into the flight layer; the chosen one flies to S4's boss chip (driven by S4), the others tumble
          var flyer = null, others = [];
          ORDER.forEach(function (k) {
            var cl = liftCard(cards[k]);
            if (k === id) flyer = cl; else others.push(cl);
          });
          flyer.setAttribute('data-flight', 'boss');
          flyer.setAttribute('data-boss', id);
          flyer.setAttribute('data-px', PORT.x + PORT.s / 2);
          flyer.setAttribute('data-py', PORT.y + PORT.s / 2);
          // only the portrait keeps flying: frame and text fade out (0.15 s)
          var fades = BE.$$('.bs-fade, .bs-selframe, .bs-style', flyer);
          BE.tween({ from: 1, to: 0, dur: 0.15, scope: BE.globalScope, update: function (v) { fades.forEach(function (n) { n.style.opacity = v; }); } });
          M.tumble(others);
          // they fade through the second half of their fall, so Character Selection's own cards read as they land
          others.forEach(function (n, k) {
            var nb = BE.body(n);
            BE.tween({ from: 1, to: 0, delay: 0.35 + 0.03 * k, dur: 0.35, scope: BE.globalScope, update: function (v) { nb.set('opacity', v); } });
          });
          BE.after(1.6, function () { others.forEach(function (n) { n.remove(); }); }, { scope: BE.globalScope });
          ctx.go('character_selection', { via: 'swap', dir: 'forward' });
        });
      }

      ORDER.forEach(function (id) {
        var c = cards[id];
        c.addEventListener('pointerenter', function (e) {
          if (st.leaving) return;
          st.hovered = id;
          var r = c.getBoundingClientRect();
          setLook(c, 'hover', true);
          c.rig.enter(e.clientX < r.left + r.width / 2 ? -1 : 1);
          c.style.zIndex = 20;
          syncDetail(true);
        });
        c.addEventListener('pointerleave', function () {
          if (st.leaving) return;
          if (st.hovered === id) st.hovered = null;
          setLook(c, 'hover', false);
          if (st.selected === id) c.style.zIndex = 15; else if (st.focused !== id) { c.rig.exit(); c.style.zIndex = ''; }
          // a short grace so sliding from card to card makes one flip, not two
          ctx.after(0.06, function () { if (!st.leaving) syncDetail(true); });
        });
        c.addEventListener('pointerdown', function () { if (!st.leaving) c.rig.press(); });
        c.addEventListener('click', function () {
          if (st.leaving) return;
          if (st.selected === id) choose_(); else select(id);
        });
        c.addEventListener('dblclick', function () { if (!st.leaving && st.selected === id) choose_(); });
      });
      var tip = null, tipWait = null;
      function showExpertTip(on) {
        if (tipWait) { tipWait.cancel(); tipWait = null; }
        if (tip) { tip.remove(); tip = null; }
        if (!on) return;
        tip = expertTip();
        root.appendChild(tip);
        // anchored to the toggle's layout rect (the footer may still be springing in)
        U.placeTooltip(tip, { x: 24, y: FOOT_Y + 3, w: tgWrap.offsetWidth, h: 15 }, 'above');
      }
      toggle.addEventListener('click', function () { showExpertTip(false); toggleExpert(); });
      toggle.addEventListener('pointerenter', function () { tipWait = ctx.after(0.4, function () { tipWait = null; showExpertTip(true); }); });
      toggle.addEventListener('pointerleave', function () { showExpertTip(false); });
      back.addEventListener('click', goBack);
      choose.addEventListener('click', choose_);
      ctx.onKey(function (e) {
        if (st.leaving) return false;
        var k = e.key;
        if (k === 'ArrowLeft' || k === 'ArrowRight') {
          var cur = st.focused || st.selected, i = cur ? ORDER.indexOf(cur) : -1;
          i = i < 0 ? (k === 'ArrowRight' ? 0 : ORDER.length - 1) : (i + (k === 'ArrowRight' ? 1 : -1) + ORDER.length) % ORDER.length;
          focus(ORDER[i]);
          return true;
        }
        if (k === 'Enter') {
          if (st.focused && st.focused !== st.selected) select(st.focused);
          else choose_();
          return true;
        }
        if (k === 'x' || k === 'X') { toggleExpert(); return true; }
        if (k === 'Escape') { goBack(); return true; }
        return false;
      });

      // the forced looks of the state
      if (st.selected) select(st.selected, true);
      if (variant.hover) {
        st.hovered = variant.hover; setLook(cards[variant.hover], 'hover', true); cards[variant.hover].rig.enter(1); cards[variant.hover].style.zIndex = 20;
        var hr = cards[variant.hover];
        root.appendChild(U.cursor('hand', parseInt(hr.style.left, 10) + 118, CARD.y + 96));
      }
      if (variant.focus) focus(variant.focus, true);
      setChoose();
      syncDetail(false);
      if (variant.expertTip) {
        toggle.rig.enter(1); toggle.classList.add('hover');
        ctx.after(0.75, function () { showExpertTip(true); });
        root.appendChild(U.cursor('hand', 36, FOOT_Y + 10));
      }
      ctx.parts = { cards: cards, detail: detail, home: home, st: st };
    };
  }

  // the seed field: collapsed "Seed: random"; a click opens an 8-hex-digit field with Clear (§2 S3, §3)
  function buildSeed(ctx) {
    var wrap = h('div.bs-seed');
    var value = '';
    var closed = h('button.PixelLineEdit.bs-seedbtn', { type: 'button' }, U.glyph('dice', 'var(--text-muted)'), h('span.label', { text: 'Seed: random' }));
    BE.hover.small(closed, { content: '.label' });
    var input = h('input.PixelLineEdit.bs-seedin', { attrs: { maxlength: '9', spellcheck: 'false', placeholder: 'XXXX-XXXX' } });
    var clear = U.button('Clear', { kind: 'action' });
    var open = h('div.bs-seedopen', input, clear);
    open.style.display = 'none';
    wrap.appendChild(closed); wrap.appendChild(open);
    function show(o) {
      closed.style.display = o ? 'none' : '';
      open.style.display = o ? '' : 'none';
      if (o) { input.value = value; input.focus(); M.pop(open, 'left'); } else { closed.querySelector('.label').textContent = 'Seed: ' + (value || 'random'); M.pop(closed, 'left'); }
    }
    closed.addEventListener('click', function () { show(true); });
    input.addEventListener('input', function () {
      var v = input.value.toUpperCase().replace(/[^0-9A-F]/g, '').slice(0, 8);
      input.value = v.length > 4 ? v.slice(0, 4) + '-' + v.slice(4) : v;
      input.classList.toggle('bs-bad', v.length > 0 && v.length < 8);
    });
    input.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' || e.key === 'Escape') { e.stopPropagation(); var v = input.value.replace('-', ''); value = v.length === 8 ? input.value : ''; show(false); }
    });
    clear.addEventListener('click', function () { value = ''; show(false); });
    return wrap;
  }

  // §2 S3 / §3: what Expert changes (every item of the Expert table, paired onto 7 lines so the cards stay visible)
  function expertTip() {
    var t = D.modes.expert.tooltip;
    var lines = [t[0] + ' · ' + t[8], t[1], t[2], t[3], t[4] + ' · ' + t[5], t[6], t[7]];
    return U.tooltip({ title: 'Expert Hunt', subtitle: 'WHAT CHANGES · OFF BY DEFAULT', w: 236,
      sections: [lines.map(function (s) { return '· ' + s.charAt(0).toUpperCase() + s.slice(1); })],
      footer: 'X OR CLICK: TOGGLE' });
  }

  /* ------------------------------------------------------------------ entrance */
  function enter(ctx) {
    var bd = ctx.backdrop(); if (bd && bd.dim) bd.dim(DIM, 0.35);
    var p = ctx.parts;
    if (!p) return;
    // Back from Character Selection: the boss chip flies home onto its card (S23 mirrored), which then pops
    if (p.home) {
      var clone = p.home, id = clone.getAttribute('data-boss'), card = p.cards[id];
      var r = { x: parseInt(card.style.left, 10) + PORT.x, y: CARD.y + PORT.y, w: PORT.s, h: PORT.s };
      var cr = BE.rectIn(clone);
      var b = BE.body(clone, { pivot: '50% 50%' });
      b.spring('flyX', 'x', K.DEFAULT).setTarget(r.x + r.w / 2 - (cr.x + cr.w / 2), true);
      b.spring('flyY', 'y', K.DEFAULT).setTarget(r.y + r.h / 2 - (cr.y + cr.h / 2), true);
      b.spring('flyS', 's', K.DEFAULT).setTarget(PORT.s / clone.offsetWidth, true);
      ctx.after(BE.off() ? 0 : 0.62, function () {
        clone.remove();
        card.style.visibility = '';
        M.pop(card, 'center', 4);
      });
    }
  }

  var CAP = ' Every §2 card field (portrait in a boss-colour frame with idle breathing, hunt-style tag, name and title, gate chip, corruption timer with its 6-tick bar, lore line), the detail panel (lore, map rule, boss level, expected length, recommended heroes, red hard-matchup line), the EXPERT HUNT toggle (X), the collapsed seed field, Back and Choose Character. Motion: S16 swap + S17 staging, S9 card springs, S20 detail flips, S23 flight into Character Selection.';
  BE.screen({
    num: 2, slug: 'boss_selection', title: 'Boss Selection (S3)', arrive: 'swap', live: 'none_selected', backdrop: 'camp',
    states: [
      { id: 'none_selected', label: 'None selected', caption: 'No card selected: Choose Character disabled ("Choose a boss"), the detail panel invites a choice.' + CAP,
        build: build({ selected: null }), enter: enter },
      { id: 'glacius_hovered', label: 'Glacius hovered', caption: 'Glacius hovered: DH card spring to 1.2 (peaks 1.246), the detail panel shows Glacius (boss level 15, 30-45 min, Warden flagged as a hard matchup).' + CAP,
        build: build({ selected: null, hover: 'glacius' }), enter: enter },
      { id: 'glacius_selected', label: 'Glacius selected', caption: 'Glacius selected: the card stays lifted (1.2), pulsing focus frame, 2-px bob; Choose Character enabled.' + CAP,
        build: build({ selected: 'glacius' }), enter: enter },
      { id: 'random_focused', label: 'Random focused', caption: 'Random focused (keyboard): the card back cycling the four boss colours (1 s each), "Let fate pick your quarry.", Hunter\'s Gamble +10 % XP and gold, "Any hero."' + CAP,
        build: build({ selected: null, focus: 'random' }), enter: enter },
      { id: 'expert_on', label: 'Expert on', caption: 'EXPERT HUNT on (X): every card shows the EXPERT ribbon, the 2,400-turn timer, its counts for 4 structures and its Expert rule; the detail panel adds boss level 20, 60-90 min and the Expert rule; the toggle\'s tooltip lists what changes. Pyraxis selected (its Expert rule: 4 raids, Fire Imps guard the hoard).' + CAP,
        build: build({ selected: 'pyraxis', expert: true, expertTip: true }), enter: enter }
    ]
  });
})();
