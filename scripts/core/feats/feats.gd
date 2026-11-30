class_name Feats
extends RefCounted
## A hero's feats and the title it wears (DECISIONS AC7 to AC11, AC17; ARCHITECTURE §28.4): static helpers over a
## profile's [code]feats[/code] dictionary, [code]{"earned": {feat id: "YYYY-MM-DD"}, "title": feat id}[/code]. The
## run-end write grants a run's new feats ([method grant]), wearing the first when the hero wears none; the Library's
## Feats tab wears or takes off a title ([method wear]). Unknown feat ids are kept (S1) and count for nothing.

## The map of earned feats and their dates.
const KEY_EARNED := "earned"
## The worn feat's id ("" or absent: no title).
const KEY_TITLE := "title"
## The refusals of [method wear] (AC8).
const NO_PROFILE_REASON := "Choose a character first."
const NOT_EARNED_REASON := "Earn this feat first."
const UNKNOWN_FEAT_REASON := "That feat does not exist."
const NO_FEATS_REASON := "Feats are not available."


## [param source] in AC11's shape: the earned map with text dates (an id without a date keeps ""), the title only when
## it names an earned feat; an empty earned map and an empty title are left out, unknown ids kept.
static func normalized(source: Dictionary) -> Dictionary:
	var out := {}
	var earned_map := {}
	var raw: Variant = source.get(KEY_EARNED, {})
	if raw is Dictionary:
		for id: Variant in raw:
			var key := str(id)
			if key.is_empty():
				continue
			var on: Variant = (raw as Dictionary)[id]
			earned_map[key] = on if on is String else ""
	if not earned_map.is_empty():
		out[KEY_EARNED] = earned_map
	var worn: Variant = source.get(KEY_TITLE, "")
	if (worn is String or worn is StringName) and earned_map.has(str(worn)):
		out[KEY_TITLE] = str(worn)
	return out


## The earned feats of [param feats]: feat id -> the date it was earned (a copy).
static func earned(feats: Dictionary) -> Dictionary:
	var raw: Variant = feats.get(KEY_EARNED, {})
	return (raw as Dictionary).duplicate() if raw is Dictionary else {}


## True when [param feats] holds [param feat_id].
static func has(feats: Dictionary, feat_id: String) -> bool:
	return earned(feats).has(feat_id)


## The date [param feat_id] was earned ("YYYY-MM-DD"), or "".
static func earned_on(feats: Dictionary, feat_id: String) -> String:
	return str(earned(feats).get(feat_id, ""))


## How many of the earned feats [param rules] knows (unknown ids count for nothing).
static func count(feats: Dictionary, rules: FeatRules) -> int:
	if rules == null:
		return 0
	var total := 0
	for id: String in earned(feats):
		if rules.feat(StringName(id)) != null:
			total += 1
	return total


## The worn feat's id, or "".
static func title_id(feats: Dictionary) -> String:
	var worn: Variant = feats.get(KEY_TITLE, "")
	return str(worn) if worn is String or worn is StringName else ""


## The worn feat when [param rules] knows it, else null.
static func title_feat(feats: Dictionary, rules: FeatRules) -> FeatDef:
	var worn := title_id(feats)
	if rules == null or worn.is_empty():
		return null
	return rules.feat(StringName(worn))


## The worn title's text ("the Lucky"), or "" when none is worn or its feat is unknown.
static func title_text(feats: Dictionary, rules: FeatRules) -> String:
	var def := title_feat(feats, rules)
	return def.title if def != null else ""


## [param who] and [param title], joined with one space (AC9: "Aria the Lucky"); [param who] alone without a title.
static func join_name(who: String, title: String) -> String:
	return who if title.is_empty() else "%s %s" % [who, title]


## The profile's full name (AC9): its name and its worn title.
static func full_name(profile: PlayerProfile, rules: FeatRules) -> String:
	if profile == null:
		return ""
	return join_name(profile.name, title_text(profile.feats, rules))


## A copy of [param feats] with the ids of [param ids] not yet earned added, dated [param on] (AC17); when the worn
## title is none or unknown, the first of them is worn (AC8). Empty ids are skipped.
static func grant(feats: Dictionary, ids: PackedStringArray, on: String, rules: FeatRules) -> Dictionary:
	var out := normalized(feats)
	var earned_map := earned(out)
	var first := ""
	for id: String in ids:
		if id.is_empty() or earned_map.has(id):
			continue
		earned_map[id] = on
		if first.is_empty():
			first = id
	if first.is_empty():
		return out
	out[KEY_EARNED] = earned_map
	if title_feat(out, rules) == null:
		out[KEY_TITLE] = first
	return out


## The title text a hero with [param feats] wears once [param ids] are granted (AC10), or "".
static func title_after(feats: Dictionary, ids: PackedStringArray, rules: FeatRules) -> String:
	return title_text(grant(feats, ids, "", rules), rules)


## Why [param profile] cannot wear [param feat_id]'s title ("" takes the title off), or "" when it can (AC8).
static func wear_reason(profile: PlayerProfile, feat_id: String, rules: FeatRules) -> String:
	if profile == null:
		return NO_PROFILE_REASON
	if rules == null:
		return NO_FEATS_REASON
	if feat_id.is_empty():
		return ""
	if rules.feat(StringName(feat_id)) == null:
		return UNKNOWN_FEAT_REASON
	if not has(profile.feats, feat_id):
		return NOT_EARNED_REASON
	return ""


## Wears [param feat_id]'s title on [param profile], or takes the title off when it is ""; returns "" or the reason
## of [method wear_reason], nothing changed on a refusal.
static func wear(profile: PlayerProfile, feat_id: String, rules: FeatRules) -> String:
	var reason := wear_reason(profile, feat_id, rules)
	if not reason.is_empty():
		return reason
	var out := normalized(profile.feats)
	if feat_id.is_empty():
		out.erase(KEY_TITLE)
	else:
		out[KEY_TITLE] = feat_id
	profile.feats = out
	return ""
