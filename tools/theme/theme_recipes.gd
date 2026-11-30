extends RefCounted
## The theme's recipes (DD UI_DESIGN 9.4, 10; GDD §17.6): the default font (the body token), and every type variation
## of the theme contract with the StyleBoxFlat values it gives (anti-aliasing off, corner radius 0, no shadow, no
## transparent padding), fonts and colours from UiPalette. Used by tools/build_theme.gd only. The flat boxes are the
## layout's source (their content margins) and the fallback of any item without a texture; the Kelp & Coral skin
## (tools/theme/kelp_painter.gd, phase C1) lays textures over them by name ([method apply_skin]) with the 9-slice,
## stretch and expand tables below.
##
## Phase C1 (GDD §17.6, §15.1; docs/build/status/c1_theme.md): the Kelp & Coral skin replaces DD's Torchlit Stone. The
## fonts are Doto (weight 900: titles, headings, roster tile names, cooldown digits) and Handjet (body; micro at weight
## 600), vector fonts drawn at the screen's physical resolution (the project's font oversampling), through one
## FontVariation per type token whose line spacing keeps DD's line boxes, so every DD layout keeps its rows. About 50
## variations of DD's dropped screens are gone (party, guild, market, colosseum, stealth, graveyard, the daily and
## online badges...); BE's are added: the chips of every meaning colour (and their GDD names: GateChip, HuntChip,
## DispositionChip, LevelChip, LockedChip...), the boss cards with their four boss-colour selections, the roster
## tiles and their locked and empty states, the bars of Energy and corruption, the objective tracker's rows, the
## screen backdrop and its vignette, the hunt labels and blocks, the trade rows. Parts in a hunt's colour are drawn
## white and tinted by the code with the hunted BossDef.color (UiPalette.hunt), as DD's condition chips are.
##
## Variations a skin keeps are listed in docs/build/status/c1_theme.md with their intended use. A few additions beyond
## UI_DESIGN 10 are marked "(added)": they keep layout constants (separations) and highlight states out of the scenes,
## so scenes never need theme overrides. Toast kinds keep one neutral frame; the kind's colour is a theme colour
## ([code]stripe[/code]) the toast draws over its left edge.

## The font files of GDD §17.6 by key: Doto (variable: ROND, wght) and Handjet (variable: ELGR, ELSH, wght).
const FONT_FILES := {
	&"doto": "res://assets/fonts/doto_variable.ttf",
	&"handjet": "res://assets/fonts/handjet_variable.ttf",
}
## The type tokens (GDD §17.6, DD UI_DESIGN 9.4): [font key, size, weight, ascent, descent, letter spacing]. The
## ascent and descent are the line box the token's FontVariation keeps through its spacing (DD's boxes: body 11 + 4 =
## 15 px, micro 9 + 2 = 11, heading 16 + 6 = 22, title 30 + 10 = 40), so every DD row, button and bar keeps its
## height; 0 keeps the font's own. Sizes are whole canvas pixels: GDD §17.6's body 10.5 and micro 8.5 are drawn at 11
## and 9 (Godot's font sizes are integers). Micro text takes 1 px of letter spacing (theme-dark.css .micro: .5px at the
## mockups' ×2, so a physical pixel there; a canvas pixel here, the smallest step), without which Handjet's capitals
## touch. DD's micro_bold_2x (the world's callout words IMMUNE, WARDED, BLOCKED and the banners' band line) is a
## display callout: Doto 900 at twice micro's size, in DD's 21-px line (docs/build/status/c1_theme.md).
const TYPE_TOKENS := {
	&"body": [&"handjet", 11, 400, 11, 4, 0],
	&"micro": [&"handjet", 9, 600, 9, 2, 1],
	&"micro_bold": [&"handjet", 9, 700, 9, 2, 1],
	&"micro_bold_2x": [&"doto", 18, 900, 17, 4, 0],
	&"heading": [&"doto", 13, 900, 16, 6, 0],
	&"title": [&"doto", 30, 900, 30, 10, 0],
	&"display": [&"doto", 40, 900, 0, 0, 0],
	&"tile": [&"doto", 11, 900, 0, 0, 0],
	&"cooldown": [&"doto", 16, 900, 0, 0, 0],
}
## The outline_size that draws a 1-px outline (a radius of half the size, at the physical resolution) for each token.
## Every token is a vector font now, so every token takes 2.
const OUTLINE_1PX := {
	&"body": 2, &"micro": 2, &"micro_bold": 2, &"micro_bold_2x": 2, &"heading": 2, &"title": 2, &"display": 2,
	&"tile": 2, &"cooldown": 2,
}

## WindowPanel's content margin: the frame (1-px hairline, 1-px bevel) and 3 px of the panel inside it, as DD's 5-px
## carved frame had, so the title and tab bars and the window content keep DD's places.
const WINDOW_FRAME := 5
## WindowBody's margins: with the frame's 5 px, the window content keeps its place and size (DD SK14).
const WINDOW_BODY := 5

## Where a skin puts its stylebox textures: [code]styles/<Variation>/<item>.png[/code].
const SKIN_STYLES_DIR := "res://ui/skin/styles/"
## Where a skin puts its icons: [code]icons/<Variation>/<item>.png[/code] (the check boxes, the paperdoll
## silhouettes...).
const SKIN_ICONS_DIR := "res://ui/skin/icons/"

## The bosses of GDD §12.1 by their palette key, for the per-boss variations (BossCard<Boss>, CorruptionBar<Boss>).
const BOSSES := {
	&"Morvath": UiPalette.BOSS_MORVATH, &"Glacius": UiPalette.BOSS_GLACIUS, &"Pyraxis": UiPalette.BOSS_PYRAXIS,
	&"Gleaming": UiPalette.BOSS_GLEAMING,
}

## The 9-slice margins of the Kelp & Coral parts (kelp_painter.gd draws them to these sizes).
## A glowing frame: the 4-px rounded hairline, the bevel and the 12-px reach of the inner glow, around a 64-px tile of
## the speckled panel texture.
const FRAME_SLICE := Vector4i(12, 12, 12, 12)
## A selected card: the frame plus its 1-px outer ring and 12-px outer glow (13 px drawn outside the rect).
const SELECTED_SLICE := Vector4i(25, 25, 25, 25)
## A textured button or a plain frame: the 4-px rounded hairline and the bevel around the panel tile.
const BUTTON_SLICE := Vector4i(4, 4, 4, 4)
## A flat filled part with 4-px corners (the primary and danger buttons, focus rings of buttons).
const FILLED_SLICE := Vector4i(4, 4, 4, 4)
## An inset (2-px corners, the hairline and the inset bevel), a 2-px ring.
const INSET_SLICE := Vector4i(3, 3, 3, 3)
## A chip or a 1-px ring with 2-px corners, a bar's trough.
const CHIP_SLICE := Vector4i(2, 2, 2, 2)
## A bar's fill: its light top line and dark bottom line.
const FILL_SLICE := Vector4i(1, 1, 1, 1)
## A tab: open at the bottom.
const TAB_SLICE := Vector4i(4, 4, 4, 2)
## The scrollbars' grabbers, vertical and horizontal.
const GRABBER_V_SLICE := Vector4i(2, 4, 2, 4)
const GRABBER_H_SLICE := Vector4i(4, 2, 4, 2)

