# E1 balance pass: status (2026-12-01)

Carried into the GDD on 2026-12-01.

Step E1 of phase E (`M3A_PLAN.md`; GDD §3 "Pacing targets" and its tuning levers, §6.6, §6.11, §10.10, §11.3, §12.7,
§13.4, §19.11-19.13): the balance pass of the Warden against Morvath on a Standard hunt, measured with D3's hunt bot
(`tools/balance/hunt_bot.gd`, improved here) over D3's 50 seeds (20261130 + 7919 × i). This file is the tuning log
the lead carries into the GDD: every change with its old value or rule, the new one, the GDD section, the reason and
its measured effect. The sweep reports are in the session scratchpad's `review_e1_balance/` (`e1_00_baseline.md`
before, `e1_final.md` after, one `.md` report and one `.jsonl` record file per sweep, `sweeps.md` the index).

**Verdict: the pass reaches four of the six targets and misses two.** Early deaths are gone, the level curve sits
within one level of §19.12 at turns 260 and 560, the winning turn is inside 900-1,100 and no loss is CORRUPTED; but
the bot wins 6 of 50 hunts (12 %, target ≥ 50 %) and meets the boss at level 14 (target 12-13). After 12 measured
main-line sweeps (and 13 side experiments) the step stopped, as it asks, with the best state below. What still kills
is stage 4's undead and the lair (section 4).

## 1. Targets: before and after (50 seeds each)

| Measure | Before (HEAD, `e1_00_baseline`) | After (`e1_final`) | Target | Met |
|---|---|---|---|---|
| Wins / DIED / CORRUPTED | 0 / 50 / 0 | **6 / 44 / 0** (12 %) | ≥ 50 % wins | no |
| Winning turn p10 / p50 / p90 | — | 1,004 / **1,049** / 1,139 | p50 900-1,100 | yes |
| Level p50 at turn 150 / 260 / 450 / 560 / 700 / 800 / 900 | 2 / **3** / 4 / **5** / 7 / 8 / 9 | 3 / **4** / 7 / **8** / 10 / 12 / 13 | 3 / 5 / 7 / 9 / 10 / 12 / 12-13 (within 1 at 260 and 560) | yes |
| Level entering the boss fight p50 (wins; all 12 who fought) | — | 14 (14) | 12-13 | no (one above) |
| CORRUPTED share of losses | 0 % | 0 % | ≤ 25 % | yes |
| Deaths before turn 100 · before 400 | 3 · 16 (first at 68, 78, 98) | **0** · 3 (first at 138) | none before 100 | yes |
| Deaths by stage 1 / 2 / 3 / 4 / 5 / lair | 7 / 9 / 8 / 22 / 1 / 3 | 1 / 2 / 7 / 19 / 4 / 11 | — | |
| XP earned per hunt (mean; wins) | 232 | 699 (wins 1,104) | ≈ 920-1,040 by the lair (§6.11) | |
| Kills · chests · quests · regions (mean) | 44 · 5.1 · 0.9 · 5.3 | 75 · 6.8 · 1.7 · 8.1 | ≈ 60 · 12 · 4 · 9 by a win | |
| Turn of L5 · L9 · L13 p50 (reached) | 461 (22) · 872 (2) · — | 282 (48) · 601 (35) · 842 (14) | 260 · 560 · 885 | |
| Lair Intel 1 / 2 / 3 p50 | 91 / 182 / 437 | 102 / 206 / 407 | 150 / 350 / 550 | |
| Boss fights · rounds of a win (p50) | 0 | 12 · 18 | 15-25 | |
| Damage on the boss / taken per boss round (mean) | — | 44 / 24.6 | ≈ 49 / ≈ 23-25 | |

## 2. Tuning log (for the GDD)

Effects are the 50-seed sweeps of `review_e1_balance/` (named in brackets); "L260 / L560" is the level p50 at those
turns, "<100 / <400" the deaths before those turns.

