# M3a build plan: the lean prototype

**Goal (GDD §20.3):** one complete Standard hunt, the Warden against Morvath, playable from the Main Menu to the Run Summary.
- **Island:** three biomes (Heartland Meadow, Whispering Woods, Necropolis).
- **Content:** 11 creature kinds, 10 item types, 12 affixes, 5 consumables, 3 foods and 6 quests in fixed slots.
- **Juice:** tier 1.
- **Interface:** every screen of a hunt. The other bosses and characters are shown but locked.
- **Also included:** the mockup review's five changes and the Kelp & Coral theme (GDD.md "Changes from the mockup review", §17.6).
- **Done when:** the hunt plays end to end, the tests pass, the hunt bot's Warden-and-Morvath pacing is measured against §3's targets, and you have reviewed it.

**Method:** a subtractive port.
1. DailyDungeonGodot's code (Godot 4.7.2, the same architecture) is copied in.
2. The features the GDD drops are removed while the test suite stays green.
3. BE's systems are built on top, module by module, following GDD §18.4's port plan.

Parallel agents own disjoint files and test in their own mirrors (CLAUDE.md). Every finished step is a local commit on `main`.

## Phases

**State (2026-12-01): phases A-E are done; the prototype waits for your review** (`PLAYTEST.md`; the code map:
`STATUS.md`).

| Phase | Work | Done when |
|---|---|---|
| **A. Baseline** (done 2026-11-30) | A1 import DD and record the baseline · A2 prune saves, dailies, Abyss, Colosseum, Market (keeping the trader lifts), library, graveyard, feats, hall and smith · A3 prune party, guild, pets, stealth, traps and unused encounters (keeping the lifts) · A4 rename Armour to Armor and adopt BE naming | CHECK OK and the suite green after each step; 4 commits |
| **B. Core for BE** (done 2026-11-30) | **B1 content:** `WorldConfig` Standard, 3 biomes, the 11 kinds plus Morvath's undead, drop tables, the 10 item types, affixes, consumables, foods, Coin Sack, Grave Dust, conditions (Nourished, Chilled), the Warden, Morvath, the Cursed Graveyard, POIs, the trader, NPCs, 6 quests, 3 clue sites, and the DB validators of §18.9 · **B2 heroes:** `CharacterDef`, `HeroBuilder`, level-ups and ability unlocks, the hunt XP rate, item level, the 30-slot bag, hotbar seeding · **B3 creatures:** the four dispositions, provoked, roam, leash and evade, flee, herd alerts, the champion layer, the activity bubble · **B4 world:** `WorldMap` and the 10-step `WorldBuilder` with its validator and property tests · **B5 POIs:** traders and trade sessions, quest givers and quests, fountains, clue sites, the campfire, Lair Intel, map markers · **B6 the boss:** Morvath's kit and phases, Cursed Graveyards and guardians, the Undead Rising director, the entrance and the victory hook · **B7 integration:** `WorldSession`, the round steps (bubble, world phase, clock and end checks), `CorruptionClock`, `RunResult`, the golden simulation and the timing tests | a headless hunt runs through `WorldSession` from turn 0 to an ending; module tests, golden sim and timing tests pass |
| **C. Presentation** (done 2026-11-30) | **C1 theme:** Kelp & Coral through DD's theme pipeline, with the Doto and Handjet fonts · **C2 world view:** 128-px cells at zoom 0.5, terrain layers, fog, entity views with plates, shadows and hover springs, the replay rescaled, unseen beats at 0 s · **C3 HUD:** the sidebar (the new name-and-gate boss tracker), the map-area HUD, toasts and banners · **C4 windows:** the Character window (Bag, Stats, Skills), Inspect, Quest Log, World Map and minimap, Trade, POI dialogs, Pause · **C5 menus and flow:** Main Menu, Boss Selection, the Character Selection roster, the Hunter's Curtain, panel swaps, popups, static Settings and Help, endings, Run Summary; motion per §16.12 with the review changes | every screen of a hunt works with mouse and keyboard; screenshots match the spec |
| **D. Feel and balance** (done 2026-11-30) | juice tier 1 (§16.14), audio cues, the hunt bot and the Warden-and-Morvath pacing run, tuning | the pacing report sits near §3's targets (measured; after E1 four of six targets are met, the win rate and the level at the boss are not: `STATUS.md`) |
| **E. Verification** (done 2026-12-01) | E1 the balance pass (`status/e1_balance.md`) · E2 the fixes, the windowed playthrough, the Windows builds and `PLAYTEST.md` | ready for your review |

You review after phase E. I report at each phase boundary, where scope can still change.
