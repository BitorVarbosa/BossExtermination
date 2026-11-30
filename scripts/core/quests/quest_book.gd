class_name QuestBook
extends RefCounted
## The hunt's quests (GDD §13.3-13.5; §18.5 calls the class Quests: QuestBook here, since the frozen table pipeline
## already names a constant Quests in tools/content/tables_build.gd): one QuestState per quest slot, built from the
## BuiltWorld's QuestSlots (M3a's fixed slots: QuestRules.fixed_quests, which the world module places), their progress
## hooks, the Accept and Complete acts (1 turn each, through PoiAction) and their views.
##
## Progress (GDD §13.3 "Goals and progress hooks"):
## - kills (KILL_KIND, KILL_FAMILY, SLAY_CHAMPION) through the run's ENTITY_DIED hook ([method install]), credited
##   exactly like kill XP: the killing request's attacker is the hero (hits, abilities, damage over time, Thorns,
##   hazards), DeathContext.quest_credit holds, and the victim is no summon. An Illuminated variant counts as its source
##   kind; director spawns and 0-XP kills count;
## - COLLECT live from the bag ([method note_bag], connected to the hero's Inventory.changed by [method install]): it
##   is READY while the bag holds N, and falls back to ACTIVE below N;
## - SCOUT at the round's close ([method note_position], after the field of view): within Chebyshev 2 of its landmark
##   with line of sight.
## Quest items (QuestDef.quest_drop: Proof of the Shadow's Grave Dust) drop only while needed; see
## [method roll_quest_drops] for the stream. READY plays a toast (ANNOUNCE [constant ANNOUNCE_READY]); every change
## bumps [member revision]. Run state, never saved. The POIs module (B5) owns it.

## The ANNOUNCE id of a quest turning READY ("Quest complete: return to Huntmaster Kessa.").
const ANNOUNCE_READY := &"quest_ready"
## The ANNOUNCE id of a quest turned in.
const ANNOUNCE_DONE := &"quest_done"
## The SCOUT reach: Chebyshev 2 from the landmark, with line of sight (GDD §13.3).
const SCOUT_RANGE := 2
## Refusal (no turn): Accept on a quest already taken.
const TAKEN_REASON := "You have already taken this quest."
## Refusal: Complete before the task is done.
const NOT_DONE_REASON := "The task is not done yet."
## Refusal: an act on a quest turned in.
const DONE_REASON := "This quest is already done."
## Refusal: a choice of three turned in without a pick.
const CHOOSE_REASON := "Choose your reward first."
## Refusal: a giver without a quest.
const NO_QUEST_REASON := "There is no quest here."
## "Bring 5 Raw Meat: you have 3." (shown in place of Complete).
const BRING_REASON := "Bring %d %s: you have %d."
## Log line of Accept: the title.
const ACCEPTED_LINE := "Quest accepted: %s."
## The READY toast and log line: the giver's name.
const READY_LINE := "Quest complete: return to %s."
## Log line of a turn-in: the title, then the rewards ("+34 XP, +48 gold, Keen Short Bow.").
const COMPLETE_LINE := "Quest complete: %s. %s"

## The quests in slot order.
var states: Array[QuestState] = []
## The rules (slots, rewards, weights).
var rules: QuestRules
## The level rules (kill XP and gold).
var levels: LevelRules
## The hunt's mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## The run seed: rewards roll on SeedService(run_seed).stream("quest:<id>").
var run_seed: int = 0
## The character's favored gear types (a choice of three's first item).
var favored_types: Array[ItemDef] = []
## The gear bases rewards draw from.
var gear_bases: Array[ItemDef] = []
## B2's gear roll (TraderStock's roller signature); invalid = the base as it is.
var gear_roller: Callable = Callable()
## The quest gold multiplier (the Hunter's Gamble; never Gold Find).
var gold_multiplier: float = 1.0
## The Lair Intel a clue quest's turn-in raises (null: none).
var intel: LairIntel
## The map memory whose giver glyphs and site circles it keeps (null: none).
var markers: MapMarkers
## True while QuestBook rolls quest drops itself in its ENTITY_DIED observer (see [method roll_quest_drops]); B7 clears
## it when B2's drop roll appends [method quest_drop_entries] to the victim's table instead.
var rolls_own_drops: bool = true
## Spawns a SLAY_CHAMPION quest's champion on Accept ([code]func(run: RunSession, quest: QuestState) -> Entity[/code]);
## M3a has no such quest, so it is unset and nothing spawns.
var champion_spawner: Callable = Callable()
## Bumped on every change (the tracker and the Quest Log redraw).
var revision: int = 0
## The tokens of the quests' texts: {boss}, {exclusive}, {direction} (from the camp toward the boss bearing).
var tokens: Dictionary = {}

