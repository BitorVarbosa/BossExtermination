# The UI skin: Torchlit Stone

Every look of the game's UI comes from one Godot Theme, `ui/theme/game_theme.tres`, through named type variations
(DECISIONS U8, UI_DESIGN 10). Scripts never hold colours, fonts or styleboxes: they set `theme_type_variation` and read
theme items. So a pixel-art skin replaces files in this folder and rebuilds the theme; no script changes.

The skin is **Torchlit Stone** (roadmap milestone 18, DECISIONS SK5 to SK8): carved grey stone frames with a 1-px bevel,
brass rivets, end caps and diamonds, a fine stone grain in the panels, warm parchment text, gold kept for focus and
selection. Every texture is drawn at 1× by a painter script from the part recipes of UI_DESIGN 31.3; a pixel artist may
hand-finish any of them (below, "Hand-finishing a texture").

The binding references are UI_DESIGN 9 (palette, fonts, glyph rules, spacing, sizes), 10 (the theme contract: every
variation and its states), 11 (the component inventory with sizes and 9-slice margins) and 31 (Torchlit Stone: the
palette, the part recipes and the 9-slice and stretch values, which amend 9.1, 10 and 11). This file says how to
deliver a skin and lists what the code reads.

## What is here

| Path | What it is |
|---|---|
| `ui/theme/game_theme.tres` | The project theme (`gui/theme/custom`). **Generated**: a rebuild overwrites it |
| `ui/theme/ui_palette.gd` | `UiPalette`: the colour tokens of UI_DESIGN 9.1 and 31.2 (and the badge, button and veil fills of 9.1/10, and the literal stone colours of 31.2 and 31.3 the painter draws with) |
| `ui/skin/styles/<Variation>/<item>.png` | The Torchlit Stone textures (296), drawn by `tools/theme/stone_painter.gd` and committed: the build and the game read them |
| `ui/skin/ui_glyphs.png` | The UiGlyphs atlas (11.4): white 1-px symbols the fonts lack, tinted at runtime |
| `ui/skin/cursors/<kind>.png` | The hardware cursor set (12.1), 16×16 each |
| `ui/skin/stripes.png` | The 4×4 white threat-stripe tile of the HP bar (tinted by the bar's `threat` colour) |
| `ui/skin/cooldown_sweep.png` | The white 32×32 square of the hotbar cooldown sweep (tinted by `CooldownSweep/tint`) |
| `ui/skin/target_card.png`, `ui/skin/tab_selected_focused.png` | The two placeholder panels that mix border colours (now under the stone textures of `TargetCard` and `WindowTabsFocused`) |
| `ui/skin/tombstone.png` | The Graveyard's stone (`TombstonePanel`, UI_DESIGN 27.6): a stepped pixel arch on top, which a flat box cannot draw |
| `ui/skin/icons/` | Icons by name, the same route as `styles/` (the paperdoll silhouettes, a close-button cross...); since milestone 18 step 3 the separators' brass diamond, `<Separator>/ornament.png`, drawn by the stone painter |
| `ui/skin/logo.png` | The pixel wordmark of the main menu and the boot splash (UI_DESIGN 31.5), drawn by the stone painter's `paint_logo`: the DisplayLabel's 285×60 box with a 1-px border, so a hand-finished logo keeps that size and its letters' place |
| `tools/build_theme.gd` | Builds the theme: `tools/theme/theme_recipes.gd` (the recipes, the 9-slice, stretch-mode and expand-margin tables), `tools/theme/skin_painter.gd` (draws the glyph, cursor and placeholder PNGs above) and, with `-- --paint=stone`, `tools/theme/stone_painter.gd` (draws the Torchlit Stone textures) |
| `tools/ui_gallery.tscn` | Every variation in every state at 1× on six pages: the review sheet for a skin |

## Rules for the art (UI_DESIGN 9.6, 10.1, 11.1)

- Draw at 1×. The game scales the whole canvas by an integer factor with nearest filtering; nothing is ever drawn at
  a fractional scale. Sizes below are logical pixels.
- Each state is its own PNG of the same size. Opaque edges sit flush with the texture edge: **no transparent padding**
  (it is what misaligned Unity's panels and made them swallow clicks). Corner ornaments stay inside the 9-slice margins.
- Keep the **content margins** of UI_DESIGN 10 (the build copies them from the placeholder recipe onto your texture), so
  text and icons do not move when the skin changes. A 21-px button has a 15-px text line 3 px from its top; 13-px
  chips have an 11-px micro line; 19-px menu rows; 34-px list rows.
- Parts marked **tinted** below are drawn in white and coloured at runtime (rarity, condition, element, toast kind).
- Focus must stay visible on top of hover. The keyboard focus ring is 1 px `accent` inside the control (2 px on slots
  and on the filled `PrimaryButton`, `DangerButton` and `HoldButton`, whose own 1-px border would hide a 1-px ring;
  `PixelLineEditError` keeps a `danger` ring, so the error still shows while the player types).
- Fonts are fixed by UI_DESIGN 9.4 (sizes that render pixel-exact): Pixeloid Sans 9 for `body` (the Theme default, a
  `FontVariation` that keeps the 15-px line), Silkscreen 8 for `micro`, Silkscreen Bold 8 and 16 for `micro_bold` and
  `micro_bold_2x`, Jersey 10 at 19, 37 and 56 for `heading`, `title` and `display`. The skin does not change them.

## Three ways to reskin, from the least work

1. **Colours only.** Edit the constants of `ui/theme/ui_palette.gd` (keep the names), then rebuild (commands below).
2. **Textures by name** (the normal route; the Torchlit Stone skin is delivered this way). Put each stylebox texture at
   `ui/skin/styles/<Variation>/<item>.png` and each icon at `ui/skin/icons/<Variation>/<item>.png`, using the variation
   and item names of the tables below (`ui/skin/styles/ActionButton/hover.png`, `ui/skin/styles/HpBar/fill.png`,
   `ui/skin/icons/EquipSlot/silhouette_head.png`). The build turns every file into a `StyleBoxTexture` with the
   9-slice margins of UI_DESIGN 11.2 as amended by 31.3 (the `NINE_SLICE` and `NINE_SLICE_ITEMS` tables of
   `tools/theme/theme_recipes.gd`), the stretch modes of its `STRETCH_MODES` table (grained centres, the title bars'
   dither, the sidebar's rivets, dashed frames and the bar fills' ticks **tile** at 1:1; the rest stretches), the
   expand margins of `EXPAND_MARGINS` (the bars' brass end caps, drawn outside the bar's rect) and the content margins
   of the recipe it replaces, or into a theme icon. A file whose folder names no variation, or whose name is
   no item of that variation, fails the build (a typo never goes unnoticed: `hovered.png` for `hover`, `Fill.png` for
   `fill`; names are case-sensitive). A stylebox file must replace one of the recipe's items (the tables below); an
   icon file must replace one of the theme's icons or be one the code reads that the placeholder lacks (the
   `EquipSlot` silhouettes, `CooldownSweep/progress`, the bars' `stripes`, `WindowCloseButton/icon`). Items without a
   file keep their flat recipe (in the Torchlit Stone palette: the scrims, drop targets, selection bars, the queued
   frame, the slots' state rings, the stash strip, the regeneration pips, where a texture would draw the same pixels).
   To replace the glyph atlas or the cursors as well, overwrite those PNGs and build with `-- --no-paint`, or the
   placeholder painter draws them over again.
3. **Hand-tuning** `game_theme.tres` in the editor's Theme panel. Fine for experiments, but the next rebuild overwrites
   it: move what you keep into the recipes or into textures.

Commands (Git Bash; `P` is the project folder, `GL` the `tools/dev/godot_locked.sh` wrapper):

```bash
$GL --headless --path "$P" --script res://tools/build_theme.gd 2>&1 | cat                 # THEME OK ... skin files
$GL --headless --path "$P" --script res://tools/build_theme.gd -- --no-paint 2>&1 | cat   # keep hand-made glyphs/cursors
$GL --headless --path "$P" --script res://tools/build_theme.gd -- --paint=stone 2>&1 | cat           # redraw the stone
$GL --headless --path "$P" --script res://tools/build_theme.gd -- --paint=stone --only=CardPanel 2>&1 | cat  # just one
$GL --headless --path "$P" --import 2>&1 | cat          # after adding PNGs; then build again if it said "RUN --import"
$GL --path "$P" --position -10000,-10000 res://tools/ui_gallery.tscn -- --capture=<dir> --window=1920x1080
```

A plain build never redraws the stone textures: the files under `ui/skin/styles/` are the skin's source. After a
recipe change in `tools/theme/stone_painter.gd`, build with `-- --paint=stone`, run `--import`, build again and commit
the PNGs; `tests/test_ui_framework_stone.gd` fails while a committed file is not the painter's drawing.

The gallery capture writes `gallery_<page>_<W>x<H>.png` for the six pages; `--window=960x540` gives ×1. The test
`tests/test_ui_framework_gallery.gd` fails when a page's blocks overlap or leave a 960×508 canvas.

## Hand-finishing a texture

Any painted file can be finished by hand (same size, same 9-slice margins: the tables below and UI_DESIGN 31.3). Add
its path relative to `ui/skin/styles/` to `KEEP` in `tools/theme/stone_painter.gd` (`"WindowPanel/panel.png"`), so
`--paint=stone` never draws over it again; the stone test skips it too. The painter draws everything from UiPalette's
colours with a hashed stone grain (no RNG), so two runs write the same bytes.

## Variations, sizes, 9-slice margins and the items to deliver

9-slice is left/top/right/bottom (UI_DESIGN 11.2). "Whole" means fixed-size art drawn at its own size (no 9-slice).
Button-like states: `normal`, `hover`, `pressed`, `hover_pressed`, `disabled`, `focus` (the focus box is drawn over the
state box). Rows marked *Guild*, *Market* and *Colosseum* are the roadmap milestones' additions (UI_DESIGN 13.15, 14.9
and 15.8).

### Panels and frames

| Variation | Size | 9-slice | Items | Notes |
|---|---|---|---|---|
| `SidebarPanel` | 240 × H | 5/0/0/0, tiled | `panel` | the 5-px stone edge on the left, a brass rivet every 120 px (37×120 texture) |
| `WindowPanel` | min 200×200 | 8/8/11/11, tiled; expand 0/0/3/3 | `panel` | the 5-px carved frame with corner rivet plates, content 5/5/5/5 (SK7; `WindowBody` 5); 51×51 with its hard 3-px shadow (black at 55 %) at the right and the bottom, drawn outside the rect |
| `WindowTitleBar`, `WindowTitleBarFocused` | w × 16 | 4/4/4/4 | `panel` | focused: the 1-px accent line under the bar |
| `WindowTabs`, `WindowTabsFocused`, `SettingsTabs` | h 20, min w 46 | 4/4/4/2 | `tab_selected`, `tab_unselected`, `tab_hovered`, `tab_disabled`, `tab_focus`, `button_pressed`, `button_highlight` | focused: a 2-px accent top on the selected tab |
| `WindowCloseButton` | 12×12 | whole | button states; icon `icon` | the UiGlyphs cross by default |
| `InsetPanel` | any | 3/3/3/3 | `panel` | wells: log, fields |
| `CardPanel` | any | 4/4/4/4 | `panel` | |
| `SectionHeader` | w × 13 | 0/0/8/0 | `normal` | a Label over an engraved groove (rows 11 and 12) closed by a brass diamond at the right end |
| `DialogPanel`, `DialogPanelDanger`, `PromptPanel`, `QuantityPanel` | 320 / 260 / 240 × auto | 8/8/11/11, tiled; expand 0/0/3/3 | `panel` | the window's carved frame and shadow (danger: in red stone); content 12/10/12/10 |
| `ModalScrim`, `ModalScrimDark` | full | flat | `panel` | `void` at 70 % / 85 % (`ModalScrimClear` is empty: nothing to draw) |
| `CastPanel`, `TargetCard` | 224×64, ≤ 200 × auto | 4/4/4/4 | `panel` | |
| `FloorBannerPanel` | ≤ 480 × 90 | 0/2/0/2 | `panel` | |
| `MinimapFrame` | 86×86 | 2/2/2/2 | `panel` | |
| `StashModeStrip` | 188×30, 376×21 | 3/3/3/3 | `panel` | |
| `TipPanel`, `TipComparePanel` | 96–248 × auto | 4/4/4/4 | `panel` | the compare panel adds a `SectionHeader` strip |
| `MenuPanel` | 140–260 wide | 3/3/3/3 | `panel` | |
| `ToastPanel` + `ToastInfo`, `ToastSuccess`, `ToastWarning`, `ToastDanger`, `ToastTip` | 120–360 × auto | 6/3/3/3 | `panel`; colour `stripe` | **tinted**: the code draws the 3-px left stripe in `stripe` |
| `HintChip` | auto × 13 | 3/3/3/3 | `panel` | |
| `AllyFrame` | 22×22 to 24×24 (larger on the Guild screen) | 2/2/2/2 | `panel` | *Guild*: a member's portrait well, 1-px `ally` frame (a wounded member's well is an `InsetPanel`) |
| `StripeBox`, `StripeBoxDanger` | any | 4/1/1/1 | `panel` | *Guild*: a box with a 3-px left stripe, `warning` / `danger` (drawn in, not tinted); content 8/5/8/5 |
| `PayrollBox`, `PayrollBoxShort` | w × 78–84 | 4/4/4/4 | `panel` | *Guild*: party select's payroll box; short: the `danger` frame when the treasury cannot pay |
| `BoutStrip` | w × 24 | 4/4/4/4 | `panel` | *Colosseum*: the HUD's bout strip over the map, `panel` at 92 %; content 6/2/6/2 |
| `TombstonePanel` | 260×370 to 310×424 | 40/48/40/6, tiled | `panel` | *Graveyard*: the chosen stone, a raised panel with a 2-px `border_hi` border and an arched top (Torchlit Stone: `styles/TombstonePanel/panel.png`, 112×86, over the placeholder `ui/skin/tombstone.png`); content 16/22/16/10 |

### Buttons and rows

| Variation | Size | 9-slice | Items | Notes |
|---|---|---|---|---|
| `MainMenuButton` | 260×36 | 40/4/4/4, tiled across | button states | a grained tablet: the icon well at (2, 2), a carved divider at x 35 and 36; `heading` font, content 40/7/8/7; `focus` (219×36, 9-slice 207/4/4/4, expand 10/0/0/0) is the accent frame with the gold pointer 10 px left of the button and the warm dithered glow over its first 196 px, drawn 1:1 on the 260-px button (UI_DESIGN 31.5) |
| `ActionButton`, `PrimaryButton`, `DangerButton` | h 21, min w 48 | 4/4/4/4 | button states | |
| `HoldButton` | h 21 | 4/4/4/4 | button states + `hold_fill` | `hold_fill` grows left to right over the button |
| `CommandButton` | 40×28 | 4/4/4/4 | `normal`, `hover`, `pressed` (its window is open), `disabled` | label at y 2, key at y 14 |
| `StepperButton`, `IconButtonSmall` | 16×16, 13×13, 21×21 | 2/2/2/2 | button states | icons from UiGlyphs (redraw the atlas; the theme's `plus`/`minus`/`dice` icons are not read) |
| `FeatureChip` | h 21 | 4/4/4/4 | button states | |
| `ListRow` | h 34 | 2/2/2/2 | button states; `pressed` = selected | |
| `ListRowCompact`, `ListRowCapture` | h 21 | 2/2/2/2 | as `ListRow` | capture: blinking accent frame |
| `MenuRow`, `MenuRowSelected` | h 19 | 3/3/3/3 | button states | Selected = the keyboard row (hover look) |
| `InViewRow`, `InViewRowAimed` | 224×16 | whole | button states | |
| `ProfileCard` | 480×72 | 4/4/4/4 | button states; `pressed` = selected | |
| `BodyThumb` | 36×36 | whole | button states; `pressed` = chosen | |
| `HotbarWaitButton` | 40×40 | whole | button states | label "WAIT" in `micro_bold` |
| `PixelOptionButton` | h 21 | 4/4/16/4 | button states (+ `_mirrored`); icon `arrow` | |
| `PixelCheckBox` | 11×11 + label | — | icons `checked`, `unchecked`, `checked_disabled`, `unchecked_disabled`; `focus` | from the UiGlyphs boxes |
| `MainMenuButtonAlly` | 260×36 | 40/4/4/4, tiled across | button states | *Guild*: the main menu's Guild button, `MainMenuButton` with a 1-px `ally` frame |
| `ApplicantCard` | 168×296 (236 compact), 178×44, 232×50, w × 30 | 4/4/4/4 | button states; `pressed` = selected | *Guild*: applicant cards, the sheet's cards and Growth options; the `ProfileCard` look |
| `PartyCard` | 204×192 (172×132 compact) | 4/4/4/4 | button states; `pressed` = selected | *Guild*: party select's party slots |
| `RosterTile`, `RosterTileDashed` | w × 40 | 4/4/4/4 | button states; `pressed` = picked | *Guild*: party select's roster tiles; dashed: the Applicants and Go solo tiles (draw real dashes: the placeholder's dim frame stands in for them). Content 6/3/6/3 |
| `PartyFrame` | 224×26 (72×26 compact) | 2/2/2/2 | button states; `pressed` = selected | *Guild*: the sidebar's party frames. The code draws the 24×24 portrait frame and the bars over the box in the colours listed below |
| `PartyStripChip` | h 26 | 4/4/4/4 | button states; `pressed` = shown member | *Guild*: the Character window's member strip; content 28/2/6/2 leaves room for the 22×22 portrait |
| `OrderWhoCell` | 208×19 | 4/4/4/4 | button states; `pressed` = chosen | *Guild*: the orders menu's "who" cells |
| `GoodsTile`, `GoodsTileDashed` | 72×106 | 4/4/4/4 | button states; `pressed` = chosen | *Market*: a goods tile; dashed: the reserved slot left behind (draw real dashes). Selected: a 2-px `accent` frame on `accent_tile` |
| `MarketRow` | w × 32–36 | 2/2/2/2 | button states; `pressed` = chosen | *Market*: supply, sell, reserved and sold-today rows: a 1-px bottom divider; chosen: a 2-px `accent` left bar, the content not shifting |

### Slots and bars

| Variation | Size | 9-slice | Items | Notes |
|---|---|---|---|---|
| `ItemSlot` | 36×36 | whole | `empty`, `normal`, `hover`, `pressed`, `disabled`, `focus`, `drop_valid`, `drop_invalid` | `empty` is the well under the icon; the others are frames drawn over it. **Tinted**: `normal` by the rarity colour (draw it white) |
| `EquipSlot` | 36×36 | whole | as `ItemSlot` + `blocked`; icons `silhouette_head`, `_neck`, `_cape`, `_chest`, `_rhand`, `_lhand`, `_gloves`, `_boots`, `_rring`, `_lring` (32×32) | the windows module reads the silhouettes into `SlotView.silhouette` |
| `HotbarSlot` (+ `HotbarSlotEmpty`, `HotbarSlotActive`, `HotbarSlotValid`, `HotbarSlotInvalid`) | 40×40 | whole | `empty`, `normal`, `hover`, `pressed`, `active`, `queued`, `focus`, `drop_valid`, `drop_invalid` | the icon sits at (4, 4) inside a 2-px frame |
| `CooldownSweep` | 32×32 | — | icon `progress`; colour `tint` | **tinted** white square, swept clockwise |
| `HpBar`, `HpBarLow`, `MpBar`, `XpBar`, `MiniHpBar` | 224×15, 224×13, 44×5, 120×5 | `background` 4/2/4/2 (`MiniHpBar` 2/2/2/2), `fill` 1/1/1/1 tiled across | `background`, `fill`; icon `stripes` (HP) | `HpBarLow` is the low-health frame. The 15- and 13-px backgrounds carry brass end caps 3 px beyond each end and 1 px above and below (expand margins 3/1/3/1: the texture is the bar plus the caps, 16 × (h + 2)); the fills are 1 + a 22-px tile with its tick + a bright leading edge |
| `RegenStrip` | segments 54×2 | — | `lit`, `unlit` (4×2 tiles, stretched to each segment) | the code draws one box per segment; colours `lit`, `unlit` are the fallback of a theme without the boxes |
| `ListScrollBar` (`ListScrollBarH`) | 6 wide | 2/4/2/4 (4/2/4/2), the grabbers too, their 8-px middle tiled with a 2×2 brass stud (a stud every 8 px; corrected in step 3, the grip of an earlier draft) | `scroll`, `scroll_focus`, `grabber`, `grabber_highlight`, `grabber_pressed` | grabber at least 16 tall. The bars of every `PixelScroll` use `PixelScrollBar` (`PixelScrollBarH`), a variation of it whose own grabbers are empty: `PixelScroll` draws these `ListScrollBar` grabbers itself with both ends on whole canvas pixels. Skin `ListScrollBar`, never `PixelScrollBar` |

### Text, chips and fields

| Variation | Size | 9-slice | Items | Notes |
|---|---|---|---|---|
| `KeyCap`, `KeyCapAccent`, `KeyCapDim` | h 13 | 3/3/3/3 | `normal` | |
| `BadgeDaily`, `BadgeOnline`, `BadgeOffline`, `BadgeRandom`, `BadgeIronman`, `BadgeDone`, `BadgeNew`, `BadgePractice`, `BadgeSummoned`, `CountBadge` | h 13 | 3/3/3/3 | `normal` | |
| `AllyBadge`, `DangerBadge` | h 13 | 3/3/3/3 | `normal` | *Guild*: LAST PARTY, FOLLOW / LEAVING, FALLEN, LOW |
| `OrderChip`, `OrderChipFollow`, `OrderChipHold`, `OrderChipAttack`, `OrderChipRegroup`, `OrderChipScout` | h 13 | 3/3/3/3 | `normal` | *Guild*: the party's order chips (Go to uses `OrderChipHold`) |
| `BadgeEpic`, `BadgeQuiet`, `BadgeSold` | h 13 | 3/3/3/3 | `normal` | *Market*: EPIC IN STOCK, QUIET DAY, SOLD |
| `BadgeNovice`, `BadgeVeteran`, `BadgeChampion`, `BadgeBout` | h 13 | 3/3/3/3 | `normal` | *Colosseum*: the tier chips and the BOUT chip (the bout cards and Choose your fighters also reuse `GoodsTile`, `PayrollBox` and `DangerBadge`) |
| `BadgeSpouse` | h 13 | 3/3/3/3 | `normal` | *Marriage*: the SPOUSE chip (the married line is the label `SpouseMicroLabel`) |
| `ConditionChip` | h 13 | 3/3/3/3 | `normal` | **tinted**: frame and text by the condition colour (draw white) |
| `ThreatChip`, `ThreatChipMuted`, `LethalChip`, `LethalChipCrit` | h 13 | 3/3/3/3 | `normal` | |
| `PixelLineEdit`, `PixelLineEditError`, `QuantityField` | h 21 (48×21) | 3/3/3/3 | `normal`, `focus`, `read_only` | `focus` is drawn over `normal`: the error variation's `focus` keeps the `danger` edge |
| `TipSeparator`, `MenuSeparator`, `HSeparator` | w × 7 | 0/0/0/0 | `separator`; icon `ornament` | a 3-px groove the whole width, drawn on rows 2 to 4 (the recipe line's content 0/1/0/2 gives it its height); the 3×3 brass diamond in its middle is the icon `ornament`, which `RuleOrnament` draws centred on every separator (a 9-slice cannot centre it) |
| `TipTitleTinted` | — | — | font colour white | **tinted**: a rarity, element or condition colour |
| `EdgeArrow` | 10×10 | — | colours `danger`, `warning` | **tinted** UiGlyphs arrows |
| Labels (`BodyLabel`, `MutedLabel`, `DimLabel`, `AccentLabel`, `SuccessLabel`, `WarningLabel`, `DangerLabel`, `GoldLabel`, `XpLabel`, `MicroLabel`, `MicroDimLabel`, `MicroBoldLabel`, `MicroBold2xLabel`, `HeadingLabel`, `TitleLabel`, `DisplayLabel`, `TipTitle`, `TipSubtitle`, `TipFooter`, `CardTitle`, `MenuHint`, `WindowTitleLabel`, `WindowTitleLabelFocused`; *Guild* and *Market*: `AllyLabel`, `GoldHeadingLabel`, `InfoLabel`, `MicroDangerLabel`, `MicroGoldLabel`, `MicroInfoLabel`, `MicroSuccessLabel`, `MicroWarningLabel`; *Classes*: `MicroAccentLabel`; *Menu hall*: `MutedOutlinedLabel`, the tagline, with the 1-px `border_lo` outline) | — | — | font colours only | |

Base types are styled too (`Label`, `Button`, `Panel`, `PanelContainer`, `RichTextLabel`, `ProgressBar`, `LineEdit`,
`CheckBox`, `OptionButton`, `TabBar`, `HSeparator`, `VSeparator`, `VScrollBar`, `HScrollBar`, `ScrollContainer`,
`PopupMenu`, `TooltipPanel`, `TooltipLabel`), so an unstyled control already looks right. Layout helpers
(`StackColumn`, `StackRow`, `DialogColumn`, `ButtonRow`, `GapRow`, `GapColumn`, `Spinner`, `WindowBody`) only carry
separations, margins and colours; `LogPanel` (the sidebar log) only a font and its text colour, on empty boxes.

## Theme items the code reads (keep these names)

| Variation | Item | Use |
|---|---|---|
| `ItemSlot`, `EquipSlot`, `HotbarSlot` | colours `letter_chip`, `key_chip`, `key_color`, `count_color`, `new_dot`, `veil`, `mana_veil`, `cost_color`, `cost_bad`, `cooldown_color`, `blocked_tick`, `lock_color`, `ping_color`, `caption_color`, `font_outline_color`; fonts `chip_font` (every chip: keys, letters, counts, costs) and `caption_font` on every slot variation, `cooldown_font` (HotbarSlot); constant `cooldown_outline_size` (HotbarSlot) | the chips, veils and overlays SlotView draws (UI_DESIGN 3.5). Define each font on the variation itself: a theme with a default font answers any font name, so a missing one silently becomes the body font |
| bars | colours `ghost`, `threat`, `gain`, `cost`, `alert`, `flash`, `font_color`, `font_outline_color`; constant `outline_size`; icon `stripes` | ValueBar's loss ghost, threat stripes, heal gain, cost ghost, "-8" / "(5)", level-up flash |
| `CooldownSweep` | icon `progress`, colour `tint` | the radial sweep |
| `ToastPanel` kinds | colour `stripe` | the kind stripe |
| `TipBody` | colours `default_color`, `muted_color`, `dim_color` | tooltip rows and descriptions |
| `MenuHint` | colour `arrow_color` | the submenu triangle |
| `RegenStrip` | styleboxes `lit`, `unlit` (colours `lit`, `unlit` as the fallback) | the regeneration segments |
| `Spinner` | colours `lit`, `unlit` | busy dots |
| `HoldButton` | stylebox `hold_fill` | the hold progress |
| `CommandButton` | font `key_font`, colour `key_color` | the key line |
| `WindowCloseButton` | icon `icon` | the cross |
| `PartyFrame` | colours `portrait_border`, `portrait_border_low`, `portrait_border_fallen`, `name_color`, `name_color_fallen` | the portrait frame and the name of a healthy, low or fallen member |

## The UiGlyphs atlas (UI_DESIGN 11.4)

`ui/skin/ui_glyphs.png`, 128×32, white on transparency. The cells are fixed (`UiGlyphs.GLYPHS`): keep each glyph in its
cell. Row y 0, 8×8 cells from x 0: `arrow_n`, `arrow_ne`, `arrow_e`, `arrow_se`, `arrow_s`, `arrow_sw`, `arrow_w`,
`arrow_nw`, `tri_right`, `tri_down`, `tri_left`, `tri_up`, `check`, `cross`, `plus`, `minus`. Row y 8: `lock`,
`hourglass`, `skull`, `coin`, `heart`, `drop`, `star`, `dice`, `dot`. Row y 16, 11×11 cells from x 0: `checkbox_off`,
`checkbox_on`, `checkbox_off_disabled`, `checkbox_on_disabled`, `radio_off`, `radio_on`, `radio_off_disabled`,
`radio_on_disabled` (the disabled cells are drawn at 45 % alpha).

## The cursor set (UI_DESIGN 12.1)

16×16 PNGs in `ui/skin/cursors/`, colours baked in (cursors are not tinted); the game enlarges them by the canvas factor.
Hotspots at 16 px (`UiCursors.KINDS`): `arrow` (0, 0), `hand` (5, 0), `move` (8, 14), `attack` (2, 2), `interact`
(6, 1), `pickup`, `descend`, `exit`, `blocked`, `target`, `target_invalid`, `grab`, `drop_ok`, `no_drop`, `busy` (8, 8),
`look` (6, 6), `text` (4, 8). A new hotspot is a one-line change in `scripts/ui/framework/ui_cursors.gd`.

Milestone 20 step 6 (UI_DESIGN 32.7): the set is Torchlit Stone, drawn by `tools/theme/stone_painter.gd`
(`paint_cursors`, run by every theme build through `skin_painter.gd`'s `paint_all`), plus two frames with their kind's
hotspot (`UiCursors.FRAMES`): `attack_kill.png` (the KILL hover's glowing sword) and `arrow_pressed.png` (the arrow
1 px down and right while a mouse button is held). Hand-made cursors replace these PNGs and are kept by building with
`-- --no-paint`.
