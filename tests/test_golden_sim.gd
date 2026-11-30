extends TestCase
## The golden simulation (M10 run; ARCHITECTURE §13; turns_run spec §8.2 item 25): a deterministic scripted bot
## (RunBot) plays [constant ROUNDS] rounds of the shipped content from [constant SEED] through the real RunSession, and
## the final state is pinned as an md5 checksum. Two runs in a row must also give the same state and the same visual
## log, and a soak run on another seed checks every round's invariants (RunInvariants).
##
## What is pinned (RunFixture.state_text): the round, the floor and the run's end; the hero's cell, life, HP and mana
## (3 decimals), XP, level and points; its bag and equipment records and its conditions; the tracker's kills, XP,
## levels and items found; and every registered entity's id, template, cell, life and HP. The visual log of every batch
## (RunFixture.batch_text) is compared between the two runs, not pinned.
##
## Why it is stable: every gameplay draw comes from the run's named SeededRng streams (DECISIONS T4); the bot reads only
## the public queries and scans in Dir8.ALL8 or registration order; Godot's Dictionaries iterate in insertion order;
## and the process-wide counters (ItemStack, ConditionInstance and passive uids) never reach the text or any gameplay
## choice. The pin holds in a fresh process and after every other test file of the suite, which runs first in the same
## process and advances those counters (checked in the review, 2026-10-23).
##
## What may change it, deliberately: generation (M9's BSP and FloorBuilder), spawning and loot, the AI, combat, skills,
## items, the turn order, the content in data/, or RunBot's rules. After such a change, check that the new behaviour is
## the intended one, then re-pin [constant GOLDEN_CHECKSUM] with the value the failure message prints (it also prints
## the state, so a diff against the old state shows what moved). Never re-pin to silence an unexplained change.