## The 9-slice texture margins (left, top, right, bottom) by variation. A variation that is not listed is drawn whole.
const NINE_SLICE := {
	&"WindowPanel": FRAME_SLICE, &"DialogPanel": FRAME_SLICE, &"DialogPanelDanger": FRAME_SLICE,
	&"PromptPanel": FRAME_SLICE, &"QuantityPanel": FRAME_SLICE, &"CardPanel": FRAME_SLICE, &"TipPanel": FRAME_SLICE,
	&"TipComparePanel": FRAME_SLICE, &"TooltipPanel": FRAME_SLICE, &"MenuPanel": FRAME_SLICE,
	&"PopupMenu": FRAME_SLICE, &"TargetCard": FRAME_SLICE, &"ToastPanel": BUTTON_SLICE,
	&"BossCard": FRAME_SLICE, &"BossCardMorvath": SELECTED_SLICE, &"BossCardGlacius": SELECTED_SLICE,
	&"BossCardPyraxis": SELECTED_SLICE, &"BossCardGleaming": SELECTED_SLICE, &"BossCardRandom": SELECTED_SLICE,
	&"RosterTile": FRAME_SLICE, &"RosterTileLocked": FRAME_SLICE, &"RosterTileEmpty": FRAME_SLICE,
	&"Button": BUTTON_SLICE, &"ActionButton": BUTTON_SLICE, &"MainMenuButton": BUTTON_SLICE,
	&"CommandButton": BUTTON_SLICE, &"OptionButton": BUTTON_SLICE, &"PixelOptionButton": BUTTON_SLICE,
	&"PrimaryButton": FILLED_SLICE, &"DangerButton": FILLED_SLICE, &"HoldButton": FILLED_SLICE,
	&"StepperButton": INSET_SLICE, &"IconButtonSmall": INSET_SLICE, &"FeatureChip": INSET_SLICE,
	&"WindowCloseButton": INSET_SLICE, &"HotbarWaitButton": INSET_SLICE,
	&"InsetPanel": INSET_SLICE, &"MinimapFrame": INSET_SLICE, &"CastPanel": INSET_SLICE, &"HintChip": INSET_SLICE,
	&"LineEdit": INSET_SLICE, &"PixelLineEdit": INSET_SLICE, &"PixelLineEditError": INSET_SLICE,
	&"QuantityField": INSET_SLICE,
	&"ItemSlot": INSET_SLICE, &"EquipSlot": INSET_SLICE, &"HotbarSlot": INSET_SLICE, &"HotbarSlotEmpty": CHIP_SLICE,
	&"HotbarSlotActive": INSET_SLICE, &"HotbarSlotValid": INSET_SLICE, &"HotbarSlotInvalid": INSET_SLICE,
	&"WindowTabs": TAB_SLICE, &"WindowTabsFocused": TAB_SLICE, &"SettingsTabs": TAB_SLICE, &"TabBar": TAB_SLICE,
	&"HpBar": CHIP_SLICE, &"HpBarLow": CHIP_SLICE, &"MpBar": CHIP_SLICE, &"XpBar": CHIP_SLICE,
	&"EnergyBar": CHIP_SLICE, &"MiniHpBar": CHIP_SLICE, &"CorruptionBar": CHIP_SLICE,
	&"CorruptionBarMorvath": CHIP_SLICE, &"CorruptionBarGlacius": CHIP_SLICE, &"CorruptionBarPyraxis": CHIP_SLICE,
	&"CorruptionBarGleaming": CHIP_SLICE,
	&"VScrollBar": GRABBER_V_SLICE, &"ListScrollBar": GRABBER_V_SLICE, &"HScrollBar": GRABBER_H_SLICE,
	&"ListScrollBarH": GRABBER_H_SLICE,
	&"KeyCap": CHIP_SLICE, &"KeyCapAccent": CHIP_SLICE, &"KeyCapDim": CHIP_SLICE, &"KeyCapOnAccent": CHIP_SLICE,
	&"BadgeNew": CHIP_SLICE, &"BadgeRandom": CHIP_SLICE, &"BadgeSummoned": CHIP_SLICE, &"CountBadge": CHIP_SLICE,
	&"DangerBadge": CHIP_SLICE, &"BossBadge": CHIP_SLICE, &"ConditionChip": CHIP_SLICE, &"ThreatChip": CHIP_SLICE,
	&"ThreatChipMuted": CHIP_SLICE, &"LethalChip": CHIP_SLICE, &"LethalChipCrit": CHIP_SLICE,
	&"QualityPip": CHIP_SLICE, &"LevelBadge": CHIP_SLICE, &"LevelBadgeTrivial": CHIP_SLICE,
	&"LevelBadgeEasy": CHIP_SLICE, &"LevelBadgeHard": CHIP_SLICE, &"LevelBadgeDeadly": CHIP_SLICE,
	&"LevelBadgeUnknown": CHIP_SLICE, &"Chip": CHIP_SLICE, &"ChipDim": CHIP_SLICE, &"ChipAccent": CHIP_SLICE,
	&"ChipDanger": CHIP_SLICE, &"ChipWarn": CHIP_SLICE, &"ChipPassive": CHIP_SLICE, &"ChipGood": CHIP_SLICE,
	&"ChipCold": CHIP_SLICE, &"ChipGold": CHIP_SLICE, &"ChipHunt": CHIP_SLICE,
	&"SidebarPanel": Vector4i(3, 0, 0, 0), &"TrackerRow": Vector4i(2, 0, 0, 0), &"TrackerRowHunt": Vector4i(2, 0, 0, 0),
}
## Item overrides of [constant NINE_SLICE] ("Variation/item"): the bars' fills, the selected cards' frames, the
## focus rings and the hairline rings of 4-px buttons and cards drawn over a 2-px-corner variation.
const NINE_SLICE_ITEMS := {
	&"HpBar/fill": FILL_SLICE, &"HpBarLow/fill": FILL_SLICE, &"MpBar/fill": FILL_SLICE, &"XpBar/fill": FILL_SLICE,
	&"EnergyBar/fill": FILL_SLICE, &"MiniHpBar/fill": FILL_SLICE, &"CorruptionBar/fill": FILL_SLICE,
	&"CorruptionBarMorvath/fill": FILL_SLICE, &"CorruptionBarGlacius/fill": FILL_SLICE,
	&"CorruptionBarPyraxis/fill": FILL_SLICE, &"CorruptionBarGleaming/fill": FILL_SLICE,
	&"BossCard/pressed": SELECTED_SLICE, &"BossCard/hover_pressed": SELECTED_SLICE,
	&"RosterTile/pressed": SELECTED_SLICE, &"RosterTile/hover_pressed": SELECTED_SLICE,
	&"BossCard/focus": FILLED_SLICE, &"RosterTile/focus": FILLED_SLICE,
	&"ItemSlot/normal": CHIP_SLICE, &"ItemSlot/disabled": CHIP_SLICE,
	&"EquipSlot/normal": CHIP_SLICE, &"EquipSlot/disabled": CHIP_SLICE,
	&"HotbarSlot/normal": CHIP_SLICE, &"HotbarSlot/hover": CHIP_SLICE, &"HotbarSlot/pressed": CHIP_SLICE,
	&"HotbarSlot/disabled": CHIP_SLICE, &"HotbarSlot/queued": CHIP_SLICE,
	&"Button/focus": FILLED_SLICE, &"ActionButton/focus": FILLED_SLICE, &"MainMenuButton/focus": FILLED_SLICE,
	&"CommandButton/focus": FILLED_SLICE, &"OptionButton/focus": FILLED_SLICE,
	&"PixelOptionButton/focus": FILLED_SLICE,
	&"LineEdit/focus": INSET_SLICE, &"PixelLineEdit/focus": INSET_SLICE, &"PixelLineEditError/focus": INSET_SLICE,
	&"QuantityField/focus": INSET_SLICE,
}
## [code]StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH[/code]: the edges and centre scale to the box (flat art).
const STRETCH := StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
## [code]StyleBoxTexture.AXIS_STRETCH_MODE_TILE[/code]: the edges and centre repeat at 1:1 (the speckled panel texture),
## so a textured part never smears.
const TILE := StyleBoxTexture.AXIS_STRETCH_MODE_TILE
## The stretch modes (horizontal, vertical) of the skinned items that tile: {variation: {item: Vector2i(h, v)}}, the item
## [code]&"*"[/code] standing for every item of the variation. Anything not listed stretches. Every part filled with
## the speckled panel texture tiles both ways.
const STRETCH_MODES := {
	&"WindowPanel": {&"*": Vector2i(TILE, TILE)}, &"DialogPanel": {&"*": Vector2i(TILE, TILE)},
	&"DialogPanelDanger": {&"*": Vector2i(TILE, TILE)}, &"PromptPanel": {&"*": Vector2i(TILE, TILE)},
	&"QuantityPanel": {&"*": Vector2i(TILE, TILE)}, &"CardPanel": {&"*": Vector2i(TILE, TILE)},
	&"TipPanel": {&"*": Vector2i(TILE, TILE)}, &"TipComparePanel": {&"*": Vector2i(TILE, TILE)},
	&"TooltipPanel": {&"*": Vector2i(TILE, TILE)}, &"MenuPanel": {&"*": Vector2i(TILE, TILE)},
	&"PopupMenu": {&"panel": Vector2i(TILE, TILE)}, &"TargetCard": {&"*": Vector2i(TILE, TILE)},
	&"ToastPanel": {&"*": Vector2i(TILE, TILE)}, &"SidebarPanel": {&"*": Vector2i(TILE, TILE)},
	&"StageBackdrop": {&"*": Vector2i(TILE, TILE)},
	&"BossCard": {&"normal": Vector2i(TILE, TILE), &"hover": Vector2i(TILE, TILE), &"pressed": Vector2i(TILE, TILE),
			&"hover_pressed": Vector2i(TILE, TILE), &"disabled": Vector2i(TILE, TILE)},
	&"BossCardMorvath": {&"*": Vector2i(TILE, TILE)}, &"BossCardGlacius": {&"*": Vector2i(TILE, TILE)},
	&"BossCardPyraxis": {&"*": Vector2i(TILE, TILE)}, &"BossCardGleaming": {&"*": Vector2i(TILE, TILE)},
	&"BossCardRandom": {&"*": Vector2i(TILE, TILE)},
	&"RosterTile": {&"normal": Vector2i(TILE, TILE), &"hover": Vector2i(TILE, TILE),
			&"pressed": Vector2i(TILE, TILE), &"hover_pressed": Vector2i(TILE, TILE),
			&"disabled": Vector2i(TILE, TILE)},
	&"RosterTileLocked": {&"*": Vector2i(TILE, TILE)}, &"RosterTileEmpty": {&"*": Vector2i(TILE, TILE)},
	&"Button": {&"*": Vector2i(TILE, TILE)}, &"ActionButton": {&"*": Vector2i(TILE, TILE)},
	&"MainMenuButton": {&"*": Vector2i(TILE, TILE)}, &"CommandButton": {&"*": Vector2i(TILE, TILE)},
	&"OptionButton": {&"*": Vector2i(TILE, TILE)}, &"PixelOptionButton": {&"*": Vector2i(TILE, TILE)},
	&"StepperButton": {&"*": Vector2i(TILE, TILE)}, &"IconButtonSmall": {&"*": Vector2i(TILE, TILE)},
	&"FeatureChip": {&"*": Vector2i(TILE, TILE)},
	&"WindowTabs": {&"tab_selected": Vector2i(TILE, TILE)}, &"WindowTabsFocused": {&"tab_selected": Vector2i(TILE, TILE)},
	&"SettingsTabs": {&"tab_selected": Vector2i(TILE, TILE)}, &"TabBar": {&"tab_selected": Vector2i(TILE, TILE)},
}
## Focus rings and flat parts never tile: these items of a tiled variation stretch.
const STRETCHED_ITEMS := [&"focus"]
## Expand margins (left, top, right, bottom) of skinned items ("Variation/item"): art drawn outside the control's rect
## without moving its layout. A selected card's 1-px outer ring and 12-px outer glow stand 13 px beyond it.
const EXPAND_MARGINS := {
	&"BossCard/pressed": Vector4i(13, 13, 13, 13), &"BossCard/hover_pressed": Vector4i(13, 13, 13, 13),
	&"BossCardMorvath/pressed": Vector4i(13, 13, 13, 13), &"BossCardMorvath/hover_pressed": Vector4i(13, 13, 13, 13),
	&"BossCardGlacius/pressed": Vector4i(13, 13, 13, 13), &"BossCardGlacius/hover_pressed": Vector4i(13, 13, 13, 13),
	&"BossCardPyraxis/pressed": Vector4i(13, 13, 13, 13), &"BossCardPyraxis/hover_pressed": Vector4i(13, 13, 13, 13),
	&"BossCardGleaming/pressed": Vector4i(13, 13, 13, 13),
	&"BossCardGleaming/hover_pressed": Vector4i(13, 13, 13, 13),
	&"BossCardRandom/pressed": Vector4i(13, 13, 13, 13), &"BossCardRandom/hover_pressed": Vector4i(13, 13, 13, 13),
	&"RosterTile/pressed": Vector4i(13, 13, 13, 13), &"RosterTile/hover_pressed": Vector4i(13, 13, 13, 13),
}
## The status badges DD's code still shows (UI_DESIGN 9.1, 10.5): variation -> their colour. In Kelp & Coral a badge is
## a chip: a 1-px border and micro text in the colour over its 16 % tint (theme-dark.css .chip).
const BADGES := {
	&"BadgeNew": UiPalette.SUCCESS,
	&"BadgeRandom": UiPalette.INFO,
	&"BadgeSummoned": UiPalette.TIP_SKILL,
	&"CountBadge": UiPalette.ACCENT,
	&"DangerBadge": UiPalette.DANGER,
	# (added) UI_DESIGN 34.1: the BOSS chip of an In-view row, a DangerBadge sibling.
	&"BossBadge": UiPalette.DANGER,
}
## (added) The level badges of UI_DESIGN 34.1 (DECISIONS LV6): variation -> the gap's colour, drawn as micro text in it
## with a 1-px border in the same colour; [code]LevelBadge[/code] is the even tone (within 3 levels) and
## [code]LevelBadgeUnknown[/code] the "Lv ??" chip with its skull.
const LEVEL_BADGES := {
	&"LevelBadge": UiPalette.GAP_EVEN, &"LevelBadgeTrivial": UiPalette.GAP_TRIVIAL, &"LevelBadgeEasy": UiPalette.GAP_EASY,
	&"LevelBadgeHard": UiPalette.GAP_HARD, &"LevelBadgeDeadly": UiPalette.GAP_DEADLY,
	&"LevelBadgeUnknown": UiPalette.GAP_DEADLY,
}
## (added) UI_DESIGN 34.2: the micro labels in the gap's colours, by Enums.GapTone order (Trivial to Deadly).
const GAP_LABELS := {
	&"GapLabelTrivial": UiPalette.GAP_TRIVIAL, &"GapLabelEasy": UiPalette.GAP_EASY, &"GapLabelEven": UiPalette.GAP_EVEN,
	&"GapLabelHard": UiPalette.GAP_HARD, &"GapLabelDeadly": UiPalette.GAP_DEADLY,
}
## (added) UI_DESIGN 34.3, 34.4: the descent dialog's title (heading) and the banner's first line (micro bold 2x) in the
## gap's colours, by Enums.GapTone order (Trivial to Deadly).
const GAP_HEADINGS := {
	&"GapHeadingTrivial": UiPalette.GAP_TRIVIAL, &"GapHeadingEasy": UiPalette.GAP_EASY, &"GapHeadingEven": UiPalette.GAP_EVEN,
	&"GapHeadingHard": UiPalette.GAP_HARD, &"GapHeadingDeadly": UiPalette.GAP_DEADLY,
}
const GAP_BANNERS := {
	&"GapBannerTrivial": UiPalette.GAP_TRIVIAL, &"GapBannerEasy": UiPalette.GAP_EASY, &"GapBannerEven": UiPalette.GAP_EVEN,
	&"GapBannerHard": UiPalette.GAP_HARD, &"GapBannerDeadly": UiPalette.GAP_DEADLY,
}
## (added, phase C1; theme-dark.css .chip) The chips of BE: variation -> [colour, tinted fill]. The text and the 1-px
## border are the colour; a tinted chip lays the colour at UiPalette.CHIP_TINT under them. ChipHunt is white, tinted by
## the code with the hunt's colour (UiPalette.hunt; the boss tracker's gate chip, the cards' tags, the Intel badge).
const CHIPS := {
	&"Chip": [UiPalette.TEXT, false],
	&"ChipDim": [UiPalette.TEXT_DIM, false],
	&"ChipAccent": [UiPalette.ACCENT, false],
	&"ChipDanger": [UiPalette.DANGER, true],
	&"ChipWarn": [UiPalette.WARN, false],
	&"ChipPassive": [UiPalette.DISP_PASSIVE, false],
	&"ChipGood": [UiPalette.NOURISHED, false],
	&"ChipCold": [UiPalette.CHILLED, false],
	&"ChipGold": [UiPalette.GOLD, false],
	&"ChipHunt": [Color.WHITE, false],
}
## (added, phase C1) The GDD's names for BE's chips and parts, as variations of the parts above (type variation
## chains: they draw as their base): name -> base.
const ALIASES := {
	&"GateChip": &"ChipHunt", &"HuntChip": &"ChipHunt", &"IntelBadge": &"ChipHunt", &"TagChip": &"Chip",
	&"DispositionChip": &"ChipHunt", &"DispositionChipHostile": &"ChipDanger",
	&"DispositionChipPassive": &"ChipPassive", &"DispositionChipFlee": &"ChipGood", &"LevelChip": &"ChipAccent",
	&"LockedChip": &"ChipDim", &"TurnChip": &"Chip", &"ReadyChip": &"ChipGood", &"MatchupChip": &"ChipDanger",
	&"SecondaryButton": &"ActionButton", &"CharacterCard": &"RosterTile", &"BannerPanel": &"FloorBannerPanel",
	&"DetailPanel": &"CardPanel", &"HuntBlock": &"CardPanel", &"ModalPanel": &"DialogPanel",
	&"QuestRow": &"ListRowCompact", &"ManaBar": &"MpBar", &"TipSection": &"SectionHeader",
	&"KeyHintLabel": &"MicroDimLabel", &"LoreLabel": &"DimLabel",
}
## Icons the code reads that the placeholder theme may lack (a skin delivers them): by variation, the item names, a
## name ending in "*" matching a prefix. Any other icon file must name an icon the theme already has, or the build
## reports it ([method apply_skin]).
const SKIN_ICONS := {
	&"EquipSlot": [&"silhouette_*"],
	&"CooldownSweep": [&"progress"],
	&"HpBar": [&"stripes"], &"HpBarLow": [&"stripes"], &"MiniHpBar": [&"stripes"],
	&"WindowCloseButton": [&"icon"],
}

