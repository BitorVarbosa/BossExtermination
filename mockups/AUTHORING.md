# Boss Extermination M2 mockups: authoring guide

Interactive HTML mockups of the 27 screens of GDD §15.9, on DD's Torchlit Stone skin, with DyingHero's spring motion.
Plain HTML + CSS + classic scripts: open `index.html` from `file://` in Chrome or Edge (no server, no build, no
network). The canvas is 960 × 540 logical px (800 × 450 for the minimum-size states) drawn at an integer CSS zoom
(×2 at 1920 × 1080, F11 for fullscreen; `?scale=N` forces it).

**The authority on every number, text and layout is the GDD** (`docs/gdd/*.md`, mainly 02, 15, 16, 12, 05, 17).
`js/data.js` holds the shared numbers (scenarios A, B, C, bosses, characters, items, settings).

## Rules for screen agents

1. **Edit only your own files**: `screens/NN_slug.js` and, if you need CSS, `css/screens/NN.css` (already linked by
   `index.html` for all 27 screens). Never edit `js/*`, `css/skin.css`, `css/app.css`, `index.html`,
   `screens/manifest.js` or `tools/*`. If you need a shared change (a component, a data value, a fix), **write it in
   your result** and the Core agent applies it.
2. Prefix your CSS classes with your screen (`.bs-card`, `.cs-panel` ...) so screens never collide.
3. Use the skin classes and `BE.ui` components (look at the component gallery: navigator, last entry) and DD's sizes:
   buttons 21 tall, chips 13, bars 224 × 15 / 13, item slots 36, hotbar slots 40, title bar 16, tab bar 20, rows 34 /
   21 / 19 / 16. Text only in the four fonts at DD's sizes (classes below). Colours only from the CSS variables.
4. Content art only at texel-exact sizes (§15.1): 128 (cards, reveal, ending portrait), 64 (Inspect, doll, POI
   portraits), 32 (slots, hotbar, icons). Always through `BE.art(id, ...)` (never a bare `<img>`).
5. Every state must render without console errors and look right in its screenshot (`tools/shot.ps1`), and its
   motion must be right live (open the page, select the state, press R to replay).
