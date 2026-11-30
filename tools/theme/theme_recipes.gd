extends RefCounted
## The theme's recipes (UI_DESIGN 9.4, 10): the default font (the body token), and every type variation of the theme
## contract with the StyleBoxFlat values it gives (anti-aliasing off, corner radius 0, no shadow, no transparent
## padding), fonts and colours from UiPalette. Used by tools/build_theme.gd only. The flat boxes are the layout's
## source (their content margins) and the fallback of any item without a texture; the Torchlit Stone skin
## (tools/theme/stone_painter.gd, DECISIONS SK6) lays textures over them by name ([method apply_skin]) with the
## 9-slice, stretch and expand tables below (UI_DESIGN 31.3).
##
## Variations a pixel-art skin keeps are listed in ui/README.md with their states and 9-slice margins. A few
## additions beyond UI_DESIGN 10 are marked "(added)": they keep layout constants (separations) and highlight states
## out of the scenes, so scenes never need theme overrides.
##
## Two panels mix border colours, which one StyleBoxFlat cannot draw: the TargetCard (a danger top edge) and the
## selected tab of a focused window (a 2-px accent top). They use StyleBoxTextures of painted PNGs (skin_painter.gd).
## Toast kinds keep one neutral frame; the kind's colour is a theme colour ([code]stripe[/code]) the toast draws over
## its 3-px left border, which is how a skin tints it as well.

## The font files of UI_DESIGN 9.4 by key.
const FONT_FILES := {
	&"pixeloid": "res://assets/fonts/pixeloid_sans.ttf",
	&"silkscreen": "res://assets/fonts/silkscreen_regular.ttf",
	&"silkscreen_bold": "res://assets/fonts/silkscreen_bold.ttf",
	&"jersey": "res://assets/fonts/jersey10_regular.ttf",
}
## Fonts the theme names through a FontVariation that adds line spacing, by key: (spacing_top, spacing_bottom) in px.
## Pixeloid Sans at 9 has ascent 9 and descent 2; 2 above and 2 below make the 15-px [code]body[/code] line of UI_DESIGN
## 9.4 (ascent 11, descent 4, the 7-px capitals on rows 4 to 10), so every row, button and bar keeps its text where
## Pixelify Sans at 11 had it (DECISIONS SK2, UI_DESIGN 31.4).
const FONT_SPACING := {
	&"pixeloid": Vector2i(2, 2),
}
## The type tokens of UI_DESIGN 9.4: [font key, size].
const TYPE_TOKENS := {
	&"body": [&"pixeloid", 9],
	&"micro": [&"silkscreen", 8],
	&"micro_bold": [&"silkscreen_bold", 8],
	&"micro_bold_2x": [&"silkscreen_bold", 16],
	&"heading": [&"jersey", 19],
	&"title": [&"jersey", 37],
	&"display": [&"jersey", 56],
}
## The outline_size that draws exactly 1 px for each token (UI_DESIGN 9.4, checked by the font spike of
## tools/ui_gallery.gd). Jersey 19 (heading) uses 3, not the 2 of 9.4: at 2 the inner edges of its counters (the
## inside of "H", "8", "0") get no outline; 3 outlines every edge and is never wider than 1 px (spike, 2026-10-25).
## Pixeloid Sans 9 (body) uses 3 as well, measured from its glyph bitmaps over printable ASCII and the UI symbols
## (2026-11-05, docs/status/ui_font.md): 3 draws the whole 1-px ring, corners included, and nothing farther; 2 leaves
## the diagonal corners open; 4 draws the same pixels as 3.
const OUTLINE_1PX := {
	&"body": 3, &"micro": 2, &"micro_bold": 2, &"micro_bold_2x": 2, &"heading": 3, &"title": 3, &"display": 3,
}

## WindowPanel's content margin: the 5-px carved frame of Torchlit Stone (DECISIONS SK7: 2 became 5).
const WINDOW_FRAME := 5
## WindowBody's margins (UI_DESIGN 10.2 had 8): with the frame's 3 extra pixels the window content keeps its place and
## its size (376×372 in the Character window), so every content-relative rect of UI_DESIGN stands (SK14); only the
## title and tab bars move 3 px in (docs/status/ui_skin.md).
const WINDOW_BODY := 5

