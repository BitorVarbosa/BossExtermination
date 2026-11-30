/* =====================================================================================================================
   Screen 22 · Clue-site dialog — GDD §13.8 (clue sites), §12.4 (Lair Intel), §12.8 (Glacius's sites and lines),
   §15.4 (POI dialogs), §15.6 (clue-site lines), §16.11 (POI dialog motion), §17 (the inspected look: a shader dim).
   Scenario A (Glacius, Warden L7) in Stonewatch Fells (R2): Glacius's R2 site, the Shattered Ice Totem. Uninspected:
   the moment before A's inspection (turn 411, Lair Intel 1, XP 39/75): its window text, "+1 Lair Intel (1 → 2) · +6 XP"
   (an R2 site's 8 XP at the hunt XP rate) and [Inspect · 1 TURN]. INSPECTED: A at turn 412 (Lair Intel 2/3, XP 45/75)
   bumping it again: the window only shows its text, the story line it gave, the dimmed site and the INSPECTED stamp.
   Motion: §16.11's opening through screen 10's kit; the Intel preview's new pip pops in and glints; the INSPECTED
   stamp slams down last (scale 1.6 -> 1 on 300/10). Live: Inspect closes the dialog (1 turn): the tracker's new pip
   pings, the hunt toast "Lair Intel 2/3: ..." and the log's story line follow.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui, M = BE.motion;
  function kit() { var s = BE.screens[10]; return s && s.kit; }
  var GLACIUS = '#8FE6FF';
  var SITE = {
    name: 'Shattered Ice Totem', art: 'prop:shattered_ice_totem',
    text: 'A totem of blue ice: a lizard coiled around three standing stones.',       // §12.8 window text
    story: 'Carved below: ‘Break the stones, then the scales.’'                // §12.8 story line on Inspect
  };

  // the Intel preview: ◆◇◇ » ◆◆◇ (the gained pip pops and glints)
  function intelPreview() {
    var before = U.intelPips(1, 3, GLACIUS), after = U.intelPips(2, 3, GLACIUS);
    var row = h('div.cs-intel', before, h('span.MutedLabel', { text: ' » ' }), after);
    row.newPip = after.children[1];
    return row;
  }

  var STATES = {
    uninspected: {
      run: { turn: 411, patch: { intel: 1, xp: [39, 75], calm: true, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        log: [{ t: 'You pick up 2 Iron Ore. (Iron Ore 2/4)', tone: 'quest', old: true }, { t: 'You slay the Owlbear. (+7 XP)', old: true },
          { t: 'Something here bears Glacius\'s mark: a Shattered Ice Totem.', tone: 'hunt' }] },
      dialog: function (K) {
        var prev = intelPreview();
        return {
          body: [
            K.line('BodyLabel', SITE.text),
            K.section('IF YOU INSPECT', [
              K.line('BodyLabel', [{ text: '+1 Lair Intel (1 → 2)', cls: 'HuntLabel' }, ' · ', { text: '+6 XP', cls: 'XpLabel' }]),
              prev]),
            K.line('MutedLabel', 'Inspecting takes 1 turn. Each site can be inspected once.')
          ],
          preview: prev, primary: 'Inspect'
        };
      }
    },
    inspected: {
      run: { patch: { calm: true, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        log: [{ t: 'You inspect the Shattered Ice Totem. (+6 XP)', tone: 'hunt', old: true },
          { t: SITE.story + ' Lair Intel 2/3', tone: 'hunt', old: true }, { t: 'You step back to the Shattered Ice Totem.' }] },
      dialog: function (K) {
        return {
          dim: true,
          body: [
            K.line('MutedLabel', SITE.text),
            K.line('HuntLabel', SITE.story),
            K.line('MicroLabel.cs-when', [U.intelPips(2, 3, GLACIUS), { text: '  LAIR INTEL 2/3 · INSPECTED ON TURN 411' }])
          ],
          stamp: true
        };
      }
    }
  };

  function build(id) {
    return function (root, ctx) {
      var K = kit();
      if (!K) { BE.reportError('screen 22: the POI kit of screen 10 is not loaded'); return; }
      var hud = K.run(root, ctx, STATES[id].run);
      if (!hud) return;
      var spec = STATES[id].dialog(K);
      var leave = K.button('Leave'), act = spec.primary ? K.button(spec.primary, { kind: 'primary', chip: '1 TURN' }) : null;
      var d = K.dialog(hud, { w: 320, portrait: SITE.art, portraitLabel: 'shattered ice totem (new art)', dim: spec.dim, name: SITE.name,
        subtitle: 'SIGN OF GLACIUS', subtitleHunt: true, body: spec.body, buttons: [leave, act], cls: 'hunt-glacius' });
      var stamp = null;
      if (spec.stamp) {   // "INSPECTED" (§15.4): a stamp across the head, beside the name
        stamp = h('div.cs-stamp', U.glyph('check', 'var(--success)'), h('span', { text: 'INSPECTED' }));
        d.dlg.querySelector('.qg-head').appendChild(stamp);
      }
      ctx.cs = { hud: hud, d: d, spec: spec, stamp: stamp, act: act };

      function doLeave() { K.leave(d); }
      function doInspect() {
        if (!act) return;
        K.leave(d, function () {
          // the act's round: +1 Lair Intel (the tracker's new pip pings), +6 XP, the hunt toast and the story line
          K.patch(hud, { intel: 2, xp: [45, 75] });
          var pip = hud.bossTracker.pips.children[1];
          if (pip) { M.hop(pip, true); BE.body(pip, { pivot: '50% 50%' }).spring('csPing', 's', BE.K.SLOT).kick(6); }
          hud.toast('Lair Intel 2/3: the Frost Obelisks are marked on your map.', { kind: 'hunt' });
          hud.addLog({ t: 'You inspect the Shattered Ice Totem. (+6 XP)', tone: 'hunt' });
          hud.addLog({ t: SITE.story + ' Lair Intel 2/3', tone: 'hunt' });
        });
      }
      K.click(d, leave, doLeave);
      if (act) K.click(d, act, doInspect);
      K.keys(ctx, d, doLeave, doInspect);
    };
  }
  function enter(ctx) {
    var c = ctx.cs, K = kit();
    if (!c || !K) return;
    var t = K.open(c.d);
    if (c.spec.preview && !BE.off()) {
      // the gained pip pops in (S7 300/10 from 0) and glints on a slow loop
      var pip = c.spec.preview.newPip, b = BE.body(pip, { pivot: '50% 50%' }), s = b.spring('csS', 's', BE.K.SLOT);
      s.setTarget(0, true); s.snap(0);
      ctx.after(0.30, function () { s.setTarget(1, true); });
      ctx.idle(function (it) { pip.style.filter = (it % 2.4) < 0.18 ? 'brightness(1.8)' : ''; }, pip);
    }
    if (c.stamp) {   // the stamp slams down last (1.6 -> 1 on 300/10), with a 2-px dialog shake
      M.slam(c.stamp, 1.6, t + 0.08);
      ctx.after(t + 0.16, function () { M.shake(c.d.dlg, 2, 'y'); });
    }
  }

  BE.screen({
    num: 22, slug: 'clue_site', title: 'Clue-site dialog (§13.8)',
    arrive: 'none',
    live: 'uninspected',
    states: [
      { id: 'uninspected', label: 'Uninspected',
        caption: 'Uninspected (§13.8, §15.4): Glacius\'s R2 site, the Shattered Ice Totem, "SIGN OF GLACIUS" in hunt; its window text (§12.8), "+1 Lair Intel (1 → 2) · +6 XP" (an R2 site: 8 XP × 0.8) with the pips ◆◇◇ » ◆◆◇, [Leave] [Inspect · 1 TURN]. A one turn before its inspection (turn 411, Lair Intel 1, XP 39/75). The site prop is the new 128-px art (assets/sprites/props/shattered_ice_totem.png). Live: Inspect closes the dialog, the tracker pip pings, the hunt toast and story line follow.',
        build: build('uninspected'), enter: enter },
      { id: 'inspected', label: 'INSPECTED',
        caption: 'INSPECTED (§13.8): A at turn 412 (Lair Intel 2/3, XP 45/75) bumps the site again: the window only shows its text, the story line it gave ("Carved below: ‘Break the stones, then the scales.’"), the dimmed site (the inspected look is a shader dim, §17) and the INSPECTED stamp, which slams down last. [Leave] only.',
        build: build('inspected'), enter: enter }
    ]
  });
})();
