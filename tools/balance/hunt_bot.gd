extends RefCounted
## The balance sweep's hunt bot (BE phase D3; GDD §18.9 "Balance sweep", §3 "Pacing targets", §19.11-19.12): a
## deterministic hunter that plays whole hunts headless through the real WorldSession, so the sweep
## (tools/balance/hunt_sweep.gd) can measure the pacing of the slice against the GDD's targets. It is built on B7b's
## test bot (tests/fakes/hunt_bot.gd: the regions by level, the frontier search, the camp rest; that bot never seeks the
## lair and stays as it is for the golden simulation) and on DD's tools/content/sweep_bot.gd (the hero's own attack
## skills, chosen by the damage preview's mean).
##
## It reads the hunt only through what the presentation reads: RunQueries, the explored and visible cells, the
## entities it has seen (Entity.seen), the POI states, the quest log, Lair Intel and the clock. It acts only through
## WorldSession.submit and the free commands (trade, points), so a refusal at submit time is a defect it reports. Its
## choices follow fixed rules and scan orders (Dir8.ALL8, Occupancy, registration order); it never draws on a run
## stream, so the same seed always plays the same hunt.
##
## The policy (§18.9): explore the frontier, fight what it can beat, heal below [constant HEAL_BELOW] of its HP
## (potions, food, fountains, the campfire's rest), spend points through Auto-assign (the selection's default), take
## quests on the way and turn them in, buy potions (and the rumors, a Lair Intel source) from traders, and go for the
## lair once Lair Intel 3 has marked it and the hero is ready ([constant LAIR_LEVEL]), or when the clock forces it
## ([constant LAIR_TURN]: then it searches the boss's domain even without the mark).
##
## Each round, the first rule that gives an action ("effective level": [method effective_level]):
## 1. Below [constant HEAL_BELOW] of its HP: a Health Potion with a threat in view, else food when not Nourished,
##    else a potion.
## 2. Below [constant HEAL_BELOW] with nothing to heal with and a threat beside it: break off toward its recovery
##    (rule 4); a chaser that keeps stepping after it rarely lands a blow.
## 3. A creature hunting it stands next to it: hit it with the best of its basic attack and its ready attack skills
##    (the damage preview's mean; an area skill counts every hostile it covers). The boss first, then a summoner with
##    summons alive, else the weakest.
## 4. Recovery (below [constant HEAL_BELOW] with nothing to heal with): the nearest ready fountain it knows, else a
##    Scroll of Recall to the camp when far, else the walk back and a rest beside the campfire until
##    [constant REST_UNTIL]. A visible threat more than [constant FLEE_MARGIN] effective levels above it (not the boss
##    or a director hunter) marks a danger zone it keeps out of, and it steps away from it when 3+ cells off.
## 5. A visible threat it can beat within [constant ENGAGE_WITHIN]: close in (gap closers such as Charge when ready).
## 6. Acts beside it: turn in a ready quest, accept an offered one, inspect a clue site, drink from a fountain when
##    hurt, open a trader's stall when it wants to trade, open a chest, step onto a pile it may take.
## 7. With no threat in view: put on gear that scores better than what it wears ([method gear_score]); eat when
##    below [constant EAT_BELOW] and not Nourished; walk to a near fountain below [constant FOUNTAIN_BELOW].
## 8. A goal to walk to, by priority: the lair (the boss once seen); a ready quest's giver; a trader when it wants
##    potions or a rumor; an offered quest's giver it has seen; a clue site it has seen; an active SCOUT quest's site;
##    a chest it has seen; prey (effective level + [constant PREY_MARGIN] or below in its regions, quest targets
##    + [constant QUEST_PREY_MARGIN]; Timid and Skittish creatures only for a quest); the frontier of its regions;
##    else the regions' centres in turn.
## 9. Wait (an idle round: enough of them widen its regions by [member reach]).
##
## BE phase E1 (the balance pass, docs/build/status/e1_balance.md) made it a fairer proxy of a sensible player, reading
## no more than the map shows: it goes where the cells' depth level ([method depth_level]) is at most its level + 2
## (D3: a whole ring once its band began at its level); prey and flight follow the level badge's EVEN band (+2 / +3);
## a threat too strong for it, or a pack (3 foes worth a fight, 2 below half HP), sends it back toward the Hunter's Camp
## (the ring leash sheds the outer rings' pursuers there); it never turns its back on a director hunter or the boss;
## it opens on a fleeing quest target with a ready skill (Shield Bash's stun); it skips chests guarded by a creature too
## strong for it and takes quest prey in view, or prey within 5 cells, before a far chest; it stocks 5 Health Potions
## from turn 400 and 8 before the lair; with 150 gold it refits at the deepest stall it has seen, once a stage; and it
## destroys the boss structures it has seen, or that Lair Intel 2 circled, once within 3 levels of them.

## HP fraction under which it heals (GDD §18.9: 40 %).
const HEAL_BELOW := 0.4
## HP fraction under which it eats when calm (food heals over 5 turns, which pass anyway).
const EAT_BELOW := 0.65
## HP fraction under which it drinks from a fountain beside it.
const DRINK_BELOW := 0.8
## HP fraction under which it walks to a near fountain.
const FOUNTAIN_BELOW := 0.55
## How far (path steps) a fountain may be for a detour below [constant FOUNTAIN_BELOW].
const FOUNTAIN_DETOUR := 18
## HP fraction a rest at the campfire lasts until.
const REST_UNTIL := 0.9
## How far (Chebyshev) a visible threat may stand for it to close in.
const ENGAGE_WITHIN := 6
## A visible hunter more levels above the hero than this sends it back to recover (outside the boss fight). BE phase
## E1: 3, the level badge's EVEN band (GDD §6.10: −3 … +3; a player fights a yellow badge, leaves an orange one).
const FLEE_MARGIN := 3
## Prey: creatures up to this many levels above the hero (E1: 2, inside the free gap of GDD §6.10; D3's 1 left most
## of R1 to an L1-2 hero untouched).
const PREY_MARGIN := 2
## Quest targets: up to this many levels above the hero.
const QUEST_PREY_MARGIN := 3
## BE phase E1: how many levels above the hero's the depth level of a cell (GDD §10.10 step 3: the level the map
## promises there, from the region's band and the distance from the camp) may be for it to go there. A player reads
## the danger from the map and the level badges ("deeper cells hold stronger creatures"), so it widens its hunt with
## its level instead of walking to R1's far edge at level 1.
const DEPTH_MARGIN := 2
## How far (Chebyshev) it looks for prey.
const PREY_WITHIN := 10
## How far (Chebyshev) a seen chest may be for it to walk there.
const CHEST_WITHIN := 40
## How far (Chebyshev) a seen POI may be for a detour (offered quests, clue sites).
const POI_WITHIN := 40
## How far (Chebyshev) a trader may be for a detour to buy its rumor alone.
const RUMOR_DETOUR := 15
## Health Potions it keeps on hand (it buys up to this many).
const POTION_TARGET := 3
## Health Potions it wants before the lair (E1: 8; D3 bought 5 and went in with hundreds of gold unspent).
const LAIR_POTIONS := 8
## Below this many potions it walks to a trader when it has the gold.
const POTION_LOW := 1
## BE phase E1: from this turn (stage 3: the boss card says the dead hunt from stage 4) it stocks
## [constant LATE_POTIONS] and walks to a trader below [constant LATE_POTION_LOW].
const LATE_TURN := 400
## Health Potions it keeps on hand from [constant LATE_TURN].
const LATE_POTIONS := 5
## From [constant LATE_TURN], at this many potions or fewer it walks to a trader when it has the gold.
const LATE_POTION_LOW := 2
## BE phase E1: it attacks a boss structure it has seen once its level is at most this many below the structure's.
const STRUCTURE_GAP := 3
## BE phase E1: how far (Chebyshev) a structure (or its Lair Intel circle) may be for it to go there.
const STRUCTURE_WITHIN := 60
## BE phase E1: once it goes for the lair, how far (Chebyshev) a structure may be for it to stop for it.
const STRUCTURE_ON_THE_WAY := 20
## The level at which it goes for a marked lair.
const LAIR_LEVEL := 13
## The turn from which the clock forces the lair (marked or not).
const LAIR_TURN := 850
## Rounds of chasing one creature without landing a blow before it gives up on it.
const CHASE_LIMIT := 16
## Rounds a given-up target or goal stays ignored.
const IGNORE_ROUNDS := 60
## Rounds without moving (outside fights and rests) before it drops its goals.
const STUCK_ROUNDS := 12
## Rounds of the window in which it checks for a back-and-forth (at most [constant LOOP_CELLS] distinct cells).
const LOOP_ROUNDS := 16
## The most distinct cells of a back-and-forth over [constant LOOP_ROUNDS] rounds.
const LOOP_CELLS := 3
## Idle rounds (waits and walks between the regions' centres) before it reaches one level further.
const IDLE_ROUNDS := 12
## The most levels of reach.
const MAX_REACH := 3
## How long (rounds) the cell of a creature too strong for it stays a danger.
const DANGER_ROUNDS := 80
## How near (Chebyshev) a danger's cell it keeps away from.
const DANGER_RADIUS := 6
## The "no cell" of the searches.
const NO_CELL := Vector2i(-1, -1)
## Gear score weights per stat id (a delta of the equip preview's rows, GDD §9.7: the Warden's stats first).
const GEAR_WEIGHTS := {
	&"stat.attack": 2.0, &"stat.armor": 1.5, &"stat.maxhp": 0.25, &"stat.str": 0.4, &"stat.vit": 0.4,
	&"stat.dex": 0.3, &"stat.crit": 30.0, &"stat.crit_damage": 3.0, &"stat.evasion": 40.0, &"stat.hp_regen": 1.0,
	&"stat.mana_regen": 0.5, &"stat.maxmana": 0.2,
}
## A ready attack skill replaces the basic attack when its damage preview reaches this share of it (its effects,
## a stun or a gap close, are worth the rest).
const SKILL_EDGE := 0.85
## The smallest gear score gain it equips for.
const GEAR_MIN_GAIN := 0.5
## The smallest gear score gain it buys a trader's ware for.
const WARE_MIN_GAIN := 2.0
## Gold it keeps for potions when it buys gear.
const GOLD_RESERVE := 36
## BE phase E1: with this much gold it walks to a trader whose wares it has not checked this stage (they restock at
## each stage change) to refit.
const GEAR_SHOP_GOLD := 150
## The Health Potion's id (the potion it buys and drinks first).
const HEALTH_POTION := &"consumable.health_potion"
## The Scroll of Recall's id.
const RECALL_SCROLL := &"consumable.scroll_of_recall"
## The Coin Sack's id (sold, never opened: a quest may want it).
const COIN_SACK := &"valuable.coin_sack"
## The Nourished condition's id (food heals through it).
const NOURISHED := &"cond.nourished"

