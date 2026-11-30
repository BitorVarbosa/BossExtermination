class_name ArenaDef
extends Definition
## One of the Colosseum's hand-made arenas (DECISIONS CO4; ARCHITECTURE §22.3): its layout as rows of text, the line
## its card shows and its tiles. ArenaLayout reads the rows once; ArenaBuilder builds a bout's floor from them and the
## Colosseum screen draws them small. Content in data/colosseum/arenas/, shared and never changed at run time.
##
## The rows' legend: [code]#[/code] a wall (the ring, the low walls, the dais), [code].[/code] sand, [code]o[/code] a
## column (the dungeon's Pillar on sand), [code]=[/code] the gate (a wall drawn as the closed gate, left to right),
## [code]@[/code] the hero's cell (sand), [code]e[/code] an enemy's cell (sand; row-major order is the order the day's
## stream picks from).

## The card's line under the arena's name ("An open oval: nowhere to hide").
@export var note: String = ""
## The layout, top row first: 15 rows of 19 cells (ArenaLayout.WIDTH x HEIGHT).
@export var rows: PackedStringArray = PackedStringArray()
## The sand and sandstone tiles of every cell but the gate's.
@export var biome: BiomeDef