## Where a pixel-art skin puts its stylebox textures: [code]styles/<Variation>/<item>.png[/code] (ui/README.md).
const SKIN_STYLES_DIR := "res://ui/skin/styles/"
## Where a pixel-art skin puts its icons: [code]icons/<Variation>/<item>.png[/code] (the paperdoll silhouettes, the
## cooldown sweep, a close-button cross...).
const SKIN_ICONS_DIR := "res://ui/skin/icons/"
## The 9-slice texture margins (left, top, right, bottom) of UI_DESIGN 11.2, as amended by 31.3 for the Torchlit
## Stone skin (the 5-px carved frames 8/8/8/8, the sidebar's 5-px edge, the section header's diamond, the bars' end
## caps, the main-menu button's icon well), by variation. A variation that is not listed is fixed-size art (slots, the
## close button, thumbnails, rows of one size): its texture is drawn whole.
const NINE_SLICE := {
	# (step 3) The window and dialog frames carry their 3-px shadow on the right and at the bottom (8 + 3).
	&"SidebarPanel": Vector4i(5, 0, 0, 0), &"WindowPanel": Vector4i(8, 8, 11, 11),
	&"WindowTitleBar": Vector4i(4, 4, 4, 4), &"WindowTitleBarFocused": Vector4i(4, 4, 4, 4),
	&"WindowTabs": Vector4i(4, 4, 4, 2), &"WindowTabsFocused": Vector4i(4, 4, 4, 2),
	&"SettingsTabs": Vector4i(4, 4, 4, 2), &"TabBar": Vector4i(4, 4, 4, 2),
	&"InsetPanel": Vector4i(3, 3, 3, 3), &"CardPanel": Vector4i(4, 4, 4, 4), &"SectionHeader": Vector4i(0, 0, 8, 0),
	&"TombstonePanel": Vector4i(40, 48, 40, 6),
	&"DialogPanel": Vector4i(8, 8, 11, 11), &"DialogPanelDanger": Vector4i(8, 8, 11, 11),
	&"PromptPanel": Vector4i(8, 8, 11, 11), &"QuantityPanel": Vector4i(8, 8, 11, 11),
	&"Button": Vector4i(4, 4, 4, 4), &"MainMenuButton": Vector4i(40, 4, 4, 4), &"ActionButton": Vector4i(4, 4, 4, 4),
	&"PrimaryButton": Vector4i(4, 4, 4, 4), &"DangerButton": Vector4i(4, 4, 4, 4), &"HoldButton": Vector4i(4, 4, 4, 4),
	&"CommandButton": Vector4i(4, 4, 4, 4), &"StepperButton": Vector4i(2, 2, 2, 2),
	&"IconButtonSmall": Vector4i(2, 2, 2, 2), &"FeatureChip": Vector4i(4, 4, 4, 4), &"ListRow": Vector4i(2, 2, 2, 2),
	&"ListRowCompact": Vector4i(2, 2, 2, 2), &"ListRowCapture": Vector4i(2, 2, 2, 2),
	&"ProfileCard": Vector4i(4, 4, 4, 4), &"HpBar": Vector4i(4, 2, 4, 2), &"HpBarLow": Vector4i(4, 2, 4, 2),
	&"MpBar": Vector4i(4, 2, 4, 2), &"XpBar": Vector4i(4, 2, 4, 2), &"MiniHpBar": Vector4i(2, 2, 2, 2),
	&"VScrollBar": Vector4i(2, 4, 2, 4), &"ListScrollBar": Vector4i(2, 4, 2, 4), &"HScrollBar": Vector4i(4, 2, 4, 2),
	&"ListScrollBarH": Vector4i(4, 2, 4, 2), &"LineEdit": Vector4i(3, 3, 3, 3), &"PixelLineEdit": Vector4i(3, 3, 3, 3),
	&"PixelLineEditError": Vector4i(3, 3, 3, 3), &"QuantityField": Vector4i(3, 3, 3, 3),
	&"OptionButton": Vector4i(4, 4, 16, 4), &"PixelOptionButton": Vector4i(4, 4, 16, 4),
	&"TipPanel": Vector4i(4, 4, 4, 4), &"TipComparePanel": Vector4i(4, 4, 4, 4), &"TooltipPanel": Vector4i(4, 4, 4, 4),
	&"MenuPanel": Vector4i(3, 3, 3, 3), &"PopupMenu": Vector4i(3, 3, 3, 3), &"MenuRow": Vector4i(3, 3, 3, 3),
	&"MenuRowSelected": Vector4i(3, 3, 3, 3), &"ToastPanel": Vector4i(6, 3, 3, 3), &"ToastInfo": Vector4i(6, 3, 3, 3),
	&"ToastSuccess": Vector4i(6, 3, 3, 3), &"ToastWarning": Vector4i(6, 3, 3, 3), &"ToastDanger": Vector4i(6, 3, 3, 3),
	&"ToastTip": Vector4i(6, 3, 3, 3), &"KeyCap": Vector4i(3, 3, 3, 3), &"KeyCapAccent": Vector4i(3, 3, 3, 3),
	&"KeyCapDim": Vector4i(3, 3, 3, 3), &"BadgeDaily": Vector4i(3, 3, 3, 3), &"BadgeOnline": Vector4i(3, 3, 3, 3),
	&"BadgeOffline": Vector4i(3, 3, 3, 3), &"BadgeRandom": Vector4i(3, 3, 3, 3), &"BadgeIronman": Vector4i(3, 3, 3, 3),
	&"BadgeDone": Vector4i(3, 3, 3, 3), &"BadgeNew": Vector4i(3, 3, 3, 3), &"BadgePractice": Vector4i(3, 3, 3, 3),
	&"BadgeSummoned": Vector4i(3, 3, 3, 3), &"CountBadge": Vector4i(3, 3, 3, 3), &"ConditionChip": Vector4i(3, 3, 3, 3),
	&"ThreatChip": Vector4i(3, 3, 3, 3), &"ThreatChipMuted": Vector4i(3, 3, 3, 3), &"LethalChip": Vector4i(3, 3, 3, 3),
	&"LethalChipCrit": Vector4i(3, 3, 3, 3), &"HintChip": Vector4i(3, 3, 3, 3), &"CastPanel": Vector4i(4, 4, 4, 4),
	&"TargetCard": Vector4i(4, 4, 4, 4), &"FloorBannerPanel": Vector4i(0, 2, 0, 2),
	&"MinimapFrame": Vector4i(2, 2, 2, 2),
	&"StashModeStrip": Vector4i(3, 3, 3, 3),
	&"MainMenuButtonAlly": Vector4i(40, 4, 4, 4), &"ApplicantCard": Vector4i(4, 4, 4, 4),
	&"AllyBadge": Vector4i(3, 3, 3, 3), &"DangerBadge": Vector4i(3, 3, 3, 3), &"StripeBox": Vector4i(4, 1, 1, 1),
	&"StripeBoxDanger": Vector4i(4, 1, 1, 1),
	&"AllyFrame": Vector4i(2, 2, 2, 2),
	&"OrderChip": Vector4i(3, 3, 3, 3), &"OrderChipFollow": Vector4i(3, 3, 3, 3),
	&"OrderChipHold": Vector4i(3, 3, 3, 3), &"OrderChipAttack": Vector4i(3, 3, 3, 3),
	&"OrderChipRegroup": Vector4i(3, 3, 3, 3), &"OrderChipScout": Vector4i(3, 3, 3, 3),
	&"PartyFrame": Vector4i(2, 2, 2, 2), &"PartyStripChip": Vector4i(4, 4, 4, 4),
	# (added) UI_DESIGN 34.1: the level badges and the BOSS chip.
	&"LevelBadge": Vector4i(3, 3, 3, 3), &"LevelBadgeTrivial": Vector4i(3, 3, 3, 3),
	&"LevelBadgeEasy": Vector4i(3, 3, 3, 3), &"LevelBadgeHard": Vector4i(3, 3, 3, 3),
	&"LevelBadgeDeadly": Vector4i(3, 3, 3, 3),
	&"LevelBadgeUnknown": Vector4i(3, 3, 3, 3), &"BossBadge": Vector4i(3, 3, 3, 3),
	&"OrderWhoCell": Vector4i(4, 4, 4, 4),
	&"PartyCard": Vector4i(4, 4, 4, 4), &"RosterTile": Vector4i(4, 4, 4, 4), &"RosterTileDashed": Vector4i(4, 4, 4, 4),
	&"PayrollBox": Vector4i(4, 4, 4, 4), &"PayrollBoxShort": Vector4i(4, 4, 4, 4),
	&"GoodsTile": Vector4i(4, 4, 4, 4), &"GoodsTileDashed": Vector4i(4, 4, 4, 4), &"MarketRow": Vector4i(2, 2, 2, 2),
	&"BadgeEpic": Vector4i(3, 3, 3, 3), &"BadgeQuiet": Vector4i(3, 3, 3, 3), &"BadgeSold": Vector4i(3, 3, 3, 3),
	&"BadgeNovice": Vector4i(3, 3, 3, 3), &"BadgeVeteran": Vector4i(3, 3, 3, 3), &"BadgeChampion": Vector4i(3, 3, 3, 3),
	&"BadgeBout": Vector4i(3, 3, 3, 3), &"BoutStrip": Vector4i(4, 4, 4, 4),
	&"BadgeSpouse": Vector4i(3, 3, 3, 3),
	&"BadgeAbyss": Vector4i(3, 3, 3, 3),
	&"BadgeWeekend": Vector4i(3, 3, 3, 3),
	&"SneakChip": Vector4i(3, 3, 3, 3), &"ThreatChipSuspicious": Vector4i(3, 3, 3, 3),
	# (Torchlit Stone) the separators' groove runs the whole width; its brass diamond in the middle is the theme icon
	# `ornament` of the variation, drawn by RuleOrnament (step 3; UI_DESIGN 31.3).
	&"TipSeparator": Vector4i(0, 0, 0, 0), &"MenuSeparator": Vector4i(0, 0, 0, 0), &"HSeparator": Vector4i(0, 0, 0, 0),
}
## The focused main-menu button's texture: its 9-slice left margin (the pointer's 10 px, then the button's columns 0 to
## 196, where the glow ends; UI_DESIGN 31.5).
const MENU_FOCUS_LEFT := 207
## Item overrides of [constant NINE_SLICE] ("Variation/item"): the bars' fills (UI_DESIGN 11.2: fill 1/1/1/1).
const NINE_SLICE_ITEMS := {
	&"HpBar/fill": Vector4i(1, 1, 1, 1), &"HpBarLow/fill": Vector4i(1, 1, 1, 1), &"MpBar/fill": Vector4i(1, 1, 1, 1),
	&"XpBar/fill": Vector4i(1, 1, 1, 1), &"MiniHpBar/fill": Vector4i(1, 1, 1, 1),
	# (step 3, UI_DESIGN 31.5) The focused main-menu button: its left margin holds the pointer (10 px left of the
	# button, through the expand margin) and the warm glow over the button's first 196 px, drawn 1:1 on the
	# 260-px button; the accent outline's top and bottom rows tile across the rest.
	&"MainMenuButton/focus": Vector4i(MENU_FOCUS_LEFT, 4, 4, 4),
	&"MainMenuButtonAlly/focus": Vector4i(MENU_FOCUS_LEFT, 4, 4, 4),
}
## [code]StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH[/code]: the edges and centre scale to the box (flat art).
const STRETCH := StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
## [code]StyleBoxTexture.AXIS_STRETCH_MODE_TILE[/code]: the edges and centre repeat at 1:1 (grain, dither, dashes,
## rivets, ticks), so a textured part never smears (DECISIONS SK6).
const TILE := StyleBoxTexture.AXIS_STRETCH_MODE_TILE
## The stretch modes (horizontal, vertical) of the skinned items that must tile instead of stretching (DECISIONS SK6,
## UI_DESIGN 31.3): {variation: {item: Vector2i(h, v)}}, the item [code]&"*"[/code] standing for every item of the
## variation. Anything not listed stretches. The grained panels tile both ways, the title bars' dither and the bar
## fills' ticks tile across, the sidebar's rivets and the scrollbar grabbers' brass studs along the bar.
const STRETCH_MODES := {
	&"ListScrollBar": {&"grabber": Vector2i(STRETCH, TILE), &"grabber_highlight": Vector2i(STRETCH, TILE),
			&"grabber_pressed": Vector2i(STRETCH, TILE)},
	&"VScrollBar": {&"grabber": Vector2i(STRETCH, TILE), &"grabber_highlight": Vector2i(STRETCH, TILE),
			&"grabber_pressed": Vector2i(STRETCH, TILE)},
	&"ListScrollBarH": {&"grabber": Vector2i(TILE, STRETCH), &"grabber_highlight": Vector2i(TILE, STRETCH),
			&"grabber_pressed": Vector2i(TILE, STRETCH)},
	&"HScrollBar": {&"grabber": Vector2i(TILE, STRETCH), &"grabber_highlight": Vector2i(TILE, STRETCH),
			&"grabber_pressed": Vector2i(TILE, STRETCH)},
	&"WindowPanel": {&"*": Vector2i(TILE, TILE)}, &"DialogPanel": {&"*": Vector2i(TILE, TILE)},
	&"DialogPanelDanger": {&"*": Vector2i(TILE, TILE)}, &"PromptPanel": {&"*": Vector2i(TILE, TILE)},
	&"QuantityPanel": {&"*": Vector2i(TILE, TILE)}, &"SidebarPanel": {&"*": Vector2i(TILE, TILE)},
	&"WindowTitleBar": {&"*": Vector2i(TILE, STRETCH)}, &"WindowTitleBarFocused": {&"*": Vector2i(TILE, STRETCH)},
	&"WindowTabs": {&"tab_selected": Vector2i(TILE, TILE)},
	&"WindowTabsFocused": {&"tab_selected": Vector2i(TILE, TILE)},
	&"SettingsTabs": {&"tab_selected": Vector2i(TILE, TILE)}, &"TabBar": {&"tab_selected": Vector2i(TILE, TILE)},
	&"CardPanel": {&"*": Vector2i(TILE, TILE)}, &"TipPanel": {&"*": Vector2i(TILE, TILE)},
	&"TipComparePanel": {&"*": Vector2i(TILE, TILE)}, &"TooltipPanel": {&"*": Vector2i(TILE, TILE)},
	&"TargetCard": {&"*": Vector2i(TILE, TILE)}, &"CastPanel": {&"*": Vector2i(TILE, TILE)},
	&"ToastPanel": {&"*": Vector2i(TILE, TILE)}, &"MenuPanel": {&"*": Vector2i(TILE, TILE)},
	&"PopupMenu": {&"panel": Vector2i(TILE, TILE)}, &"PayrollBox": {&"*": Vector2i(TILE, TILE)},
	&"PayrollBoxShort": {&"*": Vector2i(TILE, TILE)}, &"BoutStrip": {&"*": Vector2i(TILE, TILE)},
	&"MainMenuButton": {&"*": Vector2i(TILE, STRETCH)}, &"MainMenuButtonAlly": {&"*": Vector2i(TILE, STRETCH)},
	&"ProfileCard": {&"*": Vector2i(TILE, TILE)}, &"ApplicantCard": {&"*": Vector2i(TILE, TILE)},
	&"PartyCard": {&"*": Vector2i(TILE, TILE)}, &"RosterTile": {&"*": Vector2i(TILE, TILE)},
	&"RosterTileDashed": {&"*": Vector2i(TILE, TILE)}, &"GoodsTile": {&"*": Vector2i(TILE, TILE)},
	&"GoodsTileDashed": {&"*": Vector2i(TILE, TILE)}, &"TombstonePanel": {&"*": Vector2i(TILE, TILE)},
	&"HpBar": {&"fill": Vector2i(TILE, STRETCH)}, &"HpBarLow": {&"fill": Vector2i(TILE, STRETCH)},
	&"MpBar": {&"fill": Vector2i(TILE, STRETCH)}, &"XpBar": {&"fill": Vector2i(TILE, STRETCH)},
}
## Expand margins (left, top, right, bottom) of skinned items ("Variation/item"): art drawn outside the control's rect
## without moving its layout. The 15- and 13-px bars' brass end caps stand 3 px beyond each end and 1 px above and
## below (UI_DESIGN 31.3).
const EXPAND_MARGINS := {
	&"HpBar/background": Vector4i(3, 1, 3, 1), &"HpBarLow/background": Vector4i(3, 1, 3, 1),
	&"MpBar/background": Vector4i(3, 1, 3, 1), &"XpBar/background": Vector4i(3, 1, 3, 1),
	# (step 3) The windows' and dialogs' hard shadow, 3 px to the bottom right (UI_DESIGN 31.3).
	&"WindowPanel/panel": Vector4i(0, 0, 3, 3), &"DialogPanel/panel": Vector4i(0, 0, 3, 3),
	&"DialogPanelDanger/panel": Vector4i(0, 0, 3, 3), &"PromptPanel/panel": Vector4i(0, 0, 3, 3),
	&"QuantityPanel/panel": Vector4i(0, 0, 3, 3),
	# (step 3) The focused main-menu button's gold pointer stands 9 px left of the button (UI_DESIGN 31.5).
	&"MainMenuButton/focus": Vector4i(10, 0, 0, 0), &"MainMenuButtonAlly/focus": Vector4i(10, 0, 0, 0),
}
## The status badges of UI_DESIGN 9.1 and 10.5 and the milestones' additions: variation -> [fill, border, text]. The
## theme draws them as flat chips; tools/theme/stone_painter.gd frames the same fills in stone.
const BADGES := {
	&"BadgeDaily": [UiPalette.BADGE_DAILY, UiPalette.BADGE_DAILY, UiPalette.GOLD],
	&"BadgeOnline": [UiPalette.BADGE_ONLINE, UiPalette.BADGE_ONLINE, UiPalette.SUCCESS],
	&"BadgeOffline": [UiPalette.BADGE_OFFLINE, UiPalette.BADGE_OFFLINE, UiPalette.TEXT_MUTED],
	&"BadgeRandom": [UiPalette.BADGE_RANDOM, UiPalette.BADGE_RANDOM, UiPalette.INFO],
	&"BadgeIronman": [UiPalette.BADGE_IRONMAN, UiPalette.DANGER, UiPalette.BADGE_IRONMAN_TEXT],
	&"BadgeDone": [UiPalette.BADGE_ONLINE, UiPalette.BADGE_ONLINE, UiPalette.SUCCESS],
	&"BadgeNew": [UiPalette.BADGE_ONLINE, UiPalette.BADGE_ONLINE, UiPalette.SUCCESS],
	&"BadgePractice": [UiPalette.BADGE_PRACTICE, UiPalette.BADGE_PRACTICE, UiPalette.WARNING],
	&"BadgeSummoned": [UiPalette.BADGE_SUMMONED, UiPalette.BADGE_SUMMONED, UiPalette.BADGE_SUMMONED_TEXT],
	&"CountBadge": [UiPalette.PRIMARY_BG, UiPalette.ACCENT, UiPalette.ACCENT],
	&"AllyBadge": [UiPalette.ALLY_BACK, UiPalette.ALLY_BACK, UiPalette.ALLY],
	&"DangerBadge": [UiPalette.DANGER_BG, UiPalette.DANGER, UiPalette.DANGER_TEXT],
	# (added) UI_DESIGN 14.9: the Market's chips.
	&"BadgeEpic": [UiPalette.EPIC_BACK, UiPalette.EPIC_BACK, UiPalette.EPIC_TEXT],
	&"BadgeQuiet": [UiPalette.PANEL_RAISED, UiPalette.PANEL_RAISED, UiPalette.TEXT_MUTED],
	&"BadgeSold": [UiPalette.INSET, UiPalette.TEXT_MUTED, UiPalette.TEXT],
	# (added) UI_DESIGN 15.1: the Colosseum's tier and BOUT chips.
	&"BadgeNovice": [UiPalette.NOVICE_BACK, UiPalette.NOVICE_BACK, UiPalette.SUCCESS],
	&"BadgeVeteran": [UiPalette.VETERAN_BACK, UiPalette.VETERAN_BACK, UiPalette.INFO],
	&"BadgeChampion": [UiPalette.EPIC_BACK, UiPalette.EPIC_BACK, UiPalette.EPIC_TEXT],
	&"BadgeBout": [UiPalette.DANGER_BG, UiPalette.DANGER_BG, UiPalette.DANGER_TEXT],
	# (added) UI_DESIGN 16.1: the SPOUSE chip.
	&"BadgeSpouse": [UiPalette.SPOUSE_BACK, UiPalette.SPOUSE_BACK, UiPalette.SPOUSE],
	# (added) UI_DESIGN 17.1: the ABYSS and RECORD chips, in the XP pair.
	&"BadgeAbyss": [UiPalette.XP_BACK, UiPalette.XP_BACK, UiPalette.XP],
	# (added) UI_DESIGN 23.6: the WEEKEND badge and the Daily button's floors chip, a warning with a border.
	&"BadgeWeekend": [UiPalette.BADGE_PRACTICE, UiPalette.WARNING, UiPalette.WARNING],
	# (added) UI_DESIGN 34.1: the BOSS chip of an In-view row and a bout card, a DangerBadge sibling.
	&"BossBadge": [UiPalette.DANGER_BG, UiPalette.DANGER, UiPalette.DANGER_TEXT],
}
## (added) The level badges of UI_DESIGN 34.1 (DECISIONS LV6): variation -> the gap's colour, drawn as micro text in it
## on a dark inset with a 1-px border in the same colour; [code]LevelBadge[/code] is the even tone (within 3 levels) and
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
## (added, milestone 22 step 2) UI_DESIGN 34.3, 34.4: the descent dialog's title (heading) and the floor banner's first
## line (micro bold 2x) in the gap's colours, by Enums.GapTone order (Trivial to Deadly).
const GAP_HEADINGS := {
	&"GapHeadingTrivial": UiPalette.GAP_TRIVIAL, &"GapHeadingEasy": UiPalette.GAP_EASY, &"GapHeadingEven": UiPalette.GAP_EVEN,
	&"GapHeadingHard": UiPalette.GAP_HARD, &"GapHeadingDeadly": UiPalette.GAP_DEADLY,
}
const GAP_BANNERS := {
	&"GapBannerTrivial": UiPalette.GAP_TRIVIAL, &"GapBannerEasy": UiPalette.GAP_EASY, &"GapBannerEven": UiPalette.GAP_EVEN,
	&"GapBannerHard": UiPalette.GAP_HARD, &"GapBannerDeadly": UiPalette.GAP_DEADLY,
}
## The party orders' chips (UI_DESIGN 13.15): variation -> [fill, border, text], drawn like [constant BADGES].
const ORDER_CHIPS := {
	&"OrderChip": [UiPalette.ALLY_BACK, UiPalette.ALLY_BACK, UiPalette.ALLY],
	&"OrderChipFollow": [UiPalette.ALLY_BACK, UiPalette.ALLY_BACK, UiPalette.ALLY],
	&"OrderChipHold": [UiPalette.BADGE_RANDOM, UiPalette.BADGE_RANDOM, UiPalette.INFO],
	&"OrderChipAttack": [UiPalette.DANGER_BG, UiPalette.DANGER, UiPalette.DANGER_TEXT],
	&"OrderChipRegroup": [UiPalette.BADGE_DAILY, UiPalette.BADGE_DAILY, UiPalette.GOLD],
	&"OrderChipScout": [UiPalette.BADGE_PRACTICE, UiPalette.BADGE_PRACTICE, UiPalette.WARNING],
}
## Icons the code reads that the placeholder theme may lack (a skin delivers them): by variation, the item names, a
## name ending in "*" matching a prefix. Any other icon file must name an icon the theme already has, or the build
## reports it ([method apply_skin]).
const SKIN_ICONS := {
	&"EquipSlot": [&"silhouette_*"],
	&"CooldownSweep": [&"progress"],
	&"HpBar": [&"stripes"], &"HpBarLow": [&"stripes"], &"MiniHpBar": [&"stripes"],
	&"WindowCloseButton": [&"icon"],
	# (step 3) The brass diamond RuleOrnament draws in the middle of a separator's groove (UI_DESIGN 31.3).
	&"HSeparator": [&"ornament"], &"TipSeparator": [&"ornament"], &"MenuSeparator": [&"ornament"],
}

