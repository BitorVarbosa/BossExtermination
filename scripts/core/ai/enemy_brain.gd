class_name EnemyBrain
extends RefCounted
## An enemy's decision maker (ARCHITECTURE §7.8; dungeon_ai spec §2.21-2.23, §3.13-3.17): perception with memory,
## read-only state for the behaviours and every primitive they combine. A shared, stateless EnemyBehavior only orders
## these primitives, so a new behaviour needs no brain edit. The AI draws no randomness: wander is a deterministic
## rotation and every scan follows Dir8.ALL8 or the registry order (ARCHITECTURE §6.4).
##
## Perception (DECISIONS G26, README I3), updated at the start of every [method decide]: the enemy perceives the
## player when the player is within [member aggro_range] and in line of sight (LineOfSight, symmetric: G14), or
## within rules.hearing_radius cells (Chebyshev) through walls ([method perceives]). Perceiving moves
## [member last_seen] to the player's cell and resets [member turns_unseen]. Noticing (the first perception, or the
## first one after forgetting) records a POPUP "!" in the warning colour and the LOG line "The {enemy} notices you!";
## [member turns_unseen] then counts the decisions without perception, and reaching rules.forget_turns forgets the
## player with a POPUP "?" and "The {enemy} loses track of you." (ARCHITECTURE §16, UI_DESIGN 8.5). Both popups carry
## [constant ALERT_TAG], the replay's FloatAlert style (UI_DESIGN 8.3), and both LOG lines the enemy's entity_id, so
## the presentation can leave out the alerts of an enemy the player cannot see (the core records them whatever the
## field of view: an enemy may hear the player through a wall). A noticing enemy pursues the last known
## position, never a cell it cannot know, and it aims at the player's own cell (a ranged pick, holding its range, a
## blink) only while it perceives the player. These popups and lines are the only events the brain records; its
## actions record the rest.
##
## Every move primitive obeys the free-cell and corner rules of DungeonFloor.can_step (G13, G17) and gives no move
## for an entity that cannot walk ([member Entity.can_move] false: MoveAction refuses it), and every cast check goes
## through CastValidator (G18), so a decision built from these primitives validates.
##
## The state fields ([member player], [member current_floor], [member distance], [member perceived]) belong to the
## last decision: they are read before the enemy acts, so after its move they are stale. A presentation query that
## reads the brain between decisions (threats, the awareness stripe) calls [method refresh] first and never
## [method decide] or [method update_perception], which count unseen turns and record alerts.
##
## BE phase A3 removed stealth (noise, glimpses and suspicion: G26 stands alone), the guild party (its target choice,
## the Taunted and Hidden rules) and the traps (the unaware avoid no trap cells): the brain aims at the hero.
##
## Lurkers (DECISIONS CU9): while its entity lurks ([member Entity.lurking]) it perceives nobody and records nothing;
## [method reveal] (its behaviour's reveal range), [method alert_to] (hurt) and [method notice_silently] end the lurk.

## Proposed: [member distance] when there is no living player.
const NO_PLAYER_DISTANCE := 1 << 30
## Proposed: [method in_aggro] holds within this many times [member aggro_range] of the last known position
## (ARCHITECTURE §7.8).
const PURSUIT_FACTOR := 1.5
## Proposed: the expansion limit of the entity-blocked chase search. A goal walled in by other entities explores its
## whole region; past this limit the entity-ignoring fallback decides (G27). No 28 x 28 floor reaches it.
const CHASE_MAX_EXPLORED := 512
## Proposed: the colour of the "!" and "?" popups, UI_DESIGN 9.1 [code]warning[/code] (#F0943C).
const ALERT_COLOR := Color(0.9411765, 0.5803922, 0.23529412)
## Proposed: the popup over an enemy that notices the player.
const NOTICED_TEXT := "!"
## Proposed: the popup over an enemy that loses track of the player.
const LOST_TEXT := "?"
## Proposed: the POPUP style tag ([member VisualEvent.tag]) of the "!" and "?" alerts: the replay draws them in the
## FloatAlert style (UI_DESIGN 8.3), as the combat popups carry CombatText's style tags.
const ALERT_TAG := &"alert"

