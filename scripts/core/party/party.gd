class_name Party
extends RefCounted
## The guild members of one run (DECISIONS GU19-GU28; ARCHITECTURE §20.6), RunSession.party: their entities in party
## slot order, their orders, who fell and who died, and what the run did for them. A solo run has an empty party, which
## changes nothing anywhere (the golden simulation keeps its checksum).
##
## A member's record is the run's working copy inside run.profile.companions ([method record_of]): XP, levels and
## points change it at once (Party.grant_xp), its gear is written back when it falls or at the leave commit
## ([method sync_to_profile]). Only a first-visit leave commits it (GU30); falls and ironman deaths are reported at
## every run end (RunSession.end_run, SaveSink.record_party, GU28).

## Proposed: the rounds an enemy's hit on a party member stays recent (GU21's Defensive stance, GU25's "an enemy
## hitting the hero").
const RECENT_ROUNDS := 2

## The members of this run in slot order, living or not (a fallen member is REMOVED, a dead one a corpse).
var members: Array[Entity] = []
## Every member's order and stance.
var orders: PartyOrders = PartyOrders.new()
## The uids of the members that fell this run (normal profiles: wounded at the run's end).
var fallen: PackedStringArray = PackedStringArray()
## The uids of the members that died this run (ironman: they leave the roster at the run's end).
var dead: PackedStringArray = PackedStringArray()
## Addition (DECISIONS PE6, PE12, PE21; ARCHITECTURE §31.4): the run's pet, also the last of [member members]; null
## without one. It is a party member for the run's rules and never a guild member: [method record_of] and
## [method archetype_of] give null for it, [method uids] and [method summary] leave it out.
var pet: Entity = null
## Addition: the run's pet's record: the working copy's (run.profile.pet(uid)) for the chosen pet, a new record for a
## tamed one (kept only by a saved leave's commit, PE5).
var pet_record: PetRecord = null
## Addition (PE5): true when the run's pet was tamed in it.
var tamed: bool = false
## Addition (PE10): the pet ran home hurt (a normal profile) this run.
var pet_fell: bool = false
## Addition (PE10): the pet died (an ironman profile) this run.
var pet_died: bool = false

var _run: RunSession
# uid -> the level it started the run at.
var _start_levels: Dictionary[String, int] = {}
# uid -> the attributes its level-ups raised this run, in order.
var _points: Dictionary[String, Array] = {}
# uid -> the kills it made this run.
var _kills: Dictionary[String, int] = {}
# uid -> the damage it dealt this run.
var _damage: Dictionary[String, float] = {}
# Enemy id -> the last round it hit any party member.
var _hit_party: Dictionary[int, int] = {}
# Enemy id -> the last round it hit the hero.
var _hit_hero: Dictionary[int, int] = {}
# Member entity id -> {enemy id -> the last round that enemy hit this member} (the Passive stance, GU21).
var _hit_member: Dictionary[int, Dictionary] = {}
# The Scout reports not yet shown: {"member_id": int, "cell": Vector2i} (UI_DESIGN 13.18: the minimap ping).
var _reports: Array[Dictionary] = []
var _changed: bool = false
var _heading: Vector2i = Vector2i.ZERO
# The pet's level when the run started (or when it was tamed) and its kills this run.
var _pet_start_level: int = 1
var _pet_kills: int = 0


## Proposed: the party of [param run] (empty until RunSession.start builds the members).
func _init(run: RunSession = null) -> void:
	_run = run


## Proposed: adds the built [param member] (MemberBuilder) in the next slot and remembers its starting level.
func add(member: Entity, record: CompanionRecord) -> void:
	if member == null or members.has(member):
		return
	members.append(member)
	if record != null:
		_start_levels[record.uid] = record.level
	_changed = true


