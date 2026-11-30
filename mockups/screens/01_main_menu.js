/* =====================================================================================================================
   Screen 1 · Main Menu (S2) — GDD §2 S2, §15.9 row 1, §16.2 S9 S15 S18, §16.12, §17.6.
   The title as text (Jersey 10 display) with the letter flight (S18), DD's logo shine once they land then every 8 s,
   and the idle letter bob (+-1 px, 2.4 s, 0.15 s apart); Play / Settings / Help / Quit as DD MainMenuButtons on DH's
   springs (S9: 1.1 + a +-75 deg/s tilt toward the pointer, press -10 /s); the panel and its buttons spring up as in
   DH's MainMenuUI (S15: the panel from 2x its height below after 0.15 s on 100/8.21, the buttons from half the
   canvas below 0.10 s later on 70/6); the version at the bottom right; the night Hunter's Camp backdrop
   (BE.backdrops.camp: tiles, campfire, embers, the last hunted boss breathing on the horizon).
   Keys: Up/Down move focus, Enter activates, F1 = Help. Quit closes the game without a confirmation.
   ===================================================================================================================== */
(function () {
  'use strict';
  var h = BE.h, K = BE.K;
  var PANEL = { x: 64, y: 96 }, BTN_Y = 100, BTN_GAP = 8;

  // 16 x 16 well icons drawn in code (white, used as a mask so they take the button's colour)
  var ICONS = {
    play: ['................', '....##..........', '....###.........', '....####........', '....#####.......', '....######......', '....#######.....', '....########....',
      '....########....', '....#######.....', '....######......', '....#####.......', '....####........', '....###.........', '....##..........', '................'],
    settings: ['................', '.......##.......', '...##.####.##...', '...##########...', '....###..###....', '..####....####..', '..###......###..', '...##......##...',
      '...##......##...', '..###......###..', '..####....####..', '....###..###....', '...##########...', '...##.####.##...', '.......##.......', '................'],
    help: ['................', '.....######.....', '....########....', '...###....###...', '...##......##...', '...........##...', '..........###...', '.........###....',
      '........###.....', '.......###......', '.......##.......', '.......##.......', '................', '.......##.......', '.......##.......', '................'],
    quit: ['................', '.########.......', '.#......#.......', '.#......#.......', '.#......#..#....', '.#......#..##...', '.#...##########.', '.#...##########.',
      '.#......#..##...', '.#......#..#....', '.#......#.......', '.#......#.......', '.########.......', '................', '................', '................']
  };
  var iconCache = {};
  function iconURL(name) {
    if (iconCache[name]) return iconCache[name];
    var c = document.createElement('canvas'); c.width = 16; c.height = 16;
    var g = c.getContext('2d'); g.fillStyle = '#fff';
    ICONS[name].forEach(function (row, y) { for (var x = 0; x < 16; x++) if (row[x] === '#') g.fillRect(x, y, 1, 1); });
    return (iconCache[name] = c.toDataURL());
  }
  function icon(name) {
    var url = 'url(' + iconURL(name) + ')';
    return h('span.mm-icon', { style: { webkitMaskImage: url, maskImage: url } });
  }

  var LABELS = [['Play', 'play'], ['Settings', 'settings'], ['Help', 'help'], ['Quit', 'quit']];

  function build(variant) {
    return function (root, ctx) {
      var W = ctx.W, H = ctx.H;
      root.classList.add('mm-screen');
      // the panel (DH MenuContainer): the title and the button column
      var panel = BE.at(h('div.mm-panel'), PANEL.x, PANEL.y, 420, 300);
      var title = BE.ui.gameTitle();
      BE.at(title, 0, 0);
      panel.appendChild(title);
      var col = BE.at(h('div.mm-buttons'), 0, BTN_Y, 270, 4 * 36 + 3 * BTN_GAP);
      var buttons = LABELS.map(function (l, i) {
        var b = BE.ui.button(l[0], { kind: 'menu', icon: icon(l[1]) });
        BE.at(b, 0, i * (36 + BTN_GAP));
        b.setAttribute('data-action', l[1]);
        col.appendChild(b);
        return b;
      });
      panel.appendChild(col);
      root.appendChild(panel);
      // the version, bottom right; the key hint, bottom left
      var ver = h('div.MicroDimLabel.mm-version', { text: 'BOSS EXTERMINATION ' + BE.version.replace(/ \(.*\)/, '') + ' · M2 MOCKUP' });
      root.appendChild(ver);
      BE.at(ver, null, H - 17); ver.style.right = '8px';
      var hint = BE.at(h('div.mm-hint', BE.ui.keycap('UP'), h('span.MicroDimLabel', { text: ' / ' }), BE.ui.keycap('DOWN'),
        h('span.MicroDimLabel', { text: ' CHOOSE  ' }), BE.ui.keycap('ENTER'), h('span.MicroDimLabel', { text: ' SELECT  ' }), BE.ui.keycap('F1'), h('span.MicroDimLabel', { text: ' HELP' })), 8, H - 19);
      root.appendChild(hint);

      ctx.parts = { panel: panel, title: title, col: col, buttons: buttons };
      BE.motion.paintFill(title);

      // forced states for the screenshots (the springs settle there in ?static=1)
      if (variant === 'play_hover') {
        buttons[0].rig.show('hover', 1);
        root.appendChild(BE.ui.cursor('hand', PANEL.x + 214, PANEL.y + BTN_Y + 20));
      }
      if (variant === 'keyboard_focus') buttons[1].rig.show('focus');

      wire(root, ctx, buttons, variant === 'keyboard_focus' ? 1 : -1);
    };
  }

  // keyboard focus (Up/Down), Enter, F1; the buttons' actions in the live flow
  function wire(root, ctx, buttons, start) {
    var focus = start;
    function setFocus(i) {
      buttons.forEach(function (b, j) { if (j !== i && b.classList.contains('focus')) { b.classList.remove('focus'); b.rig.exit(); } });
      focus = i;
      if (i >= 0) { buttons[i].classList.add('focus'); buttons[i].rig.enter(1); }
    }
    function activate(i) {
      var b = buttons[i], act = b.getAttribute('data-action');
      b.rig.press();
      b.classList.add('pressed');
      ctx.after(0.07, function () { b.classList.remove('pressed'); });
      ctx.after(0.12, function () {
        if (act === 'play') ctx.go('boss_selection', { via: 'swap', dir: 'forward' });
        else if (act === 'settings') ctx.go('settings', { via: 'swap', dir: 'forward' });
        else if (act === 'help') ctx.go('help', { via: 'swap', dir: 'forward' });
        else if (act === 'quit') quit(root, ctx);
      });
    }
    buttons.forEach(function (b, i) {
      b.addEventListener('click', function () { activate(i); });
      b.addEventListener('pointerenter', function () { if (focus >= 0 && focus !== i) { buttons[focus].classList.remove('focus'); focus = -1; } });
    });
    ctx.onKey(function (e) {
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { var n = buttons.length; setFocus(focus < 0 ? 0 : (focus + (e.key === 'ArrowDown' ? 1 : -1) + n) % n); return true; }
      if ((e.key === 'Enter' || e.key === ' ') && focus >= 0) { activate(focus); return true; }
      if (e.key === 'F1') { ctx.go('help', { via: 'swap', dir: 'forward' }); return true; }
      return false;
    });
  }
  // Quit: no confirmation (nothing can be lost here). In the mockup: a 0.4-s fade to void, a line, then back.
  function quit(root, ctx) {
    var veil = BE.at(h('div.mm-quit', h('div.MicroLabel', { text: 'The game closes. (Mockup: back to the menu.)' })), 0, 0, ctx.W, ctx.H);
    root.appendChild(veil);
    var b = BE.body(veil); b.set('opacity', 0);
    ctx.tween({ from: 0, to: 1, dur: 0.4, update: function (v) { b.set('opacity', v); } });
    ctx.after(1.6, function () { ctx.tween({ from: 1, to: 0, dur: 0.3, update: function (v) { b.set('opacity', v); }, done: function () { veil.remove(); } }); });
  }

  // S15 spring-in, S18 letter flight, then the bob and DD's logo shine
  function enter(ctx) {
    var p = ctx.parts, H = ctx.H;
    var panelH = 268;
    // back from Boss Selection, Settings, Help or the Run Summary (S16 back swap): the swap already drops the whole
    // screen in from above, so S15's panel spring (from below) would fight it; the button column is staged as on every
    // menu arrival (S17: 60 px below on DH's button spring 70/6, 0.10 s after the panel) and the title letters fly in
    if (ctx.arrive === 'swap') {
      BE.motion.stageOne(p.col, 'buttons', 0.18);
    } else if (!BE.off()) {
      var y1 = BE.body(p.panel).spring('s15', 'y', K.MENU_PANEL);
      var y2 = BE.body(p.col).spring('s15', 'y', K.MENU_BUTTONS);
      y1.hold(2 * panelH); y2.hold(H / 2);   // held below until their delays (DH snaps them there, then springs)
      ctx.after(0.15, function () { y1.setTarget(0, true); });
      ctx.after(0.25, function () { y2.setTarget(0, true); });
    }
    var landed = BE.motion.letters(p.title, { start: 0.2 });
    var t0 = BE.clock.idleT;
    BE.motion.letterBob(p.title, { from: t0 + landed });
    BE.motion.shine(p.title, { first: t0 + landed, period: 8 });
  }

  var CAP = 'Title text (Jersey 10) with the letter flight (S18), DD\'s logo shine and the idle bob; Play / Settings / Help / Quit on DH button springs (S9); the panel and buttons spring up (S15); the version; the night Hunter\'s Camp backdrop (tiles, campfire and embers, the last hunted boss breathing on the horizon).';
  BE.screen({
    num: 1, slug: 'main_menu', title: 'Main Menu (S2)', live: 'idle', backdrop: 'camp',
    states: [
      { id: 'idle', label: 'Idle', caption: 'Idle. ' + CAP, build: build('idle'), enter: enter },
      { id: 'play_hover', label: 'Play hovered', caption: 'Play hovered: the hover tablet, scale 1.1 on 150/10 (the +-75 deg/s tilt kick has settled), the hand cursor. ' + CAP, build: build('play_hover'), enter: enter },
      { id: 'keyboard_focus', label: 'Keyboard focus (Settings)', caption: 'Keyboard focus on Settings (Up/Down): DD\'s focus frame with the gold pointer and the warm glow; focus acts like hover (1.1). ' + CAP, build: build('keyboard_focus'), enter: enter }
    ]
  });
})();
