/* =====================================================================================================================
   Screen 17 · Pause (S7) — GDD §2 S7, §15.4, §15.8, §15.9 row 17, §16.2 S9 S19, §16.11 (modal dialogs).
   Over the dimmed run (DD's scrim; in the navigator the in-run HUD of screen 5 is drawn underneath): a DD dialog with
   the header (the boss's 32-px head chip and full name, the mode, "Turn 412 / 1,200 · Stage 3/6", the seed with Copy),
   then Resume (Esc), Settings, Abandon Hunt and Quit to Menu (danger); F1 still opens Help.
   Abandon Hunt and Quit to Menu open DD danger dialogs with a 1.0-s hold-to-confirm and a 0.25-s misinput guard:
   "Give up the hunt? The run ends now and cannot be resumed." -> ABANDONED -> the Hunter's Curtain -> Run Summary;
   "Quit to the main menu? This hunt will be lost and no summary is shown." -> the curtain -> Main Menu.
   Motion: DH's popup (S19: rises 159 px in 0.45 s OUT overhead, then a +3 /s pop; the scrim to 60 % void in 0.35 s;
   sinks 193 px on close); the header and buttons land one after another as it rises (S17); every button springs (S9);
   the confirm dialog rises over the pause the same way. Settings and Help open as popups over it (S19).
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion, D = BE.data;
  var W = 300;

  function isPopup(root) { return !!(root.parentNode && root.parentNode.id === 'be-overlay'); }
  function keyed(label, key, kind, opts) {
    var b = U.button(label, Object.assign({ kind: kind }, opts || {}));
    b.classList.add('ps-btn');
    if (key) b.appendChild(h('span.KeyCapDim.ps-key', { text: key }));
    return b;
  }
  function centre(el, ctx, w, guessH) {
    el.style.left = Math.round((ctx.W - w) / 2) + 'px';
    el.style.top = Math.round((ctx.H - (el.offsetHeight || guessH)) / 2) + 'px';
  }

  // the confirm dialogs (DD danger dialog, hold-to-confirm 1.0 s)
  var CONFIRM = {
    abandon: { title: 'Give up the hunt?', body: 'The run ends now and cannot be resumed.', hold: 'Hold to abandon' },
    quit: { title: 'Quit to the main menu?', body: 'This hunt will be lost and no summary is shown.', hold: 'Hold to quit' }
  };

  function build(variant) {
    return function (root, ctx) {
      root.classList.add('ps-screen');
      var popup = isPopup(root);
      if (!popup) ctx.underlay('in_run_hud', 'a_idle');
      // (BE.liveRun: the scenario whose boss and hero were picked, else that run at turn 0, as screen 5 draws it)
      var run = ctx.live && BE.liveRun ? BE.liveRun() : { scenario: 'A' };
      var sc = run.scenario ? ctx.scenario(run.scenario) : run, b = D.bosses[sc.boss];
      var expert = !!sc.expert;
      var maxT = expert ? 2400 : 1200;

      var scrim = U.scrim(0.6);
      root.appendChild(scrim);
      var panel = h('div.DialogPanel.ps-panel.' + b.hunt, { data: { popup: '' }, style: { width: W + 'px' } });
      BE.at(panel, Math.round((ctx.W - W) / 2), 140);
      root.appendChild(panel);

      // header
      panel.appendChild(h('div.ps-top', { data: { stage: 'header' } }, h('span.WindowTitleLabelFocused', { text: 'PAUSED' }), h('span.MicroDimLabel', { text: 'NOTHING ADVANCES WHILE PAUSED' })));
      var head = h('div.ps-head', { data: { stage: 'header' } });
      var well = h('div.InsetPanel.ps-well', BE.art(b.art, { size: 32, crop: 'head' }));
      head.appendChild(well);
      head.appendChild(h('div.ps-names', h('div.HeadingLabel.ps-bossname', { text: b.name }),
        h('div.ps-chips', expert ? U.chip('EXPERT HUNT', { kind: 'danger' }) : U.chip('STANDARD HUNT', { kind: 'quiet' }))));
      panel.appendChild(head);
      panel.appendChild(h('div.BodyLabel.ps-turn', { data: { stage: 'header' }, text: 'Turn ' + sc.turn + ' / ' + BE.fmt(maxT) + ' · Stage ' + sc.stage + '/6' }));
      var copy = U.button('Copy', { kind: 'action' });
      copy.classList.add('ps-copy');
      var seedRow = h('div.ps-seed', { data: { stage: 'header' } }, h('span.MicroLabel', { text: 'SEED' }), h('span.BodyLabel.ps-seedval', { text: sc.seed }), copy);
      panel.appendChild(seedRow);
      panel.appendChild(h('div.TipSeparator.ps-sep', { data: { stage: 'fade' } }));
      // buttons
      var resume = keyed('Resume', 'ESC', 'action'), settings = keyed('Settings', null, 'action'),
        abandon = keyed('Abandon Hunt', null, 'danger'), quit = keyed('Quit to Menu', null, 'danger');
      var col = h('div.ps-buttons');
      [resume, settings, abandon, quit].forEach(function (bt) { bt.setAttribute('data-stage', 'row'); col.appendChild(bt); });
      panel.appendChild(col);
      panel.appendChild(h('div.ps-foot', { data: { stage: 'fade' } }, U.keycap('F1', 'dim'), h('span.MicroDimLabel', { text: 'HELP AND CONTROLS' })));
      centre(panel, ctx, W, 260);

      /* --- the confirm dialog --- */
      var dlg = null;
      function openConfirm(kind, progress, quiet) {
        if (dlg) return;
        var cfg = CONFIRM[kind];
        var s2 = U.scrim(0.45);
        s2.removeAttribute('data-scrim');
        s2.classList.add('ps-scrim2');
        var box = h('div.DialogPanelDanger.ps-confirm', { style: { width: '300px' } });
        box.appendChild(h('div.HeadingLabel', { text: cfg.title }));
        box.appendChild(h('div.BodyLabel.ps-cbody', { text: cfg.body }));
        var keep = keyed('Keep hunting', 'ESC', 'action');
        var hold = U.holdButton(cfg.hold, progress || 0, { onConfirm: function () { confirmed(kind); } });
        hold.classList.add('ps-hold');
        box.appendChild(h('div.ps-crow', keep, hold));
        box.appendChild(h('div.MicroDimLabel.ps-chint', { text: 'HOLD 1 S OR ENTER · SPACE NEVER CONFIRMS' }));
        root.appendChild(s2); root.appendChild(box);
        centre(box, ctx, 300, 110);
        dlg = { box: box, scrim: s2, hold: hold, kind: kind };
        keep.addEventListener('click', closeConfirm);
        if (!quiet) {
          // DD's 0.25-s misinput guard: the dialog takes no input at first
          box.style.pointerEvents = 'none';
          ctx.after(0.25, function () { box.style.pointerEvents = ''; });
          M.popupOpen(box, s2, { scrim: 0.45 });
          ctx.after(0.25, function () { hold.focus(); });
        } else M.popupOpen(box, s2, { scrim: 0.45 });
        return dlg;
      }
      function closeConfirm() {
        if (!dlg) return;
        var d = dlg; dlg = null;
        M.popupClose(d.box, d.scrim, function () { d.box.remove(); d.scrim.remove(); });
      }
      function confirmed(kind) {
        if (kind === 'abandon') ctx.go('run_summary', { via: 'curtain', emblem: 'HUNT ABANDONED' });
        else ctx.go('main_menu', { via: 'curtain', emblem: 'title' });
      }

      /* --- behaviour --- */
      resume.addEventListener('click', function () {
        if (popup) ctx.back();
        else M.popupClose(panel, scrim);           // navigator: sink it (R replays)
      });
      settings.addEventListener('click', function () { ctx.go('settings', { via: 'popup', state: 'popup' }); });
      abandon.addEventListener('click', function () { openConfirm('abandon'); });
      quit.addEventListener('click', function () { openConfirm('quit'); });
      copy.addEventListener('click', function () {
        try { if (navigator.clipboard) navigator.clipboard.writeText(sc.seed).catch(function () {}); } catch (e) { /* file:// */ }
        var lab = copy.querySelector('.label');
        M.flip(copy, function () { lab.textContent = 'Copied'; });
        ctx.after(1.2, function () { M.flip(copy, function () { lab.textContent = 'Copy'; }); });
      });
      ctx.onKey(function (e) {
        if (e.key === 'Escape' && dlg) { closeConfirm(); return true; }
        if (e.key === 'F1' || e.key === '?') { ctx.go('help', { via: 'popup', state: 'popup' }); return true; }
        if (e.key === 'Escape' && !popup) { M.popupClose(panel, scrim); return true; }
        return false;
      });

      ctx.parts = { panel: panel, scrim: scrim, open: openConfirm, abandon: abandon };
      if (variant.hold != null) {
        abandon.classList.add('pressed');
        ctx.parts.holdState = variant.hold;
      }
    };
  }

  function enter(ctx) {
    var p = ctx.parts;
    // the header and buttons land one after another while the panel rises (S17 inside S19)
    M.stageChildren(p.panel, { start: 0.12, gap: 0.04 });
    if (p.holdState != null) {
      ctx.after(0.5, function () {
        p.abandon.classList.remove('pressed');
        var d = p.open('abandon', p.holdState, true);
        var r = { x: parseInt(d.box.style.left, 10), y: parseInt(d.box.style.top, 10) };
        var hb = d.hold;
        hb.classList.add('pressed');
        ctx.root.appendChild(U.cursor('hand', r.x + hb.offsetLeft + hb.offsetWidth - 16, r.y + hb.offsetTop + 11));   // beside the label, not over it
      });
    }
  }

  var CAP = ' Over the dimmed run (screen 5 underneath in the navigator): the header (boss chip, full name, mode, "Turn 412 / 1,200 · Stage 3/6", seed 7F3A-92C1 with Copy), Resume (Esc), Settings, Abandon Hunt, Quit to Menu, F1 Help. Motion: DH popup S19 (rise 159 px OUT overhead + pop, scrim 60 %), staged rows, S9 springs.';
  BE.screen({
    num: 17, slug: 'pause', title: 'Pause (S7)', arrive: 'popup', live: 'header',
    states: [
      { id: 'header', label: 'Pause header', caption: 'Pause.' + CAP, build: build({}), enter: enter },
      { id: 'abandon_hold', label: 'Abandon mid hold-to-confirm', caption: 'Abandon Hunt pressed: DD\'s danger dialog rises over the pause ("Give up the hunt? The run ends now and cannot be resumed."), its Hold to abandon button held to 55 % of the 1.0-s hold (letting go empties it in 0.25 s; Space never confirms).' + CAP,
        build: build({ hold: 0.55 }), enter: enter }
    ]
  });
})();