const _NONE := Color(0, 0, 0, 0)

## The theme being built.
var theme := Theme.new()

var _fonts := {}
var _glyphs: Dictionary
var _skin: Dictionary


## [param glyphs]: UiGlyphs name -> Texture2D; [param skin]: texture key (&"target_card", &"tab_focused",
## &"stripes", &"sweep") -> Texture2D (a missing key falls back to a flat recipe).
func _init(glyphs: Dictionary = {}, skin: Dictionary = {}) -> void:
	_glyphs = glyphs
	_skin = skin


## Builds and returns the theme.
func build() -> Theme:
	var body: Array = TYPE_TOKENS[&"body"]
	theme.default_font = _font_file(body[0])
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
	_party()
	return theme


## Puts a pixel-art skin over the recipes (UI_DESIGN 11.1: "build_theme.gd maps the PNGs to the variations by name
## and state"): every [code]<styles_dir>/<Variation>/<item>.png[/code] becomes that stylebox, a StyleBoxTexture with
## the 9-slice margins of [constant NINE_SLICE] and the content margins of the recipe it replaces (so text and icons
## never move), and every [code]<icons_dir>/<Variation>/<item>.png[/code] becomes that icon. [param loader] is
## [code]func(path: String) -> Texture2D[/code]. Returns [code]{"used": PackedStringArray, "unknown":
## PackedStringArray}[/code]: the files applied, and the files that name a variation the theme does not have, or an
## item the variation does not have (a typo in either: "hovered" for "hover", "Fill" for "fill"), which would
## otherwise become a dead stylebox or icon nothing reads. Names are case-sensitive. A stylebox must replace one of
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