| # | What | Old | New | GDD | Reason | Measured |
|---|---|---|---|---|---|---|
| 1 | **Ring leash** (rule, `Leash.prelude`, `Leash.inward`) | an engaged creature evades only past its leash (14 from home) | it also evades when it stands in a ring inward of its home's ring (an R2 creature on an R1 cell, an R1 creature in R0); director hunters and the boss keep their own rules | §11.3 "Leash" | R2 Ogre Brutes and R1 packs chased an L1 hero to the camp (4-5 Ogre deaths in stage 1); retreating toward the camp now always sheds the outer rings' pursuers, so the Heartland is a refuge | with 2 and 3 (`e1_01_rings`, HEAD's bot): <100 3 → 0, <400 16 → 2, XP 232 → 297 a hunt; more hunts reach stage 4 (deaths there 22 → 37) |
| 2 | **Roam goals in the home ring** (rule, `Roaming.is_goal_ok`) | within the roam radius; never R0 for a Hostile | also never in a ring other than the home's | §11.3 "Roam goal" | an R2 creature on R2's inner edge roamed up to 6 cells into R1 | with 1 |
| 3 | **Kinds by depth level** (rule, `CreaturePlacer._choices`) | a kind is drawn when its level range meets the ring band, its level then raised to the kind's floor (`fit_level`) | also only when its lowest level is not above the cell's depth level (§10.10 step 3 without the jitter) | §10.10 step 2, §19.4 "Kind level ranges also gate placement" | L3 Rat Kings with 4 summons sat 8-12 cells from the camp (R1's inner edge, depth 1-2); Ogre Brutes and Shadow Wraiths (from L6) on R2's inner edge (depth 5). Now Rat Kings and Owlbears appear from depth 3 (R1's outer half, d ≥ 16), Ogres and Wraiths from depth 6 (d ≥ 23.5) | with 1 (the census: R1's Rat Kings 1.7 → 1.0, Owlbears 1.7 → 1.1, replaced by boars; R1 XP 90 → 87) |
| 4 | **Summons share their summoner's home** (rule, `SpawnMinionEffect.apply`) | a summon's home is where it appears | an island summoner's summons take its home | §11.3 "Home" (summons) | an R2 Rat King at the border raised rats on R1 cells, whose R1 home the ring leash did not cover: an L2 hero died to L8 rats at turn 98 | `e1_x_rate11` → `e1_10_summonhome`: <100 1 → 0, <400 6 → 3; wins 5 → 6 |
| 5 | **Goblin Purses** (data, `quest_goblin_purses.tres`) | COLLECT Coin Sack ×3 | ×2 (offer text "two of their sacks") | §13.4 quest 7 | near-impossible as written: R0-R1 hold 2.1 Coin Goblins on average, 35 of 50 islands fewer than 3, 7 none (14 fewer than 3 even with R2); the bot turned in 4 of 36 | turned in 4 / 36 → 16 / 39 (`e1_final`; 13 / 44 the first sweep). 20 of 50 islands still have fewer than 2 goblins in R0-R1 (R2's count) |
| 6 | **Kill XP factor** (rule + data, `LevelRules.kill_xp_factor`, `levels_rules_be.tres`) | kill = round(6 × 1.06^(L−1) × rank_reward), K the same | kill = round(1.3 × 6 × 1.06^(L−1) × rank_reward) (champions ×3, summons and director spawns ×0.5 on top); K (chests, quests, regions, clue sites) unchanged | §6.6 "Kill", §6.11 supply | §6.11's per-kill averages (R1 5.9, R3 14.0) do not follow from §19.4's Minion-heavy tables and M3a's Woods-only R3 (4.5 and 10.8 measured). ×1.3 on kills alone brings the island to §6.11's rows: R0-R1 94.6 → 122.1 base XP (§6.11 122), R2 333 → 427 (416), R3 10.8 → 14.1 a kill (14.0); every other source stays a whole multiple of K. Worked values: an R1 Standard kill 6 / 7 / 8 → 8 / 9 / 10, a Minion 2 → 2-3, a Strong 12 / 13 / 15 → 16 / 18 / 20 | `e1_05_bot4` → `e1_x_bot4_kill13`: L260 3 → 4, L560 5 → 6, XP 305 → 427, <400 9 → 4 |
| 7 | **Standard hunt XP rate** (data, `WorldConfig.hunt_xp_rate`) | ×0.8 (decided, ruling R1) | **×1.1** (Expert ×0.7 → ×0.9625 to keep the ratio; no Expert config exists in the data yet) | §3 "Hunt XP rate", §6.6, §19.12 | §3's levers name the rate first for level misses; after 1-6 the curve still missed by 2 levels at 560 (L7). ×1.0 gave L8 at 560 with the earlier bot (`e1_x_rate10`), but the bot's retreat rules (section 3) cost a level, so ×1.1 | `e1_x_rate09` L560 7; `e1_x_rate10` L260 4, L560 8; with the final bot `e1_x_waves_cap6` (×1.0) L560 7 → `e1_x_rate11` (×1.1) L560 8 |
| 8 | **Undead Rising: hunters** (data, `director_morvath_undead_rising.tres`) | at most 16 hunt at once | **6** | §12.7 rule 7, §12.5 | at stage 4's first re-pick every director undead within 30 (up to 35 raised in stages 1-3) converged: 10+ hunters on an L9-10 hero | 16 → 8 (`e1_06_bot5` → `e1_x_dir_cap8_off`, with 9): stage-4 deaths 21 → 14, boss fights 2 → 9; 8 → 6 (`e1_x_waves_cap8` → `e1_x_waves_cap6`): stage-4 deaths 29 → 24, CORRUPTED 4 → 2 |
| 9 | **Undead Rising: level offsets** | −1 / 0 / +1 / +2 / +3 / +4 by stage | −1 / 0 / 0 / +1 / +1 / +2 | §12.7 table, rule 5 | the seed cell 14-30 from the hero often lies a ring deeper: an R2 hero met L13-14 hunters (R3 depth + 2) | with 8 (16 → 8) |
| 10 | **Undead Rising: wave periods and sizes** | periods 60 / 50 / 40 / 35 / 30 / 25, sizes 2 / 3 / 4 / 5 / 6 / 8 | periods 60 / 50 / 45 / 45 / 40 / 40, sizes 2 / 3 / 3 / 3 / 4 / 5 (+1 per standing graveyard, live caps unchanged) | §12.7 table | stage 4 raised up to 46 undead (35 a stage in the bot's hunts): an on-curve Warden spent 30-38 of every 50 turns fighting them, so it never reached R3's structures or traders. Undead per stage at most (3 graveyards standing) 15 · 24 · 35 · 46 · 60 · 88 → 15 · 24 · 27 · 27 · 35 · 40 | `e1_09_bot8_dir` → `e1_x_waves_cap8`: wins 2 → 6, winning turn p50 1,192 → 991, stage-4 deaths 26 → 29 (more reach it), lair deaths 11 → 5 |

Tried and not kept (side sweeps, not in the tree):

| What | Measured | Why not |
|---|---|---|
| Minion reward 0.3 → 0.5 (§6.10) | `e1_x_minion05`: XP +1 %, L560 5 → 6 | too small: R1's Minions are half its creatures but the bot (like a player) kills few fleeing ones; the kill factor (6) matches §6.11 by itself |
| Morvath's Raise Skeletons cap 4 → 2 (§12.7, §19.13's first boss lever) | `e1_x_summons2`: identical to its control | no effect on the 4 fights of that sweep |
| Stage offsets −1 / 0 / 0 / 0 / +1 / +1 | `e1_x_rate11_off`: wins 5 → 6, stage-4 deaths 14 → 16 | inside the noise |
| Bot to the lair at L12 (13) | `e1_x_lair12`: wins 6 → 7, winning turn p50 1,049 → 1,139 | inside the noise, and later |

## 3. The bot (step 1: a fair proxy)

`tools/balance/hunt_bot.gd` (its doc comment lists the rules). It reads only what the presentation shows; the new
reads are the region's level band and the distance from the camp (the map's own "deeper is harder", §10.10), the
creatures' level badges, the stall's ring (§13.6: wares up to the ring band's top) and Lair Intel 2's circles.

| Change | Why (what a sensible player does) | Measured |
|---|---|---|
| Goes where a cell's depth level is ≤ its level + 2 (D3: a whole ring once its band began at its level) | D3's L1 bot walked to R1's far edge (the R1 clue site 18 cells out) into L6 creatures | with the margins: `e1_01` → `e1_02` XP 297 → 334 |
| Prey up to +2 (1), quest prey +3 (2), flees from +4 effective levels (+3): the badge's EVEN band | D3's L1 bot left R1's L3 boars alone and starved | (same) |
| Opens on a fleeing quest target with a ready skill (Shield Bash's stun) | a Coin Goblin runs after the first blow | no measurable change (`e1_02` → `e1_03`: 13 / 44 turned in both); kept as the player's play |
| Skips chests within 3 of a seen creature too strong for it (a shrine's Living Armor) | D3 walked 40 turns to a shrine and opened it at L4 | |
| Quest prey in view, or prey within 5, before a far chest | it walked past Coin Goblins to chests | |
| Never turns its back on a director hunter or the boss (no leash, same speed) | it fled hunters for 30 turns, taking a blow each turn | |
| Backs off toward the camp from a too-strong threat or a pack (3 foes worth a fight, 2 below half HP) | it fought L5 Rat King packs at L1 beside the camp; R0 now sheds them (change 1) | `e1_04_bot3` → `e1_05_bot4`: <100 1 → 0, <400 13 → 9 |
| 5 Health Potions from turn 400, 8 before the lair (3 and 5); refits at the deepest seen stall once a stage with 150 gold | it entered the lair with hundreds of gold unspent | |
| Destroys the boss structures it has seen or Lair Intel 2 circled, once within 3 levels (on the way, 20 cells, after it goes for the lair) | §12.7: "Before the lair: destroy the graveyards" (each adds 1 to every wave and 3 phase-2 hunters) | structures 0 → 0.3 a hunt (wins 1.5) |

The sweep (`hunt_sweep.gd`) counts the structure walk and blows as objectives, reads the XP rate from the config and
counts the census with the kill factor.

## 4. What still fails, and why (findings for the lead)

1. **Stage 4 and the lair still kill 30 of 50 hunts** (19 in stage 4, 11 in the lair; most stage-4 dead are L8-12, a level or two under the curve).
   The undead come in a steady stream (39 slain a hunt, 81 in a win) and the bot has no tactics against them beyond
   fighting where it stands: no chokepoints, no retreat to a fountain (resting is refused with threats in view).
2. **The bot's gear lags**: item level 5-7 at hero level 13-14 (§19.13 assumes on-level gear). In the traced hunts it
   never saw R2's and R3's stalls (one trader a ring, off its route), so it shopped at item level ≤ 5; it finds ≈ 10 gear
   pieces (§19.14: 30-40 by a win) and opens ≈ 7 chests (≈ 12). Its blows on the boss are fine (preview 84 against
   §19.13's 50 at L13), its HP is not (≈ 150-190 against ≈ 211). A player who explores R2-R3 for their stalls would
   fare better; a bot that does is the next step if the win rate is to be measured on this bot.
3. **It meets the boss at level 14** because the clock, not Intel, sends it (lair push at turn 850 or at L13): the XP
   curve is on target at 260-900, so this is the bot's patience, not the supply.
4. **Quests**: 1.7 turned in a hunt (target 4). Meat for the Camp works (49 / 50); The Rat King's Court 12 / 38 and
   Goblin Purses 16 / 39 depend on the island's draws; The Missing Scout (3 / 20) and Thin the Owlbears (3 / 14) are
   R2 quests the bot reaches late; Proof of the Shadow's R3 giver is almost never seen.
5. **Seen in the traces, left as they are**: the Warden wields any weapon that scores (Short Bows included, firing
   `skill.shoot`); the camp trader's wares are item level ≤ 5 all hunt (§13.6 as designed).

## 5. GDD conflicts this pass resolves (to carry into the GDD)

- **§6.11 against §19.4** (change 6): §6.11's averages (R1 5.9, R3 14.0 a kill) assumed fewer Minions and more Strong
  kinds than §19.4's tables give. The kill XP factor ×1.3 restores §6.11's supply; §6.6's "Kill" row, its worked
  values and §6.10's and §19.13's Kill XP columns take the factor; K stays the unit of the other rows.
- **§3's decided ×0.8** (change 7): the rate is now ×1.1 (Expert ×0.9625 in proportion); §3's "XP to reach level 5 / 9
  / 12 / 13 / 15 … at ×0.8" and §6.11's "≈ 1,980 earned" are to be recomputed.
- **§10.10 step 2, §11.3, §12.7, §13.4**: changes 1-5 and 8-10 as above; §12.7's "Undead per stage at most" line
  becomes 15 · 24 · 27 · 27 · 35 · 40 and "at most 16 director undead hunt at once" 6.

## 6. Checks (mirror `mirror_e1`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` (and with `-d --ignore-error-breaks`) | CHECK OK 856 scripts, 20 scenes, 0 warnings |
| Whole suite, `tests/test_runner.tscn` (after the last code change) | **TESTS: 2503 passed, 0 failed** (209 files), 518 s; the timing tests inside their budgets: the worst case 10.2 ms, ratio 0.141 (gate D 0.183; it now has 6 hunters, the hunt cap) |
| Golden pins (`test_golden_hunt`, re-pinned once, the reasons beside them) | `WORLD_HASH` 1813619889 → 1048528421 (change 3); `GOLDEN_CHECKSUM` 03aae539… → a69eaae6… (changes 1-10: B7b's test bot now dies at round 284, level 2, stage 2) |
| Tests moved, each with its reason in a comment | `test_bosses_content::test_undead_rising_values`, `test_director_undead` (stage 3's wave, the hunt cap, the far step), `test_hunt_timing` (the worst case's hunters = the cap), `test_run_world_session`, `test_world_content` (the rate) |
| New tests | `tests/test_e1_balance.gd` (5): the kill XP factor, the ring leash, roam goals in the home ring, kinds by depth level, summons sharing the summoner's home |
