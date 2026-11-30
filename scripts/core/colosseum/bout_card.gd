class_name BoutCard
extends RefCounted
## One bout of a day (DECISIONS CO3; ARCHITECTURE §22.4): its tier, the arena, the roster and where each enemy stands,
## and the run seed of the fight. ColosseumBoard rolls it from the date, so it is never saved: the screen, the payment
## and the bout itself all roll the same card again.
##
## Addition (milestone 22 step 6, DECISIONS LV24, LV25; ARCHITECTURE §41.4): with level rules each enemy has its level
## and rank ([member levels], [member ranks]), the roster its [member difficulty] and the card its [member purse] (the
## tier's grown with the difficulty); a boss bout's card holds its boss ([member boss]: the first enemy, its level,
## drawn powers, named form and kit), its guards the other enemies. Without level rules these stay empty and 0.

## The tier (an [enum Enums.BoutTier]).
var tier: int = Enums.BoutTier.NOVICE
## The date it belongs to, yyyymmdd (the day's daily seed).
var date_key: int = 0
## The tier's definition.
var tier_def: BoutTierDef
## The arena.
var arena: ArenaDef
## The roster in draw order, the champion first on the Champion tier.
var enemies: Array[EntityTemplate] = []
## Each enemy's cell, index-aligned with [member enemies].
var cells: Array[Vector2i] = []
## The bout's run seed: its run streams (combat, ...) come from it (CO16).
var run_seed: int = 0
## Addition (step 6, LV24): each enemy's level, index-aligned with [member enemies] (empty without level rules).
var levels: PackedInt32Array = PackedInt32Array()
## Addition (step 6, LV24): each enemy's rank (an Enums.Rank), index-aligned with [member enemies].
var ranks: PackedInt32Array = PackedInt32Array()
## Addition (step 6, LV24): the roster's difficulty (BoutDifficulty: the level at which a full party wins about half
## the time); 0 without level rules.
var difficulty: int = 0
## Addition (step 6, LV24, LV25): the purse a win pays before the clean bonus and the rules' purse_scale: the tier's
## purse grown with the difficulty, ×3 for a boss bout (ColosseumBoard.purse_of); 0 without level rules (the tier's
## purse then pays, ColosseumRules.purse_for).
var purse: int = 0
## Addition (step 6, LV25): a boss bout's boss (its kind, level, every power it drew, named form and kit; its room is
## the first enemy's cell), null on any other bout. The guards are the other enemies.
var boss: BossRoom = null


## The roster's threat: the sum of its enemies' XP values (CO2).
func threat() -> int:
	var total := 0
	for template: EntityTemplate in enemies:
		total += ColosseumBoard.threat_of(template)
	return total


## How many enemies the roster holds.
func enemy_count() -> int:
	return enemies.size()


## The roster's champion (the Champion tier's first enemy), or null on another tier or a boss bout.
func champion() -> EntityTemplate:
	if boss != null or tier_def == null or tier_def.champions.is_empty() or enemies.is_empty():
		return null
	return enemies[0] if tier_def.champions.has(enemies[0]) else null


## Addition (step 6, LV25): true for a boss bout (the Champion bout of about one day in ten).
func is_boss_bout() -> bool:
	return boss != null


## Addition (step 6, LV24): the level of enemy [param index] (0 without level rules or out of range).
func level_at(index: int) -> int:
	return levels[index] if index >= 0 and index < levels.size() else 0


## Addition (step 6, LV24): the rank of enemy [param index] (its kind's without level rules; STANDARD out of range).
func rank_at(index: int) -> int:
	if index >= 0 and index < ranks.size():
		return ranks[index]
	if index >= 0 and index < enemies.size() and enemies[index] != null:
		return enemies[index].rank
	return Enums.Rank.STANDARD


## Addition (step 6, LV24): the roster as BoutDifficulty reads it, (level, rank) pairs in roster order.
func roster() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in mini(levels.size(), enemies.size()):
		out.append(Vector2i(levels[i], rank_at(i)))
	return out


## The roster's names in order ("Goblin", "Kobold Slinger", ...); a boss bout's boss by its name ("Tiamat the Red").
func enemy_names() -> Array[String]:
	var out: Array[String] = []
	for i in enemies.size():
		var template := enemies[i]
		if i == 0 and boss != null:
			out.append(boss.boss_name())
		elif template != null:
			out.append(template.display_name if not template.display_name.is_empty() else String(template.id))
	return out