## True once it has noticed the player, until it forgets.
var noticed: bool = false
## The player's last known cell (meaningful while [member noticed]).
var last_seen: Vector2i = Vector2i.ZERO
## Consecutive decisions without perceiving the player (it forgets at rules.forget_turns).
var turns_unseen: int = 0
## The entity this brain drives.
var self_entity: Entity
## The entity it aims at, refreshed at the start of [method decide] (and by [method refresh]): the run's player.
var player: Entity
## The floor it stands on, refreshed at the start of [method decide] (and by [method refresh]).
var current_floor: DungeonFloor
## The run.
var run: RunSession
## The Chebyshev distance to the player, refreshed at the start of [method decide] and by [method refresh]
## ([constant NO_PLAYER_DISTANCE] without a living player).
var distance: int = NO_PLAYER_DISTANCE
## Perception radius in cells (the template's aggro_range).
var aggro_range: int = 12
## Proposed: true when the last perception update (or [method refresh]) saw or heard the player, so it knows where the
## player stands now.
var perceived: bool = false
## Addition (milestone 22 step 3, DECISIONS LV15 as the user changed it on 2026-11-09): the behaviour deciding in place
## of its template's (a boss's BossBehavior, set by Bosses.make_boss); null keeps the template's.
var behavior_override: EnemyBehavior = null

# Wander rotation counter: advanced by every wander move (dungeon_ai spec §3.15).
var _wander_step: int = 0
# Default rules for a run without a GameConfig (tests), created on first use.
var _fallback_rules: GameRules


## Proposed: the brain of [param host] in [param session]; [member aggro_range] comes from the host's template.
func _init(host: Entity = null, session: RunSession = null) -> void:
	self_entity = host
	run = session
	if host != null and host.template != null:
		aggro_range = host.template.aggro_range


## Addition (2026-11-14, DECISIONS UL16, the user's word: "in the case of a boss, it should stay dormant until it comes
## into view [...] then from there it can try to detect the player as normal"): true for a floor boss the hero has not
## seen yet (its [member Entity.seen], set as the round's field of view reaches its cell; BossRoom's first sight
## follows). A dormant boss perceives nothing and waits, whatever it could see or hear, so it never walks to its lair's
## gate before the hero reaches it; from the round after the hero first sees it, it notices as any enemy.
func is_dormant() -> bool:
	return self_entity != null and self_entity.boss != null and not self_entity.seen


## Proposed: true when it takes turns: alive, with a behaviour whose acts_each_turn is set (ARCHITECTURE §6.1 step 5).
func wants_turn() -> bool:
	var behavior := _behavior()
	return self_entity != null and self_entity.is_alive() and behavior != null and behavior.acts_each_turn


## Proposed: re-reads [member current_floor], [member player], [member distance] and [member perceived]
## ([method perceives] at the player's cell) from the run and its own cell, and nothing else: its memory
## ([member noticed], [member last_seen], [member turns_unseen]) does not change and nothing is recorded.
## [method update_perception] starts with it. A pure presentation query calls it before reading the state or asking
## [method can_melee] or [method pick_ready_ranged_skill] between decisions ("searching" = noticed and not perceived).
func refresh() -> void:
	current_floor = run.current_floor if run != null else null
	player = run.player if run != null else null
	if self_entity == null or current_floor == null or not _has_player():
		distance = NO_PLAYER_DISTANCE
		perceived = false
	else:
		distance = Dir8.chebyshev(self_entity.cell, player.cell)
		perceived = perceives(player.cell)


## Proposed: true when this enemy would perceive a player standing on [param cell] (DECISIONS G26): within
## rules.hearing_radius cells (Chebyshev) through walls, or within [member aggro_range] and in line of sight. Pure:
## nothing is recorded or remembered, so the presentation may ask it ("searching" = noticed and not perceiving).
func perceives(cell: Vector2i) -> bool:
	var dfloor := _floor()
	if self_entity == null or dfloor == null:
		return false
	var gap := Dir8.chebyshev(self_entity.cell, cell)
	if gap <= _rules().hearing_radius:
		return true
	return gap <= aggro_range and LineOfSight.visible(dfloor, self_entity.cell, cell)