## What its last action was, for the sweep's turn budget: &"explore", &"travel", &"fight", &"chase", &"boss",
## &"lair", &"heal", &"eat", &"recover", &"rest", &"quest", &"clue", &"fountain", &"trade", &"chest", &"loot",
## the walks &"to_chest", &"to_trade", &"to_fountain", the boss structures (E1) &"structure" (the walk) and
## &"demolish" (a blow), &"equip", &"wait".
var last_kind: StringName = &"wait"
## Counts of what it did, by kind (the free commands included: &"buy_potion", &"buy_rumor", &"sell"...).
var tally: Dictionary[StringName, int] = {}
## True once it decided to go for the lair (it never turns back, but recovers on the way).
var lair_push: bool = false
## The round it first decided to go for the lair (-1: never).
var lair_round: int = -1
## True while it walks back to recover (a fountain, the camp) or rests there.
var recovering: bool = false
## Levels it reaches past GDD §6.10's ring rule when its regions leave it nothing to do (one more every
## [constant IDLE_ROUNDS] idle rounds, at most [constant MAX_REACH]; back to 0 at each level-up).
var reach: int = 0
## Health Potions it bought.
var potions_bought: int = 0
## Gold it spent on Health Potions.
var potion_gold: int = 0
## Rumors it bought.
var rumors_bought: int = 0
## Gold its sales brought.
var sale_gold: int = 0
## Gold it spent on rumors, gear, scrolls and food.
var other_gold_spent: int = 0

var _chests: Array[int] = []
var _ignored: Dictionary[int, int] = {}
var _ignored_cells: Dictionary[Vector2i, int] = {}
var _frontier_goal: Vector2i = NO_CELL
var _chase_id: int = 0
var _last_cell: Vector2i = NO_CELL
var _still_rounds: int = 0
var _anchor_index: int = 0
var _prepared: bool = false
var _last_hp: float = 0.0
var _trader_visits: Dictionary[int, int] = {}
var _chase_counts: Dictionary[int, int] = {}
var _danger: Dictionary[Vector2i, int] = {}
var _recent_cells: Array[Vector2i] = []
var _window_ids: Dictionary[int, bool] = {}
var _window_cells: Dictionary[Vector2i, bool] = {}
var _idle_rounds: int = 0
var _reach_level: int = 1
var _gear_checked: Dictionary[int, int] = {}


## The bot's action for [param session]'s hero this round (a WaitAction when nothing else applies). It changes nothing
## in the hunt; the caller submits the action.
func next_action(session: WorldSession) -> Action:
	var previous := last_kind
	last_kind = &"wait"
	var hero := session.player
	if hero == null or not hero.is_alive() or session.current_floor == null or session.ended:
		return WaitAction.new()
	if _chests.is_empty():
		_index_chests(session)
	_note_progress(session, previous)
	var round_index := session.turns_spent()
	if not lair_push and _lair_time(session):
		lair_push = true
		lair_round = round_index
	var health := hero.stats.hp.fraction()
	var threats := _visible_threats(session)
	# 1. Heal.
	if health < HEAL_BELOW:
		var heal := _heal_item(session, not threats.is_empty())
		if heal != null:
			return _done(heal, &"heal")
	# 2. Out of healing and hurt: break off and recover (a chaser that keeps stepping after it rarely lands a blow);
	# it fights on only when it cannot get away.
	if health < HEAL_BELOW and _heal_item(session, true) == null:
		recovering = true
	var adjacent := _adjacent_threats(session)
	# BE phase E1: it never turns its back on a foe it cannot outrun (a director hunter or the boss has no leash and
	# steps as fast as it does): running only trades free blows; it fights on and drinks instead.
	if recovering and not adjacent.is_empty() and not _cannot_outrun(adjacent):
		var flee := _recover(session, threats)
		if flee != null:
			return flee
	# 3. Fight what stands beside it.
	if not adjacent.is_empty():
		var hit := _melee(session, adjacent)
		if hit != null:
			return _done(hit, &"boss" if _is_boss_fight(session, adjacent) else &"fight")
	# 4. Recovery, and the way out of a fight it cannot win.
	var strong: Entity = null
	if not lair_push or not _boss_near(session):
		for e: Entity in threats:
			if _too_strong(session, e):
				_danger[e.cell] = round_index + DANGER_ROUNDS
				if strong == null or Dir8.chebyshev(hero.cell, e.cell) < Dir8.chebyshev(hero.cell, strong.cell):
					strong = e
	# BE phase E1: a pack it should not take on at once (3 or more foes worth a fight, 2 below half its HP) counts as
	# too strong: it backs off toward the camp and takes them as they come (the outer rings' foes leash on the way).
	if strong == null and not lair_push:
		strong = _pack_leader(session, threats, health)
	if recovering:
		var back := _recover(session, threats)
		if back != null:
			return back
	# BE phase E1: a threat too strong for it sends it back toward the Hunter's Camp (the Heartland sheds every
	# pursuer of the outer rings, GDD §11.3's ring leash) rather than into a fight with its pack.
	if strong != null:
		var away := _retreat(session, strong)
		if away != null:
			return _done(away, &"recover")
	# 5. Close in on a threat it can beat.
	var beatable: Array[Entity] = []
	for e: Entity in threats:
		if not _too_strong(session, e):
			beatable.append(e)
	var target := _nearest_of(session, beatable, ENGAGE_WITHIN)
	if target != null:
		var close := _close_in(session, target)
		if close != null:
			return _done(close, &"boss" if target.boss_def != null or (lair_push and _boss_near(session)) else &"fight")
	# 6. Acts beside it.
	var act := _adjacent_act(session, threats.is_empty())
	if act != null:
		return act
	# 7. Calm chores.
	if threats.is_empty():
		var equip := _equip_upgrade(session)
		if equip != null:
			return _done(equip, &"equip")
		if health < EAT_BELOW and not _nourished(hero):
			var food := _food_item(session)
			if food != null:
				return _done(food, &"eat")
		if health < FOUNTAIN_BELOW:
			var fountain := _near_fountain(session, FOUNTAIN_DETOUR)
			if fountain != null:
				var to_fountain := _walk_to(session, fountain.cell, false)
				if to_fountain != null:
					return _done(to_fountain, &"to_fountain")
	# 8. Goals.
	var goal := _goal_action(session)
	if goal != null:
		return goal
	# 9. Nothing to do.
	_note_idle()
	var rest := WaitAction.new(true)
	return _done(rest, &"wait")


