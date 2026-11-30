class_name UiPalette
extends RefCounted
## The colour tokens of the skin (UI_DESIGN 9.1-9.3, Torchlit Stone 31.2): the single place where the UI's colours are
## written down, so no other script holds a colour literal (DECISIONS U8). tools/build_theme.gd turns these tokens
## into the Theme (ui/theme/game_theme.tres); controls then read their colours from the Theme through their type
## variation. Code that draws outside a Control (the world overlays, the minimap, floating text) or builds rich text
## (tooltip rows, log lines) reads the tokens here. A pixel-art skin keeps the token names and may change the values
## (then run tools/build_theme.gd again).
##
## Data colours (rarity, element, condition) come from content (GameConfig.rarity, ElementDef.number_color,
## ConditionDef.color; UI_DESIGN 9.2). The defaults below only stand in where no content is at hand (the UI gallery,
## tests, an unknown id). Never instantiated.

# --- 9.1 Palette ---------------------------------------------------------------------------------------------------

## Clear colour, unexplored cells, scrims, boot and summary backgrounds.
const VOID := Color("#0C0B10")
## Sidebar, windows, dialogs (Torchlit Stone: the grained panel fill, its specks [constant GRAIN_LIGHT] and
## [constant GRAIN_DARK]).
const PANEL := Color("#1B181F")
## Cards, tooltips.
const PANEL_RAISED := Color("#1D1A22")
## Hovered buttons and rows.
const PANEL_HOVER := Color("#37313F")
## Wells: log, slots, bar backs, fields (their bevel: [constant INSET_SHADOW] top and left, [constant INSET_LIGHT]
## bottom and right).
const INSET := Color("#0F0D12")
## A frame's body (stone mid), separators.
const BORDER := Color("#3A3443")
## The lit bevel (stone high); hover and pressed frames, the minimap's view rectangle.
const BORDER_HI := Color("#5B5363")
## Outlines, text outlines and enemy bar frames.
const BORDER_LO := Color("#07060A")
## The shadowed bevel (stone low; UI_DESIGN 31.2).
const STONE_LO := Color("#24202A")
## Addition (the user's request of 2026-11-13; DECISIONS LB1): a hidden page's pitch-black silhouette, the Library's
## shrouded enemies (a picture's modulate: every texel black, its shape kept).
const SILHOUETTE := Color("#000000")
## Brass: rivets, end caps, header diamonds (UI_DESIGN 31.2).
const BRASS := Color("#B88A3E")
## Brass, lit.
const BRASS_HI := Color("#F0CF7C")
## Brass, shadowed.
const BRASS_LO := Color("#6A4719")
## Window titles and section headers (UI_DESIGN 31.2).
const TITLE_TEXT := Color("#E9C97E")
## Primary text (parchment).
const TEXT := Color("#EDE4D0")
## Secondary text, summaries, hints (a warm grey, about 6.7:1 on [constant PANEL]).
const TEXT_MUTED := Color("#A89F92")
## Disabled text, placeholders, empty-slot captions (never for instructions).
const TEXT_DIM := Color("#6E665F")
## The warm glow: the focused main-menu button's dither, the Bag doll's light (UI_DESIGN 31.2, 31.5).
const GLOW := Color("#FF9A3C")
## Keyboard focus and cursors, selection, the Active slot, the travel cursor and path, points to spend.
const ACCENT := Color("#F2C14E")
## The accent at 18 %: selected row fill, stash-mode strip.
const ACCENT_BG := Color("#F2C14E2E")
## Saved, positive deltas, valid drops, Ready.
const SUCCESS := Color("#7BD66A")
## Rejections, stop reasons, cautions, practice runs.
const WARNING := Color("#F0943C")
## Errors, destructive buttons, negative deltas, low HP, invalid drops, KILL, threats.
const DANGER := Color("#E25544")
## System notes, the interact tint.
const INFO := Color("#8FC8FF")
## Health fill.
const HP := Color("#D8463C")
## The empty part of the health bar.
const HP_BACK := Color("#4A1A1A")
## The recent-loss segment of the health bar.
const HP_GHOST := Color("#F08A70")
## The threatened part of the health bar (stripes).
const HP_THREAT := Color("#FFD2C8")
## Mana fill.
const MANA := Color("#4A86E8")
## The empty part of the mana bar and the no-mana veil.
const MANA_BACK := Color("#172748")
## Mana regeneration pips.
const MANA_PIP := Color("#9CC2FF")
## The mana a hovered or aimed cast would spend.
const MANA_COST := Color("#C2D7FF")
## XP bar and XP texts.
const XP := Color("#B693FF")
## The empty part of the XP bar.
const XP_BACK := Color("#241F33")
## Gold amounts, WARDED.
const GOLD := Color("#FFE27A")
## Guarded, BLOCKED (Unity's aura hue).
const GUARD := Color("#66B3FF")
## Heal numbers and gains (Unity's heal green).
const HEAL := Color("#66FF66")
## Tooltip lines: stat grants.
const TIP_STAT := Color("#9CC9FF")
## Tooltip lines: granted and basic skills.
const TIP_SKILL := Color("#CDB4FF")
## Tooltip lines: passives.
const TIP_PASSIVE := Color("#FFCB80")
## Tooltip lines: what using the item does.
const TIP_USE := Color("#9CFF9C")
## Targeting range in sight (Unity's (0.3, 0.6, 1, 0.18)).
const RANGE := Color("#4D99FF2E")
## The targeting range's outer edge.
const RANGE_EDGE := Color("#8FC8FFCC")
## Threat cells (danger map, threat zone).
const THREAT := Color("#FF3B302E")
## Modulate of explored cells out of view (fog of war).
const FOG_SEEN := Color(0.45, 0.43, 0.52)
## Modulate of corpses (Unity).
const CORPSE := Color(0.5, 0.5, 0.55)
## Minimap: explored floor out of view.
const MM_FLOOR := Color("#2B2838")
## Minimap: floor in view.
const MM_FLOOR_LIT := Color("#3E3A50")
## Minimap: explored wall out of view.
const MM_WALL := Color("#575069")
## Minimap: wall in view.
const MM_WALL_LIT := Color("#7A7290")
## Minimap marker: the hero.
const MM_PLAYER := Color("#FFFFFF")
## Minimap marker: hostiles in view.
const MM_ENEMY := Color("#E25544")
## Minimap marker: the stairs down. Violet, not the accent: the accent's yellow was hard to tell from the chests'
## gold on the map's 16-px and the minimap's 3-px squares, and it is the travel cursor's colour (wave-4 integration;
## UI_DESIGN 9.1 amendment requested). The stairs stand apart from every other map colour for normal vision and the
## red-green deficiencies alike.
const MM_STAIRS := Color("#8C4DFF")
## Minimap marker: the exit door.
const MM_EXIT := Color("#7BD66A")
## Minimap marker: chests and the hoard chest.
const MM_CHEST := Color("#FFE27A")
## Minimap marker: the stash chest.
const MM_STASH := Color("#66B3FF")
## Minimap marker: item piles in view.
const MM_ITEM := Color("#E9E5D9")
## Guild members (UI_DESIGN 13.1): their names in the log and toasts, portrait frames, the map ring, the Follow and
## Last party chips. Stays apart from success and guard (CIELAB distance above 30).
const ALLY := Color("#5ED6C2")
## The fill of the Follow and Last party chips.
const ALLY_BACK := Color("#163A35")
## Minimap marker: guild members.
const MM_ALLY := Color("#5ED6C2")
## Addition (UI_DESIGN 25.1): minimap and map marker of a seen, unused encounter's prop (the xp hue); a used one is
## drawn in [constant TEXT_DIM].
const MM_ENCOUNTER := Color("#B693FF")
## Addition (UI_DESIGN 26.1): minimap and map marker of a seen, unopened champion door (the danger hue).
const MM_CHAMPION := Color("#E25544")
## The Epic chip's fill (UI_DESIGN 14.9: EPIC IN STOCK, AN EPIC: ABOUT 1 DAY IN 5).
const EPIC_BACK := Color("#2A1838")
## The Epic chip's text.
const EPIC_TEXT := Color("#C98BEB")
## A selected goods tile's fill (UI_DESIGN 14.4, 14.9).
const ACCENT_TILE := Color("#2A2512")
## The Novice chip's fill (UI_DESIGN 15.1; its text is SUCCESS).
const NOVICE_BACK := Color("#1E4A26")
## The Veteran chip's fill (UI_DESIGN 15.1; its text is INFO).
const VETERAN_BACK := Color("#1C3150")
## An arena drawing's walls (UI_DESIGN 15.1).
const ARENA_WALL := Color("#2E2820")
## An arena drawing's sand.
const ARENA_SAND := Color("#7A6A48")
## An arena drawing's columns and raised cells (the dais, the low walls).
const ARENA_RAISED := Color("#4A4036")
## The SPOUSE chip's text and the sheet's married line (UI_DESIGN 16.1). Stays apart from danger, the danger chips' text
## and xp (CIELAB distance above 30).
const SPOUSE := Color("#FF8FD0")
## The SPOUSE chip's fill.
const SPOUSE_BACK := Color("#3F1835")
## Stealth (UI_DESIGN 22.1): the SNEAK chip, the target card's "SNEAK ×2" and the sneak attack's popup (core:
## Stealth.SNEAK_COLOR).
const SNEAK := Color("#9AA8E6")
## Stealth (UI_DESIGN 22.1): a suspicious enemy's awareness stripe, its "z?" chip, the "?" of suspicion and the word
## "Suspicious" (core: EnemyBrain.SUSPICIOUS_COLOR).
const SUSPICIOUS := Color("#D8C25A")
## Levels (UI_DESIGN 34.1; DECISIONS LV6): a level 10 or more below the hero (no XP): [constant TEXT_MUTED]'s grey.
const GAP_TRIVIAL := Color("#A89F92")
## Levels (34.1): 4 to 9 below: [constant SUCCESS]'s green.
const GAP_EASY := Color("#7BD66A")
## Levels (34.1): within 3: a warm lemon yellow, apart from [constant GOLD], [constant ACCENT] and
## [constant SUSPICIOUS].
const GAP_EVEN := Color("#E8DC3C")
## Levels (34.1): 4 to 6 above: [constant WARNING]'s orange.
const GAP_HARD := Color("#F0943C")
## Levels (34.1): 7 to 10 above, and "Lv ??": [constant DANGER]'s red.
const GAP_DEADLY := Color("#E25544")

