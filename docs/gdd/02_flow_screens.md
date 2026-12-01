## §2 Game Flow & Screens

The app has three scenes: Boot, the menu scene (Main Menu, Boss Selection, Character Selection, Settings, Help, Run Summary) and the run scene (hunt start, the in-run screen and its windows, Pause, the end sequences). This section defines every screen's purpose, contents, inputs and transitions.
It drives the mockup milestone. Layouts, skins and HUD details belong to §15, motion to §16, run rules to §3.

### Screen flow

```mermaid
flowchart TD
    Boot["S1 Boot"] --> Menu["S2 Main Menu"]
    Menu -- Play --> Boss["S3 Boss Selection<br/>4 bosses + Random, Expert toggle"]
    Menu -- Settings --> SetM["S8 Settings"]
    SetM -- Back --> Menu
    Menu -- Help --> HelpM["S9 Help"]
    HelpM -- Esc --> Menu
    Menu -- Quit --> Desk(("Desktop"))
    Boss -- Back --> Menu
    Boss -- "Choose Character" --> Char["S4 Character Selection"]
    Char -- Back --> Boss
    Char -- "Begin Hunt" --> Start["S5 Hunt start<br/>build, Random reveal, intro zoom, banner"]
    Start --> Run["S6 Run<br/>world + sidebar + in-run windows"]
    Run -- Esc --> Pause["S7 Pause"]
    Pause -- Resume --> Run
    Pause -- Settings --> SetP["S8 Settings (modal)"]
    SetP -- Back --> Pause
    Pause -- "Abandon Hunt (confirm)" --> Sum["S12 Run Summary"]
    Pause -- "Quit to Menu (confirm)" --> Menu
    Run -- "boss dies" --> Win["S10 Victory"]
    Run -- "hero dies" --> Died["S11a Defeat: YOU DIED"]
    Run -- "timer full" --> Corr["S11b Defeat: CORRUPTED"]
    Win --> Sum
    Died --> Sum
    Corr --> Sum
    Sum -- "Hunt Again" --> Start
    Sum -- "New Hunt" --> Boss
    Sum -- "Main Menu" --> Menu
    Run -. "close window (confirm)" .-> Desk
```

### Screen catalogue

| ID | Screen | Scene / kind | Purpose | Mockup next milestone |
|---|---|---|---|---|
| S1 | Boot | boot scene | Load and validate content | yes: the title text and the loading line |
| S2 | Main Menu | menu | Entry point | yes |
| S3 | Boss Selection | menu | Pick the boss (or Random) and the mode | yes |
| S4 | Character Selection | menu | Pick the character | yes |
| S5 | Hunt start | run, opening beats | Build the island, reveal, arrive | yes: Random reveal and opening banner |
| S6 | Run (in-run screen) | run | Play; hosts the in-run windows | yes: HUD and windows (§15) |
| S7 | Pause and confirmations | run, modal | Resume, settings, abandon | yes |
| S8 | Settings | menu screen or run modal | Options | yes |
| S9 | Help | modal | Keys, mouse, a rules primer | yes: KEYS, MOUSE and THE HUNT tabs |
| S10 | Victory | run, sequence | The boss falls | yes |
| S11 | Defeat: death / corruption | run, sequence | Why the hunt was lost | yes (2 variants) |
| S12 | Run Summary | menu | Results and the next hunt | yes |