## The run seed of the pinned run (RunFixture's default seed; M9's golden floors pin its generation).
const SEED := 12345
## Bot rounds of the pinned run.
const ROUNDS := 200
## The pinned checksum: the md5 of RunFixture.state_text after [constant ROUNDS] bot rounds from [constant SEED]
## (200 rounds: floor 2 reached, 10 kills, 4 items found, one level gained, no wait). Re-pinned in the wave-4
## integration fixes (2026-10-27): RunBot.frontier_cell no longer stops at a known blocker; the old run took a pillar
## on floor 2 for its frontier from round 130 on and waited 57 rounds beside it. Re-pinned for the treasury
## (2026-10-29, DECISIONS GU2): the state text gained the purse, the kit's coin went to the treasury and the 30 gold
## found went to the purse, so the bag lost its gold stack and its other stacks moved up one slot; the rounds, kills,
## finds and entities are unchanged. Re-pinned again for the bows (DECISIONS GU27): the chests roll from a larger pool,
## so the 3 items found differ (Wand of Fire, Elven Bow, Scroll of Frost); the rounds, kills, XP and gold are unchanged.
## Re-pinned for the Market (2026-10-29, DECISIONS MK3): chest loot rolls a rarity first, then an item of it, so the
## 3 items found differ again (Ring of Strength, Ring of Protection, Gemstone); the rounds, the floor, the kills, the
## XP, the level and the gold are unchanged.
## Re-pinned for the item properties (2026-10-30, DECISIONS SM4, SM21): chest gear rolls its properties from the new
## props:<f> stream, so the two rings found are an Arcane Ring of Strength and a Swift Ring of Protection (the Gemstone
## is not gear): their bag records gain "props" and the finds' names change. The bot never wears them, and
## test_item_properties_change_only_the_finds checks that everything else is exactly the run without properties.
## Re-pinned for stealth (2026-10-30, DECISIONS ST8): the bot's first hit on an enemy that has not noticed it yet is a
## sneak attack (×2), so one kill comes a hit earlier and on another cell: its 4 gold lie on (21, 11) instead of in the
## purse (26, not 30) and the Wandering Mushroom has wandered elsewhere; the rounds, the floor, the kills, the XP, the
## level and the hero's HP are unchanged. Stealth's noise alone did not move it (the bot walks, so it is heard as
## before); test_without_stealth_the_run_keeps_its_old_checksum pins the run without the stealth rules.
## Re-pinned for the content update's properties (2026-10-31, milestone 16 step 2, DECISIONS CU24, CU27): the smith's
## rules roll 43 properties instead of 9 (and Vampiric needs a Rare item), so the two rings found roll other ones: a
## Sage Ring of Strength and a Ring of Protection of the Owl. Only their records and names changed:
## test_item_properties_change_only_the_finds still finds the run without properties identical, and
## test_terrain_prints.gd proves the floors' terrain unchanged.
## Re-pinned for the content update's pools (2026-10-31, milestone 16 step 4, DECISIONS CU17, CU27, CU61): the chests
## roll from every base of the tables but the legendaries, so the three finds are a Troll Hide of the Owl, a Royal
## Jelly and a Keen Assassin's Whip of the Owl; the rounds, the floor, the kills, the XP, the level and the 26 gold are
## unchanged, the bot wears none of them, and with the pool and weight files of the code before put back the run printed
## the old checksum.
## Re-pinned for the content update's tables (2026-11-01, milestone 16 step 6, DECISIONS CU5 to CU7, CU27, CU67): the
## floors spawn from every kind of their families, capped at 40 then 70, so the bot meets a Jumping Spider, a Salamander
## Mystic and a Komodo Dragon on floor 2 and dies there in round 163 (end 3), with 8 kills and level 2; the same
## three finds. Without stealth it dies the same way, so the two checksums are now one. test_terrain_prints.gd holds.
## Re-pinned for the content update's biomes and dressing (2026-11-02, milestone 16 step 7, DECISIONS CU27, CU30, CU31,
## CU68, CU69): the dungeon run draws its default biome from 17 biomes, so this run's floors are the Marble Halls (their
## table: humans and holy beings) and nine statues and altars stand in floor 2's rooms; the bot meets other kinds, kills
## 10 and is still alive on floor 2 at round 200 (level 2, 25 of 30 health); the same three finds and 30 gold. With the
## two run configs and the port's three biomes of the code before put back the run printed the old checksum, and
## test_terrain_prints.gd holds.
## Re-pinned for milestone 17's attributes and stats (2026-11-03, step 1, DECISIONS AT2 to AT13, AT18, AT24): the hero
## is built from the new player block (every attribute 5, Max Health 5 and Max Mana 5 plus what Strength, Vitality
## and Intellect derive: 26 and 21 with the kit), skills scale at 4 % a point by their own attribute, Mana Regen is
## 3.75 a 10 turns and a level gives two points; the bot plays a run of the same shape (alive on floor 2 at round 200,
## 10 kills, level 2, the same three finds and 30 gold) with 21 of 26 health and 2 unspent points. No target here has
## Evasion, so the new dodge stream is never drawn, and test_terrain_prints.gd holds.
## Re-pinned for milestone 17's gear (2026-11-04, step 2, DECISIONS AT16, AT24, CU27): the smith rolls 54 properties
## instead of 43, so the same three finds roll others (a Stalwart Troll Hide, a Freezing Assassin's Whip of Vigour),
## and the kit's Ironweave Vest grants Armour 1, so the hero ends the same run (alive on floor 2 at round 200, 10
## kills, level 2, 30 gold) with 22 of 26 health instead of 21. With the smith's first 43 properties and the vest's and
## the Fire Staff's files of the code before put back, the run printed the old checksum; test_terrain_prints.gd holds.
## Re-pinned for milestone 17's races and classes (2026-11-04, step 3, DECISIONS AT17 to AT19, AT24, CU27): the kit
## hero is a Human (body.human_m: +1 every attribute, +10 % XP) and an Adventurer (+2 Max Health and +1 Max Mana a
## level, gained at once at the level-up), so the bot plays the same run (alive on floor 2 at round 200, 10 kills,
## level 2, the same three finds and 30 gold) with 167 XP, the Human's tenth more, and 28.2 of 32.2 health. With the
## bodies' races taken off and the Adventurer's growth at 0, the run printed the old checksum; test_terrain_prints.gd
## holds.
## Re-pinned for milestone 17's balance (2026-11-04, step 4, DECISIONS AT2, AT5, AT8, AT16, AT19, AT24 to AT26, CU27):
## the dungeon run's floors are 40 x 40 with twice the enemies and chests (AT26, the user's request), so this run's
## first floor holds two Ogres, and the kit hero is the tuned Human Adventurer (Max Mana 19: Intellect gives 1 a
## point; Mana Regen 2.75; the Fire Staff's Spell Power 1; Armour takes 5 % a point; +1 Max Health a level): the bot
## kills 6, reaches level 2 and dies on floor 1 at round 70. With the step's code and the data files and Armour
## formula of the code before put back (a scratch mirror), every pinned test printed its old pin (112 passed);
## the terrain prints move with AT26's floors (test_terrain_prints.gd says so).
## Re-pinned for milestone 17's level curve (2026-11-04, step 4, DECISIONS AT27, AT24, CU27; the user's request): level 2
## costs 800 XP (base 800, x1.07) and the hero's block starts at 30 Max Health (55.2 for the kit hero), so the same run
## ends on floor 1 at round 89 with 9 kills at level 1 (134 XP). The slice changes three data files and no code (the
## curve, the player block, the floors' bonus at 0); with them put back the run is the pin above's.
## Re-pinned for milestone 19's furnished rooms (2026-11-05, step 1, DECISIONS FR2 to FR6, CU27; the user's request):
## each room takes its area x its biome's clutter share in decorations (about 10 % of the cells in this run's Marble
## Halls instead of 0 to 2 a room), as colonnades there, so the bot walks among other props: the same seed's run is alive
## on floor 1 at round 200 with 15 kills at level 1 (227 XP, 74 gold, four finds). The dressing still comes last on
## dressing:<f>, so nothing else moved: test_dressing.gd's floor without decorations is the floor with them left out
## (every other entity, id, loot and the terrain), and the terrain prints, GOLDEN_FLOORS and the weekday, encounter and
## champion prints, which leave decorations out, all held.
## Re-pinned for milestone 19's traps (2026-11-05, step 2 slice 1, DECISIONS FR6 to FR12, CU27; the user's request):
## the first floor holds three hidden traps on its rooms' lanes, and the bot, which never sneaks and so never finds
## one, steps on the blade trap in round 108 (a quarter of its Max Health), so every round after it comes one round
## later: alive on floor 1 at round 200 with the same 15 kills at level 1 (216 XP, 74 gold, four finds). The traps come
## last on trap:<f>, so nothing else moved: test_traps_core.gd's floor without traps is the floor with them left out
## (every other entity, id, loot and the terrain), and without GameConfig.traps this run is the step-1 pin
## ([constant TRAPLESS_CHECKSUM]).
## Re-pinned for milestone 22's levels (2026-11-08, step 1, DECISIONS LV1 to LV5, LV34, CU27): every kind spawns at its
## lowest level with its rank's budget (no draw moved: test_terrain_prints.gd and the floors, weekday, encounter and
## champion prints hold), so the first room's shrine guardian, the Ogre, is a level-11 strong monster of 148 HP hitting
## for about 18 before the level gap's +28 % on the level-1 hero: the bot kills one Spriggan (8 XP, its level's) and
## dies to it on floor 1 in round 12. Develop is not balanced between steps (LV35): step 2's bands put the guardian at
## its floor's top + 2. With develop's code and data before the step (3bea373e, a scratch export) every pinned test
## printed its old pin (8 passed).
## Re-pinned for milestone 22's ladder (2026-11-08, step 2, DECISIONS LV7 to LV12, LV33, LV34, CU27): the run is a
## random run, so its floors take the level-1 party's bands (1 to 2, then 1 to 4: LV12), each floor draws its own biome
## on generation:<f> and each spawn its level on spawn:<f> (so the terrain prints, GOLDEN_FLOORS and the weekday,
## encounter and champion prints moved too), and the shrines' guardians are level-4 strong Ogres (the band's top + 2):
## the bot kills six enemies (72 XP, still level 1 on the base-1,000 curve) and dies on floor 1 in round 95. With
## develop's code and data before the step (40c63924, a scratch export) every pinned test printed its old pin (72
## passed).
## Re-pinned for milestone 22's gear (2026-11-09, step 4, DECISIONS LV16, LV19, LV34, CU27): the hero's Sword grants
## its Basic Attack (3; it had none) and the finds' flat properties are shares of their items' numbers, so the fights'
## hits moved: the same death on floor 1 in round 95 with 72 XP (floor 1's band is Basic: no find has a quality). With
## develop's code and data before the step (19a2a5e7, a scratch export) every pinned test printed its old pin (206
## passed).
## Re-pinned for milestone 22's spells (2026-11-09, step 5, DECISIONS LV21 to LV23, LV34, CU27): the Adventurer's Guard
## costs 2 (it cost 3), its Fire Staff's Spell Power is 3 (1), a spell scales 5 % a point of Intellect and Fireball deals
## 70 % to each target, and the chests' pools hold the ten manuals, so `loot:<f>`'s picks land on other items: the bot
## kills eight enemies (86 XP, still level 1) and dies on floor 1 in round 128, its finds a Bronze Ring of Strength of the
## Magi, 15 gold and a Potion of Heal Wounds. With develop's code and data before the step (72571eaa, a scratch export)
## every pinned test printed its old pin (203 passed).
## Re-pinned for milestone 22's balance (2026-11-09, step 7, DECISIONS LV1, LV2, LV4, LV5, LV34, CU27): a standard
## monster takes 3 of the reference hero's hits from level 10 (k reaches 3 there; floor 1's enemies have more health),
## t falls to 13, a hit 4 levels apart changes 10 %, and a kill pays XP grown 6 % and gold from 7.5: the bot kills four
## enemies (47 XP, Gold ×8) and dies on floor 1 in round 55. With develop's code and data before the step (ad5f9dd6, a
## scratch export) every pinned test printed its old pin (203 passed).
## Re-pinned for the user's choice after step 7 (2026-11-09, DECISIONS LV3's amendment): the shrine's guardian stands at
## its band's top, so floor 1's Ogre is level 5 (7 before): the bot kills ten enemies (115 XP, Gold ×48) and dies on
## floor 2 in round 162. With develop before the change (833fbb6d) the whole suite printed every old pin (3264 passed).
## Re-pinned for the user's item 1 of 2026-11-14 (DECISIONS UL1): a chest's items fall on its cell and RunBot steps
## onto a pile beside it to take them, so its walk changes: eleven kills (122 XP, Gold ×80) and death on floor 2 in
## round 181, with the same three finds (the Bronze Ring, the Potion of Heal Wounds and the gold); the entity ids after
## the first opened chest shift by its pile. With develop before the change (f30a4cc8, a scratch export) the three
## pinned runs printed their old pins.
## Re-pinned for BE phase A2 (2026-11-30): DD's stash chest left floor 0 (every later entity id shifts down by one
## and its cell beside the spawn is free) and the champion rooms left the floors (no door, no champion:<f> draw), so
## the bot walks otherwise: the same eleven kills (122 XP, Gold ×80) and three finds, death on floor 2 in round 173.
const GOLDEN_CHECKSUM := "fe9cc80fd0bc5ff54ba2bc609b068ebe"
## Addition (DECISIONS FR7, FR6): the checksum of the same run without the trap rules (GameConfig.traps null): the pin
## of milestone 19's step 1, before the traps, so a test proves that the traps moved nothing but what they set off.
## Re-pinned for milestone 22's levels (step 1): the same death to the shrine's Ogre in round 12, the trap props left
## out.
## Re-pinned for milestone 22's ladder (step 2): the same death on floor 1 in round 95, the trap props left out.
## Re-pinned for milestone 22's gear (step 4): the same death on floor 1 in round 95, the trap props left out.
## Re-pinned for milestone 22's spells (step 5): the same death on floor 1 in round 128, the trap props left out.
## Re-pinned for milestone 22's balance (step 7): the same death on floor 1 in round 55, the trap props left out.
## Re-pinned for the guardian at its band's top (after step 7): death on floor 2 in round 183, the trap props left out.
## Re-pinned for the chests' piles (DECISIONS UL1): the same three finds, death on floor 2 in round 177, the trap props
## left out.
## Re-pinned for BE phase A2 (no stash chest, no champion rooms): ten kills (115 XP), the same three finds, death on
## floor 2 in round 172, the trap props left out.
const TRAPLESS_CHECKSUM := "c1f3abb73327358331567b3699e8667a"
## The checksum of the same run without the stealth rules (GameConfig.stealth null, DECISIONS ST21): the pin before
## milestone 10. Re-pinned with GOLDEN_CHECKSUM for the 43 properties (milestone 16 step 2): the same two rings roll
## other properties; and for the pools (milestone 16 step 4): the same three finds. And for the tables (milestone 16 step
## 6): the same death in round 163, which stealth does not change. And for the biomes and dressing (step 7): the same
## run alive at round 200 in the Marble Halls, which stealth does not change. And for milestone 17's attributes and
## stats (step 1): the same run with the new hero numbers, which stealth does not change. And for milestone 17's gear
## (step 2): the same run with other properties on the finds and the vest's Armour, which stealth does not change. And
## for milestone 17's races and classes (step 3): the same run as a Human Adventurer, which stealth does not change.
## And for milestone 17's balance (step 4): the same death on floor 1 at round 70, which stealth does not change.
## And for the level curve: the same death on floor 1 at round 89, which stealth does not change. And for milestone 19's
## furnished rooms (step 1): the same run alive on floor 1 at round 200 with 15 kills, which stealth does not change.
## And for milestone 19's traps (step 2): the same blade trap in round 108, which stealth does not change (the bot never
## sneaks, so it finds no trap either way).
## And for milestone 22's levels (step 1): the same death to the shrine's Ogre in round 12, which stealth does not
## change.
## And for milestone 22's ladder (step 2): no longer the pinned run's own checksum: without stealth a sighting notices
## at once and hearing is 2 (ST21), so floor 1's fights come in another order and the bot kills ten enemies (116 XP),
## reaches floor 2 and dies there in round 160 (with stealth: six, on floor 1, in round 95).
## And for milestone 22's gear (step 4): the same ten kills and death on floor 2 in round 160, other hits (the Sword's
## Basic Attack, the shares), which stealth does not change.
## And for milestone 22's spells (step 5): the same ten kills (116 XP), death on floor 2 in round 166 (160 before: Guard's
## cost, the staff's Spell Power, Fireball's share, the chests' picks), which stealth does not change.
## And for milestone 22's Colosseum and Abyss (step 6, DECISIONS LV29): the potions heal a share (the kit's Health
## Potion 30 % of Max Health, 17 of 55 in place of 15), so the bot's fights turn out otherwise: nine kills (93 XP) and
## death on floor 1 in round 131 (proven: with the potions' old data the old checksum holds). The pinned run with
## stealth and the trapless run hold.
## And for milestone 22's balance (step 7): the fitted curves (k, t, the gap, XP and gold) change every fight: seven
## kills (79 XP, Gold ×33) and death on floor 1 in round 125. The pinned run with stealth and the trapless run moved too.
## And for the guardian at its band's top (after step 7, LV3's amendment): nine kills (92 XP, Gold ×40) and death on
## floor 1 in round 135.
## And for the chests' piles (DECISIONS UL1, 2026-11-14): RunBot steps onto them, so it walks otherwise: eleven kills
## (122 XP, Gold ×88), the same three finds, death on floor 2 in round 182.
## And for BE phase A2 (2026-11-30: no stash chest on floor 0, no champion rooms): the same eleven kills (122 XP, Gold
## ×88) and three finds, death on floor 2 in round 175.
const PLAIN_CHECKSUM := "81a95dfef850a5788ba3afa7eb6be55d"
## How many problems the soak prints.
const MAX_SHOWN := 20
## The timing guard's budget for three chasers' steps and the field of view, as a multiple of a fixed reference work
## measured in the same test (an 8-way flood of the room, [constant REFERENCE_FLOODS] times, plain GDScript): a slower
## or loaded machine slows both alike, so the guard keeps catching a search that explores too much without failing on
## the machine (2026-10-30, docs/status/test_gate.md: a fixed 16 ms failed at 19-21 ms on a slower computer). Measured
## at about 1.0 (5.3 ms against 5.4 ms); the search replaced in wave 5 cost about 20 times the reference (106 ms).
const CHASE_BUDGET_RATIO := 3.0
## How many floods the reference work does.
const REFERENCE_FLOODS := 4