## Addition (DECISIONS PE6, PE21): adds the run's [param pet_entity] (PetBuilder) after every guild member, with its
## [param record]; [param was_tamed] for a pet tamed in this run (PE5). Ignored when the run already has a pet.
func add_pet(pet_entity: Entity, record: PetRecord, was_tamed: bool = false) -> void:
	if pet_entity == null or pet != null or members.has(pet_entity):
		return
	members.append(pet_entity)
	pet = pet_entity
	pet_record = record
	tamed = was_tamed
	_pet_start_level = record.level if record != null else 1
	_changed = true


## Addition: true when [param e] is the run's pet.
func is_pet(e: Entity) -> bool:
	return e != null and e == pet


## Addition (PE4): true when the run has a pet, living, fallen or dead (one pet a run).
func has_pet() -> bool:
	return pet != null


## Addition: the run's pet's name ("" without one).
func pet_name() -> String:
	if pet_record != null:
		return pet_record.name
	return pet.member_name if pet != null else ""


## Addition: the guild members of this run in slot order, living or not (every member but the pet).
func guild_members() -> Array[Entity]:
	var out: Array[Entity] = []
	for member: Entity in members:
		if member != pet:
			out.append(member)
	return out


## True when the run has no members (a solo run).
func is_empty() -> bool:
	return members.is_empty()


## The working-copy record of [param member] (inside run.profile.companions), or null (the pet has none: PE13).
func record_of(member: Entity) -> CompanionRecord:
	if member == null or member == pet or member.member_uid.is_empty() or _run == null or _run.profile == null:
		return null
	return _run.profile.companion(member.member_uid)


## The party slot of [param member] (0-based), or -1 when it is not a member of this run.
func slot_of(member: Entity) -> int:
	return members.find(member)


## True when [param e] is a member of this run (living or not).
func is_member(e: Entity) -> bool:
	return e != null and members.has(e)


## True when [param e] is the hero or a living member: a "party member" of GU23 and GU24.
func is_party(e: Entity) -> bool:
	if e == null or not e.is_alive():
		return false
	return (_run != null and e == _run.player) or members.has(e)


## The living members in slot order.
func living() -> Array[Entity]:
	var out: Array[Entity] = []
	for member: Entity in members:
		if member.is_alive():
			out.append(member)
	return out


## The living hero, then the living members in slot order (the target order of GU23's ties).
func everyone() -> Array[Entity]:
	var out: Array[Entity] = []
	if _run != null and _run.player != null and _run.player.is_alive():
		out.append(_run.player)
	out.append_array(living())
	return out


## The member whose entity id is [param member_id], living or not, or null.
func member_by_id(member_id: int) -> Entity:
	for member: Entity in members:
		if member.id == member_id:
			return member
	return null


## The archetype of [param member], or null.
func archetype_of(member: Entity) -> CompanionArchetypeDef:
	var record := record_of(member)
	if record == null or _run == null or _run.game == null or _run.game.guild == null:
		return null
	return _run.game.guild.archetype(record.archetype_id)


## The extra sight radius of [param member] (a Keen-eyed trait, phase 3); 0 before.
func vision_bonus(member: Entity) -> int:
	var guild := _guild()
	var record := record_of(member)
	if guild == null or record == null or not guild.has_phase(3):
		return 0
	var found := guild.trait_def(record.trait_id)
	return found.vision_bonus if found != null else 0


