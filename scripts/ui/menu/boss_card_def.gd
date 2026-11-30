class_name BossCardDef
extends Definition
## A boss's card on Boss Selection beyond its BossDef (GDD §2 S3, §12 "Counterplay"; phase C5): display data only, in
## data/bosses/bosscard_<id>.tres (id [code]bosscard.<id>[/code]). The card's identity, lines, gate chip, clock and
## level come from the BossDef ([member boss]); this adds the copy the menus need that no rule reads: the matchups by roster
## card (recommended or hard, with their reasons, for the RECOMMENDED block and Character Selection's chip), the Expert
## rule's card line, the expected lengths, the order and, for a boss this build cannot hunt (BossDef.selectable false),
## the line shown where Choose Character would be.

## The hunt styles' tags (GDD §2 S3), by Enums.HuntStyle value.
const STYLE_TAGS: Array[String] = ["SWARM", "FORTRESS", "GREED", "SPREAD"]

## The boss.
@export var boss: BossDef
## The cards' order (lower first).
@export var order: int = 0
## Its matchups, recommended first (a neutral pairing has none).
@export var matchups: Array[MatchupEntry] = []
## A line under the matchups ("Morvath is immune to Poison and Shadow."); empty for none.
@export var matchup_note: String = ""
## The Expert rule's card line ("Undying: rises once at 50 % HP unless all 4 Cursed Graveyards fall").
@export var expert_line: String = ""
## The expected length of a Standard and an Expert hunt ("30-45 min", "60-90 min").
@export var length_standard: String = "30-45 min"
@export var length_expert: String = "60-90 min"
## Why a boss this build cannot hunt is locked ("Arrives in a later build.").
@export var locked_line: String = ""


## Whether the boss can be hunted in this build.
func is_locked() -> bool:
	return boss == null or not boss.selectable


## Its hunt style's tag ("SWARM").
func style_tag() -> String:
	if boss == null:
		return ""
	return STYLE_TAGS[clampi(boss.hunt_style, 0, STYLE_TAGS.size() - 1)]


## The matchup of [param roster_id] ([code]roster.warden[/code]), or null when neutral.
func matchup_of(roster_id: StringName) -> MatchupEntry:
	for entry: MatchupEntry in matchups:
		if entry != null and entry.roster_id == roster_id:
			return entry
	return null


## The recommended entries, in order.
func recommended() -> Array[MatchupEntry]:
	var out: Array[MatchupEntry] = []
	for entry: MatchupEntry in matchups:
		if entry != null and entry.recommended:
			out.append(entry)
	return out


## The hard matchups, in order.
func hard() -> Array[MatchupEntry]:
	var out: Array[MatchupEntry] = []
	for entry: MatchupEntry in matchups:
		if entry != null and not entry.recommended:
			out.append(entry)
	return out


## The cards from [param defs] (every BossCardDef the content holds), sorted by [member order] then id.
static func sorted(defs: Array) -> Array[BossCardDef]:
	var out: Array[BossCardDef] = []
	for value: Variant in defs:
		if value is BossCardDef:
			out.append(value as BossCardDef)
	out.sort_custom(func(a: BossCardDef, b: BossCardDef) -> bool:
		return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	return out