func test_the_bot_run_is_pinned_and_reproducible() -> void:
	var first := _play(SEED, ROUNDS)
	var second := _play(SEED, ROUNDS)
	assert_eq(first["state"], second["state"], "two runs end in the same state")
	assert_eq(first["log_md5"], second["log_md5"], "with the same visual log")
	assert_true(int(first["accepted"]) > 0)
	var checksum: String = (first["state"] as String).md5_text()
	if GOLDEN_CHECKSUM.is_empty():
		fail("GOLDEN_CHECKSUM is not pinned yet: %s (rounds %d, floor %d, ended %s)\n%s" % [checksum,
			first["rounds"], first["floor"], first["ended"], first["state"]])
		return
	assert_eq(checksum, GOLDEN_CHECKSUM, "the pinned run (re-pin only after an intended change)\n%s" % first["state"])


## DECISIONS SM5, SM21: the props:<f> stream draws nothing the run depends on, so the pinned run with properties is
## the run without them, but for the rolled finds' records and names (the bot never wears a found ring).
func test_item_properties_change_only_the_finds() -> void:
	# Milestone 22 step 1 played both runs on the level-free rules (RunFixture.level_free), where the bot lived to find
	# the rings; step 2's bands (floor 1 at levels 1 to 5, DECISIONS LV7) give them back the shipped rules.
	var rolled_game := DB.config.duplicate() as GameConfig
	var plain_game := DB.config.duplicate() as GameConfig
	plain_game.smith = null
	var rolled := (_play(SEED, ROUNDS, false, rolled_game)["state"] as String).split("\n")
	var plain := (_play(SEED, ROUNDS, false, plain_game)["state"] as String).split("\n")
	assert_eq(rolled.size(), plain.size())
	var props := RegEx.create_from_string(", \"props\": \\[[^\\]]*\\]")
	for i: int in rolled.size():
		var line := rolled[i]
		if line.begins_with("bag "):
			assert_true(line != plain[i], "the rings carry properties")
			assert_eq(props.sub(line, "", true), plain[i], "the same bag but for the properties")
		elif line.begins_with("tracker "):
			assert_eq(line.get_slice(" found=", 0), plain[i].get_slice(" found=", 0), "the same kills, XP and levels")
		else:
			assert_eq(line, plain[i])


