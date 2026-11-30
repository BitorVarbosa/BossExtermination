/* Boss Extermination mockups: a headless smoke test of the framework (loaded by index.html?selftest=1&static=1&shot=1).
   Plays the flow, drives keys and pointer events, cycles the motion modes, checks DH spring numbers, and writes
   PASS / FAIL lines to the page (and FAILs to console.error, so tools/shot.ps1 prints them).
   Run: powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -SelfTest */
(function () {
  'use strict';
  var BE = window.BE, out = [], fails = 0;
  function ok(cond, what) { out.push((cond ? 'PASS ' : 'FAIL ') + what); if (!cond) { fails++; console.error('SELFTEST FAIL: ' + what); } }
  function key(k) { document.dispatchEvent(new KeyboardEvent('keydown', { key: k, bubbles: true })); }
  function cur() { var c = BE.current(); return c ? c.screen.slug : null; }
  function near(a, b, eps) { return Math.abs(a - b) <= (eps || 0.002); }

  function describe(n) { return !n ? 'nothing' : (n.id ? '#' + n.id : '') + (typeof n.className === 'string' && n.className ? '.' + n.className.split(/\s+/).slice(0, 2).join('.') : n.tagName); }
  // a click as the browser would deliver it: hit-test the control's centre, then enter / down / up / click on the hit
  function click(el, what, holdOnly) {
    if (!el) { ok(false, what + ': control not found'); return false; }
    var r = el.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2;
    var t = document.elementFromPoint(x, y), reach = !!t && (t === el || el.contains(t));
    ok(reach, what + ': a click at its centre reaches it (hit ' + describe(t) + ')');
    if (!reach) return false;
    var o = { bubbles: true, cancelable: true, clientX: x, clientY: y, pointerId: 1, isPrimary: true };
    el.dispatchEvent(new PointerEvent('pointerenter', { clientX: x, clientY: y }));
    t.dispatchEvent(new PointerEvent('pointerdown', o));
    if (holdOnly) return function release() { t.dispatchEvent(new PointerEvent('pointerup', o)); };   // a press held down
    t.dispatchEvent(new PointerEvent('pointerup', o));
    t.dispatchEvent(new MouseEvent('click', o));
    return true;
  }
  function button(label, root) {
    return BE.$$('button', root || BE.stage.el).filter(function (b) { var l = b.querySelector('.label'); return (l ? l.textContent : b.textContent).trim().indexOf(label) === 0; })[0] || null;
  }
  function flowByMouse() {
    BE.setMotion('full');
    BE.playFlow();
    ok(cur() === 'main_menu', 'flow by mouse: Boot -> curtain -> Main Menu (got ' + cur() + ')');
    BE.settle(2);
    click(BE.$('.mm-buttons .MainMenuButton[data-action="play"]'), 'Main Menu Play');
    BE.settle(2.5);
    ok(cur() === 'boss_selection', 'Play swaps to Boss Selection (got ' + cur() + ')');
    BE.settle(2);
    click(BE.$('.bs-card[data-boss="glacius"]'), 'the Glacius card');
    BE.settle(1);
    click(button('Choose Character'), 'Choose Character');
    BE.settle(3);
    ok(cur() === 'character_selection', 'Choose Character swaps to Character Selection (got ' + cur() + ')');
    ok(BE.session.boss === 'glacius' && BE.session.random === false, 'the session carries Glacius, not Random (' + BE.session.boss + ', random ' + BE.session.random + ')');
    BE.settle(2);
    click(BE.$('.cs-card[data-character="ranger"]'), 'the Ranger card');
    BE.settle(1);
    click(button('Begin Hunt'), 'Begin Hunt');
    BE.settle(0.75);
    ok(!!BE.$('#be-curtain .curtain-boss'), 'the Hunter\'s Curtain holds the boss emblem');
    BE.settle(1.2);
    ok(cur() === 'hunt_start', 'the curtain lifts onto Hunt start (got ' + cur() + ')');
    ok(BE.session.character === 'ranger', 'the session carries the Ranger (' + BE.session.character + ')');
    BE.settle(5);
    ok(cur() === 'in_run_hud', 'Hunt start goes on to the in-run HUD (got ' + cur() + ')');
    key('Escape'); BE.settle(1);
    ok(cur() === 'pause', 'Esc opens Pause (got ' + cur() + ')');
    click(button('Abandon Hunt'), 'Pause: Abandon Hunt');
    BE.settle(0.5);
    var hold = BE.$('.ps-confirm .HoldButton') || button('Hold to abandon');
    var release = click(hold, 'the hold-to-abandon button (a short press)', true);
    if (release) {
      BE.settle(0.6); release(); BE.settle(0.5);
      ok(cur() === 'pause', 'released after 0.6 s of the 1.0-s hold: still paused (got ' + cur() + ')');
      release = click(hold, 'the hold-to-abandon button (held)', true);
      BE.settle(1.1);
      if (release) release();
    }
    BE.settle(2.5);
    ok(cur() === 'run_summary', 'holding 1 s abandons: the curtain leads to the Run Summary (got ' + cur() + ')');
    BE.settle(4);
    click(button('Main Menu'), 'Run Summary: Main Menu');
    BE.settle(2.5);
    ok(cur() === 'main_menu', 'Main Menu swaps back to the Main Menu (got ' + cur() + ')');
    // Random: the curtain hides the boss behind the card back
    BE.settle(1);
    click(BE.$('.mm-buttons .MainMenuButton[data-action="play"]'), 'Main Menu Play (second hunt)');
    BE.settle(3);
    click(BE.$('.bs-card[data-boss="random"]'), 'the Random card');
    BE.settle(1);
    click(button('Choose Character'), 'Choose Character (Random)');
    BE.settle(3);
    ok(BE.session.random === true, 'Random is in the session');
    click(button('Begin Hunt'), 'Begin Hunt (Random)');
    BE.settle(0.75);
    var em = BE.$('#be-curtain .curtain-boss .art');
    ok(!!em && /random_card_back/.test(em.getAttribute('data-art') || ''), 'a Random hunt\'s curtain shows the card back, not the boss (' + (em ? em.getAttribute('data-art') : 'none') + ')');
    BE.settle(8);
    ok(cur() === 'in_run_hud', 'the Random reveal plays and the run starts (got ' + cur() + ')');
    // the ending debug keys reach the endings and the summary
    key('F7'); BE.settle(0.5);
    ok(cur() === 'victory', 'F7 in the run shows Victory (got ' + cur() + ')');
    BE.settle(6);
    ok(cur() === 'run_summary', 'Victory goes on to the Run Summary through the curtain (got ' + cur() + ')');
  }

  BE.selftest = function () {
    // 1. DH spring numbers (dh_ui_juice.md 2.3/2.4) through the real integrator
    var pop = BE.simulate(BE.K.DEFAULT, 3, 0, 0.5);
    ok(near(pop[5], 0.126, 0.001), 'tooltip pop +3/s on 150/10 peaks 1.126 at 0.10 s (got ' + (1 + pop[5]).toFixed(3) + ')');
    var tilt = BE.simulate(BE.K.DEFAULT, 120, 0, 0.5);
    ok(near(Math.max.apply(null, tilt), 5.04, 0.02), 'entity tilt kick 120 deg/s peaks 5.0 deg (got ' + Math.max.apply(null, tilt).toFixed(2) + ')');
    var slot = new BE.Spring(BE.K.SLOT, { kind: 'value', ui: false, rest: 1 }); slot.target = 1.2;
    var mx = 0; for (var i = 0; i < 40; i++) { slot.stepOnce(1 / 60); mx = Math.max(mx, slot.x); }
    ok(near(mx, 1.275, 0.002), 'slot icon target 1.2 on 300/10 peaks 1.275 (got ' + mx.toFixed(3) + ')');

    // 2. the flow: Boot -> curtain -> Main Menu
    BE.playFlow();
    ok(cur() === 'main_menu', 'Play the flow ends on the Main Menu (got ' + cur() + ')');
    var btns = BE.$$('.mm-buttons .MainMenuButton');
    ok(btns.length === 4, 'four main-menu buttons');
    // 3. keyboard focus acts like hover
    key('ArrowDown'); BE.settle(1);
    ok(btns[0].classList.contains('focus') && near(btns[0].rig.scale.target, 1.1), 'ArrowDown focuses Play at scale 1.1');
    key('ArrowDown'); BE.settle(1);
    ok(btns[1].classList.contains('focus') && !btns[0].classList.contains('focus') && near(btns[0].rig.scale.target, 1.0), 'ArrowDown moves focus to Settings, Play returns to 1.0');
    // 4. pointer hover: scale 1.1 + a tilt kick toward the pointer side
    var r = btns[3].getBoundingClientRect();
    btns[3].dispatchEvent(new PointerEvent('pointerenter', { clientX: r.left + 4, clientY: r.top + 4 }));
    ok(near(btns[3].rig.scale.target, 1.1) && btns[3].rig.tilt.v < 0, 'hovering Quit on its left half: target 1.1, tilt kicked counter-clockwise');
    btns[3].dispatchEvent(new PointerEvent('pointerleave', {}));
    BE.settle(1);
    // 5. Enter on Play: swap forward to Boss Selection; Esc swaps back
    key('ArrowUp'); BE.settle(0.5); key('Enter'); BE.settle(2);
    ok(cur() === 'boss_selection', 'Enter on Play swaps to Boss Selection (got ' + cur() + ')');
    key('Escape'); BE.settle(2);
    ok(cur() === 'main_menu', 'Esc swaps back to the Main Menu (got ' + cur() + ')');
    // 6. popups: in-run HUD -> Esc -> Pause (popup) -> Esc closes it
    BE.go('in_run_hud', { via: 'cut' }); BE.settle(1);
    key('Escape'); BE.settle(1);
    ok(cur() === 'pause', 'Esc in the run opens Pause as a popup (got ' + cur() + ')');
    key('Escape'); BE.settle(1);
    ok(cur() === 'in_run_hud', 'Esc closes the popup (got ' + cur() + ')');
    // 6b. the whole live flow BY MOUSE: every click goes to what document.elementFromPoint finds at the control's centre
    // (what a real click would hit), so an invisible layer that swallows clicks fails here
    flowByMouse();
    // 7. motion modes replay cleanly
    ['calm', 'off', 'full'].forEach(function (m) { BE.setMotion(m); BE.show(1, 0); BE.settle(); });
    ok(BE.errors.length === 0, 'no errors while cycling Interface motion (' + BE.errors.length + ')');
    // 8. every registered state builds without an error
    var before = BE.errors.length;
    BE.screenList.forEach(function (s) { s.states.forEach(function (st, i) { BE.show(s.num, i); BE.settle(3); }); });
    ok(BE.errors.length === before, 'every registered state builds and settles (' + (BE.errors.length - before) + ' errors)');
    BE.show(1, 0); BE.settle();

    var box = BE.h('pre#be-selftest', { style: 'position:fixed;left:8px;top:8px;z-index:5000;background:#0C0B10EE;color:#EDE4D0;font:16px/1.4 Consolas,monospace;padding:12px;border:1px solid #F2C14E;margin:0' });
    box.textContent = 'SELFTEST: ' + (fails ? fails + ' FAILED' : 'ALL PASSED') + '\n' + out.join('\n');
    document.body.appendChild(box);
    console.log('[BE] SELFTEST ' + (fails ? 'FAILED' : 'PASSED'));
  };
})();