# --- Literal fills of UI_DESIGN 9.1 and 10 that are not named tokens ------------------------------------------------

## Tooltip and target-card fill (inset at 96 %).
const TIP_BG := Color("#0F0D12F5")
## Context-menu fill (#15131A at 98 %).
const MENU_BG := Color("#15131AFA")
## Modal scrim (void at 70 %).
const SCRIM := Color("#0C0B10B3")
## Dark modal scrim (void at 85 %).
const SCRIM_DARK := Color("#0C0B10D9")
## Toast fill (panel at 95 %).
const TOAST_BG := Color("#1B181FF2")
## Feature-chip fill (panel at 92 %).
const CHIP_BG := Color("#1B181FEB")
## Hint-chip and floor-banner fill (void at 85 %).
const HINT_BG := Color("#0C0B10D9")
## Slot key chips (void at 80 %).
const KEY_CHIP := Color("#0C0B10CC")
## Cooldown veil (void at 60 %).
const VEIL := Color("#0C0B1099")
## No-mana veil (mana_back at 55 %).
const MANA_VEIL := Color("#1727488C")
## Mini HP bar and enemy world bar back (void at 60 %, Unity's 60 % black).
const BAR_BACK := Color("#0C0B1099")
## Valid drop fill (success at 12 %).
const DROP_VALID_BG := Color("#7BD66A1F")
## Invalid drop fill (danger at 12 %).
const DROP_INVALID_BG := Color("#E255441F")
## Hold-to-confirm fill (danger at 60 %).
const HOLD_FILL := Color("#E2554499")
## Primary button fill, hover and pressed fills.
const PRIMARY_BG := Color("#3A3016")
## Primary button hover fill.
const PRIMARY_HOVER := Color("#4A3D1A")
## Primary button pressed fill.
const PRIMARY_PRESSED := Color("#2A230F")
## Danger button fill.
const DANGER_BG := Color("#3B1216")
## Danger button hover fill.
const DANGER_HOVER := Color("#4E171C")
## Danger button pressed fill.
const DANGER_PRESSED := Color("#2A0D10")
## Danger button text.
const DANGER_TEXT := Color("#FFB3AA")
## Badge fill: DAILY.
const BADGE_DAILY := Color("#4E4219")
## Badge fill: ONLINE, DONE and NEW.
const BADGE_ONLINE := Color("#1E4A26")
## Badge fill: OFFLINE.
const BADGE_OFFLINE := Color("#2B2838")
## Badge fill: RANDOM.
const BADGE_RANDOM := Color("#1C3150")
## Badge fill: IRONMAN (with a danger border).
const BADGE_IRONMAN := Color("#5A1E1E")
## Badge text: IRONMAN.
const BADGE_IRONMAN_TEXT := Color("#FFD0C8")
## Badge fill: PRACTICE.
const BADGE_PRACTICE := Color("#4A3415")
## Badge fill: SUMMONED.
const BADGE_SUMMONED := Color("#33223D")
## Badge text: SUMMONED.
const BADGE_SUMMONED_TEXT := Color("#D9B8FF")

