class_name UiPalette
extends RefCounted
## The colour tokens of the skin: the single place where the UI's colours are written down, so no other script holds a
## colour literal (DD DECISIONS U8). tools/build_theme.gd turns these tokens into the Theme (ui/theme/game_theme.tres);
## controls then read their colours from the Theme through their type variation. Code that draws outside a Control
## (the world overlays, the minimap, floating text) or builds rich text (tooltip rows, log lines) reads the tokens here.
## A reskin keeps the token names and may change the values (then run tools/build_theme.gd again).
##
## Phase C1 (GDD §17.6, §15.1): the values are Boss Extermination's Kelp & Coral theme (the user's theme R, chosen
## 2026-11-28; reference implementation mockups/themes/theme-dark.css with theme-dark3.css's .theme-abyssgr): green
## deep-water panels, thin rounded frames with a faint inner glow, coral-red highlights and mint titles. The first
## section holds the GDD's tokens under their GDD names (STAGE, PANEL, INSET, TRACK, LINE, LINE_2, BEVEL_HI, BEVEL_LO,
## GLOW, TEXT, TEXT_DIM, TITLE, ACCENT, ON_ACCENT, ACCENT_2, HP, ENERGY, MANA, XP, WARN, DANGER and HOSTILE); DD's token
## names the inherited code reads (VOID, BORDER, BORDER_HI, TEXT_MUTED, WARNING...) follow as aliases or in-between
## shades of them, so every DD widget wears the new skin without a script change.
##
## Data colours (rarity, element, condition, the boss colours of content) come from content (GameConfig.rarity,
## ElementDef.number_color, ConditionDef.color, BossDef.color; UI_DESIGN 9.2). The defaults below only stand in where no
## content is at hand (the UI gallery, tests, an unknown id). Every meaning colour keeps its GDD value: the coral accent
## never marks a threat, and danger red always comes with a word, stripe or shape (GDD §17.6's colour guard, §15.8).
## Never instantiated.

# --- Kelp & Coral: the GDD's tokens (GDD §17.6) ----------------------------------------------------------------------

## The screen background, darkest: the clear colour, the menus' backdrop under its vignette (GDD §15.1, §17.6).
const STAGE := Color("#040C08")
## Panels, windows, the sidebar: the speckled deep-water fill (the 64-px texture is drawn over it).
const PANEL := Color("#08160F")
## Insets: slots, wells, fields (flat, no texture).
const INSET := Color("#040D08")
## Bar troughs.
const TRACK := Color("#020A05")
## Frames: the 1-px hairline of every panel, card and button.
const LINE := Color("#1F5236")
## Inner rules: slot, bar, tab and inset edges, separators.
const LINE_2 := Color("#12321F")
## The pixel bevel's lit edge (top and left): mint at 16 %.
const BEVEL_HI := Color8(130, 240, 160, 41)
## The pixel bevel's shadowed edge (bottom and right).
const BEVEL_LO := Color("#020604")
## The 16-px inner glow of panels and cards: mint at 7 % (strongest at the frame).
const GLOW := Color8(130, 240, 160, 18)
## Body text.
const TEXT := Color("#D3EADB")
## Secondary text, captions, micro text, disabled text.
const TEXT_DIM := Color("#6F9880")
## Headings (Doto at 13).
const TITLE := Color("#E6F6EA")
## Coral: focus, selection, section heads, level chips, the hovered slot, primary buttons, quest items. Never a threat.
const ACCENT := Color("#FF6E66")
## Text and marks on a coral fill (the primary button's label).
const ON_ACCENT := Color("#1A0405")
## Mint: display titles and the active tab.
const ACCENT_2 := Color("#8EF0A8")
## Health fill.
const HP := Color("#E0606A")
## Energy fill: the theme's palette table and reference implementation (§15.1 and §17.6's "Changed or added" table give
## #E8B03A: docs/build/status/c1_theme.md).
const ENERGY := Color("#E9C46A")
## Mana fill (as DD).
const MANA := Color("#4A86E8")
## XP fill and XP texts.
const XP := Color("#8FA6FF")
## Warnings: rejections, stop reasons, cautions, Evading, the 75 % corruption text.
const WARN := Color("#F0C46A")
## Errors, destructive buttons, negative deltas, low HP, invalid drops, KILL, threats; the hostile disposition. Always
## with a word, stripe or shape.
const DANGER := Color("#E25544")
## The hostile and provoked disposition (the plates, In-view stripes and chips): danger's red (GDD §15.1, §17.3).
const HOSTILE := DANGER

