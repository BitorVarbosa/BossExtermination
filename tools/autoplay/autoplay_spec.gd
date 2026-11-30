class_name AutoplaySpec
extends RefCounted
## One whole run of the autoplay soak (M17 integration; ARCHITECTURE §13): which dungeon (a daily of a date or a random
## seed), which hero (body, kit, ironman), how the bot plays it (its style, which sets RunPlayBot's traits), through
## which door of the presentation (api, keys or mouse) and at which replay speed. AutoplayPlan builds the lists;
## AutoplayPlayer plays one. Pure data with the profile and selection builders, so a spec printed in a report can be
## replayed exactly with the same values.

## The modes: the action goes through the presentation's own entry points (PlayerInput, the context's modules and
## RunSession's command methods), through real key events of the InputMap, or through real mouse events.
const MODE_API := &"api"
const MODE_KEYS := &"keys"
const MODE_MOUSE := &"mouse"
## Every mode, in plan order.
const MODES: Array[StringName] = [MODE_API, MODE_KEYS, MODE_MOUSE]

## The replay speeds: Instant (each batch's end state at once), Normal (the real replay timing) or Fast.
const SPEED_INSTANT := &"instant"
const SPEED_NORMAL := &"normal"
## Addition (milestone 20 step 8): the Fast replay speed (×1.5, Settings.ANIMATION_FAST), for the tuning's windowed
## run.
const SPEED_FAST := &"fast"

## The kits: the shipped starting kit; the kit's equipment with an empty bag; the kit plus extra items in the bag and
## the shared stash (a returning player).
const KIT_FULL := &"full"
const KIT_LIGHT := &"light"
const KIT_VETERAN := &"veteran"

## The styles (RunPlayBot traits, AutoplayPlayer.configure_bot): goes down to the last floor and leaves there; uses the
## stash on floor 0 and leaves from it; walks into every fight without healing (the death runs); does chores (gear,
## drops, books) and leaves from floor 1; wanders and never leaves (ends by the round cap: the escape menu's abandon).
const STYLE_EXPLORER := &"explorer"
const STYLE_LEAVER := &"leaver"
const STYLE_RECKLESS := &"reckless"
const STYLE_CHORES := &"chores"
const STYLE_WANDERER := &"wanderer"

## The stored profile's name in every run (a dev run: nothing reaches the save file).
const PROFILE_NAME := "Autoplay"
## The bag records the veteran kit adds after the starting kit's own (item id, count).
const VETERAN_BAG: Array = [["it.tomefrost", 1], ["it.bread", 3], ["it.ringstr", 1], ["it.dagger", 1],
	["it.scrollfrost", 2]]
## The shared stash records the veteran kit plays with (slot, item id, count).
const VETERAN_STASH: Array = [[0, "it.heal", 3], [1, "it.amuletvig", 1], [2, "it.wandfire", 1], [5, "it.shield", 1],
	[9, "it.respec2", 1]]

## The unspent attribute points a tour's hero starts with.
const TOUR_POINTS := 2

## The position in the plan (0-based).
var index: int = 0
## The run seed (a daily's is DailySeed.from_date of [member date]).
var run_seed: int = 0
## MODE_API, MODE_KEYS or MODE_MOUSE.
var mode: StringName = MODE_API
## A daily run (else random).
var daily: bool = false
## A daily's date, "YYYY-MM-DD".
var date: String = ""
## A daily whose date came from the network (×10 XP).
var from_network: bool = false
## The body id of the hero.
var body_id: String = "body.human_m"
## KIT_FULL, KIT_LIGHT or KIT_VETERAN.
var kit: StringName = KIT_FULL
## An ironman profile.
var ironman: bool = false
## STYLE_*.
var style: StringName = STYLE_EXPLORER
## SPEED_INSTANT, SPEED_NORMAL or SPEED_FAST.
var speed: StringName = SPEED_INSTANT
## The run is abandoned through the escape menu after this many rounds.
var max_rounds: int = 300
## The index of an earlier spec this one replays (its checksum must match), or -1.
var repeat_of: int = -1
## The canvas a headless run lays out on (a windowed run takes the window's, from --resolution).
var canvas: Vector2i = Vector2i(960, 540)
## A tour (the quick gate's coverage runs, UI_DESIGN Appendix B 11): AutoplayChores plays each of its duties (every
## extra through each of its ways, the gear, drop and pick-up rounds, the free commands) once at the first quiet moment
## it can, and the drivers take each rarely drawn path once (the Skills tab's cast, the mouse's quick cast).
var tour: bool = false


