extends TestCase
## Milestone 20 step 4, particles (DECISIONS JU10, JU11, JU17; ARCHITECTURE §39.5; UI_DESIGN 32.5, 32.6, 32.8): the
## burst files, PixelBurst's counts by the Particles setting (Full, Reduced without the ambient bursts, Off none), the
## 600 budget (a new burst is trimmed, never the oldest), whole pixels, the hit-stop holding the world's particles but
## not the flights; ReplayBursts' table; the replay throwing its bursts as the visuals land (never at Instant or in a
## skip) and flying the hero's pickups and XP; and on the real dungeon scene, the flights to the HUD: the gold row shows
## the true value after the coins land, a save written mid-flight holds the true value, the XP bar fills when the orbs
## land, an item bumps the Bag button, Off shows the values at once, the next batch shows what still flies.
## PixelBurst is stepped by hand (advance) and seeded, so no frame timing decides a result (docs/status/test_gate.md).

const SettingsScript := preload("res://scripts/game/settings.gd")
const FRAME := 1.0 / 60.0

var _bursts: Array[PixelBurst] = []
var _fx: RunFixture = null
var _players: Array[ReplayPlayer] = []
var _stage: PlayStage = null
var _old_particles: Variant = null


func before_each() -> void:
	_old_particles = Settings.get_value(Settings.PARTICLES)


func after_each() -> void:
	for node: PixelBurst in _bursts:
		if is_instance_valid(node):
			node.free()
	_bursts.clear()
	for player: ReplayPlayer in _players:
		if is_instance_valid(player):
			player.free()
	_players.clear()
	if _fx != null:
		_fx.dispose()
		_fx = null
	if _stage != null:
		_stage.dispose()
		_stage = null
		DisplayScale.refresh()
	Settings.set_value(Settings.PARTICLES, _old_particles)
	await wait_frames(1)


# A burst node outside the tree, seeded, at [param level].
func _burst_node(level: int = PixelBurst.AMOUNT_FULL) -> PixelBurst:
	var node := PixelBurst.new()
	node.set_seed(7)
	node.set_amount(level)
	_bursts.append(node)
	return node


# --- The burst files -----------------------------------------------------------------------------------------------


func test_every_burst_the_code_throws_has_its_file() -> void:
	var ids := PixelBurst.burst_ids()
	var needed: Array[StringName] = [ReplayBursts.SPARKS, ReplayBursts.BLOOD, ReplayBursts.BLOOD_GREEN, ReplayBursts.BONE,
		ReplayBursts.SLIME, ReplayBursts.DUST, ReplayBursts.EMBERS, ReplayBursts.FROST, ReplayBursts.SPARK_ARC,
		ReplayBursts.BUBBLES, ReplayBursts.MOTES_HOLY, ReplayBursts.WISPS_DARK, ReplayBursts.ARCANE, ReplayBursts.HEAL,
		ReplayBursts.LEVEL_UP, ReplayBursts.LEVEL_UP_RING, ReplayBursts.LOOT_GLINT, ReplayBursts.CHEST_OPEN,
		ReplayBursts.CHEST_GOLD, ReplayBursts.COINS, ReplayBursts.XP_ORBS, ReplayBursts.ITEM_ICON,
		ReplayBursts.STAIRS_MOTES, ReplayBursts.TORCH_EMBERS, ReplayBursts.CONFETTI]
	for body: StringName in ReplayBursts.DEATH_BODIES:
		needed.append(StringName(ReplayBursts.DEATH_PREFIX + String(body)))
	for table: Dictionary in [ReplayBursts.HITS, ReplayBursts.ELEMENTS, ReplayBursts.TICKS, ReplayBursts.TRAPS,
			ReplayBursts.CONDITIONS]:
		for value: StringName in table.values():
			needed.append(value)
	for burst_id: StringName in needed:
		assert_true(ids.has(burst_id), "%s has data/fx/bursts/%s.tres" % [burst_id, burst_id])
	for burst_id: StringName in ids:
		var def := PixelBurst.burst(burst_id)
		assert_not_null(def, "%s loads" % burst_id)
		if def == null:
			continue
		assert_eq(def.id, burst_id, "the file names its burst")
		assert_true(def.size == 1 or def.size == 2, "%s: squares of 1 or 2 pixels" % burst_id)
		assert_true(def.count.x >= 1 and def.count.x <= def.count.y, "%s: a count range" % burst_id)
		assert_true(def.life.x > 0.0 and def.life.x <= def.life.y, "%s: a life range" % burst_id)
		assert_false(def.colors.is_empty(), "%s: palette colours" % burst_id)
		for color: Color in def.colors:
			assert_eq(color.a, 1.0, "%s: opaque colours, no blending" % burst_id)
	assert_eq(PixelBurst.burst(&"confetti").count, Vector2i(60, 60), "UI_DESIGN 32.5: confetti 60")
	assert_eq(PixelBurst.burst(&"level_up").count, Vector2i(40, 40), "a pillar of 40")
	assert_eq(PixelBurst.burst(&"arcane").count, Vector2i(12, 12), "a ring of 12")