Every screen is mocked up at the next milestone, Boot and Help included (§15.9's checklist).

### S1 Boot

- **Purpose:** load and validate content (DD's `DB` pattern), set the display scale, hand over to the Main Menu.
- **Shows:** "BOSS EXTERMINATION" as text in the display font (the logo is never a PixelLab asset [USER]; the title stays text until one is supplied); a status line ("Loading content…") with DD's spinner. In dev builds, a content error opens DD's error panel listing the bad ids.
- **Actions:** none; once loading is done, any key skips the rest of the splash.
- **In / out:** app launch → after loading and at least 0.6 s (DD) → curtain → S2.

### S2 Main Menu

- **Purpose:** the entry point.
- **Shows:** the working title as text (Doto 900, display size, §17.6); buttons **Play**, **Settings**, **Help**, **Quit**; the version string at the bottom right. Backdrop: the game's own world view of a fixed demo island around a Hunter's Camp at dusk (campfire, trader, fountain), camera drifting slowly, no simulation, no extra art.
- **Actions:** mouse with DH button springs (§16); Up/Down move focus, Enter activates; F1 = Help. Quit closes the game without a confirmation (nothing can be lost here).
- **Motion:** DH's menu spring-in (panel, then buttons) (§16).
- **In:** S1 (curtain); S3 Back, S8 Back, S9 Esc, S12 Main Menu (panel swap, §16.12); S7 Quit to Menu (curtain).
- **Out:** Play → S3; Settings → S8; Help → S9; Quit → desktop.

### S3 Boss Selection

- **Purpose:** choose the boss to hunt (or Random) and Standard or Expert.
- **Layout hint (960 × 540 canvas):** five cards in a row (4 bosses + Random), a detail panel for the focused card below them, a footer with the Expert toggle, the seed field, Back and Choose Character.

**Boss card fields**

| Field | Content | Owner of the copy |
|---|---|---|
| Portrait | The boss sprite (boss_1-4, 128 px) at an integer scale, on a frame in the boss color, idle breathing; DH card spring on hover | §17 |
| Name and title | "Morvath, the Lich King" | §12 |
| Hunt style | One tag: SWARM, FORTRESS, GREED, SPREAD | this section |
| Lore line | One sentence, at most 90 characters | §12 |
| Map rule summary | 2-3 short lines: the exclusive biome, what stands in the way, how it escalates | §12 |
| Gate chip | One short state (table below) | §12 |
| Corruption timer | "1,200 turns · 6 stages" with a 6-tick bar in the boss color (Expert "2,400 turns") | §3 |
| Recommended | 1-2 character portraits with a one-line reason; a red "hard matchup" line where one applies | §12 |
| Detail panel extras | Boss level (15 / Expert 20), expected length (30-45 / 60-90 min), the Expert rule line (only with Expert on) | §3, §12 |

**Card copy (§12's BossDef copy and Counterplay tables own it; this table mirrors them)**

| | Morvath, the Lich King | Glacius, the Rimeback | Pyraxis, the Hoard Tyrant | The Gleaming One |
|---|---|---|---|---|
| Style | SWARM | FORTRESS | GREED | SPREAD |
| Lore line | "A king who would not stay buried. His graves keep giving up soldiers." | "Little blood under a great deal of ice. The cold walks a step ahead of it." | "It sleeps on a hoard scattered across the island, and it counts every coin." | "A star fell and opened an eye. Whatever its light touches, it keeps." |
| Map rule | The Necropolis. Undead rise across the island in growing waves and hunt you from stage 4. Each standing Cursed Graveyard adds to every wave. | The Frozen Wastes. Invulnerable until 3 Frost Obelisks fall (Chilled aura, 2 Frost Owlbear guards each). Its scales harden every stage. | The Ember Peaks. ×1.5 chests and ×1.25 gold. Every chest feeds its Greed; at 8, 16 and 24 it raids you. From stage 5 it scorches fountains. | The Gleaming Rift. It appears only when 3 Anchor Eyes fall. Radiant Tendrils spread and turn creatures into Illuminated hunters. |
| Gate chip | Fight anytime | Invulnerable until 3 Frost Obelisks fall | Sleeps on its hoard | Appears when 3 Anchor Eyes fall |
| Recommended | Warden (holds the waves); Pyromancer (fire through crowds). Morvath is immune to Poison and Shadow. | Pyromancer (fire ignores Armor and hits its weakness); Ranger (big shots beat Guard; range avoids Thorny and Cold Presence's adjacent damage). **Hard matchup: Warden** (all-physical damage into Armor 10 + Guard) | Warden (outlasts raids); Ranger (kites the breath). **Hard matchup: Pyromancer** (Pyraxis resists fire: Kindling lets half through until it turns Molten at 50 % HP) | Ranger (cuts tendrils from range); Pyromancer (burns Illuminated packs) |
| Expert rule | Undying: rises once at 50 % HP unless all 4 Cursed Graveyards fall | Rime Shell: immune for 3 turns at 66 % and 33 % HP, calls 2 Frost Owlbears; 4 obelisks | 4 raids (Greed 8 / 16 / 24 / 32); Fire Imps guard the hoard | Tendrils convert at radius 4 from the start, up to 16; 4 Anchor Eyes |

With Expert on, counts on the cards follow the mode (4 graveyards, obelisks or Anchor Eyes).

**Random card**

| Field | Content |
|---|---|
| Portrait | A card back with a "?" sigil cycling through §12.1's four boss colors (1 s each; The Gleaming One's gold) |
| Name | "Random": "Let fate pick your quarry." |
| Rule | "The boss is drawn when the hunt begins and revealed by a card flip." |
| Bonus | "Hunter's Gamble: +10 % XP and gold." |
| Timer | "1,200 turns · 6 stages" (every v1 boss shares it; Expert 2,400) |
| Recommended | "Any hero." |

**Expert toggle:** one toggle in the footer for every card, labeled "EXPERT HUNT" with a key cap (X); off by default; available from the start [USER]. Its tooltip lists what changes (the Expert table in §3): 2,400 turns, a 128 × 128 island with ring R4, level cap 20, boss level 20, XP ×0.9625 instead of ×1.1 (the hunt XP rate, §6), 4 boss structures, more champions, faster escalation, one Expert rule per boss, 60-90 minutes. When on, every card shows an EXPERT ribbon, its 2,400-turn timer and its Expert rule.

**Seed field:** collapsed by default ("Seed: random"); click it to type an 8-hex-digit code (format in §3); Clear returns to random.

- **Actions:** hover a card → DH card spring (target scale 1.2) and the detail panel shows it; click or Enter → select (press kick; the card stays lifted); Enter again, a double-click or **Choose Character** → S4. Left/Right move focus; X toggles Expert; Esc or **Back** → S2. Choose Character stays disabled ("Choose a boss") until a card is selected.
- **First-hunt hint:** a one-line hint above the footer, "First hunt? Try Morvath with the Warden.", shown until the first hunt on this device ends.
- **In:** S2 Play; S4 Back (selection kept); S12 New Hunt (last boss and mode pre-selected).
- **Out:** S4 (panel swap; the chosen card flies into S4's boss chip, §16.12); S2.

### S4 Character Selection

- **Purpose:** choose the character, see its difficulty and abilities, and see how it fits the chosen boss.
- **Layout hint:** a boss strip on top; a **scrolling roster** of character tiles on the left, built for any number of characters [USER, M2 review]; the detail panel on the right; footer with Back and Begin Hunt.

| Field | Content | Owner of the numbers |
|---|---|---|
| Boss strip | Chosen boss portrait, name, mode chips (EXPERT, RANDOM). Random shows the card back and "Hunter's Gamble +10 %" | §3 |
| Roster [USER, M2 review] | A grid of character tiles (64-px portrait, name, difficulty skulls; DH card spring), 3 per row, scrolling once it passes 3 rows; any number of characters, in `CharacterDef.order`. **Locked characters** keep their place: the portrait as a dark silhouette, a lock glyph, the name and "LOCKED"; hover shows the requirement ("Unlock: slay Pyraxis with the Ranger"). Selecting one shows its detail panel read-only, with the requirement where Begin Hunt would be (disabled). `CharacterDef.unlock` names the achievement (none = unlocked; v1's three are unlocked, §20 Q47) | §5, §17, §20 Q47 |
| Name and fantasy | "Warden: a shield-bearing veteran who outlasts" | §5 |
| Difficulty | 1-3 skulls in DD's gap tones (green / yellow / red), the word Easy / Medium / Hard, and one line on why | §5 |
| Attributes | STR, DEX, INT, WIL, VIT with DD stat icons; extra bonuses (Warden Attack +4) | §5, §6 |
| Vitals preview | "HP 73 · Energy 15" (Mana for the Pyromancer), regen per 10 turns, growth per level | §5, §6 |
| Basic attack | What it does without abilities: "Sword (melee)", "Short Bow (ranged)", "Staff bump (weak): Throw Flame is your real attack" | §5 |
| Abilities | One row each (5-7): icon, name, ACTIVE / PASSIVE chip, unlock-level chip ("Lv 5"), one-line effect; the level-1 ability marked "Start"; hover = the full ability tooltip with live numbers | §5, §8 |
| Focus and auto | "Focus: STR 2 : DEX 1 : VIT 2" and the toggle "Auto-assign attribute points" (on by default); its tooltip says auto can be switched in the Stats tab at any time. The choice carries into the run | §6 |
| Kit | Starting items as thumbnails with item tooltips | §5, §9 |
| Matchup chip | Against the chosen boss: "Recommended" (green), "Hard matchup: {reason}" (red) or nothing; hidden for Random | §12 |
| Begin Hunt | Primary button | — |

Example (Warden; numbers and lines from §5):

```
WARDEN: a shield-bearing veteran who outlasts                 Difficulty 1/3 (Easy)
Forgiving: tough, heals by fighting, survives one killing blow.
STR 7  DEX 5  INT 5  WIL 5  VIT 8  · Attack +4
HP 73 · Energy 15 (+5.5 per 10 turns) · +2.5 HP and +0.5 Energy a level
Basic attack: Sword (melee)
Lv 1   Shield Bash   ACTIVE    strike + Stunned 1                        Start
Lv 3   Bloodthirst   PASSIVE   heal on basic hits
Lv 5   Charge        ACTIVE    dash up to 4 cells in a line and strike
Lv 8   Second Wind   PASSIVE   first lethal hit leaves you at 1 HP; recharges at fountains
Lv 11  Cleave        ACTIVE    strike every adjacent hostile
Focus: STR 2 : DEX 1 : VIT 2        [x] Auto-assign attribute points
Kit: Sword · Round Shield · Scale Mail · 2 Health Potions · 2 Bread
vs Morvath: RECOMMENDED (Cleave holds the undead waves)
[Back]                                                         [Begin Hunt]
```

The other two kits list their rows in unlock order (§5): Ranger Lv 1 Aimed Shot (Start) · Lv 3 Disengage · Lv 5 Poison Arrow · Lv 7 Keen Eye · Lv 9 Fleet-footed · Lv 12 Volley; Pyromancer Lv 1 Throw Flame (Start) · Lv 2 Kindling · Lv 4 Fireball · Lv 6 Blink · Lv 8 Ember Skin · Lv 10 Flame Wall · Lv 12 Fire Storm.

- **Actions:** hover, click or the arrow keys move through the roster (Up/Down by row, Left/Right by tile; it scrolls to keep the focus in view); Tab walks the rows (ability tooltips open on focus); click or Space flips the Auto-assign toggle; Enter = **Begin Hunt**; Esc = **Back**.
- **In:** S3 (panel swap, §16.12).
- **Out:** Back → S3 (boss selection kept); Begin Hunt → the card flies to the center → curtain → S5.

### S5 Hunt start

- **Purpose:** build the island, then land the player in it with the target and the clock clear.
- **Beats (rules and text in §3, motion in §16):**
  1. **Build** behind the curtain: the screen stays covered (DD `App.hold_change`) while the WorldBuilder runs. After 0.5 s a status line appears ("Raising the island…", "Hiding the lair…"). The build-time budget is in §18.
  2. **Random reveal** (Random only): a face-down card over the dimmed world flips to the drawn boss (portrait, name, the Hunter's Gamble chip), about 1.5 s.
  3. **Intro zoom:** the camera starts at twice the normal view over the Hunter's Camp and springs in (DH); the sidebar slides in (DH).
  4. **Opening banner and log line** (§3).
  5. **First tip** on the first hunt (see the onboarding table below).
- **Input:** during the Random reveal, the first key or click only skips the reveal. After it, play input works from the first frame and the first input snaps the intro zoom to normal (§4); banners never block input.
- **In:** S4 Begin Hunt; S12 Hunt Again. **Out:** S6.

### S6 Run (in-run screen)

- **Purpose:** play the hunt.
- **Shows:** the world (about 11 × 8 cells at 1080p, §4) and DD's right sidebar: corruption bar and boss tracker; name, level, region, gold, turn; minimap; HP and Mana/Energy; XP; condition chips; hotbar 9 + Wait; caption; In-view list; log; command buttons (§15.2). Over the world sits the map-area HUD (§15.3): the objective tracker at the top left (the Hunt objective and up to 3 quests; not in the sidebar, as settled by §20 Q30), the boss bar, the feature chip, toasts, edge arrows and banners.
- **Actions:** movement, attacks, abilities, travel, rest and keys are in §4; windows below.
- **Out:** Esc → S7; boss dies → S10; hero dies → S11a; timer full → S11b; closing the window → quit confirmation (S7).

**In-run windows and moments** (all open over the world; the turn costs are §4's)

| Window or moment | Opens with | Turn cost | For | Owner |
|---|---|---|---|---|
| Character window: Bag tab | I, Bag button | free; equip, use, drop = 1 | 30-slot bag, 10 equipment slots, consumables | §9, §15 |
| Character window: Stats tab | C | free | Attributes, Auto-assign toggle, manual Apply / Reset, stats | §6, §15 |
| Character window: Skills tab | S | free | Abilities (locked ones with their unlock level), hotbar binding | §8, §15 |
| Inspect | V on a creature, POI or structure | free | The full sheet: disposition, kit, resistances | §11, §15 |
| World Map | M, minimap | free; travel from it = 1 per step | Explored island, POIs, Hunt highlights, legend | §14 |
| Quest Log | L | free | Quests, progress, the boss objective | §13, §15 |
| Quest-giver dialog | bump, click or E | open free; Accept / Complete = 1 | Offer, progress, turn-in, reward choice | §13 |
| Trader panel (the Character window's TRADE tab) | bump, click or E | open = 1; trading free; Esc closes the window, not the session, so reopening it while still adjacent is free; a round that ends away from the trader ends the session | Stock beside the bag, rumor, buyback | §13, §15 |
| Fountain dialog | bump, click or E | open free; Drink = 1 | Restore; state ready / cooling / scorched | §13 |
| Clue-site dialog | bump, click or E | open free; Inspect = 1 | +1 Lair Intel | §13 |
| Campfire dialog (camp summary) | bump, click or E | free | Stage and turns left, Lair Intel, known fountains and their states, the rest line | §13, §15 |
| Messages | P, the log's "+" | free | The full message log | §15 |
| Chest / loot pile tooltip | hover | free | Contents, rarity | §9, §15 |
| Level-up moment | an XP threshold | — | Level, points spent by focus, new abilities | §6, §16 |
| Ability-unlock toast | an unlock level | — | "You learned Cleave!", hotbar slot | §8, §16 |
| Region discovered banner | first entry into a region | — | Name and XP | §10, §16 |
| Stage and warning banners | stage change; 75 % and 90 % | — | Escalation, turns left | §3 (text), §16 (look) |
| Boss moments | first sight, raid warning, manifestation, gate opening, a structure destroyed | — | Boss banners and entrance | §12, §16 |
| Help | F1 or ? | free | See S9 | §15 |

**Reaching a POI** (§4.4, §4.5): bump it, press E or click it. A click on a distant POI travels there and performs the arrival act (a trader opens for 1 turn, a dialog opens free); Shift+click travels only. With two or more POIs in reach, E outlines them and asks for a direction.

### S7 Pause and confirmations

- **Opens with:** Esc when nothing else takes it (DD's router: Esc first closes the top window, cancels aiming, stops travel). The replay first skips to its end so the frame behind is the current state. Pausing is free and nothing advances while paused.
- **Shows:** the world dimmed behind DD's scrim; a header with the boss portrait and name, the mode, "Turn 412 / 1,200 · Stage 3/6" and the seed (with Copy).
- **Buttons:** **Resume** (Esc), **Settings** (→ S8 as a modal), **Abandon Hunt** (danger), **Quit to Menu** (danger). F1 still opens Help.
- **Abandon Hunt:** a DD danger dialog with hold-to-confirm (1.0 s) and DD's 0.25-s misinput guard: "Give up the hunt? The run ends now and cannot be resumed." → ABANDONED → S12.
- **Quit to Menu:** the same dialog: "Quit to the main menu? This hunt will be lost and no summary is shown." → ABANDONED → curtain → S2.
- **Closing the window during a hunt** (window X, Alt+F4): "Quit Boss Extermination? The hunt in progress will be lost." [Cancel] [Quit].

### S8 Settings

DD's settings screen: tabs Video, Audio, Interface, Gameplay, Controls; rows apply at once and are saved per device (§15 owns the rows). From S2 it is a menu screen (Back → S2); from S7 it is a modal over the run (Back → S7).

### S9 Help

DD's help overlay (F1 or ? anywhere; the Help button on S2). Tabs: **KEYS** (generated from the live InputMap, with the World Map keys, §14.2), **MOUSE**, and a new **THE HUNT** tab: a one-page primer on the clock (what costs a turn, what is free), Lair Intel, dispositions, fountains, resting and the campfire, and the four ways a hunt ends. Esc closes it.

### S10 Victory

- **When:** the boss dies (check order in §3).
- **Shows, in order:** the finale hit-stop and boss death cue; its summons crumble; the corruption tint washes away; the fanfare banner with the boss's `victory_banner`, title and subtitle ("MORVATH FALLS" · "The dead lie down again."; §12), a VICTORY stamp and "{N} turns to spare". The world stays visible behind.
- **Input:** any key after 0.6 s skips; otherwise it moves on at about 3 s (DD bout timing; exact beats §16).
- **Out:** curtain → S12.

### S11 Defeat

| Variant | Shows | Input | Out |
|---|---|---|---|
| **S11a Death** | Hold and shake, the screen darkens to 50 % over 0.8 s with the death jingle (DD); "YOU DIED" and a cause line, e.g. "Slain by a Skeleton Spearman's Thrust on turn 612." | Any key after 0.4 s skips | curtain → S12 |
| **S11b Corruption** | The world tints fully to the boss color over 1.5 s with the toll cue; the boss portrait rises over the darkened world; "THE WORLD IS CORRUPTED", the boss's `loss_line` as the subtitle (§12; e.g. "The dead outnumber the living. Morvath rules a silent island.") and "Too late! The world is already lost." | Any key after 0.6 s skips | curtain → S12 |

An abandoned hunt has no sequence: a 0.4-s fade to S12 with the headline "HUNT ABANDONED".

### S12 Run Summary

- **Purpose:** show how the hunt went and start the next one.
- **Shows:** the blocks defined in §3 (headline, hunt card, clock, hero, combat, world, boss objectives, items found, death recap, seed).
- **Reveal:** DD's summary sequence (lines 0.12 s apart, count-ups, stamps); any key finishes it at once.
- **Actions:** **Hunt Again** (Enter; same boss, character, mode and Auto-assign choice, new seed; §3), **New Hunt**, **Main Menu**, Copy seed; hover an item icon for its tooltip.
- **In:** S10, S11, S7 Abandon Hunt.
- **Out:** Hunt Again → curtain → S5; New Hunt → S3 (last choices pre-selected); Main Menu → S2.

### First-run onboarding hints

No tutorial level in v1. Onboarding is DD's tip system (`DD: scripts/ui/hud/tips.gd`) plus the THE HUNT help tab, the first-hunt hint on S3 and the difficulty lines on S4. DD's tip rules apply: each tip shows once per device, one at a time, at least 3 s apart, only while idle, never over a modal; Settings has Show tips and Reset tips.

| # | Trigger (first time on this device) | Tip |
|---|---|---|
| 1 | Arrival in the first hunt | "Hunt {Boss} before the corruption bar fills. Every action costs 1 turn; windows, the map and your bag are free." |
| 2 | First hostile in view | "Hostiles hunt you once they notice you. Hover one to see what it can do to you; V inspects it." |
| 3 | First non-hostile creature in view | "Not every creature is hostile: Passive ones fight back, Timid ones flee, Skittish ones bolt when you get close." |
| 4 | First POI within reach | "Bump it, click it or press E. Opening a trader costs 1 turn; trading is then free while you stay beside it." |
| 5 | First pick-up that beats worn gear | "Hold Shift over an item to compare. Sorting the bag is free; equipping costs 1 turn." |
| 6 | First level-up | "Your 2 attribute points went to your focus. Turn off Auto-assign in Stats (C) to spend them yourself." |
| 7 | First active ability learned after level 1 | "New ability on your hotbar: press its number, then pick a target." |
| 8 | HP at or under 25 % | "Low health: drink a potion, eat, or reach a fountain." |
| 9 | First rest | "Resting refills Mana/Energy and costs corruption turns. It restores health only with Health Regen gear, or within 2 cells of the Hunter's Camp campfire (+2 % Max HP a round). Tonics and fountains are faster." |
| 10 | First Lair Intel | "You learned something about {Boss}'s lair. Press M: the World Map marks what you know in the boss's color." |
| 11 | First stage change | "Stage 2: {Boss} grows stronger every 200 turns (400 on Expert). Watch the corruption bar." |
| 12 | First 75 % warning | "A quarter of the hunt is left. Head for the lair." |

### Scene transitions

**Your direction [USER] (2026-11-24): fancy menu transitions, full of animation, on springs like DyingHero's menus.** This replaces our first draft (DD's 0.4-s Bayer wipe and 0.12-s cross-fades). §16.12 owns every value. In short:

| Moment | Motion |
|---|---|
| Scene change: Boot → menu, menu → hunt, Hunt Again, hunt → summary, any → Main Menu | **The Hunter's Curtain**: DH's three-layer slide wipe in the theme's colors (§17.6) with stepped pixel edges, ≈ 1.1 s plus the build. The held curtain shows an emblem (the title, the boss portrait dropping in on a spring, or the result word) |
| Menu screen swaps (S2 ↔ S3 ↔ S4, S8, S9, S12) | DH's panel swap: going deeper, the old panel flies up and the new one springs up from below; Back mirrors it. Headers, cards and buttons then land one after another with pops and wobbles |
| Choosing a boss · a character | The chosen boss card flies into S4's boss chip while the others tumble away · the chosen character card flies to the center as the curtain sweeps in |
| Main Menu | Title letters fly in from random directions (DH's typewriter), the panel and buttons spring up (DH), idle bob and campfire embers |
| Buttons, cards, tabs, detail panels | Hover springs on cards (1.2), buttons (1.1 with a tilt), slots and icons; presses give a short, firm 5 % dip; detail panels refresh with a small rise and fade and never scale; Settings and Help contents are static [USER, M2 review] |
| Pause, Settings, Help, confirmations | DH's popup: rise in with an overhead ease (no scale pop), sink out |
| Run Summary | Blocks slide in one after another (no scaling), the result stamp slams last |

In-run game windows keep DD's fast motion (0.08-s fade + SNAP spring), and the World Map unrolls in 0.25 s (§16), because they open dozens of times a hunt.

### Built from

- DD: `scripts/game/app.gd` and `scripts/game/boot.gd` (flow, guarded scene changes, wipe), `scripts/ui/menu/character_create_screen.gd` (class card, kit thumbs, preview line), `scripts/ui/menu/settings_screen.gd`, `scripts/ui/menu/help_overlay.gd`, `scripts/ui/menu/run_summary_screen.gd`, `scripts/ui/play/run_dialogs.gd` (escape menu, abandon, quit confirmation), `scripts/ui/hud/tips.gd`, `scripts/ui/play/bout_fanfare.gd` (victory beats), `scripts/view/fx/screen_wipe.gdshader`.
- DH: `Assets/Scripts/UI/LevelSelection/LevelSelectionUI.cs` and `CharacterSelectionUI.cs` (boss grid with hover description, character panel), `UI/MainMenu/MainMenuUI.cs` (spring-in), `UI/EndGame/EndGamePanelsUI.cs` and `GameOverPanelUI.cs` (restart, end lines), `Camera/CameraController.cs` (intro zoom).

### Decisions made here

- Three scenes: Boot, menu (S2, S3, S4, S8, S9, S12) and run (S5-S7, S10, S11). Menu motion is your direction [USER]: DH-style springs everywhere, DH's panel swaps between menu screens and the Hunter's Curtain (DH's three-layer slide wipe, restyled) for scene changes (§16.12).
- Main Menu: Play / Settings / Help / Quit; the title as text; the backdrop is the game's own world view of a fixed demo island (no new art); Quit has no confirmation.
- Every screen S1-S12 is mocked up at the next milestone, Boot (S1) and Help (S9) included (§15.9).
- Boss cards add a hunt-style tag (SWARM / FORTRESS / GREED / SPREAD), a gate chip, the boss level and the expected length. **Boss card copy and matchups are §12's:** the lore lines, map-rule lines, gate chips, recommendations and hard matchups above mirror its BossDef copy and Counterplay tables (the short reasons in brackets are proposed here for BossDef `recommended`; §12 has the final word).
- Recommended characters (§12's Counterplay tables): Morvath → Warden, Pyromancer; Glacius → Pyromancer, Ranger (Warden flagged as a hard matchup); Pyraxis → Warden, Ranger (Pyromancer flagged as a hard matchup: Kindling lets half her fire through until Pyraxis turns Molten); The Gleaming One → Ranger, Pyromancer.
- **Character roster [USER, M2 review]:** S4 lists any number of characters in a scrolling grid; some may be locked until an achievement unlocks them (`CharacterDef.unlock`, §20 Q47). v1's three are unlocked.
- S4 lists each kit's abilities in §5's unlock order (the Ranger's Disengage at L3, Keen Eye at L7).
- S6 shows the map-area HUD over the world; the objective tracker sits at its top left (§15.3), not in the sidebar, as settled by §20 Q30.
- The in-run table mirrors §4's POI rules: a distant click travels and performs the arrival act (Shift+click travels only), Esc closes the trader window but not the session, and E with several POIs in reach asks for a direction.
- Tip 9 names the two ways resting heals: Health Regen gear, or the campfire's +2 % Max HP a round within 2 cells (§13.9).
- End-sequence lines (§3): S10 shows the boss's `victory_banner` title and subtitle; S11b shows the boss's `loss_line` as the subtitle, then DH's "Too late! The world is already lost."
- One global Expert toggle on S3 with key cap X; it is remembered for the session only.
- A collapsed custom-seed field on S3.
- S4 shows a matchup chip against the chosen boss (hidden for Random). The Auto-assign choice made on S4 carries into the run.
- The session remembers the last boss, mode, character and Auto-assign choice for New Hunt; nothing is written to disk except settings and tip flags.
- The Random reveal plays over the built world, after the curtain lifts and before the intro zoom.
- The Pause header shows turn, stage and seed. Abandon Hunt leads to the summary; Quit to Menu skips it; both need a hold-to-confirm.
- Help gains a THE HUNT tab; 12 tip triggers; a first-hunt hint on S3 ("Try Morvath with the Warden").
- Victory and corruption sequences can be skipped after 0.6 s, death after 0.4 s (DD's bout and death values; corruption follows the victory value).

### Open questions

- **Pyromancer against Pyraxis** (§12 open question 1, §20 Q6): Pyraxis has Fire resistance 1, but Kindling caps it at 50 % against her fire (§5), and the Molten phase drops it to 0 at ≤ 50 % HP (§12.9); her final fight still runs about 31 rounds unless raids chipped it (§12.11). Keep Kindling's cap plus Molten (the draft, flagged as a hard matchup), lower Pyraxis's base Fire resistance to 0.5 and drop the cap, or accept a long hard matchup? §12 owns the numbers; this screen only shows the result in the hard-matchup line and S4's matchup chip.
- **Custom seed field (§20 Q5):** ship it in v1 (sharing, bug reports) or hide it behind a developer flag?
