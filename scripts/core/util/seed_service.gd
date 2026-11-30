class_name SeedService
extends RefCounted
## Derives the run's independent named random streams from the run seed, so generation, spawning, biomes, loot and
## combat never shift each other's draws (DECISIONS T4; foundation spec §2.29, §3.4; ARCHITECTURE §6.4). A stream's
## seed is the FNV-1a 32-bit hash of the run seed (one uint32 word) and the stream name, and every call returns a
## fresh stream at the start of its sequence. The names below define the daily dungeon: never rename them.
##
## The names in use: "generation:<f>", "spawn:<f>", "loot:<f>", "props:<f>" (SM5), "encounter:<f>" (EN5),
## "champion:<f>" (CH4) and "dressing:<f>" (CU26) per floor ([method floor_stream]), "biome" (the same stream on every floor, so every floor gets the same default biome; an Abyss descent's later stretches draw on "biome.s<n>", CU72),
## "biome.f<f>.r<room>" per non-entrance
## room ([method room_biome_stream]: Unity's interpolated name, not the ":" form), "dodge" (AT9) and "combat" (one
## stream each for the whole run, across floors). The hash keeps Unity's quirks on purpose (Q-RNG-3: the low k bits of
## a stream seed only depend on the low k bits of the run seed), so the algorithm stays the documented one (DECISIONS
## T1).

## Layout generation, one stream per floor ("generation:<f>").
const GENERATION := "generation"
## Spawner draws, one stream per floor ("spawn:<f>").
const SPAWN := "spawn"
## The default biome ("biome", the same stream on every floor) and the room overrides ("biome.f<f>.r<room>").
const BIOME := "biome"
## Runtime rolls such as crits: one stream for the whole run, across floors ("combat").
const COMBAT := "combat"
## Chest and hoard loot, one stream per floor ("loot:<f>", DECISIONS G30).
const LOOT := "loot"
## Addition (DECISIONS SM5): the properties of the chests' gear, one stream per floor ("props:<f>"), drawn at spawn
## after each chest's items.
const PROPS := "props"
## Addition (milestone 22 step 4, DECISIONS LV20, LV33): the quality of the floor's gear drops, one stream per floor
## ("quality:<f>"), one draw a gear item right after its pick (ItemQuality.roll), drawn nowhere else.
const QUALITY := "quality"
## Addition (DECISIONS EN5): the floor's encounter, one stream per floor ("encounter:<f>"), drawn after the floor is
## furnished.
const ENCOUNTER := "encounter"
## Addition (DECISIONS CH4): the floor's champion room, one stream per floor ("champion:<f>"), drawn after the
## encounter.
const CHAMPION := "champion"
## Addition (DECISIONS CU26, CU31): the floor's decoration props, one stream per floor ("dressing:<f>"), drawn last.
const DRESSING := "dressing"
## Addition (DECISIONS FR6, FR7; ARCHITECTURE §37.3): the floor's traps, one stream per floor ("trap:<f>"), drawn after
## the dressing.
const TRAP := "trap"
## Addition (DECISIONS AT9): the dodges, one stream for the whole run ("dodge"), drawn only for a target with Evasion.
const DODGE := "dodge"
## Addition (2026-11-14, DECISIONS UL20): the boxes opened in the bag, one stream for the whole run ("box").
const BOX := "box"

# FNV-1a 32-bit offset basis and prime.
const _FNV_OFFSET := 2166136261
const _FNV_PRIME := 16777619

## The run seed every stream derives from (daily: YYYYMMDD; random runs may be negative). Only its low 32 bits reach
## the streams (Unity's seeds were int32), so run seeds belong to the int32 range: two seeds that differ only above
## bit 31 build the same dungeon.
var run_seed: int = 0


## Creates the service of the run seed [param seed_value].
func _init(seed_value: int = 0) -> void:
	run_seed = seed_value


## A fresh stream named [param stream_id]: [code]SeededRng.new(stream_hash(run_seed, stream_id))[/code].
func stream(stream_id: String) -> SeededRng:
	return SeededRng.new(stream_hash(run_seed, stream_id))


## The fresh per-floor stream "<base>:<floor_index>" ([code]floor_stream(SeedService.SPAWN, 0)[/code] is "spawn:0").
func floor_stream(base: String, floor_index: int) -> SeededRng:
	return stream(floor_stream_name(base, floor_index))


## Proposed: the fresh biome-override stream of room [param room_index] on floor [param floor_index]
## ("biome.f<f>.r<room>", Unity's interpolated name; README H6).
func room_biome_stream(floor_index: int, room_index: int) -> SeededRng:
	return stream(room_biome_name(floor_index, room_index))


## Addition (DECISIONS CU72): the fresh default-biome stream of an Abyss descent's stretch [param stretch] (1-based,
## AbyssRules.stretch_of): the first stretch draws on "biome" as before, a later one on its own "biome.s<stretch>".
func stretch_biome_stream(stretch: int) -> SeededRng:
	return stream(stretch_biome_name(stretch))


## Proposed: the name of a per-floor stream, "<base>:<floor_index>" (decimal).
static func floor_stream_name(base: String, floor_index: int) -> String:
	return "%s:%d" % [base, floor_index]


## Proposed: the name of a room-override biome stream, "biome.f<floor_index>.r<room_index>".
static func room_biome_name(floor_index: int, room_index: int) -> String:
	return "%s.f%d.r%d" % [BIOME, floor_index, room_index]


## Addition (DECISIONS CU72): the name of a stretch's default-biome stream: "biome" for stretch 1 (and below),
## "biome.s<stretch>" from stretch 2.
static func stretch_biome_name(stretch: int) -> String:
	return BIOME if stretch <= 1 else "%s.s%d" % [BIOME, stretch]


## Proposed: the seed of a stream: FNV-1a 32-bit over [param seed_value] (one uint32 word, two's complement for a
## negative seed) and then each UTF-16 code unit of [param stream_id]; a zero hash becomes 0x9E3779B9. The golden
## values are in foundation spec §3.4. Characters outside the BMP count as their two UTF-16 surrogates, like C#
## strings (Godot strings hold code points), so every id hashes as in Unity.
static func stream_hash(seed_value: int, stream_id: String) -> int:
	var h := ((_FNV_OFFSET ^ (seed_value & SeededRng.MASK32)) * _FNV_PRIME) & SeededRng.MASK32
	for i in stream_id.length():
		var code := stream_id.unicode_at(i)
		if code > 0xFFFF:
			code -= 0x10000
			h = ((h ^ (0xD800 + (code >> 10))) * _FNV_PRIME) & SeededRng.MASK32
			h = ((h ^ (0xDC00 + (code & 0x3FF))) * _FNV_PRIME) & SeededRng.MASK32
		else:
			h = ((h ^ code) * _FNV_PRIME) & SeededRng.MASK32
	return SeededRng.ZERO_SEED_STATE if h == 0 else h