## Proposed: [method refresh], then the perception of the class description (sight within [member aggro_range],
## hearing within rules.hearing_radius, forgetting at rules.forget_turns), recording the noticed and lost popups and
## log lines. [method decide] calls it first; a query must not, since it
## changes the memory and records alerts.
func update_perception() -> void:
	refresh()
	if self_entity == null or current_floor == null or not _has_player():
		return
	# DECISIONS CU9: a lurker waiting unseen perceives nothing; its behaviour reveals it ([method reveal]).
	if is_lurking():
		return
	# DECISIONS UL16: a floor boss the hero has not seen yet is dormant: it perceives nothing.
	if is_dormant():
		return
	var rules := _rules()
	if perceived:
		last_seen = player.cell
		turns_unseen = 0
		if not noticed:
			noticed = true
			_alert(NOTICED_TEXT, "The %s notices %s!" % [self_entity.display_name(), CombatText.the_name(player, run)],
					VisualEvent.TONE_DANGER)
		return
	if not noticed:
		return
	turns_unseen += 1
	if turns_unseen >= rules.forget_turns:
		noticed = false
		turns_unseen = 0
		_alert(LOST_TEXT, "The %s loses track of you." % self_entity.display_name(), VisualEvent.TONE_INFO)


## Addition (DECISIONS CO21, ARCHITECTURE §22.4): this enemy has noticed the player on [param cell] without its popup
## or log line (DD: a bout started with every enemy aware of the party). Its memory moves there ([member last_seen],
## [member turns_unseen] 0); perception and forgetting then work as usual. A summon of an aware summoner starts this way
## too (ST16).
func notice_silently(cell: Vector2i) -> void:
	# DECISIONS CU9: an aware enemy no longer lurks (a bout's foes, an aware summoner's summons).
	if self_entity != null:
		self_entity.lurking = false
	noticed = true
	last_seen = cell
	turns_unseen = 0


## Proposed (wave 5): the player, standing on [param cell], hurt this enemy (DamageService: a hit or a blast of any
## amount, or a damage-over-time tick while it has not noticed). It notices the player as on a first sighting when it
## had not (the "!" popup and "The {enemy} notices you!", recorded like [method update_perception]'s), and its memory
## moves to [param cell] ([member last_seen], [member turns_unseen] 0), so an enemy hurt round a corner or beyond its
## sight pursues the attacker instead of standing idle while it is killed for free. Sight and hearing stay the only
## way to notice the player otherwise (DECISIONS G26); Unity's distance aggro made such an enemy chase anyway. A dead
## enemy ignores it. [param by] names who hurt it in the line ("notices you!" for
## null).
func alert_to(cell: Vector2i, by: Entity = null) -> void:
	if self_entity == null or not self_entity.is_alive():
		return
	# DECISIONS CU9: hurting a lurker reveals it.
	self_entity.lurking = false
	last_seen = cell
	turns_unseen = 0
	if not noticed:
		noticed = true
		var who := CombatText.the_name(by, run) if by != null else "you"
		_alert(NOTICED_TEXT, "The %s notices %s!" % [self_entity.display_name(), who], VisualEvent.TONE_DANGER)


## This turn's action: [method update_perception], then [code]self_entity.template.behavior.decide(self)[/code]. A
## missing behaviour or a null decision gives a Wait.
func decide() -> Action:
	update_perception()
	# DECISIONS UL16: a dormant boss waits where it stands until the hero sees it.
	if is_dormant():
		return wait()
	var behavior := _behavior()
	if behavior == null:
		return wait()
	var action := behavior.decide(self)
	return action if action != null else wait()


## True when it has noticed a living player and is within [constant PURSUIT_FACTOR] x [member aggro_range] cells
## (Chebyshev) of the last known position.
func in_aggro() -> bool:
	if not noticed or self_entity == null or not _has_player():
		return false
	return Dir8.chebyshev(self_entity.cell, last_seen) <= PURSUIT_FACTOR * aggro_range


## True when a living player is on a neighbouring cell (diagonals included; [member distance] == 1).
func adjacent() -> bool:
	return _has_player() and distance == 1