## The free commands of this moment (no turn): while a trader's stall is open, sells the bag's gear and the Coin Sacks
## no quest needs, buys Health Potions up to its target, a Scroll of Recall, the rumor while Lair Intel is below 3,
## and bread when it has little food. Auto-assign (the selection's default) spends the points. Returns the refusals
## of the commands it tried (a normal answer, never an error).
func free_commands(session: WorldSession) -> PackedStringArray:
	var refusals := PackedStringArray()
	if session.ended or session.player == null or not session.player.is_alive() or session.hunt == null:
		return refusals
	var trade := session.hunt.trade
	if not trade.is_active():
		return refusals
	var hero := session.player
	var keep := _quest_keep(session)
	# Sell: gear in the bag (it wears what it chose), Coin Sacks no quest needs; from the last slot down.
	for slot: int in range(hero.inventory.capacity - 1, -1, -1):
		var stack := hero.inventory.stack_at(slot)
		if stack == null or stack.def == null:
			continue
		var sell_count := 0
		if stack.def.equippable() != null:
			sell_count = stack.count
		elif stack.def.id == COIN_SACK:
			sell_count = stack.count - int(keep.get(COIN_SACK, 0))
		if sell_count <= 0:
			continue
		var before := hero.purse
		var reason := session.trade_sell(slot, sell_count)
		if reason.is_empty():
			sale_gold += hero.purse - before
			_count(&"sell")
		else:
			refusals.append(reason)
	var view := trade.view(session)
	var supplies: Array = view.get("supplies", [])
	var want := _potion_target(session)
	for entry_v: Variant in supplies:
		var entry: Dictionary = entry_v
		var item: ItemDef = entry.get("item")
		if item == null:
			continue
		var row: int = entry["row"]
		var price: int = entry["price"]
		if item.id == HEALTH_POTION:
			while _count_of(hero, HEALTH_POTION) < want:
				var reason := session.trade_buy_supply(row)
				if not reason.is_empty():
					refusals.append(reason)
					break
				potions_bought += 1
				potion_gold += price
				_count(&"buy_potion")
	# Gear: the best ware that scores as an upgrade it can wear now, while a potion reserve stays in the purse; BE phase
	# E1: again and again while one does (a player with the gold refits at a deep trader, GDD §13.6's wares grow with
	# the hero), and the stall is marked as checked for this stage (its wares restock at each stage change).
	if trade.trader != null:
		_gear_checked[trade.trader.entity_id] = session.stage()
	var bought := {}
	for _buy in 6:
		if not _buy_best_ware(session, trade.view(session), bought):
			break
	view = trade.view(session)
	var intel := session.hunt.intel
	if intel != null and intel.level < LairIntel.MAX_LEVEL:
		var rumor: Dictionary = view.get("rumor", {})
		if bool(rumor.get("available", false)) and str(rumor.get("reason", "x")).is_empty():
			var price := int(rumor.get("price", 40))
			var reason := session.trade_buy_rumor()
			if reason.is_empty():
				rumors_bought += 1
				other_gold_spent += price
				_count(&"buy_rumor")
			else:
				refusals.append(reason)
	for entry_v: Variant in supplies:
		var entry: Dictionary = entry_v
		var item: ItemDef = entry.get("item")
		if item == null:
			continue
		var row: int = entry["row"]
		var price: int = entry["price"]
		if item.id == RECALL_SCROLL and _count_of(hero, RECALL_SCROLL) < 1 and hero.purse >= price + 24:
			if session.trade_buy_supply(row).is_empty():
				other_gold_spent += price
				_count(&"buy_recall")
		elif ItemUse.is_food(item) and _food_count(hero) < 3 and hero.purse >= price + 24:
			while _food_count(hero) < 4:
				if not session.trade_buy_supply(row).is_empty():
					break
				other_gold_spent += price
				_count(&"buy_food")
	trade.close_window()
	return refusals


## Buys the open stall's best ware (in [param view]) that scores as an upgrade ([constant WARE_MIN_GAIN] or more) it
## can wear now and afford with a reserve for potions, one per equipment category ([param bought] holds the categories
## bought this visit); true when it bought one.
func _buy_best_ware(session: WorldSession, view: Dictionary, bought: Dictionary) -> bool:
	var hero := session.player
	var reserve := GOLD_RESERVE + 12 * maxi(0, _potion_target(session) - _count_of(hero, HEALTH_POTION))
	var best_slot := -1
	var best_score := WARE_MIN_GAIN
	var best_item: ItemDef = null
	for ware_v: Variant in view.get("wares", []):
		var ware: Dictionary = ware_v
		var ware_item: ItemDef = ware.get("item")
		if ware_item == null or bool(ware.get("sold", false)) or not str(ware.get("reason", "x")).is_empty():
			continue
		if int(ware.get("price", 0)) > hero.purse - reserve or not Requirements.of_entity(hero, ware_item).is_empty():
			continue
		if ware_item.equippable() == null or bought.has(ware_item.equippable().category):
			continue
		var score := def_score(hero, ware_item)
		if score > best_score:
			best_score = score
			best_slot = int(ware.get("slot", -1))
			best_item = ware_item
	if best_slot < 0:
		return false
	var before := hero.purse
	if not session.trade_buy_ware(best_slot).is_empty():
		return false
	bought[best_item.equippable().category] = true
	other_gold_spent += before - hero.purse
	_count(&"buy_gear")
	return true


## The score of the stat rows of an equip preview (RunQueries.equip_preview): the weighted sum of their deltas.
static func gear_score(rows: Array[Dictionary]) -> float:
	var score := 0.0
	for row: Dictionary in rows:
		if StringName(row.get("kind", &"")) != &"stat":
			continue
		var stat: StatDef = row.get("stat")
		if stat == null:
			continue
		score += float(GEAR_WEIGHTS.get(stat.id, 0.0)) * float(row.get("delta", 0.0))
	return score


## The gear score of [param def] on [param hero] against what it wears (Equipment.preview's stat rows, weighted as
## [method gear_score]); 0 when it cannot go anywhere.
static func def_score(hero: Entity, def: ItemDef) -> float:
	if hero == null or hero.equipment == null or def == null or def.equippable() == null:
		return 0.0
	var preview := hero.equipment.preview(def)
	var score := 0.0
	for entry_v: Variant in preview.get("stats", []):
		var entry: Dictionary = entry_v
		var stat: StatDef = entry.get("stat")
		if stat != null:
			score += float(GEAR_WEIGHTS.get(stat.id, 0.0)) * (float(entry.get("after", 0.0)) - float(entry.get("before", 0.0)))
	return score


## True when the hero may go to [param c] now: R0 always; another cell when its depth level ([method depth_level])
## is at most the hero's level + [constant DEPTH_MARGIN] + [member reach] (BE phase E1; D3 allowed a whole ring once
## its band started at or below the hero's level), the boss's domain only once it goes for the lair.
func allowed(session: WorldSession, c: Vector2i) -> bool:
	for danger: Vector2i in _danger:
		if Dir8.chebyshev(danger, c) <= DANGER_RADIUS:
			return false
	var region := session.current_floor.region_of(c)
	if region == null or region.ring == 0:
		return true
	if region.exclusive:
		return lair_push
	return depth_level(session, c) <= _level(session) + DEPTH_MARGIN + reach


## BE phase E1: the depth level of [param c] (GDD §10.10 step 3, without the jitter): its region's level band read at
## the cell's distance from the island's centre across its ring's nominal span; what the map tells a player about the
## creatures there. 0 outside every region.
static func depth_level(session: WorldSession, c: Vector2i) -> int:
	var dfloor := session.current_floor
	var region := dfloor.region_of(c)
	if region == null:
		return 0
	var band := region.level_band
	var config := session.world_config
	if config == null:
		return band.x
	var span := config.ring_span(region.ring)
	var t := 0.0
	if span.y > span.x:
		t = clampf((dfloor.distance_from_center(c) - span.x) / (span.y - span.x), 0.0, 1.0)
	return roundi(lerpf(float(band.x), float(band.y), t))


# --- Rules ---


# Step 2: the best hit on the adjacent threats: the boss first, else the one with the least HP; the best of the basic
# attack and the ready attack skills by the damage preview's mean (an area skill counts every hostile it covers).
func _melee(session: WorldSession, adjacent: Array[Entity]) -> Action:
	var hero := session.player
	var foe: Entity = null
	var foe_rank := -1
	for e: Entity in adjacent:
		# The boss first, then a summoner (its summons stop with it), then the one with the least HP.
		var rank := 2 if e.boss_def != null else (1 if _is_summoner(e) else 0)
		if rank > foe_rank or (rank == foe_rank and e.stats.hp.current < foe.stats.hp.current):
			foe = e
			foe_rank = rank
	if foe == null:
		return null
	_chase_counts.erase(foe.id)
	var basic := hero.skills.basic_attack() if hero.skills != null else null
	var best: Action = session.queries.bump_action(foe.cell)
	if best == null or session.queries.bump_hint(foe.cell) != RunQueries.HINT_ATTACK:
		best = null
	var best_value := _mean(session, basic, foe) if best != null else 0.0
	# BE phase E1: a creature that flees once hit (Timid, Skittish) is opened on with a ready single-target skill
	# (Shield Bash's stun keeps it from running) unless the basic attack kills it outright.
	if _flees(foe) and foe.stats.hp.current > best_value:
		for skill: SkillDef in _attack_skills(hero):
			if _is_area(skill) or not session.queries.skill_ready(skill).is_empty():
				continue
			var opener := _plan_for(session, skill, foe)
			if opener != null:
				return UseSkillAction.new(skill, opener)
	for skill: SkillDef in _attack_skills(hero):
		if not session.queries.skill_ready(skill).is_empty():
			continue
		var plan := _plan_for(session, skill, foe)
		if plan == null:
			continue
		var value := _mean(session, skill, foe)
		if _is_area(skill):
			var covered := 0
			for c: Vector2i in session.queries.aoe_cells(skill, 0, plan.selections[0].aim):
				var other := session.current_floor.occupancy.combatant_at(c)
				if other != null and other != hero and hero.is_hostile_to(other):
					covered += 1
			value *= float(covered)
		# A ready skill is worth its cooldown: it wins from SKILL_EDGE of the best so far (Shield Bash's stun).
		if value >= best_value * SKILL_EDGE:
			best = UseSkillAction.new(skill, plan)
			best_value = value
	return best