func test_an_unknown_burst_is_a_programmer_error() -> void:
	expect_errors(1)
	assert_null(PixelBurst.burst(&"no_such_burst"))


# --- Counts, the setting and the budget ------------------------------------------------------------------------------


func test_counts_follow_the_particles_setting() -> void:
	var full := _burst_node(PixelBurst.AMOUNT_FULL)
	var reduced := _burst_node(PixelBurst.AMOUNT_REDUCED)
	var off := _burst_node(PixelBurst.AMOUNT_OFF)
	assert_eq(full.emit(&"arcane", Vector2(100, 100)), 12, "Full: the ring's 12")
	assert_eq(reduced.emit(&"arcane", Vector2(100, 100)), 6, "Reduced: half")
	assert_eq(off.emit(&"arcane", Vector2(100, 100)), 0, "Off: none")
	assert_eq(full.world_count(), 12)
	assert_eq(reduced.world_count(), 6)
	assert_eq(off.live_count(), 0, "Off draws none")
	for _i in 20:
		var n := full.emit(&"sparks", Vector2.ZERO)
		assert_true(n >= 6 and n <= 10, "Full sparks 6-10: %d" % n)
		var half := reduced.emit(&"sparks", Vector2.ZERO)
		assert_true(half >= 3 and half <= 5, "Reduced sparks 3-5: %d" % half)
	assert_eq(full.emit(&"stairs_motes", Vector2.ZERO), 1, "an ambient mote at Full")
	assert_eq(reduced.emit(&"stairs_motes", Vector2.ZERO), 0, "Reduced: no ambient motes")
	assert_eq(off.emit(&"stairs_motes", Vector2.ZERO), 0)
	assert_eq(full.emit(&"arcane", Vector2.ZERO, Vector2.ZERO, Color.WHITE, 0.5), 6, "an amount scales the count")


func test_a_pillar_starts_over_its_duration() -> void:
	var node := _burst_node()
	assert_eq(node.emit(&"level_up", Vector2(50, 50)), 40, "40 motes planned")
	assert_eq(node.world_count(), 0, "none at once")
	node.advance(0.4)
	assert_true(node.world_count() >= 19 and node.world_count() <= 21, "about half after 0.4 s: %d" % node.world_count())
	node.advance(0.41)
	assert_eq(node.pending_count(), 0, "all started after 0.8 s")


func test_the_budget_trims_a_new_burst_never_the_oldest() -> void:
	var node := _burst_node()
	var first := node.emit(&"sparks", Vector2(10, 10))
	while node.live_count() < PixelBurst.BUDGET:
		if node.emit(&"confetti", Vector2(50, 50)) == 0:
			break
	assert_eq(node.live_count(), PixelBurst.BUDGET, "full at 600")
	assert_eq(node.emit(&"blood", Vector2.ZERO), 0, "a new burst past the budget is trimmed to nothing")
	assert_false(node.fly(&"coins", Vector2.ZERO, Vector2(900, 30), func() -> void: pass, 5), "and nothing flies")
	var sparks := 0
	for burst_id: StringName in node.particle_bursts():
		if burst_id == &"sparks":
			sparks += 1
	assert_eq(sparks, first, "the oldest burst keeps every particle")
	assert_true(node.live_count() <= PixelBurst.BUDGET)


