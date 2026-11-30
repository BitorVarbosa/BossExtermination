class_name NameTableDef
extends Definition
## Applicant names for some bodies (DECISIONS GU15): the applicant board draws a name from the table of the
## applicant's body. Names are proper names, drawn as plain text (S2's glyph rule applies).

## The BodyDef ids this table serves.
@export var body_ids: PackedStringArray = PackedStringArray()
## The names, in draw order.
@export var names: PackedStringArray = PackedStringArray()
