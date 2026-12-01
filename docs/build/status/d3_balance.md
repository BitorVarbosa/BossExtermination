# D3 hunt bot and pacing: status (2026-11-30)

Step D3 of phase D (`M3A_PLAN.md`; GDD §18.9 "Balance sweep", §3 "Pacing targets", §19.11-19.12, §6.6, §6.11): the
balance hunt bot, the sweep scene, the Warden-against-Morvath pacing run on Standard, its tuning, and what the bot
reveals about the game. Nothing is committed: the gate commits the wave.

**Verdict: the pacing misses §3's targets by a wide margin, before and after tuning.** All 100 measured hunts (50
before, 50 after) end DIED; none reaches the boss on the real data. The one tuning change (chest XP) moves the level
curve by about one level. Closing the rest needs a rule-level decision (section 4), which D3 reports and does not
make. The reports the lead should read are in the session scratchpad's `review_d3_balance/`: `pacing_before.md`,
`pacing_after.md` (a summary, then the full sweep), the per-hunt records `pacing_before.jsonl` / `pacing_after.jsonl`,
and two diagnostics, `diag_rate_1.2.md` and `diag_rate_1.6.md`.

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| The hunt bot | `tools/balance/hunt_bot.gd` (no `class_name`; tools preload it) | §18.9 |
| The sweep | `tools/balance/hunt_sweep.gd`, `tools/balance/hunt_sweep.tscn` | §18.9, §3, §19.11-19.15 |
| Tests (5) | `tests/test_balance_hunt_bot.gd` | §18.9 |
| Tuning | `data/world/chest_standard.tres`, `data/world/chest_big.tres` (`interact_xp`) | §6.6 |

`tests/fakes/hunt_bot.gd` (B7b's bot, the golden simulation's) is unchanged: the balance bot is a separate tool, so
the golden pins do not depend on it.

### 1.1 The bot

It plays through the real `WorldSession`, reading only what the presentation reads (`RunQueries`, explored and
visible cells, entities it has seen, POI states, the quest log, Lair Intel, the clock) and acting only through
`submit` and the free commands. It draws on no stream and scans in fixed orders: the same seed plays the same hunt
(tested). Policy, per §18.9 (the full rule list is the script's doc comment):

- **Heal** below 40 % HP: a Health Potion with a threat in view, else food when not Nourished; eats below 65 % when
  calm; drinks from a fountain beside it below 80 %, detours to a near one below 55 %.
- **Fight** what hunts it (`Dispositions.is_threat`): the boss first, then a summoner with summons alive, then the
  weakest; the best of the basic attack and the ready attack skills by the damage preview's mean (an area skill counts
  every hostile it covers; a skill wins from 85 % of the best, so Shield Bash and Cleave are used on cooldown); gap
  closers (Charge) at range.
- **What it can beat**: `effective_level` = level −3 for a Minion, +3 for a Strong creature, +3 more for a champion.
  Prey up to effective level + 1 (quest targets + 2); Timid and Skittish creatures only for a quest. A visible threat
  more than 2 effective levels above it (not the boss, not a director hunter) marks a danger zone (radius 6, 80
  rounds) it steps away from and explores around.
- **Recover** below 40 % with nothing to heal with: break off (a chaser that keeps stepping after it rarely lands a
  blow), the nearest ready fountain it knows, else a Scroll of Recall to the camp when far, else the walk back and a
  rest beside the campfire to 90 %.
- **Regions**: GDD §6.10's rule (R2 from L5, R3 from L9, the Necropolis only for the lair), plus one level of reach for
  every 12 idle rounds (at most 3, reset at each level-up), so it never waits forever in an emptied ring.
- **Quests**: accepts every quest it meets, turns them in (COLLECT when the bag holds enough; reward choice 0), walks to
  SCOUT sites, prefers KILL targets and the droppers of missing COLLECT items as prey, never sells, eats or opens what
  a quest needs.
- **Traders** (free commands while the stall is open): sells its bag's gear and spare Coin Sacks, buys Health Potions
  to 3 (5 before the lair), the best gear ware that scores as an upgrade it can wear (a reserve kept), the rumor while
  Lair Intel is below 3, a Scroll of Recall, bread when low on food. It walks to a trader when it has ≤ 1 potion and the
  funds, or for the rumor when the trader is within 15 cells.