func test_off_drops_everything_and_lands_the_flights() -> void:
	var node := _burst_node()
	var landed := [0]
	node.emit(&"sparks", Vector2.ZERO)
	assert_true(node.fly(&"coins", Vector2.ZERO, Vector2(900, 30), func() -> void: landed[0] += 1, 4))
	node.set_amount(PixelBurst.AMOUNT_OFF)
	assert_eq(node.live_count(), 0, "no particle left")
	assert_eq(landed[0], 1, "the flight landed at once (the HUD shows its value)")
	assert_false(node.fly(&"coins", Vector2.ZERO, Vector2(900, 30), func() -> void: pass, 4), "Off: nothing flies")


func test_particles_sit_on_whole_pixels() -> void:
	var node := _burst_node()
	node.emit(&"embers", Vector2(100.3, 50.7))
	node.emit(&"bubbles", Vector2(40.5, 20.5))
	node.emit(&"blood", Vector2(70.25, 90.75), Vector2(1, 0))
	for step in 9:
		node.advance(0.017 + step * 0.003)
		for at: Vector2 in node.drawn_positions():
			assert_eq(at, at.floor(), "a whole pixel")


func test_a_hold_freezes_the_world_but_not_the_flights() -> void:
	var node := _burst_node()
	node.emit(&"sparks", Vector2(100, 100), Vector2(1, 0))
	assert_true(node.fly(&"coins", Vector2(100, 100), Vector2(900, 30), func() -> void: pass, 5))
	node.advance(0.05)
	node.set_held(true)
	var before := node.drawn_positions()
	var flying := node.flight_positions()
	node.advance(0.05)
	assert_eq(node.drawn_positions(), before, "the hit-stop holds the world's particles")
	assert_ne(node.flight_positions(), flying, "the flights to the HUD fly on")
	node.set_held(false)
	node.advance(0.05)
	assert_ne(node.drawn_positions(), before, "released, they move again")


func test_a_flight_lands_once_on_its_target() -> void:
	var node := _burst_node()
	var landed := [0]
	var target := Vector2(880, 40)
	assert_true(node.fly(&"coins", Vector2(200, 300), target, func() -> void: landed[0] += 1, 8))
	assert_eq(node.live_count(), 8, "eight coins in the air")
	assert_eq(landed[0], 0, "never during the call")
	node.advance(0.3)
	assert_eq(landed[0], 0, "not before 0.35 s")
	var last := Vector2.ZERO
	for _i in 60:
		node.advance(FRAME)
		var points := node.flight_positions()
		if not points.is_empty():
			last = points[points.size() - 1]
	assert_eq(landed[0], 1, "the first landing calls back, once")
	assert_eq(node.flights_in_flight(), 0, "every coin landed within 0.35-0.55 s plus 0.03 s apart")
	# QUAD in: a coin covers its last stretch fastest, so its last drawn frame is still on the way in.
	var whole := Vector2(200, 300).distance_to(target)
	assert_true(last.distance_to(target) < whole * 0.2, "the last coin came down on the target (%s)" % last)


# --- ReplayBursts ----------------------------------------------------------------------------------------------------