## A random run.
static func random_run(p_seed: int, p_mode: StringName, p_style: StringName) -> AutoplaySpec:
	var spec := AutoplaySpec.new()
	spec.run_seed = p_seed
	spec.mode = p_mode
	spec.style = p_style
	return spec


## A daily run of [param p_date] ("YYYY-MM-DD"), its seed from the date.
static func daily_run(p_date: String, online: bool, p_mode: StringName, p_style: StringName) -> AutoplaySpec:
	var spec := AutoplaySpec.new()
	spec.daily = true
	spec.date = p_date
	spec.from_network = online
	var parts := p_date.split("-")
	spec.run_seed = DailySeed.from_date(int(parts[0]), int(parts[1]), int(parts[2]))
	spec.mode = p_mode
	spec.style = p_style
	return spec


## A copy (the plan derives variants and repeats from it).
func copy() -> AutoplaySpec:
	var spec := AutoplaySpec.new()
	spec.index = index
	spec.run_seed = run_seed
	spec.mode = mode
	spec.daily = daily
	spec.date = date
	spec.from_network = from_network
	spec.body_id = body_id
	spec.kit = kit
	spec.ironman = ironman
	spec.style = style
	spec.speed = speed
	spec.max_rounds = max_rounds
	spec.repeat_of = repeat_of
	spec.canvas = canvas
	spec.tour = tour
	return spec


## The run kind as the report prints it: "random" or "daily(2026-10-26 online)".
func kind_text() -> String:
	if not daily:
		return "random"
	return "daily(%s %s)" % [date, "online" if from_network else "offline"]


## One line with every field (a report line can be replayed from it; " tour" ends a tour's).
func describe() -> String:
	return "seed=%d mode=%s kind=%s body=%s kit=%s ironman=%s style=%s speed=%s cap=%d canvas=%dx%d%s" % [run_seed,
		mode, kind_text(), body_id.trim_prefix("body."), kit, "yes" if ironman else "no", style, speed, max_rounds,
		canvas.x, canvas.y, " tour" if tour else ""]


## The selection the dungeon scene starts.
func selection() -> RunSelection:
	var kind := Enums.DungeonKind.DAILY if daily else Enums.DungeonKind.RANDOM
	return RunSelection.make(PROFILE_NAME, DB.config.default_run.id, run_seed, kind, daily and from_network,
			date if daily else "")


## A fresh stored profile for this run: the body, the ironman flag and the kit (the shipped starting kit, its
## equipment alone, or the kit plus [constant VETERAN_BAG]).
func profile() -> PlayerProfile:
	var made := PlayerProfile.create(PROFILE_NAME, body_id, ironman, "2026-10-26")
	StartingKit.grant(made, DB.config)
	match kit:
		KIT_LIGHT:
			made.bag.clear()
		KIT_VETERAN:
			var next_slot := 0
			for record: Dictionary in made.bag:
				next_slot = maxi(next_slot, int(record.get("slot", 0)) + 1)
			for entry: Array in VETERAN_BAG:
				made.bag.append({"slot": next_slot, "item": str(entry[0]), "count": int(entry[1])})
				next_slot += 1
	if tour:
		# The Stats tab's allocation (6.2 "Allocate attributes") is played early by both doors, not only after a
		# level-up the run may never reach.
		made.skill_points = TOUR_POINTS
	return made


## The shared stash records the run starts with (the veteran kit's, else none).
func stash_records() -> Array:
	var records: Array = []
	if kit == KIT_VETERAN:
		for entry: Array in VETERAN_STASH:
			records.append({"slot": int(entry[0]), "item": str(entry[1]), "count": int(entry[2])})
	return records
