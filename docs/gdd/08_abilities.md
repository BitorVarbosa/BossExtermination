## §8 Abilities System

Abilities run on DD's skill pipeline: one data-driven, deterministic path (SkillDef → ready check → targeting → validation → execution) shared by the hero's actives, consumables and every creature and boss attack. Passive abilities are DD PassiveDefs granted by token. BE keeps DD's costs, cooldowns, targeting, effects and casting UI, drops every item-granted skill, and lifts DD's guild "learn by level" code onto the CharacterDef. Ability numbers live in §5; combat rules in §7.

### 8.1 Ability model
- **Active ability** = `SkillDef`. **Passive ability** = `PassiveDef` (a `Definition`: id, name, description, icon; families in §7.12). A character lists both in `CharacterDef.abilities` (§8.7).
- The same SkillDef type also serves basic attacks (§7.4), item casts (potions, food, scrolls; §9) and monster skills (§8.9).

| SkillDef field | BE use |
|---|---|
| `id`, `display_name`, `description`, `icon`, `school` | as DD; `school` (Fire, Martial, Archery, Frost…) is the tooltip subtitle and tints the icon plate (§17) |
| `is_basic` | weapon strikes and bow shots only (§7.4); never on the hotbar |
| `mana_cost` | cost in the character's pool, labelled Mana or Energy (§8.2) |
| `cooldown_turns` | C: ready again on round r + C + 1 |
| `targeting` (mode, max_range, NEW `min_range`, requires_los, NEW `requires_adjacent_hostile`, predicate, prompt) | §8.3 |
| `aoe` | single, radius, line or cone (§8.3) |
| `crit_chance`, `crit_multiplier` | §7.5 |
| `effects` | ordered effect chain (§8.4) |
| `scaling` | damage and DoT attribute: AUTO = the weapon's for basics, INT for spells, WIL for heals; techniques name STR or DEX |
| `technique`, `technique_factor` | martial ability = weapon strike × factor (§7.3) |
| `band` (renamed from DD `circle`) | 0 = basic attacks, item casts, monster skills; 1-4 = Minor / Standard / Major / Grand hero abilities. Drives the 70 % area cut (band ≥ 1, not a technique, has an area) and the budget checks (§8.10); v1 values in §8.4 |
| NEW `windup_turns` (0 or 1) | telegraphed monster skills (§8.9) |
| `projectile`, `cast_color`, `impact` | presentation; impact art at 128 px (§17) |
| `extra_steps` | kept in the core, unused in v1 (no multi-step UI) |