## The 9-slice margins of [param item] of [param type] (UI_DESIGN 11.2; zero for fixed-size art).
static func nine_slice_for(type: StringName, item: StringName) -> Vector4i:
	var key := StringName("%s/%s" % [type, item])
	if NINE_SLICE_ITEMS.has(key):
		return NINE_SLICE_ITEMS[key]
	return NINE_SLICE.get(type, Vector4i.ZERO)


## The stretch modes (horizontal, vertical) of [param item] of [param type] ([constant STRETCH_MODES]; stretch both
## ways when not listed).
static func stretch_for(type: StringName, item: StringName) -> Vector2i:
	var modes: Dictionary = STRETCH_MODES.get(type, {})
	if modes.has(item):
		return modes[item]
	return modes.get(&"*", Vector2i(STRETCH, STRETCH))


## The expand margins of [param item] of [param type] ([constant EXPAND_MARGINS]; none when not listed).
static func expand_for(type: StringName, item: StringName) -> Vector4i:
	return EXPAND_MARGINS.get(StringName("%s/%s" % [type, item]), Vector4i.ZERO)


## A StyleBoxTexture of [param texture] with the 9-slice [param margins] and the axis [param stretch] modes
## (horizontal, vertical: [constant STRETCH] or [constant TILE]), taking its content margins from the recipe box
## [param like] (zero without one), so a skinned control keeps the layout of the placeholder.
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


## A separator's 1-px [code]border[/code] line with a 3-px minimum height (content 0/1/0/2), so a skin's 3-px groove
## (UI_DESIGN 31.3: the groove and its brass diamonds) is drawn whole in the middle of the 7-px separator.
static func separator_line() -> StyleBoxLine:
	var box := line(UiPalette.BORDER)
	box.content_margin_top = 1
	box.content_margin_bottom = 2
	return box


## Four equal values.
static func all4(value: int) -> Vector4i:
	return Vector4i(value, value, value, value)


## The font of [param key]: its file, or one shared FontVariation of it with the line spacing of
## [constant FONT_SPACING] (an embedded resource of the theme, with a stable id so a rebuild writes the same file).
func _font_file(key: StringName) -> Font:
	if not _fonts.has(key):
		var file := load(FONT_FILES[key]) as Font
		if FONT_SPACING.has(key):
			var spacing: Vector2i = FONT_SPACING[key]
			var variation := FontVariation.new()
			variation.base_font = file
			variation.spacing_top = spacing.x
			variation.spacing_bottom = spacing.y
			variation.resource_scene_unique_id = "font_%s" % key
			_fonts[key] = variation
		else:
			_fonts[key] = file
	return _fonts[key]


## Gives [param type] the font of [param token] under [param item] / [param size_item].
func _font(type: StringName, token: StringName, item: StringName = &"font",
		size_item: StringName = &"font_size") -> void:
	var spec: Array = TYPE_TOKENS[token]
	theme.set_font(item, type, _font_file(spec[0]))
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


## The six states of a framed button in the ActionButton pattern (UI_DESIGN 10.3).
static func framed_states(content: Vector4i) -> Dictionary:
	var pressed := flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), content)
	return {
		&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), content),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), content),
		&"pressed": pressed,
		&"hover_pressed": pressed,
		&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), content),
		&"focus": ring(UiPalette.ACCENT, 1, content),
	}


## The states of a filled button (PrimaryButton, DangerButton, HoldButton) with its own border colour. Their focus
## ring is 2 px (UI_DESIGN 9.6 and 10.3 give 1 px): a 1-px accent ring would be drawn exactly over PrimaryButton's own
## 1-px accent border and focus would vanish (11.1: focus must stay visible); Danger and Hold keep 2 px too, so every
## filled button shows focus the same way (docs/status/ui_framework.md, review decision R4).
static func filled_states(fill: Color, hover: Color, pressed: Color, edge: Color, content: Vector4i) -> Dictionary:
	var held := flat(pressed, edge, all4(1), content)
	return {
		&"normal": flat(fill, edge, all4(1), content),
		&"hover": flat(hover, edge, all4(1), content),
		&"pressed": held,
		&"hover_pressed": held,
		&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), content),
		&"focus": ring(UiPalette.ACCENT, 2, content),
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
		&"background": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), all4(1)),
		&"fill": flat(UiPalette.ACCENT),
	})
	_font(&"ProgressBar", &"micro")
	_colors(&"ProgressBar", {&"font_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO})
	_styles(&"HSeparator", {&"separator": separator_line()})
	_constants(&"HSeparator", {&"separation": 7})
	var vertical := line(UiPalette.BORDER)
	vertical.vertical = true
	_styles(&"VSeparator", {&"separator": vertical})
	_constants(&"VSeparator", {&"separation": 7})
	_scrollbar(&"VScrollBar", true)
	_scrollbar(&"HScrollBar", false)
	_styles(&"ScrollContainer", {&"panel": empty(), &"focus": empty()})
	_styles(&"TooltipPanel", {&"panel": flat(UiPalette.TIP_BG, UiPalette.BORDER_HI, all4(1), Vector4i(8, 6, 8, 6))})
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
		&"grabber": flat(UiPalette.BORDER_HI, _NONE, Vector4i.ZERO, grab),
		&"grabber_highlight": flat(UiPalette.ACCENT, _NONE, Vector4i.ZERO, grab),
		&"grabber_pressed": flat(Color(UiPalette.ACCENT, 0.7), _NONE, Vector4i.ZERO, grab),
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
		&"panel": flat(UiPalette.MENU_BG, UiPalette.BORDER_HI, all4(1), all4(2)),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, Vector4i(2, 0, 0, 0)),
		&"separator": line(UiPalette.BORDER),
		&"labeled_separator_left": line(UiPalette.BORDER),
		&"labeled_separator_right": line(UiPalette.BORDER),
	})
	_font(&"PopupMenu", &"body")
	_font(&"PopupMenu", &"micro_bold", &"font_separator", &"font_separator_size")
	_colors(&"PopupMenu", {&"font_color": UiPalette.TEXT, &"font_hover_color": UiPalette.TEXT,
			&"font_disabled_color": UiPalette.TEXT_DIM, &"font_accelerator_color": UiPalette.TEXT_MUTED,
			&"font_separator_color": UiPalette.TEXT_DIM, &"font_outline_color": UiPalette.BORDER_LO})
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


# --- 10.2 Panels and frames ----------------------------------------------------------------------------------------