const _NONE := Color(0, 0, 0, 0)

## The theme being built.
var theme := Theme.new()

var _fonts := {}
var _glyphs: Dictionary
var _skin: Dictionary


## [param glyphs]: UiGlyphs name -> Texture2D; [param skin]: texture key (&"stripes", &"sweep") -> Texture2D (a missing
## key falls back to a flat recipe).
func _init(glyphs: Dictionary = {}, skin: Dictionary = {}) -> void:
	_glyphs = glyphs
	_skin = skin


## Builds and returns the theme.
func build() -> Theme:
	var body: Array = TYPE_TOKENS[&"body"]
	theme.default_font = token_font(&"body")
	theme.default_font_size = int(body[1])
	_base_types()
	_panels()
	_buttons()
	_rows()
	_slots()
	_bars()
	_labels()
	_chips_and_badges()
	_tooltips_and_menus()
	_fields()
	_layout_helpers()
	_hunt()
	_aliases()
	return theme


## Puts the skin over the recipes: every [code]<styles_dir>/<Variation>/<item>.png[/code] becomes that stylebox, a
## StyleBoxTexture with the 9-slice margins of [constant NINE_SLICE] and the content margins of the recipe it replaces
## (so text and icons never move), and every [code]<icons_dir>/<Variation>/<item>.png[/code] becomes that icon.
## [param loader] is [code]func(path: String) -> Texture2D[/code]. Returns [code]{"used": PackedStringArray,
## "unknown": PackedStringArray}[/code]: the files applied, and the files that name a variation the theme does not
## have, or an item the variation does not have (a typo in either: "hovered" for "hover", "Fill" for "fill"), which
## would otherwise become a dead stylebox or icon nothing reads. Names are case-sensitive. A stylebox must replace one of
## the recipe's (every state the code or Godot draws has one); an icon must replace one of the theme's or be one of
## [constant SKIN_ICONS].
func apply_skin(styles_dir: String, icons_dir: String, loader: Callable) -> Dictionary:
	var used := PackedStringArray()
	var unknown := PackedStringArray()
	var types := theme.get_type_list()
	for entry: Array in _skin_files(styles_dir):
		var type: StringName = entry[0]
		var item: StringName = entry[1]
		if not types.has(type) or not theme.has_stylebox(item, type):
			unknown.append(entry[2])
			continue
		var texture: Texture2D = loader.call(entry[2])
		if texture == null:
			continue
		var like: StyleBox = theme.get_stylebox(item, type) if theme.has_stylebox(item, type) else null
		var box := skin_box(texture, nine_slice_for(type, item), like, stretch_for(type, item))
		var expand := expand_for(type, item)
		box.expand_margin_left = expand.x
		box.expand_margin_top = expand.y
		box.expand_margin_right = expand.z
		box.expand_margin_bottom = expand.w
		theme.set_stylebox(item, type, box)
		used.append(entry[2])
	for entry: Array in _skin_files(icons_dir):
		var type: StringName = entry[0]
		var item: StringName = entry[1]
		if not types.has(type) or not (theme.has_icon(item, type) or is_skin_icon(type, item)):
			unknown.append(entry[2])
			continue
		var texture: Texture2D = loader.call(entry[2])
		if texture != null:
			theme.set_icon(entry[1], type, texture)
			used.append(entry[2])
	return {"used": used, "unknown": unknown}


## Whether [param item] of [param type] is an icon the code reads that only a skin delivers ([constant SKIN_ICONS]).
static func is_skin_icon(type: StringName, item: StringName) -> bool:
	for listed: StringName in SKIN_ICONS.get(type, []):
		var pattern := String(listed)
		if pattern.ends_with("*"):
			if String(item).begins_with(pattern.trim_suffix("*")):
				return true
		elif listed == item:
			return true
	return false


## The 9-slice margins of [param item] of [param type] (zero for art drawn whole).
static func nine_slice_for(type: StringName, item: StringName) -> Vector4i:
	var key := StringName("%s/%s" % [type, item])
	if NINE_SLICE_ITEMS.has(key):
		return NINE_SLICE_ITEMS[key]
	return NINE_SLICE.get(type, Vector4i.ZERO)


## The stretch modes (horizontal, vertical) of [param item] of [param type] ([constant STRETCH_MODES]; stretch both
## ways when not listed, and always for the focus rings of [constant STRETCHED_ITEMS]).
static func stretch_for(type: StringName, item: StringName) -> Vector2i:
	if STRETCHED_ITEMS.has(item):
		return Vector2i(STRETCH, STRETCH)
	var modes: Dictionary = STRETCH_MODES.get(type, {})
	if modes.has(item):
		return modes[item]
	return modes.get(&"*", Vector2i(STRETCH, STRETCH))


## The expand margins of [param item] of [param type] ([constant EXPAND_MARGINS]; none when not listed).
static func expand_for(type: StringName, item: StringName) -> Vector4i:
	return EXPAND_MARGINS.get(StringName("%s/%s" % [type, item]), Vector4i.ZERO)


## A StyleBoxTexture of [param texture] with the 9-slice [param margins] and the axis [param stretch] modes
## (horizontal, vertical: [constant STRETCH] or [constant TILE]), taking its content margins from the recipe box
## [param like] (zero without one), so a skinned control keeps the layout of the recipe.
static func skin_box(texture: Texture2D, margins: Vector4i, like: StyleBox,
		stretch: Vector2i = Vector2i(STRETCH, STRETCH)) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.texture_margin_left = margins.x
	box.texture_margin_top = margins.y
	box.texture_margin_right = margins.z
	box.texture_margin_bottom = margins.w
	box.axis_stretch_horizontal = stretch.x as StyleBoxTexture.AxisStretchMode
	box.axis_stretch_vertical = stretch.y as StyleBoxTexture.AxisStretchMode
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, like.get_margin(side) if like != null else 0.0)
	return box


## Every [code]<dir>/<Variation>/<item>.png[/code] as [code][variation, item, path][/code], sorted (an empty list
## when the folder does not exist).
static func _skin_files(directory: String) -> Array[Array]:
	var out: Array[Array] = []
	if not DirAccess.dir_exists_absolute(directory):
		return out
	var folders := DirAccess.get_directories_at(directory)
	folders.sort()
	for folder: String in folders:
		var folder_path := directory.path_join(folder)
		var files := DirAccess.get_files_at(folder_path)
		files.sort()
		for file: String in files:
			if file.get_extension().to_lower() == "png":
				out.append([StringName(folder), StringName(file.get_basename()), folder_path.path_join(file)])
	return out


# --- Recipe helpers ------------------------------------------------------------------------------------------------


