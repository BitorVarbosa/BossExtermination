/* =====================================================================================================================
   Boss Extermination mockups: the page (stage + layers), rendering states, the live flow controller, the navigator,
   keys and deep links.
   Navigator keys: [ ] states · PageUp / PageDown screens · R replay the entrance · M Interface motion Full/Calm/Off ·
   N show/hide the navigator. Deep link: index.html#s=<screen>&st=<state index>; ?shot=1 hides the navigator;
   ?static=1 settles all motion; ?scale=N; ?motion=calm.
   SHARED FILE: screen agents never edit it.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, M = BE.motion;

  /* ------------------------------------------------------------------ the live flow (§2 screen flow) */
  // slug -> {next|back|esc|...: [targetSlug, {via, dir, state}]}. The TODO stubs show Back/Continue from this table;
  // built screens call ctx.go(...) themselves.
  BE.flowMap = {
    boot: { next: ['main_menu', { via: 'curtain', emblem: 'title' }] },
    main_menu: { play: ['boss_selection', { via: 'swap', dir: 'forward' }], settings: ['settings', { via: 'swap', dir: 'forward' }], help: ['help', { via: 'swap', dir: 'forward' }] },
    boss_selection: { next: ['character_selection', { via: 'swap', dir: 'forward' }], back: ['main_menu', { via: 'swap', dir: 'back' }], nextLabel: 'Choose Character' },
    character_selection: { next: ['hunt_start', { via: 'curtain', emblem: 'boss' }], back: ['boss_selection', { via: 'swap', dir: 'back' }], nextLabel: 'Begin Hunt' },
    hunt_start: { next: ['in_run_hud', { via: 'cut' }] },
    in_run_hud: { esc: ['pause', { via: 'popup' }] },
    pause: { back: [null, { via: 'close' }], quit: ['main_menu', { via: 'curtain', emblem: 'title' }], abandon: ['run_summary', { via: 'curtain' }], nextLabel: 'Resume' },
    victory: { next: ['run_summary', { via: 'curtain' }] },
    defeat: { next: ['run_summary', { via: 'curtain' }] },
    settings: { back: ['main_menu', { via: 'swap', dir: 'back' }] },
    help: { back: ['main_menu', { via: 'swap', dir: 'back' }] },
    run_summary: { next: ['hunt_start', { via: 'curtain' }], back: ['main_menu', { via: 'swap', dir: 'back' }], nextLabel: 'Hunt Again' }
  };

  /* ------------------------------------------------------------------ page structure */
  var L = {};   // layers
  function buildPage() {
    var host = h('div#be-host');
    var stage = h('div#stage', { attrs: { tabindex: '-1' } });
    L.backdrop = h('div#be-backdrop.be-layer');
    L.screens = h('div#be-screens.be-layer');
    L.overlay = h('div#be-overlay.be-layer');
    L.flight = h('div#be-flight.be-layer');
    L.curtain = h('div#be-curtain.be-layer');
    [L.backdrop, L.screens, L.overlay, L.flight, L.curtain].forEach(function (l) { stage.appendChild(l); });
    host.appendChild(stage);
    document.body.appendChild(host);
    document.body.appendChild(h('pre#be-errors'));
    BE.stage.el = stage;
    if (BE.isShot) { host.style.left = '0px'; host.style.top = '0px'; }
    window.addEventListener('resize', BE.layout);
  }

  /* ------------------------------------------------------------------ rendering */
  // cur: the screen on the base layer; stack: popups above it ({screen, state, root, scope, ctx})
  var cur = null, stack = [], backdrop = { key: null, api: null }, live = false, flowHistory = [];
  BE.current = function () { return stack.length ? stack[stack.length - 1] : cur; };

  function sizeOf(screen, st) { var s = BE.params.size || st.size || screen.size || '960x540'; return BE.SIZES[s] || BE.SIZES['960x540']; }
  function ensureBackdrop(spec) {
    var key = spec ? JSON.stringify(spec) : null;
    if (key === backdrop.key && backdrop.api) return backdrop.api;
    L.backdrop.innerHTML = '';
    backdrop.key = key; backdrop.api = null;
    if (!spec) return null;
    var id = typeof spec === 'string' ? spec : spec.id;
    var fn = BE.backdrops && BE.backdrops[id];
    if (!fn) { BE.warn('unknown backdrop ' + id); return null; }
    BE.withScope(BE.globalScope, function () { backdrop.api = fn(L.backdrop, null, typeof spec === 'string' ? {} : spec); });
    return backdrop.api;
  }
  function makeCtx(screen, st, root, scope, isLive) {
    var keyHandlers = [];
    var ctx = {
      W: BE.stage.W, H: BE.stage.H, root: root, screen: screen, state: st, stateIndex: st.index, live: !!isLive,
      static: BE.isStatic, motion: BE.motionMode, data: BE.data, ui: BE.ui, m: BE.motion, h: BE.h, at: BE.at,
      scenario: function (id) { return BE.data.scenarios[id || 'A']; },
      go: function (slug, opts) { BE.go(slug, opts); },
      back: function (opts) { BE.back(opts); },
      replay: function () { BE.replay(); },
      after: function (t, fn) { return BE.after(t, fn, { scope: scope }); },
      tween: function (o) { o.scope = scope; return BE.tween(o); },
      idle: function (fn, owner) { return BE.idle(fn, owner || root, { scope: scope }); },
      onKey: function (fn) { keyHandlers.push(fn); },
      keyHandlers: keyHandlers,
      backdrop: function () { return backdrop.api; },
      // build another screen's state underneath this one (e.g. the in-run HUD under Pause): returns its root
      underlay: function (slug, stateId) { return BE.underlay(root, slug, stateId); },
      flow: BE.flowMap[screen.slug] || {}
    };
    return ctx;
  }
  function build(screen, st, layerEl, isLive) {
    BE.reseed(screen.num + ':' + st.id);
    var size = sizeOf(screen, st);
    if (size[0] !== BE.stage.W || size[1] !== BE.stage.H) { BE.setSize(size[0], size[1]); backdrop.key = null; }
    // a backdrop spec may be a function of the flow (live: true), e.g. the summary's camp with the session's boss
    var bspec = st.backdrop || screen.backdrop || null;
    ensureBackdrop(typeof bspec === 'function' ? bspec(!!isLive) : bspec);
    var scope = new BE.Scope(screen.slug + '/' + st.id);
    var root = h('div.be-screen', { data: { screen: screen.slug, state: st.id } });
    layerEl.appendChild(root);
    var ctx = makeCtx(screen, st, root, scope, isLive);
    BE.withScope(scope, function () {
      try { (st.build || BE.ui.todo)(root, ctx); }
      catch (e) { BE.reportError('build ' + screen.slug + '/' + st.id + ': ' + (e.stack || e)); }
    });
    return { screen: screen, state: st, root: root, scope: scope, ctx: ctx };
  }
  function enter(b, arrive) {
    b.ctx.arrive = arrive;   // how the state arrived: 'swap' | 'popup' | 'curtain' | 'none' (a screen may stage itself by it)
    BE.withScope(b.scope, function () {
      try {
        if (arrive === 'swap') M.stageChildren(b.root);
        if (b.state.enter) b.state.enter(b.ctx);
      } catch (e) { BE.reportError('enter ' + b.screen.slug + '/' + b.state.id + ': ' + (e.stack || e)); }
    });
  }
  function dispose(b) { if (!b) return; b.scope.dispose(); if (b.root.parentNode) b.root.remove(); }
  var flowToken = 0;   // a navigator jump invalidates a running flow transition
  function clearAll(keepCurtain) {
    while (stack.length) dispose(stack.pop()); dispose(cur); cur = null; L.overlay.innerHTML = ''; L.flight.innerHTML = '';
    if (!keepCurtain) { L.curtain.innerHTML = ''; L.curtain.style.pointerEvents = 'none'; }
  }

  // BE.underlay(parentRoot, slug, stateId): draw another screen's state as a passive layer at the bottom of parentRoot
  BE.underlay = function (parentRoot, slug, stateId) {
    var sc = BE.screenBySlug(slug);
    if (!sc) { BE.warn('underlay: no screen ' + slug); return null; }
    var st = sc.states[BE.stateIndex(sc, stateId)];
    var holder = h('div.be-screen.passive.be-underlay', { data: { screen: sc.slug, state: st.id } });
    parentRoot.insertBefore(holder, parentRoot.firstChild);
    var ctx = makeCtx(sc, st, holder, BE.scope, false);
    ctx.underlaid = true;
    try { st.build(holder, ctx); } catch (e) { BE.reportError('underlay ' + slug + ': ' + (e.stack || e)); }
    return holder;
  };

  // Show a state from the navigator (or a deep link): a cut, then the screen's arrival motion (screen.arrive:
  // 'swap' | 'popup' | 'none') and the state's enter().
  BE.show = function (num, stIdx, opts) {
    opts = opts || {};
    var screen = typeof num === 'object' ? num : BE.screens[num] || BE.screenBySlug(num);
    if (!screen) { BE.reportError('no screen ' + num); return; }
    var idx = BE.stateIndex(screen, stIdx || 0), st = screen.states[idx];
    if (!st) { BE.reportError('screen ' + screen.num + ' has no states'); return; }
    live = !!opts.live;
    flowToken++;
    clearAll();
    var b = build(screen, st, L.screens, live);
    cur = b;
    var arrive = opts.arrive != null ? opts.arrive : (st.arrive || screen.arrive || 'none');
    if (arrive === 'swap') M.swapIn(b.root, 'forward');
    if (arrive === 'popup') { var p = b.root.querySelector('[data-popup]'), s = b.root.querySelector('[data-scrim]'); if (p) M.popupOpen(p, s); }
    enter(b, arrive);
    document.body.setAttribute('data-state-count', String(screen.states.length));   // read by tools/shot.ps1 -All
    if (!opts.keepHash) setHash(screen.num, idx);
    if (BE.nav) BE.nav.refresh();
    if (BE.isStatic) { BE.settle(BE.params.at != null ? BE.params.at : st.at); markReady(); }
  };
  BE.replay = function () { var c = cur; if (!c) return; BE.show(c.screen.num, c.state.index, { live: live }); };

  // The live flow: ctx.go(slug, {via: 'curtain'|'swap'|'popup'|'close'|'cut', dir: 'forward'|'back', state, emblem})
  BE.go = function (slug, opts) {
    opts = opts || {};
    if (opts.via === 'close' || slug == null) { BE.back(opts); return; }
    var screen = BE.screenBySlug(slug);
    if (!screen) { BE.reportError('go: no screen ' + slug); return; }
    var stId = opts.state != null ? opts.state : (screen.live != null ? screen.live : 0);
    var st = screen.states[BE.stateIndex(screen, stId)];
    var via = opts.via || 'swap', dir = opts.dir || 'forward';
    live = true;
    if (cur) flowHistory.push(cur.screen.slug);
    setHash(screen.num, st.index, true);
    if (via === 'popup') {
      var pb = build(screen, st, L.overlay, true);
      stack.push(pb);
      var panel = pb.root.querySelector('[data-popup]'), scrim = pb.root.querySelector('[data-scrim]');
      if (panel) M.popupOpen(panel, scrim);
      enter(pb, 'popup');
    } else if (via === 'curtain') {
      var nb = null, tok = ++flowToken;
      M.curtain({
        emblem: emblemFor(opts.emblem, screen),
        covered: function () { if (tok !== flowToken) return; clearAll(true); nb = build(screen, st, L.screens, true); cur = nb; if (BE.nav) BE.nav.refresh(); },
        onEmblem: function (node) { if (tok === flowToken && node._onCovered) node._onCovered(); },
        out: function () { if (nb && tok === flowToken) enter(nb, 'curtain'); }
      });
    } else if (via === 'swap') {
      var old = cur;
      while (stack.length) dispose(stack.pop());
      var b = build(screen, st, L.screens, true);
      cur = b;
      M.swap(old ? old.root : null, b.root, dir, function () { dispose(old); });
      enter(b, 'swap');
    } else {
      clearAll();
      cur = build(screen, st, L.screens, true);
      enter(cur, 'none');
    }
    if (BE.nav) BE.nav.refresh();
  };
  // Close the top popup (S19 sink), or follow the flow's Back.
  BE.back = function () {
    if (stack.length) {
      var top = stack.pop();
      var panel = top.root.querySelector('[data-popup]'), scrim = top.root.querySelector('[data-scrim]');
      top.scope.dispose();
      top.root.style.pointerEvents = 'none';   // closing never blocks input (§16.12): the sinking popup lets clicks through at once
      if (panel) M.popupClose(panel, scrim, function () { top.root.remove(); }); else top.root.remove();
      if (cur) setHash(cur.screen.num, cur.state.index, true);
      if (BE.nav) BE.nav.refresh();
      return;
    }
    var f = cur && BE.flowMap[cur.screen.slug];
    if (f && f.back && f.back[0]) BE.go(f.back[0], f.back[1]);
  };
  function emblemFor(kind, screen) {
    if (!kind) return null;
    if (kind === 'title') { var t = BE.ui.gameTitle(); t.style.position = 'relative'; return t; }
    if (kind === 'boss') {
      var bossId = (BE.session && BE.session.boss) || 'glacius', bo = BE.data.bosses[bossId];
      // §16.12: the boss's 128-px portrait drops 40 px onto a 150/10 spring with a +-120 deg/s tilt kick, over the build line
      // A Random hunt keeps its boss secret until the reveal (§2 S5): the card back drops in instead.
      var portrait = BE.session && BE.session.random ? BE.art('random_card_back', { size: 128 }) : BE.art(bo.art, { size: 128 });
      var box = h('div.curtain-boss', portrait, h('div.MicroLabel', { text: 'Raising the island…', style: { marginTop: '8px', textAlign: 'center' } }));
      portrait.style.visibility = 'hidden';
      box._onCovered = function () {
        portrait.style.visibility = '';
        var b = BE.body(portrait, { pivot: '50% 100%' });
        b.spring('emY', 'y', BE.K.DEFAULT).snap(-40).setTarget(0, true);
        b.spring('emR', 'r', BE.K.DEFAULT).kick(BE.sign() * 120);
      };
      return box;
    }
    if (kind.nodeType) return kind;
    return h('div.TitleLabel', { text: String(kind) });
  }
  // the session: the live flow's choices (boss, character, mode, auto-assign), read by screens that need them
  BE.session = { boss: 'glacius', character: 'warden', expert: false, random: false, auto: true, scenario: 'A' };
  // The run the live flow is in, for the in-run screens (HUD, Pause): §15.9's scenario when the session's boss and hero
  // are its pair (A Glacius + Warden, B Pyraxis + Ranger, C Morvath + Pyromancer; Standard), so the flow can show a hunt
  // in full swing with the hero the player chose; any other pick stays at its own turn 0 at the Hunter's Camp (the
  // run Hunt start just built), never another hero's HUD.
  BE.liveRun = function () {
    var s = BE.session || {}, pairs = { A: ['glacius', 'warden'], B: ['pyraxis', 'ranger'], C: ['morvath', 'pyromancer'] };
    for (var k in pairs) if (pairs[k][0] === s.boss && pairs[k][1] === s.character && !s.expert) return { scenario: k, boss: s.boss, character: s.character };
    var hx = (BE.hash((s.boss || '') + ':' + (s.character || '') + ':' + (s.expert ? 'x' : 's')) >>> 0).toString(16).toUpperCase();
    while (hx.length < 8) hx = '0' + hx;
    return { scenario: null, boss: s.boss || 'glacius', character: s.character || 'warden', expert: !!s.expert, random: !!s.random,
      turn: 0, stage: 1, seed: hx.slice(0, 4) + '-' + hx.slice(4, 8) };
  };
  // start the live flow at Boot
  BE.playFlow = function () {
    live = true; flowHistory = [];
    var boot = BE.screenBySlug('boot');
    BE.show(boot ? boot.num : 1, boot ? (boot.live || 0) : 0, { live: true });
  };

  /* ------------------------------------------------------------------ deep links */
  var hashLock = false;
  function setHash(num, idx, replaceOnly) {
    var hs = '#s=' + num + '&st=' + idx;
    if (location.hash !== hs) { hashLock = true; if (window.history && window.history.replaceState) window.history.replaceState(null, '', hs); else location.hash = hs; hashLock = false; }
    void replaceOnly;
  }
  function parseHash() {
    var m = /s=([^&]+)/.exec(location.hash), n = /st=([^&]+)/.exec(location.hash);
    return { s: m ? decodeURIComponent(m[1]) : null, st: n ? (/^\d+$/.test(n[1]) ? parseInt(n[1], 10) : decodeURIComponent(n[1])) : 0 };
  }
  window.addEventListener('hashchange', function () {
    if (hashLock) return;
    var p = parseHash();
    if (p.s != null) BE.show(isNaN(+p.s) ? p.s : +p.s, p.st, { keepHash: true });
  });
  function markReady() { document.body.setAttribute('data-ready', '1'); }

  /* ------------------------------------------------------------------ keys */
  document.addEventListener('keydown', function (e) {
    var tag = (e.target && e.target.tagName) || '';
    if (/INPUT|TEXTAREA|SELECT/.test(tag)) return;
    var top = BE.current();
    // [ ] PageUp PageDown always belong to the navigator; R, M and N go to the screen first in the live flow (the game
    // uses M for the map, Shift+R to rest), to the navigator otherwise.
    var strictNav = /^(\[|\]|PageUp|PageDown)$/.test(e.key);
    // a screen that pages (Messages, the World Map's diagonal cursor) sets ctx.wantsPageKeys: PageUp / PageDown reach it
    // first; Shift+PageUp / Shift+PageDown always drive the navigator
    if (/^Page(Up|Down)$/.test(e.key) && !e.shiftKey && top && top.ctx && top.ctx.wantsPageKeys) strictNav = false;
    var softNav = /^[rRmMnN]$/.test(e.key) && !e.ctrlKey && !e.metaKey && !e.altKey;
    var navKey = strictNav || softNav;
    // live-flow debug keys on the in-run HUD (a person playing the flow can reach the endings and the summary):
    // F7 Victory, F8 YOU DIED, F9 CORRUPTED. The ending screens draw the player's own hunt (BE.liveRun: A's and C's
    // illustrated endings for those runs, else the ending over the run's own view with its boss) and the summary follows
    // BE.session, so the flow keeps the chosen boss and hero
    if (live && !stack.length && cur && cur.screen.slug === 'in_run_hud' && /^F[789]$/.test(e.key)) {
      if (e.key === 'F7') BE.go('victory', { via: 'cut', state: 'victory' });
      else BE.go('defeat', { via: 'cut', state: e.key === 'F8' ? 'died' : 'corrupted' });
      e.preventDefault(); return;
    }
    if (!strictNav && top && top.ctx && (!softNav || live)) {
      for (var i = 0; i < top.ctx.keyHandlers.length; i++) { if (top.ctx.keyHandlers[i](e) === true) { e.preventDefault(); return; } }
    }
    var pageKey = /^Page(Up|Down)$/.test(e.key);   // a page key the screen claimed but did not handle still pages the navigator
    if (!navKey && !pageKey && top && top.ctx) {
      if (e.key === 'Escape' && live) {
        var f = BE.flowMap[top.screen.slug] || {};
        if (stack.length) { BE.back(); e.preventDefault(); return; }
        if (f.esc) { BE.go(f.esc[0], f.esc[1]); e.preventDefault(); return; }
        if (f.back) { BE.go(f.back[0], f.back[1]); e.preventDefault(); return; }
      }
      return;
    }
    if (!navKey && !pageKey) return;
    var c = cur;
    if (e.key === '[' || e.key === ']') { if (!c) return; var n = c.screen.states.length, k = (c.state.index + (e.key === ']' ? 1 : -1) + n) % n; BE.show(c.screen.num, k); }
    else if (e.key === 'PageUp' || e.key === 'PageDown') {
      var list = BE.screenList.filter(function (s) { return !s.hidden; }), pos = c ? list.indexOf(c.screen) : 0;
      pos = (pos + (e.key === 'PageDown' ? 1 : -1) + list.length) % list.length;
      BE.show(list[pos].num, 0);
    }
    else if (e.key === 'r' || e.key === 'R') BE.replay();
    else if (e.key === 'm' || e.key === 'M') { var order = ['full', 'calm', 'off']; BE.setMotion(order[(order.indexOf(BE.motionMode) + 1) % 3]); BE.replay(); }
    else if (e.key === 'n' || e.key === 'N') { if (BE.nav) BE.nav.toggle(); }
    e.preventDefault();
  });

  /* ------------------------------------------------------------------ the navigator */
  function buildNav() {
    var nav = h('div#be-nav');
    var toggle = h('button.nav-toggle', { text: 'NAVIGATOR · N', on: { click: function () { BE.nav.toggle(); } } });
    var main = h('div.nav-main');
    var head = h('div.nav-head', h('div.nav-title', { text: 'BOSS EXTERMINATION · M2 mockups' }), h('div.nav-sub', { text: '27 screens of GDD §15.9 · 960 × 540 canvas' }));
    var ctrls = h('div.nav-controls');
    var bPlay = h('button', { text: '▶ Play the flow', on: { click: function () { BE.playFlow(); } } });
    var bReplay = h('button', { text: '↻ Replay (R)', on: { click: function () { BE.replay(); } } });
    var bMotion = h('button', { on: { click: function () { var o = ['full', 'calm', 'off']; BE.setMotion(o[(o.indexOf(BE.motionMode) + 1) % 3]); BE.replay(); } } });
    var bScale = h('button', { on: { click: function () { BE.params.scale = BE.params.scale ? (BE.params.scale % 4) + 1 : (BE.stage.scale % 4) + 1; BE.layout(); } } });
    var bSize = h('button', { on: { click: function () { BE.params.size = BE.params.size ? null : '800x450'; BE.replay(); } } });
    [bPlay, bReplay, bMotion, bScale, bSize].forEach(function (b) { ctrls.appendChild(b); });
    head.appendChild(ctrls);
    var current = h('div.nav-current', h('div.cur-screen'), h('div.cur-state'), h('div.cur-caption'));
    var list = h('div.nav-list');
    var keys = h('div.nav-keys', { text: '[ ] states · PgUp/PgDn screens · R replay · M motion · N navigator · deep link #s=N&st=M' });
    var errs = h('div.nav-errors');
    main.appendChild(head); main.appendChild(current); main.appendChild(list); main.appendChild(errs); main.appendChild(keys);
    nav.appendChild(toggle); nav.appendChild(main);
    document.body.appendChild(nav);
    var openScreen = null;
    BE.nav = {
      el: nav,
      toggle: function () { nav.classList.toggle('collapsed'); try { localStorage.setItem('be.nav', nav.classList.contains('collapsed') ? '0' : '1'); } catch (e) { /* ignore */ } },
      refreshErrors: function () { errs.textContent = BE.errors.length ? BE.errors.length + ' error(s): ' + BE.errors.slice(-3).join('\n') : ''; },
      refresh: function () {
        var c = BE.current() || cur;
        bMotion.textContent = 'Motion: ' + BE.motionMode.charAt(0).toUpperCase() + BE.motionMode.slice(1) + ' (M)';
        bMotion.classList.toggle('on', BE.motionMode !== 'full');
        bScale.textContent = '×' + BE.stage.scale + (BE.params.scale ? ' (fixed)' : ' (fit)') + ' · ' + BE.stage.W + '×' + BE.stage.H;
        bPlay.classList.toggle('on', live);
        bSize.textContent = BE.params.size ? 'Size: 800\u00d7450 (forced)' : 'Size: per state';
        bSize.classList.toggle('on', !!BE.params.size);
        if (c) {
          current.children[0].textContent = c.screen.num + ' · ' + c.screen.title + (c.screen.todo ? '  (TODO)' : '') + (live ? '  — live flow' : '');
          current.children[1].textContent = 'State ' + (c.state.index + 1) + '/' + c.screen.states.length + ': ' + c.state.label;
          current.children[2].textContent = c.state.caption || '';
          openScreen = c.screen.num;
        }
        list.innerHTML = '';
        BE.screenList.forEach(function (s) {
          if (s.hidden) return;
          var row = h('div.nav-screen' + (s.todo ? '.todo' : '') + (c && c.screen === s ? '.active' : ''),
            { on: { click: function () { BE.show(s.num, 0); } } },
            h('span.num', { text: s.ref ? '•' : String(s.num) }), h('span.ttl', { text: s.title }), s.todo ? h('span.tag', { text: 'TODO' }) : null);
          list.appendChild(row);
          if (c && c.screen === s) {
            var sts = h('div.nav-states');
            s.states.forEach(function (st, i) {
              sts.appendChild(h('div.nav-state' + (c.state === st ? '.active' : ''), { text: (i + 1) + '. ' + st.label + (st.size ? '  [' + st.size + ']' : ''), title: st.caption || '',
                on: { click: function () { BE.show(s.num, i); } } }));
            });
            list.appendChild(sts);
          }
        });
        BE.nav.refreshErrors();
      }
    };
    var pref = null;
    try { pref = localStorage.getItem('be.nav'); } catch (e) { /* ignore */ }
    // collapsed when it would cover the stage, unless the viewer opened it last time
    var room = window.innerWidth - BE.stage.W * BE.computeScale();
    if (pref === '0' || (pref == null && room < 2 * 330)) nav.classList.add('collapsed');
  }

  /* ------------------------------------------------------------------ boot */
  BE.start = function () {
    buildPage();
    BE.layout();
    if (!BE.isShot) buildNav();
    BE.startClock();
    var p = parseHash();
    var target = p.s != null ? (isNaN(+p.s) ? p.s : +p.s) : 1;
    var go = function () {
      if (BE.params.selftest) { var s = document.createElement('script'); s.src = 'tools/selftest.js'; s.onload = function () { BE.selftest(); }; document.body.appendChild(s); return; }
      if (BE.params.flowshot) { var f = document.createElement('script'); f.src = 'tools/flowshot.js'; f.onload = function () { BE.flowshot(BE.params.flowshot, BE.params.fsat); }; document.body.appendChild(f); return; }
      if (BE.params.play) BE.playFlow(); else BE.show(target, p.st || 0, { keepHash: p.s == null });
      BE.layout();
    };
    // the fonts are embedded but load lazily: load all four first, so the first layout (and any measured text) is right
    if (document.fonts && document.fonts.load) {
      Promise.all(['9px "Pixeloid Sans"', '8px "Silkscreen"', '8px "Silkscreen Bold"', '19px "Jersey 10"'].map(function (f) { return document.fonts.load(f); }))
        .then(go, go);
    } else go();
  };
})();
