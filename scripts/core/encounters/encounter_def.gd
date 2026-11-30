class_name EncounterDef
extends Definition
## One of the encounters (DECISIONS EN3; ARCHITECTURE §32.3), data/encounters/encounter_<name>.tres: what it is, how
## likely, its prop and its words. Content: shared and never changed at run time; a floor's rolled encounter lives in
## its Encounter. BE phase A3 kept the merchant and the fountain (GDD §18.4: they become POIs).

## Which encounter this is (EN3).
@export var kind: Enums.EncounterKind = Enums.EncounterKind.MERCHANT
## Its weight in the floor's draw (EN4, EN5).
@export var weight: float = 1.0
## Its prop (EN2): a NEUTRAL entity that blocks, never moves and interacts as ENCOUNTER.
@export var template: EntityTemplate
## Its window's title ("A wandering merchant").
@export var title: String = ""
## The window's story.
@export_multiline var story: String = ""
## The line logged when the hero first sees it (EN18).
@export var discovery: String = ""
## The act's words in the chip and the context menu ("Trade with the merchant").
@export var act_label: String = ""
## The line logged when a used one is bumped (EN7: "The fountain is dry.").
@export var used_line: String = ""
