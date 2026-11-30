extends TestCase
## PassivesComponent and the Gold Fire Ward (combat_stats spec §2.30-2.32, §5.5, §8.2 items 26-27; DECISIONS G23, P6;
## README E4, E21): grants and revokes by token with their hooks, and the ward's INTERCEPT handler that spends one
## gold from the purse (DECISIONS GU3) to cancel a fire hit (DoT ticks included), with its "Warded" popup and log line.

var _fx: CombatFixture
var _hero: Entity
var _gold: ItemDef
var _ward: GoldWardPassive


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))
	_hero.inventory = Inventory.new(25)
	_gold = DB.get_def(&"item.gold") as ItemDef
	_ward = DB.get_def(&"passive.goldward") as GoldWardPassive


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


func _ids(defs: Array[PassiveDef]) -> PackedStringArray:
	var out := PackedStringArray()
	for def: PassiveDef in defs:
		out.append(String(def.id))
	return out


func _fire_hit(attacker: Entity, amount: float) -> DamageRequest:
	return CombatFixture.hit(attacker, _hero, amount, _element(&"element.fire"))


func test_grants_and_revokes_go_by_token() -> void:
	var trail: Array[String] = []
	var first := CombatRecordingPassive.make(&"passive.test_a", trail)
	var second := CombatRecordingPassive.make(&"passive.test_b", trail)
	var passives := _hero.passives
	var base_hooks := _hero.hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE)
	passives.grant(first, 7)
	passives.grant(second, 7)
	passives.grant(first, 9)
	assert_eq(_ids(passives.granted()), PackedStringArray(["passive.test_a", "passive.test_b", "passive.test_a"]))
	assert_not_null(passives.source_for(7))
	assert_true(passives.source_for(7) == passives.source_for(7), "one stable source per token")
	assert_true(passives.source_for(7) != passives.source_for(9))
	assert_null(passives.source_for(42))
	assert_eq(_hero.hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE), base_hooks + 3)
	passives.revoke(7)
	assert_eq(PackedStringArray(trail.slice(3)), PackedStringArray(["revoke passive.test_b 7",
			"revoke passive.test_a 7"]), "newest first")
	assert_eq(_ids(passives.granted()), PackedStringArray(["passive.test_a"]))
	assert_eq(_hero.hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE), base_hooks + 1, "the token's hooks went too")
	assert_null(passives.source_for(7))
	passives.revoke(7)
	passives.revoke(1234)
	assert_eq(trail.size(), 5, "unknown tokens are ignored")
	passives.clear()
	assert_eq(passives.granted().size(), 0)
	assert_eq(_hero.hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE), base_hooks)
	passives.grant(null, 3)
	assert_eq(passives.granted().size(), 0, "a null passive is ignored")


func test_dispose_drops_the_grants_without_revoking() -> void:
	var trail: Array[String] = []
	var passives := PassivesComponent.new(_hero, _fx.run)
	passives.grant(CombatRecordingPassive.make(&"passive.test_c", trail), 5)
	passives.dispose()
	assert_eq(trail, _strings(["grant passive.test_c 5"]), "no revoke: the entity is going away")
	assert_eq(passives.granted().size(), 0)
	assert_null(passives.source_for(5))


func _strings(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item: String in items:
		out.append(item)
	return out


func test_the_ward_cancels_a_fire_hit_for_one_gold() -> void:
	_hero.purse += 3
	_hero.passives.grant(_ward, 1)
	var drake := _fx.spawn_monster(Vector2i(4, 2), 40.0, {}, "Fire Drake")
	_fx.events()
	_fx.run.damage.apply(_fire_hit(drake, 8.0))
	assert_near(_hero.stats.hp.current, 50.0, 0.0001, "the hit was prevented")
	assert_eq(_hero.purse, 2, "one gold burned")
	var events := _fx.events()
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.NUMBER).size(), 0)
	var popups := CombatFixture.of_kind(events, Enums.VisualKind.POPUP)
	assert_eq(CombatFixture.popup_texts(events), PackedStringArray(["Warded", "-1 Gold"]))
	assert_eq(popups[0].tag, CombatText.POPUP_WORD)
	assert_eq(popups[0].color, CombatText.COLOR_GOLD)
	assert_eq(popups[1].tag, CombatText.POPUP_TAG)
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["Your Gold Fire Ward stops the fire. (-1 Gold)"]))
	assert_near(_fx.run.tracker.damage_taken, 0.0)


