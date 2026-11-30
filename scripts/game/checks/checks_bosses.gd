class_name ChecksBosses
extends ContentChecks
## The bosses module's content validators (GDD §18.9 "every BossDef resolves its biome, structures and rules"): a
## huntable BossDef resolves its template, behaviour, exclusive biome, structure (when it has a count or a gate), kit,
## phases and director rules, and carries its six stage lines and a card lore line of at most 90 characters; a locked
## BossDef (BossDef.selectable false: the Boss Selection's other cards) needs only its card. StructureDefs resolve an
## immobile, unpushable combatant template, their aura, guardians and walkable rubble. DirectorRules have one value per
## stage (6) and their kinds. The bosses' passives (DeathWardPassive, AuraPassive, PhasePassive) hold sane numbers. Skips
## every other resource, never calls push_error, and checks only what is loaded (any subset of the content passes on
## its own). The bosses module (B6) owns it.

## The stages every per-stage array covers (GDD §3).
const STAGES := 6
## The card lore line's longest length (GDD §12.2).
const LORE_MAX := 90


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "bosses"


## The problems of one loaded resource (ContentChecks.check).
func check(res: Resource) -> PackedStringArray:
	var found := PackedStringArray()
	if res is BossDef:
		_check_boss(res as BossDef, found)
	elif res is StructureDef:
		_check_structure(res as StructureDef, found)
	elif res is UndeadRisingRule:
		_check_undead_rising(res as UndeadRisingRule, found)
	elif res is DeathWardPassive:
		var ward := res as DeathWardPassive
		if ward.charges < 1:
			found.append("a death ward needs at least one charge")
		if ward.revive_fraction < 0.0 or ward.revive_fraction >= 1.0:
			found.append("a death ward's revive_fraction lies in 0..1 (exclusive of 1)")
	elif res is AuraPassive:
		var aura := res as AuraPassive
		if aura.radius < 0 or aura.every < 1:
			found.append("an aura needs a radius of 0 or more and every of at least 1")
		if aura.condition == null and aura.damage <= 0.0:
			found.append("an aura needs a condition or damage")
		if aura.condition != null and aura.stacks < 1:
			found.append("an aura's condition needs at least one stack")
		if aura.damage < 0.0:
			found.append("an aura's damage cannot be negative")
	elif res is PhasePassive:
		_check_phases((res as PhasePassive).phases, found)
	return found


## The problems across the loaded content (ContentChecks.check_content): every huntable boss's structure names that
## boss in its hunt_for (the map's Hunt highlight).
func check_content(db: Node) -> PackedStringArray:
	var found := PackedStringArray()
	if db == null or not db.has_method(&"all"):
		return found
	var bosses: Array = db.call(&"all", &"BossDef")
	for value: Variant in bosses:
		var boss := value as BossDef
		if boss == null or not boss.selectable or boss.structure == null:
			continue
		if not boss.structure.hunt_for.has(boss.id):
			found.append("%s: its structure %s does not hunt for it (StructureDef.hunt_for)" % [boss.id,
					boss.structure.id])
	return found


func _check_boss(boss: BossDef, found: PackedStringArray) -> void:
	if boss.lore_line.strip_edges().is_empty() or boss.lore_line.length() > LORE_MAX:
		found.append("%s: its card lore line must have 1-%d characters" % [boss.id, LORE_MAX])
	if boss.blurb.strip_edges().is_empty():
		found.append("%s has no blurb" % boss.id)
	if boss.sprite == null or boss.portrait == null:
		found.append("%s needs its sprite and portrait" % boss.id)
	if not boss.selectable:
		return
	if boss.title.strip_edges().is_empty():
		found.append("%s has no title" % boss.id)
	if boss.template == null:
		found.append("%s has no template" % boss.id)
	elif boss.template.stat_block == null:
		found.append("%s: its template has no stat block" % boss.id)
	if boss.behavior == null:
		found.append("%s has no behaviour" % boss.id)
	if boss.exclusive_biome == null:
		found.append("%s does not resolve its exclusive biome" % boss.id)
	if boss.level < 1 or boss.expert_level < boss.level:
		found.append("%s: its levels must be 1 or more, Expert at least Standard" % boss.id)
	if boss.health_multiplier <= 0.0 or boss.reference_base <= 0.0:
		found.append("%s: health_multiplier and reference_base must be above 0" % boss.id)
	if boss.max_turns < 1 or boss.expert_max_turns < 1 or boss.stages != STAGES:
		found.append("%s: its clock needs turns and %d stages" % [boss.id, STAGES])
	if boss.stage_lines.size() != STAGES:
		found.append("%s needs %d stage lines" % [boss.id, STAGES])
	if boss.victory_banner.strip_edges().is_empty() or boss.loss_line.strip_edges().is_empty():
		found.append("%s needs its victory banner and loss line" % boss.id)
	if (boss.structure_count > 0 or boss.gate != Enums.Gate.NONE) and boss.structure == null:
		found.append("%s does not resolve its structure" % boss.id)
	if boss.structure_count < 0 or boss.expert_structure_count < 0:
		found.append("%s: negative structure counts" % boss.id)
	if boss.kit.is_empty():
		found.append("%s has an empty kit" % boss.id)
	for entry: BossKitEntry in boss.kit:
		_check_entry(boss, entry, found)
	_check_phases(boss.phases, found, boss)
	for passive: PassiveDef in boss.passives:
		if passive == null:
			found.append("%s has a null passive" % boss.id)
	for passive: PassiveDef in boss.expert_passives:
		if passive == null:
			found.append("%s has a null Expert passive" % boss.id)
	for rule: DirectorRule in boss.director_rules:
		if rule == null:
			found.append("%s does not resolve one of its director rules" % boss.id)