## Grants [param amount] base XP (× [param multiplier]) to every living member that is learning (GU10), whatever the
## hero's level: a level-up spends its points, adds its growth, unlocks its skills (MemberBuilder.apply_level) and
## records LEVEL_UP with the member's id and "Brannoc reaches level 4. (Strength +1, Vitality +1)" (plus "Brannoc
## learns Challenge." for a new skill). A fallen member gains nothing more. Addition (DECISIONS PE9): the living pet
## gains its share of a member's gain (PetProgress), "Nibbles reaches level 3." Addition (DECISIONS AT17): each
## member's gain is multiplied by its race's XP bonus (MemberProgress.race_gain); the pet's share comes from the base
## gain.
func grant_xp(amount: int, multiplier: float) -> void:
	var gained := MemberProgress.gain_for(amount, multiplier)
	if gained <= 0 or _run == null or _run.game == null or _run.game.progression == null:
		return
	var curve := _run.game.progression.level_curve
	for member: Entity in living():
		var record := record_of(member)
		if record == null:
			continue
		var level_before := record.level
		# DECISIONS AT17: the member's race multiplies its own gain (the pet's share below stays the base gain).
		var member_gain := MemberProgress.race_gain(gained, record, _run.game)
		var raised := MemberProgress.add_xp(record, member_gain, curve, _guild())
		if record.level == level_before:
			continue
		var archetype := archetype_of(member)
		var per_level := MemberProgress.points_per_level(_guild())
		var list: Array = _points.get(record.uid, [])
		list.append_array(raised)
		for level: int in range(level_before + 1, record.level + 1):
			# DECISIONS AT20: each level's points, in the order the focus spent them.
			var first := (level - level_before - 1) * per_level
			var attributes: Array[StringName] = []
			for i: int in range(first, mini(first + per_level, raised.size())):
				attributes.append(raised[i])
			var learned := MemberBuilder.apply_level(_run, member, archetype, level, attributes)
			_emit(VisualEvent.level_up(level, member.id))
			_emit(VisualEvent.log_line("%s reaches level %d.%s" % [record.name, level,
					MemberBuilder.points_text(attributes)], VisualEvent.TONE_PROGRESS))
			for skill: SkillDef in learned:
				_emit(VisualEvent.log_line("%s learns %s." % [record.name, CombatText.def_name(skill)],
						VisualEvent.TONE_PROGRESS))
		_points[record.uid] = list
		_changed = true
	_grant_pet_xp(gained, curve)


## Proposed addition (DECISIONS GU9, phase 3): true when [param e] is a member whose trait refuses [param condition]
## (Steady: the guild's Taunted).
func refuses_condition(e: Entity, condition: ConditionDef) -> bool:
	var guild := _guild()
	if e == null or condition == null or guild == null or not is_member(e) or condition != guild.taunt_condition:
		return false
	var member_trait := MemberBuilder.trait_of(guild, record_of(e))
	return member_trait != null and member_trait.taunt_immune


## Proposed addition (DECISIONS GU8's phase-3 note, Vanish): true when [param e] is a member carrying the guild's
## Hidden condition, so no enemy perceives it (EnemyBrain.choose_target).
func is_hidden(e: Entity) -> bool:
	var guild := _guild()
	if e == null or guild == null or guild.hidden_condition == null or not is_member(e) or e.conditions == null:
		return false
	return e.conditions.stacks_of(guild.hidden_condition) > 0


## Proposed: [param member] reached 0 HP (DeathService, GU28). On an ironman profile it dies (its uid joins
## [member dead]); otherwise it falls (its gear is written to its record first, then its uid joins [member fallen]).
## Returns true for a death. The caller records the DEATH, the line and the removal.
func on_member_down(member: Entity) -> bool:
	var record := record_of(member)
	var uid := member.member_uid
	var ironman := _run != null and _run.profile != null and _run.profile.ironman
	# DECISIONS MS5: a member that falls drops its cast request.
	orders.cancel_request(member.id)
	if member == pet:
		# DECISIONS PE10: the pet runs home hurt, or dies on an ironman profile; it has no gear to write.
		pet_died = ironman
		pet_fell = not ironman
		_changed = true
		return ironman
	if ironman:
		if not dead.has(uid):
			dead.append(uid)
	else:
		MemberBuilder.sync_to_record(member, record)
		if not fallen.has(uid):
			fallen.append(uid)
	_changed = true
	return ironman