func test_the_table_picks_bursts_by_body_element_and_kind() -> void:
	var hit := VisualEvent.shake(5, Vector2i(1, 1), Vector2i(2, 1), false)
	hit.target_id = 4
	for body: StringName in ReplayBursts.HITS:
		hit.body = body
		assert_eq(ReplayBursts.hit_burst(hit), ReplayBursts.HITS[body], "a hit on %s" % body)
	hit.body = &"armour"
	assert_eq(ReplayBursts.hit_burst(hit), &"sparks", "armour sparks")
	hit.element = &"fire"
	assert_eq(ReplayBursts.hit_burst(hit), &"embers", "a fire hit burns, whatever the body")
	hit.element = &"slashing"
	assert_eq(ReplayBursts.hit_burst(hit), &"sparks", "a physical spell hits as the body")
	var tick := VisualEvent.shake(5)
	tick.element = &"poison"
	assert_eq(ReplayBursts.hit_burst(tick), &"bubbles", "a poison tick")
	assert_near(ReplayBursts.amount_of(tick), ReplayBursts.TICK_AMOUNT, 0.0001)
	var crit := VisualEvent.shake(5, Vector2i(1, 1), Vector2i(2, 1), true)
	crit.target_id = 4
	assert_near(ReplayBursts.amount_of(crit), ReplayBursts.CRIT_AMOUNT, 0.0001)
	var death := VisualEvent.death(5, false)
	death.body = &"bone"
	assert_eq(ReplayBursts.death_burst(death), &"death_bone", "the undead rise as wisps")
	death.body = &"dragonish"
	assert_eq(ReplayBursts.death_burst(death), &"death_flesh", "an unknown body dies as flesh")
	assert_eq(ReplayBursts.death_burst(VisualEvent.death(5, true)), &"dust", "a corpse falls in dust")
	var cast := VisualEvent.cast(5, Vector2i(1, 1), Vector2i(4, 1), &"skill.fireball")
	cast.element = &"cold"
	assert_eq(ReplayBursts.cast_burst(cast), &"frost")
	cast.element = &""
	assert_eq(ReplayBursts.cast_burst(cast), &"arcane", "no element: arcane")
	var buff := VisualEvent.cast(5, Vector2i(1, 1), Vector2i(1, 1), &"skill.might")
	assert_eq(ReplayBursts.cast_burst(buff), &"", "a self buff shows its aura instead")
	var trap := VisualEvent.popup(5, Vector2i(1, 1), "Blade trap")
	trap.tag = Traps.FIRED_TAG
	trap.def_id = &"trap.net"
	assert_eq(ReplayBursts.popup_burst(trap), &"trap_net")
	var xp := VisualEvent.popup(5, Vector2i(1, 1), "+8 XP")
	xp.tag = CombatText.POPUP_XP
	assert_eq(ReplayBursts.xp_of(xp), 8)
	assert_eq(ReplayBursts.coin_count(1), 3)
	assert_eq(ReplayBursts.coin_count(25), 7)
	assert_eq(ReplayBursts.coin_count(5000), 12, "3 to 12 coins by the amount")
	assert_eq(ReplayBursts.orb_count(1), 3)
	assert_eq(ReplayBursts.orb_count(400), 8, "3 to 8 orbs by the XP")
	assert_near(ReplayBursts.area_share(9), 1.0 / 3.0, 0.0001, "an area throws about three bursts in all")


# --- The replay on a recording stage ---------------------------------------------------------------------------------


func _arena() -> Entity:
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(4, 4))
	return _fx.spawn(&"enemy.goblin", Vector2i(5, 4))


func _opening() -> VisualBatch:
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	var opening := VisualBatch.new()
	var hero := _fx.run.player
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	opening.events.append_array(setup.events)
	return opening


func _player(stage: ReplayRecordingStage) -> ReplayPlayer:
	var player := ReplayPlayer.new()
	player.manual_clock = true
	player.bind_stage(stage, _fx.run)
	_players.append(player)
	return player


func _settle(player: ReplayPlayer, stage: ReplayRecordingStage) -> void:
	var frames := 0
	while (player.is_busy() or player.pending_batches() > 0) and frames < 600:
		stage.now += FRAME
		player.advance(FRAME)
		frames += 1


static func _batch(actor: int, events: Array[VisualEvent]) -> VisualBatch:
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([actor])
	batch.events.append_array(events)
	return batch