var _by_giver: Dictionary[int, QuestState] = {}
var _hook_tokens: Array[int] = []
var _bag: Inventory
var _bag_run: WeakRef


## The quests of [param world]'s slots, under [param setup]'s rules (quest_rules, levels, favored types, gear bases,
## roller, gold multiplier); [param marks] and [param lair] are the map memory and Lair Intel they update (may be
## null).
static func build(world: BuiltWorld, setup: PoiSetup, marks: MapMarkers = null, lair: LairIntel = null) -> QuestBook:
	var quests := QuestBook.new()
	quests.markers = marks
	quests.intel = lair
	if setup != null:
		quests.rules = setup.quest_rules
		quests.levels = setup.levels
		quests.favored_types.assign(setup.favored_types)
		quests.gear_bases.assign(setup.bases())
		quests.gear_roller = setup.gear_roller
		quests.gold_multiplier = setup.gold_multiplier
	if world == null:
		return quests
	quests.mode = world.mode
	quests.run_seed = world.run_seed
	if world.boss != null:
		quests.tokens["boss"] = world.boss.display_name
	quests.tokens["direction"] = HuntText.compass(world.boss_bearing)
	if world.map != null and world.exclusive_region >= 0 and world.exclusive_region < world.map.regions.size():
		quests.tokens["exclusive"] = world.map.regions[world.exclusive_region].display_name
	elif world.boss != null:
		quests.tokens["exclusive"] = world.boss.exclusive_region_name
	for i: int in world.quest_slots.size():
		var slot := world.quest_slots[i]
		if slot == null or slot.quest == null:
			continue
		var region := ""
		var giver := world.registry.get_entity(slot.giver_id) if world.registry != null else null
		if giver != null and world.map != null:
			var r := world.map.region_of(giver.cell)
			region = r.display_name if r != null else ""
		quests.add_quest(slot.quest, slot.ring, slot.giver_id, slot.giver_name, slot.site_cell, slot.site_id, region)
	return quests


## Adds the quest [param def] offered by entity [param giver_id] in ring [param ring] (its slot comes next); the
## giver's shown name is its NpcDef's name_format around [param giver_name]. Returns its state.
func add_quest(def: QuestDef, ring: int, giver_id: int, giver_name: String, site_cell: Vector2i = Vector2i(-1, -1),
		site_id: int = 0, region_name: String = "") -> QuestState:
	var quest := QuestState.new()
	quest.def = def
	quest.slot = states.size()
	quest.ring = ring
	quest.giver_id = giver_id
	quest.giver_name = display_giver(def.giver if def != null else null, giver_name)
	quest.giver_region = region_name
	quest.site_cell = site_cell
	quest.site_id = site_id
	match quest.goal():
		Enums.QuestGoal.SCOUT, Enums.QuestGoal.SLAY_CHAMPION:
			quest.total = 1
		_:
			quest.total = maxi(1, def.amount if def != null else 1)
	quest.ring_level = QuestRewards.ring_level(rules, ring, mode)
	quest.item_level_cap = QuestRewards.item_level_cap(rules, ring, mode)
	quest.base_xp = QuestRewards.base_xp(def, quest.ring_level, levels)
	quest.gold = QuestRewards.base_gold(def, quest.ring_level, levels)
	states.append(quest)
	if giver_id > 0:
		_by_giver[giver_id] = quest
		if markers != null and quest.is_clue():
			markers.set_hunt_entity(giver_id)
	return quest


## The shown name of a giver of [param npc] drawn as [param drawn] ("Huntmaster Kessa"); the drawn name alone without
## an NpcDef or a format, the NpcDef's display name without a drawn name.
static func display_giver(npc: NpcDef, drawn: String) -> String:
	if npc == null:
		return drawn
	var raw := drawn
	if raw.is_empty():
		raw = npc.names[0] if not npc.names.is_empty() else npc.display_name
	if npc.name_format.is_empty():
		return raw
	return HuntText.format(npc.name_format, {"name": raw})