# --- Torchlit Stone: the literal colours of UI_DESIGN 31.2 and 31.3 the skin painter draws with ---------------------
# (tools/theme/stone_painter.gd; DECISIONS SK5, SK6). Kept here so a colours-only reskin still reaches every texture.

## A panel's light grain specks (on [constant PANEL]; other fills take the same offsets).
const GRAIN_LIGHT := Color("#211E26")
## A panel's dark grain specks.
const GRAIN_DARK := Color("#151318")
## The innermost ring of a carved window frame (ring 4).
const FRAME_INNER := Color("#0D0B10")
## A well's shadowed bevel (top and left).
const INSET_SHADOW := Color("#060508")
## A well's lit bevel (bottom and right).
const INSET_LIGHT := Color("#2A2630")
## A button's fill (its lower half 8 % darker).
const BUTTON_FILL := Color("#2B2731")
## A button's lit bevel (top and left).
const BUTTON_BEVEL_HI := Color("#4A4353")
## A button's shadowed bevel (bottom and right).
const BUTTON_BEVEL_LO := Color("#17151B")
## A hovered button's lit bevel (its fill is [constant PANEL_HOVER]).
const BUTTON_HOVER_BEVEL := Color("#625A6D")
## A pressed button's fill (the bevel reversed).
const BUTTON_PRESSED := Color("#1C1A21")
## The window title bar's lit top line.
const TITLE_SLAB_LIGHT := Color("#514A59")
## The window title bar's slab, top of its 3-step dither.
const TITLE_SLAB_TOP := Color("#2B2632")
## The window title bar's slab, bottom of its 3-step dither.
const TITLE_SLAB_BOTTOM := Color("#211D27")
## Addition (milestone 18 step 3, UI_DESIGN 31.3): the hard shadow windows and dialogs drop 3 px to the bottom right,
## black at 55 %.
const WINDOW_SHADOW := Color8(0, 0, 0, 140)
## Addition (UI_DESIGN 31.5): the logo's "DAILY", its gold ramp from the top of the letters to the bottom.
const LOGO_GOLD: Array[Color] = [Color("#FFF3B8"), Color("#F6C64A"), Color("#D8802A")]
## The gold letters' 3-px extrusion, the row nearest the letter first.
const LOGO_GOLD_DEPTH: Array[Color] = [Color("#8A4614"), Color("#62300D"), Color("#3D1D08")]
## The logo's "DUNGEON", its stone ramp from the top of the letters to the bottom.
const LOGO_STONE: Array[Color] = [Color("#FFFFFF"), Color("#E6DFD0"), Color("#A99F90")]
## The stone letters' 3-px extrusion, the row nearest the letter first.
const LOGO_STONE_DEPTH: Array[Color] = [Color("#5D5664"), Color("#433D4A"), Color("#2A2630")]

