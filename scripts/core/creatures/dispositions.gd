class_name Dispositions
extends RefCounted
## BE phase B3 (GDD §11.1, §11.4, §11.11): the disposition layer's run-wide rules. Pure core; never instantiated.
## - [method setup] makes a spawned entity an island creature: its home (the spawn cell), roam radius and leash (its
##   template's; none for Timid and Skittish kinds), its disposition (its behaviour's) and its two hook handlers (the
##   evade ward, Leash.ward_handler, and Recovering, Leash.turn_handler). EnemyBrain calls it for every template whose
##   behaviour is an island one ([method EnemyBehavior.island]): summons, director spawns and guardians included.
## - [method provoke]: a non-hostile creature hurt by the hero (EnemyBrain.alert_to) becomes provoked: "!" and "The
##   Owlbear is provoked!" (Timid and Skittish: a white "!" and "The Coin Goblin panics and runs!"), and its group
##   answers.
## - [method alert_group]: when a creature notices the hero or becomes provoked, every member of its group
##   ([member Entity.group_id]) within Chebyshev [constant GROUP_RADIUS] of it and inside the activity bubble notices
##   the hero silently, and the non-hostile ones are provoked (Timid and Skittish members flee); one log line per alert
##   ("The herd turns on you!"). No wider pack or noise rule: fighting one group never pulls another.
## - [method ward_disturbed]: a ward (a shrine's chest, a big chest, a structure) disturbed by the hero alerts its
##   guardians ([member Entity.ward_id]) as a hit would; [method install] registers it on the run's VICTIM_ALERTED, so
##   a hit on a ward alerts its guardians.
## - [method header_word], [method disposition_line], [method threat_line], [method is_threat]: the words §11.11 shows.

## GDD §11.1: the reach of a group alert (Chebyshev, from the creature that noticed or was provoked).
const GROUP_RADIUS := 8
## GDD §4.10, §11.4: the activity bubble's radius; group alerts reach only members inside it.
const BUBBLE_RADIUS := 24
## GDD §11.4: a guardian's roam radius and leash (shrine guardians, structure guardians, big-chest guards).
const GUARDIAN_ROAM := 2
const GUARDIAN_LEASH := 8
## GDD §11.1: the popup of a provoked creature, and the colour of a Timid or Skittish one's ("a white !").
const PROVOKED_TEXT := "!"
const PANIC_COLOR := Color.WHITE

# The meta key marking an entity whose hook handlers are registered (setup may run twice for a guardian).
const _HOOKED := &"be_creature_hooks"
# The meta key marking a run whose VICTIM_ALERTED observer is installed.
const _INSTALLED := &"be_dispositions"


## Registers the run-wide rules on [param run]'s hooks (GDD §18.5; CONTRACTS.md §3): the VICTIM_ALERTED observer that
## alerts a hit ward's guardians. B7's WorldSession calls it once per run; tests call it themselves. Idempotent.
static func install(run: RunSession) -> void:
	if run == null or run.hooks == null or run.has_meta(_INSTALLED):
		return
	run.set_meta(_INSTALLED, true)
	run.hooks.add(HookRegistry.VICTIM_ALERTED, HookRegistry.OBSERVE, _on_victim_alerted)


## Makes [param e] an island creature (the class description): home [param home] (default its cell), roam radius and
## leash from its template (none for Timid and Skittish), disposition from its behaviour, and its evade ward and
## Recovering handlers on its hooks (once). B4 and B6 may then change home, roam_radius, leash, group_id and ward_id
## ([method make_guardian]).
static func setup(e: Entity, home: Vector2i = Entity.NO_CELL) -> void:
	if e == null:
		return
	e.home = home if home != Entity.NO_CELL else e.cell
	var template := e.template
	if template != null:
		e.roam_radius = maxi(0, template.roam_radius)
		e.leash = template.leash
		if template.behavior != null:
			e.disposition = template.behavior.disposition()
	if e.disposition == Enums.Disposition.TIMID or e.disposition == Enums.Disposition.SKITTISH:
		e.leash = -1
	if e.hooks != null and not e.has_meta(_HOOKED):
		e.set_meta(_HOOKED, true)
		e.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.INTERCEPT, Leash.ward_handler.bind(e))
		e.hooks.add(HookRegistry.TURN_STARTED, HookRegistry.OBSERVE, Leash.turn_handler.bind(e))


## Makes [param e] a guardian of [param ward] (GDD §11.4): its ward and group are the ward's id, roam [param roam] and
## leash [param leash] (2 and 8; the Living Armor 0 and 6). B4 calls it for the shrine guardians and big-chest guards,
## B6 for structure guardians.
static func make_guardian(e: Entity, ward: Entity, roam: int = GUARDIAN_ROAM, leash: int = GUARDIAN_LEASH) -> void:
	if e == null:
		return
	if e.home == Entity.NO_CELL:
		setup(e)
	e.ward_id = ward.id if ward != null else 0
	e.group_id = e.ward_id
	e.roam_radius = maxi(0, roam)
	e.leash = leash


