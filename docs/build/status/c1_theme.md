# C1 theme: status (2026-11-30)

Step C1 of phase C (`M3A_PLAN.md`; GDD §17.6, §15.1, §16.1-16.3, §16.12, §18.1; the mockup review's changes 2-4 and 6):
DD's Torchlit Stone skin became Boss Extermination's **Kelp & Coral** (the user's theme R; reference implementation
`mockups/themes/theme-dark.css` with `theme-dark3.css`'s `.theme-abyssgr`), through DD's theme pipeline into
`ui/theme/game_theme.tres`. DD's three pixel fonts gave way to Doto and Handjet, rendered at the physical resolution.
About 50 variations of DD's dropped screens are gone and BE's are added under the names phases C3-C5 use. `UiSpring`
gained DyingHero's channels (scale, rotation, value; k / c at 1/60 s), the 128-spring budget and the 0.15-s re-kick
cooldown; buttons press with S9's firm dip; information panels move by offset and fade, never scale.

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| Palette | `ui/theme/ui_palette.gd`: the GDD's tokens under their names, the parts' literal shades, BE's meaning colours, DD's token names as aliases or in-between shades, `hunt()` / `set_hunt()` / `boss()` | §17.6, §15.1, §12.1, §17.3 |
| Painter | `tools/theme/kelp_painter.gd` (new): 268 stylebox textures and 16 check-box icons, the two 64-px textures (`ui/skin/textures/`), reproducible (integer hashes, 8-bit steps) | §17.6 |
| Recipes | `tools/theme/theme_recipes.gd`: the type tokens (FontVariations), the 9-slice / stretch / expand tables of the Kelp & Coral parts, DD's kept variations recoloured, BE's added, the dropped ones gone | §17.6, §18.4 |
| Build | `tools/build_theme.gd`: `-- --paint=kelp` (was `--paint=stone`); the logo, the target-card and focused-tab placeholders and the tombstone are gone | §18.1 |
| Cursors | `tools/theme/cursor_painter.gd` (new): DD's Torchlit Stone cursor drawing moved out of the retired stone painter, its colours pinned, so the 17 cursors and 2 frames stay DD's to the pixel (`tools/theme/skin_painter.gd` draws them through it) | §17.6 "Reused from DD" |
| Fonts | `assets/fonts/doto_variable.ttf.import`, `handjet_variable.ttf.import` (new); DD's Pixeloid Sans, Silkscreen (regular, bold) and Jersey 10 retired with their OFL texts; `project.godot`: `gui/fonts/dynamic_fonts/use_oversampling=true`, the clear colour and the boot splash `stage` #040C08 | §17.6, §15.1, §18.1 |
| Framework | `scripts/ui/framework/ui_spring.gd` (DH channels, caps, cooldown, 128), `ui_motion.gd` (visual scale and rotation channels, scale lock, press, hover, static screens, panel motions), `pixel_button.gd` (the firm press, an opt-in hover, the key cap on coral), `key_cap.gd` (a single-key cap is never narrower than tall), `overlay.gd` (`warm_theme_fonts`: every theme font and size shaped once at boot), `ui_cursors.gd` (a comment) | §16.1-16.3, §16.12, §17.6 |
| Gallery | `tools/ui_gallery.gd`: every page on the stage backdrop; page 1's samples in the new fonts; a 7th page, "Hunt & cards", with "BOSS EXTERMINATION" in Doto 900 and BE's parts; DD's pixel-font `--font-spike` retired | §17.6 |
| Tests | `tests/test_ui_framework_kelp.gd` (new, replaces `test_ui_framework_stone.gd`), `test_ui_framework_skin.gd` (rewritten), `test_ui_spring.gd` (+7 tests), adapted: `test_ui_framework_gallery`, `_slots`, `_widgets`, `_toasts`, `_tooltips`, `_rows` (via KeyCap), `test_ui_motion`, `test_glyphs`, `test_content_text`, `test_integration_strings`, `tests/fakes/integration_ui_lint.gd`, `test_hud_layout`, `test_hud_world` (section 6) | §18.9 |

Checks (mirror `mirror_c1`): `check_scripts` **CHECK OK 799 scripts, 20 scenes, 0 warnings** (`-d`); the whole suite
**TESTS: 2372 passed, 0 failed** (195 files, 414 s; C2's commit had 2362). Windowed captures: the gallery's 7 pages and
12 of DD's screens (settings, the in-run sidebar, the Character window's tabs, tooltips, Inspect, the escape menu, a
toast, a dialog) at 1920 × 1080 (×2), and the start screen, the Bag and a tooltip at the 800 × 450 minimum.

## 2. The palette (`UiPalette`)

### GDD §17.6's tokens

| Token | Value | Use |
|---|---|---|
| `STAGE` | #040C08 | the screen background (the clear colour; the menus' backdrop under its vignette) |
| `PANEL` | #08160F | panels, windows, the sidebar: the fill of the speckled texture |
| `INSET` | #040D08 | slots, wells, fields (flat) |
| `TRACK` | #020A05 | bar troughs |
| `LINE` | #1F5236 | the 1-px hairline of every frame, card and button |
| `LINE_2` | #12321F | inner rules: slots, bars, tabs, insets, separators |
| `BEVEL_HI` | mint at 16 % | the pixel bevel's lit edge (top, left) |
| `BEVEL_LO` | #020604 | the bevel's shadowed edge (bottom, right) |
| `GLOW` | mint at 7 % | the inner glow of panels and cards |
| `TEXT` · `TEXT_DIM` · `TITLE` | #D3EADB · #6F9880 · #E6F6EA | body · secondary and micro · headings |
| `ACCENT` · `ON_ACCENT` | #FF6E66 · #1A0405 | coral: focus, selection, section heads, level chips, the hovered slot, primary buttons, quest items; text on coral |
| `ACCENT_2` | #8EF0A8 | mint: display titles and the active tab |
| `HP` · `ENERGY` · `MANA` · `XP` · `WARN` | #E0606A · #E9C46A · #4A86E8 · #8FA6FF · #F0C46A | vitals and warnings |
| `DANGER` = `HOSTILE` | #E25544 | danger, the hostile disposition; always with a word, stripe or shape |

### The parts' shades and BE's meaning colours

`PRIMARY_BEVEL_HI` / `_LO` (white / black at 35 %), `INSET_SHADE` (black at 55 %), `BAR_LIGHT` / `BAR_SHADE` (25 / 30 %),
`SIDEBAR_SHADE` / `SIDEBAR_EDGE` (22 / 60 %), `VIGNETTE` (black at 55 %), `TRACKER_BG`, `CHIP_TINT` 0.16, `SELECTED_GLOW`
0.30. `BOSS_MORVATH` #3BA7B5, `BOSS_GLACIUS` #8FE6FF, `BOSS_PYRAXIS` #FF7A1F, `BOSS_GLEAMING` #F7D25C,
`BOSS_GLEAMING_ACCENT` #9A6BFF (`BOSS_COLORS` by key); `DISP_HOSTILE` #E25544, `DISP_PASSIVE` #E8DC3C, `DISP_FLEE`
#7BD66A; `ENERGY_BACK` #3A2A0E; `CHILLED` #8FD3FF, `NOURISHED` #8BD66A, `ILLUMINATED` #F7D25C.

**The hunt's colour.** `UiPalette.hunt()` is the current boss's colour (Morvath's until `set_hunt(boss_def.color)`);
`color(&"hunt")` and `tone(&"hunt")` (`TONE_HUNT`, the log's Intel, structure and boss lines) read it; `TONE_QUEST` is
the accent. `boss(&"glacius")` reads `BOSS_COLORS`.

**DD's names** still read by the inherited code: `VOID` = `STAGE`, `BORDER` = `LINE`, `BORDER_LO` = `BEVEL_LO`,
`TITLE_TEXT` = `TITLE`, `WARNING` = `WARN`, `HP_BACK` = `MANA_BACK` = `XP_BACK` = `TRACK`, `PRIMARY_BG` = `ACCENT`;
in-between shades `PANEL_RAISED` #0B1B13, `PANEL_HOVER` #10291C, `BORDER_HI` #3F8A60, `TEXT_MUTED` #A1C1AD; DD's
tooltip, map, gap, element, stat, rarity and condition colours unchanged. Removed: the stone literals (grain, frames,
title slabs, the window shadow, the logo ramps), `STONE_LO`, `BRASS`, `BRASS_LO`, the badge fills and the dropped
features' tokens (ally back, epic, novice, veteran, arena, spouse, sneak, suspicious, stash and champion markers).
Kept as legacy until their owner restyles them: `BRASS_HI` (the click ripple), `ALLY` (the minimap), `MM_ENCOUNTER`.

## 3. Shapes and textures (`kelp_painter.gd`)

| Part | Image | 9-slice, stretch |
|---|---|---|
| Speckled texture | 64 × 64: `PANEL` ±2 brightness noise, 70 faint specks (+3 to +9), 8 bright (+10 to +20), from hashes; the stage's darker and sparser | tiled at 1:1 |
| Glowing frame (windows, dialogs, cards, tooltips, menus, target card, boss cards, roster tiles) | 88 × 88: the texture, the inner glow (a Gaussian of σ 8, CSS's 16-px blur, reaching zero 12 px in), the bevel, the 1-px hairline with 4-px pixel-stepped corners | 12/12/12/12, tiled |
| Selected card | 114 × 114: the frame in the selection's colour, a 1-px outer ring and a 12-px outer glow at 30 % | 25 all round, expand 13, tiled |
| Textured button | 72 × 72: texture, bevel, hairline (hover: a lighter texture and `BORDER_HI`; pressed: the inset's texture with the bevel turned round; disabled: `LINE_2`, no bevel) | 4 all round, tiled; 2-px corners on small buttons (3, 70 × 70) |
| Primary / danger / hold | 10 × 10: flat coral (danger red) with the 35 % bevels; focus a `TITLE` ring inside the edge | 4, stretched |
| Inset, field, slot well | 8 × 8: flat, `LINE_2` edge, 2-px corners, black 55 % / `BEVEL_HI` inset bevel | 3, stretched |
| Chip, bar trough | 6 × 6: 1-px border in the colour over its 16 % tint or clear, 2-px corners | 2, stretched |
| Bar fill | 3 × 3: the colour with a light top line and a dark bottom line | 1, stretched |
| Tabs | selected 72 × 70 (texture, hairline on three sides, lit bevel); others 9 × 7 flat; open at the bottom | 4/4/4/2 |
| Sidebar | 67 × 64: the texture under black 22 %, a 3-px edge (hairline, black 60 %, lit bevel) | 3/0/0/0, tiled |
| Backdrop, vignette | the stage texture; a 240 × 135 radial vignette (clear inside 30 %, black 55 % at the corners) | tiled; stretched |
| Tracker row | 66 × 1: a 2-px rule and a fade from `TRACKER_BG` to clear | 2/0/0/0, stretched |

Corners are stepped on canvas pixels (the UI is drawn at 1× and scaled by an integer factor), where the CSS reference's
are smooth at ×2; the bevel, glow, colours and proportions match the reference shots (section 7).

## 4. Fonts

| Token | Font, size, weight | Line box (ascent + descent) | Letter spacing | Used by |
|---|---|---|---|---|
| `body` | Handjet 11, 400 | 11 + 4 = 15 (DD's) | 0 | the default font, BodyLabel and every body text, buttons, rows, bars (HP, MP, Energy) |
| `micro` | Handjet 9, 600 | 9 + 2 = 11 | 1 | MicroLabel, chips, key caps, tabs, slot chips, captions, XP and corruption bars |
| `micro_bold` | Handjet 9, 700 | 9 + 2 = 11 | 1 | MicroBoldLabel, section heads, window titles, badges |
| `micro_bold_2x` | Doto 18, 900 | 17 + 4 = 21 | 0 | the world's callout words (IMMUNE, WARDED), the banners' band line |
| `heading` | Doto 13, 900 | 16 + 6 = 22 | 0 | HeadingLabel, tooltip titles, MainMenuButton, boss cards, floating numbers |
| `title` | Doto 30, 900 | 30 + 10 = 40 | 0 | TitleLabel (screen titles, mint), crits |
| `display` | Doto 40, 900 | natural | 0 | DisplayLabel: "BOSS EXTERMINATION" (mint) |
| `tile` | Doto 11, 900 | natural | 0 | TileNameLabel, RosterTile |
| `cooldown` | Doto 16, 900 | natural | 0 | HotbarSlot's cooldown digits (coral), CooldownLabel |

Each token is one `FontVariation` embedded in the theme (`font_<token>`): the base file, `variation_opentype` {wght},
`spacing_top` / `spacing_bottom` keeping DD's line boxes (so every DD row, button, chip and bar keeps its height),
`spacing_glyph`. The variable fonts' other axes keep their defaults (Doto ROND 0; Handjet ELGR 1, ELSH 2).
Import (`*.ttf.import`): grey anti-aliasing, no hinting (the variable fonts carry no hints, so FreeType's autohinter
would run on every dot-matrix glyph: slow on this machine, and it bends the grid), subpixel positioning off (glyphs on
whole physical pixels), oversampling 0 (the viewport's), no mipmaps, no MSDF, no system fallback. `project.godot`'s
`use_oversampling=true`: Godot 4.7 renders the fonts at the window's scale (×2 at 1080p), so they are crisp at every
integer factor. The outline that draws 1 px is 2 for every token (`OUTLINE_1PX`). Upper case is not a theme item: micro
texts must come in capitals (`Label.uppercase`, `to_upper()`), as KeyCap and UiChip already do.

Setting up a variable font's weight and size and drawing its glyphs costs milliseconds the first time on this machine
(DD's pixel fonts were cheap): the Overlay autoload calls `warm_theme_fonts()` at boot, which shapes printable ASCII with
every (font, size) pair the theme names, so the first floating number or tooltip does not hitch. Without it,
`test_world_view_fx::test_tag_sits_under_its_number` (which reads the clock between two texts spawned in one frame) failed
when run cold.

Glyph coverage: Doto lacks exactly the 12 Latin-1 code points Jersey 10 lacked (¤ ¦ ¬ soft hyphen ± ² ³ µ ¹ ¼ ½ ¾) and
draws DD's extra punctuation and letters; Handjet draws all of them; so `GlyphRule`'s table and the content check hold
unchanged. Neither draws ◆ ◇ ★ (nor did DD's fonts): the Intel diamonds and stars come from UiGlyphs or code
(`IntelPip`).

## 5. Type variations

Every variation name below is in the theme; names in *italics* are aliases (type-variation chains: they draw as their
base). "Tinted": drawn white for the code to tint (`self_modulate`, `UiChip.tint`) with `UiPalette.hunt()` or a
disposition colour.

### Removed (52, DD's dropped screens)

AllyBadge, AllyFrame, AllyLabel, ApplicantCard, the badges Abyss, Bout, Champion, Daily, Done, Epic, Ironman, Novice,
Offline, Online, Practice, Quiet, Sold, Spouse, Veteran, Weekend, BoutStrip, GoldHeadingLabel, GoodsTile,
GoodsTileDashed, InfoLabel, LadderCell, LadderCellYou, MainMenuButtonAlly, MarketRow, OrderChip and its five kinds,
OrderWhoCell, PartyCard, PartyFrame, PartyStripChip, PayrollBox, PayrollBoxShort, ProfileCard, RosterTileDashed,
SneakChip, SpouseMicroLabel, StashModeStrip, StripeBox, StripeBoxDanger, SuspiciousLabel, ThreatChipSuspicious,
TombstonePanel, MutedOutlinedLabel (and DD's RosterTile, rebuilt as BE's).

### Panels and screens

| Variation | Use |
|---|---|
| StageBackdrop + StageVignette | a menu screen's background: the stage texture (PanelContainer) under the vignette (Panel), full rect |
| WindowPanel, WindowTitleBar(Focused), WindowTitleLabel(Focused), WindowTabs(Focused), WindowCloseButton, WindowBody | DD's windows: the glowing frame, a 1-px rule under the title or tabs (lit when focused), titles micro bold (mint when focused), tabs micro (mint when selected) |
| DialogPanel, DialogPanelDanger, PromptPanel, QuantityPanel, *ModalPanel* | dialogs and modals (S19: rise and sink, never scale) |
| CardPanel, *DetailPanel*, *HuntBlock* | cards, the Boss and Character details, the World Map's and Quest Log's HUNT block |
| TipPanel, TipComparePanel, TooltipPanel, TargetCard (danger top edge) | tooltips |
| MenuPanel, PopupMenu, ToastPanel (+ ToastInfo, Success, Warning, Danger, Tip, **ToastHunt**) | menus and toasts; a toast's kind is its `stripe` colour (ToastHunt Morvath's: a hunt toast should stripe with `UiPalette.hunt()`) |
| SidebarPanel, InsetPanel, MinimapFrame, CastPanel, HintChip, FloorBannerPanel / *BannerPanel* | the sidebar, wells, the minimap, the cast panel, hint chips, banners |
| TrackerRow, **TrackerRowHunt** | the objective tracker's rows (§15.3); the Hunt row's rule is white: tint the row with the hunt's colour (`self_modulate` leaves its labels alone) |

### Buttons and cards

| Variation | Use |
|---|---|
| ActionButton, *SecondaryButton* | the secondary button (the panel texture) |
| PrimaryButton | the coral primary button, `on_accent` text; PixelButton draws its key cap in KeyCapOnAccent |
| DangerButton, HoldButton (`hold_fill`) | destructive and hold-to-confirm buttons |
| MainMenuButton (Doto heading), CommandButton, StepperButton, IconButtonSmall, FeatureChip, OptionButton, PixelOptionButton, HotbarWaitButton | DD's |
| **BossCard**, **BossCardMorvath / Glacius / Pyraxis / Gleaming / Random** | Boss Selection's cards (a Button, Doto heading text): the glowing frame, `text_dim` edge on hover; `pressed` (selected: `button_pressed` with toggle mode) in the boss's colour with an outer ring and glow drawn 13 px outside; Random's selection in the accent |
| **RosterTile** / *CharacterCard*, **RosterTileLocked**, **RosterTileEmpty** | Character Selection's roster (review change 5): tiles selected in the accent; a locked tile has a dimmer frame and dim text (show its hunter with `UiPalette.SILHOUETTE` and a LockedChip); an empty "???" tile never shows selection |

### Rows, slots, bars

| Variation | Use |
|---|---|
| ListRow, ListRowCompact / *QuestRow*, ListRowCapture, MenuRow(Selected), InViewRow(Aimed), BodyThumb | DD's rows: hover `PANEL_HOVER`, selected the accent at 18 % with a 2-px coral bar |
| **TradeRow** | the Trade tab's rows (§17.6): a `line_2` rule under each, the chosen one coral |
| ItemSlot, EquipSlot, HotbarSlot (+ Empty, Active, Valid, Invalid), CooldownSweep | slots: inset wells, a white 1-px ring tinted by rarity, the hovered slot a 2-px coral ring, cooldown digits Doto 16 coral |
| HpBar, HpBarLow, MpBar / *ManaBar*, **EnergyBar**, XpBar, MiniHpBar, RegenStrip (lit coral) | the vitals (§15.2 H7-H10) |
| **CorruptionBar**, **CorruptionBar\<Boss\>** | §15.2 H1: the boss's colour at 42 % over the trough; colours `tick` (white 22 %), `notch` (danger), `warn`, `hunt`, constant `ticks` 6: the HUD draws the ticks and notches |
| ListScrollBar(H), PixelScroll, PixelScrollBar(H) | scrollbars: `LINE` grabbers, `BORDER_HI` hovered, coral held |

### Text

| Variation | Use |
|---|---|
| BodyLabel, MutedLabel, DimLabel, AccentLabel, SuccessLabel, WarningLabel, DangerLabel, GoldLabel, XpLabel, **HpLabel**, **EnergyLabel**, **ManaLabel** | body text in its colour |
| **DispositionHostileLabel**, **DispositionPassiveLabel**, **DispositionFleeLabel** | Inspect's disposition line (§15.4) |
| MicroLabel, MicroDimLabel / *KeyHintLabel*, MicroBoldLabel, MicroBold2xLabel, Micro{Accent, Success, Danger, Warning, Info, Gold}Label, Requirement{Met, Unmet}Label, GapLabel\*, GapHeading\*, GapBanner\* | DD's |
| HeadingLabel (title colour), TitleLabel (mint), DisplayLabel (mint), **TileNameLabel**, **CooldownLabel** | Doto 900 |
| SectionHeader / *TipSection* | coral section heads ("THE HUNT", "PROPERTIES"), no rule |
| CardTitle, TipTitle, TipTitleTinted, TipSubtitle, TipBody, TipFooter (coral), MenuHint, LogPanel | DD's |
| **HuntLabel**, **HuntHeadingLabel**, **HuntMicroLabel** | tinted: the hunt's words (the tracker's boss name, the region, HUNT lines) |
| **QuestGlyph** (gold), **QuestGlyphDim** | the quest marks ("!" to take, "?" to turn in) |

### Chips

| Variation | Use |
|---|---|
| **Chip** / *TagChip*, *TurnChip* | neutral (text colour): "ACTIVE", "STANDARD", "1 TURN" |
| **ChipDim** / *LockedChip* | "LOCKED" |
| **ChipAccent** / *LevelChip* | coral level chips "LV 3" |
| **ChipDanger** / *DispositionChipHostile*, *MatchupChip* | danger with its 16 % tint: "HARD MATCHUP", hostile |
| **ChipWarn**, **ChipPassive** / *DispositionChipPassive*, **ChipGood** / *DispositionChipFlee*, *ReadyChip*, **ChipCold**, **ChipGold** | warn, passive yellow, good green (NOURISHED), cold (CHILLED), gold (SECOND WIND) |
| **ChipHunt** / *GateChip*, *HuntChip*, *IntelBadge*, *DispositionChip* | tinted: the boss tracker's gate chip (UNSEEN, WARDED, ASLEEP, ABSENT), the cards' tags, "+1 LAIR INTEL", a disposition chip in its colour |
| KeyCap, KeyCapAccent, KeyCapDim, **KeyCapOnAccent**, ConditionChip (tinted), ThreatChip, ThreatChipMuted, LethalChip, LethalChipCrit, LevelBadge\*, QualityPip, BadgeNew, BadgeRandom, BadgeSummoned, CountBadge, DangerBadge, BossBadge | DD's chips as Kelp & Coral chips |
| **IntelPip** (Control) | Lair Intel's pips (§15.2): colours `lit` (white: tint) and `unlit`, constants `size` 7 and `gap` 2; drawn by the code as diamonds |

Fields (LineEdit, PixelLineEdit, PixelLineEditError, QuantityField), CheckBox / PixelCheckBox (the painted boxes:
a hairline box, a coral square inside), the layout helpers and the base types keep DD's roles.

## 6. The framework (§16.1-16.3, §16.12)

**UiSpring** (additive; DD's presets, offsets and rounding unchanged):
- `UiSpring.dh(k, c, kind, apply, owner, clock)` and `UiSpring.of_dh(item, channel, k, c, kind, clock, apply)`: DH's
  `a = k(target − x) − c·v` at the fixed 1/60-s step, drawn interpolated between the last two steps. `Kind`: `OFFSET`
  (pixels, rounded), `SCALE` (Vector2 resting at (1, 1), unrounded, rest bound 0.002), `ROTATION` (degrees in x, 0.05°),
  `VALUE` (x, 0.001: a camera's view size). Constants `DH_HOVER` (150, 10), `DH_FOLLOW` (600, 16), `DH_SLOT` (300, 10),
  `DH_PRESS` (300, 24), `DH_SLAM` (300, 1), `DH_MENU_BUTTON` (70, 6), `DH_MENU_PANEL` (100, 8.21), `PRESS_KICK` −3,
  `BUTTON_HOVER` 1.1, `CARD_HOVER` 1.2.
- Kick caps by kind (`KICK_CAPS`: offsets 300 px/s, scale 12 /s, rotation 360 °/s), `max_kick` for the world's
  (`WORLD_OVERLAY_KICK` 600, `WORLD_KICK` 1,200). `MAX_LIVE` 128. Calm: critical damping (c = 2√k), half kicks, half
  the target's distance from rest; Off: drawn at rest.
- `UiSpring.try_kick(item)`: the 0.15-s re-kick cooldown per drawable (a metadata timestamp; true and stamped when a
  kick may go). Targets are never limited.
- Measured: the press dips to 0.949 at 0.05-0.07 s, rebounds under 0.2 %, settles by 0.3 s; the card hover peaks near
  1.246; the tooltip pop near 1.126 (tests in `test_ui_spring.gd`).

**UiMotion** (additive):
- `set_visual_scale(item, factor, channel)`, `set_visual_rotation(item, degrees, channel)`, `visual_scale(item)`,
  `visual_rotation(item)`: the drawing scaled and turned about its centre by named channels (multiplied, summed),
  unrounded, without moving the rect (as `set_visual_offset`, applied at every frame's pre-draw).
- `press_kick(control)`: S9's press (the `press_scale` channel). `hover_grow(control, on, grown, tilt)`: S9's hover and
  tilt kick (`hover_scale`, `tilt` channels; the cooldown applies to the kick).
- `lock_scale(panel)` / `is_scale_locked(panel)`: an information panel never scales or turns (review change 3); its
  children keep their springs. `panel_rise(panel)` and `panel_sink(panel, ...)` (S19: from 159 px below and 193 px
  down in 0.45 s with an overshooting ease; the sink is a fading picture, input never blocked), `content_refresh(content)`
  (S20: rises 6 px and fades in over 0.10 s), `block_in(block, delay)` (S22: rises 16 px on DH 150 / 10 and fades in).
- `make_static(root)` / `is_static(node)`: Settings and Help (review change 4): nothing inside springs.

**PixelButton**: a press calls `UiMotion.press_kick` (`press_spring`, default on); `hover_scale` (0 = off; menu and
dialog buttons `UiSpring.BUTTON_HOVER`) and `hover_tilt` (`UiMotion.MENU_TILT_KICK` 75 °/s for menu buttons) are opt-in;
`key_cap_variation()`: KeyCapOnAccent on a PrimaryButton. DD's content press (1 px) stays on top.

## 7. Checking against the reference

The captures (`review_c1/` in the session scratchpad, for the lead) were compared with
`mockups/themes/shots/v5_abyssgr_*.png` at 1920 × 1080:
- Panels, frames, the bevel, the glow, the speckles, the coral selection and section heads, the mint titles and active
  tab, the chips and the bars match the reference's colours and construction.
- Fixed after the first comparison: micro text drew blocky (DD's gallery capture viewport turned oversampling off: now
  on), was too tight (1 px of letter spacing added) and too heavy (`micro_bold` 800 → 700); tabs moved to micro text in
  DD's 20-px tab; the 2× micro token became a Doto callout.
- Differences that remain by design: corners stepped on canvas pixels (the CSS's are smooth at ×2); DD's strings in
  mixed case where the reference has capitals (tabs "Bag · I", footers): the screens' owners write them in capitals;
  the layouts are DD's until C3-C5.

## 8. Decisions where the GDD was silent or split

1. **Energy** is #E9C46A (§17.6's palette table and the chosen reference); §15.1 and §17.6's "Changed or added" table
   say #E8B03A. One line in `UiPalette` if the user prefers the other.
2. **Font sizes on whole pixels**: body 11 for §17.6's 10.5, micro 9 for 8.5 (Godot font sizes are integers; a
   FontVariation transform scales glyphs but not their advances). Line boxes keep DD's (15, 11, 22, 40) so no layout
   moved. Micro text has 1 px of letter spacing (the reference's .5 CSS px at ×2).
3. **The 2× micro token** (DD's IMMUNE, WARDED, BLOCKED and the banners' band line) is Doto 900 at 18 (twice micro's
   9): a display callout, not in §17.6's list. The display size (the title) is 40, the GDD giving none.
4. **Oversampling**: §18.1 still says `use_oversampling` false (DD's pixel fonts); §17.6 asks for the physical
   resolution with oversampling: the project now has it on.
5. **The clear colour** is `stage` (§15.1); §18.1's `void` #0C0B10 is DD's. `VOID` is now an alias of `STAGE`.
6. **Hover and selection**: buttons hover with a `BORDER_HI` hairline and a lighter texture; cards with a `text_dim`
   edge (theme-dark.css .tile.hovered); selections are the accent at 18 % (rows) or the coral frame (cards, tiles).
7. **Cursors** stay DD's Torchlit Stone set (brass), §17.6's "Reused from DD"; a Kelp & Coral recolour is one painter
   change if wanted.
8. **Parts in a hunt's colour** are white and tinted by the code (as DD's condition chips), except the boss cards'
   selection and the corruption bar, which have one variation per boss (a tint would colour the whole card or the bar's
   text).
9. **Ornaments**: none (§17.6); `RuleOrnament` stays and draws nothing without a theme icon.

## 9. Known issues

- `tools/dev/write_project_input.gd` (not C1's) writes `gui/fonts/dynamic_fonts/use_oversampling=false` whenever it
  runs: the fonts would then draw blocky. It must write true (request below).
- `WorldFonts.OUTLINES` (C2's) still holds DD's pixel-font sizes (3 for heading, title, body): with vector fonts 3 draws
  1.5 px; 2 is one pixel (`theme_recipes.OUTLINE_1PX`).
- The start screen (C5's) shows the title as a small heading; GDD §17.6's title is DisplayLabel (Doto 900, mint).
- DD's strings in micro text arrive in mixed case (tabs, footers, captions): Handjet draws lower case, where DD's
  Silkscreen looked like capitals.
- `ui/README.md` describes the Kelp & Coral pipeline briefly; DD's UI_DESIGN chapters on Torchlit Stone no longer
  apply.

## 10. Requests

- **C2 (done) / view owner:** `WorldFonts.OUTLINES` to 2 for every token; floating texts may use the DH channels of
  `UiSpring` (`dh`, `of_dh`) where `WorldSpring` duplicates them.
- **C3 (HUD):** call `UiPalette.set_hunt(boss_def.color)` at a hunt's start; the boss tracker with `HuntHeadingLabel`
  (tinted) and `GateChip` (tinted); the corruption bar with `CorruptionBar<Boss>` and its `tick` / `notch` colours;
  `EnergyBar` for Energy, `ManaBar` for Mana; `TrackerRow` / `TrackerRowHunt` for the objective tracker; `ToastHunt`
  striped with `UiPalette.hunt()`; `IntelPip`; capitals in micro texts; restyle the click ripple (`BRASS_HI`) and drop
  `ALLY` from the minimap.
- **C4 (windows):** tabs' titles in capitals ("BAG · I"); `TradeRow`, `QuestRow`, `HuntBlock`, `ChipHunt` /
  `IntelBadge`, `DispositionChip*` and `Disposition*Label`; windows and the POI dialogs `lock_scale` (they never scale).
- **C5 (menus):** `StageBackdrop` + `StageVignette` behind the menus; the title in `DisplayLabel`; `BossCard<Boss>`
  and `RosterTile` / `RosterTileLocked` / `RosterTileEmpty` (toggle-mode buttons: `button_pressed` is the selection);
  PixelButton's `hover_scale` (1.1) and `hover_tilt` on menu buttons, `UiMotion.hover_grow` (1.2) on cards;
  `make_static` on Settings and Help; `panel_rise` / `panel_sink` for popups, `content_refresh` for the detail panels,
  `block_in` for the Run Summary blocks.
- **Lead:** `tools/dev/write_project_input.gd` should write `use_oversampling=true`; GDD §18.1 still lists DD's font and
  clear-colour settings (section 8, points 4-5); confirm Energy's colour (point 1); doc comments naming DD's fonts remain
  in `scripts/core/util/glyph_rule.gd`, `scripts/game/db.gd`, `scripts/game/boot.gd` and C2's view files.