# --- Kelp & Coral: the parts' literal shades (GDD §17.6; theme-dark.css) ---------------------------------------------

## The primary button's lit bevel (white at 35 %, top and left).
const PRIMARY_BEVEL_HI := Color(1.0, 1.0, 1.0, 0.35)
## The primary button's shadowed bevel (black at 35 %, bottom and right).
const PRIMARY_BEVEL_LO := Color(0.0, 0.0, 0.0, 0.35)
## An inset's shadowed bevel (top and left, black at 55 %; its lit bevel is [constant BEVEL_HI] at the bottom right).
const INSET_SHADE := Color(0.0, 0.0, 0.0, 0.55)
## A bar fill's 1-px light top line (white at 25 %).
const BAR_LIGHT := Color(1.0, 1.0, 1.0, 0.25)
## A bar fill's 1-px dark bottom line (black at 30 %).
const BAR_SHADE := Color(0.0, 0.0, 0.0, 0.30)
## The sidebar's darkening over the panel texture (black at 22 %).
const SIDEBAR_SHADE := Color(0.0, 0.0, 0.0, 0.22)
## The sidebar edge's dark middle line (black at 60 %; the hairline outside it, the lit bevel inside).
const SIDEBAR_EDGE := Color(0.0, 0.0, 0.0, 0.60)
## The screen backdrop's vignette at its corners (black at 55 %, clear inside 30 % of the radius).
const VIGNETTE := Color(0.0, 0.0, 0.0, 0.55)
## The objective tracker's rows: a fade from this fill (stage green at 90 %) to clear, left to right.
const TRACKER_BG := Color8(4, 14, 9, 230)
## A tinted chip's fill: its colour at this share (theme-dark.css .chip.danger: 16 %).
const CHIP_TINT := 0.16
## A selected card's outer glow: its colour at this share, 12 px wide.
const SELECTED_GLOW := 0.30

# --- Boss Extermination's meaning colours (GDD §12.1, §15.1, §17.3, §17.6) ------------------------------------------

## Morvath's colour (GDD §12.1 `color`, §17 decision 3).
const BOSS_MORVATH := Color("#3BA7B5")
## Glacius's colour.
const BOSS_GLACIUS := Color("#8FE6FF")
## Pyraxis's colour.
const BOSS_PYRAXIS := Color("#FF7A1F")
## The Gleaming One's gold.
const BOSS_GLEAMING := Color("#F7D25C")
## The Gleaming One's violet accent (its BossDef.accent_color).
const BOSS_GLEAMING_ACCENT := Color("#9A6BFF")
## The boss colours by the boss's short key (the palette tokens' names, GDD §17.9's `<boss>`).
const BOSS_COLORS := {
	&"morvath": BOSS_MORVATH, &"glacius": BOSS_GLACIUS, &"pyraxis": BOSS_PYRAXIS, &"gleaming": BOSS_GLEAMING,
}
## The hostile and provoked disposition's colour (GDD §15.1, §17.3: plates, In-view stripes, chips and lines), always
## with a word.
const DISP_HOSTILE := Color("#E25544")
## The passive disposition's colour.
const DISP_PASSIVE := Color("#E8DC3C")
## The timid and skittish dispositions' colour.
const DISP_FLEE := Color("#7BD66A")
## The empty part of the Energy pool (GDD §15.1).
const ENERGY_BACK := Color("#3A2A0E")
## The Chilled condition's colour (GDD §17.6).
const CHILLED := Color("#8FD3FF")
## The Nourished condition's colour.
const NOURISHED := Color("#8BD66A")
## The Illuminated condition's colour: The Gleaming One's gold.
const ILLUMINATED := Color("#F7D25C")