func _panels() -> void:
	_panel(&"SidebarPanel", flat(UiPalette.PANEL, UiPalette.BORDER, Vector4i(2, 0, 0, 0)))
	# The content margin clears the 5-px carved frame (DECISIONS SK7: 2 became 5); WindowBody gives back the 3 px.
	_panel(&"WindowPanel", flat(UiPalette.PANEL, UiPalette.BORDER, all4(2), all4(WINDOW_FRAME)))
	_panel(&"WindowTitleBar", flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, Vector4i(0, 0, 0, 1),
			Vector4i(6, 1, 4, 4)))
	_panel(&"WindowTitleBarFocused", flat(UiPalette.PANEL_RAISED, UiPalette.ACCENT, Vector4i(0, 0, 0, 1),
			Vector4i(6, 1, 4, 4)))
	_tabs(&"WindowTabs", false, UiPalette.TEXT_MUTED)
	_tabs(&"WindowTabsFocused", true, UiPalette.TEXT)
	_tabs(&"SettingsTabs", false, UiPalette.TEXT)
	_tabs(&"TabBar", false, UiPalette.TEXT, false)
	_variation(&"WindowBody", &"MarginContainer")
	_constants(&"WindowBody", {&"margin_left": WINDOW_BODY, &"margin_top": WINDOW_BODY, &"margin_right": WINDOW_BODY,
			&"margin_bottom": WINDOW_BODY})
	_label(&"WindowTitleLabel", &"micro_bold", UiPalette.BRASS)
	_label(&"WindowTitleLabelFocused", &"micro_bold", UiPalette.TITLE_TEXT)
	_variation(&"WindowCloseButton", &"Button")
	_styles(&"WindowCloseButton", {
		&"normal": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), all4(2)),
		&"hover": flat(UiPalette.INSET, UiPalette.DANGER, all4(1), all4(2)),
		&"pressed": flat(UiPalette.PANEL, UiPalette.DANGER, all4(1), all4(2)),
		&"hover_pressed": flat(UiPalette.PANEL, UiPalette.DANGER, all4(1), all4(2)),
		&"disabled": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), all4(2)),
		&"focus": empty(all4(2)),
	})
	_colors(&"WindowCloseButton", button_colors(UiPalette.TEXT_MUTED, UiPalette.TEXT_DIM, UiPalette.DANGER,
			UiPalette.DANGER))
	_icon(&"WindowCloseButton", &"icon", &"cross")
	_panel(&"InsetPanel", flat(UiPalette.INSET, UiPalette.BORDER, all4(1), Vector4i(4, 3, 4, 3)))
	_panel(&"CardPanel", flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), Vector4i(8, 6, 8, 6)))
	_label(&"CardTitle", &"micro_bold", UiPalette.TEXT_MUTED)
	_label(&"SectionHeader", &"micro_bold", UiPalette.TITLE_TEXT)
	_styles(&"SectionHeader", {&"normal": flat(_NONE, UiPalette.BORDER, Vector4i(0, 0, 0, 1), Vector4i(0, 0, 0, 2),
			false)})
	_panel(&"DialogPanel", flat(UiPalette.PANEL, UiPalette.BORDER_HI, all4(2), Vector4i(12, 10, 12, 10)))
	_panel(&"DialogPanelDanger", flat(UiPalette.PANEL, UiPalette.DANGER, all4(2), Vector4i(12, 10, 12, 10)))
	_panel(&"PromptPanel", flat(UiPalette.PANEL, UiPalette.BORDER_HI, all4(2), Vector4i(12, 10, 12, 10)))
	_panel(&"QuantityPanel", flat(UiPalette.PANEL, UiPalette.BORDER_HI, all4(2), Vector4i(12, 10, 12, 10)))
	_variation(&"ModalScrim", &"Panel")
	_styles(&"ModalScrim", {&"panel": flat(UiPalette.SCRIM)})
	_variation(&"ModalScrimDark", &"Panel")
	_styles(&"ModalScrimDark", {&"panel": flat(UiPalette.SCRIM_DARK)})
	_variation(&"ModalScrimClear", &"Panel")
	_styles(&"ModalScrimClear", {&"panel": empty()})
	_panel(&"CastPanel", flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), Vector4i(4, 2, 4, 2)))
	_panel(&"TargetCard", _textured(&"target_card", all4(4), Vector4i(8, 6, 8, 6),
			flat(UiPalette.TIP_BG, UiPalette.BORDER_HI, all4(1), Vector4i(8, 6, 8, 6))))
	_panel(&"FloorBannerPanel", flat(UiPalette.HINT_BG, UiPalette.BORDER_HI, Vector4i(0, 1, 0, 1),
			Vector4i(12, 6, 12, 6)))
	_panel(&"MinimapFrame", flat(UiPalette.VOID, UiPalette.BORDER, all4(1), all4(1)))
	_panel(&"StashModeStrip", flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), Vector4i(4, 2, 4, 2)))
	# (added, UI_DESIGN 13.15) boxes with a 3-px left stripe: the distance warning, the leaver box.
	_panel(&"StripeBox", flat(UiPalette.INSET, UiPalette.WARNING, Vector4i(3, 0, 0, 0), Vector4i(8, 5, 8, 5)))
	_panel(&"StripeBoxDanger", flat(UiPalette.INSET, UiPalette.DANGER, Vector4i(3, 0, 0, 0), Vector4i(8, 5, 8, 5)))
	# (added, UI_DESIGN 13.2, 13.4) a member's portrait well: an inset with a 1-px ally frame (a wounded member's:
	# the plain InsetPanel).
	_panel(&"AllyFrame", flat(UiPalette.INSET, UiPalette.ALLY, all4(1), all4(1)))
	# (added, UI_DESIGN 27.6) the Graveyard's stone: the painted 9-slice stone (a stepped pixel arch on top; a
	# StyleBoxFlat keeps square corners, 9.6), else a square raised panel with a 2-px border.
	_panel(&"TombstonePanel", _textured(&"tombstone", NINE_SLICE[&"TombstonePanel"], Vector4i(16, 22, 16, 10),
			flat(UiPalette.PANEL_RAISED, UiPalette.BORDER_HI, all4(2), Vector4i(16, 22, 16, 10))))
	_variation(&"LogPanel", &"RichTextLabel")
	_styles(&"LogPanel", {&"normal": empty(), &"focus": empty()})
	_font(&"LogPanel", &"body", &"normal_font", &"normal_font_size")
	_colors(&"LogPanel", {&"default_color": UiPalette.TEXT})
	_constants(&"LogPanel", {&"line_separation": 0})


func _panel(type: StringName, box: StyleBox) -> void:
	_variation(type, &"PanelContainer")
	theme.set_stylebox(&"panel", type, box)


## A StyleBoxTexture of the painted skin texture [param key] (9-slice [param margins]), else [param fallback].
func _textured(key: StringName, margins: Vector4i, content: Vector4i, fallback: StyleBox) -> StyleBox:
	var texture: Texture2D = _skin.get(key)
	if texture == null:
		return fallback
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.texture_margin_left = margins.x
	box.texture_margin_top = margins.y
	box.texture_margin_right = margins.z
	box.texture_margin_bottom = margins.w
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return box


## A tab bar type: [param focused] gives the selected tab its 2-px accent top (WindowTabsFocused).
func _tabs(type: StringName, focused: bool, selected_text: Color, as_variation: bool = true) -> void:
	if as_variation:
		_variation(type, &"TabBar")
	var content := Vector4i(8, 2, 8, 3)
	var selected: StyleBox = flat(UiPalette.PANEL, UiPalette.BORDER, Vector4i(1, 1, 1, 0), content)
	if focused:
		selected = _textured(&"tab_focused", Vector4i(4, 4, 4, 2), content,
				flat(UiPalette.PANEL, UiPalette.ACCENT, Vector4i(0, 2, 0, 0), content))
	_styles(type, {
		&"tab_selected": selected,
		&"tab_unselected": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), content),
		&"tab_hovered": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER, all4(1), content),
		&"tab_disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), content),
		&"tab_focus": ring(UiPalette.ACCENT, 1, content),
		&"button_pressed": flat(UiPalette.INSET),
		&"button_highlight": flat(UiPalette.PANEL_HOVER),
	})
	_font(type, &"body")
	_colors(type, {&"font_selected_color": selected_text, &"font_hovered_color": UiPalette.TEXT,
			&"font_unselected_color": UiPalette.TEXT_MUTED, &"font_disabled_color": UiPalette.TEXT_DIM,
			&"font_outline_color": UiPalette.BORDER_LO, &"icon_selected_color": UiPalette.TEXT,
			&"icon_hovered_color": UiPalette.TEXT, &"icon_unselected_color": UiPalette.TEXT_MUTED,
			&"icon_disabled_color": UiPalette.TEXT_DIM})
	_constants(type, {&"h_separation": 4, &"outline_size": 0})
	# Scroll arrows of a bar too narrow for its tabs (the windows keep clip_tabs off, so they rarely show).
	_icon(type, &"increment", &"tri_right")
	_icon(type, &"increment_highlight", &"tri_right")
	_icon(type, &"decrement", &"tri_left")
	_icon(type, &"decrement_highlight", &"tri_left")


# --- 10.3 Buttons --------------------------------------------------------------------------------------------------