## DECISIONS ST21: without the stealth rules the pinned run is exactly the run before milestone 10.
func test_without_stealth_the_run_keeps_its_old_checksum() -> void:
	var plain_game := DB.config.duplicate() as GameConfig
	plain_game.stealth = null
	var state: String = _play(SEED, ROUNDS, false, plain_game)["state"]
	assert_eq(state.md5_text(), PLAIN_CHECKSUM, "the run without stealth\n%s" % state)


## DECISIONS FR6, FR7: without the trap rules the pinned run is exactly the run of milestone 19's step 1.
func test_without_traps_the_run_keeps_its_step_one_checksum() -> void:
	var trapless := DB.config.duplicate() as GameConfig
	trapless.traps = null
	var state: String = _play(SEED, ROUNDS, false, trapless)["state"]
	assert_eq(state.md5_text(), TRAPLESS_CHECKSUM, "the run without traps\n%s" % state)


func test_another_seed_keeps_every_round_consistent() -> void:
	var report := _play(777, 250, true)
	var problems: PackedStringArray = report["problems"]
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, MAX_SHOWN)))
	assert_true(int(report["accepted"]) > 0)


# Wave 5 timing guard (appendix_play: a held walk hitched in the frame a round resolved, where one queued chaser's
# failing A* cost about 10 ms). A hero at the end of a corridor off a 26 x 21 room, an Ogre beside it sealing the
# corridor, three Ogres chasing from the room: each one's entity-blocked search can only fail before its
# entity-ignoring fallback decides (G27), and the searches used to explore the whole room first (31-38 ms per chaser
# with the old search). Their chase steps and the field of view, each the fastest of 5 runs, must fit in
# [constant CHASE_BUDGET_RATIO] times the reference work (also the fastest of 5). What is left is mostly each
# fallback's own search across the room (Unity's FIFO tie rule explores every equally short route), 1-3 ms each.
func test_chasers_of_a_hero_sealed_in_a_corridor_stay_within_the_round_budget() -> void:
	var fx := RunFixture.make()
	var rows: Array[String] = []
	for y in 28:
		var row := ""
		for x in 28:
			var wall := x == 0 or y == 0 or x == 27 or y == 27 or (y >= 22 and x != 3)
			row += "#" if wall else "."
		rows.append(row)
	fx.arena(rows, Vector2i(3, 26))
	var hero := fx.run.player
	fx.spawn(&"enemy.ogre2", Vector2i(3, 25))
	var chasers: Array[Entity] = []
	for cell: Vector2i in [Vector2i(6, 8), Vector2i(14, 4), Vector2i(22, 15)]:
		var ogre := fx.spawn(&"enemy.ogre2", cell)
		ogre.brain.noticed = true
		ogre.brain.last_seen = hero.cell
		ogre.brain.refresh()
		chasers.append(ogre)
	var reference_ms := INF
	for _run_index in 5:
		var started := Time.get_ticks_usec()
		_reference_work(rows)
		reference_ms = minf(reference_ms, (Time.get_ticks_usec() - started) / 1000.0)
	var spent := 0.0
	var steps := PackedStringArray()
	for ogre: Entity in chasers:
		var best := INF
		var step: Action = null
		for _run_index in 5:
			var started := Time.get_ticks_usec()
			step = ogre.brain.chase_step()
			best = minf(best, (Time.get_ticks_usec() - started) / 1000.0)
		spent += best
		steps.append("%s %.2f ms" % [ogre.cell, best])
		var move := step as MoveAction
		assert_not_null(move, "%s: the entity-ignoring path walks it toward the corridor (G27)" % ogre.cell)
		if move != null:
			assert_true(Dir8.chebyshev(move.to, Vector2i(3, 22)) < Dir8.chebyshev(ogre.cell, Vector2i(3, 22)),
					"%s steps toward the corridor" % ogre.cell)
	var fov_best := INF
	for _run_index in 5:
		var started := Time.get_ticks_usec()
		fx.run.update_fov()
		fov_best = minf(fov_best, (Time.get_ticks_usec() - started) / 1000.0)
	spent += fov_best
	var budget := CHASE_BUDGET_RATIO * reference_ms
	assert_true(spent < budget, "three chases and the field of view took %.2f ms (budget %.2f: %.1f x the reference's"
			% [spent, budget, CHASE_BUDGET_RATIO] + " %.2f): %s, %s" % [reference_ms, ", ".join(steps),
			"fov %.2f ms" % fov_best])
	fx.dispose()