## Registers the progress hooks on [param run]: the ENTITY_DIED observer (kill credit, quest drops) and the hero's
## bag watch (COLLECT). WorldSession calls it once after the hero exists; the tests call it themselves.
func install(run: RunSession) -> void:
	if run == null or run.hooks == null:
		return
	uninstall(run)
	_hook_tokens.append(run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_entity_died, self))
	if run.player != null and run.player.inventory != null:
		_bag = run.player.inventory
		_bag_run = weakref(run)
		_bag.changed.connect(_on_bag_changed)


## Removes what [method install] registered (idempotent).
func uninstall(run: RunSession) -> void:
	if run != null and run.hooks != null:
		for token: int in _hook_tokens:
			run.hooks.remove(token)
	_hook_tokens.clear()
	if _bag != null and _bag.changed.is_connected(_on_bag_changed):
		_bag.changed.disconnect(_on_bag_changed)
	_bag = null
	_bag_run = null


## The quest offered by giver [param giver_id], or null.
func of_giver(giver_id: int) -> QuestState:
	return _by_giver.get(giver_id, null)


## The quest of [param quest_id], or null.
func of_id(quest_id: StringName) -> QuestState:
	for quest: QuestState in states:
		if quest.def != null and quest.def.id == quest_id:
			return quest
	return null


## The quests in [param state] (an Enums.QuestState value), in slot order.
func in_state(state: int) -> Array[QuestState]:
	var out: Array[QuestState] = []
	for quest: QuestState in states:
		if quest.state == state:
			out.append(quest)
	return out


## The clue quests turned in (the HUNT block's "clue quests n/2").
func clue_quests_done() -> int:
	var done := 0
	for quest: QuestState in states:
		if quest.is_clue() and quest.state == Enums.QuestState.DONE:
			done += 1
	return done


## The tracker's quest lines (GDD §13.5): READY quests first, then the most recently progressed open ones (accepted
## order for a tie), at most [param limit].
func tracked(limit: int = 3) -> Array[QuestState]:
	var ready := in_state(Enums.QuestState.READY)
	var active := in_state(Enums.QuestState.ACTIVE)
	active.sort_custom(func(a: QuestState, b: QuestState) -> bool:
		var ra := maxi(a.progress_round, a.accepted_round)
		var rb := maxi(b.progress_round, b.accepted_round)
		return ra > rb or (ra == rb and a.slot < b.slot))
	var out: Array[QuestState] = []
	for quest: QuestState in ready + active:
		if out.size() >= limit:
			break
		out.append(quest)
	return out


## The giver of [param quest] was seen: its "!" (or its state's glyph) shows on the maps.
func note_giver_seen(quest: QuestState) -> void:
	if quest == null or quest.giver_seen:
		return
	quest.giver_seen = true
	_sync_marker(quest)


## Why [param quest] cannot be accepted now; "" when it can.
func accept_reason(quest: QuestState) -> String:
	if quest == null or quest.def == null:
		return NO_QUEST_REASON
	if quest.state == Enums.QuestState.DONE:
		return DONE_REASON
	if quest.state != Enums.QuestState.AVAILABLE:
		return TAKEN_REASON
	return ""


## Accepts [param quest] (the act, 1 turn; [method accept_reason] must be ""): ACTIVE, the log line, a SCOUT or SLAY
## site's circle, a SLAY champion through [member champion_spawner], and a COLLECT quest counts the bag at once (it may
## be READY immediately).
func accept(run: RunSession, quest: QuestState) -> void:
	if not accept_reason(quest).is_empty():
		return
	quest.state = Enums.QuestState.ACTIVE
	quest.accepted_round = _round(run)
	_emit_log(run, ACCEPTED_LINE % quest.title(), VisualEvent.TONE_PROGRESS)
	if markers != null and quest.site_cell != Vector2i(-1, -1) and quest.site_marker == 0:
		var mark := markers.add_mark(MapMarker.Kind.QUEST_SITE, quest.site_cell, Enums.MapCategory.QUESTS,
				quest.is_clue(), quest.title(), MapMarkers.QUEST_SITE_RADIUS)
		quest.site_marker = mark.id
	if quest.goal() == Enums.QuestGoal.SLAY_CHAMPION and champion_spawner.is_valid():
		var champion: Variant = champion_spawner.call(run, quest)
		if champion is Entity:
			quest.champion_id = (champion as Entity).id
	_changed(quest)
	if quest.goal() == Enums.QuestGoal.COLLECT:
		note_bag(run)