func _buttons() -> void:
	_button(&"MainMenuButton", framed_states(Vector4i(40, 7, 8, 7)), &"heading", button_colors(UiPalette.TEXT))
	# (added, UI_DESIGN 13.2) the Guild button: the main-menu button with an ally frame.
	var ally_states := framed_states(Vector4i(40, 7, 8, 7))
	ally_states[&"normal"] = flat(UiPalette.PANEL_RAISED, UiPalette.ALLY, all4(1), Vector4i(40, 7, 8, 7))
	ally_states[&"hover"] = flat(UiPalette.PANEL_HOVER, UiPalette.ALLY, all4(1), Vector4i(40, 7, 8, 7))
	ally_states[&"disabled"] = flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), Vector4i(40, 7, 8, 7))
	_button(&"MainMenuButtonAlly", ally_states, &"heading", button_colors(UiPalette.TEXT))
	_button(&"ActionButton", framed_states(Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.TEXT))
	_button(&"PrimaryButton", filled_states(UiPalette.PRIMARY_BG, UiPalette.PRIMARY_HOVER, UiPalette.PRIMARY_PRESSED,
			UiPalette.ACCENT, Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.ACCENT))
	_button(&"DangerButton", filled_states(UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED,
			UiPalette.DANGER, Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.DANGER_TEXT))
	_button(&"HoldButton", filled_states(UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED,
			UiPalette.DANGER, Vector4i(8, 3, 8, 3)), &"body", button_colors(UiPalette.DANGER_TEXT))
	theme.set_stylebox(&"hold_fill", &"HoldButton", flat(UiPalette.HOLD_FILL))
	_button(&"CommandButton", framed_states(all4(2)), &"body", button_colors(UiPalette.TEXT))
	_font(&"CommandButton", &"micro", &"key_font", &"key_font_size")
	_colors(&"CommandButton", {&"key_color": UiPalette.TEXT_MUTED})
	_button(&"StepperButton", framed_states(Vector4i.ZERO), &"body", button_colors(UiPalette.TEXT))
	_icon(&"StepperButton", &"minus", &"minus")
	_icon(&"StepperButton", &"plus", &"plus")
	_button(&"IconButtonSmall", framed_states(Vector4i.ZERO), &"body", button_colors(UiPalette.TEXT))
	_icon(&"IconButtonSmall", &"plus", &"plus")
	_icon(&"IconButtonSmall", &"dice", &"dice")
	_icon(&"IconButtonSmall", &"minus", &"minus")
	var chip := Vector4i(4, 3, 8, 3)
	_button(&"FeatureChip", {
		&"normal": flat(UiPalette.CHIP_BG, UiPalette.BORDER_HI, all4(1), chip),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), chip),
		&"pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), chip),
		&"hover_pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), chip),
		&"disabled": flat(UiPalette.CHIP_BG, UiPalette.BORDER_HI, all4(1), chip),
		&"focus": empty(chip),
	}, &"body", button_colors(UiPalette.TEXT, UiPalette.TEXT_MUTED))


func _button(type: StringName, boxes: Dictionary, token: StringName, colors: Dictionary) -> void:
	_variation(type, &"Button")
	_styles(type, boxes)
	_font(type, token)
	_colors(type, colors)
	_constants(type, {&"h_separation": 4, &"outline_size": 0})


# --- 10.3 Rows -----------------------------------------------------------------------------------------------------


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
	_button(&"ProfileCard", {
		&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1)),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1)),
		&"pressed": flat(UiPalette.PANEL_RAISED, UiPalette.ACCENT, all4(2)),
		&"hover_pressed": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, all4(2)),
		&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1)),
		&"focus": ring(UiPalette.ACCENT, 1),
	}, &"body", button_colors(UiPalette.TEXT))
	# (added, UI_DESIGN 13.5) the applicant cards: the profile card's look.
	_button(&"ApplicantCard", {
		&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1)),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1)),
		&"pressed": flat(UiPalette.PANEL_RAISED, UiPalette.ACCENT, all4(2)),
		&"hover_pressed": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, all4(2)),
		&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1)),
		&"focus": ring(UiPalette.ACCENT, 1),
	}, &"body", button_colors(UiPalette.TEXT))
	_button(&"BodyThumb", {
		&"normal": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), all4(2)),
		&"hover": flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(1), all4(2)),
		&"pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(2), all4(2)),
		&"hover_pressed": flat(UiPalette.INSET, UiPalette.ACCENT, all4(2), all4(2)),
		&"disabled": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), all4(2)),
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


# --- 10.4 Slots ----------------------------------------------------------------------------------------------------


func _slots() -> void:
	for type: StringName in [&"ItemSlot", &"EquipSlot"]:
		_variation(type, &"Button")
		_styles(type, {
			&"empty": flat(UiPalette.INSET, UiPalette.BORDER, all4(1)),
			&"normal": ring(Color.WHITE, 1),
			&"hover": ring(UiPalette.BORDER_HI, 1),
			&"pressed": ring(UiPalette.BORDER_HI, 1),
			&"disabled": ring(UiPalette.BORDER, 1),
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
	theme.set_stylebox(&"blocked", &"EquipSlot", flat(UiPalette.PANEL, UiPalette.BORDER, all4(1)))
	_colors(&"EquipSlot", {&"caption_color": UiPalette.TEXT_DIM})
	# A slot draws its well (empty) itself, then the icon, then these frames on top: they carry no fill, so they never
	# hide the icon.
	var hotbar := {
		&"normal": ring(UiPalette.BORDER, 2),
		&"hover": ring(UiPalette.BORDER_HI, 2),
		&"pressed": ring(UiPalette.BORDER_HI, 2),
		&"disabled": ring(UiPalette.BORDER, 2),
		&"empty": flat(UiPalette.INSET, UiPalette.BORDER, all4(2)),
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
	_font(&"HotbarSlot", &"heading", &"cooldown_font", &"cooldown_font_size")
	_constants(&"HotbarSlot", {&"cooldown_outline_size": OUTLINE_1PX[&"heading"]})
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
			rest = ring(UiPalette.BORDER, 2)
		theme.set_stylebox(&"normal", type, rest)
		_colors(type, _slot_colors())
	# The Wait slot is a plain Button (it draws no well of its own): its states are filled.
	var wait_well := flat(UiPalette.INSET, UiPalette.BORDER, all4(2))
	_button(&"HotbarWaitButton", {
		&"normal": wait_well, &"hover": flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(2)),
		&"pressed": flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(2)),
		&"hover_pressed": flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(2)), &"disabled": wait_well,
		&"focus": ring(UiPalette.ACCENT, 2),
	}, &"micro_bold", button_colors(UiPalette.TEXT_MUTED, UiPalette.TEXT_DIM, UiPalette.TEXT, UiPalette.TEXT))
	_variation(&"CooldownSweep", &"TextureProgressBar")
	_colors(&"CooldownSweep", {&"tint": UiPalette.VEIL})
	var sweep: Texture2D = _skin.get(&"sweep")
	if sweep != null:
		theme.set_icon(&"progress", &"CooldownSweep", sweep)


## The overlay colours every slot type shares (UI_DESIGN 3.5, 10.4).
static func _slot_colors() -> Dictionary:
	return {
		&"letter_chip": UiPalette.KEY_CHIP, &"key_chip": UiPalette.KEY_CHIP, &"key_color": UiPalette.TEXT,
		&"count_color": UiPalette.TEXT, &"new_dot": UiPalette.ACCENT, &"veil": UiPalette.VEIL,
		&"mana_veil": UiPalette.MANA_VEIL, &"cost_color": UiPalette.MANA, &"cost_bad": UiPalette.DANGER,
		&"cooldown_color": UiPalette.TEXT, &"blocked_tick": UiPalette.DANGER, &"lock_color": UiPalette.TEXT_MUTED,
		&"ping_color": Color.WHITE, &"caption_color": UiPalette.TEXT_DIM, &"font_outline_color": UiPalette.BORDER_LO,
	}


# --- 10.4 Bars -----------------------------------------------------------------------------------------------------


func _bars() -> void:
	_bar(&"HpBar", UiPalette.HP_BACK, UiPalette.HP, UiPalette.BORDER_LO, &"body")
	_bar(&"HpBarLow", UiPalette.HP_BACK, UiPalette.HP, UiPalette.DANGER, &"body")
	_bar(&"MpBar", UiPalette.MANA_BACK, UiPalette.MANA, UiPalette.BORDER_LO, &"body")
	_bar(&"XpBar", UiPalette.XP_BACK, UiPalette.XP, UiPalette.BORDER_LO, &"micro")
	_bar(&"MiniHpBar", UiPalette.BAR_BACK, UiPalette.HP, UiPalette.BORDER_LO, &"micro")
	for type: StringName in [&"HpBar", &"HpBarLow", &"MiniHpBar"]:
		_colors(type, {&"ghost": UiPalette.HP_GHOST, &"threat": UiPalette.HP_THREAT, &"gain": UiPalette.HEAL})
	_colors(&"MpBar", {&"cost": UiPalette.MANA_COST, &"ghost": UiPalette.MANA_COST, &"gain": UiPalette.MANA_PIP})
	_colors(&"XpBar", {&"ghost": Color.WHITE, &"gain": UiPalette.XP})
	var stripes: Texture2D = _skin.get(&"stripes")
	if stripes != null:
		for type: StringName in [&"HpBar", &"HpBarLow", &"MiniHpBar"]:
			theme.set_icon(&"stripes", type, stripes)
	_variation(&"RegenStrip", &"Control")
	# The segments are drawn with these boxes (a skin's 4×2 tiles replace them, UI_DESIGN 11.2); the colours of the
	# same names are the fallback of a theme without them.
	_styles(&"RegenStrip", {&"lit": flat(UiPalette.MANA_PIP), &"unlit": flat(UiPalette.MANA_BACK)})
	_colors(&"RegenStrip", {&"lit": UiPalette.MANA_PIP, &"unlit": UiPalette.MANA_BACK})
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