# --- 9.3 World overlays (Unity's highlight colours) -----------------------------------------------------------------

## Move highlight tint.
const MOVE_HINT := Color(0.8, 0.8, 0.3, 0.30)
## Attack highlight tint.
const ATTACK_HINT := Color(1.0, 0.25, 0.25, 0.40)
## Interact highlight tint.
const INTERACT_HINT := Color(0.3, 0.6, 1.0, 0.40)
## The Guarded aura tint.
const GUARD_AURA := Color(0.4, 0.7, 1.0, 0.45)

# --- 9.2 Data colour defaults (content owns the real values) --------------------------------------------------------

## Rarity colours indexed by Enums.Rarity (Unity's palette, the RarityPalette defaults).
const RARITY: Array[Color] = [
	Color(0.70, 0.70, 0.70),
	Color(0.30, 0.80, 0.30),
	Color(0.30, 0.55, 0.95),
	Color(0.70, 0.35, 0.90),
	Color(1.00, 0.60, 0.10),
]
## Element number colours by element id.
const ELEMENTS := {
	&"element.slashing": Color(0.9, 0.9, 0.9),
	&"element.fire": Color(1.0, 0.5, 0.1),
	&"element.cold": Color(0.5, 0.8, 1.0),
	&"element.poison": Color(0.45, 0.85, 0.3),
	&"element.shadow": Color(0.55, 0.4, 0.8),
}
## Addition (2026-11-14, DECISIONS UL3; UI_DESIGN 40.3): the text colour of a line about each damage element, lighter
## than the numbers where those read dark on the panel; fire is the red the user asked for ("fire resistance needs to
## be written in red").
const ELEMENT_TEXT := {
	&"element.slashing": Color("#D9D4CA"),
	&"element.fire": Color("#FF5B3D"),
	&"element.cold": Color("#80CCFF"),
	&"element.lightning": Color("#FFE24D"),
	&"element.poison": Color("#7BDB55"),
	&"element.shadow": Color("#B08CF0"),
	&"element.holy": Color("#FFF0A8"),
}
## Addition (DECISIONS UL3; UI_DESIGN 40.3): the text colour of a line about each stat, by StatDef id, matching its icon
## (StatIcons): the body's stats warm, the mind's cool, the defences steel, luck gold.
const STATS := {
	&"stat.attack": Color("#FF9466"),
	&"stat.str": Color("#FF7A52"),
	&"stat.dex": Color("#8EDB6A"),
	&"stat.int": Color("#6CC4FF"),
	&"stat.wil": Color("#B79BFF"),
	&"stat.vit": Color("#B8E05C"),
	&"stat.maxhp": Color("#FF6B60"),
	&"stat.maxmana": Color("#8AA8FF"),
	&"stat.spell_power": Color("#E08CFF"),
	&"stat.armour": Color("#C9C4BA"),
	&"stat.evasion": Color("#CFE6EE"),
	&"stat.crit": Color("#FFD45C"),
	&"stat.crit_damage": Color("#FFAE4A"),
	&"stat.mana_regen": Color("#9CC2FF"),
	&"stat.hp_regen": Color("#8EE08E"),
	&"stat.sneak": Color("#9AA8E6"),
	&"stat.gold_find": Color("#FFE27A"),
}
## Addition (DECISIONS UL3): a resistance to every element.
const RESIST_ALL := Color("#8FC8FF")
## Condition colours by condition id (UI_DESIGN 9.2).
const CONDITIONS := {
	&"cond.burn": Color(1.0, 0.5, 0.1),
	&"cond.poisoned": Color(0.45, 0.85, 0.3),
	&"cond.weakened": Color(0.78, 0.66, 0.43),
	&"cond.shield": Color(0.4, 0.7, 1.0),
	&"cond.enraged": Color(1.0, 0.35, 0.29),
	&"cond.taunted": Color(0.94, 0.45, 0.3),
}