# A fixed amount of plain GDScript work, independent of the code under test, to measure this machine's speed right now:
# an 8-way flood of the open cells of [param rows] (no corner cutting), [constant REFERENCE_FLOODS] times.
static func _reference_work(rows: Array[String]) -> int:
	var height := rows.size()
	var width := rows[0].length()
	var open := PackedByteArray()
	open.resize(width * height)
	for y in height:
		for x in width:
			open[y * width + x] = 1 if rows[y][x] == "." else 0
	var reached := 0
	for _flood in REFERENCE_FLOODS:
		var seen := PackedByteArray()
		seen.resize(width * height)
		var queue := PackedInt32Array([width + 1])
		seen[width + 1] = 1
		var head := 0
		while head < queue.size():
			var cell := queue[head]
			head += 1
			var cx := cell % width
			@warning_ignore("integer_division")
			var cy := cell / width
			for d: Vector2i in Dir8.ALL8:
				var nx := cx + d.x
				var ny := cy + d.y
				if nx < 0 or ny < 0 or nx >= width or ny >= height:
					continue
				var next := ny * width + nx
				if open[next] == 0 or seen[next] == 1:
					continue
				if d.x != 0 and d.y != 0 and (open[cy * width + nx] == 0 or open[ny * width + cx] == 0):
					continue
				seen[next] = 1
				queue.append(next)
		reached += queue.size()
	return reached