# Step 4: toward [param target]: a gap-closing attack skill when it reaches (range 2+), else a step.
func _close_in(session: WorldSession, target: Entity) -> Action:
	var hero := session.player
	var distance := Dir8.chebyshev(hero.cell, target.cell)
	if distance >= 2:
		for skill: SkillDef in _attack_skills(hero):
			if skill.targeting == null or skill.targeting.max_range < distance or _is_area(skill):
				continue
			if not session.queries.skill_ready(skill).is_empty():
				continue
			var plan := _plan_for(session, skill, target)
			if plan != null:
				return UseSkillAction.new(skill, plan)
	if distance == 1 and session.queries.bump_hint(target.cell) == RunQueries.HINT_ATTACK:
		return session.queries.bump_action(target.cell)
	return _step_toward(session, target.cell)


# Step 3: a fountain it knows that is ready (within its regions), else a Scroll of Recall to the camp when the camp is
# far and no hunter watches, else the walk to the camp and a rest beside the campfire until REST_UNTIL.
func _recover(session: WorldSession, threats: Array[Entity]) -> Action:
	var hero := session.player
	var health := hero.stats.hp.fraction()
	var near_fire := session.hunt != null and session.hunt.pois.rest_heal_fraction(hero.cell) > 0.0
	if health >= REST_UNTIL and threats.is_empty():
		recovering = false
		return null
	var fountain := _near_fountain(session, 60)
	if fountain != null:
		if Dir8.chebyshev(hero.cell, fountain.cell) == 1:
			var drink := PoiAction.new(session.hunt, fountain.entity_id, PoiAction.Act.DRINK)
			if drink.validate(session, hero).is_empty():
				recovering = false
				return _done(drink, &"fountain")
		var walk := _walk_to(session, fountain.cell, false)
		if walk != null:
			return _done(walk, &"recover")
	if near_fire:
		if threats.is_empty():
			return _done(WaitAction.new(true), &"rest")
		return null
	var camp := session.world.camp_cell if session.world != null else hero.cell
	if Dir8.chebyshev(hero.cell, camp) > 25 and threats.is_empty():
		var recall := _recall_action(session, camp)
		if recall != null:
			return _done(recall, &"recover")
	var step := _walk_to(session, camp, false)
	if step == null:
		recovering = false
		return null
	return _done(step, &"recover")


# True when [param e] has summons alive (EnemyBrain.summons_alive).
static func _is_summoner(e: Entity) -> bool:
	return e.brain != null and e.brain.summons_alive() > 0


# BE phase E1: the nearest of [param threats] when they make a pack it should not take on at once (the threats that
# are not trivial for it, effective level at least its own − 3, number 3 or more, or 2 or more with [param health]
# below a half), director hunters left out (it cannot outrun them); null otherwise.
func _pack_leader(session: WorldSession, threats: Array[Entity], health: float) -> Entity:
	var count := 0
	var nearest: Entity = null
	var hero := session.player
	for e: Entity in threats:
		if e.director_hunter or e.boss_def != null or effective_level(e) < _level(session) - 3:
			continue
		count += 1
		if nearest == null or Dir8.chebyshev(hero.cell, e.cell) < Dir8.chebyshev(hero.cell, nearest.cell):
			nearest = e
	if count >= 3 or (count >= 2 and health < 0.5):
		return nearest
	return null


# BE phase E1: true when one of [param adjacent] is a foe it cannot outrun: a director hunter or the boss.
static func _cannot_outrun(adjacent: Array[Entity]) -> bool:
	for e: Entity in adjacent:
		if e.director_hunter or e.boss_def != null:
			return true
	return false


# True when [param e]'s kind runs from a fight (Timid, Skittish).
static func _flees(e: Entity) -> bool:
	return e.disposition == Enums.Disposition.TIMID or e.disposition == Enums.Disposition.SKITTISH


# BE phase E1: true when a creature it has seen, too strong for it ([method _too_strong] without the threat test),
# stands within 3 cells of [param c]: a shrine's Living Armor or a big chest's Ogre Brute it can see from afar.
func _guarded(session: WorldSession, c: Vector2i) -> bool:
	for e: Entity in session.current_floor.occupancy.within(c, 3):
		if e == session.player or e.brain == null or not e.is_alive() or not e.seen or e.is_structure():
			continue
		if not session.player.is_hostile_to(e) or _flees(e):
			continue
		if effective_level(e) > _level(session) + FLEE_MARGIN:
			return true
	return false


# True when [param e] is a threat it should not fight: more than FLEE_MARGIN levels above it (the boss and the
# director's hunters excepted: it cannot outrun them).
func _too_strong(session: WorldSession, e: Entity) -> bool:
	return effective_level(e) > _level(session) + FLEE_MARGIN and e.boss_def == null and not e.director_hunter


# Step 3: the step that takes it farthest from [param threat] (Chebyshev, then nearer the camp, Dir8.ALL8 order) when
# it gains distance, else the walk toward the camp; null.
func _step_away(session: WorldSession, threat: Entity) -> Action:
	var hero := session.player
	var camp := session.world.camp_cell if session.world != null else hero.cell
	var best := NO_CELL
	var best_distance := Dir8.chebyshev(hero.cell, threat.cell)
	var best_home := 1 << 30
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if session.queries.bump_hint(c) != RunQueries.HINT_MOVE:
			continue
		var distance := Dir8.chebyshev(c, threat.cell)
		var home := Dir8.chebyshev(c, camp)
		if distance > best_distance or (distance == best_distance and best != NO_CELL and home < best_home):
			best = c
			best_distance = distance
			best_home = home
	if best != NO_CELL:
		return MoveAction.new(best)
	return _step_toward(session, camp)


# BE phase E1: the way out from [param threat], too strong for it: outside the Heartland, the walk toward the camp
# (R0 sheds the outer rings' pursuers) when that step does not close on the threat; else the step farthest from it
# ([method _step_away]); null when neither moves it.
func _retreat(session: WorldSession, threat: Entity) -> Action:
	var hero := session.player
	var camp := session.world.camp_cell if session.world != null else hero.cell
	if session.current_floor.ring_of(hero.cell) > 0:
		var path := session.queries.travel_path(camp)
		if not path.is_empty() and session.queries.bump_hint(path[0]) == RunQueries.HINT_MOVE \
				and Dir8.chebyshev(path[0], threat.cell) >= mini(Dir8.chebyshev(hero.cell, threat.cell), 2):
			return MoveAction.new(path[0])
	if Dir8.chebyshev(hero.cell, threat.cell) >= 2:
		return _step_away(session, threat)
	return null


# Step 5: an act on what stands beside it: a quest giver (turn in, accept), a clue site, a fountain when hurt, a
# trader's stall when it wants to trade, a chest, a pile it may take (or the pile under it).
func _adjacent_act(session: WorldSession, calm: bool) -> Action:
	var hero := session.player
	var hunt := session.hunt
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		var prop := session.queries.poi_at(c)
		if prop == null:
			continue
		var state := hunt.pois.state_of(prop.id)
		if state == null:
			continue
		match state.kind:
			Enums.PoiKind.QUEST_GIVER:
				var quest := hunt.quests.of_giver(prop.id)
				if quest == null:
					continue
				if quest.state == Enums.QuestState.READY or (quest.state == Enums.QuestState.ACTIVE \
						and quest.goal() == Enums.QuestGoal.COLLECT):
					for choice: int in [-1, 0]:
						var turn_in := PoiAction.new(hunt, prop.id, PoiAction.Act.COMPLETE, choice)
						if turn_in.validate(session, hero).is_empty():
							return _done(turn_in, &"quest")
				if quest.state == Enums.QuestState.AVAILABLE:
					var accept := PoiAction.new(hunt, prop.id, PoiAction.Act.ACCEPT)
					if accept.validate(session, hero).is_empty():
						return _done(accept, &"quest")
			Enums.PoiKind.CLUE_SITE:
				var inspect := PoiAction.new(hunt, prop.id, PoiAction.Act.INSPECT)
				if inspect.validate(session, hero).is_empty():
					return _done(inspect, &"clue")
			Enums.PoiKind.FOUNTAIN:
				if hero.stats.hp.fraction() < DRINK_BELOW:
					var drink := PoiAction.new(hunt, prop.id, PoiAction.Act.DRINK)
					if drink.validate(session, hero).is_empty():
						return _done(drink, &"fountain")
			Enums.PoiKind.TRADER:
				if calm and not _recent_trader(prop.id, session.turns_spent()) \
						and _wants_trade(session, state as TraderState) and not hunt.trade.is_with(prop.id):
					var open := PoiAction.new(hunt, prop.id, PoiAction.Act.TRADE)
					_visited_trader(prop.id, session.turns_spent())
					if open.validate(session, hero).is_empty():
						return _done(open, &"trade")
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if session.queries.bump_hint(c) != RunQueries.HINT_INTERACT:
			continue
		var interact := session.queries.bump_action(c) as InteractAction
		var chest := session.registry.get_entity(interact.target_id) if interact != null else null
		if chest != null and chest.interact == Enums.InteractKind.CHEST and not _guarded(session, chest.cell):
			return _done(interact, &"chest")
	var here := session.current_floor.occupancy.pile_at(hero.cell)
	if here != null and ItemPiles.fits_any(hero.inventory, here.pile) and not _ignored_cells.has(hero.cell):
		var pickup := PickupAction.new()
		if pickup.validate(session, hero).is_empty():
			_ignored_cells[hero.cell] = session.turns_spent() + IGNORE_ROUNDS
			return _done(pickup, &"loot")
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		var pile := session.current_floor.occupancy.pile_at(c)
		if pile == null or not pile.pile_own.is_empty() or not ItemPiles.fits_any(hero.inventory, pile.pile):
			continue
		if _ignored_cells.has(c):
			continue
		if session.queries.bump_hint(c) == RunQueries.HINT_MOVE and session.current_floor.corner_ok(hero.cell, c):
			_ignored_cells[c] = session.turns_spent() + IGNORE_ROUNDS
			return _done(MoveAction.new(c), &"loot")
	return null