func _check_entry(boss: BossDef, entry: BossKitEntry, found: PackedStringArray) -> void:
	var owner_id: StringName = boss.id if boss != null else &"phase"
	if entry == null or entry.skill == null:
		found.append("%s: a kit entry without a skill" % owner_id)
		return
	if entry.phases & 3 == 0:
		found.append("%s: %s is used in no phase" % [owner_id, entry.skill.id])
	if entry.windup_turns < 0 or entry.windup_turns > 1:
		found.append("%s: %s's windup must be 0 or 1" % [owner_id, entry.skill.id])
	if entry.cooldown_by_phase.x < -1 or entry.cooldown_by_phase.y < -1:
		found.append("%s: %s has a negative phase cooldown" % [owner_id, entry.skill.id])
	if entry.skill.is_basic:
		found.append("%s: %s is a basic attack (the template's, not a kit entry)" % [owner_id, entry.skill.id])


func _check_phases(phases: Array[BossPhase], found: PackedStringArray, boss: BossDef = null) -> void:
	var owner_id: StringName = boss.id if boss != null else &"phases"
	var last := 1.0
	for phase: BossPhase in phases:
		if phase == null:
			found.append("%s has a null phase" % owner_id)
			continue
		if phase.hp_at_or_below <= 0.0 or phase.hp_at_or_below >= last:
			found.append("%s: phase thresholds must fall within 0..1, each below the last" % owner_id)
		last = phase.hp_at_or_below
		for entry: BossKitEntry in phase.add_entries:
			_check_entry(boss, entry, found)
		if phase.on_enter != &"" and phase.on_enter_count < 0:
			found.append("%s: a negative on-enter count" % owner_id)


func _check_structure(def: StructureDef, found: PackedStringArray) -> void:
	var template := def.template
	if template == null:
		found.append("%s has no template" % def.id)
	else:
		if template.stat_block == null:
			found.append("%s: its template is no combatant" % def.id)
		if template.can_move or template.pushable:
			found.append("%s: its template must be immobile and unpushable" % def.id)
		if template.behavior != null:
			found.append("%s: a structure never acts (no behaviour)" % def.id)
		if template.faction != Enums.Faction.MONSTER:
			found.append("%s: a structure fights for the monsters" % def.id)
	if def.aura != null and not (def.aura is AuraPassive):
		found.append("%s: its aura must be an AuraPassive" % def.id)
	for guardian: GuardianEntry in def.guardians:
		if guardian == null or guardian.template == null or guardian.count < 1:
			found.append("%s: a guardian entry needs a kind and a count" % def.id)
	if def.rubble == null:
		found.append("%s has no rubble" % def.id)
	elif def.rubble.blocks_movement or def.rubble.stat_block != null:
		found.append("%s: its rubble must be a walkable prop" % def.id)
	if def.hp_factor <= 0.0:
		found.append("%s: hp_factor must be above 0" % def.id)
	if def.hunt_for.is_empty():
		found.append("%s hunts for no boss" % def.id)
	if def.banner.strip_edges().is_empty():
		found.append("%s has no banner" % def.id)


func _check_undead_rising(rule: UndeadRisingRule, found: PackedStringArray) -> void:
	if rule.periods.size() != STAGES or rule.sizes.size() != STAGES or rule.level_offsets.size() != STAGES:
		found.append("%s: periods, sizes and level offsets need %d values" % [rule.id, STAGES])
	for period: int in rule.periods:
		if period < 1:
			found.append("%s: a wave period below 1" % rule.id)
			break
	if rule.skeleton == null or rule.zombie == null:
		found.append("%s does not resolve its kinds" % rule.id)
	if rule.wraith_from_stage <= STAGES and rule.wraith == null:
		found.append("%s: its wraith stage has no wraith" % rule.id)
	if rule.cap_base < 0 or rule.cap_per_stage < 0 or rule.hunt_cap < 0 or rule.hunt_radius < 0:
		found.append("%s: negative caps or radius" % rule.id)
	if rule.repick_every < 1 or rule.member_radius < 1:
		found.append("%s: repick_every and member_radius must be 1 or more" % rule.id)
	if rule.seed_distance.x < 0 or rule.seed_distance.y < rule.seed_distance.x:
		found.append("%s: the seed distance needs min <= max" % rule.id)
	if rule.xp_percent < 0.0 or rule.gold_percent < 0.0 or rule.level_cap < 1:
		found.append("%s: negative shares or a level cap below 1" % rule.id)
