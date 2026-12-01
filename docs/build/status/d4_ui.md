# D4 UI leftovers and HUD speed: status (2026-11-30)

Step D4 of phase D (`M3A_PLAN.md`; GDD §2 "First-run onboarding hints", §4.5-4.7, §14.2, §15.2-15.6, §15.8, §16.6-16.7,
§16.14 tier 1): phase C's open UI items (STATUS.md "Known issues", `c3_hud.md` §4, `c4_windows.md` §5, `c5_menus.md`
§4) and the HUD's per-round refresh, made incremental and measured. Not committed (the gate commits the wave).

## 1. What is done

| Item | Files | GDD |
|---|---|---|
| **HUD refresh, incremental** (numbers in §2) | `scripts/ui/hud/hud_threats.gd` (new `HudThreats`), `hud.gd`, `sidebar.gd`, `in_view_list.gd`, `in_view_row.gd`, `edge_arrows.gd`, `feature_chip.gd`, `tips.gd` | §18.8 |
| Travel flag: ground pennant and edge arrow | `scripts/ui/hud/travel_flag_marker.gd` (new `TravelFlagMarker`, in the HUD's map area under its other elements): a white pennant on the flag's cell while it is in the free rect, else one flag arrow on the free rect's border (click = `Travel.resume_flag`, tooltip "Travel flag · N steps away") | §4.5, §15.3 |
| "[>] Resume travel: 23 steps" | `hud.gd` (`resume_feature`), `travel.gd` (`resume_steps`, cached per hero cell, flag and round): the feature chip with `travel_flag`'s key while idle with a flag and nothing in reach | §4.5, §15.3 |
| Discovery stop | `travel.gd`: a POI, a clue site, a structure or an item pile seen for the first time since travel started stops it (setting "Stop for discoveries"): "You stop: you discover a fountain." (a trader, someone in need, a clue site, a campfire; a landmark or structure by its name; `STOP_ITEM` "You stop: you discover an item." for a pile) | §4.5 |
| Edge of the known map | `travel.gd`, `travel_graph.gd` (`nearest_reachable`: a flood from the hero over the travel graph, corner rule kept): `>` (or the flag arrow, or a World Map click on unexplored ground) walks to the reachable explored cell closest to a flag in unexplored ground, re-paths to the flag itself once it is explored and reachable, else stops with "You reach the edge of the known map." and keeps the flag; `world_map_window.gd` routes an unexplored, marker-less map click through the flag | §4.5, §14.2 |
| Stops by threats only | `travel.gd` (`stops_movers`): an unprovoked Passive, Timid or Skittish creature coming into view no longer stops travel, walk, run or rest (C3 used every hostile-faction creature) | §4.5 |
| Rest: estimate, long-rest chip, rest chips | `scripts/ui/play/rest_plan.gd` (new `RestPlan`), `travel.gd`: GDD §4.6's estimate (each regenerating pool's deficit in whole points less its store ÷ its gain; HP counts Health Regen, the campfire's 2 % and Nourished; capped at 100; the Warden refills from empty in 28 turns, §4.6's example); above 30 turns with "Confirm long rests" on, Shift+R shows "Rest ~71 turns? Corruption 412 » 483 · Shift+R again" with the corruption bar's ghost and only a second press within 3 s starts it (any round lapses it); while resting "Resting 12/71 · corruption +12 · any key stops"; the end logs "You rest for 71 turns."; the Wait slot's tooltip and menu and the own-cell context menu show "~24 turns" | §4.6, §4.7, §15.3 |
| Rest rounds are resting waits | `travel.gd`: the Rest mode submits `WaitAction.new(true)` (C3's sent plain waits, so the campfire never healed a rest); beside the campfire a rest goes on (and starts) while HP is below its maximum even with a full pool (`RestPlan.campfire_heals`, an interim until the core counts it: request 3) | §4.6, §13.9 |
| In-view disposition stripes and patterns | `in_view_row.gd` (3-px stripe, `PATTERN_SOLID` / `DASHED` / `DOTTED`), `in_view_list.gd` (`stripe_of`): Hostile hunting and Provoked `disp_hostile` solid, searching `warning`, unaware `text_dim`, Passive `disp_passive` dashed, Timid and Skittish `disp_flee` dotted, evading `warning` in its disposition's pattern, the boss and structures in the hunt's colour; a calm non-hostile's chip is its word (PASSIVE / TIMID / SKITTISH) in its Disposition chip, dimmed, and a structure's "AURA 2" or "–" (both shown whatever the threat-preview setting); DD's arena monsters keep DD's stripes | §15.1, §15.2 |
| BE's onboarding tips | `tips.gd` (rewritten triggers, same queue, modal and run-end rules): GDD §2's twelve tips (arrival, first Hostile, first non-hostile, first POI in reach, first pick-up that beats worn gear, first level-up, first active ability after level 1, low health, first rest, first Lair Intel, first stage, first 75 % warning), naming the hunted boss and the live keys; DD's eight (exit door, stairs, first targeting…) are gone | §2 |
| Level-up "×2" | `hud.gd`: several levels in one batch show one toast for the last level, "Level 9! ×2 (…)" (`level_up_text(..., levels)`) | §16.7 |
| World Map: coast, pings, labels | `world_map_view.gd`: the unexplored land's coast outlined 1 px (`BORDER_HI`); markers added since the map was last open ping once (a ring growing 6 → 20 px over 0.8 s after the unroll; a still ring with Reduce flashing; none on a run's first opening); region labels step aside from the hero's mark, the icons and each other (`place_label`: up, down, then sideways); `world_map_window.gd` keeps the seen markers per run (`seen_markers`, `seen_run`) | §14.2 |
| Bag's Armor; "Equips up to item level N" | `bag_tab.gd` (the strip's eight rows: HP, pool, Attack, Armor · STR, DEX, INT, Crit), `stat_tooltips.gd` (`DERIVED_ITEM_LEVEL` closing the right DERIVED column with its formula tooltip, `max_item_level`) | §6.9, §15.4 |
| Item tooltips | `item_tooltips.gd`: a BE (leveled) item shows its weapon line and never DD's "Scaling: STR A" grade row | §9, §15.6 |
| Clue site after inspection | `play_acts.gd`: the chip reads "Look at the Open Grave (inspected)", the cursor hint INSPECTED | §13.8, §15.3 |
| Boss Selection tag | `boss_card_button.gd`: the tag and LOCKED chips sit on an opaque backing, so the selected card's bright frame and pulse no longer run through their see-through tinted fill (it read as clipped) | §2 S3 |
| Tier-1 juice (§16.14) in `scripts/ui` | `trade_tab.gd`: a bought item's icon flies from its ware slot to its bag slot and a sold one from the bag to the sales of this visit (0.25 s, QUAD in-out, none at Interface motion Off), the purse counting (0.3 s) | §16.6 |
| Auto-pickup setting | `scripts/game/world_scene.gd` (`apply_auto_pickup`, `pickup_rule_of`): the setting reaches the run at its start and on every change as PickupRules' value (the two orders run opposite ways); the core's reader is D1's (request 1) | §9.14, §15.8 |
| Confirm long rests setting | read by `RestPlan.needs_confirm` (UI only) | §4.6, §15.8 |
| Tests | new `tests/test_d4_ui.gd` (14 tests); adapted `test_hud_parts.gd` (BE tip ids, the Wait menu's rest entry), `test_play_travel.gd` (the rest's estimate, chip and end line), `test_windows_bag.gd` (the Armor row) | §18.9 |