# The hero's blow on [param victim] with its body [param body], killing it when [param kill] (a corpse when
# [param corpse]).
static func _blow(hero: Entity, victim: Entity, body: StringName, kill: bool, corpse: bool) -> VisualEvent:
	var lunge := VisualEvent.lunge(hero.id, hero.cell, victim.cell)
	var shake := VisualEvent.shake(victim.id, hero.cell, victim.cell, false)
	shake.target_id = hero.id
	shake.body = body
	lunge.impacts.append(shake)
	if kill:
		var death := VisualEvent.death(victim.id, corpse)
		death.body = body
		lunge.impacts.append(death)
	return lunge


func test_a_hit_and_a_vanishing_kill_throw_their_bursts_as_they_land() -> void:
	var goblin := _arena()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage)
	player.play(_opening())
	_settle(player, stage)
	stage.calls.clear()
	player.play(_batch(hero.id, [_blow(hero, goblin, &"humanoid", true, false)]))
	_settle(player, stage)
	var bursts := stage.calls_of(&"burst")
	# Milestone 21 step 4 (DECISIONS MJ5): the hit's blood is the world's to throw by the Blood setting (a bleed).
	var bleeds := stage.calls_of(&"bleed")
	assert_eq(bleeds.size(), 1, "the hit's blood")
	assert_eq(stage.burst_ids(), [&"death_humanoid"] as Array[StringName], "then the death")
	if bursts.size() < 1 or bleeds.size() < 1:
		return
	assert_eq(bleeds[0]["id"], goblin.id, "on the victim")
	assert_eq(bleeds[0]["direction"], Vector2(1, 0), "along the blow")
	assert_true(bleeds[0]["droplets"], "with its droplets at the Normal speed")
	var shake_at: float = stage.calls_of(&"recoil")[0]["at"]
	assert_near(float(bleeds[0]["at"]), shake_at, 0.0001, "the hit's blood lands with its recoil")
	var flash_at: float = stage.calls_of(&"kill_flash")[0]["at"]
	var timings := VisualTimings.defaults()
	assert_true(float(bursts[0]["at"]) >= flash_at + timings.kill_flash - FRAME,
			"the family burst as the dissolve starts, after the kill flash")


func test_a_corpse_falls_in_dust() -> void:
	var goblin := _arena()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage)
	player.play(_opening())
	_settle(player, stage)
	stage.calls.clear()
	player.play(_batch(hero.id, [_blow(hero, goblin, &"flesh", true, true)]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"bleed").size(), 1, "the blow's blood (milestone 21 step 4: a bleed)")
	assert_eq(stage.burst_ids(), [&"dust"] as Array[StringName])


func test_the_instant_speed_and_a_skip_throw_nothing() -> void:
	var goblin := _arena()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	stage.fly_result = true
	var player := _player(stage)
	player.play(_opening())
	_settle(player, stage)
	stage.calls.clear()
	player.play(_batch(hero.id, [_blow(hero, goblin, &"humanoid", true, false)]))
	player.skip_to_end()
	assert_eq(stage.calls_of(&"burst").size(), 0, "a skip throws nothing")
	for bleed: Dictionary in stage.calls_of(&"bleed"):
		assert_false(bleed["droplets"], "a skip's blood throws no droplets (its decals land at once)")
	player.set_animation_speed(0.0)
	var second := _fx.spawn(&"enemy.goblin", Vector2i(3, 4))
	_fx.run.recorder.take_batch()
	player.play(_batch(hero.id, [_blow(hero, second, &"humanoid", true, false), _gold(hero, 7)]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"burst").size(), 0, "nor the Instant speed")
	assert_eq(stage.calls_of(&"fly").size(), 0, "and nothing flies: the HUD shows the values at once")


# A PICKUP of [param amount] gold by [param taker] from its own cell.
func _gold(taker: Entity, amount: int) -> VisualEvent:
	var def := DB.item(&"item.gold")
	var ev := VisualEvent.pickup(taker.id, def.icon, amount, "+%d Gold" % amount, 0, def.id, CombatText.COLOR_GOLD)
	ev.from = taker.cell + Vector2i(0, 1)
	return ev