Dropped from DD: circle requirements (`SkillCircles`), books and manuals (`TeachesSkillFacet`), wands and curios (`ManaCostFacet`), staff and rod spells, every item-granted skill (bow shots become the weapon's basic attack), the "UNAVAILABLE: lost gear skill" state, the DIRECTION mode (it behaved as CELL), party effects (`FlankDamageEffect`, `PartyHealEffect`, party `CleanseEffect`), corpse effects, `HealthToManaEffect`, and the profile-saved learned list.

### 8.2 Costs and cooldowns
| Rule | Value |
|---|---|
| Resource | one pool (DD Max Mana / Mana Regen), named by the character: **Mana** (Pyromancer) or **Energy** (Warden, Ranger), each with its own bar colour; regen and sizes in §5 and §6 |
| Cost | integer; checked before targeting, spent when the cast executes (before its effects). Refusal: "Not enough energy: Charge needs 3, you have 1.4." (truncated to one decimal) |
| Cooldown | cast on round r → usable again on round r + C + 1. The slot counts C, C−1 … then pings ready. Kept per ability id |
| Clock | cooldowns run on rounds, so travel, rest and Wait tick them; nothing resets or shortens a cooldown in v1 |
| Turn | every cast = 1 turn (§4); ready checks, refusals, cancelling and hotbar edits are free |
| Item casts | consume the item and the turn, never the pool or a cooldown (DD G11) |
| Monsters | Max Mana 0: no cost, cooldown pacing only |
| Not in v1 | charges, ranks (Expert ability ranks are §20 Q44), HP costs, cooldown reduction, global cooldown |

### 8.3 Targeting
| Mode | Aim | v1 users |
|---|---|---|
| SELF | none; areas centre on the caster; cast at once | Cleave, self-buffs, potions, food |
| ENTITY | a creature (single-target); an area step may take any valid cell | strikes, shots, bolts, Charge, Fireball |
| CELL | a cell, plus an optional predicate | Volley, Blink, Disengage, Flame Wall, Fire Storm |

**Range and sight on the open map**
- Range is Chebyshev distance from the caster (§4).
- LOS is DD's symmetric Bresenham (A sees B if either line is clear). Only trees, rocks and landmarks flagged `blocks_sight` (the Old Watchstone, §13.4) block it; bushes, water, creatures, piles, structures and every other POI never do (§4.9). Adjacent cells always see each other.
- **Sight rule [NEW]:** a step that needs LOS must also aim inside the caster's sight disc (§4: radius 6, dx² + dy² ≤ 42), not just inside the Chebyshev square. The hero's FOV is the same disc and LOS is symmetric, so anything that can shoot you is on screen, and every visible creature in range can be shot. Effective ranges therefore stop at 6.
- The hero aims only at cells in the current FOV. A CELL aim must be walkable ("You can't aim there." on a tree, rock, bush or water cell); movement abilities need a free cell (`EmptyCellPredicate`: "Needs an empty cell."). A single-target ENTITY step needs a valid creature on the aim ("Needs a target.").
- **Minimum range and adjacency [NEW]:** `min_range` (default 0) refuses closer aims ("Too close."); `requires_adjacent_hostile` refuses the cast for free unless a hostile creature stands next to the caster ("No enemy close enough."). v1 users: Disengage (both, §5), Morvath's Necrotic Bolt (`min_range` 2, §12).
- Corner rule (§4): a melee step aimed at a diagonal neighbour needs both orthogonal side cells walkable; Cleave applies it to each diagonal cell of its ring. Shots and spells need only LOS.

**Who is affected** (no predicate): offensive steps hit living combatants of another faction. For the hero that is the MONSTER faction (creatures of every disposition, structures, bosses), never POIs; for monsters it is only the hero. Supportive steps affect the caster's own faction. The caster is never its own target unless the effect says so (SELF, `apply_to_caster`).

| Shape | Cells | Open-map rule | v1 users |
|---|---|---|---|
| Single (default) | the aim | — | strikes, shots, bolts |
| Radius r | (2r+1)² square around the aim (the caster for SELF) | ignores LOS inside the square, so it reaches behind a tree; the aim itself must be visible and walkable | Fireball, Volley, Flame Wall (r1), Fire Storm (r2), Cleave (SELF r1), Cataclysm (§12) |
| Line n | Bresenham from the caster's neighbour through the aim, continued to n cells | stops before the first sight blocker (tree, rock, `blocks_sight` landmark); pierces creatures | Blinding Gaze (§12) |
| Cone r | cells within Chebyshev r whose direction is within 45° of the aim's (a quarter circle) | each cell needs LOS from the caster, so trees cast shadows | Frost Breath, Flame Breath (§12) |

Tooltips name the shape ("3×3 blast", "Line · 6 cells", "Cone · radius 3"). Areas cannot be dodged (§7.6).

### 8.4 Effect catalogue (v1)
| Effect (TSV syntax) | Parameters (default) | Behaviour | v1 users |
|---|---|---|---|
| `DealDamageEffect` `dmg:<base>:<elem>[:hits=n][:crit=no][:drain=s][:pct=s]` | base_damage, element, can_crit (true), hits (1), heal_fraction (0), percent_of_health (0) | one pipeline request per target per hit (§7.2); drain heals the caster a share of HP removed | every attack |
| `LungeEffect` `lunge` | — | melee bump visual; carries the hit's feedback | melee strikes, Shield Bash, Charge, Cleave |
| `ProjectileTravelEffect` `proj[:tag]` | projectile_tag, texture | visual missile; never collides | shots, Aimed Shot, Poison Arrow, Volley, Throw Flame, Fireball, monster bolts |
| `ApplyConditionEffect` `cond:<id>:<n>[:self]` | condition, stacks (1), apply_to_caster | adds stacks (§7.11) to each living target or to the caster | Shield Bash, Poison Arrow, Fireball, Fire Storm, Glaciate, Doom |
| `HealEffect` `heal:<n>[%]` | amount, percent, heal_caster (true) | heals; a pure heal at full HP is refused | Health Potions; creature heals (§11) |
| `RestoreManaEffect` `mana:<n>[%]` | amount, percent | refills the pool | Mana/Energy Tonic, Restoration Draught |
| `CleanseConditionsEffect` `cleanse[:<id>]` | condition (null = every harmful one) | removes conditions | Potion of Curing; fountains (§13) |
| `BlinkEffect` `blink[:onto][:leap]` (DD, extended) | NEW `onto_aim` (false), NEW `motion` TELEPORT / LEAP | moves the caster with no path check. DD: to the aim's free neighbour nearest the caster (ties in ALL8 order). `onto_aim`: onto the aimed cell, which the step's `EmptyCellPredicate` already requires free. LEAP replays as a MOVE tagged `leap` (an arc over creatures, bushes and water) instead of a TELEPORT | Blink (onto, teleport), Disengage (onto, leap), monster blinks |
| **`DashEffect`** [NEW] `dash` | — | moves the caster along the Bresenham line toward the aimed creature and stops in the last cell before it. Every cell crossed must be free and every diagonal step obeys the corner rule, else the cast is refused for free: "The way is blocked." No move when already adjacent. Replays as a MOVE tagged `dash` | Charge |
| `TeleportEffect` `teleport:<r>[:target]` | radius (6), move_target | caster (or targets) to the free cell within radius farthest from its nearest hostile; deterministic | Pixie Flask's escape (§11), boss repositioning (§12) |
| `PushEffect` `push:<d>[:<coll>[:<elem>]]` | distance (1), collision_damage (5), element (physical) | knockback away from the caster; a blocked push deals collision damage (§7.3) | Tail Sweep, Wing Buffet (§12) |
| `PullEffect` `pull:<d>[:caster]` | distance (1), toward_caster (false) | drags each pushable target toward the aim (`caster`: toward the caster) one cell at a time, up to d cells, through free walkable cells with no corner cut; it stops at the first blocked step and deals no damage. Replays as a MOVE tagged `pushed` | Tongue Lash (pull 2 toward the caster, §11.6) |
| `SpawnMinionEffect` `summon:<template>:<n>` | template, count (1-8) | Minion summons on free neighbours; refused without room | Rat King, Raise Skeletons, Summon Imps (§11, §12) |
| `HazardEffect` `hazard:<prop>:<rounds>:<dmg>:<elem>` | template, rounds (4), damage (8), element | damaging ground on each walkable area cell; creatures hostile to the caster that start a turn on it take the tick (§7.3); a recast renews | Flame Wall; Hellfire Ground (§12) |
| **`RevealAreaEffect`** [adapted DD `RevealFloorEffect`] `reveal:<r>` | radius (20) | marks terrain explored around the hero; creatures stay hidden | Scroll of Magic Mapping |
| **`RecallEffect`** [NEW] `recall` | — | CELL aim restricted to known destinations: the Hunter's Camp and discovered fountains, never a scorched one (§13.7), picked in the World Map's Recall mode (§14.2); lands on the nearest free cell | Scroll of Recall |
| **`ConvertEffect`** [NEW] | conversion map | despawns a creature and spawns its Illuminated variant on the same cell (§12) | Radiant Tendrils (director) |

Kept in the core with no v1 user: `SwapPositionsEffect`. Every effect keeps DD's `check()` (refusal text), `describe()` and `describe_for(skill, caster)` (live tooltip numbers).

**v1 kits on this set** (composition and `band`, rows in each kit's unlock order; the unlock levels mirror §5, which owns every other number). Bands keep DD's `circle` where the skill exists (`DD: data/skills/skill_*.tres`); the three new actives take a band their cost fits.

| Ability | Kit · unlock | Band | Mode · shape | Effect chain | New piece |
|---|---|---|---|---|---|
| Shield Bash | Warden L1 | Standard (2) | ENTITY r1 | lunge → dmg (technique) → cond Stunned ×1 | DD's push dropped |
| Charge | Warden L5 | Standard (2) | ENTITY, LOS | dash → lunge → dmg (technique) | `DashEffect`; new, band by cost |
| Cleave | Warden L11 | Standard (2) | SELF + radius 1 | lunge → dmg (technique) | replaces DD's cone 1; corner rule on diagonals; refused with no hostile adjacent |
| Aimed Shot | Ranger L1 | Minor (1) | ENTITY, LOS | proj → dmg (technique) | — |
| Disengage | Ranger L3 | Minor (1) | CELL, LOS, empty cell, `min_range`; needs a hostile adjacent | blink (onto, leap) → cond Agility (self) | `onto_aim`, LEAP motion, `min_range`, `requires_adjacent_hostile`; new, band by cost |
| Poison Arrow | Ranger L5 | Standard (2) | ENTITY, LOS | proj → dmg (technique) → cond Poisoned | — |
| Volley | Ranger L12 | Standard (2) | CELL, LOS, radius 1 | proj → dmg (technique) | — |
| Throw Flame | Pyromancer L1 | Minor (1) | ENTITY, LOS | proj → dmg Fire | — |
| Fireball | Pyromancer L4 | Standard (2) | ENTITY, LOS, radius 1 | proj → dmg Fire → cond Burn | — |
| Blink | Pyromancer L6 | Standard (2) | CELL, LOS, empty cell | blink (onto, teleport) | lands on the aim (DD landed beside it) |
| Flame Wall | Pyromancer L10 | Major (3) | CELL, LOS, radius 1 | hazard (burning ground) | hero hazards (§7.3); new, band by cost |
| Fire Storm | Pyromancer L12 | Grand (4) | CELL, LOS, radius 2 | dmg Fire → cond Burn | — |
| Passives | — | — | — | Bloodthirst (Warden L3): Vampiric `percent` · Keen Eye (Ranger L7), Fleet-footed (Ranger L9): StatPassive · Second Wind (Warden L8): DeathWardPassive · Kindling (Pyromancer L2): On-hit condition (ABILITY, Fire, `resist_cap`) · Ember Skin (Pyromancer L8): Thorns with a condition | §7.12 |

The Ranger learns Disengage at L3 and Keen Eye at L7, so it can kite early (§5).

### 8.5 Casting flow and UI
1. **Trigger:** a hotbar digit 1-9, a slot click, a Skills-tab row (double-click or Enter) or a context-menu Cast (keys in §4).
2. **Ready check** (free on failure): known, enough resource, off cooldown, a hostile adjacent when the ability requires one (§8.3), at least one legal target (§4). A refusal plays a toast, a log line and the slot shake; nothing opens.
3. **SELF abilities resolve at once.** An offensive one whose area holds no hostile combatant is refused ("No enemy in reach."), so Cleave never wastes a turn.
4. **Aimed abilities open targeting mode:** the replay skips to its end, windows and tooltips hide, the slot turns Active, the cast panel replaces the hotbar caption and creature HP bars show. Initial aim: the previous target if still valid, else the nearest valid hostile, else the area cell catching the most hostiles, else none ("No target in range: choose a cell"). An unprovoked non-hostile creature is never picked automatically.
5. **Aim:** mouse (never clamped; an invalid aim shows red with its reason), movement keys (1 cell, Shift for 4), Tab / Shift+Tab / wheel to cycle valid targets nearest first (unprovoked creatures after hostiles).
6. **Preview:** range tint clipped to the sight disc, out-of-sight shade, line of fire, area cells in the element colour, the dash path and landing cell for movement, hazard cells, corner brackets on valid targets. Per-target labels come from DD `DamageService.preview` (min-max through every stage of §7.2): "−39", KILL (the minimum kills), KILL? (the maximum kills), IMMUNE, BLOCKED, WARDED, "+N" for heals. A "!" marks each non-hostile creature the cast would provoke (its group may join in through §11's group alert, §20 Q45). Target card ≤ 200 px.
7. **Cast panel** (4 lines), e.g. "Fireball · 5 Mana (31 » 26)" / "Range 6 · 3×3 blast · needs sight" / "Hits 5: Rat King 126 » 87 · 4 Giant Rats 50 » 11" / "Enter cast · Esc cancel · Tab next". A cast that would hit a passive creature adds "Provokes: Owlbear".
8. **Confirm:** Enter, a left click on the aim, or the same digit again (quick cast, on by default: "1 1" casts at the initial aim). An invalid confirm is refused for free with its reason flashing.
9. **Cancel:** Esc or right click, free. Another aimed digit switches abilities and keeps a still-valid aim; a SELF digit cancels and casts.
10. **Hover preview:** hovering a ready aimed ability's slot while idle shows its range and best area at 60 % opacity.
11. **Resolution** (DD `CastExecutor`): CAST visual, pool spent, cooldown started, crit chance stamped, effects run in order on fresh target lookups (later effects see deaths caused by earlier ones), IMPACT art on area cells, one merged log line (§7.15).

### 8.6 Passive abilities
- Granted at their unlock level with `PassivesComponent.grant(def, −17000 − ability index)`; never revoked during a run.
- Families and exact rules: §7.12. The v1 kits extend three DD families (Vampiric's `percent` mode for Bloodthirst, Thorns with a condition for Ember Skin, On-hit condition with an ABILITY trigger and `resist_cap` for Kindling) and add two (StatPassive for Keen Eye and Fleet-footed, DeathWardPassive for Second Wind).
- Display: a Skills-tab row with a PASSIVE chip; not castable and not bindable ("Passive abilities work on their own."). Stateful passives show their state: Second Wind "Ready" or "Spent: drink from a fountain to recharge", mirrored by a sidebar condition chip while ready (§15).
- Passives feed every number at once: Keen Eye raises the crit shown in tooltips, previews and the Stats tab.
- Creature and boss passives (Guard, Thorns, Frenzy, AuraPassive, BossWardPassive, champion powers) use the same families (§7.12, §11, §12).

### 8.7 Unlock flow
- **Data:** `CharacterDef.abilities: Array[AbilityUnlock]`, `AbilityUnlock {level: int, skill: SkillDef, passive: PassiveDef}`. Content test: 4-8 entries in any active/passive mix [USER], exactly one of `skill` and `passive` set in each, levels non-decreasing along the list (two abilities may share a level), at least one at level 1. Lifted from DD `SkillUnlock` + `CompanionArchetypeDef.skills_at` + `MemberBuilder.apply_level`.
- **Run start:** every unlock of level ≤ 1 is learned silently; the hotbar is seeded (§8.8).
- **Level-up** (after §6's growth and points), for each level gained, in order:
  - active: `skills.learn(skill)`, auto-placed on the hotbar (§8.8), slot sparkle for 3 s (DD "New" state);
  - passive: granted by token (§8.6);
  - toast "You learned Cleave!" (actives add "— slot 4"), a sparkle burst on the hero (§16), and one log line in the progress tone: "You reach level 11. (Strength +1, Vitality +1) You learned Cleave!";
  - several levels at once queue their toasts (§15).
- **Locked abilities stay visible:** Skills-tab rows dimmed with a "LEVEL 9" chip and the line "Unlocks at level 9 — 2 levels to go" (DD `MemberSkillBook`). Their tooltips show live numbers at current stats so the player can plan. Character Selection lists every ability with its unlock level (§15).
- **Skills tab order:** BASIC ATTACK row (the weapon's strike, informational), then abilities in unlock order: learned actives with state chips (READY, READY IN 2, NO ENERGY / NO MANA), passives with the PASSIVE chip, locked rows last.
- The learned set is a pure function of (character, level) and is never stored. v1 kits finish at L12, about when a Standard hunt meets its boss (L12-13, §6); nothing unlocks after it (caps: 15 Standard, 20 Expert), so Expert's deeper builds [USER] come from attributes and loot unless §20 Q44 adds ability ranks.

### 8.8 Hotbar
- 9 slots + Wait, DD layout (slots 1-5 on row 1, 6-9 + Wait on row 2; 40 × 40 slots on the 960 × 540 canvas). Icons draw at 32 canvas px; item icons are baked from their 128-px art at 64 texels, pixel-exact at 1080p (§15.1, §17; the answer to §20 Q32). Digits 1-9 use a slot; Wait passes 1 turn (§4).
- Binds active abilities and usable consumables (potions, tonics, food, scrolls); never basic attacks, passives or equipment ("Only abilities and usable items go on the hotbar.").
- **Seeding at run start:** the level-1 actives fill from slot 1 (v1: one each); slot 9 = the first healing potion; slot 8 = the first food; slot 7 = the first resource tonic. This rule and the table below own the starting hotbars; §5's kit rows and §15.9's mockups mirror them.

  | Character | Seeded |
  |---|---|
  | Warden | 1 Shield Bash · 8 Bread · 9 Health Potion |
  | Ranger | 1 Aimed Shot · 8 Raw Meat · 9 Health Potion |
  | Pyromancer | 1 Throw Flame · 7 Mana Tonic · 9 Health Potion |

- **Newly learned actives** go to the first empty slot counting from 1. v1 kits have at most 5 actives, so they never reach the seeded slots 7-9. On a full bar the ability stays in the Skills tab and the toast reads "Drag it from Skills (S) to the hotbar."
- **Items** bind by item id, use the lowest bag stack and show the total count. At 0 the binding stays, greyed, and relights when the item is back. Picked-up items are never bound automatically.
- **Editing is free:** drag from the Skills tab or the bag, Ctrl+1-9 binds what is hovered, drag swaps, right click clears.
- **Slot states (DD):** Ready, Hover, Active (aiming), Cooldown (veil + clockwise sweep + turns digit), Ready ping, No resource (veil, red cost), Blocked (e.g. a Health Potion at full HP), Queued, New (sparkle), Rejected (shake). The cost chip uses the resource colour; items show a count chip.

### 8.9 Monsters and bosses
- **Kits:** `EntityTemplate.basic_skill` + `innate_skills` in authored order; a boss's kit comes from its BossDef (§12). DD's 202 `skill.e.*` skills are the starting library (§11, §12).
- **Behaviours pick abilities** with fixed priority lists (first matching rule wins): DD's, plus BE's Brute and Disguised. Dispositions wrap them. §11.5 owns the list and which kind uses which; the v1 set:

| Behaviour | Ability use |
|---|---|
| Chaser | basic attack when adjacent, else chase |
| Brute [NEW] (`rage_skill`, `rage_below` 0.5) | at ≤ 50 % HP with its rage skill ready and not yet used → rage (DD's Berserker, folded in); adjacent → the first ready innate melee skill, else basic; not adjacent → the first ready innate skill of range ≥ 2 that reaches; chase |
| Skirmisher | steps away when adjacent and a cell gets farther; ranged; basic when cornered; hold range |
| Ranged caster | basic when adjacent; else the first ready ranged skill; else hold range while it recharges |
| Summoner (`max_summons` [BE]) | summon when ready, with a free neighbour and fewer than `max_summons` of its own summons alive; ranged; melee; hold (chase if it has no ranged skill) |
| Teleporter | basic when adjacent; blink beside the hero when a cell there is free; ranged; chase |
| Lurker | hidden until the hero is within 2 or hurts it; then Chaser |
| Disguised [NEW] | a chest until opened or hit (§11.10); then Brute |
| Sentry | basic or ranged; never moves. Only the Radiant Tendril uses it (§12.10) |
| Boss | BE BossBehavior (§12.2): self-buff → summon (while < 4 of its summons live) → the first ready aimed attack (windups lock, below) → a self-centred area holding the hero → movement → basic when adjacent → hold or chase |

Kept in code with no v1 user (§11.5): Wanderer, Healer, Supporter.

- **First-ready rule:** `pick_ready_ranged_skill` takes the first skill in kit order that is not basic, is aimed, offensive (pure debuffs count), off cooldown, reaches the hero (range and `min_range`, LOS and the sight rule) and validates. The first match wins, not the strongest, so authors order kits by priority. Ranged picks need the hero perceived this round (§4).
- **Pacing by cooldown only:** bolts 1-2, breaths 3, summons 4-7, big self-buffs 8, boss signature skills 4-5. No mana.
- **Damage:** skill base × the creature's damage factor (level and rank budget §6, champion, powers); no attributes, no area cut; monster DoT scales with the damage factor (§7.3).
- **Summons:** free neighbours only (≤ 8; refused without room), the summoner's level, Minion rank, act from the next round, ×0.5 XP (§7.13).
- Monsters never stun the hero, and their areas never hit monsters.
- **Telegraphs [NEW]:** a skill with `windup_turns = 1` takes two of the caster's turns. Turn A: the AI picks it as usual, the aim and its cells lock, the cooldown starts, the cells pulse as danger tiles in the boss colour, a "!" shows over the caster and the log reads "Pyraxis draws a deep breath…". Turn B: instead of deciding, the caster resolves the skill on the locked cells. The hero gets exactly one action in between; a caster that dies first fizzles the skill. Default 0; recommended for Boss-rank area and cone skills (§12 marks them).
- **Tooltip and Inspect line per creature skill** (damage predicted against the hero), e.g. "Flame Breath · cone 3 · hits you for 24 Fire + Burn ×1 · ready in 2".

### 8.10 Ability design budget
DD's tuning bands (DECISIONS LV21-LV23) are kept. A content test in the style of `DD: tests/test_content_tables.gd` checks every hero active against its `band` (v1 bands: §8.4).

| Band | Mana (spells) | Energy (techniques) | Cooldown | Spell base, single target | Area per target, after 70 % |
|---|---|---|---|---|---|
| Minor (1) | 3-4 | 1-2 | 0-1 | 5-7 | 3-4 |
| Standard (2) | 5-6 | 2-3 | 1-2 | 7-10 | 5-7 |
| Major (3) | 7-9 | 4 | 2-4 | 10-14 | 7-10 |
| Grand (4) | 11-13 | 6 | 4-6 | 14-18 | 10-13 |

| Technique kind | Factor | DD reference |
|---|---|---|
| single target, pure damage | ×1.4-1.5 | Power Strike ×1.5, Aimed Shot ×1.4 (+30 % crit) |
| single target + control or DoT | ×0.8-1.0 | Shield Bash ×1.0, Poison Arrow ×0.8 + Poisoned ×3 |
| area | ×0.8-1.0 per target | Cleave ×0.8, Volley ×1.0 on 3×3 |

Conditions per cast: DoT 1-4 stacks; stat buffs +2..+5 for 4-10 turns; resistances 25-50 %; Stunned ×1 with cooldown ≥ 2; hazards 3-4 turns.

**What the test enforces.** It fails on a cost outside the band's column for the character's pool (Mana or Energy), a spell's `DealDamageEffect` base outside the band's damage columns (single target, or area per target after the 70 % cut), a technique factor outside the factor table, or a condition outside the per-cast limits. The **cooldown column is advisory**: a cooldown outside it only warns, because a longer cooldown just makes an ability rarer. All 12 v1 actives pass; seven sit above their band's cooldown: Aimed Shot (2), Charge (4), Cleave (3), Disengage (5), Volley (4), Blink (3) and Flame Wall (6).

Rules for future characters:
- 4-8 abilities, any mix of active and passive [USER]; keep actives at 6 or fewer where possible so the hotbar keeps 3 slots for consumables (extra actives stay in the Skills tab, §8.8).
- Usually one ability at level 1 [USER], normally a Minor or Standard active costing ≤ 3 with cooldown ≤ 2 (v1: Shield Bash Standard, Aimed Shot and Throw Flame Minor). Throw Flame's cooldown 0 is deliberate: castable every turn, it is what keeps the Pyromancer mana-starved.
- Every unlock between L1 and L12 (a Standard hunt meets the boss around L12-13), at most 3 levels apart; Grand abilities from L10.
- Ranges ≤ 6 (sight rule); higher numbers do nothing.
- A passive is worth about two Rare affixes of stats, or one rule-changing mechanic unlocked from L7.
- Sustain: an Energy character's main technique about every 3-4 turns from regen alone; a Mana character's main spell about every 10 turns from regen, the rest from Tonics and fountains.
- Difficulty: ★ leans on defensive passives and cheap costs; ★★★ on more actives, higher costs and lower HP.
- No active may "do nothing": anything that would act on nobody is refused before the turn is spent.

### 8.11 Ability tooltip
Active ability, top to bottom (DD `SkillTooltips`, live numbers):
1. Title in the first damage element's colour.
2. Subtitle "ACTIVE · ‹school› · ‹band› · ‹shape›", e.g. "ACTIVE · FIRE · STANDARD · 3×3 BLAST".
3. Effect lines with live numbers ("39 Fire to each enemy in a 3×3 area.", "Applies Burn ×2 (+1 Kindling).").
4. Scaling: "Scales with Intelligence (+140%) · Spell Power +15" or "Weapon strike ×1.4 (Long Shot 60)".
5. Crit: "Crit 15%: 77."
6. Shift adds the formula: "(8 + 15 SP) × 2.40 × 70% area = 38.6".
7. Cost line: "5 Mana · cooldown 2 turns · range 6 · needs line of sight".
8. For areas: "Hits every creature in the area; passive creatures will fight back."
9. Readiness: "Ready." / "Cooldown: 1 turn left." / "Not enough mana: 3 of 5 (+1 in 4 turns)." / "Unlocks at level 9 — 2 levels to go."
10. One-line description, then footer keys ("1 cast · Ctrl+1 bind").

Passive ability: title, "PASSIVE · ‹character› · LEVEL 8", effect lines with live numbers, the state line, description. Example: "SECOND WIND / PASSIVE · WARDEN · LEVEL 8 / The first hit that would kill you leaves you at 1 HP; until the round ends you cannot drop below 1 HP. / Recharges when you drink from a fountain. / Ready." Locked abilities show the same tooltip with a dimmed header and the unlock line in the accent colour.

### Built from
- DD core: `scripts/core/defs/skill_def.gd`, `targeting_profile.gd`, `target_step.gd`; `scripts/core/skills/skills_component.gd`, `cast_validator.gd`, `cast_executor.gd`, `effect_context.gd`, `target_resolver.gd`, `skill_text.gd`, `effects/*.gd`, `aoe/*.gd`, `predicates/*.gd`; `scripts/core/turns/actions/use_skill_action.gd`; `scripts/core/combat/passives/*.gd`; `scripts/core/ai/enemy_brain.gd`, `scripts/core/ai/behaviors/*.gd`.
- DD dropped-feature code lifted: `scripts/core/party/skill_unlock.gd`, `companion_archetype_def.gd`, `member_builder.gd`, `member_skills.gd`; `scripts/ui/party/member_skill_book.gd`.
- DD UI: `scripts/ui/play/targeting.gd`, `target_preview.gd`; `scripts/ui/hud/hotbar.gd`, `hotbar_model.gd`, `cast_panel.gd`; `scripts/ui/windows/skills_tab.gd`; `scripts/ui/tooltips/skill_tooltips.gd`, `entity_tooltips.gd`.
- DD data and tests: `data/skills/*.tres` via `tools/content/tables/spells.tsv`; `tests/test_content_tables.gd`.
- DH: `Assets/Scripts/Player/PlayerSkill.cs` (one interval skill) is replaced entirely.

### Decisions made here
- DD `circle` is renamed `band` (Minor / Standard / Major / Grand); it drives the 70 % area cut and the budget test now that circles and books are gone.
- Sight rule: a LOS step must aim inside the radius-6 sight disc, so nothing can be shot from off screen; no ability range above 6 is authored. Lines stop at the first sight blocker, a `blocks_sight` landmark included (§4.9).
- Movement effects, shared with §5: DD's `BlinkEffect` gains `onto_aim` and a LEAP motion (Blink, Disengage); the new `DashEffect` (Charge) needs a clear line and refuses for free.
- New SkillDef field `windup_turns`, plus two targeting fields that §5's Disengage and §12's Necrotic Bolt use: `min_range` and `requires_adjacent_hostile`. No other new fields.
- A self-centred offensive ability with no hostile in its area is refused ("No enemy in reach.").
- Hotbar seeding rule: the level-1 actives from slot 1, 9 = potion, 8 = food, 7 = tonic; §8.8 owns the starting hotbars, and §5 and §15.9 mirror them. Later actives take the first empty slot from 1; items are never auto-bound after the start; item bindings survive at 0.
- Initial aim never auto-picks an unprovoked non-hostile creature; Tab reaches them after hostiles; the cast panel lists creatures it would provoke.
- Telegraphs: `windup_turns = 1` costs the caster two turns and gives the hero one action to react; recommended for Boss-rank area skills.
- The learned set is derived from (character, level), never stored; passive tokens are −17000 − index.
- `RevealAreaEffect` (radius) and `RecallEffect` (a destination picked in the World Map's Recall mode, never a scorched fountain) serve the two scrolls; `ConvertEffect` serves the director's conversions.
- Budget rules for future kits: 4-8 abilities in any active/passive mix [USER], with ≤ 6 actives where possible; usually one ability at level 1 [USER], normally a Minor or Standard active (cost ≤ 3, cooldown ≤ 2); every unlock by L12; ranges ≤ 6. The CharacterDef test asks for non-decreasing unlock levels and at least one ability at level 1 (§8.7).
- v1 bands (§8.4) keep DD's circles: Aimed Shot and Throw Flame Minor; Shield Bash, Cleave, Poison Arrow, Volley, Fireball and Blink Standard; Fire Storm Grand. Aimed Shot stays Minor (DD circle 1) although its cooldown 2 would fit Standard. New actives: Charge Standard, Flame Wall Major, Disengage Minor (its 2 Energy fits Minor or Standard; it is a short utility leap).
- The budget test fails on cost, spell damage, technique factor and per-cast conditions, and only warns on cooldown. DD's test checked mana and cooldown strictly, but only for spells tagged with a power, so its techniques were never checked. Per-cast limits widened to fit §5: DoT 1-4 stacks (Poison Arrow's Poisoned ×4), stat buffs for 4-10 turns (Disengage's Agility ×4).
- `PullEffect` is in v1 for the Mimic's Tongue Lash (a copy of DD `skill.e.harpoon`, `dmg:6:slashing; pull:2:caster`); only `SwapPositionsEffect` stays unused.
- §8.9 lists §11.5's v1 behaviours: Brute folds in DD's Berserker, Disguised is new, and Sentry serves only §12's Radiant Tendril.

### Open questions
1. **Boss telegraphs** (§20 Q9): should Boss-rank area and cone skills wind up for one turn by default (this draft: more readable, needs boss damage tuned up in §19), or resolve instantly as in DD?
2. **Expert ability depth** (§20 Q44, needed by M2 for the Skills tab): should Expert add ability ranks after L12 (for example +20 % effect or −1 cooldown at L15 and L18), or are attributes and loot the only deeper build? This draft has no ranks (§8.2, §8.7).
3. **Ranger damage parity** (§20 Q46): the Ranger out-damages the Warden and the Pyromancer (§5, §12.11). Nerf Aimed Shot, or tune with the hunt bot? An Aimed Shot factor below ×1.4 would leave §8.10's single-target band and fail the budget test; a smaller crit bonus or a longer cooldown would pass it.