## 2. The HUD's per-round refresh (before and after)

What `ReplayPlayer.caught_up` runs once a round. Scene: the dev hunt (seed 12345), the hero on open ground with 16
undead placed 2-4 cells around it (14 in view), a million extra Max HP, 24 waits; the HUD's caught_up handler timed alone
after each round's replay (a scratch test kept out of the repository, `review_d4_ui/d4_hud_timing.gd`). The Steam editor
(x86_64, emulated) headless; four agents shared the machine, so the absolute numbers swing; the pairs ran back to back.

| Run (same machine, back to back) | Before: HEAD's `Hud.refresh` | After: HEAD + D4's files, `Hud._on_caught_up` |
|---|---|---|
| 1 | mean 14.02 ms, median 14.01 | mean 6.03 ms, median 5.59 |
| 2 | mean 15.45 ms, median 15.06 | mean 5.88 ms, median 5.34 |
| 3 | mean 15.79 ms, median 15.78 | mean 6.10 ms, median 5.52 |

**About −61 % (2.5 × faster)**, everyone's current files: 4.85-8.0 ms against HEAD's 15.6-20.9 ms in the same load. C2's
"6.9 ms" was a windowed run of a lighter scene; this scene is the busy fight with 14 creatures in view.

Where the time went before (a part-by-part profile of HEAD's refresh, mean of 8 rounds, 11.1 ms in all on a quieter
moment): `RunQueries.incoming_if_wait` 2.3 ms; the feature chip 2.2 ms and the map-area placement 1.9 ms (both mostly the
edge arrows re-asking every creature's threat, because every chip update re-placed the map area, and the placement
refreshed the arrows); the In-view list 1.8 ms; the edge arrows 1.7 ms; the hotbar 0.56 ms; the rest under 0.2 ms each.
The same creature's threat (a brain refresh and an attack preview each) was asked up to five times a round.

