class_name AutoplayPlan
extends RefCounted
## The runs an autoplay invocation plays (M17 integration; ARCHITECTURE §13): the default soak (every mode, dailies of
## several dates and random seeds, every style, several bodies and kits, ironman and normal, the Normal replay speed in
## every mode, three canvases, and repeats that pin determinism), the quick gate (one short run per mode and a repeat,
## under two minutes) and the command line's variations (--runs, --seed, --mode, --speed, --only, --canvas). Never
## instantiated.

## The base seed of the default plans.
const DEFAULT_SEED := 12345
## The dates of the daily runs (the seed comes from the date).
const DATES: Array[String] = ["2026-10-26", "2026-10-24", "2026-10-31", "2026-11-02", "2026-12-25"]
## The bodies the runs cycle through.
const BODIES: Array[String] = ["body.human_m", "body.dwarf_f", "body.elf", "body.orc_m", "body.halfling_f",
	"body.human_f", "body.orc_f", "body.dwarf_m"]
## The ironman rule of a soak group: no run, every other run, every run.
const IRONMAN_NONE := 0
const IRONMAN_SOME := 1
const IRONMAN_ALL := 2
## The headless canvases besides the default 960×540 (UI_DESIGN 2.1: the smallest and a tall one).
const SMALL_CANVAS := Vector2i(800, 450)
const TALL_CANVAS := Vector2i(1280, 720)
## The quick gate's tours: their seed (offset from the base seed: a dungeon where the explorer finds the stash, fights,
## goes down and leaves within the cap) and round cap.
const TOUR_SEED_OFFSET := 8655
const TOUR_CAP := 300
## The soak's groups, each played once per mode (api, keys, mouse), dailies and random runs alternating: [style, kit,
## ironman rule, round cap, replay speed, and an optional headless canvas]. Deep descents to the last floor with a
## leave there (twice, the second at 800×450); the stash and a leave from floor 0; reckless death runs; chores (gear,
## drops, books); careful wanderers that never leave and reach the cap (the escape menu's abandon, the held button for
## ironman); the Normal replay speed (at 1280×720).
const SOAK_GROUPS: Array = [
	[AutoplaySpec.STYLE_EXPLORER, AutoplaySpec.KIT_FULL, IRONMAN_NONE, 420, AutoplaySpec.SPEED_INSTANT],
	[AutoplaySpec.STYLE_LEAVER, AutoplaySpec.KIT_VETERAN, IRONMAN_SOME, 220, AutoplaySpec.SPEED_INSTANT],
	[AutoplaySpec.STYLE_RECKLESS, AutoplaySpec.KIT_LIGHT, IRONMAN_SOME, 300, AutoplaySpec.SPEED_INSTANT],
	[AutoplaySpec.STYLE_CHORES, AutoplaySpec.KIT_VETERAN, IRONMAN_NONE, 300, AutoplaySpec.SPEED_INSTANT],
	[AutoplaySpec.STYLE_WANDERER, AutoplaySpec.KIT_FULL, IRONMAN_ALL, 60, AutoplaySpec.SPEED_INSTANT],
	[AutoplaySpec.STYLE_EXPLORER, AutoplaySpec.KIT_VETERAN, IRONMAN_SOME, 420, AutoplaySpec.SPEED_INSTANT,
		SMALL_CANVAS],
	[AutoplaySpec.STYLE_LEAVER, AutoplaySpec.KIT_FULL, IRONMAN_NONE, 70, AutoplaySpec.SPEED_NORMAL, TALL_CANVAS],
]


## The plan for the command line's [param options] ({"runs", "seed", "mode", "speed", "quick", "only", "canvas"}):
## the quick gate or the soak, trimmed or cycled to "runs", only its run "only" when given, every random seed offset
## from "seed", every mode replaced by "mode" unless it is "all", every speed and canvas replaced when given. Repeats
## point at the run they replay.
static func build(options: Dictionary) -> Array[AutoplaySpec]:
	var base_seed := int(options.get("seed", DEFAULT_SEED))
	var plan := quick(base_seed) if bool(options.get("quick", false)) else soak(base_seed)
	var runs := int(options.get("runs", 0))
	if runs > 0:
		var cycled: Array[AutoplaySpec] = []
		for i in runs:
			var spec := plan[i % plan.size()].copy()
			if i >= plan.size():
				spec.run_seed += 7919 * floori(float(i) / plan.size())
				spec.repeat_of = -1
			cycled.append(spec)
		plan = cycled
	var only := int(options.get("only", -1))
	var only_index := -1
	if only >= 0 and only < plan.size():
		var kept := plan[only].copy()
		kept.repeat_of = -1
		plan = [kept]
		only_index = only
	var mode := StringName(str(options.get("mode", "all")))
	var speed := StringName(str(options.get("speed", "")))
	var canvas: Vector2i = options.get("canvas", Vector2i.ZERO)
	for i in plan.size():
		var spec := plan[i]
		spec.index = i
		if mode != &"all" and AutoplaySpec.MODES.has(mode):
			spec.mode = mode
		if speed == AutoplaySpec.SPEED_INSTANT or speed == AutoplaySpec.SPEED_NORMAL \
				or speed == AutoplaySpec.SPEED_FAST:
			spec.speed = speed
		if canvas.x > 0 and canvas.y > 0:
			spec.canvas = canvas
		if spec.repeat_of >= i:
			spec.repeat_of = -1
	# A repeat compares with a run of the same mode and speed (a --mode or --speed override applies to both); --only
	# keeps the run's index in the plan, so its RUN line matches the soak's.
	if only_index >= 0:
		plan[0].index = only_index
	return plan


