# DD enemy AI, monster templates, bosses and elites

Research note for the Boss Extermination (BE) GDD. Source: DailyDungeonGodot ("DD", Godot 4.7, GDScript), read
2026-11-23. Paths are relative to the DD root (`C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`) unless
stated. Where docs and code disagree, code and data were taken. DyingHero is not covered here (other readers).

Conventions: "Chebyshev" = `max(|dx|, |dy|)` (8-way king distance, DD's only range metric); `ALL8` = the fixed scan
order E, NE, N, NW, W, SW, S, SE on a y-down grid (`scripts/core/util/dir8.gd`); a "round" = one accepted player action
followed by every other actor once. DECISIONS ids (G26, CU9, LV15, BL3...) refer to `docs/DECISIONS.md`.

---

## 1. How it works in play (player-facing rules)

### 1.1 The round and who acts

- One round per accepted player action (`scripts/core/turns/turn_system.gd`): the player acts, then every other actor
  in `Scheduler.ordered()` order (initiative descending, then spawn order, `scripts/core/turns/scheduler.gd`), then the
  player's start-of-turn tick, then the field of view, then `round_index += 1`.
- Each monster, per round: start-of-turn tick (its conditions' damage/decay, damaging ground under it, TURN_STARTED
  hooks such as regeneration, HP/mana regen stats), then, if alive and its behaviour acts (`acts_each_turn`), exactly
  one decision (`EnemyBrain.decide()`), validated by the core (an invalid action silently becomes a Wait), executed.
- A stunned monster (`cond.stunned`, `cond.frozen`) still updates its perception but makes no decision (CU35).
- **No speed system**: every creature acts exactly once a round. Initiative only orders monsters inside a round
  (0 for most kinds; 58 kinds have `init=1`, 15 have `init=2`). "Slowed" is −1 Dexterity per stack; "Haste Other"
  gives Enraged (+4 Attack).
- Anything spawned during a round (a summon, a champion released) acts from the next round (G28).
- Enemy skills cost no mana and monsters regain none; monsters do not heal out of combat (only kinds with a
  regeneration passive heal).
- The AI draws **no random numbers** (deterministic: wander is a rotation, every scan follows `ALL8` or registry
  order).

### 1.2 Perception: noticing, hearing, forgetting (G26)

- A monster **notices** the player when the player is within its `aggro_range` (default **12**, per kind 8 to 16)
  **and** in line of sight (symmetric Bresenham, walls and sight-blocking entities block), **or** within
  `hearing_radius` **2** cells through walls, **or** when the player **hurts** it (any hit it survives, immune or
  blocked included; a damage-over-time tick only while it has not noticed yet).
- Noticing shows a **"!"** popup over the monster (colour `#F0943C`) and logs "The {enemy} notices you!". The core
  records the alert even when the monster is out of the player's view (it may hear through a wall); the presentation
  can hide it.
- Once it has noticed, it remembers the player's **last known cell** (`last_seen`), refreshed every round it still
  perceives the player. It pursues that cell, never a cell it cannot know.
- It **forgets** after **10** consecutive decisions without perceiving the player: **"?"** popup, "The {enemy} loses
  track of you.". On reaching the last known cell without seeing the player it simply waits there until it forgets
  (no search pattern).
- "In aggro" = has noticed **and** the last known cell is within **1.5 × aggro_range** (18 cells for 12) of the
  monster. A player who hurts a monster from farther than that (sniping) is noticed but not pursued.
- The player's own view radius is **8** (`GameRules.fov_radius`) while most monsters see **12**: monsters routinely
  notice the player before the player sees them.
- **No leash, no home, no give-up timer.** Because player and monsters move one cell a round, a monster that keeps
  line of sight inside its aggro range never loses the player in open ground: the only escapes are breaking line of
  sight for 10 rounds beyond 2 cells, or killing it.

### 1.3 Hunting, attacking, holding range

- **Chasing** (`chase_step`): one A* step toward the last known cell, other monsters blocking; if that path is blocked
  by entities, a second A* that ignores entities, stepping only if its first cell is free (so a queue moves up behind
  its leader, G27). No corner cutting anywhere (a diagonal step needs both orthogonal side cells walkable, G13).
- **Melee** (`can_melee`): only once noticed, only when adjacent (8-way, diagonals included) and the basic attack
  validates (no diagonal attack across a wall corner).
- **Ranged/spell pick** (`pick_ready_ranged_skill`): only while it perceives the player **this round**; the **first**
  skill in its list (basic first, then its innate skills in authored order, then later additions) that is not the
  basic attack, is aimed (not self), is offensive (deals damage or places damaging ground), is off cooldown, reaches
  the player (range, and line of sight when the skill needs it) and passes the full validator. First match wins, not
  the strongest.
- **Holding range** (`hold_or_reposition`): a caster whose ranged skills are cooling down waits in place when it
  perceives the player, is not adjacent and some affordable ranged attack of its own reaches the player; otherwise it
  chases. This stops casters from walking into melee (G27).
- **Cooldowns** use the round counter: a skill with cooldown C cast on round r is usable again on round r + C + 1
  (G3). Enemy breaths have C = 3 (every 4th round), bolts C = 1 or 2, summons C = 4 to 7.
- Monster area attacks hit only the other faction (G16): a dragon's breath never hurts the goblin beside the player.
  Healers heal and supporters buff only their own faction.

### 1.4 Idle behaviour

- Almost every DD monster **stands still** until it notices the player (most behaviours start with "out of aggro ->
  wait"). Only the **Wanderer** moves while idle, and its wander is a deterministic rotation through free neighbours
  that tends to jitter around one spot rather than explore.
- **Lurkers** (trapdoor spider, shadow wraith, eels...) spawn hidden (`Entity.lurking`): invisible to the player,
  perceiving nothing, until a party member comes within **2** cells (through walls) or hurts them; then "!" and they
  fight as a Chaser that same turn.
- **Floor bosses** are **dormant** until the player has seen them once (UL16): they perceive nothing and wait, even
  if they could see or hear the player; from the round after the first sight they notice normally. A dormant boss
  therefore never walks out to meet the player.

### 1.5 The behaviours (one sentence each, as the game shows them)

The Inspect window prints these exact sentences (`scripts/ui/tooltips/entity_tooltips.gd` `BEHAVIOURS`):

| Behaviour | In-game sentence | Typical DD kinds |
|---|---|---|
| Chaser | "Chaser: closes in and fights in melee." | rats, goblins, ogres, zombies, bears (261 kinds) |
| Skirmisher | "Skirmisher: keeps its distance and shoots; fights back when cornered." | kobold slinger, freezing wraith, archers (32) |
| Wanderer | "Wanderer: wanders and bites what it meets." | giant bat, wandering mushroom, ooze (30) |
| Sentry | "Sentry: never moves; spits at anything in sight." | oklob plant, briar patch (13) |
| Ranged caster | "Ranged caster: casts from range and holds position while its spell recharges." | mages, lich, dragons (120) |
| Summoner | "Summoner: raises the dead to fight for it; its minions give no reward." | necromancer, queen bee (33) |
| Healer | "Healer: heals its wounded allies first." | deep elf priest, gnoll shaman (6) |
| Teleporter | "Teleporter: blinks next to you." | imp, jumping spider, boggart (10) |
| Berserker | "Berserker: enrages below half health: +4 Attack." | troll berserker, dwarf berserker (9) |
| Supporter | "Supporter: strengthens its allies, then fights." | gnoll sergeant, moth of wrath (11) |
| Lurker | "Lurker: waits unseen until you come close, then strikes." | trapdoor spider, shadow wraith (8) |
| Boss (no sentence) | uses buffs, summons, attacks, blinks | set on every floor boss, overriding its kind's behaviour |

(Counts = enemy templates using each behaviour file family, from `data/entities/enemy_*.tres`.)

### 1.6 Group behaviour

What exists: healers heal the most wounded ally of their faction in range; supporters buff the nearest ally that
lacks their buff; summoners and bosses call minions (a boss keeps at most **4** of its own summons alive); a queue of
chasers flows behind its leader. What does **not** exist: no pack alert (hurting one wolf does not alert its pack), no
flanking or surrounding, no formations, no retreat at low health, no infighting between monsters, no monster ever
targets anything but the player's side.

### 1.7 Summons

A summon spawns on the first free neighbours of the caster in `ALL8` order, fights for the caster's faction, takes the
summoner's level and the **Minion** rank, gives **no XP and no drops** (G28), and acts from the next round. A summon
skill is refused (no wasted turn) when no neighbour is free.

### 1.8 Levels, ranks and rewards (LV1 to LV6)

- Every enemy kind has a level range (5 levels wide) and a **rank**: Minion, Standard, Strong, Elite, Boss. A spawned
  monster's health and damage come from its level and rank against an "on-level reference hero" (section 2.7); its
  own kind only gives its *shape* (a brute stays high in health, a caster high in spell damage).
- Every enemy shows "Lv 42" coloured by the gap to the hero (grey 10+ below, green 4 to 9 below, yellow within 3,
  orange 4 to 6 above, red 7 to 10 above, "Lv ??" with a skull beyond 10 above) and, from Strong up, its rank word.
- **Level gap**: every hit between two leveled sides more than 3 levels apart changes by **10 % per level beyond the
  third, capped at ±40 %** (a hero 7+ levels below a monster deals 60 % and takes 140 %).
- A kill gives XP and gold by level and rank; XP falls 20 % per level for a monster more than 5 levels below the party
  and is 0 from 10 levels below.

### 1.9 Champions (DD's elites)

A floor of a dungeon run has a 33 % chance of a **champion room**: a sealed room behind a "runed door" in a wall.
Standing in front of the door and opening it (1 turn) carves the room and releases a **champion**: one of the floor's
moving kinds, **12 levels above the floor's band**, with **×2 health, ×1.25 damage, ×3 XP**, **1 to 3 powers** drawn
from six (Vampiric, Thorny, Mighty, Stoneskin, Venomous, Frenzied), and possibly a **named form** of its family (a
DCSS unique's name, sprite and lore: "Ijyb the Twisted", "Tiamat the Red"). It notices the player at once. Its death
drops a **hoard** (one gear item, Rare 70 / Epic 25 / Legendary 5, plus gold). Its tooltip reads "CHAMPION · VAMPIRIC ·
THORNY" with one line per power.

### 1.10 Bosses

- A weekend daily's floor 9 (and every Abyss boss floor) is the boss's **lair**: a 5 × 4 safe room, an 8-cell bending
  corridor, then a 17 × 13 arena laid in the boss's **theme** biome. The boss stands alone on the arena's centre: no
  guards, no other enemies, chests, traps or decorations; its only help is what its own skills summon mid-fight (BL1).
- The boss is an **elite kind at level 50 with the Boss rank** (×15 health, ×3.2 damage, ×20 rewards: about 7,300 to
  11,800 HP), named when its family has forms, plus **kit skills** drawn by level (3 at level 50) from: Cataclysm (fire
  area), Hellfire (burning ground), Dark Ascension (self-buff), its theme's summon, Blink. It fights with
  `BossBehavior` (section 2.2). It wears two champion powers only when the hero is above level 50.
- It is **dormant until seen**; its first sight is a cinematic **entrance** (drops in, red flash, screen shake, roar)
  with a **banner** "The boss of this dungeon: {name}!" and reveals the whole lair map. While it lives a **storm**
  rages (lightning near the hero every 6 to 13 s, thunder) and it wears a **ki-like particle aura** in its theme's
  colour, a rim glow and a coloured light. Its death drops its **hoard** (2 rolls at Epic 70 / Legendary 30, top
  quality, plus 16 standard kills of gold: 1,037 gold at level 50). It is not leashed to its arena: it follows a
  player it noticed.
- 14 unique "tall" bosses (the Unspeakable, Ereshkigal, Asmodeus, the Serpents of Hell...) exist only as Abyss boss
  floors' bosses; their sprite overflows into the cell above. The two mightiest get ×1.5 health and ×1.3 damage on top
  and a full-screen backdrop.

### 1.11 What the player sees about a monster

- **World tooltip** (hover; `EntityTooltips._enemy`): name; header line "ELITE · HUNTING YOU · 3 CELLS · SUMMONED";
  level badge; champion/boss line and power lines; HP bar "34/40"; "Far beyond you." when Lv ??; a **threat line**
  ("Can hit you for 5 next turn (Claw)." in danger red, or "Hasn't noticed you.", "Has lost track of you.", "Can't
  reach you next turn."); one line per attack with damage **predicted against the hero** and cooldown ("Frostbolt:
  range 6 · 6 Cold · ready in 1"); born passives ("Thorny: 2 back to melee"); resistances; condition chips; footer
  hints ("CLICK: ATTACK (1 TURN)", "RIGHT-CLICK: MORE", "V: DETAILS", "ITS HOARD DROPS WHEN IT DIES").
- **Awareness words**: "Hunting you" (danger), "Searching" (warning: noticed, not perceived now), "Unaware" (muted).
- **Inspect window** (V, left-docked, live; `scripts/ui/windows/inspect_window.gd`): portrait, level/rank, "Its level:
  +x% to your hits, +y% to its own", Powers, Attacks, Passives, Resists, Conditions, Behaviour (sentence + "Sees you
  from 12 cells."), Reward ("18 XP · 10 Gold", hoard), Bestiary count, Lore (description + lore line).
- **Danger preview** (`RunQueries.threat_cells`, `incoming_if_wait`): the cells every visible aware monster could hit
  next round with the damage, and the total damage the player takes if it waits.

### 1.12 Dispositions: does DD have passive, fleeing or neutral creatures?

**No.** Every DD creature is hostile on sight. Factions are `PLAYER`, `MONSTER`, `NEUTRAL` (G16), but `NEUTRAL` means
props (chests, doors, piles, decorations, hazards): the player cannot attack a neutral entity (`HostilePredicate`,
bump/click only attack hostiles) and no NEUTRAL entity has a brain. Fleeing exists only as a tactic: the Skirmisher
steps away when adjacent (`flee_step`), guild members step away at low HP (`CompanionBrain.step_away_from`, a dropped
feature), and `TeleportEffect` ("Blink away") moves a caster to the farthest free cell from its nearest foe. No
monster is passive, retaliates only, flees when hit, or flees on approach; there is no leash or home. Section 5.4 gives
the smallest change that adds BE's four dispositions.

---

## 2. Data & numbers

### 2.1 Perception and AI constants

| Constant | Value | Where |
|---|---|---|
| `aggro_range` (sight radius) | 12 default; data: 8 (Oklob), 9 (Crawling Corpse), 10 (rat, adder), 11 (ghoul), 13 (cyclops), 14 (mages, imp, priest, fire drake), 15 (cacodemon, necromancer), 16 (lich, ice dragon); 518 of 533 kinds use 12 | `scripts/core/defs/entity_template.gd`, `data/entities/enemy_*.tres` |
| `hearing_radius` | 2 (Chebyshev, through walls) | `scripts/core/defs/game_rules.gd` |
| `forget_turns` | 10 decisions without perceiving | `game_rules.gd` |
| `fov_radius` (player's view) | 8 | `game_rules.gd` |
| `PURSUIT_FACTOR` | 1.5 × aggro_range from last known cell | `scripts/core/ai/enemy_brain.gd` |
| `CHASE_MAX_EXPLORED` | 512 A* expansions for the entity-blocked chase | `enemy_brain.gd` |
| `Pathfinder.MAX_EXPLORED` | 4096 (fallback search, click-to-travel) | `scripts/core/util/pathfinder.gd` |
| `Pathfinder.DIAGONAL_COST` | 1.41421356, octile heuristic, ties = earliest inserted | `pathfinder.gd` |
| `ALERT_COLOR` "!" / "?" | `#F0943C`, tag `&"alert"` (FloatAlert style) | `enemy_brain.gd` |
| `LurkerBehavior.reveal_range` | 2 | `scripts/core/ai/behaviors/lurker_behavior.gd` |
| `BerserkerBehavior.rage_below` | 0.5 (inclusive) | `berserker_behavior.gd` |
| `BossBehavior.max_summons` | 4 | `boss_behavior.gd`, `data/behaviors/behavior_boss.tres` |
| `area_percent` (area spells) | 70 % of damage per target (shipped) | `data/config/combat_rules.tres` |

### 2.2 Decision tables (first matching rule wins)

"melee" = `can_melee()`; "ranged" = `pick_ready_ranged_skill()` non-null, cast at the player; "hold" =
`hold_or_reposition()`; "in aggro" = `in_aggro()`.

| Behaviour (file) | Exports (default) | Rules in order |
|---|---|---|
| `EnemyBehavior` (base, `enemy_behavior.gd`) | `acts_each_turn` (true) | wait. Virtual `lurks()` false. Static `range_of(skill)` = step-0 max range |
| Chaser (`chaser_behavior.gd`) | - | 1 melee → basic attack; 2 in aggro → chase step; 3 wait |
| RangedCaster | - | 1 not in aggro → wait; 2 melee → basic; 3 ranged → cast; 4 hold |
| Skirmisher | - | 1 not in aggro → wait; 2 adjacent → flee step if one gets farther; 3 ranged → cast; 4 melee → basic (cornered); 5 hold |
| Wanderer | - | 1 melee → basic; 2 wander (ignores aggro) |
| Sentry | - | 1 not in aggro → wait; 2 melee → basic; 3 ranged → cast; 4 wait (never moves itself; pushes still move it) |
| Summoner | `summon_skill` | 1 not in aggro → wait; 2 summon ready + validates + free neighbour → summon; 3 ranged; 4 melee; 5 hold |
| Healer | `heal_skill` | 1 not in aggro → wait; 2 heal ready and `lowest_health_ally(range)` exists and validates → heal it (even when adjacent to the player); 3 ranged; 4 melee; 5 hold |
| Teleporter | `blink_skill` | 1 not in aggro → wait; 2 melee; 3 distance > 1, perceives the player this round, a free cell beside the player, blink validates → blink; 4 ranged; 5 chase |
| Berserker | `rage_skill`, `rage_below` 0.5 | 1 noticed, HP fraction ≤ 0.5, rage not already maxed, validates → rage; 2 melee; 3 in aggro → chase; 4 wait |
| Supporter | `buff_skill`, `fallback` | 1 not in aggro → wait; 2 buff ready and `nearest_ally_lacking(condition, range)` validates → buff it; 3 fallback's decision (Chaser or RangedCaster); without one: melee else chase |
| Lurker | `reveal_range` 2 | 1 lurking: a party member within 2 → reveal (notice, "!") and continue, else wait; 2 melee; 3 in aggro → chase; 4 wait. `lurks()` true |
| Boss (`boss_behavior.gd`) | `max_summons` 4 | 1 not in aggro → wait; 2 a ready self-buff (SELF skill whose every effect is a condition on the caster) not maxed, validates → cast; 3 fewer than 4 own summons alive and a ready summon (SELF skill with SpawnMinionEffect) with a free neighbour → summon; 4 ranged → cast; 5 not adjacent, perceives the player, free cell beside the player, ready blink (BlinkEffect) → blink; 6 melee; 7 hold |

Brain primitives (`scripts/core/ai/enemy_brain.gd`, 839 lines):

| Primitive | Exact rule |
|---|---|
| `perceives(cell)` | Chebyshev ≤ hearing_radius → true; else Chebyshev ≤ aggro_range and `LineOfSight.visible` |
| `update_perception()` | `refresh()`; lurking or dormant → stop; perceived → `last_seen`, `turns_unseen = 0`, notice once with "!"; not perceived and noticed → `turns_unseen += 1`, at forget_turns forget with "?" |
| `alert_to(cell)` | called by DamageService for every surviving hit by the player: ends lurking, `last_seen = cell`, notice with "!" if not yet |
| `notice_silently(cell)` | notice without popup/log (bout start, stealth summons) |
| `chase_step()` | Wait unless noticed, walking, not on `last_seen`; A* with other blockers (goal may be occupied, 512 max), else entity-ignoring A* (4096), step only onto a free cell |
| `flee_step()` | the first `ALL8` neighbour it can step to with the strictly greatest Chebyshev distance to the player, greater than now; null if none (cornered). Unaware monsters avoid trap cells |
| `wander()` | free steppable neighbours in `ALL8` order; pick index `(wander_step + spawn_seq) % count`; counter +1; Wait when boxed in |
| `pick_ready_ranged_skill()` | see 1.3; needs `perceived` this round |
| `hold_or_reposition()` | Wait if perceived, not adjacent and an affordable ranged attack reaches; else `chase_step()` |
| `lowest_health_ally(r)` | same faction, combatant, not itself, HP fraction < 1, within r; lowest fraction; ties registry order |
| `nearest_ally_lacking(cond, r)` | same faction, within r, no stack of cond; nearest; ties registry order |
| `has_free_neighbour(cell)` | any `ALL8` neighbour free for standing |
| `self_buffs_maxed(skill)` | every effect is a caster condition already at `max(1, max_stacks)` |
| `is_dormant()` | `entity.boss != null and not entity.seen and not bout` |
| `choose_target()` | solo: the player. (Party: taunter, else nearest perceived member by path length; dropped) |

### 2.3 Behaviour data files (`data/behaviors/`, 49 files)

| Script | Files | Configured skill |
|---|---|---|
| chaser, ranged_caster, skirmisher, wanderer, sentry, lurker, teleporter, berserker, boss | 1 each | teleporter `skill.e.blink`; berserker `skill.e.enrage` (cooldown 98, Enraged +4 Attack, never decays) |
| healer | 3 | `skill.e.healally` (Mend Ally: 8 HP, range 5, cooldown 2), `skill.e.greater_mend` (12 HP), `skill.e.divine_heal` |
| summoner | 29 | `skill.e.summon` (Raise Dead: 1 Crawling Corpse, cooldown 4) + 28 variants (summon ants, bees, drakes, golem, hell beast, ice beast, shadows, snakes, spores, undead, wraiths, demon, greater demon, ugly thing, ufetubus, eyeballs, ball lightning, call imp/lemure/drowned/air/earth/fire/water elemental, conjure battlesphere, demonic horde, forge servitor, raise skeletons) |
| supporter | 8 | battle_cry (+ `_caster`), rally (+ `_caster`, Might ×3), haste_other (Enraged), stone_skin (Stoneskin ×4), bless_caster (Regenerating), ward_caster (Shield ×3); fallback Chaser, or RangedCaster for `_caster` files |

Roles in `tools/content/tables/enemies.tsv` map to behaviours (`tools/content/tables_enemies.gd`): brute → Chaser;
skirmisher and archer → Skirmisher; caster → RangedCaster; wanderer, sentry, lurker → their files; summoner, healer,
supporter, blinker (Teleporter), berserker → a file naming the kind's skill, shared by every kind with that skill.

### 2.4 `EntityTemplate` (`scripts/core/defs/entity_template.gd`, 87 lines): one recipe for every entity

| Field | Type / default | Meaning for monsters |
|---|---|---|
| `kind` | EntityKindDef | presentation, corpse rule, family, tier |
| `texture` | Texture2D | world sprite (32×32 DCSS in DD) |
| `faction` | MONSTER | PLAYER / MONSTER / NEUTRAL |
| `blocks_movement` / `blocks_sight` / `can_move` / `pushable` | true / false / true / true | flags (`still` → can_move false: 13 kinds; `sight` → blocks sight: Cyclops, Ice Dragon) |
| `stat_block` | StatBlockDef | Max Health, Max Mana 0, Attack 0, optional Armour, Evasion, resistances |
| `basic_skill` | SkillDef | bump/melee attack |
| `innate_skills` | Array[SkillDef] | other skills, **in the AI's preference order** |
| `behavior` | EnemyBehavior | AI; null = never acts |
| `aggro_range` | 12 | sight radius |
| `initiative` | 0 | within-round order |
| `xp_reward` | int | base XP; also sets tier |
| `drop_item` / `drop_count` | Gold / n | the only kill drop (count replaced by the level's gold) |
| `loot_pool` / `loot_rolls` / `loot_weights` | chests | rolled at spawn for any template with a pool (no monster has one) |
| `interact` / `interact_xp` | chests, doors | - |
| `threat` | int | display only, unused since levels |
| `passives` | Array[PassiveDef] | born passives (regen, thorns, vampiric, venom, guard, resist, damage factor) |
| `level_min` / `level_max` | 0 | the kind's level range (5 wide) |
| `rank` | STANDARD | Enums.Rank |
| `tall_top` / `tall_bottom` | null | two 32×32 halves for tall bosses |
| `boss_only` / `backdrop` | false / "" | Abyss unique bosses only |

`EntityKindDef` (`scripts/core/defs/entity_kind_def.gd`): `kind_tag` (&"enemy"/&"prop"/&"player"), `portrait`,
`leaves_corpse`, `lore`, `family` (a row of `families.tsv`), `tier` 1 to 6 by XP (`TIER_FLOORS` [4, 10, 17, 29, 51,
81], top 150). `BodyDef` (`body_def.gd`, `data/bodies/` 10 files) is the **player's** paperdoll body plus race, not a
monster size: DD has no monster body-size concept (every entity occupies one cell, TM2).

### 2.5 Content counts and tiers

- **533 enemy templates**: 24 hand-made "port" kinds + 509 generated from `tools/content/tables/enemies.tsv` (each row
  writes `data/entities/enemy_<id>.tres`, `kind_<id>.tres`, `data/stats/statblock_<id>.tres`; "edit the table, not
  this file"). 30 families (`families.tsv`: vermin, hounds, snakes, spiders, beasts, goblinoids, orcs, humans, elves,
  giants, trolls, nagas, merfolk, salamanders, tengu, centaurs, minotaurs, spriggans, formicids, fey, undead, fungi,
  constructs, demons, demonspawn, dragons, holy, eyes, aberrations, aquatic), each with the biome words it lives in.
- By tier (kinds): T1 58, T2 112, T3 115, T4 113, T5 84, T6 51. By rank: Minion 22, Standard 416, Strong 40, Elite 55
  (41 elites + 14 Abyss bosses). Roles in the TSV: brute 253, caster 114, summoner 32, wanderer 27, skirmisher 18,
  sentry 12, archer 12, supporter 11, blinker 9, lurker 8, berserker 8, healer 5.
- 182 enemy skills `skill.e.*` in `spells.tsv` (32 summons); 324 passive files (`data/passives/`); 91 named champion
  forms (`named.tsv`: humans 25, demons 13, dragons 11, giants 7, goblinoids 5, undead 4, orcs 4...).

Tier bands (CU4; now only the kind's *shape* and level placement):

| Tier | XP | Max Health | Basic hit | Spell/ranged hit | Level range (LV3) |
|---|---|---|---|---|---|
| T1 | 4–9 | 6–18 | 3–5 | 4–5 | 1–6 |
| T2 | 10–16 | 12–30 | 4–6 | 5–7 | 4–12 |
| T3 | 17–28 | 14–50 | 6–10 | 6–9 | 10–22 |
| T4 | 29–50 | 38–60 | 7–11 | 7–10 | 20–32 |
| T5 | 51–80 | 55–90 | 8–12 | 9–12 | 30–44 |
| T6 | 81–150 | 90–160 | 11–16 | 12–16 | 42–58 |

Tier averages used as divisors (`data/levels/levels_rules.tres`): `tier_health` 9.71, 18.86, 31.9, 45.75, 71.31,
130.54; `tier_hit` 3.53, 4.73, 7.18, 8.35, 10.19, 13.57.

### 2.6 The 24 port kinds (the original bestiary; `data/entities/enemy_<id>.tres`)

| Id | Name | Behaviour | Aggro | Block HP | Basic | Innate skills | XP | Levels | Rank |
|---|---|---|---|---|---|---|---|---|---|
| rat2 | Giant Rat | Chaser | 10 | 10 | Bite 3 | - | 5 | 1–5 | Minion |
| adder | Adder | Chaser | 10 | 9 | Venom Sting 3 + Poison | - | 7 | 2–6 | Std |
| goblin | Goblin | Chaser | 12 | 14 | Claw 5 | - | 8 | 2–6 | Std |
| gnoll | Gnoll | Chaser | 12 | 18 | Gore 6 | - | 11 | 5–9 | Std |
| corpse | Crawling Corpse | Chaser | 9 | 16 | Claw 5 | - | 9 | 2–6 | Std |
| ghoul | Ghoul | Chaser | 11 | 22 | Sickening Rend 5 + Weakened | - | 14 | 7–11 | Std |
| ogre2 | Ogre | Chaser | 12 | 36 | Slam 9 | - | 18 | 11–15 | Strong |
| cyclops | Cyclops | Chaser | 13 | 48 | Crushing Blow 10 | - (blocks sight) | 26 | 17–21 | Strong |
| kobold | Kobold Slinger | Skirmisher | 12 | 12 | Claw | Rock Throw 5, r5 | 9 | 2–6 | Std |
| wraith | Freezing Wraith | Skirmisher | 12 | 20 | Chill Touch 4 cold | Frostbolt 6, r6 | 16 | 8–12 | Std |
| bat | Giant Bat | Wanderer | 12 | 7 | Bite | - | 5 | 1–5 | Minion |
| mushroom | Wandering Mushroom | Wanderer | 12 | 24 | Claw | - | 12 | 5–9 | Std |
| ooze | Brown Ooze | Wanderer | 12 | 28 | Acid Touch 4 + Poison | - | 13 | 6–10 | Std |
| oklob | Oklob Plant | Sentry | 8 | 30 | Acid Touch | Acid Spit 6, r5 | 15 | 7–11 | Std |
| mage2 | Deep Elf Mage | RangedCaster | 14 | 12 | Claw | Frostbolt | 14 | 7–11 | Std |
| conjurer | Deep Elf Conjurer | RangedCaster | 14 | 14 | Claw | Fire Breath 8 (3×3) | 20 | 12–16 | Std |
| lich | Lich | RangedCaster | 16 | 58 | Claw | Shadow Bolt 7 r7, Dark Blast 9 (3×3) | 60 | 36–40 | Elite |
| firedrake | Fire Drake | RangedCaster | 14 | 40 | Claw | Fire Breath | 28 | 18–22 | Strong |
| icedragon | Ice Dragon | RangedCaster | 16 | 72 | Slam | Frost Breath 9 (3×3) | 70 | 40–44 | Elite |
| cacodemon | Cacodemon | RangedCaster | 15 | 52 | Claw | Shadow Bolt | 40 | 24–28 | Std |
| necro | Necromancer | Summoner | 15 | 38 | Claw | Raise Dead, Shadow Bolt | 50 | 28–32 | Std |
| priest | Deep Elf Priest | Healer | 14 | 16 | Claw | Mend Ally, Frostbolt | 24 | 15–19 | Std |
| imp | Imp | Teleporter | 14 | 14 | Claw | Blink (r10, no LOS) | 16 | 8–12 | Std |
| trollzerk | Troll Berserker | Berserker | 12 | 40 | Slam | Enrage | 32 | 21–25 | Strong |

(Block HP and base damages are the kind's *shape*; actual numbers come from the level budget, 2.7.)

### 2.7 Level scaling, ranks, rewards (`scripts/core/levels/`)

Formulas (`levels.gd`, `monster_levels.gd`, `reference_hero.gd`, data `data/levels/levels_rules.tres`):

```
Reference hero at level L (points = 2·L; Str = 5 + L; Vit = 5 + 2L/3):
  ref_hit(L) = (8 + 4 + (2 + L)·1.05) · (1 + 0.04·Str)
  ref_hp(L)  = 30 + Str·1 + Vit·3 + (22 + 4.4·L)·1.05
k(L) = linear (1, 0.8) → (10, 3.0), flat after      t(L) = linear (1, 15) → (20, 13), flat after
standard_health(L) = ref_hit(L) · k(L)              standard_hit(L) = ref_hp(L) / t(L)
Max Health   = round(standard_health(L) · rank_health[rank] · shape),  shape = kind block HP / tier_health[tier]
damage factor = standard_hit(L) · rank_damage[rank] / tier_hit[tier]   (a DamageFactorPassive on every skill hit)
kill XP   = round(6 · 1.06^(L−1) · rank_reward[rank]); ×(1 − 0.20·(below − 5)) when the monster is more than 5
            levels below the party's highest; 0 when 10+ below
kill gold = round(7.5 · 1.045^(L−1) · rank_reward[rank])
level gap on any hit: 0 within 3 levels; else 10 % per level beyond 3, capped at 40 % (minus vs a higher victim,
            plus vs a lower one)
```

| Rank (`Enums.Rank`) | Health ×(`rank_health`) | Damage ×(`rank_damage`, tuned) | XP and gold ×(`rank_reward`) | Shown |
|---|---|---|---|---|
| MINION (0) | 0.4 | 0.7 | 0.3 | never |
| STANDARD (1) | 1 | 1 | 1 | never |
| STRONG (2) | 2 | 1.2 | 2 | "Strong" |
| ELITE (3) | 6 | 3.0 | 5 | "Elite" |
| BOSS (4) | 15 | 3.2 | 20 | "Boss" |

Standard monster by level (computed from the formulas above with the shipped data; matches DECISIONS LV2 "as tuned"
within rounding: LV2 quotes 14 HP at level 1, 117 at 10, 210 at 20, 327 at 30, 639 at 50):

| Level | Ref hero hit | Ref hero HP | Standard HP | Standard hit | Kill XP | Kill gold |
|---|---|---|---|---|---|---|
| 1 | 18.8 | 80.7 | 15 | 5.4 | 6 | 8 |
| 5 | 27.1 | 111.2 | 48 | 7.6 | 8 | 9 |
| 10 | 39.4 | 149.3 | 118 | 10.6 | 10 | 11 |
| 15 | 53.7 | 187.4 | 161 | 13.9 | 14 | 14 |
| 20 | 70.2 | 225.5 | 211 | 17.3 | 18 | 17 |
| 30 | 109.4 | 301.7 | 328 | 23.2 | 33 | 27 |
| 50 | 213.1 | 454.1 | 639 | 34.9 | 104 | 65 |

Placement: a spawn takes one level drawn in the overlap of its kind's range and the floor's band (daily ladder bands
(1,5), (7,11), (17,21), (26,30), (29,33), (37,41), (40,44), (42,46), (45,48) in `data/config/dungeon_basicruins.tres`);
a summon takes its summoner's level and the Minion rank. Rank shares of a floor's picks by band top
(`strong_share` 0 % to 5, 8 % at 11, 25 % at 21, 22 % at 30, 15 % at 41, 12 % from 46; `elite_share` 0 % to 11, 3 % at
21, 6 % at 30, 8 % at 33, 10 % at 41, 12 % from 46). A floor holds 8 to 16 enemies on a 40 × 40 map (`min 4, max 8 ×
spawn_scale 2`).

### 2.8 Champions (`scripts/core/champions/`, `data/champions/`)

`ChampionRules` (`champion_rules.gd`, data `champions_rules.tres`):

| Field | Value |
|---|---|
| `chance` (per floor) | 0.33 |
| `room_sizes` | 5×5, 5×4, 4×5, 4×4, 4×3, 3×4, 3×3 (first with a site) |
| `hp_percent` / `damage_percent` / `xp_percent` | 200 / 125 / 300 |
| `powers_by_floor` | [1, 1, 2, 2, 2, 3] (last repeats) |
| `power_floor_cap` | 4 (power amounts stop growing at floor index 4) |
| level | floor band top + `LevelRules.champion_offset` 12 |
| `reward_weights` (hoard item rarity, Common→Legendary) | 0, 0, 70, 25, 5 |
| hoard gold | `round(7.5 · 1.045^(L−1) · 8)` (`hoard_gold_kills` 8): 121 at level 17 |
| `named` | 91 `ChampionNameDef` forms, drawn among the champion's family's |

Powers (`ChampionPowerDef`: weight 1.0 each, never the same twice):

| Power | Grants | Amount | Line |
|---|---|---|---|
| Vampiric | `passive.vampiric` | 3 + 1/floor (max 7) | "heals %d HP with each hit that draws blood." |
| Thorny | `passive.thorns` | 2 + 1/floor (max 6) | "hurts an attacker beside it %d for each hit that draws blood." |
| Mighty | `DamageFactorPassive` 150 % | - | "its hits deal half as much again." |
| Stoneskin | `cond.stoneskin` ×1 (flat −2 per hit, never decays) | - | "every hit it takes is 2 lower." |
| Venomous | `OnHitConditionPassive` (Poisoned) | - | "each hit that draws blood poisons: 2 damage a turn." |
| Frenzied | `FrenzyPassive` (once at ≤ 50 % HP: Enraged, +4 Attack, permanent) | - | "at half health it flies into a frenzy: +4 Attack." |

Grant tokens: champion factor −14000, powers −14001…; level factor −15000; boss powers −16000, −16001…; the
mightiest bosses' "Dread" factor `MIGHT_TOKEN` −16001; template passives −13000 (so each source is revoked exactly).
Quirk: a mighty boss wearing two powers grants its second power under −16001 too (`bosses.gd`); harmless in DD because
boss passives are only cleared at death, but a port should space the tokens.

### 2.9 Bosses (`scripts/core/levels/`, `data/levels/`)

`BossRules` (`boss_rules.gd`, data `levels_bosses.tres`):

| Field | Value |
|---|---|
| `level` | 50 (floor 9) |
| `powers` / `powers_above_level` | 2 champion powers, worn only when hero level > 50 |
| `skills` (kit, draw order) | Cataclysm, Hellfire, Dark Ascension, Summon Shadow Creatures (replaced by the theme's summon), Blink |
| `skill_counts` (level → kit skills) | 1 → 1, 40 → 2, 50 → 3, 70 → 4, 90 → 5 |
| `behavior` | `behavior_boss.tres` (BossBehavior, max 4 summons) |
| `hoard_rolls` / `hoard_weights` / `hoard_quality` | 2 / Epic 70, Legendary 30 / 5 (Mythic) |
| `hoard_gold_kills` | 16 (1,037 gold at level 50) |
| `kinds` | 37 elites: Lich; 7 hydras; 16 dragons; Stone/Fire/Frost Giants, Juggernaut, Titan; Dread and Ancient Lich; Hellbinder, Shadow Fiend, Fiend, Ice Fiend, Balrug, Pit Fiend |
| `abyss_kinds` / `abyss_from` | 14 tall uniques from Abyss floors 9, 9, 14×4, 19, 19, 24, 24, 29, 29, 39, 39 |
| `mighty_kinds` | Ereshkigal, the Unspeakable: Max Health ×1.5, damage ×1.3 ("Dread" passive) |

Kit skills (`data/skills/`; cooldown C = usable every C + 1 rounds):

| Skill | Aim | Area | Effect | Cooldown |
|---|---|---|---|---|
| Cataclysm `skill.e.cataclysm` | cell, range 6, LOS | radius 2 (5×5) | 12 fire | 4 |
| Hellfire `skill.e.hellfire_ground` | cell, range 6, LOS | radius 1 (3×3) | burning ground: 8 fire × caster factors per turn start, 4 rounds | 5 |
| Dark Ascension `skill.e.dark_ascension` | self | - | Might ×6 (+1 Attack per stack on basic hits, fades 1 a turn) | 8 |
| Summon Shadow Creatures `skill.e.summon_shadows` | self | - | 2 Shadow Imps | 6 |
| Blink `skill.e.blink` | entity, range 10, no LOS | - | lands on the free neighbour of the target nearest the caster | 2 |

Themes (`BossTheme`, `data/levels/boss_theme_*.tres`, 12 files; kind list first, then family, else the first theme):

| Theme | Lair biome | Aura colour | Kit summon (cooldown) | Bosses |
|---|---|---|---|---|
| Pandemonium | pandemonium | (1.0, 0.32, 0.26) crimson | Summon Demon | demons (fallback) |
| Gehenna | gehenna | (1.0, 0.42, 0.16) | Summon Hell Beast | Unspeakable, Asmodeus, Cerebov, Balrug, Fiend, Serpent of Gehenna |
| Cocytus | cocytus | (0.55, 0.85, 1.0) ice | Summon Ice Beast | Ice Fiend, Frost Giant, Serpent of Cocytus |
| Dis | dis | (1.0, 0.62, 0.36) | Demonic Horde (iron imps) | Dispater, Iron Dragon, Serpent of Dis |
| Tartarus | tartarus | (0.66, 0.46, 1.0) violet | Summon Shadow Creatures | Shadow Fiend, Shadow Dragon, Hellbinder, Gloorx Vloq, Serpent of Tartarus |
| The Starless Halls | zot | (0.74, 0.58, 1.0) | Summon Wraiths (1 shadow wraith, 6) | Ereshkigal |
| The Hydra's Fen | swamp | (0.58, 0.95, 0.34) | Summon Snakes | hydras |
| The Dragon's Hoard | volcano | (1.0, 0.58, 0.22) ember | Summon Drakes (2 forest drakes, 7) | dragons |
| The Crypt | crypt | (0.56, 1.0, 0.72) | Raise Skeletons (2 skeletal warriors, 6) | undead |
| The Deep Halls | depths | (1.0, 0.8, 0.42) | Summon Golem | giants |
| The Temple | temple | (1.0, 0.92, 0.55) | Call Angels (1 angel, 7) | holy |
| The Slime Pits | slime | (0.66, 1.0, 0.32) | Summon Spores | fungi, Royal Jelly |

A kind that already summons (Ancient Lich, Golden Dragon, Ereshkigal, the Unspeakable...) draws no kit summon.

Lair (`boss_lair.gd`): 19 × 24 map; arena interior `Rect2i(1, 1, 17, 13)`; safe room `Rect2i(11, 19, 5, 4)`; gate
(9, 14); corridor (9,15) (9,16) (9,17) (10,17) (11,17) (12,17) (13,17) (13,18); boss on the arena centre; first
sight reveals every floor cell and bordering wall.

Damaging ground (`hazard.gd`, `hazards.gd`, `skills/effects/hazard_effect.gd`): a non-blocking NEUTRAL prop per cell
with `rounds_left`, `damage` (× caster's damage factors at cast time), `element`, `source_id`, caster `faction`; burns
only entities hostile to the caster when they start a turn on it (as damage over time from the caster: level gap
applies, no crit); a re-cast cell takes the newer rounds and damage; every hazard loses a round at round end.

### 2.10 Enemy skill building blocks (effects available to monster abilities)

`scripts/core/skills/effects/`: DealDamage (element, drain), ApplyCondition (on target or caster), Blink, Teleport
(self away / target away, radius 6), Push, Pull (toward caster), SpawnMinion (count 1–8), Hazard (damaging ground),
Heal, Cleanse, ExplodeCorpse, ConsumeCorpseHeal, SwapPositions, Lunge and ProjectileTravel (visual), RevealFloor,
RestoreMana, HealthToMana. Area shapes (`skills/aoe/`): single cell, radius, cone, line. Examples in data: Flame
Breath (cone 3, 9 fire + Burn, cooldown 3), Glaciate (cone 3, 13 cold + Slowed), Torment (13 shadow, drains half),
Throw Net (Slowed ×2), Blink Other (teleports the player 6 away), Doom (Vulnerable ×4 + Weakened ×2), Summon Vermin
(2 Giant Rats, cooldown 5, **unused by any kind**), Summon Bats, Summon Mushrooms (both unused).

### 2.11 Tall drawings (`scripts/core/entity/tall_look.gd`, 29 lines)

Presentation only: the kind's `tall_top` (32×32) is drawn over the cell above, `tall_bottom` on its own cell; the
monster still occupies one cell for every rule. Only the 14 Abyss unique bosses are tall. Portraits for windows are cut
from the halves by `tools/content/tall_portraits.gd`.

---

## 3. Code map

Sizes are line counts. "Core" files are RefCounted/Resource with no nodes.

| File | Lines | Role | Depends on | Port |
|---|---|---|---|---|
| `scripts/core/ai/enemy_brain.gd` | 839 | perception, memory, alerts, every primitive | Entity, DungeonFloor, LineOfSight, Pathfinder, CastValidator, GameRules, VisualEvent recorder; Stealth, Party, Traps (dropped) | copy, strip stealth/party/traps (~250 lines) |
| `scripts/core/ai/behaviors/*.gd` | 13 to 95 each (~410 total) | 12 shared stateless strategies | EnemyBrain | copy all |
| `data/behaviors/*.tres` | 49 files | configured strategies | skills | copy what BE content uses |
| `scripts/core/turns/turn_system.gd` | 324 | the round, enemy phase (`_resolve_others`), ticks, regen | Scheduler, Stealth, Hazards, Party | adapt (drop party/stealth; add activity bubble) |
| `scripts/core/turns/scheduler.gd` | 70 | stable acting order | Entity | copy |
| `scripts/core/util/pathfinder.gd` | 335 | deterministic A* (heap, 4096 cap, pocket check) | DungeonFloor | copy; bound searches for a big map |
| `scripts/core/util/line_of_sight.gd`, `dir8.gd`, `fov.gd` | 62, 50, 175 | symmetric LOS, directions, FOV | DungeonFloor | copy |
| `scripts/core/defs/entity_template.gd` | 87 | the recipe | defs | adapt (drop boss_only/backdrop/threat/loot_weights; add disposition data, drops) |
| `scripts/core/defs/entity_kind_def.gd` | 38 | kind, family, tier | - | copy |
| `scripts/core/entity/entity.gd` | 278 | the runtime entity | components | adapt (drop companion, member, pet, encounter, champion room, trap fields) |
| `scripts/core/entity/entity_registry.gd` | 136 | ids, registration order | - | copy |
| `scripts/core/entity/item_piles.gd` | 319 | drop landing/merge rule | DungeonFloor, factory | copy (monster drops) |
| `scripts/core/entity/tall_look.gd` | 29 | oversized sprite halves | template | adapt (128-px art) |
| `scripts/core/dungeon/entity_factory.gd` | 158 | build components, level, register, schedule, SPAWN | MonsterLevels, registry, scheduler | copy |
| `scripts/core/dungeon/spawner.gd` | 518 | floor population, loot roll at spawn, level draws | floors, bands, streams | adapt heavily (open-map spawner) |
| `scripts/core/levels/monster_levels.gd` | 209 | level/rank application, kill XP and gold | Levels, LevelRules | copy or simplify |
| `scripts/core/levels/levels.gd`, `level_rules.gd`, `reference_hero.gd` | 145, 172, 125 | budget formulas | GameConfig | copy if BE keeps levels |
| `scripts/core/levels/floor_bands.gd` | 227 | per-floor level bands, rank shares | DungeonRunConfig | adapt to regions/corruption (keep `weighted`) |
| `scripts/core/levels/bosses.gd` | 475 | boss pool, draws, spawn, kit, might, hoard, death, first sight | ChampionRoll, BossRules, Spawner, BossLair | adapt (per-boss defs) |
| `scripts/core/levels/boss_rules.gd`, `boss_room.gd`, `boss_theme.gd`, `boss_lair.gd` | 143, 101, 32, 87 | boss data and record, theme, lair | - | adapt; lair drop |
| `scripts/core/levels/hazard.gd`, `hazards.gd` + `skills/effects/hazard_effect.gd` | 20, 103, 43 | damaging ground | factory, DamageService | copy |
| `scripts/core/champions/champion_power_def.gd`, `champion_name_def.gd`, `champion_rules.gd` | 48, 12, 89 | elite powers, named forms, numbers | passives | copy (as elite affixes) |
| `scripts/core/champions/champions.gd`, `champion_roll.gd`, `champion_room.gd` | 296, 284, 103 | door rooms, roll, open, hoard | floors, doors | adapt `make_champion`/`grant_powers`/`draw_powers`; drop rooms |
| `scripts/core/combat/passives/*.gd` | 41 to 87 each | Vampiric, Thorns, DamageFactor, Frenzy, OnHitCondition, Regen, Guard, Resist, Brand | HookRegistry | copy |
| `scripts/core/combat/death_service.gd` | 206 | death, XP, gold drop, hoards, corpses | feats, codex, party (dropped) | adapt (add drop tables) |
| `scripts/core/combat/damage_service.gd` | 511 | calls `brain.alert_to` on player hits | - | keep the alert hook |
| `scripts/core/skills/effects/spawn_minion_effect.gd`, `blink_effect.gd`, `teleport_effect.gd` | 74, 61, 100 | summons, blink, blink away | factory | copy |
| `scripts/core/run/run_queries.gd` | 1038 | threat preview, perceived entities, describe cell | brains (refresh only) | adapt (threat parts ~300 lines) |
| `scripts/ui/tooltips/entity_tooltips.gd` | 725 | enemy/prop tooltips, awareness, behaviour sentences | RunQueries, DamageService.preview | adapt (drop champion-door, tame, trap, stash parts) |
| `scripts/ui/windows/inspect_window.gd` | 612 | Inspect window | EntityTooltips | adapt |
| `scripts/view/fx/boss_ki.gd`, `boss_storm.gd`, `boss_backdrop.gd` | 186, 201, 135 | boss aura particles, storm, backdrop | BossRoom | adapt (juice) |
| `tools/content/tables/enemies.tsv`, `families.tsv`, `named.tsv`, `spells.tsv` + `tools/content/tables_enemies.gd` (511) | 509 / 30 / 91 / 182 rows | content authoring pipeline TSV → .tres | build_tables | copy the pattern, not the content |
| Tests: `tests/test_ai_brain.gd` (689), `test_ai_behaviors.gd` (261), `test_ai_rounds.gd` (422), `test_levels_bosses.gd` (612), `test_champions_core.gd` (322), `test_bestiary_mechanics.gd` (293) | | rule-by-rule specs | fakes in `tests/fakes/` | use as executable spec |

What a port copies for "monsters that fight like DD": EnemyBrain + behaviours + Scheduler + Pathfinder + LineOfSight +
Dir8 + EntityTemplate/KindDef/Entity/Registry/Factory + passives + the skill effects + DamageService's alert hook +
DeathService + ItemPiles + EntityTooltips' `_enemy` + RunQueries' threat functions.

---

## 4. Coupling to dropped features (and how to cut it)

| Dropped feature | Where it reaches this subsystem | Cut |
|---|---|---|
| Guild party, companions, taunt, Vanish (GU8, GU23) | `EnemyBrain.choose_target` (party, `_taunter` reads `run.game.guild.taunt_condition`, `_path_length`), `perceives_member`/`_is_hidden`, `party_member_within`, `_glimpsed`; `DamageService._alert_victim` (member hits, `party.note_hit`); `DeathService._member_down`, `party.note_kill`; `MonsterLevels.party_level` (members' levels); `scripts/core/party/companion_brain.gd` (1097) | `choose_target()` returns `run.player`; delete taunt/hidden/path helpers; `party_member_within` checks the player only; party level = hero level |
| Stealth (ST3 to ST22) | `EnemyBrain`: `suspicion`, `SUSPICION_TAG`, `SUSPICIOUS_*`, `glimpses`, `is_suspicious`, `_count_glimpse`, `_stealth`, the stealth branch of `perceives_member`; `SpawnMinionEffect._share_awareness`; `RunQueries` `THREAT_SUSPICIOUS`, `sneak_attack_on`, `sight_of`; tooltips' "Suspicious" and "while you sneak"; `TurnSystem` creeping rounds and noise notes | delete the branches (`perceives_member` == `perceives(cell)`). Keep `notice_silently` (useful for pack alerts) |
| Traps (FR7 to FR10; not in BE's list) | `Traps.avoids` in `flee_step` and `wander`; BlinkEffect fires traps; hazards drawn at traps' depth | remove the calls unless BE adds traps |
| Colosseum bouts | `is_dormant` (`run.is_bout()`), `RunSession` bout start `notice_silently`, `Bosses.spawn_bout_boss`, `BossRules.bout_*`, `scripts/core/colosseum/colosseum_board.gd`, `bout_difficulty.gd` (121) | drop |
| The Abyss | `Champions.make_champion` (`AbyssOps.scale`), `Bosses` (`is_abyss`, `abyss_pool`, `abyss_boss_level`, Abyss branch of `wears_powers`), `BossRules.abyss_*`, `FloorBands.abyss_band`/`raise_of`, the 14 tall bosses and backdrops | drop; keep `mighty_kinds`/`apply_might` as a concept |
| Daily seeded dungeons, multiple floors, weekend dailies | `FloorBands` (bands per floor index), `Bosses.daily_boss_floor`/`boss_floor`/`is_boss_floor` (weekend floor 9), `BossLair`, `ChampionRoll` (per floor, `champion:<f>` stream), `ChampionRules.powers_by_floor`/`power_floor_cap`/`amount_per_floor`, `Spawner` (`spawn:<f>`, `loot:<f>`, `props:<f>`, `quality:<f>` streams, weekend extras), golden-floor pins | replace "floor index" with BE's axis (region ring, distance from centre, corruption stage); one set of named streams for the single map |
| Champion rooms | `ChampionRoll.sites`/`place`/`reach_of`, `Champions.open`/`reason`/`near`/`view`/`note_seen`/`result_lines`, `ChampionDoorAction`, `ChampionDoorWindow`, `prop_champion_door`, `InteractKind.CHAMPION_DOOR`, `Entity.champion`, `RunResult.champions` | keep powers, named forms, factors and `grant_powers` as an elite-affix system; drop the room and door |
| Library / bestiary codex | `InspectWindow._bestiary_section`, `DeathService` `codex.note_kill`, `LibraryRules` | drop (optional in-run "monsters met" list) |
| Feats / achievements | `DeathService._note_feats` | drop |
| Pets / taming | `EntityTooltips.tame_text`, Inspect tame line, champions refuse taming, pets excluded from party level | drop |
| Profiles / save meta | `MonsterLevels.hero_level` falls back to `run.profile.level` | read the run's hero only |
| Smith, item qualities | `Bosses.roll_hoard` (`ItemQuality`, `GearRules`), `ChampionRoll` hoard quality, `Spawner.roll_quality` | keep only if the items reader keeps qualities |
| Market | `GameRules.rarity_weights` (MK3) shared by chest rolls | keep the weights (items) |
| Graveyard, marriage, smith props, achievements | no direct reference in the AI | - |

Building blocks inside dropped features worth keeping: `CompanionBrain.step_away_from` (multi-threat flee with a
"haven" tie-break, `scripts/core/party/companion_brain.gd` lines 393-417) and `GuildConfig.leash` (6 cells: the only
leash rule in DD) for BE's fleeing creatures and monster leashing; stealth's **noise** model (walking 2 cells, opening
a chest 3, an attack 4, heard through walls) as a pack/aggro propagation rule; champion powers and named forms as
elite variants; the boss's dormancy, entrance, banner, storm and aura as BE boss presentation; the champion door's
"spawn on trigger, then alert" (`Champions.open`) as the pattern for "the boss spawns once its structures fall".

---

## 5. Recommendations for Boss Extermination

### 5.1 Reuse as-is

- **The brain/behaviour split.** Shared stateless `EnemyBehavior` resources over per-entity `EnemyBrain` state; a new
  creature type is a new resource, not a brain edit. All 12 behaviours fit BE's monster list (melee, ranged, debuffs,
  AoE, summons, teleport, heal, buff, ambush).
- **Perception G26** (sight + LOS, hearing 2, memory of the last known cell, forget after 10, alert on being hurt)
  and its **"!" / "?" popups**: readable, fair, already juicy.
- **G27 fixes**: chase fallback through queues, casters holding range, skirmishers biting when cornered, summons and
  blinks never wasted.
- **Pathfinder, LineOfSight, Dir8, Scheduler** (deterministic, tested).
- **Factions G16** (monster AoE never hits monsters; healers heal their own).
- **Summon rules G28** (no rewards, act next round, minion rank, refused without room) and BossBehavior's cap of 4.
- **Passives** (Vampiric, Thorny, Mighty/DamageFactor, Stoneskin, Venomous, Frenzied, Regen, Guard, Resist) and the
  **skill effects** (blink, teleport, push/pull, hazards, summons, conditions).
- **Enemy tooltip + Inspect** content and the **threat preview** (damage predicted against the hero): BE's "enemy
  tooltips" requirement is fully covered by `EntityTooltips._enemy` and `InspectWindow._enemy_sections`.
- **Boss presentation**: dormant-until-seen, first-sight entrance + banner + map reveal, ki aura in a theme colour,
  storm while alive, hoard line on death.
- **The TSV → .tres content pipeline** (`tools/content/tables_enemies.gd`): one row per creature writes template +
  kind + stat block; roles pick behaviours. BE's ~30 creatures and 4 bosses fit in one table.

### 5.2 Adapt

1. **Dispositions** (BE's four creature types): see 5.4 for the exact minimal change.
2. **Roaming and home**: replace the jittering `wander()` rotation with goal-based roaming: a `home` cell (spawn
   cell), a `roam_radius`, a goal drawn from a seeded per-entity stream (or a hash of seed, id and counter), a short
   bounded A* walk, an idle pause. Hostile hunters roam while idle instead of standing still (a `RoamIdle` wrapper:
   in aggro → inner behaviour, else roam).
3. **Leash / give-up**: DD has none, and with equal speeds the player can never outrun a pursuer in open ground. Add
   `leash_radius` from `home` (WoW-style evade: past it the creature forgets, walks home and optionally regains HP) or
   a `max_chase_turns`. The companion leash (6 cells) and `PURSUIT_FACTOR` (1.5 × aggro) are the only DD precedents.
4. **Perception radii for 128-px cells**: with 128-px cells a 1920-px screen shows about 15 × 8 cells, so DD's aggro
   12 (and FOV 8) means hunters start off-screen. Suggested: hunt radius 5 to 7, hearing 2, FOV ≈ visible half-width.
   Trees/rocks should set `blocks_sight` so cover matters.
5. **Activity bubble**: DD runs every scheduled monster every round and scans the whole registry for healer/supporter
   targets, boss summon counts and hazards. On one large map: only creatures within `active_radius` (≈ 20 to 30
   cells) of the player decide; the rest sleep or tick slowly (the `is_dormant()` gate is the precedent). Replace
   registry scans with an occupancy/chunk lookup. Bound every A* by a window around the mover.
6. **Fleeing primitive**: DD's `flee_step` is greedy single-threat Chebyshev and returns null at the first obstacle.
   For flee creatures use `CompanionBrain.step_away_from` (all perceived threats, haven tie-break) plus an
   equal-distance sidestep, or a Dijkstra "flee map"; `TeleportEffect` (blink away) suits pixies and imps.
7. **Monster drops**: DD monsters drop only gold (CU9). BE needs food-heavy and varied pools: add a `drop_table`
   (entries: item or pool, chance, count range, rarity weights) to `EntityTemplate`, rolled at death through
   `ItemPiles.drop`. Note `Spawner.spawn_on` already rolls `loot_pool` for any template at spawn (stored in
   `Entity.loot`, never dropped for monsters): pre-rolling a drop at spawn lets a tooltip show "carries a sack of
   coins" (BE's Monster_1 goblin).
8. **Scaling axis**: keep ranks (Minion/Standard/Strong/Elite/Boss and their factors) and the level budget only if BE
   wants levels. Map DD's "floor band" to BE's axis: rings by distance from the map centre and/or the corruption stage
   (turns elapsed). `FloorBands.weighted` (rank shares by band top) transfers directly to "how many Strong/Elite per
   region".
9. **Elite variants**: turn champions into **roaming elites**: no room or door; any roaming kind can roll Elite (chance
   by region/corruption), wearing 1 to 3 champion powers, ×2 HP, ×1.25 damage, ×3 XP, a named form when its family has
   one, a guaranteed better drop. Reuse `ChampionRoll.draw_powers`, `Champions.grant_powers`, `ChampionPowerDef`,
   `ChampionNameDef` and the "CHAMPION · VAMPIRIC" tooltip line.
10. **Bosses**: keep `BossBehavior`, `behavior_override`, kit-by-level, themes (aura colour + minion summon), dormancy
    and the presentation; replace the lair with BE's per-boss map rules; add (a) **phases** (HP thresholds that add kit
    skills or swap the behaviour; DD only has the Berserker/Frenzied "rage at 50 %"), (b) a **vulnerability gate**
    (e.g. a condition granting immunity, removed when the last required structure dies), (c) **spawn-on-trigger** (the
    champion door's open → spawn → `alert_to` sequence), (d) a **boss leash** to its region if desired (DD bosses follow
    the player anywhere once noticed).
11. **Behaviour sentence for bosses**: `EntityTooltips.behaviour_text` reads `template.behavior`, not
    `brain.behavior_override`, so a DD boss shows its kind's sentence ("Chaser: ...") although it fights with
    BossBehavior; fix in the port and add per-disposition sentences.
12. **Tall/large art**: DD keeps every creature on one cell and overflows the sprite (TallLook). BE's 128 × 128 boss
    sprites fit one cell; if bosses should look bigger, draw them scaled or as 128 × 256 overflow (same rule), not as
    multi-cell entities (DD has no multi-cell occupancy, targeting or pathing).

### 5.3 Drop

Party targeting and taunt, stealth (suspicion, glimpses, sneak attacks), trap avoidance in AI (unless BE adds traps),
bout logic, Abyss scaling and the 14 Abyss-only tall bosses, floor bands per floor index, champion rooms/doors/window,
bestiary codex hooks, feats, taming, the weekend floor-9 rule, the 19 × 24 lair layout, per-floor seeded streams and
golden pins, the `threat` display field.

### 5.4 Smallest change that supports BE's four dispositions

Keep **every creature in the MONSTER faction** (the player must be able to attack passive animals: NEUTRAL entities
cannot be targeted, G16) and put the disposition in the AI:

1. `EnemyBehavior` gains a virtual `hostile_on_sight() -> bool` (default true), like the existing `lurks()`.
2. `EnemyBrain` gains `var provoked: bool = false`:
   - `alert_to()` (already called by DamageService for every player hit it survives) sets `provoked = true`.
   - `update_perception()`: when it perceives the player but `not provoked and not behavior.hostile_on_sight()`, it
     updates `last_seen`/`turns_unseen` and `perceived` but does **not** set `noticed` and records no "!".
   - Forgetting (10 turns unseen) also clears `provoked` (the creature calms down; optional HP regen on calm).
   - `can_melee()`/`in_aggro()` keep reading `noticed`, so a provoked creature fights with any existing table.
3. Three new stateless behaviours (all `hostile_on_sight() = false`), plus roaming:

| BE disposition | Behaviour | Rules |
|---|---|---|
| Hostile hunter | existing behaviours (Chaser, RangedCaster, ...) wrapped in `RoamIdle` | not in aggro → roam inside leash; in aggro → inner table; past leash → forget and walk home |
| Passive, retaliates | `PassiveBehavior { fight: EnemyBehavior = Chaser }` | provoked → `fight.decide(brain)`; else roam |
| Flees when attacked | `TimidBehavior { cornered_bites: bool = true }` | provoked and perceives the player → flee step (or blink away); cornered → bite if `can_melee`, else wait; not provoked → roam |
| Skittish | `SkittishBehavior { flee_radius: int = 4 }` | perceives the player within `flee_radius` (or provoked) → flee step; cornered → bite/wait; else roam |

4. UI: awareness words per disposition ("Passive", "Wary", "Fleeing", "Hunting you"); `RunQueries._threat` returns
   NONE for an unprovoked non-hostile creature, so it adds no danger tiles, does not block resting and does not
   count as "enemy in view".
5. Optional pack rule (BE "packs"): when a creature becomes provoked or notices the player, same-family allies within
   `pack_radius` get `notice_silently(player.cell)` (and `provoked = true`): reuses an existing primitive.
6. Optional food chain: if hostiles should hunt passive animals, add a `WILD` faction and let `choose_target` consider
   hostile-to-self combatants (DD never targets anything but the player's side).

Estimated size: ~30 lines in `enemy_brain.gd`, 3 behaviours of ~25 lines, a roam primitive of ~60 lines, small edits
in `run_queries.gd` and `entity_tooltips.gd`.

### 5.5 BE creatures and bosses mapped to DD analogues

| BE sprite | DD analogue (id) | Suggested behaviour/disposition |
|---|---|---|
| Monster_1 goblin with coin sack | `enemy.goblin` (Claw 5, 14 HP shape, Lv 2–6) | skittish thief: flees, drops the sack (guaranteed gold) |
| 2 skeleton spearman | `enemy.skeleton` (Slash, Armour 2) / `skeletal_warrior` | hostile Chaser; Lich King's spawn |
| 3 green ogre brute | `enemy.ogre2` (Strong, Slam 9) | hostile Chaser or passive-retaliate (sleepy brute) |
| 4 bronze living armour | constructs: `iron_golem` (Guard 3), `clay_golem` (Armour 3) | hostile, high Armour, slow-hitting |
| 5 brown owlbear | `enemy.brown_bear` / `grizzly_bear` | passive-retaliate (Berserker when provoked) |
| 6 red winged imp | `enemy.imp` (Teleporter, Blink) | hostile Teleporter |
| 7 rat king | vermin + `skill.e.summon_vermin` (2 Giant Rats, unused in DD) | hostile Summoner |
| 8 pale troglodyte miner | `enemy.deep_dwarf` (Slash) / kobold (Rock Throw) | hostile Skirmisher (throws rocks) |
| 9 zombie | `enemy.small_zombie` / `crawling corpse` | hostile Chaser, slow aggro (aggro 9) |
| 10 skull spider | `enemy.trapdoor_spider` (Lurker) / `orb_spider` (Throw Net) | Lurker or Skirmisher |
| 11 red-robed wizard | `enemy.wizard` (Fire Bolt, Blink Other) | hostile RangedCaster |
| 12 big pale miner brute | Strong brute (`two_headed_ogre`, Stomp) | hostile Chaser, Strong rank |
| 13 shadow wraith | `enemy.shadow_wraith` (Lurker, vampiric bite) / `wraith` (Skirmisher, Frostbolt) | Lurker |
| 14 porcelain marionette | constructs (no DD kind) | Teleporter or Skirmisher |
| 15 pixie flask | fey (no DD kind) | skittish, blinks away (`TeleportEffect`), always drops a potion |
| 16 mimic chest | Lurker (`lurks()`), drawn as a chest | "disguised" lurker: looks like a chest, reveals at 1–2 cells or on interact |
| 21 grey-violet owlbear | owlbear elite / cold variant | elite (champion powers) or the lizard boss's region variant |
| 22–26 illuminated 7/8/9/11/12 | none (no conversion in DD) | converted templates (see Lovecraftian boss) |

Bosses:

- **Lich King** (dark blue): DD's Lich (RangedCaster, Shadow Bolt 7 r7, Dark Blast 9 3×3, aggro 16, Elite), Ancient Lich
  (Raise Skeletons, Torment, Glaciate), theme "The Crypt" (Raise Skeletons: 2 skeletal warriors, cooldown 6).
  New: a **world spawner** keyed to the corruption timer (every N turns spawn K undead out of the player's view, N
  shrinking, a live cap), optionally raising undead from corpses (DD keeps corpses as non-blocking entities with
  corpse predicates).
- **Armoured blue lizard** (lots of armour, little life, "cold presence"): Armour = 5 % of a physical hit per point,
  capped at 50 % (`GameRules.armour_pct`, `armour_cap`); Guard (flat −N per hit), Stoneskin (−2), resistances; low
  HP via a small shape. "Cold presence" needs a new **aura passive** (a TURN_STARTED hook like `RegenPassive` applying
  Slowed/Frozen to hostiles within R, or re-placing frost hazards around itself each turn). Theme Cocytus (ice blue,
  Summon Ice Beast). Design hook: armour does not cut elemental damage.
- **Lovecraftian purple creature**: tentacles = stationary entities (`can_move` false, Sentry-like) placed on the map
  over time; each has an aura that **converts** nearby creatures into illuminated variants: a new effect "despawn +
  spawn mapped template on the same cell, keeping the HP fraction and awareness" (DD has no transformation). Theme
  colours: Tartarus/Starless Halls violet; "mighty" factors (×1.5 HP, ×1.3 damage) as the toughest boss.
- **Red dragon** (proposal): DD's Fire Dragon (Flame Breath: cone 3, 9 fire + Burn, cooldown 3) + theme "The Dragon's
  Hoard" (volcano, ember aura, Summon Drakes: 2 forest drakes, cooldown 7) + kit Cataclysm and Hellfire. Proposal:
  sleeps on its hoard (passive boss: dormant/unprovoked until disturbed or until the hoard chests are opened),
  phase 2 at 50 % HP takes wing (blink/teleport between perches, Cataclysm rain, burning ground trails), map rule:
  volcano biome with extra chests guarded by drakes.

---

## 6. Open design questions

1. What is BE's monster scaling axis: per-kind fixed stats, levels by region ring (distance from centre), levels by
   corruption stage, or the player's level? Keep DD's ±10 %/level gap (cap 40 %)?
2. Hunt radius, hearing and FOV in 128-px cells: how far does a hostile notice the player, and must monsters be
   on-screen before they can notice?
3. Leash: how far/long does a hostile chase, does it return home and heal (evade), and how can a player escape at equal
   speed?
4. Activity bubble: do creatures far from the player keep moving (living world, costlier) or freeze?
5. Passive-retaliate: does a provoked creature calm down after N turns? Does it call its pack? Do skittish creatures
   alarm nearby hostiles?
6. Do hostile monsters attack passive animals or each other (a WILD faction), or only the player?
7. Elites: chance per region/corruption, power count (1 to 3), named forms, and what extra reward they guarantee?
8. Rank factors: keep Minion 0.4/0.7, Strong 2/1.2, Elite 6/3, Boss 15/3.2 (HP/damage), or flatten for a shorter run?
9. Drops: food chance per kind, pool rarity weights, do Elites/bosses drop more, do summons stay reward-free (G28)?
10. XP falloff: DD gives 0 XP for monsters 10+ levels below; with chests and quests also giving XP, is farming a
    concern on one map?
11. Bosses: dormant until seen (UL16) or roaming? Leashed to their region? Phases at which HP thresholds? Invulnerable
    until structures fall, or absent until then? Minion cap (DD 4)?
12. Lich King's corruption spawns: rate curve, live cap, spawn distance from the player, do they hunt the player or
    roam?
13. Illuminated conversion: radius, time to convert, does it heal/strengthen the creature, does it count as a kill or
    give extra XP, can it be reversed?
14. "Cold presence": damage, slow, freeze, or only a debuff while adjacent? Does it affect the boss's own minions?
15. Danger preview: keep DD's threat tiles and "Can hit you for N next turn" (strategic, but busy on an open map)?
16. Tall/large bosses: single cell with an oversized sprite, or true multi-cell bodies (new occupancy/targeting work)?
17. Determinism: keep DD's no-RNG AI and seeded streams (replays, tests), with seeded per-entity roaming?
18. Should every behaviour's first-match skill pick stay (simple, predictable), or should bosses evaluate damage/AoE
    value?