- **Gear**: equips the bag's best upgrade by `gear_score` (Attack 2, Armor 1.5, Max HP 0.25, ... per point of the equip
  preview's rows).
- **The lair**: once Lair Intel 3 has marked it and the hero is level 13, or from turn 850 whatever its Intel (then it
  searches the Necropolis, its outline once Intel 1 drew it): first a trader for 5 potions if one is near, then the
  boss (or the lair cell, or the frontier toward it).
- **Loops**: drops its goals when it has not moved for 12 rounds, or visited 3 cells or fewer in 16 rounds of walking;
  a chest beside it that does not open (a disguised mimic) is ignored.

### 1.2 The sweep

```
godot_locked.sh --timeout 3000 --headless --path "$M" res://tools/balance/hunt_sweep.tscn -- --full \
    --report=PATH.md --records=PATH.jsonl [--title=TEXT]
```

`--quick` 10 seeds, `--full` 50 (M3a's one matchup is §18.9's grid), `--seeds=N`, `--first=K` (split over processes),
`--merge=A.jsonl,B.jsonl` (one report from several runs), `--trace=SEED` (every action with the hero's state and the
creatures in view), `--boss`, `--character`, `--expert`, `--max-rounds`. Seed i is 20261130 + 7919 × i. A Standard
hunt takes ≈ 6 s headless in the emulated editor (50 seeds ≈ 5 min), so the ARM64 export was not needed.