## A StyleBoxFlat: [param bg] fill, [param border_color] borders of [param widths] (left, top, right, bottom) and
## content margins [param content] (left, top, right, bottom).
static func flat(bg: Color, border_color: Color = _NONE, widths: Vector4i = Vector4i.ZERO,
		content: Vector4i = Vector4i.ZERO, draw_center: bool = true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.draw_center = draw_center and bg.a > 0.0
	box.border_color = border_color
	box.border_width_left = widths.x
	box.border_width_top = widths.y
	box.border_width_right = widths.z
	box.border_width_bottom = widths.w
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	box.anti_aliasing = false
	box.shadow_size = 0
	return box


## A frame without fill: [param width] px of [param border_color] on every side.
static func ring(border_color: Color, width: int = 1, content: Vector4i = Vector4i.ZERO) -> StyleBoxFlat:
	return flat(_NONE, border_color, Vector4i(width, width, width, width), content, false)


## An empty stylebox with content margins.
static func empty(content: Vector4i = Vector4i.ZERO) -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	return box


## A 1-px horizontal line (separators).
static func line(line_color: Color, thickness: int = 1) -> StyleBoxLine:
	var box := StyleBoxLine.new()
	box.color = line_color
	box.thickness = thickness
	box.vertical = false
	box.grow_begin = 0.0
	box.grow_end = 0.0
	return box


## A separator's 1-px inner rule (line_2) in the middle of the 7-px separator (content 0/1/0/2, as DD's).
static func separator_line() -> StyleBoxLine:
	var box := line(UiPalette.LINE_2)
	box.content_margin_top = 1
	box.content_margin_bottom = 2
	return box


## Four equal values.
static func all4(value: int) -> Vector4i:
	return Vector4i(value, value, value, value)


## The font of the type token [param token]: one shared FontVariation of its file (GDD §17.6: Doto at weight 900,
## Handjet at 400 for the body and 600 for micro), with the OpenType weight of [constant TYPE_TOKENS] and the line
## spacing that keeps the token's line box (an embedded resource of the theme, with a stable id so a rebuild writes the
## same file).
func token_font(token: StringName) -> Font:
	if not _fonts.has(token):
		var spec: Array = TYPE_TOKENS[token]
		var file := load(FONT_FILES[spec[0]]) as Font
		var font_size := int(spec[1])
		var variation := FontVariation.new()
		variation.base_font = file
		variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): int(spec[2])}
		if int(spec[3]) > 0:
			variation.spacing_top = int(spec[3]) - roundi(file.get_ascent(font_size))
			variation.spacing_bottom = int(spec[4]) - roundi(file.get_descent(font_size))
		variation.spacing_glyph = int(spec[5])
		variation.resource_scene_unique_id = "font_%s" % token
		_fonts[token] = variation
	return _fonts[token]


## Gives [param type] the font of [param token] under [param item] / [param size_item].
func _font(type: StringName, token: StringName, item: StringName = &"font",
		size_item: StringName = &"font_size") -> void:
	var spec: Array = TYPE_TOKENS[token]
	theme.set_font(item, type, token_font(token))
	theme.set_font_size(size_item, type, int(spec[1]))


func _variation(type: StringName, base: StringName) -> void:
	if base != &"":
		theme.set_type_variation(type, base)


func _styles(type: StringName, boxes: Dictionary) -> void:
	for item: StringName in boxes:
		theme.set_stylebox(item, type, boxes[item])


func _colors(type: StringName, colors: Dictionary) -> void:
	for item: StringName in colors:
		theme.set_color(item, type, colors[item])


func _constants(type: StringName, values: Dictionary) -> void:
	for item: StringName in values:
		theme.set_constant(item, type, int(values[item]))


func _icon(type: StringName, item: StringName, glyph: StringName) -> void:
	var texture: Texture2D = _glyphs.get(glyph)
	if texture != null:
		theme.set_icon(item, type, texture)


## The font and icon colours of a Button-like type: [param normal] text, [param hover] when hovered,
## [param disabled] when disabled.
static func button_colors(normal: Color, disabled: Color = UiPalette.TEXT_DIM, hover: Color = Color(0, 0, 0, 0),
		pressed: Color = Color(0, 0, 0, 0)) -> Dictionary:
	var hovered := normal if hover.a == 0.0 else hover
	var held := normal if pressed.a == 0.0 else pressed
	return {
		&"font_color": normal, &"font_hover_color": hovered, &"font_pressed_color": held,
		&"font_hover_pressed_color": held, &"font_focus_color": normal, &"font_disabled_color": disabled,
		&"font_outline_color": UiPalette.BORDER_LO, &"icon_normal_color": normal, &"icon_hover_color": hovered,
		&"icon_pressed_color": held, &"icon_hover_pressed_color": held, &"icon_focus_color": normal,
		&"icon_disabled_color": disabled,
	}


## The six states of a framed button (the recipes under the speckled skin): the content margins are the layout's.
static func framed_states(content: Vector4i) -> Dictionary:
	var pressed := flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(1), content)
	return {
		&"normal": flat(UiPalette.PANEL, UiPalette.LINE, all4(1), content),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), content),
		&"pressed": pressed,
		&"hover_pressed": pressed,
		&"disabled": flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), content),
		&"focus": ring(UiPalette.ACCENT, 1, content),
	}


## The states of a filled button (PrimaryButton, DangerButton, HoldButton) with its own border colour. Their focus
## ring is the title colour (a coral ring would vanish on the coral fill).
static func filled_states(fill: Color, hover: Color, pressed: Color, edge: Color, content: Vector4i) -> Dictionary:
	var held := flat(pressed, edge, all4(1), content)
	return {
		&"normal": flat(fill, edge, all4(1), content),
		&"hover": flat(hover, edge, all4(1), content),
		&"pressed": held,
		&"hover_pressed": held,
		&"disabled": flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), content),
		&"focus": ring(UiPalette.TITLE, 1, content),
	}


## The five states of a card (a boss card, a roster tile) in [param selected]'s colour, with [param content] margins.
static func card_states(content: Vector4i, selected: Color) -> Dictionary:
	var chosen := flat(UiPalette.PANEL, selected, all4(1), content)
	return {
		&"normal": flat(UiPalette.PANEL, UiPalette.LINE, all4(1), content),
		&"hover": flat(UiPalette.PANEL, UiPalette.TEXT_DIM, all4(1), content),
		&"pressed": chosen,
		&"hover_pressed": chosen,
		&"disabled": flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), content),
		&"focus": ring(UiPalette.ACCENT, 1, content),
	}


# --- Base types: every control without a variation already looks right --------------------------------------------


func _base_types() -> void:
	_styles(&"Label", {&"normal": empty(), &"focus": empty()})
	_font(&"Label", &"body")
	_colors(&"Label", {&"font_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO,
			&"font_shadow_color": _NONE})
	_constants(&"Label", {&"line_spacing": 0, &"outline_size": 0})
	_styles(&"Button", framed_states(Vector4i(8, 3, 8, 3)))
	_font(&"Button", &"body")
	_colors(&"Button", button_colors(UiPalette.TEXT))
	_constants(&"Button", {&"h_separation": 4, &"outline_size": 0})
	_styles(&"Panel", {&"panel": flat(UiPalette.PANEL)})
	_styles(&"PanelContainer", {&"panel": empty()})
	_styles(&"RichTextLabel", {&"normal": empty(), &"focus": empty()})
	_font(&"RichTextLabel", &"body", &"normal_font", &"normal_font_size")
	_font(&"RichTextLabel", &"body", &"bold_font", &"bold_font_size")
	_colors(&"RichTextLabel", {&"default_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO,
			&"font_shadow_color": _NONE, &"selection_color": UiPalette.ACCENT_BG})
	_constants(&"RichTextLabel", {&"line_separation": 0, &"outline_size": 0})
	_styles(&"ProgressBar", {
		&"background": flat(UiPalette.TRACK, UiPalette.LINE_2, all4(1), all4(1)),
		&"fill": flat(UiPalette.ACCENT),
	})
	_font(&"ProgressBar", &"micro")
	_colors(&"ProgressBar", {&"font_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO})
	_styles(&"HSeparator", {&"separator": separator_line()})
	_constants(&"HSeparator", {&"separation": 7})
	var vertical := line(UiPalette.LINE_2)
	vertical.vertical = true
	_styles(&"VSeparator", {&"separator": vertical})
	_constants(&"VSeparator", {&"separation": 7})
	_scrollbar(&"VScrollBar", true)
	_scrollbar(&"HScrollBar", false)
	_styles(&"ScrollContainer", {&"panel": empty(), &"focus": empty()})
	_styles(&"TooltipPanel", {&"panel": flat(UiPalette.TIP_BG, UiPalette.LINE, all4(1), Vector4i(8, 6, 8, 6))})
	_font(&"TooltipLabel", &"body")
	_colors(&"TooltipLabel", {&"font_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO,
			&"font_shadow_color": _NONE})
	_popup_menu()


func _scrollbar(type: StringName, vertical: bool) -> void:
	var track := Vector4i(3, 0, 3, 0) if vertical else Vector4i(0, 3, 0, 3)
	var grab := _grabber_margins(vertical)
	_styles(type, {
		&"scroll": flat(UiPalette.INSET, _NONE, Vector4i.ZERO, track),
		&"scroll_focus": flat(UiPalette.INSET, _NONE, Vector4i.ZERO, track),
		&"grabber": flat(UiPalette.LINE, _NONE, Vector4i.ZERO, grab),
		&"grabber_highlight": flat(UiPalette.BORDER_HI, _NONE, Vector4i.ZERO, grab),
		&"grabber_pressed": flat(UiPalette.ACCENT, _NONE, Vector4i.ZERO, grab),
	})


# The grabber states of a bar whose grabber PixelScroll draws: empty boxes of the grabber's minimum size (6×16).
func _hidden_grabber(type: StringName, vertical: bool) -> void:
	var grab := _grabber_margins(vertical)
	_styles(type, {&"grabber": empty(grab), &"grabber_highlight": empty(grab), &"grabber_pressed": empty(grab)})


# A grabber's content margins: its minimum size is 6 across and 16 along the bar (UI_DESIGN 9.7).
func _grabber_margins(vertical: bool) -> Vector4i:
	return Vector4i(3, 8, 3, 8) if vertical else Vector4i(8, 3, 8, 3)


func _popup_menu() -> void:
	_styles(&"PopupMenu", {
		&"panel": flat(UiPalette.MENU_BG, UiPalette.LINE, all4(1), all4(2)),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, Vector4i(2, 0, 0, 0)),
		&"separator": line(UiPalette.LINE_2),
		&"labeled_separator_left": line(UiPalette.LINE_2),
		&"labeled_separator_right": line(UiPalette.LINE_2),
	})
	_font(&"PopupMenu", &"body")
	_font(&"PopupMenu", &"micro_bold", &"font_separator", &"font_separator_size")
	_colors(&"PopupMenu", {&"font_color": UiPalette.TEXT, &"font_hover_color": UiPalette.TEXT,
			&"font_disabled_color": UiPalette.TEXT_DIM, &"font_accelerator_color": UiPalette.TEXT_DIM,
			&"font_separator_color": UiPalette.ACCENT, &"font_outline_color": UiPalette.BORDER_LO})
	_constants(&"PopupMenu", {&"v_separation": 2, &"item_start_padding": 8, &"item_end_padding": 8,
			&"h_separation": 4, &"outline_size": 0})
	_icon(&"PopupMenu", &"submenu", &"tri_right")
	_icon(&"PopupMenu", &"submenu_mirrored", &"tri_left")
	_icon(&"PopupMenu", &"checked", &"checkbox_on")
	_icon(&"PopupMenu", &"unchecked", &"checkbox_off")
	_icon(&"PopupMenu", &"checked_disabled", &"checkbox_on_disabled")
	_icon(&"PopupMenu", &"unchecked_disabled", &"checkbox_off_disabled")
	_icon(&"PopupMenu", &"radio_checked", &"radio_on")
	_icon(&"PopupMenu", &"radio_unchecked", &"radio_off")
	_icon(&"PopupMenu", &"radio_checked_disabled", &"radio_on_disabled")
	_icon(&"PopupMenu", &"radio_unchecked_disabled", &"radio_off_disabled")


# --- Panels and frames ---------------------------------------------------------------------------------------------


func _panels() -> void:
	_panel(&"SidebarPanel", flat(UiPalette.PANEL, UiPalette.LINE, Vector4i(2, 0, 0, 0)))
	# The content margin clears the frame and 3 px of panel (as DD's 5-px carved frame); WindowBody gives 5 more.
	_panel(&"WindowPanel", flat(UiPalette.PANEL, UiPalette.LINE, all4(1), all4(WINDOW_FRAME)))
	# The title and tab bars lie on the panel: a 1-px rule under them (theme-dark.css .win-tabs), lit when focused.
	_panel(&"WindowTitleBar", flat(_NONE, UiPalette.LINE, Vector4i(0, 0, 0, 1), Vector4i(6, 1, 4, 4), false))
	_panel(&"WindowTitleBarFocused", flat(_NONE, UiPalette.BORDER_HI, Vector4i(0, 0, 0, 1), Vector4i(6, 1, 4, 4),
			false))
	_tabs(&"WindowTabs", UiPalette.ACCENT_2)
	_tabs(&"WindowTabsFocused", UiPalette.ACCENT_2)
	_tabs(&"SettingsTabs", UiPalette.ACCENT_2)
	_tabs(&"TabBar", UiPalette.ACCENT_2, false)
	_variation(&"WindowBody", &"MarginContainer")
	_constants(&"WindowBody", {&"margin_left": WINDOW_BODY, &"margin_top": WINDOW_BODY, &"margin_right": WINDOW_BODY,
			&"margin_bottom": WINDOW_BODY})
	_label(&"WindowTitleLabel", &"micro_bold", UiPalette.TEXT_DIM)
	_label(&"WindowTitleLabelFocused", &"micro_bold", UiPalette.ACCENT_2)
	_variation(&"WindowCloseButton", &"Button")
	_styles(&"WindowCloseButton", {
		&"normal": empty(all4(2)),
		&"hover": flat(_NONE, UiPalette.DANGER, all4(1), all4(2), false),
		&"pressed": flat(Color(UiPalette.DANGER, UiPalette.CHIP_TINT), UiPalette.DANGER, all4(1), all4(2)),
		&"hover_pressed": flat(Color(UiPalette.DANGER, UiPalette.CHIP_TINT), UiPalette.DANGER, all4(1), all4(2)),
		&"disabled": empty(all4(2)),
		&"focus": empty(all4(2)),
	})
	_colors(&"WindowCloseButton", button_colors(UiPalette.TEXT_DIM, UiPalette.LINE, UiPalette.DANGER,
			UiPalette.DANGER))
	_icon(&"WindowCloseButton", &"icon", &"cross")
	_panel(&"InsetPanel", flat(UiPalette.INSET, UiPalette.LINE_2, all4(1), Vector4i(4, 3, 4, 3)))
	_panel(&"CardPanel", flat(UiPalette.PANEL, UiPalette.LINE, all4(1), Vector4i(8, 6, 8, 6)))
	_label(&"CardTitle", &"micro_bold", UiPalette.TEXT_DIM)
	# Section heads are coral (GDD §17.6: "THE HUNT", "RECOMMENDED", a tooltip's "PROPERTIES"), with no rule under them;
	# the 2-px bottom margin keeps DD's layout.
	_label(&"SectionHeader", &"micro_bold", UiPalette.ACCENT)
	_styles(&"SectionHeader", {&"normal": empty(Vector4i(0, 0, 0, 2))})
	_panel(&"DialogPanel", flat(UiPalette.PANEL, UiPalette.LINE, all4(1), Vector4i(12, 10, 12, 10)))
	_panel(&"DialogPanelDanger", flat(UiPalette.PANEL, UiPalette.DANGER, all4(1), Vector4i(12, 10, 12, 10)))
	_panel(&"PromptPanel", flat(UiPalette.PANEL, UiPalette.LINE, all4(1), Vector4i(12, 10, 12, 10)))
	_panel(&"QuantityPanel", flat(UiPalette.PANEL, UiPalette.LINE, all4(1), Vector4i(12, 10, 12, 10)))
	_variation(&"ModalScrim", &"Panel")
	_styles(&"ModalScrim", {&"panel": flat(UiPalette.SCRIM)})
	_variation(&"ModalScrimDark", &"Panel")
	_styles(&"ModalScrimDark", {&"panel": flat(UiPalette.SCRIM_DARK)})
	_variation(&"ModalScrimClear", &"Panel")
	_styles(&"ModalScrimClear", {&"panel": empty()})
	_panel(&"CastPanel", flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), Vector4i(4, 2, 4, 2)))
	_panel(&"TargetCard", flat(UiPalette.TIP_BG, UiPalette.LINE, all4(1), Vector4i(8, 6, 8, 6)))
	_panel(&"FloorBannerPanel", flat(UiPalette.HINT_BG, UiPalette.LINE, Vector4i(0, 1, 0, 1), Vector4i(12, 6, 12, 6)))
	_panel(&"MinimapFrame", flat(UiPalette.STAGE, UiPalette.LINE, all4(1), all4(1)))
	_variation(&"LogPanel", &"RichTextLabel")
	_styles(&"LogPanel", {&"normal": empty(), &"focus": empty()})
	_font(&"LogPanel", &"body", &"normal_font", &"normal_font_size")
	_colors(&"LogPanel", {&"default_color": UiPalette.TEXT})
	_constants(&"LogPanel", {&"line_separation": 0})
	# (added, phase C1; GDD §17.6 "Screen background") the menus' backdrop: the stage texture, tiled, and over it a soft
	# dark vignette (two layers, so the vignette stretches while the texture tiles).
	_panel(&"StageBackdrop", flat(UiPalette.STAGE))
	_variation(&"StageVignette", &"Panel")
	_styles(&"StageVignette", {&"panel": empty()})


