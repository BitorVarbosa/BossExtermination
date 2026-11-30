/* =====================================================================================================================
   Screen 26 · Messages window (P) (GDD §15.2 H16, §15.4, §15.9 row 26; DD messages_window.gd, UI_DESIGN 4.14).
   DD's in-run window in the LEFT dock, 280 × (H − 16), beside scenario A's live run: every line of the hunt's message
   log, up to 500 (DD MessageLog: the oldest dropped past the cap), with a dim "- Turn N -" separator before each
   round, plain second-person sentences in their tones: combat text, `danger` hits on you, `warning`, `loot` gold,
   `success` heals, `xp` progress, and BE's two: `hunt` (Lair Intel, boss structures, the boss) and quests (`accent`).
   Identical lines among the last three merge " ×N" (muted). A ListScrollBar on the right; the NEW badge (BadgeNew +
   an arrow) under the last whole line, left of the footer hints, while the view is scrolled up and new lines arrive; the key-hint footer.
   The 500 lines are generated for scenario A's 412 turns: §3's arrival line, the quests of §13 (Meat for the Camp done
   on turn 141, Thin the Owlbears, Proof of the Shadow, Ore for the Forge), region discoveries with §10.3's XP, the
   Frozen Caravan (Lair Intel 1), the Harrowgate obelisk shattered on turn 298 (Lair Intel 2), the stage changes, level
   ups, and fights in between; the newest lines are the sidebar log's.
   Motion (§16.11): DD's window motion only (Inspect and Messages keep the frame: fade 0.08 s + SNAP from 4 px); the
   NEW badge pops (S11) and hops; the close button and the badge spring like small controls (S10). Live: the wheel
   scrolls 3 lines, PgUp / PgDn (in the mockup numpad 9 / 3: the navigator keeps PgUp / PgDn) a page, ↑ ↓ a line, a click on NEW (or End) springs back to the newest line, P / Esc
   closes.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  function need(src, ok) {
    if (!ok() && !document.querySelector('script[src="' + src + '"]')) { var s = document.createElement('script'); s.src = src; s.async = false; document.head.appendChild(s); }
  }
  need('js/hud.js', function () { return !!BE.hud; });
  var h = BE.h, U = BE.ui, M = BE.motion;
  var LINE = 15, KEEP = 500;

  /* =================================================================== the hunt's log (scenario A, turns 0-412) */
  var TONE = { combat: 'BodyLabel', danger: 'DangerLabel', warn: 'WarningLabel', loot: 'GoldLabel', heal: 'SuccessLabel', xp: 'XpLabel',
    hunt: 'HuntLabel', quest: 'AccentLabel', info: 'InfoLabel', muted: 'MutedLabel' };
  // fixed beats: turn -> [[text, tone], ...]
  var FIX = {
    0: [['You reach the Hunter\'s Camp. Beyond the Heartland, Glacius, the Rimeback, sleeps behind three stones of frost. 1,200 turns remain.', 'hunt']],
    3: [['Quest accepted: Meat for the Camp.', 'quest']],
    18: [['You discover Fernhollow Wood. (+5 XP)', 'xp']],
    27: [['You reach level 2. (Strength +1, Vitality +1)', 'xp']],
    31: [['You inspect the Frozen Caravan. A wagon frozen solid in high summer. Claw marks the size of shields. (+5 XP)', 'hunt'], ['Lair Intel 1/3: the Frozen Wastes are marked on your map.', 'hunt']],
    44: [['Quest accepted: Thin the Owlbears.', 'quest']],
    53: [['You open Marta\'s stall.', 'combat'], ['You buy a Health Potion for 18 gold.', 'loot']],
    64: [['You reach level 3. (Dexterity +1, Strength +1) You learned Bloodthirst!', 'xp']],
    96: [['You discover Rookhill Highlands. (+6 XP)', 'xp']],
    118: [['You reach level 4. (Vitality +1, Strength +1)', 'xp']],
    126: [['You drink from Fernhollow Spring: fully restored.', 'heal']],
    141: [['Quest complete: Meat for the Camp. +34 XP, +48 gold, Keen Short Bow.', 'quest']],
    163: [['You discover Harrowgate Heights. (+8 XP)', 'xp']],
    168: [['You see a Frost Obelisk. Two Frost Owlbears guard it.', 'hunt']],
    172: [['Quest accepted: Proof of the Shadow.', 'quest']],
    176: [['You reach level 5. (Vitality +1, Dexterity +1) You learned Charge!', 'xp']],
    200: [['Stage 2 of 6: Glacius\'s scales harden. 1,000 turns left.', 'warn']],
    238: [['You reach level 6. (Strength +1, Vitality +1)', 'xp']],
    281: [['You stop: a Frost Owlbear comes into view.', 'combat']],
    282: [['You strike the Frost Obelisk for 24. Its guards wake!', 'hunt'], ['The Frost Obelisk\'s aura chills you. (Chilled ×1)', 'warn']],
    283: [['You hit the Frost Owlbear for 22.', 'combat'], ['The Frost Owlbear\'s Maul hits you for 11.', 'danger']],
    284: [['Shield Bash hits the Frost Owlbear for 23. It is stunned.', 'combat'], ['The Frost Obelisk\'s aura chills you. (Chilled ×1)', 'warn']],
    285: [['You hit the Frost Owlbear for 21.', 'combat'], ['Bloodthirst heals you for 3.', 'heal']],
    286: [['You slay the Frost Owlbear. (+9 XP)', 'xp'], ['The second Frost Owlbear\'s Maul hits you for 12.', 'danger']],
    287: [['You drink the Health Potion. (+32 HP)', 'heal']],
    288: [['You hit the Frost Owlbear for 24.', 'combat'], ['The Frost Owlbear\'s Maul misses you.', 'combat']],
    289: [['You hit the Frost Owlbear for 22.', 'combat'], ['Bloodthirst heals you for 3.', 'heal'], ['The Frost Owlbear\'s Maul hits you for 11.', 'danger']],
    290: [['You slay the Frost Owlbear. (+9 XP)', 'xp']],
    291: [['You strike the Frost Obelisk for 23.', 'hunt'], ['The Frost Obelisk\'s aura chills you. (Chilled ×1)', 'warn']],
    292: [['You strike the Frost Obelisk for 23.', 'hunt']],
    293: [['You strike the Frost Obelisk for 23.', 'hunt']],
    294: [['You strike the Frost Obelisk for 23.', 'hunt']],
    295: [['You strike the Frost Obelisk for 23.', 'hunt'], ['The Frost Obelisk\'s aura chills you. (Chilled ×1)', 'warn']],
    296: [['You strike the Frost Obelisk for 23.', 'hunt']],
    297: [['You strike the Frost Obelisk for 23.', 'hunt']],
    298: [['Frost Obelisk shattered (1/3)! (+19 XP)', 'hunt'], ['Lair Intel 2/3: the Frost Obelisks are marked on your map.', 'hunt']],
    299: [['The cold lifts from Harrowgate Heights.', 'muted']],
    304: [['You drink from Harrowgate Spring: fully restored.', 'heal']],
    318: [['You pick up a Rime Shard. (Rime Shards 1/3)', 'quest']],
    331: [['You reach level 7. (Strength +1, Vitality +1)', 'xp']],
    352: [['You discover Stonewatch Fells. (+6 XP)', 'xp']],
    368: [['Quest accepted: Ore for the Forge.', 'quest']],
    400: [['Stage 3 of 6: Rivers freeze in their beds. 800 turns left.', 'warn']]
  };
  // the newest rounds, ending with the sidebar log's seven lines (screen 5)
  var TAIL = [
    [395, 'You hit the Troglodyte Miner for 22. It is provoked!', 'warn'], [395, 'The Troglodyte Miner\'s Pick hits you for 6.', 'danger'],
    [396, 'Shield Bash hits the Troglodyte Miner for 21. It is stunned.', 'combat'],
    [397, 'You hit the Troglodyte Miner for 23.', 'combat'], [397, 'Bloodthirst heals you for 3.', 'heal'],
    [398, 'You slay the Troglodyte Miner. (+6 XP)', 'xp'], [398, 'The Troglodyte Miner drops 2 Iron Ore and 14 gold.', 'loot'],
    [399, 'You pick up 14 gold.', 'loot'], [399, 'You stop: an Owlbear comes into view.', 'combat'],
    [401, 'You hit the Owlbear for 21. It is provoked!', 'warn'], [401, 'The Owlbear\'s Maul hits you for 8.', 'danger'],
    [402, 'Shield Bash hits the Owlbear for 22. It is stunned.', 'combat'],
    [403, 'You hit the Owlbear for 20.', 'combat'], [403, 'Bloodthirst heals you for 3.', 'heal'],
    [404, 'You hit the Owlbear for 19.', 'combat'], [404, 'The Owlbear enrages!', 'warn'], [404, 'The Owlbear\'s Maul hits you for 12.', 'danger'],
    [405, 'You hit the Owlbear for 18.', 'combat'], [405, 'The Owlbear\'s Maul misses you.', 'combat'],
    [408, 'The Owlbear\'s Maul hits you for 11.', 'danger'],
    [409, 'You eat the Bread. (Nourished ×5)', 'heal'],
    [410, 'You pick up 2 Iron Ore. (Iron Ore 2/4)', 'quest'],
    [411, 'You slay the Owlbear. (+7 XP) Thin the Owlbears 3/3: return to Huntmaster Kessa.', 'quest'], [411, 'You stop: an Ogre Brute comes into view.', 'combat'],
    [412, 'The Ogre Brute notices you!', 'warn'], [412, 'The Skull Spider loses track of you.', 'combat'], [412, 'The Ogre Brute\'s Slam hits you for 9.', 'danger']
  ];
  // the fights in between (by turn: the creatures of the regions the route crossed)
  var FOES = [
    { to: 60, list: [['Giant Rat', 'Bite', 4, 5], ['Wild Boar', 'Gore', 6, 5], ['Skull Spider', 'Venom Fang', 3, 4], ['Rat King', 'Bite', 5, 6]] },
    { to: 160, list: [['Owlbear', 'Maul', 8, 6], ['Skull Spider', 'Venom Fang', 3, 4], ['Rat King', 'Bite', 5, 6], ['Shadow Wraith', 'Chill Touch', 7, 6]] },
    { to: 300, list: [['Frost Owlbear', 'Maul', 11, 8], ['Porcelain Marionette', 'Needle', 7, 8], ['Ogre Brute', 'Slam', 9, 8], ['Red Wizard', 'Firebolt', 8, 7]] },
    { to: 395, list: [['Troglodyte Miner', 'Pick', 6, 6], ['Ogre Brute', 'Slam', 9, 8], ['Owlbear', 'Maul', 8, 7], ['Red Wizard', 'Firebolt', 8, 7], ['Rat King', 'Bite', 5, 6]] }
  ];
  var CACHE = null;
  function genLog() {
    if (CACHE) return CACHE;
    var rnd = BE.rng(BE.hash('messages:A:7F3A-92C1')), out = [];
    function add(turn, t, tone) {   // DD MessageLog: a line identical to one of the last three merges " ×N"
      for (var k = out.length - 1; k >= Math.max(0, out.length - 3); k--) if (out[k].t === t && out[k].tone === tone) { out[k].n++; return; }
      out.push({ turn: turn, t: t, tone: tone || 'combat', n: 1 });
    }
    var mode = 'travel', left = 3, foe = null, lvl = 1, gold = 0;
    for (var turn = 0; turn < 395; turn++) {
      if (FIX[turn]) { FIX[turn].forEach(function (l) { add(turn, l[0], l[1]); }); if (/level (\d+)/.test(FIX[turn][0][0])) lvl = +RegExp.$1; continue; }
      if (left-- <= 0) {
        var r = rnd();
        mode = r < 0.76 ? 'fight' : r < 0.86 ? 'rest' : 'travel';
        left = mode === 'fight' ? 4 + Math.floor(rnd() * 6) : mode === 'rest' ? 3 + Math.floor(rnd() * 4) : 1 + Math.floor(rnd() * 4);
        if (mode === 'fight') {
          var pool = FOES.filter(function (f) { return turn < f.to; })[0].list, f0 = pool[Math.floor(rnd() * pool.length)];
          foe = { name: f0[0], atk: f0[1], dmg: f0[2], xp: f0[3] };
          add(turn, 'You stop: ' + (/^[AEIOU]/.test(foe.name) ? 'an ' : 'a ') + foe.name + ' comes into view.', 'combat');
          continue;
        }
        if (mode === 'rest') { add(turn, 'You rest.', 'muted'); continue; }
      }
      var base = 17 + lvl;
      if (mode === 'fight') {
        var a = rnd();
        if (left === 0) {
          add(turn, 'You slay the ' + foe.name + '. (+' + foe.xp + ' XP)', 'xp');
          if (rnd() < 0.55) { var g = 3 + Math.floor(rnd() * 14); gold += g; add(turn, 'You pick up ' + g + ' gold.', 'loot'); }
          else if (rnd() < 0.3) add(turn, 'You pick up ' + (foe.name === 'Wild Boar' ? 'Raw Meat.' : rnd() < 0.5 ? 'a Health Potion.' : 'Bread.'), 'loot');
          continue;
        }
        if (a < 0.16) add(turn, 'Shield Bash hits the ' + foe.name + ' for ' + (base + Math.floor(rnd() * 5)) + '. It is stunned.', 'combat');
        else if (a < 0.24 && lvl >= 5) add(turn, 'You charge the ' + foe.name + ' and hit it for ' + (base * 1.5 + Math.floor(rnd() * 6) | 0) + '.', 'combat');
        else if (a < 0.32) add(turn, 'You miss the ' + foe.name + '.', 'combat');
        else {
          add(turn, 'You hit the ' + foe.name + ' for ' + (base + Math.floor(rnd() * 7) - 2) + '.', 'combat');
          if (lvl >= 3 && rnd() < 0.45) add(turn, 'Bloodthirst heals you for ' + (2 + Math.floor(rnd() * 3)) + '.', 'heal');
        }
        var b = rnd();
        if (b < 0.55) add(turn, 'The ' + foe.name + '\'s ' + foe.atk + ' hits you for ' + Math.max(1, foe.dmg + Math.floor(rnd() * 5) - 2) + '.', 'danger');
        else if (b < 0.85) add(turn, 'The ' + foe.name + '\'s ' + foe.atk + ' misses you.', 'combat');
      } else if (mode === 'rest') {
        if (left === 0) add(turn, 'You rest for ' + (6 + Math.floor(rnd() * 12)) + ' turns: +' + (4 + Math.floor(rnd() * 9)) + ' HP.', 'heal');
      } else if (rnd() < 0.18) add(turn, rnd() < 0.5 ? 'You pick up ' + (2 + Math.floor(rnd() * 9)) + ' gold.' : 'You find nothing of use here.', rnd() < 0.5 ? 'loot' : 'muted');
    }
    for (var tt = 395; tt <= 412; tt++) {
      (FIX[tt] || []).forEach(function (l) { add(tt, l[0], l[1]); });
      TAIL.forEach(function (l) { if (l[0] === tt) add(l[0], l[1], l[2]); });
    }
    CACHE = out.slice(-KEEP);
    return CACHE;
  }

  /* =================================================================== the window */
  function shell(o) {
    var win = U.gameWindow({ dock: 'left', w: o.w, h: o.h, title: o.title, focused: o.focused });
    win.classList.add('ms-win');
    var bar = win.bar, lab = bar.firstChild;
    lab.parentNode.insertBefore(U.keycap(o.key), lab.nextSibling);
    if (o.counter) bar.insertBefore(h('span.MicroLabel.ms-counter', { text: o.counter }), bar.querySelector('.bar-close'));
    var content = BE.at(h('div.ms-content'), 5, 5, o.w - 20, o.h - 36);
    win.body.appendChild(content);
    win.content = content;
    return win;
  }
  function build(root, ctx, o) {
    o = o || {};
    root.classList.add('ms-screen', 'hunt-glacius');
    var hud = null, WH = ctx.H - 16;
    if (BE.hud) hud = BE.hud.render(root, { scenario: 'A', size: ctx.W + 'x' + ctx.H, docks: { left: 280 }, quiet: true, passive: true });
    else BE.warn('messages: js/hud.js is not loaded');
    var layer = hud ? hud.layers.windows : root;
    var log = genLog();
    var win = shell({ w: 280, h: WH, title: 'Messages', key: 'P', counter: log.length + ' lines', focused: true });
    win.style.pointerEvents = 'auto';
    layer.appendChild(win);
    var cw = 260, chH = WH - 36, viewH = chH - 11 - 2;
    viewH = Math.floor(viewH / LINE) * LINE;   // whole 15-px lines only
    var view = BE.at(h('div.ms-view'), 0, 0, cw - 9, viewH);
    var body = h('div.ms-body');
    view.appendChild(body);
    var sb = BE.at(h('div.ListScrollBar.ms-sb'), cw - 6, 0, 6, viewH), grab = h('div.grabber');
    sb.appendChild(grab);
    win.content.appendChild(view); win.content.appendChild(sb);
    var foot = BE.at(h('div.MicroLabel.ms-foot', { text: 'PGUP/PGDN SCROLL · ESC CLOSE' }), 0, chH - 11, cw, 11);
    win.content.appendChild(foot);
    // the paragraphs: "- Turn N -" before each round, then its lines (merged ones " ×N")
    var last = null, rows = 0, turnTop = {};
    log.forEach(function (l) {
      if (l.turn !== last) { body.appendChild(h('div.DimLabel.ms-sep', { text: '- Turn ' + l.turn + ' -' })); last = l.turn; }
      var p = h('div.ms-line.' + (TONE[l.tone] || 'BodyLabel'), { text: l.t });
      if (l.n > 1) p.appendChild(h('span.MutedLabel', { text: ' ×' + l.n }));
      body.appendChild(p);
    });
    var badge = h('div.ms-new', U.chip('New', { kind: 'new' }), U.glyph('arrow_s', 'var(--success)'));
    // in the band between the last whole line and the footer, at its left (the footer's hints are right-aligned), so it
    // never covers the newest visible line
    BE.at(badge, 0, viewH + 1);
    badge.style.display = 'none';
    badge.rig = BE.hover.small(badge, { content: '.BadgeNew' });
    win.content.appendChild(badge);
    var S = { ctx: ctx, root: root, hud: hud, win: win, view: view, body: body, sb: sb, grab: grab, badge: badge, viewH: viewH, top: 0 };
    ctx.ms = S;
    S.max = function () { return Math.max(0, body.offsetHeight - viewH); };
    S.set = function (y) {
      S.top = Math.max(0, Math.min(S.max(), Math.round(y / LINE) * LINE));
      body.style.transform = 'translateY(' + (-S.top) + 'px)';
      var total = body.offsetHeight || 1, gh = Math.max(16, Math.round(viewH * viewH / total));
      grab.style.height = gh + 'px';
      grab.style.top = Math.round((viewH - gh) * (S.max() ? S.top / S.max() : 1)) + 'px';
      if (S.top >= S.max()) showBadge(S, false);
    };
    // where a turn's separator sits (for the scrolled-up state)
    Array.prototype.forEach.call(body.children, function (el) { var m = /- Turn (\d+) -/.exec(el.textContent); if (m && turnTop[m[1]] == null) turnTop[m[1]] = el.offsetTop; });
    S.turnTop = turnTop;
    S.set(o.scrollTurn != null ? (turnTop[o.scrollTurn] || 0) : S.max());
    if (o.scrollTurn != null) showBadge(S, true, true);
    void rows;
    wire(S);
    return S;
  }
  function showBadge(S, on, quiet) {
    var was = S.badge.style.display !== 'none';
    S.badge.style.display = on ? '' : 'none';
    if (on && !was && !quiet) { M.pop(S.badge, 'below'); M.hop(S.badge); }
  }
  // scroll to a line on DD's whole lines; `spring`: glide there on a DD SNAP-like tween (the NEW badge's jump)
  function scrollTo(S, y, glide) {
    if (!glide || BE.off()) { S.set(y); return; }
    var from = S.top, to = Math.max(0, Math.min(S.max(), y));
    BE.tween({ from: from, to: to, dur: 0.25, ease: BE.ease.outCubic, update: function (v) { S.top = v; S.body.style.transform = 'translateY(' + (-Math.round(v)) + 'px)'; }, done: function () { S.set(to); } });
  }
  function wire(S) {
    var ctx = S.ctx, page = S.viewH - LINE;
    S.view.addEventListener('wheel', function (e) { e.preventDefault(); S.set(S.top + (e.deltaY > 0 ? 3 : -3) * LINE); }, { passive: false });
    S.badge.addEventListener('click', function () { if (S.badge.rig) S.badge.rig.press(); scrollTo(S, S.max(), true); });
    var close = S.win.bar.querySelector('.bar-close');
    if (close) close.addEventListener('click', function () { closeWin(S); });
    // the window pages with PageUp / PageDown: claim them so they reach the handler below before the navigator
    // (Shift+PgUp / Shift+PgDn still page the navigator; an unhandled page key still does)
    ctx.wantsPageKeys = true;
    ctx.onKey(function (e) {
      if (!S.win.isConnected || S.closing) return false;
      // DD: the page keys and the diagonal keys (numpad 9 / 7 up, 3 / 1 down) scroll by page
      if (e.key === 'PageUp' || e.code === 'Numpad9' || e.code === 'Numpad7') { S.set(S.top - page); return true; }
      if (e.key === 'PageDown' || e.code === 'Numpad3' || e.code === 'Numpad1') { S.set(S.top + page); return true; }
      if (e.key === 'ArrowUp') { S.set(S.top - LINE); return true; }
      if (e.key === 'ArrowDown') { S.set(S.top + LINE); return true; }
      if (e.key === 'End') { scrollTo(S, S.max(), true); return true; }
      if (e.key === 'Home') { S.set(0); return true; }
      if (e.key === 'Escape' || e.key === 'p' || e.key === 'P') { closeWin(S); return true; }
      return false;
    });
  }
  function closeWin(S) {
    if (S.closing) return; S.closing = true;
    M.windowClose(S.win, function () { S.win.style.visibility = 'hidden'; if (S.ctx.live) S.ctx.go('in_run_hud', { via: 'cut' }); });
  }
  function enter(ctx, o) {
    var S = ctx.ms; if (!S) return;
    o = o || {};
    M.windowOpen(S.win);   // DD: Inspect and Messages open with the frame only (fade 0.08 s + SNAP from 4 px)
    if (o.newLine) {
      // a new line arrives while the view is scrolled up: it is appended below, the view stays, NEW pops (S11) and hops
      BE.after(0.45, function () {
        S.body.appendChild(h('div.DimLabel.ms-sep', { text: '- Turn 413 -' }));
        S.body.appendChild(h('div.ms-line.DangerLabel', { text: 'The Ogre Brute\'s Slam hits you for 9.' }));
        var keep = S.top; S.set(keep);
        S.badge.style.display = 'none';
        showBadge(S, true);
      });
      BE.after(0.9, function () {
        var r = BE.rectIn(S.badge, S.root);
        S.root.appendChild(U.cursor('hand', Math.round(r.x + 16), Math.round(r.y + 7)));
        if (S.badge.rig) S.badge.rig.show('hover');
      });
    }
  }

  var CAP = ' DD window in the LEFT dock, 280 × (H − 16) = 280 × 524, beside scenario A\'s live run (the free rect and camera follow it). "MESSAGES · P" with its line count; "- Turn N -" separators in text_dim; tones: hunt (Lair Intel, the obelisk, the boss), quests accent, danger hits, warning, gold loot, success heals, XP progress; merged repeats " ×N"; the ListScrollBar; footer "PGUP/PGDN SCROLL · ESC CLOSE". R replays the opening (DD: fade 0.08 s + SNAP 4 px, frame only); live: wheel 3 lines, numpad 9 / 3 a page (the navigator keeps PgUp / PgDn), ↑ ↓ a line, End or NEW back to the newest line, P / Esc closes.';
  BE.screen({
    num: 26, slug: 'messages', title: 'Messages window (P)', arrive: 'none', live: 'log',
    states: [
      { id: 'log', label: '500-line log, newest lines',
        caption: 'The window opens on the newest lines (DD follows the end): turn 395-412, the Troglodyte Miner and Owlbear fights, "Stage 3 of 6: Rivers freeze in their beds. 800 turns left." (warning), Iron Ore 2/4 and "You slay the Owlbear. (+7 XP) Thin the Owlbears 3/3: return to Huntmaster Kessa." (quests accent), and the sidebar log\'s last lines (the Ogre Brute notices you, its Slam hits you for 9). The scroll bar\'s grabber sits at the bottom of 500 lines.' + CAP,
        build: function (root, ctx) { build(root, ctx, {}); },
        enter: function (ctx) { enter(ctx, {}); } },
      { id: 'scrolled', label: 'Scrolled back + NEW badge',
        caption: 'Scrolled back to turn 285: the end of the Frost Owlbear fight at the Harrowgate obelisk (Bloodthirst heals in success, the Maul hits in danger, "(+9 XP)" in the XP colour), the obelisk struck seven times (merged " ×7") and its aura " ×2", then "Frost Obelisk shattered (1/3)! (+19 XP)" and "Lair Intel 2/3: the Frost Obelisks are marked on your map." in the hunt colour, the cold lifting from Harrowgate Heights, the next fight. A new line arrives below while the view stays: the NEW badge pops (S11) and hops; the pointer is on it (a click springs back to the newest line).' + CAP,
        build: function (root, ctx) { build(root, ctx, { scrollTurn: 285 }); },
        enter: function (ctx) { enter(ctx, { newLine: true }); } }
    ]
  });
})();