# --- Tones ----------------------------------------------------------------------------------------------------------

## Log tone: combat lines.
const TONE_COMBAT := &"combat"
## Log tone: damage to you, your death, harmful conditions on you, being noticed.
const TONE_DANGER := &"danger"
## Log tone: loot.
const TONE_LOOT := &"loot"
## Log and toast tone: system information.
const TONE_INFO := &"info"
## Log tone: XP and level-ups.
const TONE_PROGRESS := &"progress"
## Log and toast tone: rejections and stop reasons (the lines the UI writes).
const TONE_WARNING := &"warning"
## Toast tone: a success (saved, auto-placed skills, level-ups).
const TONE_SUCCESS := &"success"
## Toast tone: a one-time tip.
const TONE_TIP := &"tip"
## Toast tone: a system note ("Seed copied.", scale changes): info colours, a longer hold.
const TONE_SYSTEM := &"system"
## Text tone: secondary text.
const TONE_MUTED := &"muted"
## Text tone: disabled text.
const TONE_DIM := &"dim"
## Text tone: the accent.
const TONE_ACCENT := &"accent"
## Text tone: gold amounts.
const TONE_GOLD := &"gold"
## Text tone: XP amounts.
const TONE_XP := &"xp"

## The colour of every tone (UI_DESIGN 8.5 rule 7, 4.21).
const TONES := {
	&"combat": TEXT,
	&"danger": DANGER,
	&"loot": GOLD,
	&"info": INFO,
	&"progress": XP,
	&"warning": WARNING,
	&"success": SUCCESS,
	&"tip": ACCENT,
	&"system": INFO,
	&"muted": TEXT_MUTED,
	&"dim": TEXT_DIM,
	&"accent": ACCENT,
	&"gold": GOLD,
	&"xp": XP,
	&"text": TEXT,
}