## Proposed: true when the player is adjacent and the basic attack would validate (CastValidator; DECISIONS G13 forbids
## a diagonal attack across a wall corner, so such a neighbour is chased round the corner instead of waited on).
## Addition (DECISIONS ST22): only once it has noticed the hero (an adjacent hero is always heard first).
func can_melee() -> bool:
	if not noticed or not adjacent():
		return false
	var basic := _basic_skill()
	return basic != null and can_cast_at(basic, player.cell)


## Its HP fraction: 1 without stats, 0 when its max HP is <= 0 (dungeon_ai spec Q-AI12).
func health_fraction() -> float:
	return 1.0 if self_entity == null else _fraction_of(self_entity)


## A WaitAction.
func wait() -> Action:
	return WaitAction.new()


## Its basic attack aimed at the player's cell, or a Wait without a player or a basic skill (validation turns an
## attack out of reach into a Wait; behaviours ask [method can_melee] first).
func basic_attack() -> Action:
	var basic := _basic_skill()
	if basic == null or not _has_player():
		return wait()
	return cast_at(basic, player.cell)


## One step toward the last known position: the first step of an A* path on which other blocking entities block (the
## occupied goal allowed), when that step is free. Otherwise (DECISIONS G27, README I2) the first step of a path that
## ignores entities, again only when that cell is free, so a queue moves up behind its leader; else a Wait. A Wait too
## when it has not noticed the player, already stands on the last known position or cannot walk.
func chase_step() -> Action:
	var dfloor := _floor()
	if not _can_walk() or dfloor == null or not noticed or last_seen == self_entity.cell:
		return wait()
	var path: Array[Vector2i] = []
	if Pathfinder.find_path(dfloor, self_entity.cell, last_seen, _blocked_by_other, true, path, CHASE_MAX_EXPLORED) \
			and not path.is_empty() and dfloor.can_step(self_entity.cell, path[0], self_entity):
		return MoveAction.new(path[0])
	if Pathfinder.find_path(dfloor, self_entity.cell, last_seen, Callable(), true, path) \
			and not path.is_empty() and dfloor.can_step(self_entity.cell, path[0], self_entity):
		return MoveAction.new(path[0])
	return wait()


## A MoveAction to the first neighbour in Dir8.ALL8 order it can step to (free, no corner cutting) that has the
## greatest Chebyshev distance to the player, when that distance is strictly greater than the current one; null when
## no step gets farther or it cannot walk (cornered: the behaviour falls through, G27).
func flee_step() -> Action:
	var dfloor := _floor()
	if not _can_walk() or dfloor == null or not _has_player():
		return null
	var best := self_entity.cell
	var best_distance := Dir8.chebyshev(self_entity.cell, player.cell)
	for d: Vector2i in Dir8.ALL8:
		var c := self_entity.cell + d
		if not dfloor.can_step(self_entity.cell, c, self_entity):
			continue
		var away := Dir8.chebyshev(c, player.cell)
		if away > best_distance:
			best_distance = away
			best = c
	return MoveAction.new(best) if best != self_entity.cell else null


## A deterministic rotation through the neighbours it can step to, listed in Dir8.ALL8 order: the one at index
## (wander counter + spawn_seq) modulo their count, then the counter advances (no RNG; dungeon_ai spec §3.15). A Wait,
## with the counter unchanged, when it is boxed in or cannot walk.
func wander() -> Action:
	var dfloor := _floor()
	if not _can_walk() or dfloor == null:
		return wait()
	var options: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		var c := self_entity.cell + d
		if dfloor.can_step(self_entity.cell, c, self_entity):
			options.append(c)
	if options.is_empty():
		return wait()
	var pick := options[(_wander_step + self_entity.spawn_seq) % options.size()]
	_wander_step += 1
	return MoveAction.new(pick)


## [param skill] aimed at the player's cell (its own cell for a SELF skill, or without a living player), or a Wait for a
## null skill.
func cast(skill: SkillDef) -> Action:
	if skill == null:
		return wait()
	return cast_at(skill, player.cell if _has_player() else _own_cell())