func test_the_hero_s_pickups_and_xp_fly_to_the_hud() -> void:
	var goblin := _arena()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	stage.fly_result = true
	var player := _player(stage)
	var started: Array[Array] = []
	var landed: Array[Array] = []
	player.flight_started.connect(func(id: int, kind: StringName, amount: int) -> void: started.append([id, kind, amount]))
	player.flight_landed.connect(func(id: int, kind: StringName, amount: int) -> void: landed.append([id, kind, amount]))
	player.play(_opening())
	_settle(player, stage)
	var sword := DB.item(&"it.longsword")
	var item := VisualEvent.pickup(hero.id, sword.icon, 1, "Long Sword", 0, sword.id, Color.WHITE)
	item.from = hero.cell
	var xp := VisualEvent.popup(goblin.id, goblin.cell, "+20 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	player.play(_batch(hero.id, [_gold(hero, 25), item, xp]))
	_settle(player, stage)
	var by_kind := {}
	for entry: Dictionary in stage.calls_of(&"fly"):
		by_kind[entry["kind"]] = entry
	assert_eq(by_kind.size(), 3, "gold, the item and the XP fly")
	if by_kind.size() < 3:
		return
	var coins: Dictionary = by_kind[ReplayBursts.FLY_GOLD]
	assert_eq([coins["burst"], coins["count"]], [ReplayBursts.COINS, ReplayBursts.coin_count(25)], "25 gold: 7 coins")
	assert_eq(coins["cell"], hero.cell + Vector2i(0, 1), "from the pile")
	var bag: Dictionary = by_kind[ReplayBursts.FLY_BAG]
	assert_eq(bag["burst"], ReplayBursts.ITEM_ICON)
	assert_eq(bag["texture"], sword.icon, "the PICKUP's icon flies")
	var orbs: Dictionary = by_kind[ReplayBursts.FLY_XP]
	assert_eq([orbs["burst"], orbs["count"]], [ReplayBursts.XP_ORBS, ReplayBursts.orb_count(20)], "20 XP: 7 orbs")
	assert_eq(orbs["cell"], goblin.cell, "the orbs leave the body")
	assert_eq(started.size(), 3)
	assert_eq(landed.size(), 0, "nothing landed yet")
	stage.land_flights()
	assert_eq(landed, started, "each flight lands once, with its id, kind and amount")
	for flight: Array in started:
		if flight[1] == ReplayBursts.FLY_GOLD:
			assert_eq(flight[2], 25, "the gold it carries")


func test_another_taker_s_pickup_does_not_fly() -> void:
	var goblin := _arena()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	stage.fly_result = true
	var player := _player(stage)
	player.play(_opening())
	_settle(player, stage)
	player.play(_batch(hero.id, [_gold(goblin, 5)]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"fly").size(), 0, "the HUD shows the hero's purse only")


# --- The real dungeon scene: flights to the HUD ----------------------------------------------------------------------


# A stage on an open arena with the hero on (4, 3) and [param stacks] in a pile east of it ([param exit]: on the exit
# door).
func _pile_stage(stacks: Array[ItemStack], exit: bool = false) -> Entity:
	_stage = PlayStage.make(tree)
	_stage.open_arena(9, 7, Vector2i(4, 3))
	if exit:
		_stage.spawn(&"prop.exit", Vector2i(5, 3))
	return _stage.spawn(&"prop.pile", Vector2i(5, 3), {"pile": stacks})


# Advances the replay a frame at a time until a flight is in the air (true) or [param seconds] passed.
func _until_flying(seconds: float = 2.0) -> bool:
	var steps := 0
	while _stage.ctx.hud.flights_pending() == 0 and steps * FRAME < seconds:
		_stage.advance(FRAME)
		steps += 1
	return _stage.ctx.hud.flights_pending() > 0


func test_the_gold_row_shows_the_true_value_after_the_coins_land() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var gold := DB.item(&"item.gold")
	_pile_stage([ItemStack.new(gold, 12)] as Array[ItemStack])
	var header := _stage.ctx.hud.sidebar().header()
	var before := _stage.run.purse()
	_stage.tap(KEY_RIGHT)
	assert_true(_until_flying(), "the coins fly")
	var bursts := _stage.ctx.world.bursts()
	var gained := _stage.run.purse() - before
	assert_true(gained >= 12, "the run holds the gold at once (%d)" % gained)
	assert_eq(header.shown_gold(), before, "the row waits for the coins")
	assert_eq(header.gold_held(), gained)
	assert_true(bursts.flights_in_flight() >= 1)
	bursts.advance(1.0)
	assert_eq(_stage.ctx.hud.flights_pending(), 0, "landed")
	# Milestone 21 step 1 (UI_DESIGN 33.2): the number hops as its count starts (HOP kick, its drawing only).
	var hop := UiSpring.find(header.gold_label(), UiMotion.SPRING_CHANNEL)
	assert_not_null(hop, "the gold number hops")
	if hop != null:
		assert_eq(hop.preset, UiSpring.Preset.HOP)
		assert_true(hop.is_live() and hop.velocity.y < 0.0, "upward")
	assert_eq(header.gold_held(), 0)
	assert_eq(header.gold_target(), _stage.run.purse())
	assert_true(await wait_until(func() -> bool: return header.shown_gold() == _stage.run.purse(), 3.0),
			"the row counts up to the true value: %d of %d" % [header.shown_gold(), _stage.run.purse()])
	assert_eq(header.texts()["gold"], "Gold %d" % _stage.run.purse())


func test_a_save_mid_flight_writes_the_true_value() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var gold := DB.item(&"item.gold")
	_pile_stage([ItemStack.new(gold, 30)] as Array[ItemStack], true)
	var header := _stage.ctx.hud.sidebar().header()
	var treasury := _stage.run.profile.gold
	var before := _stage.run.purse()
	_stage.tap(KEY_RIGHT)
	assert_true(_until_flying(), "the coins fly")
	assert_true(_stage.run.is_on_exit(), "the hero stands on the exit door")
	assert_eq(header.shown_gold(), before, "mid-flight the row still shows the old purse")
	_stage.finish_replay()
	assert_eq(_stage.run.request_leave(), "")
	var outcome := _stage.run.confirm_leave()
	assert_true(outcome.ok, outcome.error)
	assert_false(_stage.sink.commits.is_empty(), "the leave saved")
	if _stage.sink.commits.is_empty():
		return
	var saved: PlayerProfile = _stage.sink.commits[_stage.sink.commits.size() - 1]["profile"]
	assert_true(saved.gold >= treasury + before + 30, "the save holds the purse with the flying gold (%d)" % saved.gold)


func test_xp_orbs_fill_the_bar_when_they_land() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	_stage = PlayStage.make(tree)
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var rat := _stage.spawn(&"enemy.rat2", Vector2i(5, 3))
	rat.stats.hp.set_current(1.0)
	_stage.run.profile.xp = 0
	_stage.ctx.hud.refresh()
	var bar := _stage.ctx.hud.sidebar().vitals().xp_bar()
	# A blow may miss (the dodge stream): strike until the rat dies, the earlier rounds played through.
	for _i in 8:
		_stage.tap(KEY_RIGHT)
		if not rat.is_alive():
			break
		_stage.finish_replay()
	assert_false(rat.is_alive(), "the rat died")
	assert_true(_stage.run.profile.xp > 0, "the kill gave XP")
	assert_eq(_stage.run.profile.level, 1, "no level-up (the beat fills the bar its own way)")
	assert_true(_until_flying(3.0), "the orbs fly")
	assert_eq(_stage.ctx.hud.held_xp(), _stage.run.profile.xp, "the bar waits for the orbs")
	assert_near(bar.current, 0.0, 0.0001, "the bar still shows 0")
	assert_eq(int(_stage.ctx.hud.shown_state()["xp"]), _stage.run.profile.xp, "the replayed picture has it")
	_stage.ctx.world.bursts().advance(1.0)
	assert_eq(_stage.ctx.hud.held_xp(), 0)
	assert_near(bar.current, float(_stage.run.profile.xp), 0.0001, "the bar fills when they land")


func test_an_item_lands_in_the_bag_with_a_bump() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	_pile_stage([ItemStack.new(DB.item(&"it.longsword"), 1)] as Array[ItemStack])
	var commands := _stage.ctx.hud.sidebar().commands()
	_stage.tap(KEY_RIGHT)
	assert_true(_until_flying(), "the sword flies to the Bag button")
	assert_false(commands.is_bumped(CommandButtons.COMMAND_BAG))
	_stage.ctx.world.bursts().advance(1.0)
	# Milestone 21 step 1 (UI_DESIGN 33.2): a KNOCK 2 down of the button's drawing (0 2 1 0), never its position.
	assert_true(commands.is_bumped(CommandButtons.COMMAND_BAG), "the button is knocked on landing")
	var spring := UiSpring.find(commands.button(CommandButtons.COMMAND_BAG), UiMotion.SPRING_CHANNEL)
	assert_not_null(spring, "on its drawing's spring")
	if spring != null:
		assert_true(spring.is_live())
		assert_eq(spring.preset, UiSpring.Preset.KNOCK)
		assert_near(spring.velocity.y, UiSpring.knock_kick(CommandButtons.BUMP_PIXELS), 0.001, "a 2-px knock down")
	assert_eq(commands.button(CommandButtons.COMMAND_BAG).position.y, 0.0, "the click target stays")
	assert_true(await wait_until(func() -> bool: return not commands.is_bumped(CommandButtons.COMMAND_BAG), 2.0),
			"and comes back")


func test_particles_off_shows_the_values_at_once() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_OFF)
	var gold := DB.item(&"item.gold")
	_pile_stage([ItemStack.new(gold, 12)] as Array[ItemStack])
	assert_eq(_stage.ctx.world.bursts().amount_level(), PixelBurst.AMOUNT_OFF, "the setting reached the world")
	var header := _stage.ctx.hud.sidebar().header()
	_stage.tap(KEY_RIGHT)
	_stage.advance(2.0)
	assert_eq(_stage.ctx.hud.flights_pending(), 0, "nothing flies")
	assert_eq(_stage.ctx.world.bursts().live_count(), 0, "Off draws none")
	assert_eq(header.shown_gold(), _stage.run.purse(), "the row shows the purse at once")