## Every named token of 9.1 by its lower-case name (the names UI_DESIGN uses), for lookups by name.
const TOKENS := {
	&"void": VOID, &"panel": PANEL, &"panel_raised": PANEL_RAISED, &"panel_hover": PANEL_HOVER, &"inset": INSET,
	&"border": BORDER, &"border_hi": BORDER_HI, &"border_lo": BORDER_LO, &"silhouette": SILHOUETTE,
	&"stone_lo": STONE_LO, &"brass": BRASS, &"brass_hi": BRASS_HI, &"brass_lo": BRASS_LO, &"title_text": TITLE_TEXT, &"glow": GLOW, &"text": TEXT,
	&"text_muted": TEXT_MUTED, &"text_dim": TEXT_DIM, &"accent": ACCENT, &"accent_bg": ACCENT_BG, &"success": SUCCESS,
	&"warning": WARNING, &"danger": DANGER, &"info": INFO, &"hp": HP, &"hp_back": HP_BACK, &"hp_ghost": HP_GHOST,
	&"hp_threat": HP_THREAT, &"mana": MANA, &"mana_back": MANA_BACK, &"mana_pip": MANA_PIP, &"mana_cost": MANA_COST,
	&"xp": XP, &"xp_back": XP_BACK, &"gold": GOLD, &"guard": GUARD, &"heal": HEAL, &"tip_stat": TIP_STAT,
	&"tip_skill": TIP_SKILL, &"tip_passive": TIP_PASSIVE, &"tip_use": TIP_USE, &"range": RANGE,
	&"range_edge": RANGE_EDGE, &"threat": THREAT, &"fog_seen": FOG_SEEN, &"corpse": CORPSE, &"mm_floor": MM_FLOOR,
	&"mm_floor_lit": MM_FLOOR_LIT, &"mm_wall": MM_WALL, &"mm_wall_lit": MM_WALL_LIT, &"mm_player": MM_PLAYER,
	&"mm_enemy": MM_ENEMY, &"mm_stairs": MM_STAIRS, &"mm_exit": MM_EXIT, &"mm_chest": MM_CHEST,
	&"mm_stash": MM_STASH, &"mm_item": MM_ITEM, &"ally": ALLY, &"ally_back": ALLY_BACK, &"mm_ally": MM_ALLY,
	&"epic_back": EPIC_BACK, &"epic_text": EPIC_TEXT, &"accent_tile": ACCENT_TILE,
	&"novice_back": NOVICE_BACK, &"veteran_back": VETERAN_BACK, &"arena_wall": ARENA_WALL, &"arena_sand": ARENA_SAND,
	&"arena_raised": ARENA_RAISED, &"spouse": SPOUSE, &"spouse_back": SPOUSE_BACK, &"sneak": SNEAK,
	&"suspicious": SUSPICIOUS, &"mm_encounter": MM_ENCOUNTER, &"mm_champion": MM_CHAMPION,
	&"gap_trivial": GAP_TRIVIAL, &"gap_easy": GAP_EASY, &"gap_even": GAP_EVEN, &"gap_hard": GAP_HARD,
	&"gap_deadly": GAP_DEADLY,
}