## Why [param quest] cannot be turned in now with reward choice [param choice] (CHOICE_OF_THREE: 0-2); "" when it
## can. A COLLECT quest re-counts the bag ("Bring 5 Raw Meat: you have 3.").
func complete_reason(run: RunSession, quest: QuestState, choice: int = -1) -> String:
	if quest == null or quest.def == null:
		return NO_QUEST_REASON
	if quest.state == Enums.QuestState.DONE:
		return DONE_REASON
	if quest.state == Enums.QuestState.AVAILABLE:
		return NOT_DONE_REASON
	if quest.goal() == Enums.QuestGoal.COLLECT:
		var have := _bag_count(run, quest.def.target_item)
		if have < quest.total:
			return BRING_REASON % [quest.total, _item_name(quest.def.target_item), have]
	elif quest.state != Enums.QuestState.READY:
		return NOT_DONE_REASON
	if quest.def.reward_item == Enums.QuestReward.CHOICE_OF_THREE:
		var offered := reward_items(run, quest)
		if not offered.is_empty() and (choice < 0 or choice >= offered.size()):
			return CHOOSE_REASON
	return ""


## Turns [param quest] in (the act, 1 turn; [method complete_reason] must be ""): its COLLECT items leave the bag
## (every copy of its quest item), the XP (through Experience.grant, hunt rate included), the gold and the item are
## granted (the item into the bag, or as a pile at the hero's feet when it does not fit), the log line ("Quest
## complete: Thin the Owlbears. +34 XP, +48 gold, Keen Short Bow."), DONE, and a clue quest adds +1 Lair Intel. The
## item is rolled before the XP, at the level the hero had when turning in.
func complete(run: RunSession, quest: QuestState, choice: int = -1) -> void:
	if not complete_reason(run, quest, choice).is_empty():
		return
	var offered := reward_items(run, quest)
	# DONE first, so the bag watch (note_bag) leaves it alone while its items leave the bag.
	quest.state = Enums.QuestState.DONE
	quest.done_round = _round(run)
	_take_items(run, quest)
	# The line comes first, so a level-up the XP records follows it; its text is completed once the amounts are known.
	var line := VisualEvent.log_line("", VisualEvent.TONE_PROGRESS)
	_emit(run, line)
	var parts := PackedStringArray()
	if run != null and run.experience != null and quest.base_xp > 0:
		var xp := run.experience.grant(quest.base_xp)
		if xp > 0:
			parts.append("+%d XP" % xp)
	var gold := shown_gold(quest)
	if run != null and run.player != null and gold > 0:
		run.add_gold(gold)
		parts.append("+%d gold" % gold)
	var item := chosen_item(quest, offered, choice)
	if item != null and run != null and run.player != null:
		_give(run, item)
		parts.append(ItemPiles.item_name(item))
	if parts.is_empty():
		line.text = "Quest complete: %s." % quest.title()
	else:
		line.text = COMPLETE_LINE % [quest.title(), ", ".join(parts) + "."]
	if markers != null and quest.site_marker != 0:
		markers.remove(quest.site_marker)
		quest.site_marker = 0
	if run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.announce(ANNOUNCE_DONE, quest.title()))
	_changed(quest)
	if quest.is_clue() and intel != null:
		intel.gain(run, LairIntel.SOURCE_CLUE_QUEST, _round(run))


## The reward item a turn-in with [param choice] grants from [param offered] (the choice for CHOICE_OF_THREE, the one
## item otherwise); null when nothing was offered.
static func chosen_item(quest: QuestState, offered: Array[ItemDef], choice: int) -> ItemDef:
	if offered.is_empty() or quest == null or quest.def == null:
		return null
	if quest.def.reward_item == Enums.QuestReward.CHOICE_OF_THREE:
		return offered[clampi(choice, 0, offered.size() - 1)]
	return offered[0]