func _panel(type: StringName, box: StyleBox) -> void:
	_variation(type, &"PanelContainer")
	theme.set_stylebox(&"panel", type, box)


## A tab bar type, its selected tab's text in [param selected_text] (GDD §17.6: the active tab in mint).
func _tabs(type: StringName, selected_text: Color, as_variation: bool = true) -> void:
	if as_variation:
		_variation(type, &"TabBar")
	# theme-dark.css .tab: micro text (upper case from the strings), 4 + 11 + 5 px: the 20-px tab of DD.
	var content := Vector4i(8, 4, 8, 5)
	_styles(type, {
		&"tab_selected": flat(UiPalette.PANEL, UiPalette.LINE, Vector4i(1, 1, 1, 0), content),
		&"tab_unselected": flat(UiPalette.INSET, UiPalette.LINE_2, Vector4i(1, 1, 1, 0), content),
		&"tab_hovered": flat(UiPalette.PANEL_HOVER, UiPalette.LINE, Vector4i(1, 1, 1, 0), content),
		&"tab_disabled": flat(UiPalette.INSET, UiPalette.LINE_2, Vector4i(1, 1, 1, 0), content),
		&"tab_focus": flat(_NONE, UiPalette.ACCENT, Vector4i(1, 1, 1, 0), content, false),
		&"button_pressed": flat(UiPalette.INSET),
		&"button_highlight": flat(UiPalette.PANEL_HOVER),
	})
	_font(type, &"micro")
	_colors(type, {&"font_selected_color": selected_text, &"font_hovered_color": UiPalette.TEXT,
			&"font_unselected_color": UiPalette.TEXT_DIM, &"font_disabled_color": UiPalette.LINE,
			&"font_outline_color": UiPalette.BORDER_LO, &"icon_selected_color": UiPalette.TEXT,
			&"icon_hovered_color": UiPalette.TEXT, &"icon_unselected_color": UiPalette.TEXT_DIM,
			&"icon_disabled_color": UiPalette.LINE})
	_constants(type, {&"h_separation": 4, &"outline_size": 0})
	# Scroll arrows of a bar too narrow for its tabs (the windows keep clip_tabs off, so they rarely show).
	_icon(type, &"increment", &"tri_right")
	_icon(type, &"increment_highlight", &"tri_right")
	_icon(type, &"decrement", &"tri_left")
	_icon(type, &"decrement_highlight", &"tri_left")


# --- Buttons and cards ---------------------------------------------------------------------------------------------


func _buttons() -> void:
	_button(&"MainMenuButton", framed_states(Vector4i(40, 7, 8, 7)), &"heading", button_colors(UiPalette.TEXT))
	_button(&"ActionButton", framed_states(Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.TEXT))
	# The primary button is filled coral with on_accent text (GDD §17.6); its key cap follows (KeyCapOnAccent).
	_button(&"PrimaryButton", filled_states(UiPalette.PRIMARY_BG, UiPalette.PRIMARY_HOVER, UiPalette.PRIMARY_PRESSED,
			UiPalette.ACCENT, Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.ON_ACCENT, UiPalette.TEXT_DIM))
	_constants(&"PrimaryButton", {&"key_cap_on_accent": 1})
	_button(&"DangerButton", filled_states(UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED,
			UiPalette.DANGER, Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.DANGER_TEXT))
	_button(&"HoldButton", filled_states(UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED,
			UiPalette.DANGER, Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.DANGER_TEXT))
	theme.set_stylebox(&"hold_fill", &"HoldButton", flat(UiPalette.HOLD_FILL))
	_button(&"CommandButton", framed_states(all4(2)), &"body", button_colors(UiPalette.TEXT))
	_font(&"CommandButton", &"micro", &"key_font", &"key_font_size")
	_colors(&"CommandButton", {&"key_color": UiPalette.TEXT_DIM})
	_button(&"StepperButton", framed_states(Vector4i.ZERO), &"body", button_colors(UiPalette.TEXT))
	_icon(&"StepperButton", &"minus", &"minus")
	_icon(&"StepperButton", &"plus", &"plus")
	_button(&"IconButtonSmall", framed_states(Vector4i.ZERO), &"body", button_colors(UiPalette.TEXT))
	_icon(&"IconButtonSmall", &"plus", &"plus")
	_icon(&"IconButtonSmall", &"dice", &"dice")
	_icon(&"IconButtonSmall", &"minus", &"minus")
	var chip := Vector4i(4, 3, 8, 3)
	var feature := framed_states(chip)
	feature[&"normal"] = flat(UiPalette.CHIP_BG, UiPalette.LINE, all4(1), chip)
	feature[&"disabled"] = flat(UiPalette.CHIP_BG, UiPalette.LINE_2, all4(1), chip)
	feature[&"focus"] = empty(chip)
	_button(&"FeatureChip", feature, &"body", button_colors(UiPalette.TEXT, UiPalette.TEXT_DIM))
	# (added, phase C1; GDD §16 S9, §17.6 BossCard) the boss cards: a glowing frame, a dim-mint edge on hover, and the
	# selection in the boss's colour with an outer ring and glow (BossCard<Boss>; the base and BossCardRandom in the
	# accent). The content margins leave the card's art and text to the screen (phase C5).
	var card := Vector4i(8, 8, 8, 8)
	_button(&"BossCard", card_states(card, UiPalette.ACCENT), &"heading", button_colors(UiPalette.TITLE))
	for boss: StringName in BOSSES:
		_boss_card(StringName("BossCard%s" % boss), card, BOSSES[boss])
	_boss_card(&"BossCardRandom", card, UiPalette.ACCENT)
	# (added, phase C1; GDD §2 review change 5, §16 S9) the Character Selection roster's tiles: selected in the accent;
	# a locked tile (its hunter a silhouette, a LOCKED chip) has a dimmer frame and dim text; an empty "???" slot is
	# never selected.
	var tile := Vector4i(6, 6, 6, 6)
	_button(&"RosterTile", card_states(tile, UiPalette.ACCENT), &"tile", button_colors(UiPalette.TITLE))
	_variation(&"RosterTileLocked", &"RosterTile")
	_styles(&"RosterTileLocked", {&"normal": flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), tile),
			&"disabled": flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), tile)})
	_colors(&"RosterTileLocked", button_colors(UiPalette.TEXT_DIM, UiPalette.TEXT_DIM, UiPalette.TEXT))
	_variation(&"RosterTileEmpty", &"RosterTile")
	var vacant := flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), tile)
	_styles(&"RosterTileEmpty", {&"normal": vacant, &"hover": vacant, &"pressed": vacant, &"hover_pressed": vacant,
			&"disabled": vacant})
	_colors(&"RosterTileEmpty", button_colors(UiPalette.LINE, UiPalette.LINE))


