extends TestCase
## BE phase B3 (GDD §18.4 "entity": "Pile landing avoids POIs"; §11.12 rule 4): items dropped on a POI's cell roll to
## the nearest free cell, as they roll off the stairs; anywhere else they land where they fall.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_a_pile_never_lands_on_a_poi() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 9, Vector2i(2, 2))
	var dfloor := _fx.run.current_floor
	var prop := _fx.spawn(&"prop.chest", Vector2i(6, 4))
	assert_eq(ItemPiles.landing_cell(dfloor, Vector2i(6, 4)), Vector2i(6, 4), "a chest is no POI")
	prop.poi_def = PoiDef.new()
	var landing := ItemPiles.landing_cell(dfloor, Vector2i(6, 4))
	assert_ne(landing, Vector2i(6, 4), "the POI's cell is refused")
	assert_eq(Dir8.chebyshev(landing, Vector2i(6, 4)), 1, "the nearest free cell")
	assert_eq(ItemPiles.landing_cell(dfloor, Vector2i(8, 6)), Vector2i(8, 6))