## The token named [param token] ([code]&"accent"[/code], [code]&"text_muted"[/code]...), else [param fallback].
static func color(token: StringName, fallback: Color = TEXT) -> Color:
	return TOKENS.get(token, fallback)


## The colour of [param tone] (a log tone, a toast tone or a text tone such as [code]&"muted"[/code]), else
## [constant TEXT].
static func tone(tone_name: StringName) -> Color:
	return TONES.get(tone_name, TEXT)


## The default colour of rarity [param r] ([enum Enums.Rarity]); an unknown rarity reads as Common, like
## RarityPalette.color_for. Prefer [code]GameConfig.rarity[/code] when the content is loaded.
static func rarity(r: int) -> Color:
	if r >= 0 and r < RARITY.size():
		return RARITY[r]
	return RARITY[0]


## The default number colour of the element [param element_id], else [constant TEXT]. Prefer
## [code]ElementDef.number_color[/code].
static func element(element_id: StringName) -> Color:
	return ELEMENTS.get(element_id, TEXT)


## Addition (DECISIONS UL3): the text colour of a line about element [param element_id] ([constant ELEMENT_TEXT]), else
## [param fallback].
static func element_text(element_id: StringName, fallback: Color = TIP_PASSIVE) -> Color:
	return ELEMENT_TEXT.get(element_id, fallback)


## Addition (DECISIONS UL3): the text colour of a line about stat [param stat_id] ([constant STATS]), else
## [param fallback].
static func stat(stat_id: StringName, fallback: Color = TIP_STAT) -> Color:
	return STATS.get(stat_id, fallback)


## The default colour of the condition [param condition_id], else [constant TEXT]. Prefer [code]ConditionDef.color[/code].
static func condition(condition_id: StringName) -> Color:
	return CONDITIONS.get(condition_id, TEXT)


## [param c] as an opaque or alpha hex string for BBCode ([code]#ede4d0[/code], [code]#f2c14e2e[/code]).
static func hex(c: Color) -> String:
	return "#" + c.to_html(c.a < 1.0)


## The colour of a signed change: [constant SUCCESS] for an increase, [constant DANGER] for a decrease, [constant TEXT]
## for none (UI_DESIGN 5.5).
static func delta(change: float) -> Color:
	if change > 0.0:
		return SUCCESS
	if change < 0.0:
		return DANGER
	return TEXT