func _boss_card(type: StringName, content: Vector4i, selected: Color) -> void:
	_variation(type, &"BossCard")
	var chosen := flat(UiPalette.PANEL, selected, all4(1), content)
	_styles(type, {&"pressed": chosen, &"hover_pressed": chosen})


func _button(type: StringName, boxes: Dictionary, token: StringName, colors: Dictionary) -> void:
	_variation(type, &"Button")
	_styles(type, boxes)
	_font(type, token)
	_colors(type, colors)
	_constants(type, {&"h_separation": 4, &"outline_size": 0})


# --- Rows ----------------------------------------------------------------------------------------------------------


func _rows() -> void:
	_row(&"ListRow", Vector4i(4, 0, 4, 0))
	_row(&"ListRowCompact", Vector4i(6, 3, 6, 3))
	_row(&"ListRowCapture", Vector4i(6, 3, 6, 3))
	theme.set_stylebox(&"normal", &"ListRowCapture", ring(UiPalette.ACCENT, 1, Vector4i(6, 3, 6, 3)))
	theme.set_stylebox(&"hover", &"ListRowCapture", flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, all4(1),
			Vector4i(6, 3, 6, 3)))
	for aimed: bool in [false, true]:
		var type := &"InViewRowAimed" if aimed else &"InViewRow"
		var rest: StyleBox = empty()
		if aimed:
			rest = flat(UiPalette.ACCENT_BG)
		_button(type, {
			&"normal": rest,
			&"hover": flat(UiPalette.ACCENT_BG if aimed else UiPalette.PANEL_HOVER),
			&"pressed": flat(UiPalette.ACCENT_BG),
			&"hover_pressed": flat(UiPalette.ACCENT_BG),
			&"disabled": rest,
			&"focus": empty(),
		}, &"body", button_colors(UiPalette.TEXT))
	_button(&"BodyThumb", {
		&"normal": flat(UiPalette.INSET, UiPalette.LINE_2, all4(1), all4(2)),
		&"hover": flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(1), all4(2)),
		&"pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(2), all4(2)),
		&"hover_pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(2), all4(2)),
		&"disabled": flat(UiPalette.INSET, UiPalette.LINE_2, all4(1), all4(2)),
		&"focus": ring(UiPalette.ACCENT, 1, all4(2)),
	}, &"body", button_colors(UiPalette.TEXT))
	var menu := Vector4i(8, 2, 8, 2)
	var highlight := flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, Vector4i(2, 0, 0, 0), menu)
	_button(&"MenuRow", {
		&"normal": empty(menu), &"hover": highlight, &"pressed": highlight, &"hover_pressed": highlight,
		&"disabled": empty(menu), &"focus": empty(menu),
	}, &"body", button_colors(UiPalette.TEXT))
	# (added) the keyboard-highlighted row of a context menu: the hover look without the pointer.
	_button(&"MenuRowSelected", {
		&"normal": highlight, &"hover": highlight, &"pressed": highlight, &"hover_pressed": highlight,
		&"disabled": empty(menu), &"focus": empty(menu),
	}, &"body", button_colors(UiPalette.TEXT))
	theme.set_type_variation(&"MenuRowSelected", &"MenuRow")
	# (added, phase C1; GDD §17.6 TradeRow, §15.4 the Trade tab) a trade list's row: a line_2 rule under each, the chosen
	# one in the accent with a 2-px accent bar.
	var trade := Vector4i(4, 0, 4, 1)
	var divider := flat(_NONE, UiPalette.LINE_2, Vector4i(0, 0, 0, 1), trade)
	var chosen := flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, Vector4i(2, 0, 0, 1), Vector4i(2, 0, 4, 1))
	_button(&"TradeRow", {
		&"normal": divider,
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.LINE_2, Vector4i(0, 0, 0, 1), trade),
		&"pressed": chosen, &"hover_pressed": chosen,
		&"disabled": divider,
		&"focus": empty(trade),
	}, &"body", button_colors(UiPalette.TEXT))


func _row(type: StringName, content: Vector4i) -> void:
	var selected := flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, Vector4i(2, 0, 0, 0), content)
	_button(type, {
		&"normal": empty(content),
		&"hover": flat(UiPalette.PANEL_HOVER, _NONE, Vector4i.ZERO, content),
		&"pressed": selected,
		&"hover_pressed": selected,
		&"disabled": empty(content),
		&"focus": ring(UiPalette.ACCENT, 1, content),
	}, &"body", button_colors(UiPalette.TEXT))


# --- Slots ---------------------------------------------------------------------------------------------------------


func _slots() -> void:
	for type: StringName in [&"ItemSlot", &"EquipSlot"]:
		_variation(type, &"Button")
		_styles(type, {
			&"empty": flat(UiPalette.INSET, UiPalette.LINE_2, all4(1)),
			&"normal": ring(Color.WHITE, 1),
			# GDD §17.6: the hovered slot is coral.
			&"hover": ring(UiPalette.ACCENT, 2),
			&"pressed": ring(UiPalette.ACCENT, 2),
			&"disabled": ring(UiPalette.LINE_2, 1),
			&"focus": ring(UiPalette.ACCENT, 2),
			&"drop_valid": flat(UiPalette.DROP_VALID_BG, UiPalette.SUCCESS, all4(2)),
			&"drop_invalid": flat(UiPalette.DROP_INVALID_BG, UiPalette.DANGER, all4(2)),
		})
		_colors(type, _slot_colors())
		_font(type, &"micro", &"chip_font", &"chip_font_size")
		# SlotView reads its chip and caption fonts directly (has_theme_font is true for any name once the theme has
		# a default font), so every slot variation defines both.
		_font(type, &"micro", &"caption_font", &"caption_font_size")
		_font(type, &"body")
	theme.set_stylebox(&"blocked", &"EquipSlot", flat(UiPalette.PANEL, UiPalette.LINE, all4(1)))
	_colors(&"EquipSlot", {&"caption_color": UiPalette.LINE})
	# A slot draws its well (empty) itself, then the icon, then these frames on top: they carry no fill, so they never
	# hide the icon.
	var hotbar := {
		&"normal": ring(UiPalette.LINE_2, 1),
		&"hover": ring(UiPalette.BORDER_HI, 1),
		&"pressed": ring(UiPalette.BORDER_HI, 1),
		&"disabled": ring(UiPalette.LINE_2, 1),
		&"empty": flat(UiPalette.INSET, UiPalette.LINE_2, all4(1)),
		&"active": ring(UiPalette.ACCENT, 2),
		&"queued": ring(UiPalette.ACCENT, 1),
		&"focus": ring(UiPalette.ACCENT, 2),
		&"drop_valid": flat(UiPalette.DROP_VALID_BG, UiPalette.SUCCESS, all4(2)),
		&"drop_invalid": flat(UiPalette.DROP_INVALID_BG, UiPalette.DANGER, all4(2)),
	}
	_variation(&"HotbarSlot", &"Button")
	_styles(&"HotbarSlot", hotbar)
	_colors(&"HotbarSlot", _slot_colors())
	_font(&"HotbarSlot", &"micro", &"chip_font", &"chip_font_size")
	_font(&"HotbarSlot", &"micro", &"key_font", &"key_font_size")
	_font(&"HotbarSlot", &"micro", &"caption_font", &"caption_font_size")
	# GDD §17.6: the cooldown digits are Doto 900 at 16, in the accent (theme-dark.css .slot .cdn).
	_font(&"HotbarSlot", &"cooldown", &"cooldown_font", &"cooldown_font_size")
	_constants(&"HotbarSlot", {&"cooldown_outline_size": OUTLINE_1PX[&"cooldown"]})
	_font(&"HotbarSlot", &"micro", &"cost_font", &"cost_font_size")
	_font(&"HotbarSlot", &"body")
	var states := {&"HotbarSlotEmpty": &"empty", &"HotbarSlotActive": &"active", &"HotbarSlotValid": &"drop_valid",
			&"HotbarSlotInvalid": &"drop_invalid"}
	# The state variations only change the rest frame; every other style comes from HotbarSlot through the variation
	# chain, so a skin's HotbarSlot textures reach them too.
	for type: StringName in states:
		theme.set_type_variation(type, &"HotbarSlot")
		var rest: StyleBox = hotbar[states[type]]
		if states[type] == &"empty":
			rest = ring(UiPalette.LINE_2, 1)
		theme.set_stylebox(&"normal", type, rest)
		_colors(type, _slot_colors())
	# The Wait slot is a plain Button (it draws no well of its own): its states are filled.
	var wait_well := flat(UiPalette.INSET, UiPalette.LINE_2, all4(1))
	_button(&"HotbarWaitButton", {
		&"normal": wait_well, &"hover": flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(1)),
		&"pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(1)),
		&"hover_pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(1)), &"disabled": wait_well,
		&"focus": ring(UiPalette.ACCENT, 2),
	}, &"micro_bold", button_colors(UiPalette.TEXT, UiPalette.TEXT_DIM, UiPalette.TITLE, UiPalette.TITLE))
	_variation(&"CooldownSweep", &"TextureProgressBar")
	_colors(&"CooldownSweep", {&"tint": UiPalette.VEIL})
	var sweep: Texture2D = _skin.get(&"sweep")
	if sweep != null:
		theme.set_icon(&"progress", &"CooldownSweep", sweep)


## The overlay colours every slot type shares (UI_DESIGN 3.5, 10.4; theme-dark.css .slot).
static func _slot_colors() -> Dictionary:
	return {
		&"letter_chip": UiPalette.KEY_CHIP, &"key_chip": UiPalette.KEY_CHIP, &"key_color": UiPalette.TEXT_DIM,
		&"count_color": UiPalette.TEXT, &"new_dot": UiPalette.ACCENT, &"veil": UiPalette.VEIL,
		&"mana_veil": UiPalette.MANA_VEIL, &"cost_color": UiPalette.MANA, &"cost_bad": UiPalette.DANGER,
		&"cooldown_color": UiPalette.ACCENT, &"blocked_tick": UiPalette.DANGER, &"lock_color": UiPalette.TEXT_DIM,
		&"ping_color": Color.WHITE, &"caption_color": UiPalette.LINE, &"font_outline_color": UiPalette.BORDER_LO,
	}


# --- Bars ----------------------------------------------------------------------------------------------------------


