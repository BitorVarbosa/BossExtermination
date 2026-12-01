## §4 Turns, Movement & Controls

One accepted hero action resolves a whole round at once; the screen then replays only what the hero could see, and nothing moves between inputs. The hero steps 8-way, one cell per turn, sees a radius-6 disc and plays with full keyboard and mouse parity. This is DD's turn loop and input stack, re-tuned for an open island, 128-px cells and the corruption timer (every accepted action is one turn of it, §3).

### 4.1 The round model

#### Round order

| Step | What happens | Rules |
|---|---|---|
| 1 Gate | the run is active, the phase is AWAITING_PLAYER, the hero lives | otherwise refused with a reason |
| 2 Validate | `action.validate()`: pure, no RNG | a refusal costs nothing: no round, no tick, no corruption turn |
| 3 Snapshot | `order` = every turn taker inside the activity bubble (§4.10), by initiative (high first), then spawn order | anything spawned this round, or entering the bubble, acts from the next round (DD G28) |
| 4 Hero acts | `action.execute()` | if the boss dies here, the round ends at once (go to 8) |
| 5 Actors | each actor in `order`, if alive: tick (conditions, hazard underfoot, its aura) → decide → act | a stunned monster loses its action but still updates perception; the loop stops at once when the hero or the boss dies |
| 6 World phase | WorldDirector rules on the `director` stream (§12): waves, conversions, raids, scorching, far movers | skipped when the round already ended |
| 7 Hero tick | the hero's conditions (Nourished, Burn, Chilled decay…), hazard underfoot, regeneration | last, so damage and healing over time show before the next input |
| 8 Close | hazards burn down; FOV and exploration memory (§4.9); `round_index` + 1; end checks and stage effects in §3's order; the VisualBatch goes to the replay | `round_index` is the corruption clock |

- The hero acts first every round and **never loses a turn**: stun-type conditions on the hero are refused with "Unaffected" (DD CU22); Slowed and Chilled are DEX debuffs (§7).
- **No speed system:** every actor acts at most once per round; `initiative` (default 0) only orders them.
- Costs, cooldowns and cast validation of abilities: §8.

#### Replay, input buffer, fast-forward

- The simulation never waits for animation. Everything the round did is recorded as VisualEvents and replayed as beats (beat timings: §16; animation speed Normal / Fast / Instant: §15).
- **Only what the hero sees takes time.** A beat whose participants are all outside the hero's view lasts 0 s and logs nothing. World-phase events are logged only when seen or when they announce themselves (stage banners, raid warnings, a scorched fountain; §12).
- **One-command buffer.** A command given while the replay plays is buffered (a newer one replaces it; Esc clears it; a modal opening drops it; damage never drops it). Its target cell blinks at 4 Hz until it is submitted, through the same gate, the moment the replay stops blocking.
- **Fast-forward ×2.5** while a command waits, while a key has been held more than 0.20 s, and while a mover (travel, run, rest) runs.
- **Commands mean what the screen showed:** a key toward a creature drawn there means "attack creature #id". If it has moved, the core refuses ("The Ogre Brute is out of reach.") instead of turning the command into a step.
- Aimed abilities, Look (X) and the World Map (M) skip the replay to its end first, so they act on the final picture.
- Free commands (§4.2) are allowed during the replay; windows refresh at idle.

**Example (turn 412).** The Warden bumps an Ogre Brute. 4: sword hit. 5: the Ogre hits back; a Stag 3 cells away (inside its 4-cell flee radius) steps away; a Rat King 9 cells away wanders unseen (0 s); a skeleton 30 cells away is frozen. 6: a Lich wave spawns 22 cells away (0 s). 7: Nourished heals her. 8: turn 413. The replay lasts about 0.5 s; a key pressed meanwhile is buffered and fast-forwards it.

### 4.2 What costs a turn