## True when [param e] notices the hero on sight and attacks first (GDD §11.1): its behaviour's hostile_on_sight; true
## for an entity without a behaviour (DD's rule).
static func hostile_on_sight(e: Entity) -> bool:
	if e == null or e.template == null or e.template.behavior == null:
		return true
	return e.template.behavior.hostile_on_sight()


## [param brain]'s non-hostile creature is provoked (GDD §11.1): provoked, aware of the hero (its last known cell is
## the brain's), "!" and its line when [param announce], then its group's alert. Nothing when it already was.
static func provoke(brain: EnemyBrain, announce: bool) -> void:
	var e := brain.self_entity if brain != null else null
	if e == null or e.provoked or not e.is_alive():
		return
	e.provoked = true
	brain.noticed = true
	brain.turns_unseen = 0
	if announce:
		if e.disposition == Enums.Disposition.TIMID or e.disposition == Enums.Disposition.SKITTISH:
			brain.record_alert(PROVOKED_TEXT, "%s panics and runs!" % EnemyBrain.subject_of(e), VisualEvent.TONE_INFO,
					PANIC_COLOR)
		else:
			brain.record_alert(PROVOKED_TEXT, "%s is provoked!" % EnemyBrain.subject_of(e), VisualEvent.TONE_DANGER)
	alert_group(brain.run, e, brain.last_seen)


## [param brain]'s creature noticed the hero (GDD §11.1): its group is alerted.
static func on_noticed(brain: EnemyBrain) -> void:
	if brain == null or brain.self_entity == null:
		return
	alert_group(brain.run, brain.self_entity, brain.last_seen)


## The group alert of [param e] in [param run] with the hero on [param hero_cell] (the class description); returns how
## many members it alerted. One log line ([method group_line]) when it alerted any.
static func alert_group(run: RunSession, e: Entity, hero_cell: Vector2i) -> int:
	if run == null or e == null or e.group_id == 0 or run.current_floor == null:
		return 0
	var hero := run.player
	var alerted := 0
	for other: Entity in run.current_floor.occupancy.within(e.cell, GROUP_RADIUS):
		if other == e or other.group_id != e.group_id or not other.is_alive() or other.brain == null:
			continue
		if hero != null and Dir8.chebyshev(other.cell, hero.cell) > BUBBLE_RADIUS:
			continue
		if other.evading:
			continue
		var already := other.brain.noticed and (other.disposition == Enums.Disposition.HOSTILE or other.provoked)
		if already:
			continue
		other.brain.notice_silently(hero_cell)
		if other.disposition != Enums.Disposition.HOSTILE:
			other.provoked = true
		alerted += 1
	if alerted > 0 and run.recorder != null:
		var entry := VisualEvent.log_line(group_line(e), VisualEvent.TONE_DANGER)
		entry.entity_id = e.id
		run.recorder.emit(entry)
	return alerted


## The log line of [param e]'s group alert (GDD §11.1): "The herd scatters." (Timid and Skittish), "The herd turns on
## you!" (Passive beasts), "The crew drops their picks!" (troglodytes), else "The pack closes in!" (vermin, undead,
## imps).
static func group_line(e: Entity) -> String:
	if e.disposition == Enums.Disposition.SKITTISH or e.disposition == Enums.Disposition.TIMID:
		return "The herd scatters."
	var family := e.kind.family if e.kind != null else &""
	if family == &"troglodytes":
		return "The crew drops their picks!"
	if e.disposition == Enums.Disposition.PASSIVE and family == &"beasts":
		return "The herd turns on you!"
	return "The pack closes in!"


## The hero disturbed [param ward] in [param run] (GDD §11.4: its chest opened, a hit on it): every living guardian of
## it ([member Entity.ward_id]) is alerted as a hit would alert it (EnemyBrain.alert_to: a non-hostile one is provoked,
## a Hostile one notices the hero). Returns how many it alerted. B7's chest opening calls it; a hit on a ward reaches
## it through the VICTIM_ALERTED observer ([method install]).
static func ward_disturbed(run: RunSession, ward: Entity) -> int:
	if run == null or ward == null or ward.id == 0 or run.registry == null:
		return 0
	var hero := run.player
	var cell := hero.cell if hero != null else ward.cell
	var alerted := 0
	for e: Entity in run.registry.live():
		if e.ward_id != ward.id or e == ward or e.brain == null or not e.is_alive():
			continue
		var was := e.provoked or e.brain.noticed
		e.brain.alert_to(cell, hero)
		if not was and (e.provoked or e.brain.noticed):
			alerted += 1
	return alerted