## The items [param quest] rewards for the hero now (rolled at its reward level from the start of its
## `quest:<id>` stream: the ready view and the turn-in see the same items).
func reward_items(run: RunSession, quest: QuestState) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	if quest == null or quest.def == null:
		return out
	var level := QuestRewards.item_level(quest.item_level_cap, _hero_level(run))
	var rng := SeedService.new(run_seed).stream(QuestRewards.stream_name(quest.def.id))
	return QuestRewards.roll_items(rng, quest.def, rules, level, favored_types, gear_bases, gear_roller)


## The XP [param quest] grants the hero now (the hunt rate and the Gamble included: Experience.gain_for); its base XP
## without a run.
func shown_xp(run: RunSession, quest: QuestState) -> int:
	if quest == null:
		return 0
	if run != null and run.experience != null:
		return run.experience.gain_for(quest.base_xp)
	return quest.base_xp


## The gold [param quest] grants (× the Gamble; Gold Find never applies).
func shown_gold(quest: QuestState) -> int:
	return roundi(float(quest.gold) * gold_multiplier) if quest != null else 0


## The task line with live progress ("Owlbears slain 2/3").
func task_line(quest: QuestState) -> String:
	if quest == null or quest.def == null:
		return ""
	return text_of(quest, quest.def.task)


## [param text] of [param quest] with its tokens: {giver}, {boss}, {exclusive}, {direction}, {region} (its giver's
## region), {relic} (its target item), {n}, {N}.
func text_of(quest: QuestState, text: String) -> String:
	var all := tokens.duplicate()
	all["giver"] = quest.giver_name
	all["region"] = quest.giver_region
	all["n"] = str(mini(quest.progress, quest.total))
	all["N"] = str(quest.total)
	if quest.def != null and quest.def.target_item != null:
		all["relic"] = quest.def.target_item.display_name
	return HuntText.format(text, all)


## The quest dialog's data for giver [param giver_id] (GDD §13.3 views, §15): [code]{view, quest, title, giver,
## portrait, story, task, hint, progress, total, xp, gold, item_kind, items, intel, reason, closing}[/code]; view is
## &"offer", &"progress", &"ready", &"done" or &"" (no quest).
func view(run: RunSession, giver_id: int) -> Dictionary:
	var quest := of_giver(giver_id)
	if quest == null or quest.def == null:
		return {"view": &""}
	var def := quest.def
	var out := {"quest": quest, "title": quest.title(), "giver": quest.giver_name,
		"portrait": def.giver.portrait if def.giver != null else null, "task": task_line(quest),
		"hint": text_of(quest, def.hint), "progress": quest.progress, "total": quest.total,
		"xp": shown_xp(run, quest), "gold": shown_gold(quest), "item_kind": def.reward_item, "items": [],
		"intel": quest.is_clue(), "reason": "", "closing": ""}
	match quest.state:
		Enums.QuestState.AVAILABLE:
			out["view"] = &"offer"
			out["story"] = text_of(quest, def.offer)
			out["reason"] = accept_reason(quest)
		Enums.QuestState.ACTIVE:
			out["view"] = &"progress"
			out["story"] = text_of(quest, def.offer)
			out["reason"] = complete_reason(run, quest, 0)
		Enums.QuestState.READY:
			out["view"] = &"ready"
			out["story"] = text_of(quest, def.turn_in)
			out["items"] = reward_items(run, quest)
			out["reason"] = complete_reason(run, quest, 0)
		_:
			out["view"] = &"done"
			out["story"] = text_of(quest, def.done_line)
			out["closing"] = def.giver.closing_line if def.giver != null else ""
	return out


## Re-counts every open COLLECT quest from the hero's bag (READY at N or more; back to ACTIVE below N). Called on every
## bag change by [method install]'s watch; safe to call any time.
func note_bag(run: RunSession) -> void:
	for quest: QuestState in states:
		if not quest.is_open() or quest.goal() != Enums.QuestGoal.COLLECT or quest.def.target_item == null:
			continue
		var have := mini(_bag_count(run, quest.def.target_item), quest.total)
		var was := quest.state
		var moved := have != quest.progress
		if moved:
			quest.progress = have
			quest.progress_round = _round(run)
		quest.state = Enums.QuestState.READY if have >= quest.total else Enums.QuestState.ACTIVE
		if quest.state == Enums.QuestState.READY and was != Enums.QuestState.READY:
			_announce_ready(run, quest)
		if moved or was != quest.state:
			_changed(quest)