## The soak (under ten minutes): every group of [constant SOAK_GROUPS] in every mode, then a repeat of the first
## group's runs (the same seed and mode must play the same run).
static func soak(base_seed: int) -> Array[AutoplaySpec]:
	var plan: Array[AutoplaySpec] = []
	for group: Array in SOAK_GROUPS:
		for mode: StringName in AutoplaySpec.MODES:
			var index := plan.size()
			var spec: AutoplaySpec = null
			if index % 2 == 1:
				spec = AutoplaySpec.daily_run(DATES[index % DATES.size()], index % 4 == 1, mode, group[0])
			else:
				spec = AutoplaySpec.random_run(base_seed + 101 * index, mode, group[0])
			var ironman: bool = group[2] == IRONMAN_ALL or (group[2] == IRONMAN_SOME and index % 2 == 0)
			_with(spec, index, group[1], ironman, group[3])
			spec.speed = group[4]
			if group.size() > 5:
				spec.canvas = group[5]
			plan.append(spec)
	# Determinism: the first group again, run by run.
	for i in AutoplaySpec.MODES.size():
		var again := plan[i].copy()
		again.repeat_of = i
		plan.append(again)
	return plan


## The quick gate (under two minutes): one short run per mode, a Normal-speed keys run, an ironman wanderer abandoned
## at its cap by the mouse (the held button), a tour per door (an explorer with the veteran kit that plays every duty
## of AutoplayChores.TOUR through the keys, then through the mouse, goes down and leaves: with the runs before them,
## every row of UI_DESIGN 6.2 through both doors, AutoplayCoverage), and a repeat of the api run.
static func quick(base_seed: int) -> Array[AutoplaySpec]:
	var plan: Array[AutoplaySpec] = []
	plan.append(_with(AutoplaySpec.random_run(base_seed, AutoplaySpec.MODE_API, AutoplaySpec.STYLE_EXPLORER), 0,
			AutoplaySpec.KIT_FULL, false, 160))
	plan.append(_with(AutoplaySpec.daily_run(DATES[0], true, AutoplaySpec.MODE_KEYS, AutoplaySpec.STYLE_LEAVER), 1,
			AutoplaySpec.KIT_VETERAN, false, 120))
	plan.append(_with(AutoplaySpec.random_run(base_seed + 303, AutoplaySpec.MODE_MOUSE, AutoplaySpec.STYLE_RECKLESS),
			2, AutoplaySpec.KIT_LIGHT, true, 120))
	var normal := _with(AutoplaySpec.random_run(base_seed + 707, AutoplaySpec.MODE_KEYS, AutoplaySpec.STYLE_LEAVER), 3,
			AutoplaySpec.KIT_FULL, false, 20)
	normal.speed = AutoplaySpec.SPEED_NORMAL
	plan.append(normal)
	plan.append(_with(AutoplaySpec.daily_run(DATES[1], false, AutoplaySpec.MODE_MOUSE, AutoplaySpec.STYLE_WANDERER), 4,
			AutoplaySpec.KIT_FULL, true, 25))
	for mode: StringName in [AutoplaySpec.MODE_KEYS, AutoplaySpec.MODE_MOUSE]:
		var tour := _with(AutoplaySpec.random_run(base_seed + TOUR_SEED_OFFSET, mode, AutoplaySpec.STYLE_EXPLORER),
				plan.size(), AutoplaySpec.KIT_VETERAN, false, TOUR_CAP)
		tour.tour = true
		plan.append(tour)
	var again := plan[0].copy()
	again.repeat_of = 0
	plan.append(again)
	return plan


# [param spec] with the body of [param body_index], [param kit], [param ironman] and a cap of [param cap] rounds.
static func _with(spec: AutoplaySpec, body_index: int, kit: StringName, ironman: bool, cap: int) -> AutoplaySpec:
	spec.body_id = BODIES[body_index % BODIES.size()]
	spec.kit = kit
	spec.ironman = ironman
	spec.max_rounds = cap
	return spec