func test_the_next_batch_shows_what_still_flies() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var gold := DB.item(&"item.gold")
	_pile_stage([ItemStack.new(gold, 12)] as Array[ItemStack])
	var header := _stage.ctx.hud.sidebar().header()
	_stage.tap(KEY_RIGHT)
	assert_true(_until_flying(), "the coins fly")
	_stage.finish_replay()
	assert_eq(_stage.ctx.hud.flights_pending(), 1, "still in the air after the replay caught up")
	_stage.tap(KEY_RIGHT)
	_stage.advance(FRAME)
	assert_eq(_stage.ctx.hud.flights_pending(), 0, "the next batch released it")
	assert_eq(header.gold_held(), 0)
	assert_eq(header.gold_target(), _stage.run.purse(), "the row heads for the true value")


func test_the_particles_setting_reaches_the_world() -> void:
	_stage = PlayStage.make(tree)
	var bursts := _stage.ctx.world.bursts()
	for level: int in [Settings.PARTICLES_REDUCED, Settings.PARTICLES_OFF, Settings.PARTICLES_FULL]:
		Settings.set_value(Settings.PARTICLES, level)
		assert_eq(bursts.amount_level(), level, "Particles %d" % level)
	Settings.set_value(Settings.PARTICLES, 9)
	assert_eq(int(Settings.get_value(Settings.PARTICLES)), Settings.PARTICLES_FULL, "clamped to Full")