## At the round's close, after the field of view: every active SCOUT quest whose landmark lies within Chebyshev 2 of
## the hero with line of sight turns READY, with the landmark's arrival line (GDD §13.3).
func note_position(run: RunSession) -> void:
	if run == null or run.player == null or run.current_floor == null:
		return
	var hero_cell := run.player.cell
	for quest: QuestState in states:
		if quest.state != Enums.QuestState.ACTIVE or quest.goal() != Enums.QuestGoal.SCOUT:
			continue
		if quest.site_cell == Vector2i(-1, -1) or Dir8.chebyshev(hero_cell, quest.site_cell) > SCOUT_RANGE:
			continue
		if not LineOfSight.visible(run.current_floor, hero_cell, quest.site_cell):
			continue
		quest.progress = 1
		quest.progress_round = _round(run)
		quest.state = Enums.QuestState.READY
		var landmark := quest.def.target_landmark
		if landmark != null and not landmark.arrival_line.is_empty():
			_emit_log(run, text_of(quest, landmark.arrival_line), VisualEvent.TONE_INFO)
		_announce_ready(run, quest)
		_changed(quest)


## Credits a kill of [param victim] to the open kill quests (the hook's work; [method install] calls it from
## ENTITY_DIED when the hero earned the credit).
func note_kill(run: RunSession, victim: Entity) -> void:
	if victim == null:
		return
	for quest: QuestState in states:
		if quest.state != Enums.QuestState.ACTIVE or not _counts(quest, victim):
			continue
		quest.progress = mini(quest.total, quest.progress + 1)
		quest.progress_round = _round(run)
		if quest.progress >= quest.total:
			quest.state = Enums.QuestState.READY
			_announce_ready(run, quest)
		_changed(quest)


## The quest-item drop entries a death of [param victim] adds now (GDD §13.3 "Quest items"): one per ACTIVE quest with
## a quest_drop whose bag count is below N, when the victim is a Hostile non-summon creature (not a structure or the
## boss) killed in its min_ring or deeper, of one of its source kinds (any, when it lists none). B2's drop roll may
## append them to the victim's table on `drops:<uid>` (then B7 clears [member rolls_own_drops]).
func quest_drop_entries(run: RunSession, victim: Entity) -> Array[QuestDrop]:
	var out: Array[QuestDrop] = []
	if victim == null or victim.is_summon or victim.is_structure() or victim.boss_def != null or victim.is_boss():
		return out
	if victim.faction != Enums.Faction.MONSTER or victim.disposition != Enums.Disposition.HOSTILE:
		return out
	var ring := run.current_floor.ring_of(victim.cell) if run != null and run.current_floor != null else 0
	for quest: QuestState in states:
		var drop := quest.def.quest_drop if quest.def != null else null
		if quest.state != Enums.QuestState.ACTIVE or drop == null or drop.item == null:
			continue
		if _bag_count(run, drop.item) >= quest.total or ring < drop.min_ring:
			continue
		if not drop.sources.is_empty() and not _template_in(victim.template, drop.sources):
			continue
		out.append(drop)
	return out


## Rolls [param victim]'s quest drops itself (while [member rolls_own_drops]): each entry of
## [method quest_drop_entries] is one [code]chance[/code] on the stream "drops:<victim id>:quest" (its own stream, so
## B2's `drops:<uid>` table roll never shifts), and what drops lands as a pile on the victim's cell.
func roll_quest_drops(run: RunSession, victim: Entity) -> void:
	var entries := quest_drop_entries(run, victim)
	if entries.is_empty() or run == null or run.seeds == null:
		return
	var rng := run.seeds.stream("drops:%d:quest" % victim.id)
	var stacks: Array[ItemStack] = []
	for drop: QuestDrop in entries:
		if rng.chance(drop.chance):
			stacks.append(ItemStack.new(drop.item, 1))
	if not stacks.is_empty() and run.factory != null:
		ItemPiles.drop(run, victim.cell, stacks)


func _on_entity_died(ctx: DeathContext) -> void:
	if ctx == null or ctx.victim == null or ctx.is_player:
		return
	if ctx.quest_credit and ctx.killed_by_player() and not ctx.victim.is_summon:
		note_kill(ctx.run, ctx.victim)
	if rolls_own_drops and ctx.killed_by_player():
		roll_quest_drops(ctx.run, ctx.victim)