# --- DD's tokens in the Kelp & Coral palette (DD UI_DESIGN 9.1: the names the inherited code reads) -----------------

## Clear colour, unexplored cells, scrims, boot and summary backgrounds: the stage (GDD §15.1: the clear colour).
const VOID := STAGE
## Cards, tooltips: the panel, a step lighter.
const PANEL_RAISED := Color("#0B1B13")
## Hovered buttons and rows.
const PANEL_HOVER := Color("#10291C")
## A frame's body, separators: the hairline.
const BORDER := LINE
## A lit frame: hovered and pressed frames, the minimap's view rectangle.
const BORDER_HI := Color("#3F8A60")
## Outlines, text outlines and enemy bar frames: the darkest green.
const BORDER_LO := BEVEL_LO
## A pitch-black silhouette (a picture's modulate: every texel black, its shape kept), as the locked roster tiles show
## their hunter (GDD §2, review change 5).
const SILHOUETTE := Color("#000000")
## Legacy (DD's lit brass): the click ripple's colour until phase C3 restyles it (scripts/ui/play/click_ripple.gd).
const BRASS_HI := Color("#F0CF7C")
## Window titles and headings: the title token.
const TITLE_TEXT := TITLE
## Secondary text between [constant TEXT] and [constant TEXT_DIM]: summaries, hints, unfocused titles.
const TEXT_MUTED := Color("#A1C1AD")
## The accent at 18 %: selected row fill, chosen tiles.
const ACCENT_BG := Color8(255, 110, 102, 46)
## Saved, positive deltas, valid drops, Ready.
const SUCCESS := Color("#7BD66A")
## Rejections, stop reasons, cautions: the theme's warn.
const WARNING := WARN
## System notes, the interact tint.
const INFO := Color("#8FC8FF")
## The empty part of the health bar: the bar trough.
const HP_BACK := TRACK
## The recent-loss segment of the health bar.
const HP_GHOST := Color("#F08A70")
## The threatened part of the health bar (stripes).
const HP_THREAT := Color("#FFD2C8")
## The empty part of the mana bar: the bar trough.
const MANA_BACK := TRACK
## Mana regeneration pips.
const MANA_PIP := Color("#9CC2FF")
## The mana a hovered or aimed cast would spend.
const MANA_COST := Color("#C2D7FF")
## The empty part of the XP bar: the bar trough.
const XP_BACK := TRACK
## Gold amounts, WARDED, quests ready to turn in.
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
## Minimap marker: DD's stairs down (violet, apart from every other map colour).
const MM_STAIRS := Color("#8C4DFF")
## Minimap marker: DD's exit door.
const MM_EXIT := Color("#7BD66A")
## Minimap marker: chests.
const MM_CHEST := Color("#FFE27A")
## Minimap marker: item piles in view.
const MM_ITEM := Color("#E9E5D9")
## Legacy (DD's guild members): the minimap's ring of an ally, until phase C3 retires it.
const ALLY := Color("#5ED6C2")
## Minimap and map marker of a seen, unused encounter's prop (the xp hue); a used one is drawn in [constant TEXT_DIM].
const MM_ENCOUNTER := Color("#B693FF")
## Levels (DD UI_DESIGN 34.1; DECISIONS LV6): a level 10 or more below the hero (no XP): a grey.
const GAP_TRIVIAL := Color("#A89F92")
## Levels: 4 to 9 below: success's green.
const GAP_EASY := Color("#7BD66A")
## Levels: within 3: a warm lemon yellow.
const GAP_EVEN := Color("#E8DC3C")
## Levels: 4 to 6 above: an orange.
const GAP_HARD := Color("#F0943C")
## Levels: 7 to 10 above, and "Lv ??": danger's red.
const GAP_DEADLY := Color("#E25544")

# --- Fills that are not named tokens (DD UI_DESIGN 9.1 and 10, in Kelp & Coral) -------------------------------------