6. Motion is part of the spec (the user's explicit wish): use the §16.2 springs and §16.12 transitions through
   `BE.motion` / `BE.hover`, never CSS transitions or ad-hoc easing.

## Files

| File | What |
|---|---|
| `index.html` | loads `css/fonts.css`, `css/skin.css`, `css/app.css`, the 27 `css/screens/NN.css`, then `js/core.js`, `springs.js`, `motion.js`, `data.js`, `art.js`, `ui.js`, `backdrops.js`, `hud.js`, `tooltips.js`, `nav.js`, then `screens/manifest.js` (which loads every `screens/NN_slug.js` in order, tolerating a missing file, then calls `BE.start()`). The guarded dynamic loaders some screens still carry for `hud.js` / `tooltips.js` are no-ops now |
| `css/fonts.css` | Pixeloid Sans, Silkscreen, Silkscreen Bold, Jersey 10 (base64; regenerate with `tools/gen_fonts.ps1`) |
| `css/skin.css` | DD's palette as CSS variables + one class per DD theme variation (9-slice textures from `assets/skin`) |
| `css/app.css` | the stage, layers, navigator, layout helpers for the components |
| `js/core.js` | `BE` namespace, params, error collector, `BE.h` DOM builder, seeded random, the motion clock, scopes, static settling, stage scaling, the screen registry |
| `js/springs.js` | DH springs (`BE.Spring`, `BE.Body`, `BE.K`, `BE.DD`) |
| `js/motion.js` | `BE.motion` (curtain, swaps, staging, letters, popups, flip, tabs, stamps, flights, tumble, DD window/toast/banner motion) and `BE.hover` (S1-S11) |
| `js/data.js` | `BE.data` |
| `js/art.js` | `BE.art`, `BE.artPaths`, `BE.abilityIcon`, `BE.loadArt` |
| `js/ui.js` | `BE.ui` components |
| `js/backdrops.js` | `BE.backdrops.camp`: the night Hunter's Camp diorama (Main Menu and other menu screens; its `dim(v, s)` also fades the moon) |
| `js/hud.js` | `BE.hud`: the in-run screen (world, DD sidebar H1-H17, map-area HUD) for scenarios A, B, C, the run-start arrival and the hit moment (below) |
| `js/tooltips.js` | `BE.tips`: the §15.5-15.6 tooltip templates, placement (DD's side orders and `place_pair`), the S11 pop, the live presenter |
| `js/nav.js` | rendering, the live flow (`ctx.go`), `BE.session`, `BE.liveRun()`, keys, deep links, the navigator |
| `screens/NN_slug.js` | one file per screen (01-27), `99_gallery.js` (component reference) |
| `tools/shot.ps1` | headless screenshots + console errors; `-All` reads the state count from the page; `-FlowShot` (below) |
| `tools/selftest.js` | framework smoke test (`shot.ps1 -Screen 1 -SelfTest`), including the whole live flow played by mouse (hit-tested clicks) |
| `tools/flowshot.js` | live-flow snapshots for `shot.ps1 -FlowShot <moment> -At <s>` (swaps, card flights, the curtain mid-motion) |

## Registering a screen

```js
(function () {
  'use strict';
  var h = BE.h, U = BE.ui, M = BE.motion;

  function build(root, ctx) {             // root: the 960 x 540 screen element (absolute children)
    var A = ctx.scenario('A');             // BE.data.scenarios.A
    root.classList.add('hunt-glacius');    // sets --hunt for everything inside
    var win = U.gameWindow({ dock: 'right', w: 396, h: 412, tabs: ['BAG · I', 'STATS · C (2)', 'SKILLS · S'], selectedTab: 0, focused: true });
    root.appendChild(win);
    win.body.appendChild(h('div.SectionHeader', { text: 'BAG 22/30' }));
    root.appendChild(BE.at(U.bar({ kind: 'hp', value: A.hp, max: A.maxHp, text: 'HP ' + A.hp + '/' + A.maxHp }), 728, 120));
  }
  function enter(ctx) { /* entrance motion for this state (optional) */ }

  BE.screen({
    num: 6, slug: 'character_window', title: 'Character window',
    arrive: 'none',          // how the navigator / R shows it arriving: 'swap' (menu screens), 'popup', 'none'
    live: 'bag_bow',         // the state the live flow shows (id or index; default 0)
    backdrop: null,          // or 'camp', or {id: 'camp', dim: 0.4, boss: 'pyraxis'} (kept across states that share it)
    states: [
      { id: 'bag_bow', label: 'BAG: Keen Short Bow hovered', caption: 'What §15.9 asks this state to show.', build: build, enter: enter },
      { id: 'a_800', label: 'A at 800 x 450', caption: '...', size: '800x450', build: build },
      { id: 'mid_flip', label: 'Card mid-flip', caption: '...', at: 0.32, build: build, enter: enter }   // `at`: freeze the entrance at 0.32 s in screenshots
    ]
  });
})();
```

- `build(root, ctx)` draws the state. It runs with `root` already in the document, so you can measure
  (`el.offsetWidth`) right after appending. Fonts are loaded before the first build.
- `enter(ctx)` starts the state's entrance motion (called after build; in the live flow when the curtain starts
  lifting or the panel swap begins). Keep static looks in `build` and motion in `enter`.
- **Captions**: the §15.9 "states to draw · must show" text; the navigator shows it.
- `size: '800x450'` switches the canvas for that state (`ctx.W`, `ctx.H` follow).
- `at: seconds` freezes that state's screenshot mid-animation (e.g. Random card mid-flip, Abandon mid hold). Otherwise
  a screenshot shows the settled end of the entrance.
- Forced looks for screenshots: pass `state: 'hover' | 'focus' | 'pressed' | 'disabled' | 'selected'` to components,
  or call `el.rig.show('hover', side)`; add `BE.ui.cursor('hand', x, y)` to show the pointer.

### ctx

| Member | Use |
|---|---|
| `ctx.W`, `ctx.H` | canvas size (960 × 540 or 800 × 450) |
| `ctx.root`, `ctx.screen`, `ctx.state` | the screen element and the registry entries |
| `ctx.live` | true in the live flow ("Play the flow"); wire real navigation only then if it would surprise in the navigator |
| `ctx.static` | true in `?static=1` (screenshots) |
| `ctx.scenario('A')` | `BE.data.scenarios.A` (B, C) |
| `ctx.go(slug, {via, dir, state})` | live flow: `via: 'swap'` (S16; `dir: 'forward'` or `'back'`), `'curtain'` (the Hunter's Curtain; `emblem: 'title'` or `'boss'` or a Node), `'popup'` (S19, over the current screen), `'close'` (sink the top popup), `'cut'` |
| `ctx.back()` | closes the top popup, else follows `BE.flowMap[slug].back` |
| `ctx.onKey(fn(e))` | screen keys; return true when handled (Esc falls back to the flow's back/esc) |
| `ctx.after(t, fn)`, `ctx.tween({...})`, `ctx.idle(fn)` | scheduled on the motion clock and disposed with the screen |
| `ctx.underlay(slug, stateId)` | draws another screen's state under yours as a passive layer (Pause over the in-run HUD, a dialog over the world) |
| `ctx.backdrop()` | the backdrop's API (`camp`: `.dim(v, seconds)`) |

Popups: put `data-popup` on the panel and `data-scrim` on the scrim (`BE.ui.modal` and `BE.ui.poiDialog` do it); the
flow then runs S19 for you (open on arrival, sink on Esc / `ctx.back()`). For menu screens set `arrive: 'swap'` and mark
children with `data-stage` (below): the flow stages them (S17).

`BE.session` holds the live flow's choices (`boss`, `character`, `expert`, `random`, `auto`, `scenario`); Boss Selection
writes `boss`, `expert` and `random`, Character Selection `character` and `auto`; the hunt-start curtain's emblem reads it
(a Random hunt shows the card back, never the drawn boss). `BE.liveRun()` says which run the in-run screens show live:
`{scenario: 'A'|'B'|'C'}` when the picked boss and hero are a §15.9 pair (Glacius + Warden, Pyraxis + Ranger, Morvath +
Pyromancer, Standard), else `{scenario: null, boss, character, expert, turn: 0, stage: 1, seed}` (the run at its turn 0
at the camp, as Hunt start built it). `ctx.arrive` tells `enter(ctx)` how the state arrived (`'swap' | 'popup' |
'curtain' | 'none'`). A screen that pages with PageUp / PageDown sets `ctx.wantsPageKeys = true` (Shift+PgUp/PgDn still
page the navigator). In the live in-run HUD, F7 / F8 / F9 jump to Victory / YOU DIED / CORRUPTED (then the summary), for
the hunt the player picked: A's run gets screen 19's Glacius win and C's screen 20's Morvath endings; any other run gets
the ending over its own run view with its own boss, and `BE.session.ending` tells the Run Summary what was drawn. The
summary draws the session's hunt (boss, hero, mode, the run's moment) and Hunt Again / New Hunt keep the session's
picks. A state's `backdrop` may be a function `(live) -> spec` (the summary's camp shows the session's boss live).

Popups over a run: `ctx.underlay('in_run_hud', 'a_idle')` draws screen 5 under yours quietly (no tooltip, hint or
cursor; the map-area HUD and the paused run's toasts hidden). The underlay is its own stacking context (`.be-underlay`),
so the HUD's internal layers never draw over your scrim and panel; no z-index tricks are needed. `#be-overlay` itself
takes no clicks: only its popup roots do.

## Text and colour classes (css/skin.css)

- Tokens: `t-body` (Pixeloid Sans 9 / 15-px line), `t-micro` (Silkscreen 8, caps), `t-micro-bold`, `t-micro-bold-2x`
  (16), `t-heading` (Jersey 19), `t-title` (37), `t-display` (56). `outline` adds DD's 1-px `border_lo` outline.
- DD labels: `BodyLabel MutedLabel DimLabel AccentLabel SuccessLabel WarningLabel DangerLabel GoldLabel XpLabel
  InfoLabel HuntLabel MicroLabel MicroDimLabel MicroGoldLabel MicroAccentLabel MicroSuccessLabel MicroDangerLabel
  MicroWarningLabel MicroInfoLabel MicroHuntLabel MicroBoldLabel MicroBold2xLabel HeadingLabel TitleLabel DisplayLabel
  TipTitle TipSubtitle TipFooter CardTitle WindowTitleLabel(Focused) SectionHeader`.
- Colour helpers `c-text c-muted c-dim c-accent c-success c-warning c-danger c-info c-gold c-xp c-hunt c-energy c-mana
  c-hostile c-passive c-flee c-illuminated c-common … c-legendary`. They come last in skin.css, so they override a label
  class's own colour (`TitleLabel c-hunt` is in the boss colour).
- Variables: every DD `UiPalette` token as `--void --panel --panel-raised --panel-hover --inset --border --border-hi
  --border-lo --stone-lo --brass --brass-hi --brass-lo --title-text --text --text-muted --text-dim --glow --accent
  --success --warning --danger --info --hp --hp-back --mana --mana-back --xp --xp-back --gold …`, rarity `--r-*`,
  elements `--el-*`, stats `--st-*`, and BE's `--energy --energy-back --hunt --hunt-accent --boss-morvath --boss-glacius
  --boss-pyraxis --boss-gleaming --boss-gleaming-accent --disp-hostile --disp-passive --disp-flee --chilled --nourished
  --illuminated --school-fire --school-martial --school-arcane --cond-*`, and the white / VFX tokens `--white --vfx-glint
  --vfx-glint-halo --vfx-shadow`.
- `hunt-morvath | hunt-glacius | hunt-pyraxis | hunt-gleaming` on any container sets `--hunt` (default Glacius).

## Skin classes (one per DD variation)

Panels: `WindowPanel` (+ `WindowBody`), `WindowTitleBar(Focused)`, `WindowTabs`/`WindowTabsFocused`/`SettingsTabs`/
`TabBar` with `button.tab` (`.selected .hover .focus .disabled`), `WindowCloseButton`, `InsetPanel`, `CardPanel`,
`SectionHeader`, `DialogPanel`, `DialogPanelDanger`, `PromptPanel`, `QuantityPanel`, `ModalScrim(Dark)`, `CastPanel`,
`TargetCard`, `FloorBannerPanel`, `MinimapFrame`, `TipPanel`, `TipComparePanel`, `MenuPanel` + `MenuRow`, `ToastPanel` +
`ToastInfo/Success/Warning/Danger/Tip/Hunt`, `HintChip`, `StripeBox(Danger)`, `SidebarPanel`, `TombstonePanel`,
`TipSeparator`/`MenuSeparator`/`HSeparator` (groove + brass diamond).
Buttons: `ActionButton`, `PrimaryButton`, `DangerButton`, `HoldButton` (+ `.hold-fill`, `--hold`), `FeatureChip`,
`CommandButton` (`.label` + `.key`), `StepperButton`, `IconButtonSmall`, `MainMenuButton` (`.well` + `.label`),
`PixelOptionButton`, `ListRow`, `ListRowCompact`, `InViewRow`, `ProfileCard`, `GoodsTile`, `BodyThumb`,
`HotbarWaitButton`, `PixelLineEdit(Error)`, `QuantityField`, `PixelCheckBox`.
Slots: `ItemSlot`/`EquipSlot` (`.r-common` … `.r-legendary` tint the frame), `HotbarSlot`; overlays `slot-key`,
`slot-count`, `slot-cost`, `slot-veil`, `slot-sweep` (`--done`), `slot-cd`, `slot-new`, `slot-caption`.
Bars: `bar` + `hp | mana | energy | xp | hunt | mini`, `.low`, children `.back .fill(--v) .ghost .cost .threat .text`.
Chips: `KeyCap(Accent|Dim)`, `ThreatChip(Muted|Suspicious)`, `LethalChip(Crit)`, `LevelBadge(Trivial|Easy|Hard|Deadly|
Unknown)`, `BossBadge`, `CountBadge`, `DangerBadge`, `Badge*`, `ConditionChip` (+ `.burn .chilled .nourished .poisoned
.stunned .agility .might .second-wind .illuminated .hunt`, or `--tint`), `DispositionChip.hostile|passive|flee`.
Glyphs: `span.glyph.g-<name>` (UiGlyphs, tinted by `color`): arrows, `tri_*`, `check cross plus minus lock hourglass
skull coin heart drop star dice dot`, `checkbox_*`, `radio_*`. Stat icons: `BE.ui.statIcon('armour')`.
States: real `:hover :active :focus-visible :disabled`, or classes `.hover .pressed .focus .disabled .selected`.

## Components (js/ui.js)

```js
var U = BE.ui;
U.button('Begin Hunt', {kind: 'primary', state: 'hover', chip: '1 TURN', onClick: fn});   // S9 springs (1.1 + tilt, press -10)
// kinds: action | primary | danger | hold | feature | menu (260x36, {icon}) | command ({key}) | stepper | icon | option
U.holdButton('Abandon Hunt', 0.55, {onConfirm: fn});    // 1.0-s hold; the number freezes a screenshot mid-hold
U.closeButton(); U.toggle('Auto-assign attribute points', true); U.stepper(12);
U.chip('ATK 9', {kind: 'threat'}); U.chip('CHILLED 2', {kind: 'condition', id: 'chilled'}); U.chip('WARDED', {kind: 'hunt'});
U.chip('PASSIVE', {kind: 'disposition', disp: 'passive'}); U.chip('Lv 7', {kind: 'level', tone: 'even'}); U.keycap('X', 'accent');
U.panel('card', children, {x, y, w, h});                // window | dialog | dialogDanger | card | inset | tip | menu | toast | banner | sidebar ...
U.sectionHeader('THE HUNT'); U.separator('tip');
U.bar({kind: 'hp', value: 71, max: 105, text: 'HP 71/105', threat: 8, ghost: 80, low: false});
U.bar({kind: 'energy', value: 9, max: 18, text: 'ENERGY 9 » 6', cost: 3});
U.corruptionBar({turn: 412, maxTurns: 1200, stage: 3, ghostTo: 435});   // 6 ticks, 75 / 90 % notches, warn colours
U.regenStrip(2, 4, {kind: 'energy', w: 224});
U.slot({kind: 'bag', art: 'short_bow', rarity: 'rare', count: 2, state: 'hover', isNew: true});
U.slot({kind: 'hotbar', ability: 'charge', key: 2, cost: 3, costKind: 'energy', cooldown: {turns: 2, done: 0.5}});
U.waitButton();
U.tabs(['BAG · I', 'STATS · C (2)'], 0, {kind: 'windowFocused', hover: 1});
U.gameWindow({dock: 'right'|'left', w, h, title | tabs, selectedTab, focused, footer, body});   // -> .body, .bar, .rect
U.dockRect('left', 240, 412);                           // §15.4 docks (beside the 240-px sidebar, 8-px gutters)
U.poiDialog({portrait: 'trader', name, subtitle, subtitleHunt, body, buttons: [{label, kind, chip}], refusal, w: 320|360});
U.modal({title, body, buttons, danger, w});             // centred, data-popup + data-scrim set
U.toast('You learned Charge! — slot 2', {kind: 'success'}); U.toastStack([...], {centerX: 360, bottom: 40});
U.banner([{text: 'STAGE 3 OF 6', cls: 'MicroBold2xLabel c-hunt'}, {text: '...'}], {w: 480});
var tip = U.tooltip({title, titleColor, level: {text: 'Lv 7', tone: 'even'}, subtitle, sections: [[line, ...], ...], footer, w});
root.appendChild(tip); U.placeTooltip(tip, anchorRect, 'below');   // 4-px gap, clamped, S11 pop from the anchor-facing edge
U.scrim(0.7); U.spinner(); U.intelPips(2, 3, '#8FE6FF'); U.glyph('coin', 'var(--gold)'); U.cursor('hand', x, y);
U.gameTitle();                                          // the title as text (gold BOSS, stone EXTERMINATION); BE.motion.paintFill(el) once attached
```

Tooltip lines: a string, or `{text, cls, color, icon: 'armour', right: '+9', bar: {kind: 'mini', value, max, w: 120}}`.
`U.tooltip` is the gallery's generic shell; game tooltips use `BE.tips` (below).

## The in-run HUD (js/hud.js)

```js
var hud = BE.hud.render(root, {scenario: 'A'});          // A, B, C (§15.9); the stage's size unless opts.size
// opts: variant 'start' (turn 0 at the camp; with boss, character, expert) | 'boss' (A's Glacius fight) | 'lowhp' |
//   'aim' (C aiming Fireball) | 'raid' (B, Pyraxis landed) · docks {left: w, right: w} (docked windows: free rect and
//   camera follow, §15.4; a window that would leave the free rect under 80 px floats: hud.layout.floating) · world
//   'camp' | {id: 'camp', move: {id: [i, j]}, glyphs: {id: glyph}} (the moment at the Hunter's Camp: the hunt-start camp
//   world under the scenario's sidebar) · hover {id, side, tooltip, path, cursor} · hotbarHover n · quiet (no tooltip, hint, cursor)
//   · passive · hideMapHud (under exclusive windows) · underModal (also hides the paused run's toasts) · toasts [...]
//   · log [...] · banner [lines] · feature 'text'|null · bossBar bool · tracker [...] · hp · pool · turn · gateChip
// handles: hud.layers.{world, cam, overlays, fx, maphud, sidebar, windows, tips, modal, toasts, cursor} · hud.layout
//   {W, H, mapW, free, ax, ay} · hud.cell(i, j) · hud.entities[id] {el, sprite, plate, rig, rect, hpBar} · hud.rows.H1..H17
//   · hud.minimap · hud.model · hud.toast(text, {kind}) · hud.banner(lines) · hud.creatureTip(id) · hud.showHover(id)
//   · hud.enter() (the state's motion)
BE.hud.arrive(hud, {delay: 0});                          // run start (§16.12): S12 zoom, S13 slide+slam, banner, log, tracker, minimap
BE.hud.arrive(hud, {still: true});                       // a composite still for a single-frame screenshot
BE.hud.hitMoment(hud, {attacker: 'ogre_brute', delay: 0.15});   // lunge, flash, squash, number, HP knock + ghost, S14 jolt
```

Recipes: under a modal, `ctx.underlay('in_run_hud', 'a_idle')`. A docked window: `var hud = BE.hud.render(root,
{scenario: 'A', docks: {right: 396}})`, then append the window to `hud.layers.windows`. Screen 4's arrival:
`render({variant: 'start', boss, character, expert})` + `BE.hud.arrive(hud)`. Overrides the HUD does not take yet (level,
max HP, XP, stage of a later moment, Lair Intel pips, entity cells) are patched on `hud.rows` by the screens that need
them (19, 20, 10, 8); keep such patches inside your own file.

## Tooltips (js/tooltips.js)

```js
var tip = BE.tips.sample('owlbear');                     // the GDD's own samples and scenario A's numbers (T.models)
BE.tips.show(root, tip, cellRect, 'world');              // DD's side order per placement kind + the S11 pop
var pair = BE.tips.sample('keen_short_bow', {shift: true});
BE.tips.show(root, pair, slotRect, 'rightDock');         // main + Shift comparison (DD place_pair: away from the anchor,
                                                         // then below, then above, then slide the main panel)
BE.tips.attach(el, function (shift) { return BE.tips.sample('charge', {shift: shift}); }, {placement: 'hotbar'});  // live presenter
BE.tips.creature({...}); BE.tips.item({...}); BE.tips.ability({...}); BE.tips.poi({...});   // custom content
```

Motion goes in `enter()`: build with `{pop: false}`, then `BE.tips.pop(tipOrPair)`.

## Art (js/art.js)

`BE.art(id, {size: 128|64|32, w, h, crop: 'head', flip, label, short})` returns a box holding the image, or a dashed
placeholder labelled with the id when the file is missing (never a broken image). Paths are relative to
`index.html` (`../assets/...`):

| Id | Path (then fallback) |
|---|---|
| `warden ranger pyromancer` | `../assets/sprites/characters/<id>.png` |
| `elder_maren trader huntmaster old_miner priestess` | `../assets/sprites/npcs/<id>.png` |
| creatures (`owlbear`, `ogre_brute`, `skull_spider`, `frost_owlbear`, `*_illuminated`, …) | `../assets/sprites/creatures/<id>.png` → `../docs/sprites/Monster_N.PNG` (§17.2) |
| `morvath glacius pyraxis gleaming_one` (`gleaming`) | `../assets/sprites/bosses/<id>.png` → `../docs/sprites/boss_N.png` |
| props `chest big_chest fountain_ready fountain_cooling fountain_scorched campfire …` | `../assets/sprites/props/<id>.png` (chests → Monster_19/20) |
| items `sword round_shield scale_mail short_bow leather_armor cloak magic_staff robe wizard_hat health_potion energy_tonic mana_tonic bread raw_meat …` | `../assets/sprites/items/<id>.png` (potions → Monster_17/18) |
| the 16 clue sites (`open_grave`, `shattered_ice_totem`, … §13.8) | `../assets/sprites/props/<id>.png` |
| structures `frost_obelisk cursed_graveyard anchor_eye radiant_tendril dragons_hoard rubble *_rubble` | `../assets/sprites/structures/<id>.png` → `../assets/sprites/props/<id>.png` |
| potions `greater_health_potion restoration_draught potion_of_might potion_of_agility potion_of_curing potion_of_cold_resistance potion_of_fire_resistance respec_potion` | `../assets/sprites/items/<id>.png` |
| `terrain:<biome>_ground_a|b|tree|rock|bush`, `terrain:water_fresh|sea|camp_tent|camp_crates` | `../assets/sprites/terrain/<id>.png` |
| `ability:<snake_case>` | `../assets/icons/abilities/<id>.png` (use `BE.abilityIcon(id)`: the 26-px symbol on DD's code-drawn 32-px School Plate, square for actives, round for passives, tinted by school) |
| `map:<name>`, `glyph:<name>`, `random_card_back` | `../assets/icons/map/`, `../assets/icons/glyphs/`, `../assets/ui/` |

`crop: 'head'` shows the 64 × 64-texel head crop of a boss (the 32-px tracker chip, §15.1). `BE.loadArt(id, cb)` loads
an Image for canvas drawing (same fallbacks).

## Motion (js/springs.js, js/motion.js)

### Springs

`BE.Spring` is DH's AllIn1 SpringLogic: `a = k (target − x) − c v`, semi-implicit Euler at a fixed 1/60 s (an
accumulator), drawn interpolated. Presets `BE.K`: `DEFAULT [150,10]`, `SLOT [300,10]`, `FOLLOW_ROT [600,16]`,
`FOLLOW_POS [800,40]`, `MENU_PANEL [100,8.21]`, `MENU_BUTTONS [70,6]`, `HUD [300,1]`, `SQUASH [1421,30.2]`; DD presets
`BE.DD.SNAP|HOP|KNOCK|BOUNCE` (f, ζ at 1/240 s).

```js
var b = BE.body(el, {pivot: '50% 100%'});            // one Body per element: composes every channel into one transform
var y = b.spring('enterY', 'y', BE.K.DEFAULT);        // kinds: 'x' 'y' (px, drawn on whole px), 'r' (deg), 's' 'sx' 'sy' (scale), 'none'
y.snap(40); y.setTarget(0, true);                     // raw=true: a position, not a hover delta (Calm halves non-raw deltas)
y.hold(40); BE.after(0.3, function () { y.setTarget(0, true); });   // a start pose HELD through a delay: snap() alone
                                                      // leaves the target at rest, so the spring flies home at once
b.spring('hov', 's', BE.K.DEFAULT).setTarget(1.2);    // scale channels multiply, offsets and rotations add
b.spring('tilt', 'r').kick(-120);                     // velocity kick
b.set('opacity', 0.5); b.set('y', 3);                  // fixed (tween-driven) values add to the springs
BE.tweenTarget(y, 346, 0, 0.20, BE.ease.outOverhead); // a target tweened while the spring follows (DH S16)
```

Interface motion (`M` key, `?motion=calm`): Full; Calm = critically damped, kicks ×0.5, non-raw target deltas ×0.5;
Off = targets snap, kicks ignored. Easings `BE.ease`: `smoothstep inOverhead outOverhead inCubic outCubic inQuint
outQuint inQuad outQuad inOutQuad inOutSine outBack linear`.

### Hover rigs (§16.2)

Components already attach them (`el.rig`). For your own elements:

```js
BE.hover.button(el);                 // S9 buttons: 1.1 + ±75 °/s tilt toward the pointer side, press −10 /s
BE.hover.card(el);                   // S9 cards: 1.2 on 150/10, press −10 /s
BE.hover.small(el, {content: '.label'});   // S10: the content scales, the frame stays
BE.hover.slot(slotEl);               // S7-S8: icon 1.2 on 300/10, +75 °/s CCW kick; exit 1.0
BE.hover.entity(spriteEl, {kind: 'creature'|'boss'|'obstacle'|'hero', plate: plateEl});   // S1-S5 (pivot at the foot)
BE.motion.pop(tooltipEl, 'below');   // S11: +3 /s on 150/10 from the anchor-facing edge
rig.show('hover', +1);               // force a look (class + settled spring) for a screenshot
```

Keyboard focus acts like hover. Entities: kicks never re-fire within 0.15 s, the hero is never kicked, leaving does
nothing.

### Transitions and sequences (§16.12)

| Call | Spec |
|---|---|
| `M.curtain({emblem, hold, covered(), out(), done(), onEmblem(node)})` | the Hunter's Curtain (3 stepped stone layers, brass rim; covered at 0.60 s; hold ≥ 0.25 s; out 0.25 s; Calm 0.6 s; Off a 0.15-s fade). Use `ctx.go(slug, {via: 'curtain'})` |
| `M.swap(outEl, inEl, 'forward'|'back', done)` | S16 panel swap (used by `ctx.go(..., {via: 'swap'})`) |
| `M.stageChildren(root)` / `data-stage="header|card|row|pop|fade|buttons"` | S17 staged children (0.08 s after the panel, 0.05 s apart; buttons 60 px on 70/6, 0.10 s after the last) |
| `M.letters(el, {start})`, `M.letterBob(el, {from})`, `M.shine(el, {first, period: 8})` | S18 letter flight, idle bob, DD logo shine |
| `M.popupOpen(panel, scrim)`, `M.popupClose(panel, scrim, done)` | S19 (rise 159 px OUT overhead 0.45 s + pop; scrim to 60 % in 0.35 s; sink 193 px) |
| `M.flip(el, swapFn)` | S20 detail flip (−8 /s on 300/10; the swap at the narrowest point) |
| `M.tabSlide(page, side, plate, plateFromDx)` | S21 (page from 40 px on 150/10; plate on 300/10) |
| `M.stamps(blocks, stamp, {gap: 0.12, shake: panel})`, `M.slam(el, from, delay)` | S22 |
| `M.lift(el)`, `M.fly(el, targetElOrRect, {scale, press})` | S23 shared-card flight (lift into the flight layer first to cross a screen change) |
| `M.tumble(els)` | tumble-away (gravity 1600 px/s², ±240 °/s, 0.03 s apart; Calm/Off fade) |
| `M.windowOpen(el)`, `M.windowClose(el, done)` | DD in-run windows (fade 0.08 s + SNAP from 4 px) |
| `M.toastIn(el)`, `M.toastOut(el)`, `M.bannerIn(el, [textEls])`, `M.bannerOut(el, cut)` | DD toasts and banners |
| `M.countUp(el, from, to, dur)`, `M.shake(el, px)`, `M.hop(el)`, `M.knock(el, px)`, `M.selectedBob(el)`, `M.breathe(el, a, b, period)` | DD counters, rejection shake, HOP, KNOCK; the selected card's 2-px bob; a looping opacity breath |

Timing helpers: `BE.after(t, fn)`, `BE.tween({from, to, dur, delay, ease, update, done})`, `BE.loop(fn(dt))` (counts as
busy until it returns false), `BE.idle(fn(idleT), ownerEl)` (ambient loops: bobs, flicker, embers; frozen at idleT 0 in
screenshots; never a repeating `after` chain, or a screenshot never settles).

## Static mode and screenshots

`?static=1` runs the motion clock in fixed 1/60-s steps until everything rests (springs, tweens, timers, loops) and
draws idle loops at time 0, so a screenshot is the settled end of the entrance, deterministic (`BE.rand` is reseeded
per state; use it, never `Math.random`). `?at=0.35` (or a state's `at`) stops the clock at 0.35 s instead.
`?shot=1` hides the navigator and puts the stage at (0, 0). `?size=800x450` forces the minimum canvas for any state (the navigator's Size button does the same). `?play=1` starts the live flow at Boot (with `at`: a snapshot
of the flow, e.g. the curtain at `at=2.2`).

```powershell
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 2 -State 0          # shots\s02_0.png
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 2 -All              # every state, in parallel
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 5 -State a_800 -Size 800x450   # 1600 x 900 (forces ?size=800x450)
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 2 -State 0 -At 0.3 -Out shots\s02_mid.png
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 25 -Flow -At 2.2 -Out shots\flow_curtain.png
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -Motion calm
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -SelfTest        # the framework smoke test
powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 1 -FlowShot char_to_hunt -At 0.3   # the live flow by mouse, 0.3 s after Begin Hunt
```

`-FlowShot` moments (`-At` counts from the moment's action): `boot_curtain`, `menu`, `menu_to_boss`, `boss_to_char`,
`boss_back`, `char_back`, `char_to_hunt`, `hunt`, `pause`, `quit_menu`, `random_hunt`, `random_reveal`, `settings`,
`help` (they write `shots\flow_<moment>_<at>.png`). Headless Edge does not advance `requestAnimationFrame` under a
virtual-time budget, so `-Live` captures about t = 0: use static mode (the default) and `-At` / `-FlowShot` for motion.

It prints `OK shots\...png` and every console error or uncaught exception of the page (exit code = problems). Read
the PNG to check it. A shot takes about 3 s; `-All` runs the states in parallel.

## Navigator and keys (outside the stage)

`[` `]` states · `PageUp` `PageDown` screens (Shift+PgUp/PgDn when the screen claims the page keys) · `R` replay the
state's entrance · `M` Interface motion Full / Calm / Off · `N` show or hide the navigator · "Play the flow" starts the
live flow at Boot (Boot → curtain → Main Menu → swap → Boss Selection → Character Selection → curtain → Hunt start →
in-run HUD; Esc → Pause popup → Abandon (hold) → curtain → Run Summary, or Quit to Menu (hold) → curtain → Main Menu;
F7 / F8 / F9 in the HUD → Victory / YOU DIED / CORRUPTED → curtain → Run Summary). In the live flow, R, M and N reach
your screen's `ctx.onKey` first (the game's map and rest keys); `[ ]` always drive the navigator. Deep link:
`index.html#s=<screen>&st=<state index or id>`.

## Data (js/data.js)

`BE.data.bosses.{morvath, glacius, pyraxis, gleaming}` (names, short names, colours, style, biome, level, Max HP,
lore, card rules, gate chip, recommended and hard matchups with reasons, Expert rule, lengths, tracker chips and
counters, arrival line, stage lines, objective and gate lines, victory banner, loss line, rumor lines) and
`bossOrder`/`bossList`; `BE.data.random`, `BE.data.modes.{standard, expert}`; `BE.data.characters.{warden, ranger,
pyromancer}` (attributes, growth, focus, vitals line, L1 stats, basic attack, abilities with level, type, school,
band, cost, cooldown, range, short line, exact effect, example; kit; seeded hotbar) and `BE.data.abilityIndex[id]`;
`BE.data.items` (the 9 kit items + consumables), `BE.data.rarities`, `BE.data.xpToNext`; `BE.data.scenarios.{A, B, C}`
(§15.9: turn, stage, Lair Intel, structures, gate, character, level, XP, HP, pool, gold, attributes, region, hotbar,
conditions, in view, tracker rows, banners, log lines; values marked "illustrative" in the file are not fixed by the
GDD); `BE.data.settings` (§15.8 defaults per tab); `BE.data.commands` (H17); `BE.data.stageOf(turn)`.

## Gotchas

- `file://`: no fetch/XHR, no ES modules; CSS masks only from `data:` URIs (the skin already does it).
- Text never goes through `transform: scale` for layout; springs scale drawings, never targets (hit areas and layout
  stay put).
- Measure after appending (fonts are loaded; `offsetWidth` is in logical px; `getBoundingClientRect` is zoomed: use
  `BE.rectIn(el)`).
- Offsets are drawn on whole logical px (DD); use `{round: false}` in `BE.body(el, ...)` only if a motion must glide.
- Keep screen state inside your IIFE; never add globals other than through `BE.screen`.
