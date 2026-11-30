class_name PlacedSite
extends RefCounted
## One site the WorldBuilder placed (BE phase B0's contract, part of BuiltWorld; GDD §10.7, §10.11): its kind, cell,
## ring and region, the content it was placed from and the entities it spawned. A trader's [member index] is its
## trader index i (its `trade:<i>:<stage>` streams); the camp's trader is 0. Run state, never saved. The world module
## (B4) owns it.

## What it is (an Enums.SiteKind value).
var kind: int = Enums.SiteKind.CHEST
## Its center cell (the prop's, the structure's, the lair's center).
var cell: Vector2i = Vector2i.ZERO
## Its ring (0 = R0).
var ring: int = 0
## Its region's index in WorldMap.regions.
var region: int = 0
## The id of the content it was placed from: a PoiDef (poi.trader, poi.fountain, poi.clue_desecrated_shrine...), the
## StructureDef, a SetPieceDef (the camp, a guarded shrine), the chest's template; &"" = none (the lair).
var def_id: StringName = &""
## Its main entity's id (the prop, the structure, the chest); 0 = none (the lair, a SLAY site before Accept).
var entity_id: int = 0
## Its other entities' ids: a structure's or a shrine's guardians, a big chest's guard, the camp's props.
var member_ids: Array[int] = []
## Its order among the sites of its kind (trader i, fountain i, the clue site's ring order).
var index: int = 0
## Its display name where it has one of its own (a fountain's "Elmbrook Spring", a trader's "Marta"); "" otherwise.
## B5 may fill it when it names the site.
var display_name: String = ""