## [param skill] aimed at [param aim] (forced to its own cell for a SELF skill), or a Wait for a null skill. For an
## ENTITY step the plan names the combatant standing on the aim as the chosen target.
func cast_at(skill: SkillDef, aim: Vector2i) -> Action:
	if skill == null or self_entity == null:
		return wait()
	return UseSkillAction.new(skill, _plan(skill, aim))


## The first available skill, in acquisition order, that is not basic, not SELF, offensive, ready ([method is_ready]),
## within range of the player and, when it requires it, in line of sight, and that the full CastValidator accepts
## aimed at the player (so the pick never wastes a turn); null when none qualifies or when it does not perceive the
## player this turn (DECISIONS G26: it only knows where the player stood). The first match wins, not the strongest
## (dungeon_ai spec §3.16, Q-AI9).
func pick_ready_ranged_skill() -> SkillDef:
	if self_entity == null or self_entity.skills == null or not _has_player() or not perceived:
		return null
	for skill: SkillDef in self_entity.skills.available():
		if _is_ranged_attack(skill) and is_ready(skill) and _reaches_player(skill) and can_cast_at(skill, player.cell):
			return skill
	return null


## True when [param skill]'s cooldown is over at the current round (DECISIONS G3) and its mana cost is affordable
## (range, line of sight and availability unchecked).
func is_ready(skill: SkillDef) -> bool:
	if skill == null or self_entity == null or self_entity.skills == null:
		return false
	if self_entity.skills.cooldown_left(skill, _round_index()) > 0:
		return false
	return _affordable(skill)


## Proposed: [method can_cast_at] aimed at the player's cell, or at its own cell for a SELF skill; false for a
## targeted skill without a living player.
func can_cast(skill: SkillDef) -> bool:
	if skill == null or self_entity == null:
		return false
	if _first_step(skill).mode == Enums.TargetMode.SELF:
		return can_cast_at(skill, self_entity.cell)
	return _has_player() and can_cast_at(skill, player.cell)


## True when the full CastValidator accepts [param skill] aimed at [param aim] (a SELF skill: its own cell), with the
## plan [method cast_at] would build.
func can_cast_at(skill: SkillDef, aim: Vector2i) -> bool:
	if skill == null or self_entity == null or run == null:
		return false
	return CastValidator.validate(run, self_entity, _plan(skill, aim), false).is_empty()


## The most wounded living ally (same faction, not itself, HP fraction below 1) within [param max_range] cells, ties
## going to the earliest registered (EntityRegistry.live order); null when none (DECISIONS G16, dungeon_ai spec §3.17).
func lowest_health_ally(max_range: int) -> Entity:
	if self_entity == null or run == null or run.registry == null:
		return null
	var best: Entity = null
	var best_fraction := 1.0
	for e: Entity in run.registry.live():
		if e == self_entity or not e.is_combatant() or e.faction != self_entity.faction:
			continue
		if Dir8.chebyshev(self_entity.cell, e.cell) > max_range:
			continue
		var fraction := _fraction_of(e)
		if fraction < best_fraction:
			best = e
			best_fraction = fraction
	return best


## For a ranged attacker whose skills are cooling down: a Wait when it perceives the player, who is not adjacent and
## within range (and, when needed, line of sight) of one of its ranged attacks that it can pay for, so it holds
## position instead of walking into melee (DECISIONS G27, README I4); else [method chase_step] (an attack it can never
## afford again would hold it in place for good: enemies regain no mana).
func hold_or_reposition() -> Action:
	if perceived and _has_player() and not adjacent() and _player_in_casting_range():
		return wait()
	return chase_step()


## Proposed: true when [param skill] does nothing but put conditions on its caster (ApplyConditionEffect with
## apply_to_caster) and every one of them is already at its max stacks here (at least 1, as ConditionsComponent caps
## them), so casting it again would change nothing (the Berserker's second Enrage: dungeon_ai spec Q-AI11). False when
## it cannot tell (no conditions component).
func self_buffs_maxed(skill: SkillDef) -> bool:
	if skill == null or self_entity == null or self_entity.conditions == null:
		return false
	var found := false
	for effect: SkillEffect in skill.effects:
		if effect == null:
			continue
		var buff := effect as ApplyConditionEffect
		if buff == null or not buff.apply_to_caster or buff.condition == null:
			return false
		if self_entity.conditions.stacks_of(buff.condition) < maxi(1, buff.condition.max_stacks):
			return false
		found = true
	return found