func _on_bag_changed() -> void:
	var run := _bag_run.get_ref() as RunSession if _bag_run != null else null
	if run != null:
		note_bag(run)


# True when a kill of [param victim] counts for [param quest].
func _counts(quest: QuestState, victim: Entity) -> bool:
	var def := quest.def
	match quest.goal():
		Enums.QuestGoal.KILL_KIND:
			if def.target_kind == null or victim.template == null:
				return false
			return victim.template == def.target_kind or victim.template.id == def.target_kind.id \
					or (def.target_kind.illuminated != null and victim.template == def.target_kind.illuminated)
		Enums.QuestGoal.KILL_FAMILY:
			return not def.target_family.is_empty() and victim.kind != null and victim.kind.family == def.target_family
		Enums.QuestGoal.SLAY_CHAMPION:
			return quest.champion_id != 0 and victim.id == quest.champion_id
	return false


func _announce_ready(run: RunSession, quest: QuestState) -> void:
	var text := READY_LINE % quest.giver_name
	if run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.announce(ANNOUNCE_READY, text))
		run.recorder.emit(VisualEvent.log_line(text, VisualEvent.TONE_PROGRESS))


# COLLECT's items leave the bag at turn-in: N of the target, then every copy left of a quest-only item (GDD §13.3
# "All copies vanish at turn-in").
func _take_items(run: RunSession, quest: QuestState) -> void:
	if run == null or run.player == null or run.player.inventory == null:
		return
	var bag := run.player.inventory
	var target := quest.def.target_item
	if quest.goal() == Enums.QuestGoal.COLLECT and target != null:
		bag.remove_def(target, mini(quest.total, bag.count_of(target)))
	var drop := quest.def.quest_drop
	if drop != null and drop.item != null and bag.count_of(drop.item) > 0:
		bag.remove_def(drop.item, bag.count_of(drop.item))


# The reward item into the hero's bag, or as a pile at its feet when the bag is full.
func _give(run: RunSession, item: ItemDef) -> void:
	var left := run.player.inventory.add(item, 1) if run.player.inventory != null else 1
	if left > 0:
		var stacks: Array[ItemStack] = [ItemStack.new(item, left)]
		ItemPiles.drop(run, run.player.cell, stacks)
	if run.tracker != null:
		run.tracker.record_item(item, 1)


func _sync_marker(quest: QuestState) -> void:
	if markers == null or quest.giver_id <= 0:
		return
	var marker := markers.of_entity(quest.giver_id)
	if marker == null:
		return
	markers.set_state(marker.id, glyph_of(quest))
	markers.set_label(marker.id, quest.giver_name)


## The map glyph state of [param quest]'s giver (MapMarker.STATE_OFFERED "!", STATE_ACCEPTED "…", STATE_TURN_IN "?",
## STATE_DONE dim).
static func glyph_of(quest: QuestState) -> StringName:
	match quest.state:
		Enums.QuestState.ACTIVE:
			return MapMarker.STATE_ACCEPTED
		Enums.QuestState.READY:
			return MapMarker.STATE_TURN_IN
		Enums.QuestState.DONE:
			return MapMarker.STATE_DONE
	return MapMarker.STATE_OFFERED


func _changed(quest: QuestState) -> void:
	revision += 1
	_sync_marker(quest)


func _bag_count(run: RunSession, item: ItemDef) -> int:
	if item == null or run == null or run.player == null or run.player.inventory == null:
		return 0
	return run.player.inventory.count_of(item)


func _hero_level(run: RunSession) -> int:
	if run == null or run.player == null:
		return 1
	return maxi(1, run.player.level)


static func _round(run: RunSession) -> int:
	if run == null or run.turns == null:
		return 0
	return run.turns.round_index


static func _item_name(item: ItemDef) -> String:
	return item.display_name if item != null else "the item"


static func _template_in(template: EntityTemplate, list: Array[EntityTemplate]) -> bool:
	if template == null:
		return false
	for other: EntityTemplate in list:
		if other != null and (other == template or other.id == template.id or other.illuminated == template):
			return true
	return false


static func _emit(run: RunSession, ev: VisualEvent) -> void:
	if run != null and run.recorder != null:
		run.recorder.emit(ev)


static func _emit_log(run: RunSession, line: String, tone: StringName) -> void:
	_emit(run, VisualEvent.log_line(line, tone))