func test_the_ward_also_stops_burn_ticks() -> void:
	_hero.purse += 2
	_hero.passives.grant(_ward, 1)
	var drake := _fx.spawn_monster(Vector2i(4, 2), 40.0, {}, "Fire Drake")
	_fx.condition(_hero, &"cond.burn", 2, drake)
	_hero.conditions.tick()
	assert_near(_hero.stats.hp.current, 50.0, 0.0001, "the DoT tick was warded")
	assert_eq(_hero.purse, 1)
	_hero.conditions.tick()
	assert_eq(_hero.purse, 0, "one gold per tick, whatever the amount")
	assert_near(_hero.stats.hp.current, 50.0)


func test_the_ward_needs_gold_and_a_warded_element() -> void:
	_hero.passives.grant(_ward, 1)
	var drake := _fx.spawn_monster(Vector2i(4, 2), 40.0, {}, "Fire Drake")
	_fx.run.damage.apply(_fire_hit(drake, 5.0))
	assert_near(_hero.stats.hp.current, 45.0, 0.0001, "no gold, no ward")
	_hero.purse += 1
	_fx.run.damage.apply(CombatFixture.hit(drake, _hero, 5.0, _element(&"element.cold")))
	assert_near(_hero.stats.hp.current, 40.0, 0.0001, "cold is not warded")
	_fx.run.damage.apply(CombatFixture.hit(drake, _hero, 5.0, null))
	assert_near(_hero.stats.hp.current, 35.0, 0.0001, "nor is element-less damage")
	assert_eq(_hero.purse, 1)
	assert_true(_ward.wards(_element(&"element.fire")))
	assert_false(_ward.wards(null))


func test_a_ward_without_an_element_wards_everything() -> void:
	var any_ward := GoldWardPassive.new()
	any_ward.id = &"passive.test_anyward"
	any_ward.display_name = "Gold Ward"
	any_ward.gold_item = _gold
	_hero.purse += 5
	_hero.passives.grant(any_ward, 2)
	_fx.events()
	_fx.run.damage.apply(CombatFixture.hit(null, _hero, 5.0, null))
	_fx.run.damage.apply(CombatFixture.hit(null, _hero, 5.0, _element(&"element.cold")))
	assert_near(_hero.stats.hp.current, 50.0)
	assert_eq(_hero.purse, 3)
	assert_eq(CombatFixture.log_texts(_fx.events())[0], "Your Gold Ward stops the hit. (-1 Gold)")


func test_revoking_the_ward_removes_its_handler() -> void:
	_hero.purse += 3
	var before := _hero.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE)
	_hero.passives.grant(_ward, 4)
	assert_eq(_hero.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE), before + 1)
	_hero.passives.revoke(4)
	assert_eq(_hero.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE), before)
	_fx.run.damage.apply(_fire_hit(null, 5.0))
	assert_near(_hero.stats.hp.current, 45.0, 0.0001, "unequipped: the fire lands")
	assert_eq(_hero.purse, 3)


func test_the_ward_intercepts_before_guarded() -> void:
	_hero.purse += 1
	_fx.condition(_hero, &"cond.shield", 5, _hero)
	_hero.passives.grant(_ward, 1)
	var absorbed: Array[float] = []
	var watch := func(ctx: Object) -> void:
		absorbed.append((ctx as DamageContext).absorbed)
	_hero.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.OBSERVE, watch)
	_fx.events()
	_fx.run.damage.apply(_fire_hit(null, 3.0))
	assert_eq(_hero.purse, 0, "the ward spends gold even on a hit the guard would block")
	assert_eq(absorbed.size(), 0, "the dispatch stopped at the INTERCEPT cancel")
	assert_false(CombatFixture.popup_texts(_fx.events()).has("Blocked"))