## Addition (DECISIONS CU9): true while its entity is a lurker waiting unseen ([member Entity.lurking]).
func is_lurking() -> bool:
	return self_entity != null and self_entity.lurking


## Addition (DECISIONS CU9): the living hero when it stands within [param max_range] cells (Chebyshev, through walls:
## a lurker feels it come), else null. Pure. (BE phase A3: DD's nearest party member; the party went.)
func party_member_within(max_range: int) -> Entity:
	if self_entity == null or run == null:
		return null
	var hero := run.player
	if hero == null or not hero.is_alive() or Dir8.chebyshev(self_entity.cell, hero.cell) > max_range:
		return null
	return hero


## Addition (DECISIONS CU9): a lurker shows itself: [member Entity.lurking] ends, and it notices [param by] (the hero
## that came close) as on a first sighting, the "!" popup and "The {enemy} notices you!" recorded like
## [method update_perception]'s, its memory on that cell; then [method refresh] re-reads its target.
## Nothing else changes when it was not lurking.
func reveal(by: Entity) -> void:
	if self_entity == null or not self_entity.lurking:
		return
	self_entity.lurking = false
	refresh()
	if by == null:
		return
	last_seen = player.cell if perceived and _has_player() else by.cell
	turns_unseen = 0
	if not noticed:
		noticed = true
		_alert(NOTICED_TEXT, "The %s notices %s!" % [self_entity.display_name(), CombatText.the_name(by, run)],
				VisualEvent.TONE_DANGER)


## Addition (DECISIONS CU9): the nearest living ally (its own faction, a combatant, not itself) within
## [param max_range] cells (Chebyshev) that has no stack of [param condition], ties going to the earliest registered
## (EntityRegistry.live order); null when none or for a null condition. The Supporter's buff target.
func nearest_ally_lacking(condition: ConditionDef, max_range: int) -> Entity:
	if self_entity == null or run == null or run.registry == null or condition == null:
		return null
	var best: Entity = null
	var best_gap := 0
	for e: Entity in run.registry.live():
		if e == self_entity or not e.is_combatant() or e.faction != self_entity.faction:
			continue
		var gap := Dir8.chebyshev(self_entity.cell, e.cell)
		if gap > max_range:
			continue
		if e.conditions != null and e.conditions.stacks_of(condition) > 0:
			continue
		if best == null or gap < best_gap:
			best = e
			best_gap = gap
	return best


## Addition (DECISIONS CU9): the condition [param skill] puts on its targets (its first ApplyConditionEffect that is
## not on the caster), or null: what a Supporter's buff gives.
static func buff_condition_of(skill: SkillDef) -> ConditionDef:
	if skill == null:
		return null
	for effect: SkillEffect in skill.effects:
		var apply := effect as ApplyConditionEffect
		if apply != null and not apply.apply_to_caster and apply.condition != null:
			return apply.condition
	return null


## Proposed: true when some neighbour of [param cell] (Dir8.ALL8) is free for standing (G17, this entity ignored): a
## summon or a blink can land there (DECISIONS G27).
func has_free_neighbour(cell: Vector2i) -> bool:
	var dfloor := _floor()
	if dfloor == null:
		return false
	for d: Vector2i in Dir8.ALL8:
		if dfloor.is_free(cell + d, self_entity):
			return true
	return false


## Drops every reference (Entity.dispose()).
func dispose() -> void:
	self_entity = null
	player = null
	current_floor = null
	run = null
	_fallback_rules = null


# The behaviour of its template (or [member behavior_override]), or null.
func _behavior() -> EnemyBehavior:
	if behavior_override != null:
		return behavior_override
	if self_entity == null or self_entity.template == null:
		return null
	return self_entity.template.behavior


func _has_player() -> bool:
	return player != null and player.is_alive()


# True when its entity can change cell by itself (MoveAction refuses the others).
func _can_walk() -> bool:
	return self_entity != null and self_entity.can_move


