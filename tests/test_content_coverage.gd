extends TestCase
## The content update's coverage floor (roadmap milestone 16, step 8 slice 2; DECISIONS CU3, CU74; ARCHITECTURE §35.9):
## the sprite census (tools/content/sprite_census.gd, what tools/content/sprite_coverage.gd prints) never drops below
## the update's result. At its end (2026-11-03) the game used [constant USED] of the [constant USABLE] usable DCSS
## sprites; a later change may raise these numbers (and should, when it gives a drawing a use), never lower them, and a
## new exclusion needs its reason in sprite_exclusions.txt. Every sprite a game file names exists, every exclusion group
## leaves something out, and a used sprite is never excluded.
## Amended (DECISIONS SI6, 2026-11-11): the one lowering on purpose. The hero's spells and techniques left the DCSS
## icons they wore for their own School Plate icons, so the floors drop by those [constant RETIRED] drawings (the
## "retired skill icons" group of sprite_exclusions.txt, which also takes them out of the usable count). Amended
## (DECISIONS MS10, 2026-11-13): three more joined them when the guild members' borrowed enemy skills took plates
## (Shadow Bolt, Venom Sting, Blink; Mend Ally's drawing stays in use, on the infirmary).
## Amended (BE phase A2, 2026-11-30): the second lowering on purpose. DD's meta features left the game, and with them
## the drawings only they wore ([constant A2_RETIRED_BY_FOLDER]): the stash chest's and the champion room door's
## (dungeon), and the Graveyard's, the Abyss's, the Colosseum's, the Library's, the Guild hall's and the home screen's
## icons (gui).
## Amended (BE phase A3, 2026-11-30): the third lowering on purpose. The traps, the pets, the guild's members and the
## prisoner's and the altar's encounters left the game, and with them the drawings only they wore
## ([constant A3_RETIRED_BY_FOLDER]: the five traps' and the encounter props' (dungeon), the guild content's icons
## (gui)); the coverage floor drops to 84.7 % (84.76 % of 4,120 usable that day).
## Amended (BE phase C2, 2026-11-30): the fourth lowering on purpose. The world view draws coin piles with BE's own
## 128-px coin drawings (GDD §17.5: S, M, L) instead of DD's item/gold piles ([constant C2_RETIRED_BY_FOLDER]); the
## coverage floor drops to 84.4 % (84.48 % of 4,125 usable that day).

const Census := preload("res://tools/content/sprite_census.gd")
## The sprites in use at the end of milestone 16.
const USED := 3571
## The usable sprites then (every sprite but the exclusion groups and the superseded twins; the report's number).
const USABLE := 4184
## The least coverage of the usable sprites, in percent: 3,571 of 4,184 (85.35 %) at the end of milestone 16, then
## 3,466 of 4,079 (84.97 %) once the retired skill icons left both counts (DECISIONS SI6), and 3,463 of 4,076
## (84.96 %) with the members' three (MS10); 84.76 % of 4,120 after BE phase A3.
const COVERAGE_PERCENT := 84.4
## The sprites in use per top folder at the end of milestone 16 (docs/status/content_coverage.md).
const FOLDERS := {"dungeon": 953, "effect": 216, "gui": 366, "item": 755, "misc": 214, "monster": 642,
	"player": 425}
## The DCSS icons the hero's skills stopped wearing on 2026-11-11, per top folder (DECISIONS SI6), with the three the
## members' borrowed skills stopped wearing on 2026-11-13 (MS10).
const RETIRED_BY_FOLDER := {"gui": 105, "item": 3}
## Their total.
const RETIRED := 108
## The DCSS drawings only BE phase A2's removed features wore, per top folder (the census of 2026-11-30).
const A2_RETIRED_BY_FOLDER := {"dungeon": 8, "gui": 14}
## The DCSS drawings only BE phase A3's removed features wore, per top folder (the census of 2026-11-30).
const A3_RETIRED_BY_FOLDER := {"dungeon": 7, "gui": 2}
## The DCSS drawings only DD's world view wore (its gold piles), per top folder (the census of 2026-11-30).
const C2_RETIRED_BY_FOLDER := {"item": 6}
## The milestone's goal (DECISIONS CU3): at least 55 % of the usable sprites.
const GOAL_PERCENT := 55.0

# The census, gathered once for the file (about five seconds).
static var _census: RefCounted = null


# The gathered census.
static func _gathered() -> RefCounted:
	if _census == null:
		_census = Census.new()
		_census.gather()
	return _census


func test_the_coverage_never_drops_below_the_update_s_result() -> void:
	var counts: Dictionary = _gathered().counts()
	var used := int(counts["used"])
	var usable := int(counts["usable"])
	assert_true(used >= USED - RETIRED, "sprites in use: %d, at least %d" % [used, USED - RETIRED])
	var percent := 100.0 * used / maxi(1, usable)
	assert_true(percent >= COVERAGE_PERCENT, "coverage %.2f %% of %d usable, at least %.1f %%" % [percent, usable,
		COVERAGE_PERCENT])
	assert_true(percent >= GOAL_PERCENT, "the milestone's goal holds")


func test_every_folder_keeps_its_uses() -> void:
	for folder: String in FOLDERS:
		var used := int((_gathered().counts(folder) as Dictionary)["used"])
		var least := int(FOLDERS[folder]) - int(RETIRED_BY_FOLDER.get(folder, 0)) \
				- int(A2_RETIRED_BY_FOLDER.get(folder, 0)) - int(A3_RETIRED_BY_FOLDER.get(folder, 0)) \
				- int(C2_RETIRED_BY_FOLDER.get(folder, 0))
		assert_true(used >= least, "%s: %d in use, at least %d" % [folder, used, least])


func test_every_named_sprite_exists() -> void:
	var missing: PackedStringArray = _gathered().missing()
	assert_eq(missing.size(), 0, "named sprites that do not exist: %s" % ", ".join(missing))


func test_every_exclusion_group_leaves_something_out() -> void:
	var groups: Dictionary = _gathered().group_counts()
	assert_true(groups.size() >= 12, "the groups of sprite_exclusions.txt and the superseded twins")
	for group: String in groups:
		assert_true(int(groups[group]) > 0, "the group '%s' excludes a sprite" % group)
	var counts: Dictionary = _gathered().counts()
	var excluded := 0
	for group: String in groups:
		excluded += int(groups[group])
	assert_eq(excluded, int(counts["excluded"]), "each excluded sprite in one group")