## Tooltip and target-card fill (the panel at 97 %).
const TIP_BG := Color8(8, 22, 15, 247)
## Context-menu fill (the panel at 98 %).
const MENU_BG := Color8(8, 22, 15, 250)
## Modal scrim (the stage at 70 %).
const SCRIM := Color8(4, 12, 8, 179)
## Dark modal scrim (the stage at 85 %).
const SCRIM_DARK := Color8(4, 12, 8, 217)
## Toast fill (the panel at 95 %).
const TOAST_BG := Color8(8, 22, 15, 242)
## Feature-chip fill (the panel at 92 %).
const CHIP_BG := Color8(8, 22, 15, 235)
## Hint-chip and banner fill (the stage at 85 %).
const HINT_BG := Color8(4, 12, 8, 217)
## Slot key chips (the stage at 80 %).
const KEY_CHIP := Color8(4, 12, 8, 204)
## Cooldown veil (black at 62 %, theme-dark.css .slot.cd).
const VEIL := Color(0.0, 0.0, 0.0, 0.62)
## No-mana veil (DD's mana blue at 55 %).
const MANA_VEIL := Color("#1727488C")
## Mini HP bar and enemy world bar back (the stage at 60 %).
const BAR_BACK := Color8(4, 12, 8, 153)
## Valid drop fill (success at 12 %).
const DROP_VALID_BG := Color("#7BD66A1F")
## Invalid drop fill (danger at 12 %).
const DROP_INVALID_BG := Color("#E255441F")
## Hold-to-confirm fill (danger at 60 %).
const HOLD_FILL := Color("#E2554499")
## The primary button's fill: the coral.
const PRIMARY_BG := ACCENT
## The primary button's hover fill.
const PRIMARY_HOVER := Color("#FF8780")
## The primary button's pressed fill.
const PRIMARY_PRESSED := Color("#E85E57")
## The danger button's fill.
const DANGER_BG := Color("#3B1216")
## The danger button's hover fill.
const DANGER_HOVER := Color("#4E171C")
## The danger button's pressed fill.
const DANGER_PRESSED := Color("#2A0D10")
## The danger button's text.
const DANGER_TEXT := Color("#FFB3AA")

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
	&"stat.armor": Color("#C9C4BA"),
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
## Addition (phase C1, GDD §15.2 H16): log and toast tone of the hunt (Lair Intel, structures, the boss): the current
## boss's colour ([method hunt]).
const TONE_HUNT := &"hunt"
## Addition (phase C1, GDD §15.2 H16): log tone of quests: the accent.
const TONE_QUEST := &"quest"

## The colour of every tone (UI_DESIGN 8.5 rule 7, 4.21); [constant TONE_HUNT] is read through [method hunt].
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
	&"quest": ACCENT,
}

