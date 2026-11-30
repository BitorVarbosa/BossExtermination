/* Boss Extermination mockups: flow snapshots (loaded by index.html?fs=<moment>&fsat=<seconds>&static=1&shot=1).
   Drives the LIVE flow by mouse and keys (clicks hit-tested with elementFromPoint, as in tools/selftest.js) to a named
   moment, then runs the motion clock `fsat` seconds past the last action and freezes, so a screenshot shows a
   transition mid-motion: the S16 swaps, the S23 card flights, the Hunter's Curtain with its boss emblem, the arrival.
   Between steps it yields to the browser (a real 60-ms timeout), so the art of each screen has loaded before a card
   is lifted into a flight, as it would have for a player.
   Run: powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -FlowShot char_to_hunt -At 0.9

   Moments (the action the clock counts from):
     boot_curtain   Boot leaves through the curtain (title emblem)       menu            the Main Menu at rest
     menu_to_boss   Play pressed (S16 forward swap)                      boss_to_char    Choose Character (S23 flight + tumble)
     char_back      Back on Character Selection (S16 back swap)          char_to_hunt    Begin Hunt (S23 to the centre, curtain)
     hunt           the curtain lifting onto Hunt start                  pause           Esc in the run (S19 popup)
     random_hunt    Begin Hunt on a Random hunt (card-back emblem)       random_reveal   the curtain lifting onto the reveal
     settings       Settings from the Main Menu (S16 + staging)           help            Help from the Main Menu
     boss_back      Back on Boss Selection (S16 back swap to the menu)    quit_menu       Pause > Quit to Menu (curtain)
     live_victory   F7 on a Pyraxis + Ranger run (B)                      live_died       F8 on a Glacius + Warden run (A)
     live_corrupted F9 on a Morvath + Ranger run (turn 0)                 live_abandon    Pause > Abandon on Pyraxis + Ranger */