func _bar(type: StringName, back: Color, fill: Color, frame: Color, token: StringName) -> void:
	_variation(type, &"ProgressBar")
	_styles(type, {&"background": flat(back, frame, all4(1), all4(1)), &"fill": flat(fill)})
	_font(type, token)
	_colors(type, {&"font_color": UiPalette.TEXT, &"font_outline_color": UiPalette.BORDER_LO,
			&"alert": UiPalette.DANGER, &"low": UiPalette.DANGER, &"flash": Color.WHITE})
	_constants(type, {&"outline_size": OUTLINE_1PX[token]})


# --- 10.5 Text -----------------------------------------------------------------------------------------------------


func _labels() -> void:
	var body := {&"BodyLabel": UiPalette.TEXT, &"MutedLabel": UiPalette.TEXT_MUTED, &"DimLabel": UiPalette.TEXT_DIM,
			&"AccentLabel": UiPalette.ACCENT, &"SuccessLabel": UiPalette.SUCCESS, &"WarningLabel": UiPalette.WARNING,
			&"DangerLabel": UiPalette.DANGER, &"GoldLabel": UiPalette.GOLD, &"XpLabel": UiPalette.XP}
	for type: StringName in body:
		_label(type, &"body", body[type])
	_label(&"MicroLabel", &"micro", UiPalette.TEXT_MUTED)
	# (added, milestone 22 step 4) UI_DESIGN 34.1, 34.7: an item's requirement, met (muted) or unmet (danger).
	_label(&"RequirementMetLabel", &"micro", UiPalette.TEXT_MUTED)
	_label(&"RequirementUnmetLabel", &"micro", UiPalette.DANGER)
	_label(&"MicroDimLabel", &"micro", UiPalette.TEXT_DIM)  # (added) UI_DESIGN 4.1 status lines
	_label(&"MicroBoldLabel", &"micro_bold", UiPalette.TEXT)
	_label(&"MicroBold2xLabel", &"micro_bold_2x", UiPalette.TEXT)
	_label(&"HeadingLabel", &"heading", UiPalette.TEXT)
	_label(&"TitleLabel", &"title", UiPalette.TEXT)
	_label(&"DisplayLabel", &"display", UiPalette.TEXT)
	_label(&"GoldHeadingLabel", &"heading", UiPalette.GOLD)  # (added) UI_DESIGN 13.3: "Treasury 112"
	_label(&"AllyLabel", &"body", UiPalette.ALLY)  # (added) UI_DESIGN 13.1: member names
	_label(&"MicroGoldLabel", &"micro", UiPalette.GOLD)  # (added) UI_DESIGN 13.4, 13.17: "RECOVER 35 · R", fees
	_label(&"MicroAccentLabel", &"micro", UiPalette.ACCENT)  # (added) UI_DESIGN 29.2: the class card's bonus line
	_label(&"MicroSuccessLabel", &"micro", UiPalette.SUCCESS)  # (added) UI_DESIGN 13.17: the ledger's nets
	_label(&"MicroDangerLabel", &"micro", UiPalette.DANGER)  # (added) UI_DESIGN 13.17: "ORRIN LEAVES AT THIS PAYDAY"
	_label(&"MicroWarningLabel", &"micro", UiPalette.WARNING)  # (added) UI_DESIGN 14.4: "LAST ONE TODAY"
	_label(&"MicroInfoLabel", &"micro", UiPalette.INFO)  # (added) UI_DESIGN 14.4: "ALCHEMIST · MON, THU"
	# (added) UI_DESIGN 34.2: micro text in the level gap's colours (the target card's "Level gap -16%", the bestiary's
	# range).
	for type: StringName in GAP_LABELS:
		_label(type, &"micro", GAP_LABELS[type])
	# (added, milestone 22 step 2) UI_DESIGN 34.3, 34.4: the descent dialog's title and the floor banner's band line.
	for type: StringName in GAP_HEADINGS:
		_label(type, &"heading", GAP_HEADINGS[type])
	for type: StringName in GAP_BANNERS:
		_label(type, &"micro_bold_2x", GAP_BANNERS[type])
	_label(&"InfoLabel", &"body", UiPalette.INFO)  # (added) UI_DESIGN 14.2: the Market card's "alchemist in"
	_label(&"SpouseMicroLabel", &"micro", UiPalette.SPOUSE)  # (added) UI_DESIGN 16.2: "SINCE SAT 21 NOV · HALF PAY"
	_label(&"SuspiciousLabel", &"body", UiPalette.SUSPICIOUS)  # (added) UI_DESIGN 22.4: the stripe, "Suspicious"
	# (added) milestone 18 step 4, UI_DESIGN 31.6: the main menu's tagline, which lies on the lit hall (in the Marble
	# Halls the left torch lights the floor behind it nearly white), with the body's 1-px border_lo outline.
	_label(&"MutedOutlinedLabel", &"body", UiPalette.TEXT_MUTED)
	_constants(&"MutedOutlinedLabel", {&"outline_size": OUTLINE_1PX[&"body"]})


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


func _chips_and_badges() -> void:
	var cap := Vector4i(3, 0, 3, 2)
	_chip_label(&"KeyCap", &"micro", UiPalette.TEXT, flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(1), cap))
	_chip_label(&"KeyCapAccent", &"micro", UiPalette.ACCENT, flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), cap))
	_chip_label(&"KeyCapDim", &"micro", UiPalette.TEXT_DIM, flat(UiPalette.INSET, UiPalette.BORDER, all4(1), cap))
	var badge := Vector4i(4, 0, 4, 2)
	for type: StringName in BADGES:
		var spec: Array = BADGES[type]
		_chip_label(type, &"micro_bold", spec[2], flat(spec[0], spec[1], all4(1), badge))
	_chip_label(&"ConditionChip", &"micro_bold", Color.WHITE, flat(UiPalette.INSET, Color.WHITE, all4(1), badge))
	var threat := Vector4i(3, 0, 3, 2)
	_chip_label(&"ThreatChip", &"micro_bold", UiPalette.DANGER, flat(UiPalette.INSET, UiPalette.DANGER, all4(1), threat))
	_chip_label(&"ThreatChipMuted", &"micro_bold", UiPalette.TEXT_MUTED,
			flat(UiPalette.INSET, UiPalette.BORDER, all4(1), threat))
	# (added) UI_DESIGN 22.4, 22.8: the "z?" chip of a suspicious enemy; the SNEAK chip and the target card's chip.
	_chip_label(&"ThreatChipSuspicious", &"micro_bold", UiPalette.SUSPICIOUS,
			flat(UiPalette.INSET, UiPalette.BORDER, all4(1), threat))
	_chip_label(&"SneakChip", &"micro_bold", UiPalette.SNEAK, flat(UiPalette.INSET, UiPalette.SNEAK, all4(1), badge))
	# (added) UI_DESIGN 34.1: the level badges.
	for type: StringName in LEVEL_BADGES:
		var tone_color: Color = LEVEL_BADGES[type]
		_chip_label(type, &"micro", tone_color, flat(UiPalette.INSET, tone_color, all4(1), threat))
	# (added, milestone 22 step 4) UI_DESIGN 34.1, 34.7: the quality's numeral in a slot's corner and at the right of an
	# item tooltip's title: micro text in text on a dark 1-px box.
	_chip_label(&"QualityPip", &"micro", UiPalette.TEXT, flat(UiPalette.INSET, UiPalette.BORDER_HI, all4(1),
			Vector4i(2, 0, 1, 1)))
	_chip_label(&"LethalChip", &"micro_bold", UiPalette.TEXT, flat(UiPalette.DANGER, _NONE, Vector4i.ZERO, threat))
	_chip_label(&"LethalChipCrit", &"micro_bold", UiPalette.VOID, flat(UiPalette.WARNING, _NONE, Vector4i.ZERO, threat))
	_panel(&"HintChip", flat(UiPalette.HINT_BG, UiPalette.BORDER_HI, all4(1), Vector4i(3, 0, 3, 2)))
	# (added, milestone 22 step 2) UI_DESIGN 34.6: the Daily card's ladder cells, the recommended one framed in accent.
	_panel(&"LadderCell", flat(_NONE, _NONE, Vector4i.ZERO, Vector4i(2, 1, 2, 1)))
	_panel(&"LadderCellYou", flat(UiPalette.INSET, UiPalette.ACCENT, all4(1), Vector4i(2, 1, 2, 1)))
	_variation(&"EdgeArrow", &"TextureRect")
	_colors(&"EdgeArrow", {&"danger": UiPalette.DANGER, &"warning": UiPalette.WARNING})


# --- 10.6 Tooltips, menus, toasts ----------------------------------------------------------------------------------


