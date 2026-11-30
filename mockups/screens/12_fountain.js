/* =====================================================================================================================
   Screen 12 · Fountain dialog — GDD §13.7 (fountains), §13.1 (refusals), §15.4 (POI dialogs), §15.6 (fountain lines),
   §16.11 (POI dialog motion), §17.8 (fountain sparkle).
   The POI dialog shell of screen 10's kit (BE.screens[10].kit), 320 wide, over the run (BE.hud). States: Ready (A's
   Warden at HP 41/108, Energy 3/18, Burn and Chilled: the §15.4 preview line), Cooling 87 (Elmbrook Spring), Scorched
   (scenario B: Pyraxis scorches fountains from stage 5, so B is shown at turn 812) and the inline refusal "You are
   already whole." (Drink pressed at full HP and Energy). Motion: §16.11's opening (scrim, frame, the well BOUNCE with
   the portrait's DH wobble, staged blocks and buttons), S9 buttons, the ready basin's sparkle (idle), the refusal's DD
   shake. Live: Esc = Leave, Enter = Drink (0.25-s guard); a drink closes the dialog and restores the sidebar.
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE, h = BE.h, U = BE.ui;
  function kit() { var s = BE.screens[10]; return s && s.kit; }
  var DOT = ' · ';

  // the ready basin's sparkle (§17.8 fountain sparkle): 6 seeded glints over the water, blinking out of phase
  function sparkle(wellArt) {
    var host = h('div.fn-sparkle');
    wellArt.appendChild(host);
    var pts = [[22, 18], [37, 16], [29, 21], [44, 20], [18, 22], [33, 13]];
    var dots = pts.map(function (p, i) { var d = BE.at(h('i'), p[0], p[1], 2, 2); d.style.opacity = i % 2 ? 0 : 1; host.appendChild(d); return d; });
    BE.idle(function (t) {
      dots.forEach(function (d, i) {
        var ph = (t / 1.3 + i * 0.37) % 1;
        d.style.opacity = BE.off() ? (i % 2 ? 0 : 0.8) : (ph < 0.18 ? 1 : ph < 0.3 ? 0.4 : 0);
      });
    }, host);
  }

  // the cooling bar: 150 turns, the elapsed part filled (63 of 150 = flows again in 87)
  function coolingBar(left) {
    var b = U.bar({ kind: 'mana', value: 150 - left, max: 150, w: 296, h13: true, text: 'COOLING · FLOWS AGAIN IN ' + left + ' TURNS' });
    b.classList.add('fn-cool');
    return b;
  }

  var STATES = {
    ready: {
      // a later moment of A (turn 426, illustrative: not turn 412's HP 71 / Energy 9), so its sidebar never claims turn 412
      run: { turn: 426, hp: 41, pool: 3, patch: { conditions: [{ id: 'burn', chip: 'BURN 2' }, { id: 'chilled', chip: 'CHILLED 2' }], calm: true, hp: 41,
        hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        log: [{ t: 'The Frost Obelisk\'s Rime Field chills you. (Chilled ×2)', old: true }, { t: 'The Fire Imp\'s Searing Touch hits you for 7. (Burn ×2)', tone: 'hurt', old: true },
          { t: 'You reach Stonewatch Spring.' }] },
      dialog: function (K) {
        return {
          name: 'Stonewatch Spring', portrait: 'fountain_ready', subtitle: 'FOUNTAIN · READY', subtitleColor: 'var(--info)', sparkle: true,
          body: [
            K.line('BodyLabel', 'Restores health and Energy in full and cleanses harmful conditions.'),
            // §15.4: "· recharges Second Wind" ends the preview only while the hero's Second Wind is spent; A's L7
            // Warden learns it at L8 (§5), so the preview stops at the cleanse
            K.section('IF YOU DRINK', [K.line('BodyLabel', [
              { text: 'HP 41 » 108', color: 'var(--hp)' }, DOT, { text: 'Energy 3 » 18', color: 'var(--energy)' }, DOT,
              'cleanses ', { text: 'Burn', color: 'var(--cond-burn)' }, ', ', { text: 'Chilled', color: 'var(--cond-chilled)' }])]),
            K.line('MutedLabel', 'Drinking takes 1 turn; then it cools for 150 turns.')
          ],
          primary: true
        };
      }
    },
    cooling: {
      run: { patch: { region: { name: 'Elmbrook Meadow' }, calm: true, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        log: [{ t: 'You drink from Elmbrook Spring: fully restored.', tone: 'gain', old: true }, { t: 'You slay the Wild Boar. (+5 XP)', old: true },
          { t: 'You reach Elmbrook Spring.' }] },
      dialog: function (K) {
        return {
          name: 'Elmbrook Spring', portrait: 'fountain_cooling', subtitle: 'FOUNTAIN · COOLING', subtitleColor: 'var(--warning)',
          body: [
            K.line('MutedLabel', 'Restores health and Energy in full and cleanses harmful conditions.'),
            coolingBar(87),
            K.line('MutedLabel', 'You drank here on turn 349. A Scroll of Recall can still bring you here.')
          ],
          refusal: 'The water is still: it flows again in 87 turns.'
        };
      }
    },
    scorched: {
      // stage 5 wakes Pyraxis (§12.9: AWAKE in its lair), so the tracker's gate chip reads AWAKE; §3's stage log line
      run: { scenario: 'B', turn: 812, gateChip: 'AWAKE', patch: { corruption: { turn: 812, stage: 5 } },
        log: [{ t: 'Pyraxis wakes. The springs begin to boil (stage 5/6): 400 turns left.', tone: 'hunt', old: true },
          { t: 'Far away, Pyraxis scorches Coldwell Spring.', tone: 'hunt', old: true },
          { t: 'You reach Coldwell Spring: its basin is cracked and dry.' }] },
      dialog: function (K) {
        return {
          name: 'Coldwell Spring', portrait: 'fountain_scorched', subtitle: 'FOUNTAIN · SCORCHED', subtitleColor: 'var(--danger)', hunt: 'hunt-pyraxis',
          body: [
            K.line('DimLabel', 'Restores health and Energy in full and cleanses harmful conditions.'),
            K.line('MutedLabel', 'Scorched by Pyraxis on turn 800: dry for good. No Scroll of Recall can reach it.')
          ],
          refusal: 'Pyraxis boiled this spring dry.'
        };
      }
    },
    refused: {
      // another moment of A (turn 433, illustrative), full after a potion and a tonic
      run: { turn: 433, hp: 108, pool: 18, patch: { conditions: [], calm: true, hp: 108, hide: ['ogre_brute', 'skull_spider', 'owlbear'] },
        log: [{ t: 'You drink the Health Potion. (+32 HP)', old: true }, { t: 'You drink the Energy Tonic. (+5 Energy)', old: true },
          { t: 'You are already whole.', tone: 'warn' }] },
      dialog: function (K) {
        return {
          name: 'Stonewatch Spring', portrait: 'fountain_ready', subtitle: 'FOUNTAIN · READY', subtitleColor: 'var(--info)', sparkle: true,
          body: [
            K.line('BodyLabel', 'Restores health and Energy in full and cleanses harmful conditions.'),
            K.section('IF YOU DRINK', [K.line('MutedLabel', [{ text: 'HP 108/108' }, DOT, { text: 'Energy 18/18' }, DOT, 'nothing to cleanse'])]),
            K.line('MutedLabel', 'Drinking takes 1 turn; then it cools for 150 turns.')
          ],
          primary: true, refusal: 'You are already whole.', refusalOnPress: true
        };
      }
    }
  };

  function build(id) {
    return function (root, ctx) {
      var K = kit();
      if (!K) { BE.reportError('screen 12: the POI kit of screen 10 is not loaded'); return; }
      var S = STATES[id];
      var hud = K.run(root, ctx, S.run);
      if (!hud) return;
      var spec = S.dialog(K);
      var leave = K.button('Leave'), drink = spec.primary ? K.button('Drink', { kind: 'primary', chip: '1 TURN' }) : null;
      var body = spec.body.slice(), refusal = null, unstaged = [];
      if (spec.refusal) { refusal = h('div.DangerLabel.fn-refusal', { text: spec.refusal }); (spec.refusalOnPress ? unstaged : body).push(refusal); }
      var d = K.dialog(hud, { w: 320, portrait: spec.portrait, name: spec.name, subtitle: spec.subtitle, subtitleColor: spec.subtitleColor,
        body: body, unstaged: unstaged, buttons: [leave, drink], cls: spec.hunt });
      if (spec.sparkle) sparkle(d.art);
      ctx.fn = { hud: hud, d: d, spec: spec, drink: drink, refusal: refusal };

      // live: Leave closes; Drink drinks (1 turn: the dialog closes, the sidebar fills, the log and toast follow) or is
      // refused inline (no turn: the line shakes)
      function doLeave() { K.leave(d); }
      function doDrink() {
        if (!drink) { if (refusal) K.refuse(refusal); return; }
        if (spec.refusalOnPress) { if (drink.rig) drink.rig.press(); K.refuse(refusal); return; }
        K.leave(d, function () {
          K.patch(hud, { conditions: [], calm: true, hp: hud.model.maxHp, pool: hud.model.maxPool });
          hud.toast('You drink from ' + spec.name + ': fully restored.', { kind: 'success' });
          hud.addLog({ t: 'You drink from ' + spec.name + ': fully restored.', tone: 'gain' });
        });
      }
      K.click(d, leave, doLeave);
      if (drink) K.click(d, drink, doDrink);
      K.keys(ctx, d, doLeave, doDrink);
    };
  }
  function enter(id) {
    return function (ctx) {
      var f = ctx.fn, K = kit();
      if (!f || !K) return;
      var t = K.open(f.d);
      if (f.spec.refusalOnPress && f.refusal) {
        // the player presses Drink at full HP and Energy: the button's press dip (S9 −10 /s), then the refusal prints
        // inline in danger with DD's rejection shake (no turn is spent)
        var r = f.refusal;
        r.style.visibility = 'hidden';
        ctx.after(t + 0.30, function () {
          if (f.drink && f.drink.rig) { f.drink.rig.press(); f.drink.classList.add('pressed'); ctx.after(0.07, function () { f.drink.classList.remove('pressed'); }); }
        });
        ctx.after(t + 0.36, function () { r.style.visibility = ''; K.refuse(r); });
      }
    };
  }

  BE.screen({
    num: 12, slug: 'fountain', title: 'Fountain dialog',
    arrive: 'none',
    live: 'ready',
    states: [
      { id: 'ready', label: 'Ready',
        caption: 'Ready (§13.7, §15.4): Stonewatch Spring with A\'s Warden at a later moment (turn 426, illustrative) at HP 41/108, Energy 3/18, Burn 2 and Chilled 2. The preview "HP 41 » 108 · Energy 3 » 18 · cleanses Burn, Chilled" (§15.4: "· recharges Second Wind" would follow only while a learned Second Wind is spent; A\'s L7 Warden learns it at L8), "Drinking takes 1 turn; then it cools for 150 turns."; [Leave] [Drink · 1 TURN]. The basin sparkles (idle). Live: Drink closes the dialog and restores the sidebar.',
        build: build('ready'), enter: enter('ready') },
      { id: 'cooling', label: 'Cooling 87',
        caption: 'Cooling (§13.7): Elmbrook Spring, drunk on turn 349: "The water is still: it flows again in 87 turns." inline in place of [Drink], the 150-turn cooling bar (63 elapsed), the still dark basin. A cooling fountain stays a Recall destination (§9.9).',
        build: build('cooling'), enter: enter('cooling') },
      { id: 'scorched', label: 'Scorched',
        caption: 'Scorched (§13.7, §12.9): scenario B (Pyraxis, Ranger L10) at turn 812, stage 5, when Pyraxis has scorched Coldwell Spring (the first scorch comes at the stage-5 change, which also wakes it: the tracker reads AWAKE, the log keeps §3\'s stage line). "Pyraxis boiled this spring dry." inline; no Scroll of Recall can reach it; the cracked, charred basin; [Leave].',
        build: build('scorched'), enter: enter('scorched') },
      { id: 'refused', label: 'Refused: "You are already whole."',
        caption: 'The refusal (§13.7: HP and the pool full, nothing harmful, no DeathWard spent; A at turn 433, illustrative): Drink is pressed (S9 press dip) and "You are already whole." prints inline in danger with DD\'s rejection shake (±2 px, 4 × 0.04 s). No turn is spent.',
        build: build('refused'), enter: enter('refused') }
    ]
  });
})();