The report has: outcomes (win, DIED, CORRUPTED, the winning turn p10 / p50 / p90, the level and turn of the first
blow on the boss, boss rounds); the level by turn against §19.12; the turns and levels of the milestones (levels
3-13, rings, Lair Intel); the island's creatures at turn 0 by ring against §6.11's supply; the turn budget by activity
against §19.11 and by action kind; turns per stage (level at its start, XP, kills, deaths); XP by source (kills,
director undead, champions, summons, structures, chests, quests, regions, clue sites); counts (kills, chests, quests
per quest id with acceptance and turn-in, regions, structures, Intel); combat (damage per fight round, on the boss,
taken in the boss fight, the basic attack's preview on the boss, worn item levels, Attack and Max HP); gold flow
(earned, sales, found, quests, potions, other, purse; gear found); sustain (potions, food, fountains, rumors); deaths
by cause and stage; the bot's refusals and one row per hunt.

## 2. The numbers (50 seeds each; full tables in `pacing_before.md` and `pacing_after.md`)

| Measure (p50 unless marked) | Before | After | Target |
|---|---|---|---|
| Win / DIED / CORRUPTED | 0 / 100 / 0 % | 0 / 100 / 0 % | most win; CORRUPTED ≤ 25 % of losses |
| Winning turn · level at the boss | — · — | — · — | 900-1,100 · 12-13 |
| Level at turn 150 / 260 / 450 / 560 / 700 | 1 / 2 / 3 / 4 / 4 | 2 / 3 / 4 / 5 / 6 | 3 / 5 / 7 / 9 / 10 |
| Turn of L3 · L5 · L7 (hunts reaching it) | 275 (31) · 566 (10) · 721 (1) | 207 (38) · 480 (29) · 585 (7) | 150 · 260 · 450 |
| Level entering R2 · R3 | 2 · never | 4 · never | 5 at ≈ 260 · 9 at ≈ 560 |
| Lair Intel 1 / 2 / 3 (turn) | 91 / 182 / 362 | 91 / 182 / 366 | 150 / 350 / 550 |
| Turn of death p10 / p50 / p90 | 194 / 569 / 652 | 194 / 605 / 687 | — |
| Deaths in stage 4 (the undead hunt) | 21 | 24 | — |
| XP earned per hunt (mean) | 149 | 229 | ≈ 1,000 by a win |
| XP: kills · undead · chests · quests · regions · clues (mean) | 61 · 33 · 0 · 30 · 20 · 4 | 75 · 44 · 50 · 33 · 23 · 5 | — |
| Kills · chests · quests · regions (mean) | 35 · 4.3 · 0.9 · 4.8 | 40 · 5.0 · 1.0 · 5.3 | ≈ 60 · 12 · 4 · 9 by a win |
| Turns: travel · fights · objectives · quests · interact · recovery · idle (mean) | 175 · 127 · 11 · 38 · 34 · 63 · 21 | 183 · 141 · 13 · 45 · 40 · 67 · 18 | 430 · 230 · 80 · 60 · 60 · 40 · 0 |
| Damage dealt per fight round (mean) | 13.2 | 15.6 | — (L13 boss model ≈ 49) |
| Gold earned · gear found · potions drunk · fountains (mean) | 136 · 5.6 · 4.7 · 1.3 | 162 · 6.4 · 4.8 · 1.6 | 2,500-3,500 · 30-40 · — · — |
| Bot refusals | 0 | 0 | 0 |

The island at turn 0 (50 islands, base kill XP): R0 2 creatures, 8; R1 19 creatures, ≈ 90 (§6.11: 2 + 20, 122);
R2 36, ≈ 341 with its fixed Strong creatures (323 + 93); R3 48, ≈ 516, and the Necropolis 14, ≈ 161 (784 + 210).

**Diagnostics** (the mirror's `hunt_xp_rate` only, on the tuned data, 20 seeds; not a change):

| hunt_xp_rate | L at 260 / 450 / 560 / 700 / 800 | Outcome |
|---|---|---|
| 0.8 (decided) | 3 / 4 / 5 / 6 / — | 100 % DIED |
| 1.2 | 4 / 7 / 8 / 10 / 13 | 100 % DIED (stages 3-4) |
| 1.6 | 6 / 9 / 11 / 13 / 13 | 1 win in 20; L14-15 at the boss, first blow ≈ turn 861; the lair kills |

## 3. Tuning log (for the lead to carry into the GDD)

| # | What | Old | New | GDD | Reason | Measured |
|---|---|---|---|---|---|---|
| 1 | `chest.standard.interact_xp` | 0 | 12 | §6.6 "Chest: round(1.5 × K(low))", §19.12 (9 / 12 / 15 by ring) | Chests granted no XP: §6.11 counts 381 base XP from them. A template holds one number, so it takes R2's value, the mean over the rings' 6 / 8 / 10 chests plus 3 + 3 shrine chests (≈ 12.3). | with 2: +1 level at turns 260-700, L5 reached by 29/50 hunts instead of 10/50 (p50 turn 480 instead of 566), XP per hunt 149 → 229 |
| 2 | `chest.big.interact_xp` | 0 | 36 | §6.6 "Big chest: 3 × the chest" (36 / 45) | as 1 | (with 1) |

No rule was changed. Tried and reverted (not in the tree): the director's level offsets one lower at every stage
(−2..+3), and the hunt cap 16 → 8: each moved deaths later but no hunt was won, so they did not explain the gap, and
both are pinned by B6's `test_bosses_content` (they would need the gate to re-pin it).

**Golden pins.** Change 1 moves `test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible`: B7b's bot opens a
chest in its 300 rounds and now gains its XP. In D3's mirror (everyone's files) the state's md5 is
`585c83258f8a93a11753779c1b7aa7c8` (pinned `394282cd1c6b8fa117e5fd0c0c7eb0d0`); with the two chest files at HEAD the
test passes on the same tree, so the move is D3's alone. The world hash is unchanged. D3 does not re-pin (the gate
does, once).

## 4. What the bot reveals (findings and requests)

1. **The XP gap needs a rule-level decision (request to the lead and the user).** The island supplies ≈ 65 % of
   §6.11's XP and the bot realises ≈ 0.4 XP a turn after the rate in stages 1-3 (§6.11's route: 0.84 in R1, 1.0 in
   R2). The diagnostics say about ×1.5 the XP (a hunt XP rate near 1.2, chest XP included) puts this bot on §19.12's
   curve. §3's tuning-lever order names the hunt XP rate first for level misses; it is a decided value (×0.8), so D3
   did not move it. The alternatives are the XP sources (§6.6's K, the Minion reward 0.3) or the creature mix below.
2. **§6.11's R1 average (5.9 XP a kill) does not follow from §19.4's own Meadow table** (≈ 4.2 with the Skull Spider
   and the Pixie Flask, ≈ 4.75 measured on M3a's islands with the Woods' Owlbears): R1's packs are Minions. M3a's R3
   averages 10.8 against 14.0, since its R3 is the Woods without the Strong kinds of other biomes.
3. **Chest XP belongs in the core (request to D1 / the gate).** §6.6 scales it by the chest's ring (9 / 12 / 15, big
   27 / 36 / 45); `InteractAction._open_chest` grants the template's flat `interact_xp`. A ring-scaled grant (the
   chest's ring band low, `QuestRewards.kill_xp`) would replace D3's flat 12 / 36.
