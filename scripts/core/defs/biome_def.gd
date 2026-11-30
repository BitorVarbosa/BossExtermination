class_name BiomeDef
extends Definition
## A dungeon region: its art, its spawn table and its ambient tint (dungeon_ai spec §2.8). A run rolls one default
## biome plus per-room overrides, and the tint and the name are finally used (DECISIONS G31: CanvasModulate, the HUD).

## How a room's decorations are laid out (DECISIONS FR3): one at a time, in clumps grown from a seed, or as a
## colonnade (two rows of one tall decoration) and the rest scattered.
enum Layout { SCATTER, CLUMPS, COLONNADE }

## Floor and wall art.
@export var tiles: BiomeTiles
## Enemies, chests and structures of this biome.
@export var spawn_table: SpawnTable
## Ambient tint of the map while this is the floor's default biome.
@export var ambient_tint: Color = Color.WHITE
## Addition (DECISIONS CU30; ARCHITECTURE §35.3): the drawing of the stairs down while this is the floor's default
## biome (the view's only; the stairs stay the run config's template); null = the template's.
@export var stairs_texture: Texture2D
## Addition (DECISIONS CU30): the drawing of the exit door while this is the floor's default biome; null = the
## template's.
@export var exit_texture: Texture2D
## Addition (DECISIONS CU30, CU31; ARCHITECTURE §35.3): the decoration props a room of this biome may take (Dressing,
## the floor builder's last step), in draw order; empty = none.
@export var decorations: Array[EntityTemplate] = []
## Addition (DECISIONS FR2; ARCHITECTURE §37.2): the share of a room's cells that hold a decoration (Dressing.count_for:
## the room's area x this x a factor of 0.5 to 1.5); 0 = none.
@export var clutter: float = 0.0
## Addition (DECISIONS FR3): how a room's decorations are laid out (Dressing).
@export var layout: Layout = Layout.SCATTER
## Addition (DECISIONS FR7; ARCHITECTURE §37.2): how many traps a 40 x 40 floor whose default biome this is takes
## (TrapRoll.count_for scales it by the floor's area, rounded up); 0 = none.
@export var traps: int = 0