## Every named token by its lower-case name (the GDD's and UI_DESIGN's names), for lookups by name; [code]&"hunt"[/code]
## is read through [method hunt].
const TOKENS := {
	&"stage": STAGE, &"panel": PANEL, &"inset": INSET, &"track": TRACK, &"line": LINE, &"line_2": LINE_2,
	&"bevel_hi": BEVEL_HI, &"bevel_lo": BEVEL_LO, &"glow": GLOW, &"text": TEXT, &"text_dim": TEXT_DIM,
	&"title": TITLE, &"accent": ACCENT, &"on_accent": ON_ACCENT, &"accent_2": ACCENT_2, &"hp": HP, &"energy": ENERGY,
	&"mana": MANA, &"xp": XP, &"warn": WARN, &"danger": DANGER, &"hostile": HOSTILE,
	&"boss_morvath": BOSS_MORVATH, &"boss_glacius": BOSS_GLACIUS, &"boss_pyraxis": BOSS_PYRAXIS,
	&"boss_gleaming": BOSS_GLEAMING, &"boss_gleaming_accent": BOSS_GLEAMING_ACCENT, &"disp_hostile": DISP_HOSTILE,
	&"disp_passive": DISP_PASSIVE, &"disp_flee": DISP_FLEE, &"energy_back": ENERGY_BACK, &"chilled": CHILLED,
	&"nourished": NOURISHED, &"illuminated": ILLUMINATED,
	&"void": VOID, &"panel_raised": PANEL_RAISED, &"panel_hover": PANEL_HOVER, &"border": BORDER,
	&"border_hi": BORDER_HI, &"border_lo": BORDER_LO, &"silhouette": SILHOUETTE, &"title_text": TITLE_TEXT,
	&"text_muted": TEXT_MUTED, &"accent_bg": ACCENT_BG, &"success": SUCCESS, &"warning": WARNING, &"info": INFO,
	&"hp_back": HP_BACK, &"hp_ghost": HP_GHOST, &"hp_threat": HP_THREAT, &"mana_back": MANA_BACK,
	&"mana_pip": MANA_PIP, &"mana_cost": MANA_COST, &"xp_back": XP_BACK, &"gold": GOLD, &"guard": GUARD,
	&"heal": HEAL, &"tip_stat": TIP_STAT, &"tip_skill": TIP_SKILL, &"tip_passive": TIP_PASSIVE, &"tip_use": TIP_USE,
	&"range": RANGE, &"range_edge": RANGE_EDGE, &"threat": THREAT, &"fog_seen": FOG_SEEN, &"corpse": CORPSE,
	&"mm_floor": MM_FLOOR, &"mm_floor_lit": MM_FLOOR_LIT, &"mm_wall": MM_WALL, &"mm_wall_lit": MM_WALL_LIT,
	&"mm_player": MM_PLAYER, &"mm_enemy": MM_ENEMY, &"mm_stairs": MM_STAIRS, &"mm_exit": MM_EXIT,
	&"mm_chest": MM_CHEST, &"mm_item": MM_ITEM, &"ally": ALLY, &"mm_encounter": MM_ENCOUNTER,
	&"gap_trivial": GAP_TRIVIAL, &"gap_easy": GAP_EASY, &"gap_even": GAP_EVEN, &"gap_hard": GAP_HARD,
	&"gap_deadly": GAP_DEADLY,
}

# The current hunt's colour (GDD §15.1 `hunt`: the hunted BossDef.color); Morvath's until a hunt sets it.
static var _hunt: Color = BOSS_MORVATH


## The token named [param token] ([code]&"accent"[/code], [code]&"text_muted"[/code]...), else [param fallback];
## [code]&"hunt"[/code] is the current hunt's colour ([method hunt]).
static func color(token: StringName, fallback: Color = TEXT) -> Color:
	if token == &"hunt":
		return _hunt
	return TOKENS.get(token, fallback)


## The colour of [param tone] (a log tone, a toast tone or a text tone such as [code]&"muted"[/code]), else
## [constant TEXT]; [constant TONE_HUNT] is the current hunt's colour.
static func tone(tone_name: StringName) -> Color:
	if tone_name == TONE_HUNT:
		return _hunt
	return TONES.get(tone_name, TEXT)


## Addition (phase C1): the current hunt's colour (GDD §15.1 `hunt`), for every boss fill, chip, stripe and marker drawn
## outside a tinted theme variation. Morvath's until [method set_hunt] runs.
static func hunt() -> Color:
	return _hunt


## Addition (phase C1): sets the current hunt's colour to [param boss_color] (the hunted BossDef.color) when a hunt or
## a boss selection starts. Presentation only: nothing in the simulation reads it.
static func set_hunt(boss_color: Color) -> void:
	_hunt = boss_color


## Addition (phase C1): the colour of the boss key [param boss_key] ([constant BOSS_COLORS]: &"morvath", &"glacius",
## &"pyraxis", &"gleaming"), else [param fallback]. Prefer BossDef.color when the content is loaded.
static func boss(boss_key: StringName, fallback: Color = BOSS_MORVATH) -> Color:
	return BOSS_COLORS.get(boss_key, fallback)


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


## [param c] as an opaque or alpha hex string for BBCode ([code]#d3eadb[/code], [code]#ff6e662e[/code]).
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