## Proposed: an enemy hit [param victim] (DamageService): remembered for the Defensive stance and "an enemy hitting the
## hero" (GU21, GU25). Ignored unless the attacker is hostile to the party and the victim is the hero or a member.
func note_hit(attacker: Entity, victim: Entity) -> void:
	if attacker == null or victim == null or _run == null or is_empty() or attacker.faction != Enums.Faction.MONSTER:
		return
	var round_index := _round()
	if victim == _run.player:
		_hit_hero[attacker.id] = round_index
		_hit_party[attacker.id] = round_index
	elif members.has(victim):
		_hit_party[attacker.id] = round_index
		var hits: Dictionary = _hit_member.get(victim.id, {})
		hits[attacker.id] = round_index
		_hit_member[victim.id] = hits


## True when [param enemy] hit the hero in the last [constant RECENT_ROUNDS] rounds.
func hit_hero_recently(enemy: Entity) -> bool:
	return enemy != null and _hit_hero.has(enemy.id) and _round() - int(_hit_hero[enemy.id]) < RECENT_ROUNDS


## True when [param enemy] hit the hero or a member in the last [constant RECENT_ROUNDS] rounds.
func hit_party_recently(enemy: Entity) -> bool:
	return enemy != null and _hit_party.has(enemy.id) and _round() - int(_hit_party[enemy.id]) < RECENT_ROUNDS


## Proposed (GU21, the Passive stance): true when [param enemy] hit the member [param member] in the last
## [constant RECENT_ROUNDS] rounds.
func hit_member_recently(enemy: Entity, member: Entity) -> bool:
	if enemy == null or member == null:
		return false
	var hits: Dictionary = _hit_member.get(member.id, {})
	return hits.has(enemy.id) and _round() - int(hits[enemy.id]) < RECENT_ROUNDS


## Proposed: the hero moved from [param from_cell] to [param to_cell] this round (TurnSystem, after its action): a
## following member keeps off the cell ahead of that step (GU25). Anything but a one-cell step clears the heading.
func note_hero_step(from_cell: Vector2i, to_cell: Vector2i) -> void:
	_heading = to_cell - from_cell if Dir8.is_adjacent(from_cell, to_cell) else Vector2i.ZERO


## The direction of the hero's last one-cell step (Vector2i.ZERO when it did not step).
func hero_heading() -> Vector2i:
	return _heading


## Proposed: a kill by the party member [param attacker] (DeathService): counted on its record and in the summary.
func note_kill(attacker: Entity) -> void:
	if attacker == null or not members.has(attacker):
		return
	if attacker == pet:
		# DECISIONS PE23: the pet's kills, on its record (the working copy, kept at a saved leave).
		_pet_kills += 1
		if pet_record != null:
			pet_record.record["kills"] = int(pet_record.record.get("kills", 0)) + 1
		return
	var record := record_of(attacker)
	if record == null:
		return
	_kills[record.uid] = int(_kills.get(record.uid, 0)) + 1
	record.record["kills"] = int(record.record.get("kills", 0)) + 1


## Proposed: damage dealt by the party member [param attacker] (DamageService), for the run summary.
func note_damage(attacker: Entity, amount: float) -> void:
	if attacker == null or amount <= 0.0 or not members.has(attacker):
		return
	_damage[attacker.member_uid] = float(_damage.get(attacker.member_uid, 0.0)) + amount


## Writes every living member's gear and belt into [param profile]'s records (the leave commit; GU30). A fallen
## member's record was written when it fell; a dead member keeps nothing.
func sync_to_profile(profile: PlayerProfile) -> void:
	if profile == null:
		return
	for member: Entity in living():
		MemberBuilder.sync_to_record(member, profile.companion(member.member_uid))


## The uids of this run's guild members in slot order (**changed**: never the pet's, PE13).
func uids() -> PackedStringArray:
	var out := PackedStringArray()
	for member: Entity in members:
		if member != pet:
			out.append(member.member_uid)
	return out


