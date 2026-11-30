class_name ChecksCreatures
extends ContentChecks
## The creatures module's content validators (GDD §18.9; BE phase B3): island creature templates (the AI, map and look
## fields; a drop table that resolves), the disposition behaviours, the brute and summoner fight behaviours, the
## island's spawn tables and the champions' BE fields. A creature is BE's when its behaviour is an island one
## (EnemyBehavior.island); DD's templates, tables and powers keep DD's rules (DB's own checks). Problems are returned,
## never pushed: DB reports them.

## GDD §4.10: the most a creature's aggro range may be (the bubble's radius: it never perceives the frozen world).
const MAX_AGGRO := 24
## GDD §11.3: the longest leash (the default 14 with room for a boss's own).
const MAX_LEASH := 64


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "creatures"


## The problems of one loaded resource (ContentChecks.check): an island creature template, a disposition or fight
## behaviour, a spawn table with BE fields, a champion power with BE fields, the champion rules' name pools.
func check(res: Resource) -> PackedStringArray:
	var out := PackedStringArray()
	if res is EntityTemplate:
		_check_template(res as EntityTemplate, out)
	elif res is EnemyBehavior:
		_check_behavior(res as EnemyBehavior, out)
	elif res is SpawnTable:
		_check_spawn_table(res as SpawnTable, out)
	elif res is ChampionPowerDef:
		_check_power(res as ChampionPowerDef, out)
	elif res is ChampionRules:
		_check_rules(res as ChampionRules, out)
	return out


## The problems across the loaded content (ContentChecks.check_content): every island creature kind has a drop table
## (GDD §9.13: "every creature drops through a DropTable"). Only what is loaded is checked.
func check_content(db: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if db == null or not db.has_method(&"all"):
		return out
	for def: Variant in db.call(&"all", &"EntityTemplate"):
		var template := def as EntityTemplate
		if template == null or not is_island(template):
			continue
		if template.drop_table == null:
			out.append("the island creature %s has no drop table (GDD §9.13)" % template.id)
	return out


## True when [param template] is an island creature (its behaviour is a disposition layer).
static func is_island(template: EntityTemplate) -> bool:
	return template != null and template.behavior != null and template.behavior.island()


func _check_template(template: EntityTemplate, out: PackedStringArray) -> void:
	if not is_island(template):
		return
	var id := template.id
	if template.aggro_range < 1 or template.aggro_range > MAX_AGGRO:
		out.append("%s: aggro range %d outside 1..%d (GDD §4.10)" % [id, template.aggro_range, MAX_AGGRO])
	if template.hearing < 0 or template.hearing > template.aggro_range:
		out.append("%s: hearing %d outside 0..its aggro range" % [id, template.hearing])
	if template.roam_radius < 0:
		out.append("%s: a negative roam radius" % id)
	if template.roam_pause.x < 0 or template.roam_pause.y < template.roam_pause.x:
		out.append("%s: the roam pause %s is not a range of turns" % [id, template.roam_pause])
	if template.leash < -1 or template.leash > MAX_LEASH:
		out.append("%s: leash %d outside -1..%d (GDD §11.3)" % [id, template.leash, MAX_LEASH])
	var disposition := template.behavior.disposition()
	if (disposition == Enums.Disposition.TIMID or disposition == Enums.Disposition.SKITTISH) and template.leash >= 0:
		out.append("%s: a Timid or Skittish kind has no leash (GDD §11.1: -1)" % id)
	if template.level_max <= 0 or template.level_min < 1 or template.level_max < template.level_min:
		out.append("%s: an island creature needs a level range (GDD §11.6)" % id)
	if template.stat_block == null or template.kind == null:
		out.append("%s: an island creature needs a stat block and a kind" % id)
	elif template.kind.family.is_empty() or template.kind.tier < 1:
		out.append("%s: its kind needs a family and a shape tier (GDD §11.6)" % id)
	if template.drop_table != null:
		for entry: DropEntry in template.drop_table.entries:
			if entry == null or not entry.is_valid():
				out.append("%s: its drop table %s has an entry without exactly one of an item or a pool" % [id,
						template.drop_table.id])
	if template.drop_item != null or template.drop_count != 0:
		out.append("%s: an island creature drops through its drop table, not DD's drop item" % id)
	if template.plate == false:
		out.append("%s: an island creature wears a plate (GDD §17.3)" % id)


func _check_behavior(behavior: EnemyBehavior, out: PackedStringArray) -> void:
	var where := behavior.resource_path.get_file()
	if behavior is RoamIdle and (behavior as RoamIdle).fight == null:
		out.append("%s: a Hostile layer needs its fight behaviour" % where)
	elif behavior is PassiveBehavior and (behavior as PassiveBehavior).fight == null:
		out.append("%s: a Passive layer needs its fight behaviour" % where)
	elif behavior is SkittishBehavior and (behavior as SkittishBehavior).flee_radius < 1:
		out.append("%s: a Skittish layer needs a flee radius of at least 1" % where)
	elif behavior is SummonerBehavior and (behavior as SummonerBehavior).max_summons < 0:
		out.append("%s: a negative summon cap" % where)
	elif behavior is BruteBehavior:
		var brute := behavior as BruteBehavior
		if brute.rage_skill != null and brute.rage_skill.all_steps()[0].mode != Enums.TargetMode.SELF:
			out.append("%s: a Brute's rage must be a self buff" % where)
	if behavior is RoamIdle or behavior is PassiveBehavior:
		var fight: EnemyBehavior = behavior.get(&"fight")
		if fight != null and fight.island():
			out.append("%s: a disposition layer wraps a fight behaviour, not another layer" % where)


func _check_spawn_table(table: SpawnTable, out: PackedStringArray) -> void:
	var where := table.resource_path.get_file()
	for entry: SpawnEntry in table.enemies:
		if entry == null:
			continue
		if entry.min_ring < 0:
			out.append("%s: a negative least ring" % where)
		if entry.group_min < 1 or entry.group_max < entry.group_min:
			out.append("%s: the group %d-%d is not a size range (GDD §11.7)" % [where, entry.group_min,
					entry.group_max])
		if entry.followers_min < 0 or entry.followers_max < entry.followers_min:
			out.append("%s: the followers %d-%d are not a count range" % [where, entry.followers_min,
					entry.followers_max])
		if entry.followers_max > 0 and entry.followers == null:
			out.append("%s: followers counted without a follower kind" % where)


func _check_power(power: ChampionPowerDef, out: PackedStringArray) -> void:
	if power.level_step < 0 or power.level_base < 0:
		out.append("the champion power %s has a negative level amount" % power.id)
	if power.be_line.is_empty() and not power.epithet.is_empty():
		out.append("the champion power %s needs its BE line (GDD §11.8)" % power.id)
	if not power.epithet.is_empty() and not power.epithet.begins_with("the "):
		out.append("the champion power %s's epithet reads \"the ...\" (GDD §11.8)" % power.id)


func _check_rules(rules: ChampionRules, out: PackedStringArray) -> void:
	for count: int in rules.be_powers_by_ring:
		if count < 0 or count > rules.powers.size():
			out.append("a BE champion has 0 to %d powers" % rules.powers.size())
	for family: Variant in rules.be_names:
		var pool: Variant = rules.be_names[family]
		if not (pool is PackedStringArray) or (pool as PackedStringArray).is_empty():
			out.append("the champion name pool of %s is empty or not a list of names" % family)