| Costs 1 turn (one round) | Free (no round; allowed during the replay) |
|---|---|
| Step, including the auto-pickup of the pile stepped on | Opening or closing any window, tab or tooltip; Look (X), Inspect (V), danger map (F), World Map (M), Quest log (L) |
| Basic attack: bump, click or bow shot | Bag moves, merges, splits, sort; hotbar edits |
| Cast an active ability (Charge, Disengage and Blink move several cells in that one turn) | Attribute allocation (Apply / Reset) and the auto-allocation toggle |
| Use an item: drink, eat, read a scroll, open a Coin Sack, drink a Respec Potion | Opening a quest giver's, fountain's or clue site's dialog, or the campfire's camp summary (bump, click or E) |
| Equip, unequip, move gear between slots (drag included) | Buying, selling and buyback while a trader's panel is open; reopening that panel while still adjacent |
| Drop | Setting or clearing the travel flag; choosing a Scroll of Recall destination (the scroll's read is the turn) |
| Explicit pick-up (G) of a pile | Every refused command |
| Open a chest or big chest (springs a disguised mimic) | Abandon Hunt (ends the run) |
| Open a trader's store panel (starts a trade session) | |
| Quest Accept, quest Complete | |
| Drink from a fountain; inspect a clue site | |
| Wait | |
| Travel, run, hold-to-walk: 1 per step · Rest: 1 per round | |

- **Trader session (DD stash rule, G24 amendment):** opening the panel (a bump, E, a click, or the arrival act of travel, §4.5) costs 1 turn and starts the session; trading inside is free. Esc closes the window, not the session, so reopening the panel while still adjacent is free; ending any round not adjacent ends the session and closes the panel (§13.6).
- Refusals cost nothing. Feedback: a warning log line, a 2.0 s toast and a shake of the source control; plain movement refusals (obstacle, corner, blocker) only log, so bumping into trees never floods toasts.

### 4.3 Movement rules

| Rule | BE value |
|---|---|
| Directions | 8 (N, NE, E, SE, S, SW, W, NW); grid y-down; DD's scan order `Dir8.ALL8` (E, NE, N, NW, W, SW, S, SE) breaks every tie |
| Cost | 1 turn per step, orthogonal or diagonal |
| Distances | Chebyshev (king moves) for every range: abilities, bow range, aggro, hearing, leash, bubble. Only the FOV and Magic Mapping use Euclidean discs |
| Corner rule (DD G13) | a diagonal step, push or pull step, flee, path, diagonal melee attack or diagonal bump is legal only if both orthogonal side cells are walkable terrain (entities never count). Shots and spells need only line of sight |
| Free cell (DD G17) | walkable terrain and no blocking entity |
| Stacking | at most one blocker per cell; any number of non-blockers (pile, rubble, burning ground, corpse) |
| Pushes and pulls | the target moves up to the effect's distance (§8; default 1; Tail Sweep and Wing Buffet push 2, Tongue Lash pulls 2), one cell at a time, each into a free cell that passes the corner rule; a blocked push stops there and deals collision damage (§7.3), a blocked pull just stops. Pushes and pulls skip unpushable entities (§11, §12) |
| Multi-cell moves | hero abilities (Charge, Disengage, Blink; §5), monster pushes and pulls, monster blinks and teleports and Pyraxis's raid flights (§11, §12), the Scroll of Recall (§9); everything else moves at most 1 cell per turn |
| Swapping | never (no party, no swap with creatures) |

Terrain and occupants, shared by movement and sight:

| Occupant | Blocks movement | Blocks sight | Walkable for the corner rule |
|---|---|---|---|
| GROUND (biome variants) | no | no | yes |
| TREE, ROCK | yes | **yes** | no |
| BUSH | yes | no | no |
| WATER, sea | yes | no | no |
| Creature (hero, monsters, boss) | yes | no | ignored |
| POI prop, chest, big chest, mimic, boss structure, Radiant Tendril | yes | no | ignored |
| A landmark flagged `blocks_sight` (in v1 only the Old Watchstone, §13.4) | yes | **yes** | ignored |
| Item pile, rubble, burning ground, corpse | no | no | ignored |

Biome looks (grave rows, ice blocks, lava rock, crystals) are drawn variants of these ids (§10).

### 4.4 Bumps

What a move key, a click on an adjacent cell, or E (props only) does:

| The cell holds | Result | Turn |
|---|---|---|
| A **threat**: Hostile creature, provoked creature, revealed mimic, the boss unless it is Passive and unprovoked (a sleeping Pyraxis) | basic attack (a bow-holder shoots point-blank) | 1 |
| A non-hostile creature (Passive, Timid, Skittish, unprovoked; a sleeping Pyraxis too) | basic attack: provokes it, no confirmation; hint "ATTACK · PROVOKES", the tooltip names its disposition (§11). A hit wakes a sleeping Pyraxis (§12.9) | 1 |
| Boss structure, Radiant Tendril | basic attack; hitting a structure provokes its guardians (§12) | 1 |
| Warded boss (Glacius behind its obelisks) | basic attack, cancelled "WARDED"; hint "ATTACK · WARDED" | 1 |
| Chest, big chest | open: loot falls as a pile (§9), XP (§6) | 1 |
| Disguised mimic | the opening springs it: no loot, "The chest is a Mimic!"; it acts in that round (§11) | 1 |
| Trader | opens the store panel and starts a trade session; reopening it while the session lasts is free (§4.2) | 1 (reopen: free) |
| Quest giver, fountain, clue site, campfire | opens its dialog (the campfire's is the camp summary, §13.9); Accept / Complete / Drink / Inspect inside cost 1 turn (§13) | free |
| Other prop (a SCOUT landmark, decorations) | refused with its line ("The Old Watchstone stands silent.") | free |
| TREE / ROCK / BUSH / WATER / sea | refused: "A tree blocks the way." / "A rock blocks the way." / "The brush is too thick." / "The water is too deep." / "The sea stops you." | free |
| A diagonal past an obstacle's corner | refused: "You can't squeeze through there." (hint NO DIAGONAL) | free |
| Item pile, rubble, burning ground, empty ground | step (piles: auto-pickup) | 1 |

E never attacks. It uses the prop in reach (a POI or chest at Chebyshev 1, never across a corner). With two or more in reach, E outlines them all and asks for a direction (DD's prompt; the feature chip reads "Interact: which direction? (Esc cancels)"): a move key toward an outlined prop uses it; Esc or E again cancels, free; a direction with nothing to use is refused, free. Clicks never prompt: they name their cell.

### 4.5 Click-to-move and travel

- **Adjacent click:** a step or a bump (§4.4). **Click on your own cell:** pick up a pile there, otherwise nothing (never a wait).
- **Far click** on an explored, reachable cell, entity or map marker: **travel**, one step per round at idle, each a real turn.
- **Far click on a POI or chest:** travel to the nearest free cell beside it, then perform its **arrival act**, the same as a bump (§4.4): a trader opens its panel (1 turn), a dialog opens (free), a chest opens (1 turn). **Shift+click** travels only.

| Path rule | Value |
|---|---|
| Graph | explored cells only; unexplored = solid (the sheet's rule). `AStarGrid2D` over the whole grid, `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES` (= DD's corner rule) |
| Cost | 1 per step, because every step is a turn; among equal-step paths the shortest octile length wins (straighter-looking) |
| Blockers | every blocker on a visible cell; every remembered immovable blocker (POIs, chests, structures) on explored cells; unseen creatures are unknown |
| Blocked goal | a POI, chest or creature target: the path ends beside it and the arrival does the click's act |
| Moving target | re-paths each step; stops when it leaves view |
| Hint and preview | hint chip "TRAVEL 7" = 7 turns; DD footprint preview, tinted where it crosses threatened cells |

**Stops** (the log names the reason; any stop keeps the flag):

| Stop | Log line |
|---|---|
| Arrival, then its act (attack, shoot, open, bump a POI) | — |
| A new threat comes into view (Hostile or provoked creature, the boss unless it is Passive and unprovoked: a sleeping Pyraxis); not one visible at the start, not the travel's target | "You stop: an Ogre Brute comes into view." |
| HP lost since the last step, except ticks of conditions already on the hero when travel started | "You stop: you are hurt." |
| A discovery: a POI, clue site, structure, the lair or an item pile seen for the first time (setting "Stop for discoveries", on) | "You stop: you discover a fountain." |
| An announcement: stage change, timer warning, raid warning, boss event (§3, §12) | "You stop: the corruption deepens." |
| The target left the view | "You stop: you lost sight of the Stag." |
| The next step is refused after one re-path | "You stop: the way is blocked." |
| The flag lies in unexplored ground and the known path ends | "You reach the edge of the known map." |
| Any key or click (consumed) | — |

Unprovoked non-hostile creatures, a sleeping Pyraxis included, never stop a mover: they are not threats. A boss's first sight still stops it, as a boss event (§16.9).

**The travel flag [NEW].** Travel to a cell, a POI or a map marker sets a flag there; travel to a creature does not. The flag shows as a white pennant on the ground when on screen, on the minimap and on the World Map, gets an edge arrow when off-screen (§4.11), clears on arrival, and is replaced by any new travel. **`>`**, or a click on the flag, its edge arrow or its minimap marker, resumes travel to it after a stop. A flag in unexplored ground (placed from the World Map, §14) travels to the reachable explored cell closest to it, then stops. With no flag, `>` refuses: "No destination: click a place on the map (M)."

**Travel to a map POI:** a click on its World Map marker works the same way. The map closes, the flag is set, the hero walks to the nearest free cell beside it and performs the arrival act there (a trader opens its panel for 1 turn, dialogs open free, a chest opens). Shift+click travels without the arrival act (§14.2).

**Pace:** chained steps of travel, run and hold-to-walk replay at **0.14 s per step (≈ 7 cells/s)** after fast-forward (DD 0.10 s; 1,280 px/s of scrolling is too fast at 128 px).

Setting "Travel needs a second click" (off): the first click only pins the path preview (DD).

### 4.6 Walk, run, rest, wait

| Mode | Start | Each step / round | Stops when |
|---|---|---|---|
| Hold to walk | hold a move key | first step at once, then one each time the gate opens, ≥ 0.20 s after the press | key released; the next step would bump something (holding never attacks or interacts); a new threat or damage (setting "Stop walking when an enemy appears", on); window focus lost |
| Run | Shift or Ctrl + move key; continues after release | steps that way | the next cell is not free or needs a corner cut; a POI, chest, pile or structure becomes adjacent; the hero enters a new region; every travel stop (§4.5) |
| Rest | Shift+R; Shift+click the Wait slot; "Rest" in the own-cell menu | one wait per round, **0.04 s per round** on screen | every regenerating pool full (HP too beside the campfire, below); 100 rounds; a threat comes into view; damage; an announcement; any key |
| Wait | `.`, Numpad 5, Space, the Wait slot | one round | — (holding a wait key never repeats: the clock never runs by accident) |

**Rest rules.** Health Regen is 0 by default, so resting refills **Mana / Energy** only, plus HP while Health Regen gear or Nourished is active.
- **Beside the campfire.** Within Chebyshev 2 of the Hunter's Camp campfire, HP is a regenerating pool while resting: **+2 % Max HP per round** (§13.9), added to the HP regeneration store with any Health Regen (whole points heal, §6.4). Only rest rounds count: the Rest mode's Waits carry a `resting` flag, and a plain Wait there heals nothing.
- **Refusals (no turn), in DD's order (`RunQueries.rest_reason`):** "Nothing regenerates." (no pool can regenerate here) · "Energy is already full." or "Health and Energy are already full." (every pool that regenerates here is full; the line names the character's resource, and Health only when HP regenerates here: Health Regen gear, Nourished or the campfire) · "You can't rest with an enemy in view." (a threat is visible; unprovoked non-hostiles and sleeping bosses do not count). So beside the campfire a hero with HP below its maximum is never refused for a full pool.
- **Cost shown first:** estimate = the most rounds any regenerating pool needs to fill: (its deficit rounded up to whole points − its fractional store) ÷ its gain per round, rounded up, capped at 100. HP's gain per round is Health Regen ÷ 10, plus 2 % of Max HP beside the campfire; Nourished adds its heal for its turns left (HP fed only by Nourished counts until it ends). The Wait slot's tooltip and menu read "Rest until full: ≈ 24 turns".
- **Long rests confirm:** above 30 turns, Shift+R shows a chip "Rest ≈ 71 turns? Corruption 412 → 483 · Shift+R again" and only the second press within 3 s starts it (setting "Confirm long rests", on).
- **While resting** the feature chip reads "Resting 12/71 · corruption +12 · any key stops"; the end logs "You rest for 71 turns."

Example: the Pyromancer at Mana 5/28 with an empty store regenerates 3.25 per 10 turns (§5, §6.4): (28 − 5) ÷ 0.325 = 70.8 → **71 turns**, so the confirm chip appears. Drinking a Mana Tonic first (+8.4, 1 turn) leaves 13.4/28, so 15 whole points are missing, and the drink's own round stores 0.325: (15 − 0.325) ÷ 0.325 = 45.2 → **46 turns, 47 in all**. The Warden's Energy (5.5 per 10 turns) refills from empty in 28 turns with no confirm. Beside the campfire, a Warden at HP 30/73 with full Energy gains 1.46 HP per round (2 % of 73): (73 − 30) ÷ 1.46 = 29.5 → **30 turns**, also without a confirm.

### 4.7 Keyboard and mouse

#### Keyboard (all rebindable except Esc, F1 and mouse buttons; up to 3 keys per action, Settings → Controls, §15)

| Action | Default keys | Turn | Notes |
|---|---|---|---|
| Move 8 ways | arrows; Home NW, PgUp NE, End SW, PgDn SE; Numpad 1-4, 6-9 | 1 per step | matched ignoring modifiers; DD's vi keys (h j k l y u b n) are **off by default** because L = Quests |
| Run | Shift or Ctrl + move | 1 per step | |
| Wait | `.`, Numpad 5, Space | 1 | Space never confirms a dialog (removed from `ui_accept`, DD) |
| Rest until full | Shift+R | 1 per round | §4.6 |
| Interact | E | free / 1 | §4.4 |
| Pick up | G, `,` | 1 | |
| Hotbar | 1-9 | 1 | aimed abilities enter targeting (§4.8); Ctrl+1-9 binds the hovered ability or item (free) |
| Hotbar menu | Shift+Enter, Menu | free | |
| Verbs: drink/eat, read, wear, take off, drop | Q, R, W, T, D | 1 | verb prompts (DD); DD's `A` (apply wands) is unbound: no v1 item uses it |
| Look | X | free | cursor over cells; V inspects; Enter = a left click there |
| Next / previous target | Tab / Shift+Tab | free | look at the next creature in In-view order (§4.11) |
| Inspect | V | free | the looked-at entity, else the nearest threat |
| Danger map | F | free | toggle |
| Travel to the flag [NEW] | `>` (Shift+.) | 1 per step | §4.5 |
| Bag · Stats · Skills | I · C · S | free | Character window tabs |
| Quest log [NEW] | L | free | |
| World Map [NEW] | M | free | §14 |
| Messages · Help | P · F1, `?` | free | |
| Fullscreen | F11, Alt+Enter | free | |
| Close / Pause | Esc | free | closes the most recent window, else Pause: Resume / Settings / Abandon Hunt / Quit to Menu |
| Window keys | Ctrl+Tab, Ctrl+Shift+Tab, Enter, Delete, `/`, Shift+S, Backspace | free | borrowed by a focused window only (DD); every other key keeps its world meaning |

Removed with DD's dropped features: `<` leave, O orders, F3-F5 and `[` `]` members, Z wait for party, Shift+S sneak (stays "sort" inside windows), Shift+T tame. `>` changes from "descend" to "travel to the flag". Controls offers a **"Vi keys" preset** that binds h j k l y u b n to movement and moves Quests to O.

#### Mouse in the world

| Under the pointer | Left click | Shift + left click | Right click |
|---|---|---|---|
| Adjacent free cell | step (1) | same | Travel here · Look here |
| Far explored, reachable cell | travel | same | Travel here · Look here |
| Own cell | pile: pick up; else nothing | — | Wait · Rest (≈ N turns) · Pick up |
| Threat, adjacent | basic attack (1) | — | Attack · Look · Inspect |
| Threat, far and visible | melee: travel to an attack cell, then attack (re-paths if it moves). **Bow: shoot if in range with line of sight; else travel to the nearest such cell, then shoot** | travel next to it, no attack | Attack/Shoot · Look · Inspect |
| Non-hostile creature | as a threat; the hint says it provokes | travel next to it | Attack (provokes) · Look · Inspect |
| Structure, tendril | as a threat | travel next to it | Attack · Look · Inspect |
| Chest, big chest | adjacent: open (1); far: travel, then open | travel only | Open · Look |
| POI | adjacent: bump (§4.4); far: travel, then bump | travel only | Trade / Talk / Drink / Inspect / Camp summary · Look |
| Item pile | travel onto it (pickup is part of the step) | travel next to it | lists its contents |
| Obstacle, sea, unexplored or unreachable cell | nothing; hint BLOCKED / NO PATH | — | Look here |
| Minimap | travel there (sets the flag) | — | Travel here · Place flag · Open map (M) |
| Edge arrow, In-view row | look (double-click a row: Inspect); the flag's arrow: travel to the flag | — | Look · Inspect · Aim ▸ |

- **Wheel:** nothing in the world (no zoom, §4.11); while aiming it cycles targets. **Middle click:** nothing.
- **Hover** (recomputed only when the hovered cell changes): cursor kind (DD set: move, attack with the flashing KILL frame, interact, pickup, look, blocked, target), the hint chip, the path preview, the creature's world HP bar and threat zone, DH's hover spring (§16), and the tooltip after the delay (0.40 s default, §15).
- **Hint chip words:** TRAVEL 7 · ATTACK 12 · ATTACK · KILL · ATTACK · 3 STEPS · ATTACK · PROVOKES · ATTACK · WARDED · SHOOT 9 · SHOOT · KILL · OPEN · TRADE · TALK · DRINK · COOLING 42 · INSPECT · CAMP SUMMARY · PICK UP · 4 STEPS · NO PATH · BLOCKED · NO DIAGONAL; while aiming CAST −10 · KILL · OUT OF RANGE · NO SIGHT · NO TARGET.

### 4.8 Ability targeting controls

Each active ability has a targeting kind (self, creature, cell, line), defined with its rules in §8 and its numbers in §5.

| Input | Effect |
|---|---|
| Its digit, or a click on its slot | readiness checked first (Mana/Energy, cooldown, any legal target); a refusal costs nothing. A **self** ability (e.g. Cleave) casts at once (1 turn); any other enters targeting |
| Initial aim (DD UI_DESIGN 7.2) | the previous target if still valid; else the nearest valid target in In-view order; for an area, the cell whose blast covers the most visible threats |
| Arrows / numpad | move the aim 1 cell; with Shift, 4 cells |
| Mouse | moving ≥ 4 px hands the aim to the pointer |
| Tab / Shift+Tab, wheel | next / previous valid target |
| Enter, left click, or the same digit again | cast (1 turn; the "quick cast" setting, on) |
| Another digit | switch to that ability's aim |
| Backspace | back to the previous step of a two-step ability |
| Esc, right click | cancel (free) |

While aiming: the range is tinted where the ability can reach with sight and hatched where it lacks line of sight; areas show their outline; windows hide until the cast's replay ends (DD); the cast panel lists every creature hit with its predicted damage and KILL chips, and marks unprovoked creatures "provokes" (player areas hit and provoke them, §8).

### 4.9 Vision: FOV, line of sight, memory

| Rule | Value |
|---|---|
| Field of view | disc dx² + dy² ≤ r(r + 1) = **42** (r = 6): 6 cells along the axes, 4 on pure diagonals, a 13 × 13 box, **137 cells** |
| Line of sight (DD G14) | symmetric Bresenham: A sees B when the line A→B or B→A has no sight-blocking cell between them; endpoints are never tested (neighbours always see each other) |
| Sight blockers | TREE and ROCK, plus a POI landmark flagged `blocks_sight` (in v1 only the Old Watchstone, §13.4; static, so read by cell like terrain, §18). Water, bushes, sea, creatures, structures and every other POI never block sight |
| Quirk (kept) | a diagonal gap between two trees can be seen and shot through, not walked through |
| Edge reveal | a TREE or ROCK touching a visible ground cell is also marked explored, even one cell outside the disc (DD `REVEAL_WALLS`), so forest edges read on the maps |
| When | at the end of every round (step 8) and at run start, from the hero's cell |
| Memory | `explored` = `explored` OR `visible`, never cleared; static things are remembered once seen, creatures only while visible (§14) |
| Fog | unexplored: void; explored but out of view: dimmed; in view: full; the fog cross-fades over 0.12 s from the round's first beat (DD) |

One LOS function serves the FOV, targeting and monster perception, so the hero and a monster always agree on who sees whom.

### 4.10 Perception and the activity bubble

**This section owns these numbers:**

| Number | Value | Meaning |
|---|---|---|
| Hero FOV radius | **6** | §4.9 |
| Aggro range (default) | **7**, Chebyshev, needs line of sight | a Hostile notices the hero; per-kind overrides in §11, bosses in §12 |
| Hearing | **2**, Chebyshev, through obstacles | noticed without line of sight |
| Hurt | — | any harm from the hero: noticed at once; a non-hostile becomes provoked (§11) |
| Forget | **10** of its own decisions without perceiving the hero | "?" + "loses track of you" |
| Pursuit | **1.5 × aggro** (10.5 by default) from the last known cell | beyond it the chase ends; director hunters are exempt (§12) |
| Leash · Skittish flee radius | 14 from home, or a ring inward of the home's ring (the ring leash) · 4 | owned by §11 |
| Activity bubble | **24**, Chebyshev from the hero | below |

- Notice feedback: a "!" popup and "The Ogre Brute notices you!", only when the hero can see the creature (nothing is drawn over fog). Unprovoked non-hostile creatures perceive the hero but never "notice" (no "!").
- **Aggro outranges sight on diagonals.** An Ogre at (+5, +5) is at Chebyshev 5 ≤ 7 with a clear line, so it notices the hero; the hero's disc stops at 4 on diagonals (50 > 42), so it is unseen until it steps closer. Edge arrows only cover creatures the hero can see.

**Activity bubble [NEW].**

| Rule | Value |
|---|---|
| Membership | turn takers within Chebyshev 24 of the hero's cell at the step-3 snapshot (a 49 × 49 box, ≈ 2,400 cells) |
| Inside | full tick, decide and act every round. Exception: Morvath's hunting undead (director hunters, §12.7) more than 7 cells from the hero tick as usual but spend their action on the cheap far-mover step (below) even inside the bubble; within 7 they chase and pathfind normally |
| Outside: frozen | no action, no tick: conditions do not decay, no regeneration, no DoT; cooldowns are absolute rounds and simply expire |
| Still running outside | the world phase (§12): director spawns, conversions, raids, scorching; and the **far-mover step**: director hunters (Morvath's hunting undead from stage 4, Pyraxis raiding or Wrathful; §12.5) that are outside the bubble advance one greedy step toward the hero per round (no pathfinding, no attack, no cast; blocked → no move) |
| Entering | acts from the next round's snapshot |
| Why 24 | the screen reaches at most ≈ 12 cells from the hero (1440p), so a creature unfreezing at 24 gets ≥ 12 rounds of normal life before it can be seen: freezing is never visible. ≈ 50 creatures inside at R3 density, near the 40-actor budget (§18) |

### 4.11 Camera

| Window (physical) | UI factor | Canvas | Cells visible beside the sidebar | Texels |
|---|---|---|---|---|
| 1920 × 1080 | ×2 | 960 × 540 | **11.25 × 8.4** | 1:1 |
| 2560 × 1440 | ×2 (even factors preferred) | 1280 × 720 | 16.25 × 11.25 | 1:1 |
| 3840 × 2160 | ×4 | 960 × 540 | 11.25 × 8.4 | 2 × 2 px each |
| 1600 × 900 | ×2 | 800 × 450 (minimum) | 8.75 × 7.0 | 1:1 |
| 1366 × 768 | ×1 | 1366 × 768 | 17.6 × 12 | 2:1, mipmapped |

- **Zoom:** fixed at 0.5 (128-px art drawn at 64 canvas px). The player has no zoom in v1; the World Map and minimap give the overview.
- **Framing (DD CameraRig):** the hero sits at the centre of the free rect (the map area minus docked windows), at whole pixels. The anchor eases 0.25 s (QUAD out) when a window docks or closes (setting "Keep the hero visible beside windows", on).
- **No clamping:** the camera never stops at the grid's edge; everything beyond the grid draws as open sea, so the hero is always centred.
- **Jumps:** a move of more than 1.5 cells (Charge, Disengage, Blink, a push or pull) eases 0.20 s; a jump of more than 12 cells (Scroll of Recall) cuts through a fade (out 0.20 s, in 0.25 s; DD's floor-change times).
- **Intro zoom (DH `CameraController`):** at run start the view opens at 2× the normal area (zoom 0.25) on the Hunter's Camp and springs to 1× on DH's k150/c10 (overshoots to 0.77× at 0.27 s, reads as settled by ≈ 0.6 s, fully at rest ≈ 0.8 s). Input works from the first frame and the first input snaps it to 0.5. Interface Motion Calm = a plain 0.6 s ease; Off = none. Its place in the run-start sequence: §3.
- **Screen shake:** trauma shake per §16.

**Off-screen awareness.** The FOV (13 cells) is taller than the view (8.4 cells at 1080p), so FOV rows 5-6 above and below the hero, and column 6 left and right, are seen but off-screen.

| Aid | BE rule (built on DD) |
|---|---|
| Edge arrows | up to 6, nearest first, for **visible threats** outside the free rect, each with its threat number (click = look; hover = tooltip). A visible boss gets one in any state, first and in its colour (a sleeping Pyraxis shows "z" in place of a number); plus 1 flag arrow (white pennant) with the remaining steps (click = travel to the flag). Other non-hostile creatures get none |
| In-view list | order: (1) threats and the boss in any state (a sleeping Pyraxis too), by Chebyshev distance, then lower HP, then spawn order; (2) structures; (3) other unprovoked non-hostile creatures, dim stripe and disposition word. Tab follows this order. Row caps and layout: §15 |
| Threat preview | DD's threat chips (ATK 5 · SHOT 6 · AREA 9 · MOVE · – · z unaware · ? searching), the HP bar's "−N if you wait" stripe and the hovered creature's threat zone. Sources: noticed threats, damaging auras (Glacius's Cold Presence), hazards (burning ground). Unprovoked non-hostiles, a sleeping Pyraxis included, never add danger |
| Danger map (F) | every cell a noticed threat can hit next turn, with the damage of standing there; aura cells that only apply conditions (a Frost Obelisk's Chilled) show hatched, without a number |

### 4.12 Auto-explore: not in v1

Decision: **no auto-explore command in v1.**
1. **Open ground breaks it.** DCSS-style "walk to the nearest unexplored frontier" works with corridors; on an open island the nearest frontier rings the hero, so it spirals outward and spends turns on the Heartland while the clock runs.
2. **Direction is the decision.** Where to explore (toward Intel circles, clue sites, a quest area) is the core choice of the Hunt pillar; a key that chooses for the player hides the most interesting decision.
3. **Run already covers it.** Shift + a direction walks into the unknown and stops at anything new (§4.6); a map click or `>` covers long known routes.

The sweep bot keeps DD's `RunBot.frontier_cell` (BFS to the nearest explored cell bordering fog) for balance runs (§18); the feature can ship later behind a key if playtests ask for it.

### Built from

- **DD core:** `DD: scripts/core/turns/turn_system.gd`, `scheduler.gd`, `actions/*` (round, costs, DECISIONS G1-G28); `DD: scripts/core/util/dir8.gd`, `line_of_sight.gd`, `fov.gd`, `pathfinder.gd`; `DD: scripts/core/dungeon/dungeon_floor.gd` (`is_free`, `corner_ok`, `apply_view`), `occupancy.gd`; `DD: scripts/core/run/run_queries.gd` (`bump_action`, `travel_path`, threats, rest checks); `DD: scripts/core/ai/enemy_brain.gd` (`perceives`, `PURSUIT_FACTOR` 1.5); `DD: scripts/core/defs/game_rules.gd` (FOV, hearing, forget).
- **DD presentation:** `DD: scripts/ui/play/input_router.gd`, `player_input.gd` (gate, buffer), `world_input.gd`, `travel.gd` (`REST_LIMIT` 100, `WALK_REPEAT_DELAY` 0.20), `targeting.gd` (initial aim 7.2, `step_back`), `look_mode.gd`, `cursor_hints.gd`; `DD: scripts/view/camera_rig.gd`, `replay_player.gd`; `DD: scripts/ui/hud/edge_arrows.gd` (`MAX_ARROWS` 6), `in_view_list.gd`; `DD: tests/fakes/run_bot.gd` (`frontier_cell`).
- **DH:** `DH: Assets/Scripts/Camera/CameraController.cs` (intro zoom spring 8 → 4, k150/c10).

### Decisions made here

- **[USER]** The hero spawns at the map centre (the run opens on the Hunter's Camp, §4.11), the DD right sidebar frames the view, and hovered entities spring as in DH (§16).
- **Round:** the world phase runs at step 6 (after the actors, before the hero's tick); a boss death ends the round wherever it happens; unseen beats take 0 s and log nothing.
- **Non-hostile creatures** never stop movers or block rest, add no danger, get no edge arrow, list last in In-view; bumping them attacks without confirmation.
- **The boss** is a threat unless it is Passive and unprovoked (a sleeping Pyraxis, §12.9): then it stops no travel, blocks no rest and adds no danger, but keeps its edge arrow and its In-view place, its first sight still stops travel (a boss event), and a bump attacks and wakes it.
- **Sight:** POIs never block sight, except a landmark flagged `blocks_sight` (in v1 only the Old Watchstone, §13.4).
- **Interact and clicks:** E with two or more props in reach outlines them and asks for a direction (DD's prompt). A far click on a POI or chest travels there and performs its arrival act (a trader then opens for 1 turn); Shift+click travels only.
- **Travel:** extra stops for discoveries (setting, on) and announcements; ticks of conditions already on the hero do not stop it; the travel flag, `>` to resume (DD's descend key reused), flags in fog lead to the edge of the known map.
- **Rest:** cost estimate shown (whole points missing, less the fractional store, rounded up); a second Shift+R above 30 turns (setting, on); Nourished counts as an HP source; sleeping bosses do not block rest; refusals follow DD's `rest_reason` order.
- **Campfire rest:** §13.9's +2 % Max HP per round makes HP a regenerating pool within Chebyshev 2 of the campfire for the estimate, the stop rule and the refusals. It runs through the HP regeneration store and counts on rest rounds only (a `resting` flag on the Rest mode's Waits; a plain Wait heals nothing). It is the one place where resting heals without gear or food, the camp exception to the sheet's "resting regenerates mana only".
- **Campfire bump:** opens its camp summary for free, like the other POI windows; only SCOUT landmarks and decorations refuse a bump.
- **Pace:** chained steps 0.14 s (≈ 7 cells/s); rest rounds 0.04 s.
- **Activity bubble:** snapshot at step 3; frozen actors do not tick; the director moves far hunters one greedy step per round, and Morvath's hunting undead more than 7 cells from the hero take that step inside the bubble too (§12.5).
- **Mimic** opening attempt springs it (1 turn). **Trader:** reopening the panel while still adjacent is free; Esc closes the window, not the trade session.
- **Keys:** vi keys off by default with a "Vi keys" preset (Quests → O); `A` unbound; holding Wait never repeats.
- **Camera:** no player zoom; no clamping (sea beyond the grid); jumps over 12 cells cut through a fade; edge arrows for threats and the boss in any state, plus one flag arrow.
- **Auto-explore:** not in v1. **Hint chips:** SHOOT, PROVOKES, WARDED, TRADE, TALK, DRINK, COOLING N, INSPECT, CAMP SUMMARY added.

### Open questions

1. **View size (§20 Q12).** At 1080p the view is 11.25 × 8.4 cells while the FOV is 13 × 13, so two rows above and below the hero are seen but off-screen (edge arrows cover threats there). Add a hold-to-peek zoom-out in v1 (hold a key: camera 0.25, about 22 × 17 cells, art downsampled 2:1), or wait for playtests?
2. **Aggro shape (§20 Q13).** Aggro is a Chebyshev square (7) and the FOV a Euclidean disc (6), so hostiles on diagonals notice the hero from up to ≈ 9.9 cells while the hero sees only ≈ 5.7 cells that way (DD had the same asymmetry at 12 vs 8). Keep it, or make aggro a disc (dx² + dy² ≤ 56) so the hero is never noticed from far outside its own sight?