# The floor of this decision (the run's current floor before the first decision).
func _floor() -> DungeonFloor:
	if current_floor != null:
		return current_floor
	return run.current_floor if run != null else null


func _own_cell() -> Vector2i:
	return self_entity.cell if self_entity != null else Vector2i.ZERO


func _rules() -> GameRules:
	if run != null and run.game != null and run.game.rules != null:
		return run.game.rules
	if _fallback_rules == null:
		_fallback_rules = GameRules.new()
	return _fallback_rules


func _round_index() -> int:
	return run.turns.round_index if run != null and run.turns != null else 0


func _basic_skill() -> SkillDef:
	if self_entity == null or self_entity.skills == null:
		return null
	return self_entity.skills.basic_attack()


# True when its mana covers [param skill]'s cost (enemies regain no mana, so a cost it cannot pay stays unpaid).
func _affordable(skill: SkillDef) -> bool:
	if skill.mana_cost <= 0:
		return true
	var stats := self_entity.stats
	return stats != null and stats.mana != null and stats.mana.current >= skill.mana_cost


# The chase's dynamic blocker: a blocking entity other than itself (the start cell is never asked).
func _blocked_by_other(c: Vector2i) -> bool:
	return _floor().occupancy.blocker_at(c, self_entity) != null


# The one-step plan of a cast of [param skill] at [param aim] (its own cell for a SELF skill), naming the combatant on
# the aim for an ENTITY step.
func _plan(skill: SkillDef, aim: Vector2i) -> CastPlan:
	var first := _first_step(skill)
	var at := self_entity.cell if first.mode == Enums.TargetMode.SELF else aim
	var plan := CastPlan.single(skill, at)
	var dfloor := _floor()
	if first.mode == Enums.TargetMode.ENTITY and dfloor != null:
		var victim := dfloor.occupancy.combatant_at(at)
		if victim != null and victim != self_entity:
			plan.selections[0].entity_ids = PackedInt32Array([victim.id])
	return plan


static func _first_step(skill: SkillDef) -> TargetStep:
	return skill.all_steps()[0]


# A skill the ranged pick may use: not basic, aimed (not SELF) and offensive.
static func _is_ranged_attack(skill: SkillDef) -> bool:
	return skill != null and not skill.is_basic and _first_step(skill).mode != Enums.TargetMode.SELF \
			and skill.is_offensive()


# True when step 0 of [param skill] reaches the player from here: range and, when required, line of sight.
func _reaches_player(skill: SkillDef) -> bool:
	var first := _first_step(skill)
	if Dir8.chebyshev(self_entity.cell, player.cell) > first.max_range:
		return false
	return not first.requires_los or LineOfSight.visible(_floor(), self_entity.cell, player.cell)


# True when the player is within reach of one of its ranged attacks that it can pay for (hold_or_reposition).
func _player_in_casting_range() -> bool:
	if self_entity == null or self_entity.skills == null:
		return false
	for skill: SkillDef in self_entity.skills.available():
		if _is_ranged_attack(skill) and _affordable(skill) and _reaches_player(skill):
			return true
	return false


# The HP fraction of [param e]: 1 without stats or HP, 0 when its maximum is <= 0.
static func _fraction_of(e: Entity) -> float:
	if e.stats == null or e.stats.hp == null:
		return 1.0
	var top := e.stats.hp.maximum()
	if top <= 0.0:
		return 0.0
	return clampf(e.stats.hp.current / top, 0.0, 1.0)


# Records the alert POPUP [param popup_text] (tagged [param tag], in [param color]) over this enemy and the LOG
# [param line] in [param tone], both carrying its entity id.
func _alert(popup_text: String, line: String, tone: StringName, tag: StringName = ALERT_TAG,
		color: Color = ALERT_COLOR) -> void:
	if run == null or run.recorder == null:
		return
	var popup := VisualEvent.popup(self_entity.id, self_entity.cell, popup_text, color)
	popup.tag = tag
	run.recorder.emit(popup)
	var entry := VisualEvent.log_line(line, tone)
	entry.entity_id = self_entity.id
	run.recorder.emit(entry)