# Step 7: the goal of the moment, walked to (see the script's description for the order).
func _goal_action(session: WorldSession) -> Action:
	var hero := session.player
	var hunt := session.hunt
	# BE phase E1: a boss structure it has seen or Lair Intel 2 circled (Morvath's Cursed Graveyards: each standing one
	# adds to every wave and raises 3 more dead in the fight's phase 2), once it is within STRUCTURE_GAP levels of it,
	# before the lair (GDD §12.7 "Before the lair: destroy the graveyards").
	var structure := _wanted_structure(session)
	if structure != null and structure.seen:
		if Dir8.chebyshev(hero.cell, structure.cell) == 1 \
				and session.queries.bump_hint(structure.cell) == RunQueries.HINT_ATTACK:
			return _done(session.queries.bump_action(structure.cell), &"demolish")
		var to_it := _walk_to(session, structure.cell, true, structure.id)
		if to_it != null:
			return _done(to_it, &"structure")
	elif structure != null:
		# Not seen yet: the "?" circle Lair Intel 2 drew around it (GDD §12.4), searched from its centre.
		var center := session.hunt.intel.circle_center(structure.id)
		if Dir8.chebyshev(hero.cell, center) <= 1:
			_ignored[structure.id] = session.turns_spent() + IGNORE_ROUNDS
		else:
			var search := _walk_to(session, center, false, structure.id)
			if search != null:
				return _done(search, &"structure")
	if lair_push:
		var lair := _lair_action(session)
		if lair != null:
			return lair
	# A ready quest's giver.
	for quest: QuestState in hunt.quests.states:
		if not _turn_in_wanted(session, quest):
			continue
		var giver := session.registry.get_entity(quest.giver_id)
		if giver == null or not giver.seen or _ignored.has(giver.id):
			continue
		var walk := _walk_to(session, giver.cell, true, giver.id)
		if walk != null:
			return _done(walk, &"quest")
	# A trader when it wants to trade.
	var trader := _wanted_trader(session)
	if trader != null:
		if Dir8.chebyshev(hero.cell, trader.cell) == 1:
			_visited_trader(trader.entity_id, session.turns_spent())
			var open := PoiAction.new(hunt, trader.entity_id, PoiAction.Act.TRADE)
			if open.validate(session, hero).is_empty():
				return _done(open, &"trade")
		else:
			var walk := _walk_to(session, trader.cell, true, trader.entity_id)
			if walk != null:
				return _done(walk, &"to_trade")
	# An offered quest's giver, a clue site it has seen.
	var poi := _nearest_poi_goal(session)
	if poi != null and Dir8.chebyshev(hero.cell, poi.cell) == 1:
		_ignored[poi.entity_id] = session.turns_spent() + IGNORE_ROUNDS
		poi = null
	if poi != null:
		var kind := &"clue" if poi.kind == Enums.PoiKind.CLUE_SITE else &"quest"
		var walk := _walk_to(session, poi.cell, true, poi.entity_id)
		if walk != null:
			return _done(walk, kind)
	# An active quest's site (SCOUT).
	for quest: QuestState in hunt.quests.states:
		if quest.state != Enums.QuestState.ACTIVE or quest.goal() != Enums.QuestGoal.SCOUT:
			continue
		if quest.site_cell == NO_CELL or not allowed(session, quest.site_cell) or _ignored_cells.has(quest.site_cell):
			continue
		var walk := _walk_to(session, quest.site_cell, false)
		if walk != null:
			return _done(walk, &"quest")
	# BE phase E1: prey in view that a quest wants, or within 5 cells, before a chest farther off.
	var prey := _nearest_prey(session)
	if prey != null and (_is_quest_target(session, prey) or Dir8.chebyshev(hero.cell, prey.cell) <= 5):
		var first := _chase(session, prey)
		if first != null:
			return first
		prey = null
	# A chest it has seen.
	var chest := _nearest_chest(session)
	if chest != null and Dir8.chebyshev(hero.cell, chest.cell) == 1:
		# Beside it and rule 5 did not open it: no chest it can open (a mimic's bump is an attack).
		_ignored[chest.id] = session.turns_spent() + 10 * IGNORE_ROUNDS
		chest = null
	if chest != null:
		var walk := _walk_to(session, chest.cell, true, chest.id)
		if walk != null:
			return _done(walk, &"to_chest")
	# Prey.
	if prey != null:
		var hunt_it := _chase(session, prey)
		if hunt_it != null:
			return hunt_it
	# The frontier.
	var frontier := _frontier(session)
	if frontier != NO_CELL:
		var explore := _walk_to(session, frontier, false)
		if explore != null:
			return _done(explore, &"explore")
		_ignored_cells[frontier] = session.turns_spent() + IGNORE_ROUNDS
		_frontier_goal = NO_CELL
	# The regions' centres in turn (creatures roam back in).
	var anchors := _anchors(session)
	if not anchors.is_empty():
		for i: int in anchors.size():
			var anchor := anchors[(_anchor_index + i) % anchors.size()]
			if Dir8.chebyshev(hero.cell, anchor) <= 3:
				continue
			var walk := _walk_to(session, anchor, false)
			if walk != null:
				_anchor_index = (_anchor_index + i) % anchors.size()
				_note_idle()
				return _done(walk, &"travel")
		_anchor_index += 1
	return null


# BE phase E1: the nearest living boss structure, not ignored, whose level is at most its own + STRUCTURE_GAP, that it
# has seen or that Lair Intel 2 circled on the map (then measured to the circle's centre, what the map shows), within
# STRUCTURE_WITHIN; null.
func _wanted_structure(session: WorldSession) -> Entity:
	if session.world == null or session.hunt == null or session.hunt.intel == null:
		return null
	var hero := session.player
	var intel := session.hunt.intel
	var best: Entity = null
	var best_distance := STRUCTURE_WITHIN + 1
	for id: int in session.world.structure_ids():
		var e := session.registry.get_entity(id)
		if e == null or not e.is_alive() or _ignored.has(id):
			continue
		if e.level > _level(session) + STRUCTURE_GAP:
			continue
		var goal := e.cell
		if not e.seen:
			if intel.level < 2 or not intel.circles.has(id):
				continue
			goal = intel.circle_center(id)
		var distance := Dir8.chebyshev(hero.cell, goal)
		# Once it goes for the lair, only a structure on its way (the clock comes first).
		if lair_push and distance > STRUCTURE_ON_THE_WAY:
			continue
		if distance < best_distance:
			best = e
			best_distance = distance
	return best


# The chase of [param prey] (CHASE_LIMIT rounds without a blow, then it is ignored for IGNORE_ROUNDS); null.
func _chase(session: WorldSession, prey: Entity) -> Action:
	_chase_id = prey.id
	_chase_counts[prey.id] = int(_chase_counts.get(prey.id, 0)) + 1
	if _chase_counts[prey.id] > CHASE_LIMIT:
		_ignored[prey.id] = session.turns_spent() + IGNORE_ROUNDS
		_chase_counts.erase(prey.id)
		_chase_id = 0
		return null
	var hit := _close_in(session, prey)
	return _done(hit, &"chase") if hit != null else null


# True when an active quest wants [param e] killed (its kind, or an item its kind drops).
func _is_quest_target(session: WorldSession, e: Entity) -> bool:
	if e.template == null:
		return false
	var targets := _quest_targets(session)
	return targets.has(e.template.id) or _drops_wanted(e.template, targets)


# The lair: the boss when it can see it (or remembers where it last saw it), the lair once marked, else the boss's
# domain (its outline once Lair Intel 1 drew it, else any frontier).
func _lair_action(session: WorldSession) -> Action:
	var hero := session.player
	if not _prepared:
		if _count_of(hero, HEALTH_POTION) < LAIR_POTIONS and hero.purse >= 12:
			var trader := _nearest_trader(session, 45)
			if trader != null:
				if Dir8.chebyshev(hero.cell, trader.cell) == 1:
					_prepared = true
					var open := PoiAction.new(session.hunt, trader.entity_id, PoiAction.Act.TRADE)
					if open.validate(session, hero).is_empty():
						return _done(open, &"trade")
				else:
					var walk := _walk_to(session, trader.cell, true, trader.entity_id)
					if walk != null:
						return _done(walk, &"to_trade")
		_prepared = true
	var boss := session.boss_spawn.boss() if session.boss_spawn != null else null
	if boss != null and boss.is_alive() and session.current_floor.is_visible(boss.cell):
		var close := _close_in(session, boss)
		if close != null:
			return _done(close, &"boss")
	var intel := session.hunt.intel
	var goal := NO_CELL
	if intel != null and intel.lair_marked:
		goal = intel.lair_cell
	elif intel != null and intel.level >= 1 and intel.exclusive_region >= 0:
		var region := session.current_floor.regions[intel.exclusive_region]
		goal = region.label_anchor
	if goal != NO_CELL:
		if Dir8.chebyshev(hero.cell, goal) <= 1:
			return _done(WaitAction.new(), &"lair")
		var walk := _walk_to(session, goal, false)
		if walk != null:
			return _done(walk, &"lair")
	var frontier := _frontier(session)
	if frontier != NO_CELL:
		var explore := _walk_to(session, frontier, false)
		if explore != null:
			return _done(explore, &"lair")
	return null