func _bars() -> void:
	_bar(&"HpBar", UiPalette.HP, UiPalette.LINE_2, &"body")
	_bar(&"HpBarLow", UiPalette.HP, UiPalette.DANGER, &"body")
	_bar(&"MpBar", UiPalette.MANA, UiPalette.LINE_2, &"body")
	_bar(&"XpBar", UiPalette.XP, UiPalette.LINE_2, &"micro")
	_bar(&"MiniHpBar", UiPalette.HP, UiPalette.BORDER_LO, &"micro")
	theme.set_stylebox(&"background", &"MiniHpBar", flat(UiPalette.BAR_BACK, UiPalette.BORDER_LO, all4(1), all4(1)))
	# (added, phase C1; GDD §15.2 H8) the Energy bar (the Warden's and the Ranger's pool; Mana keeps MpBar, alias ManaBar).
	_bar(&"EnergyBar", UiPalette.ENERGY, UiPalette.LINE_2, &"body")
	for type: StringName in [&"HpBar", &"HpBarLow", &"MiniHpBar"]:
		_colors(type, {&"ghost": UiPalette.HP_GHOST, &"threat": UiPalette.HP_THREAT, &"gain": UiPalette.HEAL})
	_colors(&"MpBar", {&"cost": UiPalette.MANA_COST, &"ghost": UiPalette.MANA_COST, &"gain": UiPalette.MANA_PIP})
	_colors(&"EnergyBar", {&"cost": UiPalette.TITLE, &"ghost": UiPalette.TITLE, &"gain": UiPalette.WARN})
	_colors(&"XpBar", {&"ghost": Color.WHITE, &"gain": UiPalette.XP})
	# (added, phase C1; GDD §15.2 H1, §17.6 CorruptionBar) the corruption bar: the turns spent in the hunt's colour at
	# 42 % over the trough (theme-dark.css .bar.corr), one variation per boss; six ticks at the stages' ends and the
	# danger notches at 75 % and 90 % are drawn by the HUD in these colours.
	_corruption_bar(&"CorruptionBar", UiPalette.BOSS_MORVATH)
	for boss: StringName in BOSSES:
		_corruption_bar(StringName("CorruptionBar%s" % boss), BOSSES[boss])
	var stripes: Texture2D = _skin.get(&"stripes")
	if stripes != null:
		for type: StringName in [&"HpBar", &"HpBarLow", &"MiniHpBar"]:
			theme.set_icon(&"stripes", type, stripes)
	_variation(&"RegenStrip", &"Control")
	# The regeneration strip under the pool bar: lit in the accent over the trough (theme-dark.css .sb-regen).
	_styles(&"RegenStrip", {&"lit": flat(UiPalette.ACCENT), &"unlit": flat(UiPalette.TRACK)})
	_colors(&"RegenStrip", {&"lit": UiPalette.ACCENT, &"unlit": UiPalette.TRACK})
	_variation(&"ListScrollBar", &"VScrollBar")
	_scrollbar(&"ListScrollBar", true)
	_variation(&"ListScrollBarH", &"HScrollBar")
	_scrollbar(&"ListScrollBarH", false)
	# (added, wave 5) The bars of a PixelScroll: the ListScrollBar look, but Godot's own grabber draws nothing (it keeps
	# the grabber's minimum size, so the geometry and the hit area stay Godot's). PixelScroll.snap_grabber draws the
	# ListScrollBar grabber itself with its ends on whole canvas pixels (UI_DESIGN 2.1): a skin draws ListScrollBar.
	_variation(&"PixelScrollBar", &"ListScrollBar")
	_hidden_grabber(&"PixelScrollBar", true)
	_variation(&"PixelScrollBarH", &"ListScrollBarH")
	_hidden_grabber(&"PixelScrollBarH", false)
	_variation(&"PixelScroll", &"ScrollContainer")
	_styles(&"PixelScroll", {&"panel": empty(), &"focus": empty()})


func _bar(type: StringName, fill: Color, frame: Color, token: StringName) -> void:
	_variation(type, &"ProgressBar")
	_styles(type, {&"background": flat(UiPalette.TRACK, frame, all4(1), all4(1)), &"fill": flat(fill)})
	_font(type, token)
	_colors(type, {&"font_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO,
			&"alert": UiPalette.DANGER, &"low": UiPalette.DANGER, &"flash": Color.WHITE})
	_constants(type, {&"outline_size": OUTLINE_1PX[token]})


func _corruption_bar(type: StringName, hunt: Color) -> void:
	_bar(type, corruption_fill(hunt), UiPalette.LINE_2, &"micro")
	_colors(type, {&"ghost": Color(hunt, 0.7), &"cost": Color(hunt, 0.7), &"gain": hunt, &"tick": Color(1, 1, 1, 0.22),
			&"notch": UiPalette.DANGER, &"warn": UiPalette.WARN, &"hunt": hunt})
	_constants(type, {&"ticks": 6})


## The corruption bar's fill for the hunt colour [param hunt]: the colour at 42 % over the trough, opaque.
static func corruption_fill(hunt: Color) -> Color:
	return UiPalette.TRACK.lerp(Color(hunt, 1.0), 0.42)


# --- Text ----------------------------------------------------------------------------------------------------------


func _labels() -> void:
	var body := {&"BodyLabel": UiPalette.TEXT, &"MutedLabel": UiPalette.TEXT_MUTED, &"DimLabel": UiPalette.TEXT_DIM,
			&"AccentLabel": UiPalette.ACCENT, &"SuccessLabel": UiPalette.SUCCESS, &"WarningLabel": UiPalette.WARNING,
			&"DangerLabel": UiPalette.DANGER, &"GoldLabel": UiPalette.GOLD, &"XpLabel": UiPalette.XP,
			# (added, phase C1) the pools' and the dispositions' words (GDD §15.1, §15.4's Inspect lines).
			&"HpLabel": UiPalette.HP, &"EnergyLabel": UiPalette.ENERGY, &"ManaLabel": UiPalette.MANA,
			&"DispositionHostileLabel": UiPalette.DISP_HOSTILE, &"DispositionPassiveLabel": UiPalette.DISP_PASSIVE,
			&"DispositionFleeLabel": UiPalette.DISP_FLEE}
	for type: StringName in body:
		_label(type, &"body", body[type])
	# GDD §17.6: micro text is Handjet 600, in text_dim (theme-dark.css .micro); upper case comes from the strings.
	_label(&"MicroLabel", &"micro", UiPalette.TEXT_DIM)
	# (added, milestone 22 step 4) UI_DESIGN 34.1, 34.7: an item's requirement, met (dim) or unmet (danger).
	_label(&"RequirementMetLabel", &"micro", UiPalette.TEXT_DIM)
	_label(&"RequirementUnmetLabel", &"micro", UiPalette.DANGER)
	_label(&"MicroDimLabel", &"micro", UiPalette.TEXT_DIM)  # (added) UI_DESIGN 4.1 status lines
	_label(&"MicroBoldLabel", &"micro_bold", UiPalette.TEXT)
	_label(&"MicroBold2xLabel", &"micro_bold_2x", UiPalette.TEXT)
	# GDD §17.6: headings Doto 900 at 13 in the title colour; titles and the display in mint (theme R's .display).
	_label(&"HeadingLabel", &"heading", UiPalette.TITLE)
	_label(&"TitleLabel", &"title", UiPalette.ACCENT_2)
	_label(&"DisplayLabel", &"display", UiPalette.ACCENT_2)
	# (added, phase C1) roster tile names (Doto 900 at 11) and loose cooldown digits (Doto 900 at 16, coral).
	_label(&"TileNameLabel", &"tile", UiPalette.TITLE)
	_label(&"CooldownLabel", &"cooldown", UiPalette.ACCENT)
	_label(&"MicroAccentLabel", &"micro", UiPalette.ACCENT)  # (added) UI_DESIGN 29.2: a card's bonus line
	_label(&"MicroSuccessLabel", &"micro", UiPalette.SUCCESS)
	_label(&"MicroDangerLabel", &"micro", UiPalette.DANGER)
	_label(&"MicroWarningLabel", &"micro", UiPalette.WARNING)
	_label(&"MicroInfoLabel", &"micro", UiPalette.INFO)
	_label(&"MicroGoldLabel", &"micro", UiPalette.GOLD)
	# (added) UI_DESIGN 34.2: micro text in the level gap's colours.
	for type: StringName in GAP_LABELS:
		_label(type, &"micro", GAP_LABELS[type])
	# (added, milestone 22 step 2) UI_DESIGN 34.3, 34.4: a dialog's title and the banner's band line.
	for type: StringName in GAP_HEADINGS:
		_label(type, &"heading", GAP_HEADINGS[type])
	for type: StringName in GAP_BANNERS:
		_label(type, &"micro_bold_2x", GAP_BANNERS[type])


func _label(type: StringName, token: StringName, font_color: Color) -> void:
	_variation(type, &"Label")
	_font(type, token)
	_colors(type, {&"font_color": font_color, &"font_outline_color": UiPalette.BORDER_LO,
			&"font_shadow_color": _NONE})
	_constants(type, {&"line_spacing": 0, &"outline_size": 0})
	if not theme.has_stylebox(&"normal", type):
		theme.set_stylebox(&"normal", type, empty())


func _chip_label(type: StringName, token: StringName, font_color: Color, box: StyleBox) -> void:
	_label(type, token, font_color)
	theme.set_stylebox(&"normal", type, box)


## A chip's flat recipe: a 1-px [param ink] border over [param fill] with the chip's content margins.
static func chip_box(ink: Color, fill: Color = _NONE, content: Vector4i = Vector4i(4, 0, 4, 2)) -> StyleBoxFlat:
	return flat(fill, ink, all4(1), content, fill.a > 0.0)


func _chips_and_badges() -> void:
	var cap := Vector4i(3, 0, 3, 2)
	# theme-dark.css .key: a line_2 border and text_dim; the accent cap; the dim cap; (added) the cap on a coral fill.
	_chip_label(&"KeyCap", &"micro", UiPalette.TEXT_MUTED, chip_box(UiPalette.LINE, _NONE, cap))
	_chip_label(&"KeyCapAccent", &"micro", UiPalette.ACCENT, chip_box(UiPalette.ACCENT, _NONE, cap))
	_chip_label(&"KeyCapDim", &"micro", UiPalette.TEXT_DIM, chip_box(UiPalette.LINE_2, _NONE, cap))
	_chip_label(&"KeyCapOnAccent", &"micro", UiPalette.ON_ACCENT, chip_box(UiPalette.ON_ACCENT, _NONE, cap))
	var badge := Vector4i(4, 0, 4, 2)
	for type: StringName in BADGES:
		var tone: Color = BADGES[type]
		_chip_label(type, &"micro_bold", tone, chip_box(tone, Color(tone, UiPalette.CHIP_TINT), badge))
	_chip_label(&"ConditionChip", &"micro_bold", Color.WHITE, chip_box(Color.WHITE, _NONE, badge))
	var threat := Vector4i(3, 0, 3, 2)
	_chip_label(&"ThreatChip", &"micro_bold", UiPalette.DANGER,
			chip_box(UiPalette.DANGER, Color(UiPalette.DANGER, UiPalette.CHIP_TINT), threat))
	_chip_label(&"ThreatChipMuted", &"micro_bold", UiPalette.TEXT_DIM, chip_box(UiPalette.LINE, _NONE, threat))
	# (added) UI_DESIGN 34.1: the level badges.
	for type: StringName in LEVEL_BADGES:
		var tone_color: Color = LEVEL_BADGES[type]
		_chip_label(type, &"micro", tone_color, chip_box(tone_color, _NONE, threat))
	# (added, milestone 22 step 4) UI_DESIGN 34.1, 34.7: the quality's numeral in a slot's corner and at the right of an
	# item tooltip's title.
	_chip_label(&"QualityPip", &"micro", UiPalette.TEXT, flat(UiPalette.INSET, UiPalette.LINE, all4(1),
			Vector4i(2, 0, 1, 1)))
	_chip_label(&"LethalChip", &"micro_bold", UiPalette.TITLE, flat(UiPalette.DANGER, _NONE, Vector4i.ZERO, threat))
	_chip_label(&"LethalChipCrit", &"micro_bold", UiPalette.ON_ACCENT, flat(UiPalette.WARNING, _NONE, Vector4i.ZERO,
			threat))
	_panel(&"HintChip", flat(UiPalette.HINT_BG, UiPalette.LINE_2, all4(1), Vector4i(3, 0, 3, 2)))
	_variation(&"EdgeArrow", &"TextureRect")
	_colors(&"EdgeArrow", {&"danger": UiPalette.DANGER, &"warning": UiPalette.WARNING})
	# (added, phase C1; theme-dark.css .chip and its kinds) BE's chips: micro text and a 1-px border in the colour.
	for type: StringName in CHIPS:
		var spec: Array = CHIPS[type]
		var ink: Color = spec[0]
		var fill: Color = Color(ink, UiPalette.CHIP_TINT) if bool(spec[1]) else _NONE
		_chip_label(type, &"micro", ink, chip_box(ink, fill, badge))