## Addition (DECISIONS PE25): the run summary's pet line (RunResult.pet): [code]{uid, name, species, start_level,
## end_level, kills, fell, died, tamed, kept}[/code]; [param saved] is true for a saved leave (a tamed pet is kept only
## then, and not when it died). Empty without a pet.
func pet_summary(saved: bool) -> Dictionary:
	if pet == null or pet_record == null:
		return {}
	var kept := not pet_died and (saved or not tamed)
	return {"uid": pet_record.uid, "name": pet_record.name, "species": pet_record.species_id,
		"start_level": _pet_start_level, "end_level": pet_record.level, "kills": _pet_kills, "fell": pet_fell,
		"died": pet_died, "tamed": tamed, "kept": kept}


## The run summary's member lines (RunResult.members): {uid, name, start_level, end_level, points, kills, damage,
## wage_before, wage_after, fell, died}.
func summary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guild := _guild()
	for member: Entity in members:
		var record := record_of(member)
		if record == null:
			continue
		var start: int = _start_levels.get(record.uid, record.level)
		var points: Array[StringName] = []
		for attribute: Variant in _points.get(record.uid, []):
			points.append(StringName(attribute))
		out.append({"uid": record.uid, "name": record.name, "start_level": start, "end_level": record.level,
				"points": points, "kills": int(_kills.get(record.uid, 0)),
				"damage": float(_damage.get(record.uid, 0.0)),
				"wage_before": Payroll.wage_at(record, start, guild), "wage_after": Payroll.wage_of(record, guild),
				"fell": fallen.has(record.uid), "died": dead.has(record.uid)})
	return out


## Proposed (GU21, UI_DESIGN 13.18): notes a Scout report by [param member] at [param cell] (an enemy's cell, or
## [constant PartyOrders.NO_CELL] for "nothing more to scout") for the HUD's minimap ping; the party changed.
func note_report(member: Entity, cell: Vector2i) -> void:
	_reports.append({"member_id": member.id if member != null else 0, "cell": cell})
	_changed = true


## Proposed: the Scout reports since the last call, oldest first (the HUD pings them once).
func take_reports() -> Array[Dictionary]:
	var out := _reports.duplicate()
	_reports.clear()
	return out


## Proposed: true once after something the party frames show changed outside the HP and mana events (an order, a
## level, a fall); RunSession turns it into party_changed.
func take_changed() -> bool:
	var was := _changed
	_changed = false
	return was


## Proposed: marks the party changed (RunSession.order).
func mark_changed() -> void:
	_changed = true


## Drops the run and the members (RunSession.dispose(); the registry disposes the entities).
func dispose() -> void:
	members.clear()
	pet = null
	_run = null


func _guild() -> GuildConfig:
	return _run.game.guild if _run != null and _run.game != null else null


# DECISIONS PE9: the living pet gains its share of a member's gain [param member_gain] by [param curve]; each level
# adds its kind's HP and Attack (PetBuilder.apply_level) and records LEVEL_UP with its id and "Nibbles reaches level 3."
func _grant_pet_xp(member_gain: int, curve: LevelCurve) -> void:
	if pet == null or not pet.is_alive() or pet_record == null or _run == null or _run.game == null:
		return
	var rules := _run.game.pets
	# Milestone 22 step 6 (DECISIONS LV28): up to the owner's level under level rules.
	var owner := PetProgress.owner_cap(_run.game, MonsterLevels.hero_level(_run))
	var levels := PetProgress.add_xp(pet_record, PetProgress.gain_for(member_gain, rules), curve, rules, owner)
	if levels <= 0:
		return
	var species := rules.species_def(StringName(pet_record.species_id))
	var level := pet_record.level - levels
	for i: int in levels:
		level += 1
		PetBuilder.apply_level(_run, pet, species, level)
		# DECISIONS LV4: the pet's entity keeps its level.
		pet.level = level
		_emit(VisualEvent.level_up(level, pet.id))
		_emit(VisualEvent.log_line("%s reaches level %d." % [pet_record.name, level], VisualEvent.TONE_PROGRESS))
	_changed = true


func _round() -> int:
	return _run.turns.round_index if _run != null and _run.turns != null else 0


func _emit(ev: VisualEvent) -> void:
	if _run != null and _run.recorder != null:
		_run.recorder.emit(ev)