# Plays [param rounds] bot rounds from [param run_seed]; returns {"state", "log_md5", "accepted", "rounds", "floor",
# "ended", "problems"}. [param check] verifies every batch and the state after it (RunInvariants), and reports any
# refusal of the bot's action (RunBot only proposes accepted actions). [param game] replaces DB.config (RunFixture.make).
func _play(run_seed: int, rounds: int, check: bool = false, game: GameConfig = null) -> Dictionary:
	var fx := RunFixture.make(run_seed, null, true, game)
	var run := fx.run
	var log_text := PackedStringArray([RunFixture.batch_text(fx.opening)])
	var problems := PackedStringArray()
	var model := RunReplayModel.new()
	if check:
		model.apply_batch(fx.opening, problems, "opening")
		model.check_against(run, problems, "opening")
	var accepted := 0
	for i in rounds:
		if run.ended:
			break
		var action := RunBot.next_action(run)
		var result := run.submit(action)
		if not result.accepted:
			if check:
				var script := action.get_script() as Script
				problems.append("round %d: the bot's %s was refused: %s" % [i, script.get_global_name(),
					result.reason])
			result = run.submit(WaitAction.new())
		if result.accepted:
			accepted += 1
			var batch := fx.last_batch()
			log_text.append(RunFixture.batch_text(batch))
			if check:
				var where := "round %d" % batch.round_index
				RunInvariants.check_batch(run, batch, problems, where)
				RunInvariants.check_state(run, problems, where)
				model.apply_batch(batch, problems, where)
				model.check_against(run, problems, where)
	var report := {"state": RunFixture.state_text(run), "log_md5": "\n".join(log_text).md5_text(),
		"accepted": accepted, "rounds": run.turns.round_index, "floor": run.floor_index, "ended": run.ended,
		"problems": problems}
	fx.dispose()
	return report
