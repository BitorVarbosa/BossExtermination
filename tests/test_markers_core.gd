extends TestCase
## The world map's memory, MapMarkers (BE phase B5; GDD §14.1, §14.3, §14.9, §18.6): first sight adds the markers of
## what the map remembers (POIs, structures, chests, piles) and never creatures; mapping adds them unseen; a despawn in
## view removes a marker, out of view it waits for the cell to be seen again; states, labels and the dirty flag.

var _pf: PoisFixture


func after_each() -> void:
	if _pf != null:
		_pf.dispose()
	_pf = null


func test_first_sight_remembers_pois_and_never_creatures() -> void:
	_pf = PoisFixture.make()
	var fountain := _pf.add_poi(&"poi.fountain", Vector2i(12, 4), Enums.SiteKind.FOUNTAIN)
	var clue := _pf.add_poi(&"poi.clue_open_grave", Vector2i(14, 4), Enums.SiteKind.CLUE_SITE)
	var rat := _pf.fx.spawn(&"enemy.rat2", Vector2i(13, 8))
	var markers := MapMarkers.new()
	markers.boss_id = &"boss.morvath"
	var added := markers.note_seen([fountain, rat, clue, _pf.run.player] as Array[Entity], 7)
	assert_eq(added.size(), 2, "the fountain and the clue site, never the rat or the hero")
	var drop := markers.of_entity(fountain.id)
	assert_eq(drop.kind, MapMarker.Kind.FOUNTAIN)
	assert_eq(drop.category, Enums.MapCategory.FOUNTAINS)
	assert_eq(drop.state, MapMarker.STATE_READY)
	assert_eq(drop.seen_round, 7)
	assert_false(drop.hunt)
	var grave := markers.of_entity(clue.id)
	assert_eq(grave.kind, MapMarker.Kind.CLUE_SITE)
	assert_true(grave.hunt, "Morvath's clue site joins The Hunt")
	assert_eq(grave.category, Enums.MapCategory.HUNT)
	assert_eq(grave.state, MapMarker.STATE_UNINSPECTED)
	assert_null(markers.of_entity(rat.id))
	assert_eq(markers.note_seen([fountain] as Array[Entity], 9).size(), 0, "seen once")
	assert_eq(markers.of_entity(fountain.id).seen_round, 7)


func test_a_clue_site_of_another_boss_is_no_hunt_marker() -> void:
	_pf = PoisFixture.make()
	var clue := _pf.add_poi(&"poi.clue_bone_cairn", Vector2i(14, 4), Enums.SiteKind.CLUE_SITE)
	var markers := MapMarkers.new()
	markers.boss_id = &"boss.glacius"
	markers.note_seen([clue] as Array[Entity], 1)
	assert_false(markers.of_entity(clue.id).hunt)


func test_mapping_adds_unseen_markers_that_sight_upgrades() -> void:
	_pf = PoisFixture.make()
	var trader := _pf.add_poi(&"poi.trader", Vector2i(12, 4), Enums.SiteKind.TRADER)
	var markers := MapMarkers.new()
	var mapped := markers.note_mapped([trader] as Array[Entity])
	assert_eq(mapped.size(), 1)
	var coin := markers.of_entity(trader.id)
	assert_true(coin.mapped)
	assert_eq(coin.seen_round, -1, "mapped, not seen: first-sight lines wait (GDD §14.7)")
	assert_eq(coin.category, Enums.MapCategory.TRADERS)
	assert_eq(markers.note_seen([trader] as Array[Entity], 3).size(), 1, "the first real sight still counts")
	assert_false(coin.mapped)
	assert_eq(coin.seen_round, 3)