# --- Tooltips, menus, toasts ---------------------------------------------------------------------------------------


func _tooltips_and_menus() -> void:
	_panel(&"TipPanel", flat(UiPalette.TIP_BG, UiPalette.LINE, all4(1), Vector4i(8, 6, 8, 6)))
	_panel(&"TipComparePanel", flat(UiPalette.TIP_BG, UiPalette.LINE_2, all4(1), Vector4i(8, 6, 8, 6)))
	_label(&"TipTitle", &"heading", UiPalette.TITLE)
	# (added) a title in a data colour (rarity, element, condition): drawn white and tinted by self_modulate.
	_label(&"TipTitleTinted", &"heading", Color.WHITE)
	_label(&"TipSubtitle", &"micro", UiPalette.TEXT_DIM)
	_variation(&"TipBody", &"RichTextLabel")
	_styles(&"TipBody", {&"normal": empty(), &"focus": empty()})
	_font(&"TipBody", &"body", &"normal_font", &"normal_font_size")
	_font(&"TipBody", &"body", &"bold_font", &"bold_font_size")
	_colors(&"TipBody", {&"default_color": UiPalette.TEXT, &"muted_color": UiPalette.TEXT_MUTED,
			&"dim_color": UiPalette.TEXT_DIM})
	_constants(&"TipBody", {&"line_separation": 0})
	for type: StringName in [&"TipSeparator", &"MenuSeparator"]:
		_variation(type, &"HSeparator")
		_styles(type, {&"separator": separator_line()})
		_constants(type, {&"separation": 7})
	# theme-dark.css .tt-foot: the key hints under a tooltip, coral.
	_label(&"TipFooter", &"micro", UiPalette.ACCENT)
	_panel(&"MenuPanel", flat(UiPalette.MENU_BG, UiPalette.LINE, all4(1), all4(2)))
	_label(&"MenuHint", &"micro", UiPalette.TEXT_DIM)
	# The 2-px top margin puts the micro baseline on the body baseline of the row (UI_DESIGN 4.23).
	theme.set_stylebox(&"normal", &"MenuHint", empty(Vector4i(0, 2, 0, 0)))
	_colors(&"MenuHint", {&"arrow_color": UiPalette.TEXT_DIM})
	var toast := flat(UiPalette.TOAST_BG, UiPalette.LINE, Vector4i(3, 1, 1, 1), Vector4i(10, 3, 8, 3))
	_panel(&"ToastPanel", toast)
	_colors(&"ToastPanel", {&"stripe": UiPalette.INFO})
	# (added, phase C1; GDD §15.3 Toasts) the hunt kind: its stripe in the hunt's colour (Morvath's here; the toast reads
	# UiPalette.hunt for it).
	var kinds := {&"ToastInfo": UiPalette.INFO, &"ToastSuccess": UiPalette.SUCCESS, &"ToastWarning": UiPalette.WARNING,
			&"ToastDanger": UiPalette.DANGER, &"ToastTip": UiPalette.ACCENT, &"ToastHunt": UiPalette.BOSS_MORVATH}
	# The kinds change only the stripe colour; their panel comes from ToastPanel through the variation chain.
	for type: StringName in kinds:
		theme.set_type_variation(type, &"ToastPanel")
		_colors(type, {&"stripe": kinds[type]})


func _fields() -> void:
	var content := Vector4i(5, 3, 5, 3)
	for type: StringName in [&"LineEdit", &"PixelLineEdit", &"PixelLineEditError", &"QuantityField"]:
		if type != &"LineEdit":
			_variation(type, &"LineEdit")
		var error := type == &"PixelLineEditError"
		var edge := UiPalette.DANGER if error else UiPalette.LINE_2
		# A LineEdit draws its focus box over its normal box: an accent ring would hide the error's danger border
		# exactly while the player types, so the error field's focus ring stays danger (the accent caret marks focus).
		_styles(type, {
			&"normal": flat(UiPalette.INSET, edge, all4(1), content),
			&"focus": ring(UiPalette.DANGER if error else UiPalette.ACCENT, 1, content),
			&"read_only": flat(UiPalette.PANEL, UiPalette.LINE_2, all4(1), content),
		})
		_font(type, &"body")
		_colors(type, {&"font_color": UiPalette.TEXT, &"font_selected_color": UiPalette.TEXT,
				&"font_uneditable_color": UiPalette.TEXT_DIM, &"font_placeholder_color": UiPalette.TEXT_DIM,
				&"font_outline_color": UiPalette.BORDER_LO, &"caret_color": UiPalette.ACCENT,
				&"selection_color": UiPalette.ACCENT_BG, &"clear_button_color": UiPalette.TEXT_DIM,
				&"clear_button_color_pressed": UiPalette.ACCENT})
		_constants(type, {&"caret_width": 1, &"minimum_character_width": 2, &"outline_size": 0})
	for type: StringName in [&"CheckBox", &"PixelCheckBox"]:
		if type != &"CheckBox":
			_variation(type, &"CheckBox")
		_styles(type, {&"normal": empty(), &"pressed": empty(), &"hover": empty(), &"hover_pressed": empty(),
				&"disabled": empty(), &"focus": ring(UiPalette.ACCENT, 1)})
		_font(type, &"body")
		var colors := button_colors(UiPalette.TEXT)
		# The skin's check boxes carry their own colours (theme-dark.css .toggle): no tint.
		colors[&"checkbox_checked_color"] = Color.WHITE
		colors[&"checkbox_unchecked_color"] = Color.WHITE
		_colors(type, colors)
		_constants(type, {&"h_separation": 6, &"check_v_offset": 0, &"outline_size": 0})
		_icon(type, &"checked", &"checkbox_on")
		_icon(type, &"unchecked", &"checkbox_off")
		_icon(type, &"checked_disabled", &"checkbox_on_disabled")
		_icon(type, &"unchecked_disabled", &"checkbox_off_disabled")
		_icon(type, &"radio_checked", &"radio_on")
		_icon(type, &"radio_unchecked", &"radio_off")
		_icon(type, &"radio_checked_disabled", &"radio_on_disabled")
		_icon(type, &"radio_unchecked_disabled", &"radio_off_disabled")
	for type: StringName in [&"OptionButton", &"PixelOptionButton"]:
		if type != &"OptionButton":
			_variation(type, &"OptionButton")
		var states := framed_states(Vector4i(8, 3, 16, 3))
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			states[StringName(String(state) + "_mirrored")] = states[state]
		_styles(type, states)
		_font(type, &"body")
		_colors(type, button_colors(UiPalette.TEXT))
		_constants(type, {&"h_separation": 4, &"arrow_margin": 4, &"modulate_arrow": 1, &"outline_size": 0})
		_icon(type, &"arrow", &"tri_down")


# --- (added) Layout helpers ----------------------------------------------------------------------------------------


func _layout_helpers() -> void:
	# Separations the framework's scenes and builders use, so no node needs a theme override.
	_variation(&"StackColumn", &"VBoxContainer")
	_constants(&"StackColumn", {&"separation": 0})
	_variation(&"StackRow", &"HBoxContainer")
	_constants(&"StackRow", {&"separation": 0})
	_variation(&"DialogColumn", &"VBoxContainer")
	_constants(&"DialogColumn", {&"separation": 8})
	_variation(&"ButtonRow", &"HBoxContainer")
	_constants(&"ButtonRow", {&"separation": 8})
	_variation(&"GapRow", &"HBoxContainer")
	_constants(&"GapRow", {&"separation": 4})
	_variation(&"GapColumn", &"VBoxContainer")
	_constants(&"GapColumn", {&"separation": 4})
	_variation(&"Spinner", &"Control")
	_colors(&"Spinner", {&"lit": UiPalette.TEXT_MUTED, &"unlit": UiPalette.LINE})


# --- (added, phase C1) The hunt's parts (GDD §15.2, §15.3, §17.6) ---------------------------------------------------


func _hunt() -> void:
	# The hunt's words in its colour: white, tinted by the code with UiPalette.hunt (a Label's self_modulate).
	_label(&"HuntLabel", &"body", Color.WHITE)
	_label(&"HuntHeadingLabel", &"heading", Color.WHITE)
	_label(&"HuntMicroLabel", &"micro", Color.WHITE)
	# GDD §15.3, §17.6 QuestGlyph: the quest marks ("!" to take, "?" to turn in), gold; dim while a quest runs.
	_label(&"QuestGlyph", &"heading", UiPalette.GOLD)
	_label(&"QuestGlyphDim", &"heading", UiPalette.TEXT_DIM)
	# GDD §15.3 the objective tracker's rows: a fade from the tracker fill to clear, with a 2-px rule at the left; the
	# Hunt row's rule is white, tinted with the hunt's colour (the row's self_modulate, which leaves its labels alone).
	var row := Vector4i(6, 1, 4, 1)
	_panel(&"TrackerRow", flat(UiPalette.TRACKER_BG, UiPalette.LINE, Vector4i(2, 0, 0, 0), row))
	_panel(&"TrackerRowHunt", flat(UiPalette.TRACKER_BG, Color.WHITE, Vector4i(2, 0, 0, 0), row))
	# GDD §15.2 H2, §17.6 IntelPip: Lair Intel's 0-3 pips, drawn by the code as diamonds of [constant size] px,
	# [constant gap] apart: lit white (tinted with the hunt's colour), unlit in the hairline.
	_variation(&"IntelPip", &"Control")
	_colors(&"IntelPip", {&"lit": Color.WHITE, &"unlit": UiPalette.LINE})
	_constants(&"IntelPip", {&"size": 7, &"gap": 2})


# The GDD's names as variations of their parts ([constant ALIASES]).
func _aliases() -> void:
	for alias: StringName in ALIASES:
		theme.set_type_variation(alias, ALIASES[alias])