# --- Choices ---


# True when the hunt says it is time for the lair: Lair Intel 3 (the lair marked) and the hero at LAIR_LEVEL, or the
# clock at LAIR_TURN.
func _lair_time(session: WorldSession) -> bool:
	if session.turns_spent() >= LAIR_TURN:
		return true
	var intel := session.hunt.intel
	return intel != null and intel.lair_marked and _level(session) >= LAIR_LEVEL


# The living creatures on visible cells within ENGAGE_WITHIN + 2 that hunt the hero (Dispositions.is_threat), the
# boss included, in Occupancy order.
func _visible_threats(session: WorldSession) -> Array[Entity]:
	var out: Array[Entity] = []
	var hero := session.player
	for e: Entity in session.current_floor.occupancy.within(hero.cell, ENGAGE_WITHIN + 2):
		if e == hero or not Dispositions.is_threat(e) or not session.current_floor.is_visible(e.cell):
			continue
		out.append(e)
	return out


# The living hostile combatants beside the hero that hunt it (or that it struck), Dir8.ALL8 order.
func _adjacent_threats(session: WorldSession) -> Array[Entity]:
	var out: Array[Entity] = []
	var hero := session.player
	for d: Vector2i in Dir8.ALL8:
		var e := session.current_floor.occupancy.combatant_at(hero.cell + d)
		if e == null or e == hero or not hero.is_hostile_to(e):
			continue
		if not (Dispositions.is_threat(e) or e.is_boss() or (e.id == _chase_id and e.brain != null)):
			continue
		if session.queries.bump_hint(e.cell) != RunQueries.HINT_ATTACK:
			continue
		out.append(e)
	return out


# The nearest of [param list] within [param within] (Chebyshev, then the lower id).
static func _nearest_of(session: WorldSession, list: Array[Entity], within: int) -> Entity:
	var best: Entity = null
	var best_distance := within + 1
	for e: Entity in list:
		var distance := Dir8.chebyshev(session.player.cell, e.cell)
		if distance < best_distance or (distance == best_distance and best != null and e.id < best.id):
			best = e
			best_distance = distance
	return best


# Prey: the nearest living creature with a brain on a visible cell within PREY_WITHIN inside its regions, of its level
# + PREY_MARGIN or below (an active kill quest's target + QUEST_PREY_MARGIN), not the boss, a structure, a lurker or
# an evader, and not ignored.
func _nearest_prey(session: WorldSession) -> Entity:
	var hero := session.player
	var targets := _quest_targets(session)
	var best: Entity = null
	var best_score := 1 << 30
	for e: Entity in session.current_floor.occupancy.within(hero.cell, PREY_WITHIN):
		if e == hero or e.brain == null or not e.is_alive() or e.boss_def != null or e.is_structure() or e.lurking:
			continue
		if e.evading or _ignored.has(e.id) or not hero.is_hostile_to(e):
			continue
		if not session.current_floor.is_visible(e.cell) or not allowed(session, e.cell):
			continue
		var quest_target := e.template != null and (targets.has(e.template.id) or _drops_wanted(e.template, targets))
		# Creatures that flee (Timid, Skittish) are worth a chase only for a quest.
		var flees := e.disposition == Enums.Disposition.TIMID or e.disposition == Enums.Disposition.SKITTISH
		if flees and not quest_target:
			continue
		var margin := QUEST_PREY_MARGIN if quest_target else PREY_MARGIN
		if effective_level(e) > _level(session) + margin:
			continue
		var score := Dir8.chebyshev(hero.cell, e.cell) * 2 - (6 if quest_target else 0)
		if score < best_score or (score == best_score and best != null and e.id < best.id):
			best = e
			best_score = score
	return best


# What active quests want killed: the template ids of KILL_KIND targets, and the item ids COLLECT quests still lack
# (their droppers become prey: [method _drops_wanted]).
func _quest_targets(session: WorldSession) -> Dictionary:
	var out := {}
	for quest: QuestState in session.hunt.quests.states:
		if quest.state != Enums.QuestState.ACTIVE or quest.def == null:
			continue
		if quest.goal() == Enums.QuestGoal.KILL_KIND and quest.def.target_kind != null:
			out[quest.def.target_kind.id] = true
		elif quest.goal() == Enums.QuestGoal.COLLECT and quest.def.target_item != null \
				and _count_of(session.player, quest.def.target_item.id) < quest.total:
			out[quest.def.target_item.id] = true
	return out


# True when [param template]'s drop table holds an item [param wanted] lists.
static func _drops_wanted(template: EntityTemplate, wanted: Dictionary) -> bool:
	if template.drop_table == null:
		return false
	for entry: DropEntry in template.drop_table.entries:
		if entry != null and entry.item != null and wanted.has(entry.item.id):
			return true
	return false


## The level [param e] fights like, for the bot's choices: its level, −3 for a Minion, +3 for a Strong creature and
## +3 more for a champion (GDD §6.10's rank multipliers: a Minion has 0.4 × the HP, a Strong one 2 ×).
static func effective_level(e: Entity) -> int:
	var offset := 0
	match e.rank:
		Enums.Rank.MINION:
			offset = -3
		Enums.Rank.STRONG:
			offset = 3
		Enums.Rank.ELITE:
			offset = 5
	if e.is_champion():
		offset += 3
	return e.level + offset


# True when [param quest] is ready to turn in (a COLLECT quest when the bag holds enough).
func _turn_in_wanted(session: WorldSession, quest: QuestState) -> bool:
	if quest.state == Enums.QuestState.READY:
		return true
	if quest.state == Enums.QuestState.ACTIVE and quest.goal() == Enums.QuestGoal.COLLECT and quest.def != null:
		return _count_of(session.player, quest.def.target_item.id) >= quest.total
	return false


# The nearest seen POI worth a detour inside its regions and within POI_WITHIN: a quest giver whose quest is offered,
# a clue site not searched yet; null.
func _nearest_poi_goal(session: WorldSession) -> PoiSite:
	var hero := session.player
	var best: PoiSite = null
	var best_distance := POI_WITHIN + 1
	for state: PoiSite in session.hunt.pois.all():
		var prop := session.registry.get_entity(state.entity_id)
		if prop == null or not prop.seen or _ignored.has(state.entity_id) or not allowed(session, state.cell):
			continue
		var wanted := false
		if state.kind == Enums.PoiKind.QUEST_GIVER:
			var quest := session.hunt.quests.of_giver(state.entity_id)
			wanted = quest != null and quest.state == Enums.QuestState.AVAILABLE
		elif state.kind == Enums.PoiKind.CLUE_SITE:
			wanted = not (state as ClueSiteState).inspected
		if not wanted:
			continue
		var distance := Dir8.chebyshev(hero.cell, state.cell)
		if distance < best_distance:
			best = state
			best_distance = distance
	return best


# True when it wants to trade with [param trader]: fewer potions than its target and the gold for one, the rumor
# while Lair Intel is below 3 and the gold for it, or gear and Coin Sacks to sell.
func _wants_trade(session: WorldSession, trader: TraderState) -> bool:
	var hero := session.player
	if trader == null or trader.stock == null:
		return false
	var potions := _count_of(hero, HEALTH_POTION)
	var funds := hero.purse + _sellable_value(session)
	var want := _potion_target(session)
	var low := LATE_POTION_LOW if session.turns_spent() >= LATE_TURN else POTION_LOW
	if potions <= low and potions < want and funds >= 24 and trader.stock.supply_count(0) > 0:
		return true
	if _gear_trip(session, trader):
		return true
	var intel := session.hunt.intel
	# The rumor only on the way (a trader within RUMOR_DETOUR): a walk back for it alone costs more than it saves.
	if intel != null and intel.level < LairIntel.MAX_LEVEL and not trader.stock.rumor_sold \
			and funds >= 40 + 12 * maxi(0, POTION_TARGET - potions) \
			and Dir8.chebyshev(hero.cell, trader.cell) <= RUMOR_DETOUR:
		return true
	return false


# The Health Potions it wants on hand now: LAIR_POTIONS for the lair, LATE_POTIONS from LATE_TURN, else
# POTION_TARGET.
func _potion_target(session: WorldSession) -> int:
	if lair_push:
		return LAIR_POTIONS
	return LATE_POTIONS if session.turns_spent() >= LATE_TURN else POTION_TARGET


# The trader to walk to: the nearest seen trader within POI_WITHIN in its regions it wants to trade with
# ([method _wants_trade]) and has not visited lately; null.
func _wanted_trader(session: WorldSession) -> TraderState:
	var hero := session.player
	var best: TraderState = null
	var best_distance := POI_WITHIN + 1
	for trader: TraderState in session.hunt.pois.traders():
		var prop := session.registry.get_entity(trader.entity_id)
		if prop == null or not prop.seen or _ignored.has(trader.entity_id) or not allowed(session, trader.cell):
			continue
		if _recent_trader(trader.entity_id, session.turns_spent()) or not _wants_trade(session, trader):
			continue
		# BE phase E1: a refit prefers the deeper stall (its wares reach its ring band's top, GDD §13.6).
		var distance := Dir8.chebyshev(hero.cell, trader.cell)
		if _gear_trip(session, trader):
			distance -= 20 * session.current_floor.ring_of(trader.cell)
		if distance < best_distance:
			best = trader
			best_distance = distance
	return best