4. **Stage 4 is a wall for a hero below the curve**: up to 16 director undead hunt at the seed cell's level + 2 (cap
   14); 21-24 of 50 deaths fall in stage 4, and even the ×2-XP diagnostic dies there or in the lair. The early waves
   (offsets −1 / 0 / +1) seed 14-30 cells from the hero, so an R1 hero meets R2-level undead from turn 60 (Skeleton
   Spearman deaths in stages 2-3). §12.7's numbers are B6's; worth a look once the XP decision is made.
5. **Early deaths that look unfair** (≈ 15 of 50 before turn 400): Ogre Brutes (Strong, L6-9) roam from R2's inner
   edge into R1 (roam 6, leash 14): 4-5 deaths in stage 1; Rat Kings at R1's inner edge, 8-12 cells from the camp, are
   L3+ (their kind's floor) with up to 4 summoned rats, which kill an L1-2 Warden; Giant Rat packs of 2-4.
6. **Quests that stall**: Goblin Purses (3 Coin Sacks; ≈ 2 Coin Goblins in R1, Timid, they flee): 6 of 35 accepted
   were turned in; The Rat King's Court: 8 of 37; the R2-R3 quests (The Missing Scout, Thin the Owlbears, Proof of the
   Shadow) are rarely reached. Meat for the Camp works (34 of 50, p50 turn 157).
7. **The boss fight** (diagnostics only): at L14-15 with item level ≈ 6 the bot deals ≈ 30 a boss round (§19.13 ≈ 49)
   and takes ≈ 27 (≈ 23-25); its basic attack previews 83-100 on Morvath, so rounds go to raised skeletons and the
   hunters. Gear stays low (≈ 6 pieces found by turn 600; §19.14: 30-40 by a win) because the bot opens ≈ 5 chests.
8. **No soft-lock, no unreachable POI found by the bot**; no refused action in 100 hunts. A disguised mimic sits in the
   chest list until it is bumped (the bot ignores a chest that does not open from beside it).

**The bot's own limits** (they make it pessimistic): it rarely finishes R1's quests early, walks back to traders and
fountains, avoids creatures 3+ levels above it (Strong ones count +3), never destroys structures (Morvath's are
optional) and has no plan for the lair beyond "hit the boss first, Cleave crowds". Its numbers are a lower bound on a
player's; the GDD's targets assume a route collecting ≈ half the supply, which this bot does not reach.

## 5. Checks (mirror `mirror_d3_balance`, re-synced with everyone's files before the final round)

| Check | Result |
|---|---|
| `tools/check_scripts.gd -d --ignore-error-breaks` (after the last edit, doc comments) | **CHECK OK 854 scripts, 20 scenes, 0 warnings** |
| `test_balance_hunt_bot` (after the last edit) | **5 passed, 0 failed** |
| Whole suite, final (mirror re-synced with everyone's files, then imported) | **TESTS: 2488 passed, 1 failed** (207 files, 585 s) |
| Whole suite, an earlier run (before the bot ate food) | TESTS: 2488 passed, 1 failed (the same test), 671 s |

The one failure is D3's: `test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible`, moved by the chest XP
(section 3: got `585c83258f8a93a11753779c1b7aa7c8` in both runs; the test passes with the two chest files at HEAD on
the same tree). It is left for the gate's single re-pin, as the step asks. After the final suite only doc comments
of `hunt_bot.gd` changed (re-checked above). Both 50-seed sweeps and the diagnostics were played with the final bot.

The `.uid` files of `tools/balance/hunt_bot.gd`, `hunt_sweep.gd` and `tests/test_balance_hunt_bot.gd` were copied
back from the mirror.
