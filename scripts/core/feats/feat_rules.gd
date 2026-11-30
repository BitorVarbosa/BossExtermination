class_name FeatRules
extends Definition
## The feats and their chapters (DECISIONS AC2, AC3; ARCHITECTURE §28.3), data/feats/feat_rules.tres, referenced by
## GameConfig.feats: the twenty feats in book order, the four chapters' ids and names, and the Abyss floor an escape
## needs. Content: shared and never changed at run time; a hero's feats live in its profile (Feats).

## The rules' stable id.
const ID := &"feats.rules"

## The feats, in book order (AC3).
@export var feats: Array[FeatDef] = []
## The chapters' ids, in book order (FeatDef.chapter).
@export var chapter_ids: Array[StringName] = []
## The chapters' display names, index-aligned with [member chapter_ids].
@export var chapter_names: PackedStringArray = PackedStringArray()
## The Abyss floor from which a leave is an escape (AC2: the first landing, 5).
@export var abyss_escape_floor: int = 5


## The feat whose id is [param feat_id], or null.
func feat(feat_id: StringName) -> FeatDef:
	for def: FeatDef in feats:
		if def != null and def.id == feat_id:
			return def
	return null


## The chapters in book order: [code]{id: StringName, name: String, feats: Array[FeatDef]}[/code], each with its feats
## in book order (a chapter with none is left out).
func chapters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in chapter_ids.size():
		var members: Array[FeatDef] = []
		for def: FeatDef in feats:
			if def != null and def.chapter == chapter_ids[i]:
				members.append(def)
		if not members.is_empty():
			out.append({"id": chapter_ids[i], "name": chapter_name(chapter_ids[i]), "feats": members})
	return out


## The display name of chapter [param chapter_id] ("Survival"), or "" for an unknown one.
func chapter_name(chapter_id: StringName) -> String:
	var index := chapter_ids.find(chapter_id)
	return chapter_names[index] if index >= 0 and index < chapter_names.size() else ""