# BE phase E1: true when it would walk to [param trader] to refit: GEAR_SHOP_GOLD in the purse, the stall's wares not
# checked this stage (they restock at each stage change), and its ring band's top (the camp's stall sells R1's, GDD
# §13.6) above the mean item level it wears.
func _gear_trip(session: WorldSession, trader: TraderState) -> bool:
	var hero := session.player
	if hero.purse < GEAR_SHOP_GOLD or int(_gear_checked.get(trader.entity_id, 0)) >= session.stage():
		return false
	var ring := maxi(1, session.current_floor.ring_of(trader.cell))
	var top := session.world_config.band_of(ring).y if session.world_config != null else 0
	return top > _worn_level(hero)


# The mean item level of what [param hero] wears (0 for nothing).
static func _worn_level(hero: Entity) -> float:
	if hero.equipment == null:
		return 0.0
	var items := hero.equipment.items()
	if items.is_empty():
		return 0.0
	var total := 0
	for item: ItemDef in items:
		total += ItemLevel.of(item)
	return float(total) / float(items.size())


# The nearest seen trader within [param within] (Chebyshev), any region; null.
func _nearest_trader(session: WorldSession, within: int) -> TraderState:
	var hero := session.player
	var best: TraderState = null
	var best_distance := within + 1
	for trader: TraderState in session.hunt.pois.traders():
		var prop := session.registry.get_entity(trader.entity_id)
		if prop == null or not prop.seen or _ignored.has(trader.entity_id):
			continue
		var distance := Dir8.chebyshev(hero.cell, trader.cell)
		if distance < best_distance:
			best = trader
			best_distance = distance
	return best


# The nearest seen fountain that is ready (not cooling, not scorched) inside its regions, within [param within]
# (Chebyshev); null.
func _near_fountain(session: WorldSession, within: int) -> FountainState:
	var hero := session.player
	var round_index := session.turns_spent()
	var best: FountainState = null
	var best_distance := within + 1
	for fountain: FountainState in session.hunt.pois.fountains():
		var prop := session.registry.get_entity(fountain.entity_id)
		if prop == null or not prop.seen or fountain.scorched or _ignored.has(fountain.entity_id):
			continue
		if fountain.ready_round > round_index or not allowed(session, fountain.cell):
			continue
		var distance := Dir8.chebyshev(hero.cell, fountain.cell)
		if distance < best_distance:
			best = fountain
			best_distance = distance
	return best


# The nearest seen unopened chest within CHEST_WITHIN inside its regions, not ignored; null.
func _nearest_chest(session: WorldSession) -> Entity:
	var hero := session.player
	var best: Entity = null
	var best_distance := CHEST_WITHIN + 1
	for id: int in _chests:
		var chest := session.registry.get_entity(id)
		if chest == null or not chest.is_alive() or not chest.seen or _ignored.has(id):
			continue
		if chest.interact != Enums.InteractKind.CHEST or not allowed(session, chest.cell) or _guarded(session, chest.cell):
			continue
		var distance := Dir8.chebyshev(hero.cell, chest.cell)
		if distance < best_distance:
			best = chest
			best_distance = distance
	return best


# The label anchors of its regions (ring order), for the idle walk.
func _anchors(session: WorldSession) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for region: WorldRegion in session.current_floor.regions:
		if region.ring == 0 or region.exclusive \
				or depth_level(session, region.label_anchor) > _level(session) + DEPTH_MARGIN + reach:
			continue
		if session.current_floor.is_explored(region.label_anchor) and session.current_floor.is_walkable(region.label_anchor):
			out.append(region.label_anchor)
	return out


# A healing use accepted now: with [param danger] a potion first, else food first (when not Nourished); null.
func _heal_item(session: WorldSession, danger: bool) -> Action:
	var potion := _heal_of(session, false)
	var food := _heal_of(session, true) if not _nourished(session.player) else null
	if danger:
		return potion if potion != null else food
	return food if food != null else potion


# The first bag stack (slot order) accepted now of food that nourishes ([param want_food]: its heal comes over 5
# turns through Nourished, so it is no pure self heal), else of a pure self heal that is no food (a potion); null.
func _heal_of(session: WorldSession, want_food: bool) -> Action:
	var hero := session.player
	var keep := _quest_keep(session)
	for stack: ItemStack in hero.inventory.stacks():
		if ItemUse.is_food(stack.def) != want_food:
			continue
		if keep.has(stack.def.id) and _count_of(hero, stack.def.id) <= int(keep[stack.def.id]):
			continue
		var info := session.queries.item_check(stack.uid)
		var kind: int = info["kind"]
		if kind != Enums.ItemUseKind.CAST_SELF and kind != Enums.ItemUseKind.EAT:
			continue
		var skill := info["skill"] as SkillDef
		var heals := ItemUse.nourishes(skill) if want_food else ItemUse.is_pure_self_heal(skill)
		if not str(info["reason"]).is_empty() or not heals:
			continue
		var use := UseItemAction.new(stack.uid)
		if use.validate(session, hero).is_empty():
			return use
	return null


# Food to eat now (not needed by a quest); null.
func _food_item(session: WorldSession) -> Action:
	return _heal_of(session, true)


# A Scroll of Recall read toward [param destination] (the camp); null when it has none or the hunt refuses.
func _recall_action(session: WorldSession, destination: Vector2i) -> Action:
	var hero := session.player
	for stack: ItemStack in hero.inventory.stacks():
		if stack.def == null or stack.def.id != RECALL_SCROLL:
			continue
		var info := session.queries.item_check(stack.uid)
		var skill: SkillDef = info["skill"]
		if skill == null or not str(info["reason"]).is_empty():
			return null
		var use := UseItemAction.new(stack.uid, CastPlan.single(skill, destination))
		if use.validate(session, hero).is_empty():
			return use
		return null
	return null


# The best gear upgrade in the bag (the highest gear_score above GEAR_MIN_GAIN), as an EquipAction; null.
func _equip_upgrade(session: WorldSession) -> Action:
	var hero := session.player
	var best: Action = null
	var best_score := GEAR_MIN_GAIN
	for stack: ItemStack in hero.inventory.stacks():
		if stack.def == null or stack.def.equippable() == null:
			continue
		var info := session.queries.item_check(stack.uid)
		if int(info["kind"]) != Enums.ItemUseKind.EQUIP or not str(info["reason"]).is_empty():
			continue
		var score := gear_score(session.queries.equip_preview(stack.uid))
		if score > best_score:
			var equip := EquipAction.new(stack.uid)
			if equip.validate(session, hero).is_empty():
				best = equip
				best_score = score
	return best


# --- Movement ---


# One step toward [param goal]: along RunQueries.travel_path (to the cell before a blocker on the goal) when one
# exists, else toward the frontier nearest the goal; null when it cannot get closer ([param goal_id] or the goal's
# cell is then ignored for IGNORE_ROUNDS). [param blocker] true: the goal holds a prop it stops beside.
func _walk_to(session: WorldSession, goal: Vector2i, blocker: bool, goal_id: int = 0) -> Action:
	var hero := session.player
	if goal == hero.cell or (blocker and Dir8.chebyshev(hero.cell, goal) == 1):
		return null
	if goal_id != 0:
		_window_ids[goal_id] = true
	else:
		_window_cells[goal] = true
	var step := _step_toward(session, goal)
	if step != null:
		return step
	var frontier := _frontier_toward(session, goal)
	if frontier != NO_CELL:
		var explore := _step_toward(session, frontier)
		if explore != null:
			return explore
	if goal_id != 0:
		_ignored[goal_id] = session.turns_spent() + IGNORE_ROUNDS
	else:
		_ignored_cells[goal] = session.turns_spent() + IGNORE_ROUNDS
	return null


# A MoveAction (or the bump at the end) along RunQueries.travel_path toward [param goal]; null.
static func _step_toward(session: WorldSession, goal: Vector2i) -> Action:
	var path := session.queries.travel_path(goal)
	if path.is_empty():
		return null
	var next := path[0]
	var hint := session.queries.bump_hint(next)
	if hint == RunQueries.HINT_MOVE:
		return MoveAction.new(next)
	if hint == RunQueries.HINT_ATTACK and next == goal:
		return session.queries.bump_action(next)
	return null


# The frontier of its regions it explores: the goal it keeps while it still borders the unexplored, else the nearest
# (RunBot's breadth-first search inside its regions); NO_CELL.
func _frontier(session: WorldSession) -> Vector2i:
	var dfloor := session.current_floor
	if _frontier_goal != NO_CELL and _frontier_goal != session.player.cell and _borders_unexplored(dfloor, _frontier_goal) \
			and allowed(session, _frontier_goal) and not _ignored_cells.has(_frontier_goal):
		return _frontier_goal
	_frontier_goal = _search_frontier(session, NO_CELL)
	return _frontier_goal


# The frontier cell nearest [param goal] (Chebyshev, then the search order) reachable through explored cells (every
# region allowed while it goes for the lair); NO_CELL.
func _frontier_toward(session: WorldSession, goal: Vector2i) -> Vector2i:
	return _search_frontier(session, goal)


