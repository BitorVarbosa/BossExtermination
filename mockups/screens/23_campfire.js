/* =====================================================================================================================
   Screen 23 · Campfire dialog (the camp summary) — GDD §13.9 (the Hunter's Camp), §4.6 (rest beside the campfire),
   §13.7 (fountain states), §12.4 (Lair Intel), §15.4 (POI dialogs: stage and turns left, Lair Intel, known fountains and
   states, the rest line, [Leave]), §15.6 (HUD corruption lines), §16.11 (POI dialog motion), §17.8 (campfire embers).
   Scenario A (Standard vs Glacius, Warden L7, turn 412) back at the Hunter's Camp after a Recall. The summary: THE HUNT
   (the corruption bar with its stage ticks, "Stage 3 of 6 · 788 turns left", the next stage's line), LAIR INTEL
   (◆◆◇ 2/3), KNOWN FOUNTAINS (Hunter's Spring READY, Fernhollow Spring READY, Harrowgate Spring COOLING 42, with the §14
   map icons), the rest line "Rest within 2 cells (Shift+R): +2% Max HP per round."; [Leave]. Opening the summary is
   free. Motion: §16.11's opening through screen 10's kit; the corruption fill counts up (DD counter, 0.5 s QUAD out),
   the Intel pips pop one by one, the fountain rows stage 0.02 s apart (DD rows); embers rise from the campfire (idle).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui;
  function kit() { var s = BE.screens[10]; return s && s.kit; }
  var GLACIUS = '#8FE6FF';
  // A's discovered fountains at turn 412, as the World Map (screen 8) and the Messages log (screen 26) have them:
  // Fernhollow Spring drunk on turn 126, Harrowgate Spring on turn 304 (cools 150 turns: flows again on 454, 42 left)
  var FOUNTAINS = [
    { name: 'Hunter\'s Spring', region: 'The Heartland', state: 'ready' },
    { name: 'Fernhollow Spring', region: 'Fernhollow Wood', state: 'ready' },
    { name: 'Harrowgate Spring', region: 'Harrowgate Heights', state: 'cooling', turns: 42 }
  ];

  function fountainRow(f) {
    var icon = BE.art('map:fountain_' + f.state, { size: 12, short: '·' });
    icon.classList.add('cf-ficon');
    var st = f.state === 'ready' ? h('span.MicroInfoLabel.cf-fstate', { text: 'READY' })
      : f.state === 'cooling' ? h('span.MicroWarningLabel.cf-fstate', { text: 'COOLING ' + f.turns })
        : h('span.MicroDangerLabel.cf-fstate', { text: 'SCORCHED' });
    return h('div.cf-frow', icon, h('span.BodyLabel.cf-fname', { text: f.name }), h('span.MutedLabel.cf-freg', { text: ' · ' + f.region }), st);
  }
  // embers (§17.8: the flame is static, the embers are VFX): 7 pixels rising and fading out of phase
  function embers(art) {
    var host = h('div.cf-embers');
    art.appendChild(host);
    var seeds = [[28, 0.0], [34, 0.37], [31, 0.71], [37, 0.15], [26, 0.52], [33, 0.86], [30, 0.29]];
    var dots = seeds.map(function (s) { var d = h('i'); host.appendChild(d); return d; });
    BE.idle(function (t) {
      dots.forEach(function (d, i) {
        var per = 1.4 + 0.2 * (i % 3), ph = ((t / per) + seeds[i][1]) % 1;
        var x = seeds[i][0] + Math.round(2 * Math.sin((ph + i) * 6.283)), y = Math.round(30 - 26 * ph);
        BE.at(d, x, y, 1, 1);
        d.style.opacity = BE.off() ? 0 : (1 - ph).toFixed(2);
        d.style.background = ph < 0.45 ? '#FFD27A' : '#E8692A';
      });
    }, host);
  }

  function build(root, ctx) {
    var K = kit();
    if (!K) { BE.reportError('screen 23: the POI kit of screen 10 is not loaded'); return; }
    var A = ctx.scenario('A');
    // the run at the Hunter's Camp (the hunt-start camp world: campfire, tent, Elder Maren, the trader, Hunter's Spring)
    // with A's sidebar; Elder Maren's Meat for the Camp is accepted (…)
    var hud = K.run(root, ctx, { world: { id: 'camp', glyphs: { elder_maren: 'quest_accepted' } }, patch: { region: { name: 'The Heartland' }, calm: true },
      log: [{ t: 'You pick up 2 Iron Ore. (Iron Ore 2/4)', tone: 'quest', old: true }, { t: 'You read the Scroll of Recall.', old: true },
        { t: 'You arrive at the Hunter\'s Camp.' }] });
    if (!hud) return;
    var corr = U.corruptionBar({ turn: A.turn, maxTurns: A.maxTurns, stage: A.stage, w: 296 });
    corr.classList.add('cf-corr');
    var pips = U.intelPips(A.lairIntel, 3, GLACIUS);
    var rows = FOUNTAINS.map(fountainRow);
    var body = [
      K.section('THE HUNT', [
        corr,
        K.line('BodyLabel.cf-stage', [{ text: 'Stage 3 of 6', cls: 'HuntLabel' }, ' · ', { text: A.turnsLeft + ' turns left' }]),
        K.line('MutedLabel', A.nextStage)
      ]),
      K.section('LAIR INTEL', [K.line('HuntLabel.cf-intel', [pips, { text: '  2/3: its obelisks are circled on your map.' }])]),
      K.section('KNOWN FOUNTAINS', rows),
      K.line('BodyLabel.cf-rest', [U.glyph('heart', 'var(--hp)'), ' Rest within 2 cells (Shift+R): +2% Max HP per round.'])
    ];
    var leave = K.button('Leave');
    var d = K.dialog(hud, { w: 320, portrait: 'campfire', name: 'Hunter\'s Camp', subtitle: 'CAMPFIRE · THE HEARTLAND', body: body, buttons: [leave], cls: 'hunt-glacius' });
    embers(d.art);
    ctx.cf = { hud: hud, d: d, corr: corr, pips: pips, rows: rows, A: A };
    function doLeave() { K.leave(d); }
    K.click(d, leave, doLeave);
    K.keys(ctx, d, doLeave, doLeave);   // the summary's only button: Enter leaves too
  }

  function enter(ctx) {
    var c = ctx.cf, K = kit();
    if (!c || !K) return;
    K.open(c.d);
    if (BE.off()) return;
    // THE HUNT block stages at 0.10 s: the corruption fill counts up from 0 (DD counter, 0.5 s QUAD out) with its text
    var fill = c.corr.querySelector('.fill'), txt = c.corr.querySelector('.corr-text.left'), A = c.A;
    fill.style.setProperty('--v', 0); txt.textContent = 'CORRUPTION 0/' + A.maxTurns;
    ctx.tween({ from: 0, to: A.turn, dur: 0.5, delay: 0.12, ease: BE.ease.outQuad, update: function (v) {
      fill.style.setProperty('--v', (v / A.maxTurns).toFixed(4)); txt.textContent = 'CORRUPTION ' + Math.round(v) + '/' + A.maxTurns;
    } });
    // the Intel pips pop one by one (300/10 from 0, 0.05 s apart) once their block is in
    Array.prototype.slice.call(c.pips.children).forEach(function (p, i) {
      var s = BE.body(p, { pivot: '50% 50%' }).spring('cfS', 's', BE.K.SLOT);
      s.setTarget(0, true); s.snap(0);
      ctx.after(0.16 + 0.05 * i, function () { s.setTarget(1, true); });
    });
    // the fountain rows: DD rows 0.02 s apart after their header
    c.rows.forEach(function (r, i) { K.stage(r, 0.17 + 0.02 * i); });
  }

  BE.screen({
    num: 23, slug: 'campfire', title: 'Campfire dialog (§13.9)',
    arrive: 'none',
    live: 'summary',
    states: [
      { id: 'summary', label: 'Camp summary',
        caption: 'The camp summary (§13.9, §15.4): A at the Hunter\'s Camp, turn 412. THE HUNT: the corruption bar, "Stage 3 of 6 · 788 turns left" and "Stage 4 in 188 turns: Glacius\'s scales harden (Guard 6)."; LAIR INTEL ◆◆◇ 2/3; KNOWN FOUNTAINS with their states, as the World Map has them at turn 412 (Hunter\'s Spring READY, Fernhollow Spring READY, Harrowgate Spring COOLING 42: A hunts Glacius, so none is scorched); "Rest within 2 cells (Shift+R): +2% Max HP per round."; [Leave]. Opening it is free. R replays: the fill counts up, the pips pop, the rows stage in; embers rise from the fire.',
        build: build, enter: enter }
    ]
  });
})();
