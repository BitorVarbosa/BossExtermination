class_name EncounterDef
extends Definition
## One of the four encounters (DECISIONS EN3; ARCHITECTURE §32.3), data/encounters/encounter_<name>.tres: what it is,
## how likely, its prop and its words. Content: shared and never changed at run time; a floor's rolled encounter lives
## in its Encounter.

## Which encounter this is (EN3).
@export var kind: Enums.EncounterKind = Enums.EncounterKind.PRISONER
## Its weight in the floor's draw (EN4, EN5).
@export var weight: float = 1.0
## Its prop (EN2): a NEUTRAL entity that blocks, never moves and interacts as ENCOUNTER.
@export var template: EntityTemplate
## Its window's title ("A prisoner in chains").
@export var title: String = ""
## The window's story.
@export_multiline var story: String = ""
## The line logged when the party first sees it (EN18).
@export var discovery: String = ""
## The act's words in the chip and the context menu ("Free the prisoner").
@export var act_label: String = ""
## The line logged when a used one is bumped (EN7: "The fountain is dry.").
@export var used_line: String = ""