What changed (all exact: the same picture, less work):
- **One threat snapshot per refresh** (`HudThreats`): incoming_if_wait once; its parts seed the memo (RunQueries
  documents them as threat_of's answers); a row or an arrow asks threat_of at most once more. It lives only inside a
  refresh pass (`begin` … `end`); outside one (a death beat mid-replay, an arrow appearing later) every question goes
  to the core as before.
- **Edge arrows ask lazily**: only the creatures that get an arrow (off the free rect), not every creature in view;
  the map area's placement no longer re-asks (`EdgeArrows.set_free`); a bag change still refreshes them (gear changes
  what a creature can do).
- **The feature chip lays out and re-places the map area only when its content changed.**
- **In-view rows refill only on change**; a round that only moved the distance or the HP updates those alone; the level
  badge is laid out only when it changed.
- **No duplicate work**: the boss tracker, the corruption bar and the badges were refreshed twice a refresh, the edge
  arrows three times; the hotbar is left as the round's last batch end refreshed it in the same frame and round
  (`_round_stamp`: frame, round, pool; a free command in between refreshes it itself). `Hud.refresh()` stays the full
  reconciliation for free commands, binds and tests; `caught_up` runs `_on_caught_up`.
- The tips' state check stops looking once a tip is queued or shown.

What is left (the D4 profile of the new refresh, 4.7 ms in all on a quiet moment): `incoming_if_wait` 2.5 ms (more than
half: core, D1's; request 4), the In-view rows 1.1 ms (a fight moves every row each round: the threat chips of the
creatures that do not hit, their brains' header words), the map area's placement 0.4 ms, the edge arrows 0.25 ms.

## 3. Decisions where the GDD was silent

1. **"≈" is written "~"** in the rest texts ("Rest ~71 turns?", "Rest until full: ~24 turns", "Rest (~24 turns)"):
   the UI fonts lack U+2248 (`test_integration_strings`); "→" is "»" as C4 did ("Corruption 412 » 483").
2. **The long-rest chip is the feature chip's status** (muted, not clickable), with the corruption bar's cost ghost; it
   lapses after 3 s or as soon as any round plays.
3. **The rest's total** shown in "Resting 12/71" is the estimate at its start (at least 1); a rest that runs longer
   counts on.
4. **The flag arrow** is the HUD's own control (`TravelFlagMarker`), not one of `EdgeArrows`' six (it is never a
   threat and is always shown while the flag is off screen); it is white (`UiPalette.TEXT`) and 10 × 10 like them.
5. **The discovery words**: "a trader", "someone in need" (a quest giver), "a fountain", "a clue site", "a campfire",
   else the thing's name with its article; an item pile keeps C3's `STOP_ITEM` constant, reworded "You stop: you
   discover an item.". The flag in unexplored ground only travels from `>`, the flag arrow and the World Map; a world
   click on unexplored ground is still refused (`test_travel_without_a_path_is_refused`).
6. **Pings** start after the unroll (0.25 s) and never on a run's first opening (nothing was seen before).
7. **Region labels** keep 2 px off the hero's 20-px mark and the 12-px icons; when no nearby spot is clear they stay.
8. **The calm non-hostile's chip** (PASSIVE, TIMID, SKITTISH) and a structure's chip show even with the threat preview
   off: they are no forecast.
9. **Several levels at once**: one toast for the last level, "Level 9! ×2 …"; the level row still flashes per level
   and every ability learned still gets its own toast and flight.
10. **Tip 5 "beats worn gear"**: an equippable item for an empty slot, or one of a higher item level or rarity than the
    item worn where it goes.
11. **Tip 1** shows in every run's arrival (an arena run names "the boss").

## 4. Golden simulation pins

Nothing of mine moves them: every change is presentation, and the golden run plays the hunt bot's actions, not the
UI's movers. (The Rest mode's resting waits change what a UI rest does beside the campfire, which no golden run uses.)

## 5. Checks (mirror `mirror_d4_ui`)

