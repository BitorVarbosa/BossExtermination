/* =====================================================================================================================
   Screen 25 · Boot (S1) — GDD §2 S1, §15.9 row 25, §16.12 (the Hunter's Curtain boot -> menu).
   The title as text (Jersey 10 display, never a logo asset) and the status line "Loading content…" with DD's
   spinner (UiSpinner: three 2 x 2 squares lit in turn every 0.15 s). DD's layout (boot.gd): the title's box at
   y = floor(H / 2) - 46, the status row at H - 40, centred by floor.
   Live flow: after loading and at least 0.6 s (DD), or any key once loaded -> the curtain (emblem: the title) -> S2.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h;

  function build(root, ctx) {
    var W = ctx.W, H = ctx.H;
    root.classList.add('boot-screen');
    var title = BE.at(BE.ui.gameTitle(), 0, 0);
    root.appendChild(title);
    var tw = title.offsetWidth || 404;
    BE.at(title, Math.floor((W - tw) / 2), Math.floor(H / 2) - 46);

    // the status row: "Loading content…" + the spinner 6 px to its right, centred together
    var status = h('span.MutedLabel.boot-status', { text: 'Loading content…' });
    var spin = BE.ui.spinner();
    var row = BE.at(h('div.boot-row', status, spin), 0, H - 40);
    root.appendChild(row);
    var rw = row.offsetWidth || 110;
    row.style.left = Math.floor((W - rw) / 2) + 'px';
    ctx.parts = { title: title, row: row };
  }

  function enter(ctx) {
    if (!ctx.live) return;
    var loadedAt = 1.2, done = false, loaded = false;
    function leave() { if (done) return; done = true; ctx.go('main_menu', { via: 'curtain', emblem: 'title' }); }
    // loading "finishes" at 1.2 s (the splash stays at least 0.6 s, DD); then any key or click skips the rest
    ctx.after(loadedAt, function () { loaded = true; ctx.after(0.6, leave); });
    ctx.onKey(function () { if (loaded) { leave(); return true; } return false; });
    ctx.root.addEventListener('pointerdown', function () { if (loaded) leave(); });
  }

  BE.screen({
    num: 25, slug: 'boot', title: 'Boot (S1)', live: 'loading',
    states: [{
      id: 'loading', label: 'Loading content…',
      caption: 'The title as text (until a logo is supplied: Jersey 10 display, DD\'s wordmark colours) and the "Loading content…" line with DD\'s spinner. Play the flow from here: the Hunter\'s Curtain (emblem: the title) leads to the Main Menu.',
      build: build, enter: enter
    }]
  });
})();
