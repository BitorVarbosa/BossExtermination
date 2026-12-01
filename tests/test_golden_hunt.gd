extends TestCase
## The hunt's golden simulation (GDD §18.9 "Golden simulation"; DD's tests/test_golden_sim.gd is the template): seed
## 12345, Morvath, Standard, the Warden (the only boss of M3a). The island's world hash after the build is pinned; a
## deterministic bot (HuntBot) plays [constant ROUNDS] rounds through the real WorldSession and the md5 of the final state
## (HuntFixture.state_text) is pinned; the visual log of every batch, seen stamps included (HuntFixture.batch_text), is
## compared between two runs, not pinned.
##
## Why it is stable: every gameplay draw comes from the hunt's named SeededRng streams (GDD §18.3), roaming hashes its
## goals, the bot reads only public state and scans in Dir8.ALL8 or registration order, and the process-wide counters
## (item, condition and passive uids) never reach the text or any choice.
##
## What may change it, deliberately: the WorldBuilder and the content it places (the world hash and everything after),
## spawning and loot rolls, the AI, combat, skills, items, the round's order, the content in data/, or HuntBot's rules.
## After such a change, check that the new behaviour is the intended one, then re-pin with the values the failure
## message prints (it also prints the state, so a diff against the old one shows what moved). Never re-pin to silence an
## unexplained change.

## The pinned hunt's seed (App.DEV_SEED).
const SEED := 12345
## Bot rounds of the pinned hunt.
const ROUNDS := 300
## The world hash of the island of [constant SEED] (BuiltWorld.world_hash, B4's determinism hash), pinned in B7b
## (2026-11-30). Re-pinned once in BE phase E1 (2026-12-01), B7b's 1813619889 → the value below. Why it moved: the
## spawn step keeps only the kinds whose lowest level is not above the cell's depth level (GDD §10.10 step 2, E1's rule
## change: no Rat King or Owlbear in R1's inner half, no Ogre Brute or Shadow Wraith on R2's inner edge), so some
## cells draw other kinds from the same stream; the terrain, regions, sites and loot are unchanged.
const WORLD_HASH := 1048528421
## The md5 of HuntFixture.state_text after [constant ROUNDS] HuntBot rounds from [constant SEED], pinned in B7b
## (2026-11-30): the Warden alive at round 300, level 2, at stage 2 with 22 director undead risen.
## Re-pinned once at gate D (2026-11-30), B7b's "394282cd1c6b8fa117e5fd0c0c7eb0d0" → the value below. Why it moved:
## chests now grant XP (GDD §6.6). D3's tuning gave the island's chest templates XP (they had none: §6.11 counted
## 381 base XP from chests), and the gate made it ring-scaled in the core (InteractAction.chest_base_xp,
## EntityTemplate.chest_xp_units: round(1.5 × K(the ring band's low)), 9 / 12 / 15, a big chest ×3). The bot opens one
## R1 chest in its 300 rounds: +7 XP (9 × 0.8), so the hero's XP and the tracker's XP rise; nothing else changes (same
## level, kills, bag, map). D1's performance work moves nothing (behaviour-preserving: the pin held on HEAD plus D1's
## files), and nothing of D2, D4 or the gate's other settlements runs in this state (the pin held on the combined tree
## with HEAD's two chest files). D3's flat 12 / 36 alone had given "585c83258f8a93a11753779c1b7aa7c8".
## Re-pinned once in BE phase E1 (2026-12-01), gate D's "03aae5391cf69ff403864e512b6f8690" → the value below: the
## Warden now dies at round 284, level 2, at stage 2 with 22 director undead risen (B7b's test bot, which walks its
## regions by ring and never flees: not the balance bot). Why it moved: E1's balance pass changed what this hunt
## meets and earns: the island's creatures (the world hash above), the ring leash (an engaged creature inward of its
## home's ring evades; roam goals stay in the home's ring), summons sharing their summoner's home, the kill XP
## factor (×1.3 on creature kills), the Standard hunt XP rate (×0.8 → ×1.1), Undead Rising's numbers (stage 3's
## period 45, waves of 3) and Goblin Purses' two sacks (GDD §3, §6.6, §10.10, §11.3, §12.7, §13.4).
const GOLDEN_CHECKSUM := "a69eaae6a2f14c47e5cf77a21f2b7b4e"


func test_the_islands_world_hash_is_pinned() -> void:
	var fx := HuntFixture.make(SEED)
	var world_hash := fx.session.world.world_hash
	var attempt := fx.session.world.attempt
	fx.dispose()
	assert_true(world_hash != 0, "the build hashes its island")
	if WORLD_HASH == 0:
		fail("WORLD_HASH is not pinned yet: %d (attempt %d)" % [world_hash, attempt])
		return
	assert_eq(world_hash, WORLD_HASH, "the pinned island (re-pin only after an intended change)")


func test_the_bot_hunt_is_pinned_and_reproducible() -> void:
	var first := _play(SEED, ROUNDS)
	var second := _play(SEED, ROUNDS)
	assert_eq(first["state"], second["state"], "two hunts end in the same state")
	assert_eq(first["log_md5"], second["log_md5"], "with the same visual log, seen stamps included")
	assert_true(int(first["rounds"]) > 0)
	var checksum: String = (first["state"] as String).md5_text()
	var summary := "rounds %d, ended %s, refused %d" % [first["rounds"], first["ended"], first["refused"]]
	if GOLDEN_CHECKSUM.is_empty():
		fail("GOLDEN_CHECKSUM is not pinned yet: %s (%s)\n%s" % [checksum, summary, first["state"]])
		return
	assert_eq(checksum, GOLDEN_CHECKSUM, "the pinned hunt (%s; re-pin only after an intended change)\n%s"
			% [summary, first["state"]])


func test_the_visual_log_differs_between_seeds() -> void:
	var a := _play(SEED, 20)
	var b := _play(SEED + 1, 20)
	assert_ne(a["log_md5"], b["log_md5"], "another seed, another hunt")


# Plays [param rounds] HuntBot rounds of a hunt of [param run_seed]; returns {"state", "log_md5", "rounds", "ended",
# "refused"}.
func _play(run_seed: int, rounds: int) -> Dictionary:
	var fx := HuntFixture.make(run_seed)
	var played := fx.play_hunt_bot(rounds)
	var log_text := PackedStringArray([HuntFixture.batch_text(fx.opening)])
	for batch: VisualBatch in fx.batches:
		log_text.append(HuntFixture.batch_text(batch))
	var report := {"state": fx.state_text(), "log_md5": "\n".join(log_text).md5_text(), "rounds": played,
		"ended": fx.session.ended, "refused": fx.refused}
	fx.dispose()
	return report