## The header word of [param e] (GDD §11.11): UNAWARE, HUNTING YOU, SEARCHING, EVADING (Hostile); PASSIVE, PROVOKED,
## SEARCHING, EVADING (Passive); TIMID or SKITTISH, FLEEING, CORNERED (Timid, Skittish); "" without a brain. Pure
## (EnemyBrain.refresh only).
static func header_word(e: Entity) -> String:
	if e == null or e.brain == null or not e.is_alive():
		return ""
	var brain := e.brain
	brain.refresh()
	if e.evading:
		return "EVADING"
	match e.disposition:
		Enums.Disposition.PASSIVE:
			if not e.provoked:
				return "PASSIVE"
			return "PROVOKED" if brain.perceived else "SEARCHING"
		Enums.Disposition.TIMID, Enums.Disposition.SKITTISH:
			if brain.cornered:
				return "CORNERED"
			if brain.fleeing:
				return "FLEEING"
			return "TIMID" if e.disposition == Enums.Disposition.TIMID else "SKITTISH"
	if not brain.noticed:
		return "UNAWARE"
	return "HUNTING YOU" if brain.perceived else "SEARCHING"


## The disposition line of [param e]'s tooltip and Inspect window (GDD §11.11).
static func disposition_line(e: Entity) -> String:
	if e == null:
		return ""
	match e.disposition:
		Enums.Disposition.PASSIVE:
			return "Passive: fights back if attacked."
		Enums.Disposition.TIMID:
			return "Timid: flees if attacked; bites when cornered."
		Enums.Disposition.SKITTISH:
			return "Skittish: flees when you come within %d cells." % _flee_radius(e)
	return "Hostile: hunts you once it notices you."


## The threat line of [param e] for the states that need no damage forecast (GDD §11.11): the unaware, searching,
## evading, calm and fleeing lines; "" for the states whose line forecasts a hit (HUNTING YOU, PROVOKED, CORNERED: the
## presentation's threat query writes those).
static func threat_line(e: Entity) -> String:
	var word := header_word(e)
	match word:
		"UNAWARE":
			return "Hasn't noticed you · notices you within %d cells." % (e.brain.aggro_range if e.brain != null else 7)
		"SEARCHING":
			return "Has lost track of you."
		"EVADING":
			return "Evading: returning home, healing 10 % a turn; it can't be hurt until it gets there."
		"PASSIVE", "TIMID":
			return "Won't attack unless provoked."
		"SKITTISH":
			return "Flees if you come within %d cells." % _flee_radius(e)
		"FLEEING":
			return "Fleeing: it bites only when cornered."
	return ""


## The fight behaviour of [param template] (GDD §11.11 "Inspect BEHAVIOR" joins the disposition sentence and the fight
## sentence): a Hostile or Passive layer's wrapped fight, null for a Timid or Skittish layer (they never fight), the
## behaviour itself for any other (DD's, a boss's); null without one.
static func fight_of(template: EntityTemplate) -> EnemyBehavior:
	if template == null or template.behavior == null:
		return null
	var behavior := template.behavior
	if behavior is RoamIdle:
		return (behavior as RoamIdle).fight
	if behavior is PassiveBehavior:
		return (behavior as PassiveBehavior).fight
	if behavior is TimidBehavior or behavior is SkittishBehavior:
		return null
	return behavior


## True when [param e] counts as a threat (GDD §11.1: the danger map, rest refusal, travel stops, edge arrows): a
## Hostile once it noticed the hero, a Passive one while provoked, a Timid or Skittish one only when cornered and
## adjacent. DD's monsters (no home) count once they noticed, as in DD.
static func is_threat(e: Entity) -> bool:
	if e == null or e.brain == null or not e.is_alive() or e.evading:
		return false
	match e.disposition:
		Enums.Disposition.PASSIVE:
			return e.provoked
		Enums.Disposition.TIMID, Enums.Disposition.SKITTISH:
			return e.brain.cornered and e.brain.adjacent()
	return e.brain.noticed


# The VICTIM_ALERTED observer: a hit (or a dodged cast) on a ward alerts its guardians.
static func _on_victim_alerted(ctx: Object) -> void:
	var alert := ctx as AlertContext
	if alert == null or alert.victim == null or alert.run == null:
		return
	ward_disturbed(alert.run, alert.victim)


# The flee radius of a Skittish creature's behaviour (4 without one).
static func _flee_radius(e: Entity) -> int:
	var behavior: EnemyBehavior = e.template.behavior if e.template != null else null
	if behavior is SkittishBehavior:
		return (behavior as SkittishBehavior).flee_radius
	return 4