func _tooltips_and_menus() -> void:
	_panel(&"TipPanel", flat(UiPalette.TIP_BG, UiPalette.BORDER_HI, all4(1), Vector4i(8, 6, 8, 6)))
	_panel(&"TipComparePanel", flat(UiPalette.TIP_BG, UiPalette.BORDER, all4(1), Vector4i(8, 6, 8, 6)))
	_label(&"TipTitle", &"heading", UiPalette.TEXT)
	# (added) a title in a data colour (rarity, element, condition): drawn white and tinted by self_modulate.
	_label(&"TipTitleTinted", &"heading", Color.WHITE)
	_label(&"TipSubtitle", &"micro", UiPalette.TEXT_MUTED)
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
	_label(&"TipFooter", &"micro", UiPalette.TEXT_MUTED)
	_panel(&"MenuPanel", flat(UiPalette.MENU_BG, UiPalette.BORDER_HI, all4(1), all4(2)))
	_label(&"MenuHint", &"micro", UiPalette.TEXT_MUTED)
	# The 2-px top margin puts the micro baseline on the body baseline of the row (UI_DESIGN 4.23).
	theme.set_stylebox(&"normal", &"MenuHint", empty(Vector4i(0, 2, 0, 0)))
	_colors(&"MenuHint", {&"arrow_color": UiPalette.TEXT_MUTED})
	var toast := flat(UiPalette.TOAST_BG, UiPalette.BORDER, Vector4i(3, 1, 1, 1), Vector4i(10, 3, 8, 3))
	_panel(&"ToastPanel", toast)
	_colors(&"ToastPanel", {&"stripe": UiPalette.INFO})
	var kinds := {&"ToastInfo": UiPalette.INFO, &"ToastSuccess": UiPalette.SUCCESS, &"ToastWarning": UiPalette.WARNING,
			&"ToastDanger": UiPalette.DANGER, &"ToastTip": UiPalette.ACCENT}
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
		var edge := UiPalette.DANGER if error else UiPalette.BORDER
		# A LineEdit draws its focus box over its normal box: an accent ring would hide the error's danger border
		# exactly while the player types, so the error field's focus ring stays danger (the accent caret marks focus).
		_styles(type, {
			&"normal": flat(UiPalette.INSET, edge, all4(1), content),
			&"focus": ring(UiPalette.DANGER if error else UiPalette.ACCENT, 1, content),
			&"read_only": flat(UiPalette.PANEL, UiPalette.BORDER, all4(1), content),
		})
		_font(type, &"body")
		_colors(type, {&"font_color": UiPalette.TEXT, &"font_selected_color": UiPalette.TEXT,
				&"font_uneditable_color": UiPalette.TEXT_MUTED, &"font_placeholder_color": UiPalette.TEXT_DIM,
				&"font_outline_color": UiPalette.BORDER_LO, &"caret_color": UiPalette.ACCENT,
				&"selection_color": UiPalette.ACCENT_BG, &"clear_button_color": UiPalette.TEXT_MUTED,
				&"clear_button_color_pressed": UiPalette.ACCENT})
		_constants(type, {&"caret_width": 1, &"minimum_character_width": 2, &"outline_size": 0})
	for type: StringName in [&"CheckBox", &"PixelCheckBox"]:
		if type != &"CheckBox":
			_variation(type, &"CheckBox")
		_styles(type, {&"normal": empty(), &"pressed": empty(), &"hover": empty(), &"hover_pressed": empty(),
				&"disabled": empty(), &"focus": ring(UiPalette.ACCENT, 1)})
		_font(type, &"body")
		var colors := button_colors(UiPalette.TEXT)
		colors[&"checkbox_checked_color"] = UiPalette.ACCENT
		colors[&"checkbox_unchecked_color"] = UiPalette.BORDER_HI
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
	_colors(&"Spinner", {&"lit": UiPalette.TEXT_MUTED, &"unlit": UiPalette.BORDER})


# --- 13.15 The party (roadmap milestone 1, slice 5) ------------------------------------------------------------------


func _party() -> void:
	var badge := Vector4i(4, 0, 4, 2)
	for type: StringName in ORDER_CHIPS:
		var spec: Array = ORDER_CHIPS[type]
		_chip_label(type, &"micro_bold", spec[2], flat(spec[0], spec[1], all4(1), badge))
	# The sidebar's party frames: a custom-drawn Button; its colours name the portrait frame of each state.
	_button(&"PartyFrame", {
		&"normal": empty(),
		&"hover": flat(UiPalette.PANEL_HOVER, _NONE, Vector4i.ZERO),
		&"pressed": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, all4(1)),
		&"hover_pressed": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, all4(1)),
		&"disabled": empty(),
		&"focus": ring(UiPalette.ACCENT, 1),
	}, &"body", button_colors(UiPalette.TEXT))
	_colors(&"PartyFrame", {&"portrait_border": UiPalette.ALLY, &"portrait_border_low": UiPalette.DANGER,
			&"portrait_border_fallen": UiPalette.BORDER, &"name_color": UiPalette.TEXT,
			&"name_color_fallen": UiPalette.TEXT_MUTED})
	# The Character window's strip chips leave 28 px for the portrait crop; the orders menu's who cells do not.
	for spec: Array in [[&"PartyStripChip", Vector4i(28, 2, 6, 2)], [&"OrderWhoCell", Vector4i(4, 2, 4, 2)]]:
		var margins: Vector4i = spec[1]
		_button(spec[0], {
			&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), margins),
			&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), margins),
			&"pressed": flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), margins),
			&"hover_pressed": flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), margins),
			&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), margins),
			&"focus": ring(UiPalette.ACCENT, 1),
		}, &"body", button_colors(UiPalette.TEXT))
	_button(&"PartyCard", {
		&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1)),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1)),
		&"pressed": flat(UiPalette.PANEL_RAISED, UiPalette.ACCENT, all4(2)),
		&"hover_pressed": flat(UiPalette.PANEL_HOVER, UiPalette.ACCENT, all4(2)),
		&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1)),
		&"focus": ring(UiPalette.ACCENT, 1),
	}, &"body", button_colors(UiPalette.TEXT))
	var tile := Vector4i(6, 3, 6, 3)
	_button(&"RosterTile", {
		&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), tile),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), tile),
		&"pressed": flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), tile),
		&"hover_pressed": flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), tile),
		&"disabled": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), tile),
		&"focus": ring(UiPalette.ACCENT, 1, tile),
	}, &"body", button_colors(UiPalette.TEXT))
	# The dashed tiles (Guild applicants, Go solo): a dim frame stands in for the dashes until the pixel-art skin.
	_button(&"RosterTileDashed", {
		&"normal": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), tile),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), tile),
		&"pressed": flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), tile),
		&"hover_pressed": flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, all4(1), tile),
		&"disabled": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), tile),
		&"focus": ring(UiPalette.ACCENT, 1, tile),
	}, &"body", button_colors(UiPalette.TEXT_MUTED))
	# (added, UI_DESIGN 14.4, 14.9) the Market's goods tiles and list rows.
	var goods := Vector4i(3, 3, 3, 3)
	_button(&"GoodsTile", {
		&"normal": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), goods),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), goods),
		&"pressed": flat(UiPalette.ACCENT_TILE, UiPalette.ACCENT, all4(2), goods),
		&"hover_pressed": flat(UiPalette.ACCENT_TILE, UiPalette.ACCENT, all4(2), goods),
		&"disabled": flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), goods),
		&"focus": ring(UiPalette.ACCENT, 1, goods),
	}, &"body", button_colors(UiPalette.TEXT))
	# The reserved slot left behind (step 2): a dim frame stands in for the dashes until the pixel-art skin.
	_button(&"GoodsTileDashed", {
		&"normal": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), goods),
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.BORDER_HI, all4(1), goods),
		&"pressed": flat(UiPalette.ACCENT_TILE, UiPalette.ACCENT, all4(2), goods),
		&"hover_pressed": flat(UiPalette.ACCENT_TILE, UiPalette.ACCENT, all4(2), goods),
		&"disabled": flat(UiPalette.INSET, UiPalette.BORDER, all4(1), goods),
		&"focus": ring(UiPalette.ACCENT, 1, goods),
	}, &"body", button_colors(UiPalette.TEXT_MUTED))
	var market_row := Vector4i(4, 0, 4, 1)
	var divider := flat(_NONE, UiPalette.PANEL_HOVER, Vector4i(0, 0, 0, 1), market_row)
	var chosen := flat(UiPalette.ACCENT_BG, UiPalette.ACCENT, Vector4i(2, 0, 0, 1), Vector4i(2, 0, 4, 1))
	_button(&"MarketRow", {
		&"normal": divider,
		&"hover": flat(UiPalette.PANEL_HOVER, UiPalette.PANEL_HOVER, Vector4i(0, 0, 0, 1), market_row),
		&"pressed": chosen, &"hover_pressed": chosen,
		&"disabled": divider,
		&"focus": empty(market_row),
	}, &"body", button_colors(UiPalette.TEXT))
	_panel(&"PayrollBox", flat(UiPalette.PANEL_RAISED, UiPalette.BORDER, all4(1), Vector4i(8, 6, 8, 6)))
	_panel(&"PayrollBoxShort", flat(UiPalette.PANEL_RAISED, UiPalette.DANGER, all4(1), Vector4i(8, 6, 8, 6)))
	# (added, UI_DESIGN 15.5, 15.8) the HUD's bout strip.
	_panel(&"BoutStrip", flat(Color(UiPalette.PANEL, 0.92), UiPalette.BORDER, all4(1), Vector4i(6, 2, 6, 2)))