# The breadth-first search over explored walkable cells from the hero (8-way without cutting corners, Dir8.ALL8
# order, never through a cell outside its regions or a known fixed blocker): the first cell bordering the unexplored
# when [param toward] is NO_CELL, else the frontier cell nearest [param toward].
func _search_frontier(session: WorldSession, toward: Vector2i) -> Vector2i:
	var dfloor := session.current_floor
	var start := session.player.cell
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var best := NO_CELL
	var best_distance := 1 << 30
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != start and not _ignored_cells.has(c) and _borders_unexplored(dfloor, c):
			if toward == NO_CELL:
				return c
			var distance := Dir8.chebyshev(c, toward)
			if distance < best_distance:
				best = c
				best_distance = distance
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_explored(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			if allowed(session, n) and not _known_fixed_blocker(session, n):
				queue.append(n)
	return best


static func _borders_unexplored(dfloor: WorldMap, c: Vector2i) -> bool:
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if dfloor.in_bounds(n) and dfloor.is_walkable(n) and not dfloor.is_explored(n):
			return true
	return false


static func _known_fixed_blocker(session: WorldSession, c: Vector2i) -> bool:
	for e: Entity in session.current_floor.occupancy.at(c):
		if e != session.player and e.blocks_cell() and e.seen and not e.can_move:
			return true
	return false


# --- Helpers ---


# Remembers the chests of the island (they never move; the bot walks only to those it has seen).
func _index_chests(session: WorldSession) -> void:
	for e: Entity in session.registry.live():
		if e.interact == Enums.InteractKind.CHEST:
			_chests.append(e.id)
	if _chests.is_empty():
		_chests.append(-1)


# The bookkeeping of a round ([param previous]: the kind of the last action): expired ignores and dangers; the stuck
# counter (it drops its goals when it has not moved for STUCK_ROUNDS outside fights and rests) and the back-and-forth
# check (at most LOOP_CELLS distinct cells over LOOP_ROUNDS rounds of walking: it drops its goals too).
func _note_progress(session: WorldSession, previous: StringName) -> void:
	var round_index := session.turns_spent()
	if round_index % 10 == 0:
		for id: int in _ignored.keys():
			if _ignored[id] <= round_index:
				_ignored.erase(id)
		for c: Vector2i in _ignored_cells.keys():
			if _ignored_cells[c] <= round_index:
				_ignored_cells.erase(c)
		for c: Vector2i in _danger.keys():
			if _danger[c] <= round_index:
				_danger.erase(c)
		for id: int in _trader_visits.keys():
			if _trader_visits[id] + IGNORE_ROUNDS <= round_index:
				_trader_visits.erase(id)
	if _level(session) != _reach_level:
		_reach_level = _level(session)
		reach = 0
		_idle_rounds = 0
	var hero := session.player
	var hp := hero.stats.hp.current
	var busy := previous in [&"fight", &"boss", &"rest", &"heal", &"eat", &"fountain", &"quest", &"clue", &"trade",
			&"equip", &"chest", &"demolish"]
	if hero.cell == _last_cell and not busy and hp >= _last_hp:
		_still_rounds += 1
		if _still_rounds >= STUCK_ROUNDS:
			_still_rounds = 0
			_drop_goals(round_index)
	else:
		_still_rounds = 0
	if busy:
		_recent_cells.clear()
		_window_ids.clear()
		_window_cells.clear()
	else:
		_recent_cells.append(hero.cell)
		if _recent_cells.size() > LOOP_ROUNDS:
			_recent_cells.pop_front()
		if _recent_cells.size() == LOOP_ROUNDS:
			var distinct := {}
			for c: Vector2i in _recent_cells:
				distinct[c] = true
			if distinct.size() <= LOOP_CELLS:
				_recent_cells.clear()
				_drop_goals(round_index)
				_count(&"unstuck")
	_last_cell = hero.cell
	_last_hp = hp


# An idle round (nothing in its regions to do): after IDLE_ROUNDS of them it reaches one level further.
func _note_idle() -> void:
	_idle_rounds += 1
	if _idle_rounds >= IDLE_ROUNDS:
		_idle_rounds = 0
		if reach < MAX_REACH:
			reach += 1
			_frontier_goal = NO_CELL
			_count(&"reach")


# Gives up its current goals for IGNORE_ROUNDS: the frontier cell, the chased creature, every goal it walked toward
# since its last busy round.
func _drop_goals(round_index: int) -> void:
	if _frontier_goal != NO_CELL:
		_ignored_cells[_frontier_goal] = round_index + IGNORE_ROUNDS
	_frontier_goal = NO_CELL
	if _chase_id != 0:
		_ignored[_chase_id] = round_index + IGNORE_ROUNDS
		_chase_id = 0
	for id: int in _window_ids:
		_ignored[id] = round_index + IGNORE_ROUNDS
	for c: Vector2i in _window_cells:
		_ignored_cells[c] = round_index + IGNORE_ROUNDS
	_window_ids.clear()
	_window_cells.clear()


func _visited_trader(id: int, round_index: int) -> void:
	_trader_visits[id] = round_index


func _recent_trader(id: int, round_index: int) -> bool:
	return _trader_visits.has(id) and _trader_visits[id] + IGNORE_ROUNDS > round_index


# True when the boss is alive within 12 cells (the lair's fight).
func _boss_near(session: WorldSession) -> bool:
	var boss := session.boss_spawn.boss() if session.boss_spawn != null else null
	return boss != null and boss.is_alive() and Dir8.chebyshev(boss.cell, session.player.cell) <= 12


func _is_boss_fight(session: WorldSession, adjacent: Array[Entity]) -> bool:
	for e: Entity in adjacent:
		if e.boss_def != null:
			return true
	return lair_push and _boss_near(session)


# The bag items open quests need kept: COLLECT targets (their totals).
func _quest_keep(session: WorldSession) -> Dictionary:
	var out := {}
	for quest: QuestState in session.hunt.quests.states:
		if not quest.is_open() or quest.goal() != Enums.QuestGoal.COLLECT or quest.def == null:
			continue
		if quest.def.target_item != null:
			out[quest.def.target_item.id] = int(out.get(quest.def.target_item.id, 0)) + quest.total
	return out


# How many bag stacks it would sell (gear, spare Coin Sacks).
func _sellable(session: WorldSession) -> int:
	var count := 0
	var keep := _quest_keep(session)
	for stack: ItemStack in session.player.inventory.stacks():
		if stack.def.equippable() != null:
			count += 1
		elif stack.def.id == COIN_SACK and stack.count > int(keep.get(COIN_SACK, 0)):
			count += 1
	return count


# What its sales would bring (PriceBook's trader price of the gear and spare Coin Sacks, with the standard trader).
func _sellable_value(session: WorldSession) -> int:
	var value := 0
	var keep := _quest_keep(session)
	var trader_def: TraderDef = session.game.trader if session.game != null else null
	if trader_def == null:
		return 0
	for stack: ItemStack in session.player.inventory.stacks():
		if stack.def.equippable() != null:
			value += PriceBook.trader_sell_price(stack.def, trader_def) * stack.count
		elif stack.def.id == COIN_SACK:
			value += PriceBook.trader_sell_price(stack.def, trader_def) * maxi(0, stack.count - int(keep.get(COIN_SACK, 0)))
	return value


static func _count_of(hero: Entity, item_id: StringName) -> int:
	var count := 0
	for stack: ItemStack in hero.inventory.stacks():
		if stack.def != null and stack.def.id == item_id:
			count += stack.count
	return count


static func _food_count(hero: Entity) -> int:
	var count := 0
	for stack: ItemStack in hero.inventory.stacks():
		if stack.def != null and ItemUse.is_food(stack.def):
			count += stack.count
	return count


static func _nourished(hero: Entity) -> bool:
	for inst: ConditionInstance in hero.conditions.instances():
		if inst.def != null and inst.def.id == NOURISHED:
			return true
	return false


# The hero's available attack skills (not the basic attack): aimed offensive skills, in their list order.
static func _attack_skills(hero: Entity) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if hero == null or hero.skills == null:
		return out
	for skill: SkillDef in hero.skills.available():
		if skill == null or skill.is_basic or not skill.is_offensive() or skill.targeting == null:
			continue
		out.append(skill)
	return out


static func _is_area(skill: SkillDef) -> bool:
	return skill.aoe != null and not skill.aoe is SingleCellAoe


# A validated plan of [param skill] on [param foe] (a self-centred skill aims at the hero's cell); null.
static func _plan_for(session: WorldSession, skill: SkillDef, foe: Entity) -> CastPlan:
	var plan: CastPlan
	if skill.targeting.max_range == 0:
		plan = CastPlan.single(skill, session.player.cell)
	else:
		plan = CastPlan.at_entity(skill, foe)
	if not session.queries.validate_plan(plan, false).is_empty():
		return null
	return plan


# The mean of the damage preview of [param skill] by the hero on [param foe] (0 without a skill).
static func _mean(session: WorldSession, skill: SkillDef, foe: Entity) -> float:
	if skill == null or session.damage == null:
		return 0.0
	var range_of := session.damage.preview(session.player, skill, foe)
	return (range_of.x + range_of.y) * 0.5


static func _level(session: WorldSession) -> int:
	return session.hero_state.level if session.hero_state != null else 1


func _done(action: Action, kind: StringName) -> Action:
	last_kind = kind
	_count(kind)
	return action


func _count(kind: StringName) -> void:
	tally[kind] = int(tally.get(kind, 0)) + 1
