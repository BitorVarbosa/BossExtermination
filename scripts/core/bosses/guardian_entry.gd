class_name GuardianEntry
extends Resource
## One guardian row of a StructureDef (GDD §12.3, §18.6 `guardians {kind, count}`): the kind and how many stand
## within Chebyshev 2 of the structure, at the ring band's top level, roaming 2 and leashed 8 (GDD §11.4). Created by
## BE phase B0 as data only; the bosses module (B6) owns it.

## The guardian's kind.
@export var template: EntityTemplate
## How many.
@export var count: int = 1