func test_piles_leave_in_view_and_wait_out_of_view() -> void:
	_pf = PoisFixture.make()
	var bread: Array[ItemStack] = [ItemStack.new(DB.item(&"it.bread"), 1)]
	var pile := ItemPiles.drop(_pf.run, Vector2i(7, 3), bread)
	var other: Array[ItemStack] = [ItemStack.new(DB.item(&"it.bread"), 2)]
	var far := ItemPiles.drop(_pf.run, Vector2i(15, 10), other)
	var markers := MapMarkers.new()
	markers.note_seen([pile, far] as Array[Entity], 2)
	assert_eq(markers.of_entity(pile.id).kind, MapMarker.Kind.PILE)
	assert_eq(markers.of_entity(pile.id).category, Enums.MapCategory.CHESTS)
	assert_eq(markers.note_mapped([far] as Array[Entity]).size(), 0, "piles are never mapped")
	markers.note_despawned(pile, true)
	assert_null(markers.of_entity(pile.id), "picked up in view: gone at once")
	markers.note_despawned(far, false)
	var stale := markers.of_entity(far.id)
	assert_not_null(stale, "gone out of view: remembered")
	assert_true(stale.stale)
	markers.note_visible(func(_c: Vector2i) -> bool: return false)
	assert_not_null(markers.of_entity(far.id), "its cell not seen yet")
	markers.note_visible(func(c: Vector2i) -> bool: return c == Vector2i(15, 10))
	assert_null(markers.of_entity(far.id), "seen gone")


func test_marks_of_their_own_states_and_dirty() -> void:
	var markers := MapMarkers.new()
	assert_false(markers.take_dirty())
	var circle := markers.add_mark(MapMarker.Kind.INTEL_CIRCLE, Vector2i(5, 5), Enums.MapCategory.HUNT, true, "Rumored",
			4)
	assert_true(circle.id < 0, "a mark of its own has a negative id")
	assert_true(circle.is_circle())
	assert_true(markers.take_dirty())
	assert_false(markers.take_dirty(), "cleared once taken")
	var revision := markers.revision
	markers.set_state(circle.id, MapMarker.STATE_DESTROYED)
	assert_eq(markers.get_marker(circle.id).state, MapMarker.STATE_DESTROYED)
	assert_true(markers.revision > revision)
	revision = markers.revision
	markers.set_state(circle.id, MapMarker.STATE_DESTROYED)
	assert_eq(markers.revision, revision, "no change, no revision")
	var second := markers.add_mark(MapMarker.Kind.QUEST_SITE, Vector2i(1, 1), Enums.MapCategory.QUESTS, false, "", 3)
	assert_eq(markers.all().size(), 2)
	assert_eq(markers.all()[0].id, circle.id, "insertion order")
	assert_eq(markers.of_kind(MapMarker.Kind.QUEST_SITE), [second])
	assert_eq(markers.in_category(Enums.MapCategory.HUNT).size(), 1)
	markers.remove(circle.id)
	assert_eq(markers.count(), 1)


func test_shrine_chests_and_hunt_givers() -> void:
	_pf = PoisFixture.make()
	var giver := _pf.add_poi(&"poi.giver_priestess", Vector2i(12, 4), Enums.SiteKind.QUEST_GIVER)
	var markers := MapMarkers.new()
	markers.set_hunt_entity(giver.id)
	markers.note_seen([giver] as Array[Entity], 1)
	var mark := markers.of_entity(giver.id)
	assert_eq(mark.kind, MapMarker.Kind.QUEST_GIVER)
	assert_true(mark.hunt, "a clue quest's giver is drawn in the boss colour")
	assert_eq(mark.state, MapMarker.STATE_OFFERED)
	var chest := _pf.fx.spawn(&"prop.chest", Vector2i(8, 9))
	markers.set_shrine_chests([chest.id] as Array[int])
	markers.note_seen([chest] as Array[Entity], 2)
	assert_eq(markers.of_entity(chest.id).kind, MapMarker.Kind.SHRINE)
	markers.note_despawned(chest, true)
	assert_eq(markers.of_entity(chest.id).state, MapMarker.STATE_OPENED, "a shrine dims once its chest is opened")