(function () {
  'use strict';
  var BE = window.BE;
  function key(k) { document.dispatchEvent(new KeyboardEvent('keydown', { key: k, bubbles: true })); }
  function hover(el) {
    if (!el) return;
    var r = el.getBoundingClientRect();
    el.dispatchEvent(new PointerEvent('pointerenter', { clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
  }
  function click(el) {
    if (!el) { BE.reportError('flowshot: control not found'); return; }
    var r = el.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2;
    var t = document.elementFromPoint(x, y);
    if (!t || !(t === el || el.contains(t))) { BE.reportError('flowshot: a click on ' + (el.className || el.tagName) + ' is swallowed by ' + (t ? (t.id || t.className || t.tagName) : 'nothing')); return; }
    var o = { bubbles: true, cancelable: true, clientX: x, clientY: y, pointerId: 1, isPrimary: true };
    t.dispatchEvent(new PointerEvent('pointerdown', o));
    t.dispatchEvent(new PointerEvent('pointerup', o));
    t.dispatchEvent(new MouseEvent('click', o));
  }
  function button(label) {
    return BE.$$('button', BE.stage.el).filter(function (b) { var l = b.querySelector('.label'); return (l ? l.textContent : b.textContent).trim().indexOf(label) === 0; })[0] || null;
  }
  function menuItem(act) { return BE.$('.mm-buttons .MainMenuButton[data-action="' + act + '"]'); }
  // a pointer arrives (its hover spring settles, as a player's pointer would have), then clicks
  function press(get) { return [function () { hover(get()); BE.settle(0.4); }, function () { click(get()); }]; }
  function wait(s) { return [function () { BE.settle(s); }]; }

  // each moment: the steps up to and including the action (the runner yields to the browser between steps)
  var MENU = [function () { BE.playFlow(); BE.settle(2); }];
  function boss(id) { return MENU.concat(press(function () { return menuItem('play'); }), wait(3), press(function () { return BE.$('.bs-card[data-boss="' + id + '"]'); }), wait(1)); }
  function chr(id, hero) { return boss(id).concat(press(function () { return button('Choose Character'); }), wait(3), press(function () { return BE.$('.cs-card[data-character="' + (hero || 'ranger') + '"]'); }), wait(1)); }
  function begin(id, hero) { return chr(id, hero).concat(press(function () { return button('Begin Hunt'); })); }
  // the live run's debug endings (F7 / F8 / F9 in the in-run HUD) for a picked boss and hero
  function ending(id, hero, k) { return begin(id, hero).concat(wait(7), [function () { key(k); }]); }
  function holdDown() {
    return [function () {
      var b = BE.$('.ps-confirm .HoldButton');
      if (b) { var r = b.getBoundingClientRect(); b.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, clientX: r.left + 5, clientY: r.top + 5 })); }
      BE.settle(1.05);
    }];
  }
  var MOMENTS = {
    menu: MENU,
    menu_to_boss: MENU.concat(press(function () { return menuItem('play'); })),
    boss_to_char: boss('glacius').concat(press(function () { return button('Choose Character'); })),
    boss_back: boss('glacius').concat(press(function () { return button('Back'); })),
    char_back: chr('glacius').concat(press(function () { return button('Back'); })),
    char_to_hunt: begin('glacius'),
    hunt: begin('glacius').concat(wait(1.15)),
    pause: begin('glacius').concat(wait(7), [function () { key('Escape'); }]),
    quit_menu: begin('glacius').concat(wait(7), [function () { key('Escape'); }], wait(1), press(function () { return button('Quit to Menu'); }), wait(0.5), holdDown()),
    random_hunt: begin('random'),
    random_reveal: begin('random').concat(wait(1.15)),
    settings: MENU.concat(press(function () { return menuItem('settings'); })),
    help: MENU.concat(press(function () { return menuItem('help'); })),
    // the endings keep the player's picks: Pyraxis + Ranger (scenario B) wins, Glacius + Warden (A) dies to the Ogre
    // Brute, Morvath + Ranger (turn 0 at the camp) is corrupted; -At past ~4 s shows the Run Summary of that hunt
    live_victory: ending('pyraxis', 'ranger', 'F7'),
    live_died: ending('glacius', 'warden', 'F8'),
    live_corrupted: ending('morvath', 'ranger', 'F9'),
    live_abandon: begin('pyraxis', 'ranger').concat(wait(7), [function () { key('Escape'); }], wait(1), press(function () { return button('Abandon Hunt'); }), wait(0.5), holdDown())
  };

  BE.flowshot = function (name, at) {
    var saved = BE.params.at;
    function ready() { document.body.setAttribute('data-ready', '1'); }
    if (name === 'boot_curtain') { BE.params.at = at != null ? at : 2.2; BE.playFlow(); BE.params.at = saved; ready(); return; }
    if (name === 'inventory') {   // the navigator's registry: every screen, its state count and labels, TODO flags
      var lines = BE.screenList.filter(function (s) { return !s.ref; }).map(function (s) {
        return (s.todo ? 'TODO ' : '') + s.num + ' ' + s.title + ' (' + s.states.length + '): ' + s.states.map(function (st) { return (st.todo ? '[TODO] ' : '') + st.label; }).join(' | ');
      });
      var box = BE.h('pre', { style: 'position:fixed;left:0;top:0;right:0;bottom:0;z-index:5000;margin:0;padding:8px;background:#0C0B10;color:#EDE4D0;font:11px/1.35 Consolas,monospace;white-space:pre-wrap' });
      box.textContent = BE.screenList.filter(function (s) { return !s.ref; }).length + ' screens\n' + lines.join('\n');
      document.body.appendChild(box); ready(); return;
    }
    var steps = MOMENTS[name];
    if (!steps) { BE.reportError('flowshot: unknown moment ' + name + ' (boot_curtain, ' + Object.keys(MOMENTS).join(', ') + ')'); return; }
    BE.params.at = null;            // the flow's own settles run to rest; only the final one stops at `at`
    var i = 0;
    (function next() {
      if (i < steps.length) { steps[i++](); setTimeout(next, 60); return; }
      BE.params.at = saved;
      BE.settle(at != null ? at : null);
      ready();
    })();
  };
})();
