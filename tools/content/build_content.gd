extends SceneTree
## The one-time content generator (ARCHITECTURE §13, DECISIONS T5): builds every definition of the game in code,
## from the Unity tables of docs/port_spec/content.md plus the port's decisions, and saves each one as a .tres
## under res://data named after its id (ARCHITECTURE §4.8). It replaces Unity's PrototypeBuilder, which rebuilt the
## content on every run; here the generated files are the source of truth from the first run on and are edited in
## the Inspector, so this script refuses to touch an existing data/ folder unless --force is given (which deletes
## it first). See tools/content/README.md.
##
## Usage (Git Bash, through the locking wrapper; run --import first so the class cache is current):
##   godot --headless --path <project> --script res://tools/content/build_content.gd [-- --force]
## Prints one line per problem and "CONTENT OK <n> files" or "CONTENT FAILED <n> problems"; the exit code is 0 on
## success, 1 when problems were found and 2 when data/ exists without --force.
##
## Save order matters: a resource must be saved before anything that references it, or ResourceSaver would embed a
## second copy of it. The phases therefore run leaves first: base (stats, elements, conditions, terrain), skills,
## items, bestiary, world (props, biomes, run config, progression, bodies, loadout, GameConfig).

## The generator's shared state (definitions by id, texture loader, saver).
const Ctx := preload("res://tools/content/content_context.gd")
## Phase 1: stats, elements, conditions, terrain.
const Base := preload("res://tools/content/content_base.gd")
## The skills phase (also builds Raise Dead for the bestiary).
const Skills := preload("res://tools/content/content_skills.gd")
## Phase 3: Gold, the ward, the starting kit and the catalog.
const Items := preload("res://tools/content/content_items.gd")
## The bestiary phase (its BESTIARY_ORDER drives the Ruins table).
const Bestiary := preload("res://tools/content/content_bestiary.gd")
## Phase 5: props, biomes, run config, progression, bodies, loadout, GameConfig.
const World := preload("res://tools/content/content_world.gd")

## The file whose presence means the content exists already.
const ROOT_FILE := "res://data/config/game_config.tres"


func _initialize() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	if FileAccess.file_exists(ROOT_FILE) and not force:
		printerr("CONTENT REFUSED: %s exists. The .tres files are the source of truth now; " % ROOT_FILE
			+ "pass -- --force only to regenerate (and lose hand edits).")
		quit(2)
		return
	var ctx := Ctx.new()
	if force:
		ctx.clear_data()
	Base.build(ctx)
	Skills.build(ctx)
	Items.build(ctx)
	Bestiary.build(ctx)
	World.build(ctx)
	for problem: String in ctx.errors:
		printerr("CONTENT ERROR " + problem)
	if ctx.errors.is_empty():
		print("CONTENT OK %d files (%d definitions)" % [ctx.written.size(), ctx.defs.size()])
		quit(0)
	else:
		print("CONTENT FAILED %d problems (%d files written)" % [ctx.errors.size(), ctx.written.size()])
		quit(1)