| Check | Result |
|---|---|
| `check_scripts.gd -d --ignore-error-breaks`, everyone's current files | **CHECK OK 852 scripts, 20 scenes, 1 warning** (D3's `tools/balance/hunt_bot.gd:1244` unused parameter; none in my files) |
| My test files and the UI files they touch (`test_d4_ui`, `test_play_*`, `test_hud_*`, `test_windows_bag`, `_stats`, `_views`, `test_c4_hunt_windows`, `test_integration_strings`, `test_world_map`, `test_menus_selection`) | **TESTS: 180 passed, 0 failed** |
| Whole suite, everyone's current files | see §5.1 |
| Windowed captures (1920 × 1080, canvas 960 × 540) | 12 in the session scratchpad's `review_d4_ui/`: the In-view stripes and chips, the flag's pennant, its edge arrow with "[>] Resume travel: 7 steps", the long-rest chip with the corruption ghost, the resting chip, the level-up ×2 toast and a BE tip, the Bag's Armor row with a BE weapon's tooltip (no grade line), STATS' "Equips up to item level 3", the inspected clue site's chip, the World Map's coast and labels, a marker's ping on reopening, Boss Selection's selected tag |

### 5.1 The whole suite

One run in the mirror with everyone's files as they stood at 20:00 (605 s, 205 files): **TESTS: 2477 passed, 1
failed**.

| Failure | Whose | Why |
|---|---|---|
| `test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible` | not mine (D1 / D3: the gate re-pins) | the pinned 300-round bot hunt now ends round 300 at level 2 with 17 + 7 kills; the core, the bot and the balance numbers are D1's and D3's in-progress files; nothing of D4 runs in the golden simulation (§4) |

The run's two SCRIPT ERROR lines ("Cannot call method 'call' on a null value", "Out of bounds get index '3'") failed no
test (tests that expect errors); run alone, `test_golden_hunt` shows only its pin mismatch.

The timing test of §2 is kept with the captures (`review_d4_ui/d4_hud_timing.gd`): drop it into `tests/` of a mirror
of HEAD and of the wave to compare them.

## 6. Known issues

- The world's side of several levels at once (one pillar, the world's "Level 9!" with its ×2 chip) is the replay's
  (D2); the HUD shows its toast.
- The quest reward's COMPLETE stamp (§16.6) is not drawn (not tier 1 by §16.14's list).
- The rest's refusal "You can't rest with an enemy in view." still counts an unprovoked Passive, Timid or Skittish
  creature in view (core, request 3); the movers' stops no longer do.
- The long-rest chip is plain muted status text; no tone of its own.
- `HudThreats` relies on RunQueries' documented equality of incoming_if_wait's parts and threat_of's answers; if the
  core changes either, `test_d4_ui::test_the_threat_snapshot_asks_each_creature_once_and_answers_as_the_core` catches
  it.

## 7. Requests

1. **D1 (core, Auto-pickup):** a run member `RunSession.auto_pickup: int = PickupRules.ALL` (or on WorldSession) that
   the step onto a pile reads through `PickupRules.auto_taken(stacks, run.auto_pickup)` (today no core code calls
   PickupRules). The UI already writes it (`WorldScene.apply_auto_pickup`, guarded by `&"auto_pickup" in run`, at the
   run's start and on every Settings change), translating Settings' order (OFF 0, SKIP_COMMON 1, ALL 2) to
   PickupRules' (ALL 0, SKIP_COMMON_GEAR 1, OFF 2).
2. **D1 (core, the rest action's flag):** nothing more is needed for Confirm long rests (UI only); the Rest mode now
   sends `WaitAction.new(true)`, so `WorldSession.rest_heal_rate` sees resting waits.
3. **D1 (core, rest rules, GDD §4.6):** `RunQueries.rest_reason` and `rest_wanted` should count the campfire's heal
   (Pois.rest_heal_fraction at the hero's cell, while HP < Max HP), so a hero beside the campfire with full Energy is
   not refused "Energy is already full." and rests until HP is full; and its enemy check should skip unprovoked
   non-hostiles and sleeping bosses (`Dispositions.is_threat`-like). The UI does the campfire part meanwhile
   (`RestPlan.campfire_heals`, `Travel._campfire_rest`), to be removed once the core does.
4. **D1 (perf):** `RunQueries.incoming_if_wait` is now more than half of the HUD's round (2.3-2.9 ms with 14-16 undead
   in view, emulated): one `_threat` per visible hostile (a brain refresh, attack previews, a TargetResolver for
   ranged skills). A cheaper `_threat` or a per-round cache in the core would halve what is left.
5. **D2 (replay):** GDD §16.7's world side of several levels at once (one pillar, "Level 9!" with a ×2 chip).
