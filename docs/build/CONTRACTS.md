# Phase B contracts (B0, 2026-11-30)

The shared ground of the module wave of phase B (`M3A_PLAN.md`): who owns which file, the hook points, the enums, the
fields, the data classes, the content ids and the WorldBuilder's output. Five module agents work in parallel against
this page: **B2 heroes, B3 creatures, B4 world, B5 POIs, B6 bosses**; **B7 integration** follows the wave. Phase B0
wrote every class and hook named here; the modules fill in the logic. The GDD (`docs/GDD.md`, `docs/gdd/*.md`)
stays the authority on every rule and number; this page only says where each rule lives in code.

`STATUS.md` maps the code as phase A left it. Phase B0 changed it only as listed in "What B0 changed" at the end.

## 1. Rules of the wave

1. **Each module writes only its own files** (section 2). A file not listed for a module is not that module's,
   even when it sits in its folder. New files go in the module's own folders.
2. **Frozen files** (section 2.7) change only through a gate after the wave. A module that needs a change in a
   frozen file, in B7's files or in another module's file writes the request in its status file and works around
   it meanwhile (a new class in its own folder, a hook handler, a request for B7).
3. **API changes are additive only**: a module may add methods, fields, enum values (appended) and classes; it
   never renames, removes or changes the meaning of a public member another module or a test uses. Every addition
   another module could use is recorded in the module's status file, **`docs/build/status/<module>.md`**
   (`heroes.md`, `creatures.md`, `world.md`, `pois.md`, `bosses.md`), which is the only file under `docs/` a module
   writes. The status file also lists the module's requests (to B7, to the gate) and what it left undone.
4. **New content files use the registry's ids** (section 10). Content the registry does not name takes an id in the
   owner's namespace (section 10.1), so it never collides and DD's content tests never count it.
5. **A new skill, passive, condition or behaviour a module needs is a new file named for its owner**:
   `skill.creature.*` (B3), `skill.morvath.*` (B6), `skill.warden.*` and `skill.use.*` (B2), `passive.creature.*`,
   `passive.morvath.*`, `passive.structure.*`, `passive.warden.*`, `passive.affix.*`; behaviours in `data/creatures/`
   (B3) or `data/bosses/` (B6). A module never edits another module's table row to get one; a changed copy of a DD
   row is a new file in the owner's namespace (Morvath's Necrotic Bolt is `skill.morvath.necrotic_bolt`, not an
   edit of `skill.e.necrotic_bolt`).
6. **DD's dungeon run keeps working through the wave.** `RunSession`, `FloorBuilder`, the BSP, `Spawner`,
   `Dressing`, `PlayerBuilder`, DD's content and DD's tests (the golden simulation included) stay green; B7 retires
   them. A module may delete or rewrite DD code or content only when no test outside its own files depends on it;
   otherwise it adds BE's version beside DD's and lists the DD leftover in its status file for B7. A lift moves a
   file with `git mv`, keeping its `class_name` (DD's tests keep finding it), and deletes the source folder once
   empty.
7. **The suite stays green at every commit**: CHECK OK, no new warnings, `TESTS: n passed, 0 failed`, in the
   module's own mirror (`CLAUDE.md`). Each module brings its own tests (section 2) and keeps DD's tests passing.
8. **Shared content tests** (`test_content*.gd`, `test_skills_content.gd`) apply to new content too, except where
   `tests/fakes/be_content.gd` (`BeContent`) scopes a DD-only rule to DD's content: DD's counts, 32-px DCSS art,
   paperdoll layers, type words, condition colours and missile counts pin DD's port only. Every other rule holds for
   BE's content: an id names its file and folder; a definition has a display name; items, skills, conditions and
   passives have a description (one paragraph, a capital, full sentences, **no digits**); a template has a kind and
   shows its kind's description; an enemy kind has lore and a portrait; every skill has effects and an icon,
   validates and describes its effects; every text uses only glyphs the fonts draw. BE world sprites under
   `assets/sprites/` must be 128 × 128.
9. **Determinism** (`CLAUDE.md` rule 3, GDD §18.3): every gameplay draw comes from the stream the GDD names for it
   (section 9.2); the AI and presentation never draw.
10. **Hand-written BE content outside a BE folder** (`data/items`, `data/skills`, `data/passives`, `data/conditions`,
    `data/entities`, `data/stats`) must carry a BE prefix (section 10.1) or be one of `BeContent.BE_IDS`;
    otherwise DD's content tests count it as DD's and fail.

## 2. Ownership

Paths are relative to the project root. `**` means everything below. "Lift" means: move DD's file with `git mv`
(`.uid` with it), keep its `class_name`, then adapt it.

### 2.1 Heroes (B2)

| Kind | Files |
|---|---|
| Code | `scripts/core/heroes/**` (with B0's `CharacterDef`, `AbilityUnlock`, `KitEntry`), `scripts/core/progression/**`, `scripts/core/items/**` (with `items/drops/`: B0's `DropTable`, `DropEntry`, `LootPool`, `LootPoolEntry`; and `items/affixes/`), `scripts/core/skills/**`, `scripts/core/conditions/**` |
| Lifts | `scripts/core/party/` (the 7 lifts → `heroes/`: `PointAllocator`, `FocusBuildDef`, `SkillUnlock`, `MemberBuilder.apply_level` → `LevelUp`, `MemberSkills.book` → `AbilityBook`, `CompanionArchetypeDef.skills_at`; `CompanionBrain.step_away_from` is B3's lift, below), `scripts/core/run/player_builder.gd` → `heroes/hero_builder.gd` (`HeroBuilder`; DD's `PlayerBuilder` keeps working for DD's run), `scripts/core/save/starting_kit.gd` (and `player_profile.gd` once DD's run no longer needs it: a B7 request), `scripts/core/smith/` → `items/affixes/` (`AffixRules`) |
| Passives | in `scripts/core/combat/passives/`: `brand_passive.gd`, `on_hit_condition_passive.gd`, `thorns_passive.gd`, `vampiric_passive.gd` (the §7.12 extensions: `trigger`, `element_filter`, `resist_cap`, Thorns' `condition`, Vampiric's `percent`), new `stat_passive.gd` (`StatPassive`) and `on_kill_passive.gd` (`OnKillPassive`, on `DID_KILL`) |
| Data | `data/characters/`, `data/heroes/` (DD's: retire what the Warden does not use, rule 6), `data/items/`, `data/smith/` → `data/affixes/`, `data/conditions/`, `data/stats/`, `data/config/progression.tres`, `data/config/curve.tres`, `data/config/limits.tres`, the loot pools in `data/drops/` (`pool_*.tres`), the hero skills and the item-use skills in `data/skills/`, the hero, item and affix passives in `data/passives/` |
| Tables | `items.tsv`, `slots.tsv`, `bands.tsv` (the items' power bands; the default split gave it to B3 by mistake), `makes.tsv`, `conditions.tsv`, `spells.tsv`, `properties.tsv`, `elements.tsv`; `tables_items.gd`, `tables_conditions.gd`, `tables_spells.gd`, `tables_properties.gd`, `tables_elements.gd`, new `tables_drops.gd` (B0's empty step) |
| Checks | `scripts/game/checks/checks_heroes.gd` |
| Tests | new `test_heroes_*`, `test_items_*`, `test_skills_*`, `test_conditions_*`, `test_progression_*`, `test_drops_*`; DD's `test_attributes`, `test_boxes`, `test_combat_progression`, `test_conditions_content`, `test_conditions_stun`, `test_gear_quality`, `test_heroes_classes`, `test_heroes_races`, `test_items_equipment`, `test_items_facets`, `test_items_inventory`, `test_items_props`, `test_items_use`, `test_party_lifts`, `test_passives_content`, `test_properties_content`, `test_save_fixtures`, `test_save_kit`, `test_skill_icons`, `test_skills_component`, `test_skills_content`, `test_skills_effects`, `test_skills_effects_new`, `test_skills_integration`, `test_skills_shapes`, `test_skills_targeting`, `test_skills_validator`, `test_spells_circles`; and the content gate `test_content.gd`, `test_content_coverage.gd`, `test_content_defs.gd`, `test_content_tables.gd`, `test_content_text.gd`, `test_content_values.gd` (B2 adjusts their DD pins when it retires DD content; never a rule another module's content relies on) |

### 2.2 Creatures (B3)

| Kind | Files |
|---|---|
| Code | `scripts/core/ai/**`, new `scripts/core/creatures/**` (dispositions, `RoamIdle`, leash, evade, `Flee`, herd alerts, `champions.gd` lifted from `scripts/core/champions/`, deleted once lifted), `scripts/core/entity/**` (`Entity`, `EntityRegistry`, `ItemPiles`, `tall_look.gd`), `scripts/core/defs/entity_template.gd`, `scripts/core/defs/entity_kind_def.gd`, `scripts/core/defs/spawn_table.gd`, `scripts/core/defs/spawn_entry.gd` (§11.7's `min_ring`, groups, followers), `scripts/core/levels/**` except the boss files (`bosses.gd`, `boss_lair.gd`, `boss_room.gd`, `boss_rules.gd`, `boss_theme.gd`: B6's), `scripts/core/world/occupancy.gd` (8 × 8 buckets), new `scripts/core/turns/activity_bubble.gd` (the only `turns/` file B3 owns), `scripts/core/util/pathfinder.gd` (the search window) |
| Lift | `CompanionBrain.step_away_from` (`scripts/core/party/companion_brain.gd`) → `creatures/flee.gd` (`Flee`) |
| Data | `data/entities/` (the 11 kinds with their kinds and stat blocks; DD's stay), `data/behaviors/` and `data/creatures/` (new behaviours: hand-written ones in `data/creatures/`), `data/champions/`, `data/levels/` except `boss_theme_*` and `levels_bosses.tres`, the kinds' drop tables in `data/drops/` (`drops_<kind>.tres`), `data/bodies/`, the creature skills (`skill.creature.*`) and passives (`passive.creature.*`), the biomes' spawn tables (`data/creatures/spawns_<biome>.tres`) |
| Tables | `enemies.tsv`, `families.tsv`, `named.tsv`; `tables_enemies.gd`, `tables_named.gd`, `tables_spawns.gd` |
| Checks | `scripts/game/checks/checks_creatures.gd` |
| Tests | new `test_ai_*`, `test_creatures_*`, `test_levels_*`, `test_bubble_*`; DD's `test_ai_behaviors`, `test_ai_brain`, `test_ai_rounds`, `test_bestiary_mechanics`, `test_champions_core`, `test_champions_run`, `test_enemy_kinds`, `test_enemy_spells`, `test_entities`, `test_hordes_named`, `test_hordes_tables`, `test_levels_core`, `test_tall_monsters` |

### 2.3 World (B4)

| Kind | Files |
|---|---|
| Code | `scripts/core/world/**` except `occupancy.gd`: `world_map.gd`, `entity_factory.gd`, B0's `world_config.gd`, `world_region.gd`, `built_world.gd`, `placed_site.gd`, `quest_slot.gd`, and the new `WorldBuilder` with its steps (`IslandShaper`, `RegionCutter`, `SitePlanner`, `ObstaclePlacer`, `StructureStamper`, `CreaturePlacer`, `LootPlacer`, `BossPlacer`, `WorldValidator`); `scripts/core/dungeon/**` (DD's BSP, `FloorBuilder`, `Spawner`, `Dressing`, `RawMap`, kept until B7); `scripts/core/util/fov.gd` (the 13 × 13 box); in `scripts/core/defs/`: `biome_def.gd`, `biome_entry.gd`, `biome_tiles.gd`, `terrain_def.gd`, B0's `terrain_look.gd`, `set_piece_def.gd`, `set_piece_entry.gd`, `set_piece_cell.gd`, `generator_config.gd`, `dungeon_run_config.gd` |
| Data | `data/world/` (`world.standard`, the set pieces: the camp and the guarded shrine, the chests' and the loot pile's templates), `data/biomes/` (the 3 biomes), `data/dungeon/` (DD's), `data/config/dungeon_basicruins.tres` |
| Tables | `biomes.tsv`, `decorations.tsv`; `tables_biomes.gd`, `tables_decorations.gd` |
| Checks | `scripts/game/checks/checks_world.gd` |
| Tests | new `test_world_*`; DD's `test_biomes`, `test_dressing`, `test_dungeon_floor`, `test_dungeon_gen`, `test_entities_factory`, `test_terrain_prints` (until B7) |

### 2.4 POIs (B5)

| Kind | Files |
|---|---|
| Code | new `scripts/core/pois/**` (with `pois/trade/`; B0's `PoiDef`, `NpcDef`, `TraderDef`, `TraderSupply`), new `scripts/core/quests/**` (B0's `QuestDef`, `QuestDrop`, `QuestSiteRule`, `QuestChampion`, `QuestRules`, `QuestRewardEntry`), new `scripts/core/map/**` (`MapMarkers`, `LairIntel` if B5 keeps it there), `scripts/core/encounters/**` and `scripts/core/market/**` (lift what §18.4 keeps into `pois/` and `pois/trade/`, then delete what DD's run no longer needs: rule 6) |
| Data | `data/pois/` (the PoiDefs and their prop templates and kinds), `data/npcs/`, `data/traders/`, `data/quests/`, `data/encounters/`, `data/market/` |
| Tables | new `tables_quests.gd` (B0's empty step) and, if B5 writes the quests as rows, a new `quests.tsv` |
| Checks | `scripts/game/checks/checks_pois.gd` |
| Tests | new `test_pois_*`, `test_trade_*`, `test_quests_*`, `test_intel_*`, `test_markers_*`; DD's `test_encounters_core`, `test_encounters_run`, `test_market_core`, `test_market_loot` |

### 2.5 Bosses (B6)

| Kind | Files |
|---|---|
| Code | new `scripts/core/bosses/**` (B0's `BossDef`, `BossKitEntry`, `BossPhase`, `StructureDef`, `GuardianEntry`; `BossSpawn`, `Lair`, `Structures`, `BossGate`), new `scripts/core/director/**` (B0's `DirectorRule`, `UndeadRisingRule`; `WorldDirector`), the boss files of `scripts/core/levels/` (`bosses.gd`, `boss_lair.gd`, `boss_room.gd`, `boss_rules.gd`, `boss_theme.gd`: moved into `bosses/` once DD's run no longer needs them, rule 6) |
| Passives | in `scripts/core/combat/passives/`: B0's `death_ward_passive.gd` (`DeathWardPassive`: Second Wind, B2's data, uses it, and B5's fountain calls its `recharge_all` and `spent_count`), new `aura_passive.gd` (`AuraPassive`), `boss_ward_passive.gd` (`BossWardPassive`), `phase_passive.gd` (`PhasePassive`) |
| Data | `data/bosses/` (Morvath, its template, kind, stat block and behaviour), `data/structures/` (the Cursed Graveyard, its template, kind, stat block, rubble), `data/director/`, `data/levels/boss_theme_*.tres` and `levels_bosses.tres` (DD's), Morvath's skills (`skill.morvath.*`), passives (`passive.morvath.*`, `passive.structure.*`) |
| Checks | `scripts/game/checks/checks_bosses.gd` |
| Tests | new `test_bosses_*`, `test_director_*`, `test_structures_*`; DD's `test_levels_bosses`, `test_levels_boss_skills` |

### 2.6 Integration (B7, after the wave)

`scripts/core/run/**` (except `player_builder.gd`, B2's lift), `scripts/core/turns/**` except `activity_bubble.gd`,
`scripts/core/visual/**`, `scripts/game/**` except `checks/`, `scripts/view/**`, `scripts/ui/**`, `scenes/**`,
`data/config/game_config.tres` (the BE roots), `data/audio/`, `data/fx/`, and every DD test not listed above
(`test_turns_*`, `test_run_*`, `test_golden_sim`, `test_core_integration`, `test_integration*`, `test_entities_actions`,
`test_entities_visual`, `test_replay_*`, `test_hud_*`, `test_windows_*`, `test_play_*`, `test_menus_*`, `test_meta_*`,
`test_ui_*`, DD's view tests `test_world_audio`, `test_world_light`, `test_world_view_fx`, `test_world_view_layout`
and `test_world_view_scene` (B4's new `test_world_*` files are B4's), `test_tooltips_*`, `test_levels_ladder`, `test_levels_ui`,
`test_levels_bosses_ui`, `test_encounters_ui`, the juice, audio and feel tests). No wave module edits these.
`WorldSession` must keep the run-level `hooks` registry and the services' signatures below (B7 may give `DeathService`
and `DamageService` a `WorldSession` instead of a `RunSession` at the gate).

### 2.7 Frozen during the wave (B0's, reopened by the gate)

`scripts/core/enums.gd`; `scripts/core/combat/**` except the passive files of 2.1 and 2.5 (B0's `death_context.gd`,
`alert_context.gd` included); `scripts/core/util/**` except `pathfinder.gd` (B3) and `fov.gd` (B4); `scripts/core/defs/**`
except the files of 2.2 and 2.3 (`game_config.gd`, `definition.gd`, `item_def.gd`, `skill_def.gd`, `condition_def.gd`,
`stat_*.gd`, `element_def.gd`, `game_rules.gd`, `level_curve.gd`, `progression_config.gd`, `inventory_limits.gd`,
`player_loadout.gd`, `rarity_palette.gd`, `resistance_entry.gd`, `targeting_profile.gd`, `target_step.gd`,
`body_def.gd`: a module that needs a field there asks B7, or keeps the value in its own class); `scripts/game/db.gd`;
`scripts/game/checks/content_checks.gd`; the table pipeline core (`tools/content/build_tables.gd`, `tables_build.gd`,
`tables_context.gd`, `tables_reader.gd`, `tables_writer.gd`); `tests/fakes/be_content.gd`; `tests/test_contracts_hooks.gd`;
`tests/test_util_*.gd`, `tests/test_combat_*.gd`, `tests/test_evasion.gd` (a module that extends a util or combat
class tests its extension in its own new file and keeps these green); DD's shared configs
`data/config/combat_rules.tres`, `rarity.tres` and `loadout_default.tres`; `project.godot`; `CLAUDE.md`; `docs/`
except each module's status file.

The data classes B0 created in a module's folder belong to that module from now on (additive changes only).

## 3. Hook points

Bands (`HookRegistry`): INTERCEPT −1000, REPLACE −500, MODIFY 0, CLAMP 500, OBSERVE 1000. "Run" hooks are dispatched
on the run's own registry, **`RunSession.hooks`** (B7's `WorldSession` keeps it); the others on a combatant's
`Entity.hooks`. A passive registers on its host through `PassiveDef.grant` (tagged with
`host.passives.source_for(token)`); a module's run-wide rule registers on `run.hooks` from an installer its own code
provides (`Dispositions.install(run)`, `Quests.install(run)`...), which B7's `WorldSession` calls and the module's
tests call themselves.

| Kind (`HookRegistry.`) | On | When | Payload | Bands and users |
|---|---|---|---|---|
| `WILL_DEAL_DAMAGE` (DD) | the attacker | before its outgoing damage resolves | `DamageContext` | MODIFY: damage factors (level, Champion, Mighty, of Slaying) |
| `WILL_TAKE_DAMAGE` (DD) | the victim | after the level gap, before Guard, Armor, resistance | `DamageContext` (`cancel()`) | INTERCEPT: `BossWardPassive` (B6), the evade ward (B3); MODIFY: Guard |
| **`WILL_TAKE_LETHAL`** (B0) | the victim | the hit's final amount (after Armor and resistance) would empty its HP; just before the commit | `DamageContext`: set **`survive_hp`** (the HP it keeps: 1 for a DeathWard, 50 % Max HP for Undying; above the current HP it heals after the commit) and `survived_by` (the ward); never change HP | MODIFY: `DeathWardPassive` (B6; Second Wind's data is B2's). The first ward that sets `survive_hp` wins; later ones see it set |
| `DID_TAKE_DAMAGE` (DD) | the victim | after the commit | `DamageContext` (`lost`) | OBSERVE: Thorns, Frenzy, `PhasePassive` (B6) |
| `DID_DEAL_DAMAGE` (DD) | the attacker | after the victim's observers | `DamageContext` | OBSERVE: Vampiric, brands, on-hit conditions (B2) |
| **`VICTIM_ALERTED`** (B0) | run | the hero's hit (or a cast the victim dodged) reached a living victim, after DD's `EnemyBrain.alert_to`; a damage-over-time tick on a victim that already noticed stops before both; a cancelled or lethal hit alerts nobody | `AlertContext` {`run`, `victim` (may have no brain), `source` (the hero), `request`, `dodged`} | OBSERVE: provocation and group alerts (B3; B3 may also make `EnemyBrain.alert_to` set `provoked`), structure guardians (B6) |
| **`ENTITY_DYING`** (B0) | run | a combatant died: after its DEATH event and the clearing of its conditions, passives, hooks and turn; before any reward | `DeathContext` | MODIFY: `xp` (summons ×0.5, director spawns ×0.5, Illuminated ×1.5: B2's XP rules with B6's director flag), `pays_reward` (a summon: DD's false), `dd_drop` (B2 clears it when the template has a `drop_table`), `quest_credit` |
| **`ENTITY_DIED`** (B0) | run | after the rewards (the kill line, XP and its level-ups, DD's drop, DD's champion and boss hoards); the victim is still registered and on its cell | `DeathContext` | OBSERVE: drops (B2: `DropTable` on `drops:<uid>`), quest kill credit and quest drops (B5), the boss win (`run_end = BOSS_SLAIN`), the boss's crumbling summons and director undead, structure counts and Lair Intel (B6), the run tracker (B7) |
| **`DID_KILL`** (B0) | the killer (alive, not the victim) | right after `ENTITY_DIED` | `DeathContext` | OBSERVE: `OnKillPassive` (Bloodlust, Trophies: B2) |
| `TURN_STARTED` (DD) | a combatant | its start-of-turn tick | the run | OBSERVE: Regen; `AuraPassive` ticks here (B6) |

`DeathContext` (`scripts/core/combat/death_context.gd`): `run`, `victim`, `killer` (the lethal request's attacker,
alive or a corpse: the applier of a tick, the owner of a hazard or reaction; null without one), `request` (the
cause), `is_player`, `cause_text` (the hero's cause of death, set before `ENTITY_DYING`), `xp` (DD's
`Champions.xp_of`, before the hunt rate), `pays_reward`, `dd_drop`, `quest_credit`, `run_end` (an `Enums.RunEnd`),
`killed_by_player()`. `DeathService.requested_end()` keeps the first `run_end` a handler set; `clear_requested_end()`
resets it; B7's turn system reads it to end the round at the boss's death (GDD §18.3 step 4).

## 4. Enums (`scripts/core/enums.gd`, append-only)

| Enum | Values | Notes |
|---|---|---|
| `InteractKind` | DD's NONE 0, CHEST 1, STAIRS_DOWN 3, EXIT 4, ENCOUNTER 5; **TRADER 7, QUEST_GIVER 8, FOUNTAIN 9, CLUE_SITE 10, CAMPFIRE 11, LANDMARK 12, STRUCTURE 13** | DD's three go with DD's run (B7) |
| `RunEnd` | NONE, LEFT_SAVED, DIED, ABANDONED, **BOSS_SLAIN, CORRUPTED** | LEFT_SAVED goes with DD's exit (B7) |
| `VisualKind` | DD's 23, then **ANNOUNCE, CONVERT** | `VisualEvent.announce(id, text)`, `VisualEvent.convert_beat(old_id, new_id, cell)` |
| `Terrain` | **ROCK 0, GROUND 1, TREE 2, BUSH 3, WATER 4** | GDD §10.5; ROCK and GROUND are DD's wall and floor bytes |
| `Gate` | NONE, INVULNERABLE_UNTIL, ABSENT_UNTIL | GDD §12.3 |
| `Mode` | STANDARD, EXPERT | indexes `GameConfig.worlds` |
| `Disposition` | HOSTILE, PASSIVE, TIMID, SKITTISH | GDD §11.1 |
| `PoiKind` | TRADER, QUEST_GIVER, FOUNTAIN, CLUE_SITE, CAMPFIRE, LANDMARK | `PoiDef.kind` |
| `SiteKind` | CAMP, LAIR, STRUCTURE, CLUE_SITE, TRADER, QUEST_GIVER, QUEST_SITE, FOUNTAIN, BIG_CHEST, SHRINE, CHEST, MIMIC | step 3's order (GDD §10.11), then the loot step; indexes `WorldConfig.spacing_same` and `region_caps` |
| `QuestGoal` | KILL_KIND, KILL_FAMILY, COLLECT, SLAY_CHAMPION, SCOUT | GDD §13.3 |
| `QuestState` | AVAILABLE, ACTIVE, READY, DONE | GDD §13.3 |
| `QuestReward` | RARE_PLUS, CHOICE_OF_THREE | GDD §13.3 |
| `HuntStyle` | SWARM, FORTRESS, GREED, SPREAD | GDD §12.1 |
| `WakeRule` | ON_SIGHT, ON_SIGHT_OR_HIT, ON_HIT_OR_HOARD, ON_MANIFEST | `BossDef.wake_rule` |
| `ObstacleLayout` | SCATTER, CLUMPS, ROWS | `BiomeDef.obstacle_layout` (DD's `BiomeDef.Layout` stays for DD's rooms) |
| `MapMemory` | NONE, IN_VIEW, ONCE_SEEN | `EntityTemplate.map_memory` |
| `MapCategory` | NONE, HUNT, QUESTS, TRADERS, FOUNTAINS, CHESTS, REGIONS | GDD §14.2 |
| `ShadowSize` | NONE, S, M, L | `EntityTemplate.shadow` |
| `IdleAnim` | NONE, BREATHE, FLOAT, BOSS | `EntityTemplate.idle` |
| `HeroResource` | MANA, ENERGY | `CharacterDef.resource` |
| `WardRecharge` | FOUNTAIN, NEVER | `DeathWardPassive.recharge` |
| `FountainState` | READY, COOLING, SCORCHED | B5's fountain state; C4's icon |

## 5. Entity and EntityTemplate fields

Every default leaves DD's run as it was: nothing in DD reads them. B3 owns both files from now on.

**`Entity`** (`scripts/core/entity/entity.gd`), runtime state:

| Field | Type, default | Set by | Meaning (GDD) |
|---|---|---|---|
| `disposition` | int, HOSTILE | B3 (at spawn, from the behaviour) | §11.1 |
| `provoked` | bool, false | B3 | §11.1; kept in step with `EnemyBrain` |
| `home` | Vector2i, `Entity.NO_CELL` (−1, −1) | B3 / B4 at spawn | §11.3 |
| `roam_radius` | int, 0 | B3 / B4 / B6 (guardians 2) | §11.3 |
| `leash` | int, −1 (none) | B3 / B4 / B6 (guardians 8, Living Armor 6) | §11.3 |
| `roam_counter` | int, 0 | B3 | §11.3: hash(world seed, id, counter) |
| `evading`, `evade_stuck` | bool, int | B3 | §11.3 |
| `group_id` | int, 0 | B3 / B4 (the leader's id) | §11.1 group alerts |
| `ward_id` | int, 0 | B4 / B6 (the guarded structure or chest's id) | §11.4 |
| `director_spawn`, `director_hunter` | bool | B6 | §12.5, §12.7 |
| `illuminated` | bool | (M3b) | §11.9 |
| `structure_def` | `StructureDef`, null | B6 (B4 spawns) | §12.3; `is_structure()` |
| `boss_def` | `BossDef`, null | B6 | §12 (DD's `boss: BossRoom` stays for DD) |
| `poi_def` | `PoiDef`, null | B4 at spawn / B5 | §13; `is_poi()`; the POI's runtime state lives in B5's `Pois`, keyed by entity id |
| `passive_state` | Dictionary | stateful passives (B6's `DeathWardPassive`, B2's Trophies) | §7.12, §9.8: keyed by the passive's id |

Kept from DD: `level`, `rank`, `lurking`, `purse`, `is_summon`, `summoner_id`, `seen`, `champion`, `boss`,
`hazard`, `encounter`. Phase A had already removed the companion, member and pet fields; none was left.

**`EntityTemplate`** (`scripts/core/defs/entity_template.gd`), GDD §18.6 "EntityTemplate additions":

| Group | Fields (defaults) |
|---|---|
| AI | `roam_radius` 6, `roam_pause` (2, 6), `leash` 14 (−1 = none), `hearing` 2; DD's `aggro_range` (default 12: BE content sets 7) |
| Loot | `drop_table: DropTable` (null = DD's `drop_item` / `drop_count`) |
| Map | `map_icon: Texture2D`, `map_memory` NONE, `map_category` NONE, `hunt_for: Array[StringName]` (boss ids) |
| Conversion | `illuminated: EntityTemplate` (null) |
| Look | `shadow` NONE, `plate` false, `idle` NONE, `flips` false, `icon_crop: Rect2i` (empty), `body_family: StringName` (§18.6's `body`; `Entity.body` is the hero's BodyDef), `remains: Texture2D` |

## 6. WorldMap (`scripts/core/world/world_map.gd`, class `WorldMap`, was DD's `DungeonFloor`)

`DungeonFloor` became `WorldMap` (with `Occupancy` and `EntityFactory`, now in `scripts/core/world/`); every reference
was renamed. DD's `FloorBuilder` still builds it. Additions (B0; B4 owns them now):

| Member | Meaning |
|---|---|
| `terrain` (bytes) | an `Enums.Terrain` per cell; `TERRAIN_WALL` = ROCK, `TERRAIN_FLOOR` = GROUND |
| `terrain_at(c) -> int` | ROCK out of bounds |
| `is_walkable(c)` | GROUND only (as DD) |
| `terrain_blocks_sight(c)` | ROCK, TREE and out of bounds (DD's walls are ROCK; BUSH and WATER never block) |
| `region_index` (bytes), `NO_REGION` 255 | a region per land cell; the sea and DD floors have none |
| `regions: Array[WorldRegion]` | `WorldRegion` {`id`, `ring`, `sector`, `biome`, `display_name`, `prefix`, `exclusive`, `land_cells`, `open_cells`, `mid_bearing`, `level_band`, `label_anchor`, `discovered`} (GDD §10.3) |
| `region_index_at(c)`, `region_of(c)`, `ring_of(c)`, `is_land(c)` | the region layer |
| `biome_index` (DD's, `PackedInt32Array`), `biomes`, `biome_at(c)`, `biome_index_at(c)`, `biome_of(c)` | the biome layer (a structure patch relabels `biome_index` only) |
| `center` | the campfire's cell |
| `VIEW_RADIUS` 6, `view_box_around(origin, radius) -> Rect2i` | the hero's 13 × 13 field-of-view box, clipped (GDD §18.8) |
| `apply_view_box(box, mask) -> Array[Entity]` | `mask` is box-local row-major; clears `visible` in the previous `view_box`, writes the new one, ORs `explored`, marks entities seen (lurkers excepted) and returns the first-seen ones in row-major order (for `MapMarkers.note_seen`). A working reference implementation; `Fov.compute_box` (B4) feeds it |
| `view_box` | the last box applied |

DD's `apply_view(mask)`, `rooms`, `spawn`, `exit`, `stairs`, `hoard_cell`, `encounter`, `boss` stay for DD's run.

## 7. Data classes (GDD §18.6)

All are `Resource`s with exported typed fields and `##` docs; a few have trivial accessors. Content files are named
after their ids (section 10). The `Definition` ones are indexed by `DB` like any definition; `DB` gained the lookups
`character(id)`, `hunt_boss(id)`, `world_config(id)`, `quest(id)` and `poi(id)`. `GameConfig` gained the BE roots
`characters`, `hunt_bosses`, `worlds` (indexed by `Enums.Mode`), `quests` (QuestRules) and `trader` (TraderDef), empty
until B7 fills `game_config.tres`.

| Class | File | Owner | Fields from |
|---|---|---|---|
| `CharacterDef` (Definition) | `scripts/core/heroes/character_def.gd` | B2 | §18.6 "CharacterDef", §5, §5.1 (`selection_line`), plus `template` (the hero's EntityTemplate) and `selectable` (M3a locks the Ranger and the Pyromancer) |
| `AbilityUnlock` | `scripts/core/heroes/ability_unlock.gd` | B2 | §18.6 {level, skill, passive}; `is_valid()` (exactly one) |
| `KitEntry` | `scripts/core/heroes/kit_entry.gd` | B2 | §18.6 {item, count, equip} |
| `WorldConfig` (Definition) | `scripts/core/world/world_config.gd` | B4 | §18.6 "WorldConfig"; §10.1-10.12 (grid, coast, rings, bands, sectors, densities, site counts per ring, footprints, spacing, region caps, validation floors, attempts), §3 (clock), §4.10 (`bubble_radius`), §6.6 (`hunt_xp_rate`), §12 (`boss_level`, `director_speed`); per-ring arrays are indexed by ring, per-site arrays by `Enums.SiteKind` |
| `BiomeDef` additions | `scripts/core/defs/biome_def.gd` | B4 | §10.4 "BiomeDef additions": `ring_weights`, `obstacle_layout`, `obstacle_share`, `obstacle_mix` (TREE/ROCK/BUSH), `clump_size`, `water_bodies`, `water_size`, `looks` (one `TerrainLook` per terrain id), `allowed_sites` (§10.4's "POI rules" as `Enums.SiteKind` values), `exclusive_boss` (a boss id), `name_nouns`; §17: `ambience`, `music`, `footsteps`, `weather` (ids; the game layer resolves them); `is_exclusive()`, `look_of(t)` |
| `TerrainLook` | `scripts/core/defs/terrain_look.gd` | B4 | §17, §18.6 `looks`: `terrain`, `atlas`, `atlas_coords`, `marks`, `map_color`, `shore_color` |
| `BossDef` (Definition) | `scripts/core/bosses/boss_def.gd` | B6 | §12.2 "BossDef" (Identity, Lines, Clock, World, Fight, Escalation) under §12.2's names, Expert twins as `expert_*` fields (`level_for(mode)`, `max_turns_for(mode)`, `structure_count_for(mode)`); `clue_sites: Array[PoiDef]`; `victory_line` (the banner's subline); plumbing of §18.6: `template`, `music_bed`, `music_layers`, `battle_stem`, `roar_cue`, `death_cue`, `cues`, `storm`, `backdrop` (ids). The lair's placement and layout are `WorldConfig`'s (§10.8 is the same for every boss); `hoard_chests` (Pyraxis) only |
| `BossKitEntry` | `scripts/core/bosses/boss_kit_entry.gd` | B6 | §12.2 {skill, phases (bit mask), when: `hero_within`, `hero_adjacent`, `hero_at_least`, `landing_in_leash`; `windup_turns`, `cooldown_by_phase`, `max_summons`} |
| `BossPhase` | `scripts/core/bosses/boss_phase.gd` | B6 | §12.2 {`phase_name`, `hp_at_or_below`, `banner`, `log_line`, `add_entries`, `remove_entries`, `stat_changes`, `add_passives`, `remove_passives`, `on_enter` (a key), `on_enter_count`} |
| `StructureDef` (Definition) | `scripts/core/bosses/structure_def.gd` | B6 | §18.6, §12.3: `template`, `aura`, `guardians`, `rubble`, `banner`, `hunt_for`, `hp_factor` 4, `aura_line`, `gate_line`, `gold_kills` 2, `elite_rolls` 1, `intel` 1. DD's set-piece class is now **`SetPieceDef`** (with `SetPieceEntry`, `SetPieceCell`; DD's shrine is `setpiece.shrine`) |
| `GuardianEntry` | `scripts/core/bosses/guardian_entry.gd` | B6 | §18.6 {kind (`template`), count} |
| `DirectorRule` (Definition) | `scripts/core/director/director_rule.gd` | B6 | §12.5: `rule_name`, `can_suspend` |
| `UndeadRisingRule` | `scripts/core/director/undead_rising_rule.gd` | B6 | §18.6, §12.7: `periods[6]`, `sizes[6]`, `per_structure`, `cap_base`, `cap_per_stage`, `level_offsets[6]`, `level_cap`, the mix (`skeleton`, `zombie`, `wraith`, `wraith_from_stage`), `hunt_from_stage`, `xp_percent`, `gold_percent`, `hunt_cap` 16, `hunt_radius` 30, `repick_every` 10, `far_step_beyond` 7, `seed_distance`, `member_radius`, `phase_two_raise`, `phase_two_level`. Skipped (other bosses, M3b): `HardenedScalesRule`, `GreedRaidRule`, `ScorchRule`, `TendrilRule`, `ConversionMap` |
| `DropTable` (Definition) | `scripts/core/items/drops/drop_table.gd` | B2 | §9.13: `gold_chance`, `gold_kills`, `gear_chance` (−1 = rank), `gear_set` (&"" = rank), `gear_rolls`, `entries` |
| `DropEntry` | `scripts/core/items/drops/drop_entry.gd` | B2 | §9.13 {item, pool, chance, `min_count`, `max_count`, group} (`min`/`max` are GDScript globals) |
| `LootPool` (Definition), `LootPoolEntry` | `scripts/core/items/drops/loot_pool.gd`, `loot_pool_entry.gd` | B2 | §9.12-9.13: `rows` {item, weight, `min_count`, `max_count`} |
| `PoiDef` (Definition) | `scripts/core/pois/poi_def.gd` | B5 | §18.6, §13.1: `kind`, `template`, `window_title`, `window_text`, `act_label`, `chip_label`, `discovery_line`; fountain {`restore_fraction`, `cleanse`, `cooldown` 150, looks}; clue site {`clue_boss` (an id), `clue_ring`, `story_line`, `intel`, `xp_kills`, `inspected_texture`}; landmark {`blocks_sight`, `arrival_line`, `bump_line`}; campfire {`rest_heal_fraction`, `rest_radius`}; `trader`, `npc` |
| `NpcDef` (Definition) | `scripts/core/pois/npc_def.gd` | B5 | §13.2: `names`, `name_format`, `template`, `portrait`, `preferred_biomes`, `min_ring`, `closing_line`, `discovery_line` |
| `TraderDef` (Definition), `TraderSupply` | `scripts/core/pois/trade/trader_def.gd`, `trader_supply.gd` | B5 | §18.6, §13.6: `names` (6) and `possessives`, `ware_slots`, `favored_slots`, `markup`, `jitter`, `gear_weights`, `sell_rate`, `valuable_sell_rate`, `supplies` {item, stock, price}, `rumor_price`, `restock_count`, `buyback_size`, lines |
| `QuestDef` (Definition) | `scripts/core/quests/quest_def.gd` | B5 | §13.3 "QuestDef": `giver`, `rings`, `goal`, the target per goal (`target_kind`, `target_family`, `target_item`, `target_landmark`), `amount`, `quest_drop`, `site_rule`, `champion`, `is_clue`, `reward_xp_kills`, `reward_gold_kills`, `reward_item`, `requires_regions`, `weight`, texts (`offer`, `task`, `hint`, `ready_line`, `turn_in`, `done_line`) |
| `QuestDrop`, `QuestSiteRule`, `QuestChampion` | `scripts/core/quests/` | B5 | §13.3 `quest_drop`, `site_rule`, `champion` |
| `QuestRules` (Definition), `QuestRewardEntry` | `scripts/core/quests/quest_rules.gd`, `quest_reward_entry.gd` | B5 | §13.3 "Rewards" (the reward entries per ring), §13.4 (slots, clue count, redraws), §20.3 (`fixed_quests`: M3a's slots), the RARE_PLUS and CHOICE weights |
| `DeathWardPassive` (PassiveDef) | `scripts/core/combat/passives/death_ward_passive.gd` | B6 | §7.12: `charges`, `recharge`, `revive_fraction`, `requires_structure`, `cleanse_on_save`, `popup_text`, `save_line`; static `recharge_all(host) -> int`, `spent_count(host) -> int` (stubs returning 0; B6 implements, B5 calls) |

## 8. DB check plug-ins (GDD §18.9 "Content")

`DB` (`scripts/game/db.gd`, frozen) holds one instance of each module's `ContentChecks` subclass
(`scripts/game/checks/content_checks.gd`) and calls:

- `check(res: Resource) -> PackedStringArray` for every resource it loads (and in `DB.check(res)`), after DD's own
  rules: each message is a content error of that resource;
- `check_content(db: Node) -> PackedStringArray` once after every resource passed, with the DB node that loaded the
  content (use `db.get_def`, `db.all`; never the autoload): each message is reported under `module_name()`.

| Plug-in | Class | Owner | Rules to write (GDD §18.9) |
|---|---|---|---|
| `checks_heroes.gd` | `ChecksHeroes` | B2 | characters (4-8 abilities, exactly one of skill or passive, non-decreasing levels, one at level 1), hero abilities in §8.10's bands (cooldowns only warn: `push_warning`, not a problem), ranges ≤ 6, items, affixes, drop tables and pools resolve, conditions |
| `checks_creatures.gd` | `ChecksCreatures` | B3 | creature templates (AI, map, look fields; `drop_table` resolves), behaviours, spawn tables, champions |
| `checks_world.gd` | `ChecksWorld` | B4 | `WorldConfig` arrays per ring, biome looks per terrain id, ring weights, set pieces, 128-px tiles |
| `checks_pois.gd` | `ChecksPois` | B5 | PoiDefs per kind, NpcDefs, `TraderDef.names` (6 with possessives), quests resolve, `QuestRules` |
| `checks_bosses.gd` | `ChecksBosses` | B6 | every BossDef resolves its biome, structure, kit, phases and rules; StructureDefs; director arrays (6 stages) |

A plug-in skips resources that are not its module's, never calls `push_error`, and keeps `check_content` true on any
subset of the content (tests load scratch folders): check what is there, never require a given id.

## 9. The WorldBuilder's output (`BuiltWorld`)

`scripts/core/world/built_world.gd` (with `placed_site.gd` and `quest_slot.gd`), owned by B4. The WorldBuilder hands
one to the session; B5 and B6 build their runtime state from it without calling each other or the builder.

| `BuiltWorld` field | Meaning |
|---|---|
| `map: WorldMap` | terrain, regions, biomes, occupancy |
| `registry: EntityRegistry` | every spawned entity, in spawn order |
| `run_seed`, `attempt` | the seed that built it (after re-seeds, GDD §10.12) and the attempt that passed |
| `mode`, `config: WorldConfig`, `boss: BossDef` | what was built |
| `camp_cell`, `hero_start`, `lair_cell`, `boss_bearing`, `exclusive_region` | the fixed points |
| `boss_id` | the boss's entity (0 under ABSENT_UNTIL) |
| `sites: Array[PlacedSite]` | every site in placement order; `sites_of(kind)`, `structure_ids()` |
| `quest_slots: Array[QuestSlot]` | slot order (camp, R1, R1, R2, R2, R3) |
| `world_hash` | the determinism pin (B4's validator) |

`PlacedSite`: `kind` (`Enums.SiteKind`), `cell`, `ring`, `region`, `def_id` (the PoiDef, StructureDef, SetPieceDef or
chest template it came from), `entity_id` (its main entity), `member_ids` (guardians, a guard, the camp's props),
`index` (its order within its kind: trader i, fountain i), `display_name` (B5 may fill it).

`QuestSlot`: `ring`, `quest: QuestDef`, `giver_id`, `giver_name`, `site_cell` ((−1, −1) = none), `site_id`.

### 9.1 Who does what around the build

| Step (GDD §10.11) | Module | Notes |
|---|---|---|
| 0-9 build and validate | B4 | spawns every entity through `EntityFactory`; sets `Entity.home`, `roam_radius`, `leash`, `group_id`, `ward_id`, `poi_def`, `structure_def` on what it places |
| 3a quest selection | B4 calls B5 | M3a: B4 reads `QuestRules.fixed_quests` in slot order (no draw). M3b's weighted draw is B5's (`quests/`), a pure function B4 calls on the `quests` stream. Giver names are drawn on `quests` by B4 (`NpcDef.names`) |
| 5 traders | B4 places, B5 stocks | a trader's name, then its stock, roll on `trade:<i>:0` when B5 builds the trade state from the TRADER sites (`index` = i); no other stream moves |
| 6 creatures | B4 places with B3's rules | B4 calls B3's spawn-table pick, level and group helpers; champions roll on `spawn` |
| 7 loot | B4 places, B2 rolls | contents on `loot` (rarity, base) and `props` (affixes), through B2's item rolls |
| 8 boss | B4 places, B6 builds | B4 spawns the boss from `BossDef.template` at `lair_cell` (none under ABSENT_UNTIL) and the structures from `StructureDef`; B6's `BossSpawn` and `Structures` take them over from the sites |

### 9.2 Streams (GDD §18.3)

`boss` (step 0 draw 1, step 8), `terrain`, `regions`, `sites`, `obstacles`, `structures`, `spawn`, `loot` (B4);
`quests` (selection, giver names); `props` (affixes, B2); `trade:<i>:<stage>` (B5); `director` (B6); `combat`,
`dodge` (DD); `drops:<uid>` (B2, keyed by the victim's uid); `quest:<quest id>` (B5, rewards); `<stream>#k` for the
retries (B4). Stream names are constants in the module that draws them; `SeedService` (frozen) builds any name.

## 10. Content id registry (M3a)

DD's convention: the file is the id with dots turned into underscores (`skill.morvath.dark_blast` →
`skill_morvath_dark_blast.tres`), in the type's folder. Every template has a kind (`kind.<name>`) whose description it
shows, and a combatant a stat block (`statblock.<name>`), in the same folder unless noted. "DD" marks an existing id
the module reuses as it is.

### 10.1 BE namespaces

BE-only folders: `data/characters`, `bosses`, `world`, `biomes`, `structures`, `director`, `drops`, `pois`, `npcs`,
`traders`, `quests`, `affixes`, `creatures`. BE id prefixes in DD's folders: `gear.`, `consumable.`, `food.`,
`valuable.`, `questitem.`, `skill.warden.`, `skill.creature.`, `skill.morvath.`, `skill.use.`, `passive.warden.`,
`passive.creature.`, `passive.morvath.`, `passive.structure.`, `passive.affix.`, `passive.use.`. GDD-named BE ids in
DD's namespaces: the conditions `cond.nourished`, `cond.chilled`, `cond.evading` (`cond.illuminated` M3b), and the 11
creature kinds below with their `kind.*` and `statblock.*`. `tests/fakes/be_content.gd` lists them all.

### 10.2 Heroes (B2)

| Content | Id | File |
|---|---|---|
| The Warden | `character.warden` | `data/characters/character_warden.tres` |
| Its hero template, kind | `player.warden`, `kind.warden` | `data/characters/player_warden.tres`, `kind_warden.tres` |
| Focus Bulwark (STR 2 : DEX 1 : VIT 2) | `focus.bulwark` (DD) | `data/heroes/focus_bulwark.tres` |
| Shield Bash (L1) | `skill.warden.shield_bash` | `data/skills/skill_warden_shield_bash.tres` |
| Bloodthirst (L3, passive) | `passive.warden.bloodthirst` | `data/passives/passive_warden_bloodthirst.tres` |
| Charge (L5) | `skill.warden.charge` | `data/skills/skill_warden_charge.tres` |
| Second Wind (L8, passive; a `DeathWardPassive`) | `passive.warden.second_wind` | `data/passives/passive_warden_second_wind.tres` |
| Cleave (L11) | `skill.warden.cleave` | `data/skills/skill_warden_cleave.tres` |
| Basic attacks | `skill.swordbasic`, `skill.macebasic`, `skill.shoot`, `skill.fists` (DD) | `data/skills/` |
| Gold (the purse's coin) | `item.gold` (DD) | `data/items/item_gold.tres` |

The Ranger (`character.ranger`) and the Pyromancer (`character.pyromancer`) are M3b; M3a may ship them as locked
`CharacterDef`s (`selectable` false) for the Selection screen.

### 10.3 Items, affixes, conditions, pools (B2)

| Content | Ids (files in `data/items/` unless noted) |
|---|---|
| 10 gear types | `gear.sword`, `gear.round_shield`, `gear.scale_mail`, `gear.short_bow`, `gear.leather_armor`, `gear.cloak`, `gear.magic_staff`, `gear.robe`, `gear.wizard_hat`, `gear.mace` |
| 5 consumables | `consumable.health_potion`, `consumable.energy_tonic` (named after the character's resource), `consumable.potion_of_curing`, `consumable.scroll_of_recall`, `consumable.respec_potion` |
| 3 foods | `food.bread`, `food.cheese`, `food.raw_meat` |
| Other loot | `valuable.coin_sack`, `questitem.grave_dust` |
| Item-use skills (when an item needs its own) | `skill.use.<name>` in `data/skills/` (the Scroll of Recall: `skill.use.recall`) |
| 12 affixes (`data/affixes/`) | `affix.sharp`, `affix.mighty`, `affix.vampiric`, `affix.arcane`, `affix.sturdy`, `affix.guarding`, `affix.warded`, `affix.of_the_bear`, `affix.of_the_fox`, `affix.of_the_ox`, `affix.of_vigor`, `affix.of_thorns`; their passives `passive.affix.<name>` in `data/passives/`; the rules `affix.rules` (`data/affixes/affix_rules.tres`) |
| New conditions (`data/conditions/`, rows of `conditions.tsv`) | `cond.nourished` (food), `cond.chilled` (no M3a source), `cond.evading` (B3's evade marker: no decay, not harmful) |
| DD conditions M3a uses | `cond.stunned`, `cond.might`, `cond.weakened`, `cond.poisoned`, `cond.slowed`, `cond.enraged`, `cond.burn` |
| Loot pools (`data/drops/`) | `pool.supplies` (chest supply rolls), `pool.rations` (Bread 60, Cheese 40) |

DD's `item.healthpotion`, `it.bread`, `it.potion_of_mana`... stay DD's: BE's items are new ids, so DD's run and its
pins never move (rule 6).

### 10.4 Creatures (B3)

| Kind | Template · kind · stat block (`data/entities/`) | Drop table (`data/drops/`) |
|---|---|---|
| Wild Boar | `enemy.wild_boar` · `kind.wild_boar` · `statblock.wild_boar` | `drops.wild_boar` |
| Stag | `enemy.stag` | `drops.stag` |
| Coin Goblin | `enemy.coin_goblin` | `drops.coin_goblin` |
| Giant Rat | `enemy.giant_rat` | `drops.giant_rat` |
| Rat King | `enemy.rat_king` | `drops.rat_king` |
| Owlbear | `enemy.owlbear` | `drops.owlbear` |
| Ogre Brute | `enemy.ogre_brute` | `drops.ogre_brute` |
| Living Armor | `enemy.living_armor` | `drops.living_armor` |
| Shadow Wraith | **`enemy.shadow_wraith_be`** (DD's `enemy.shadow_wraith` is a different, DD kind its run spawns) | `drops.shadow_wraith` |
| Skeleton Spearman | `enemy.skeleton_spearman` | `drops.skeleton_spearman` |
| Zombie | `enemy.zombie` | `drops.zombie` |

Each kind's `kind.<name>` and `statblock.<name>` follow its template's name. Skills: DD's `skill.e.*` rows where
§11.6's numbers match them (`gore`, `horn_charge`, `strike`, `bite`, `venom_bite`, `maul`, `enrage`, `slam`, `slash`,
`draining_touch`, `thrust`, `grave_touch`); new or changed ones are `skill.creature.<name>`: at least
`skill.creature.spear_reach` (the Skeleton Spearman) and `skill.creature.summon_vermin` (summons `enemy.giant_rat`).
Body passives `passive.creature.<name>`. Behaviours (no id): `data/creatures/behavior_<name>.tres`. Spawn tables:
`data/creatures/spawns_heartland_meadow.tres`, `spawns_whispering_woods.tres`, `spawns_necropolis.tres`. Champions:
DD's `data/champions/` (`champions.rules`, the powers), adapted by B3.

### 10.5 World (B4)

| Content | Id | File |
|---|---|---|
| Standard WorldConfig | `world.standard` | `data/world/world_standard.tres` |
| Heartland Meadow | `biome.heartland_meadow` | `data/biomes/biome_heartland_meadow.tres` |
| Whispering Woods | `biome.whispering_woods` | `data/biomes/biome_whispering_woods.tres` |
| The Necropolis (Morvath's exclusive biome) | `biome.necropolis` | `data/biomes/biome_necropolis.tres` |
| The Hunter's Camp set piece | `setpiece.hunters_camp` | `data/world/setpiece_hunters_camp.tres` |
| The guarded shrine set piece | `setpiece.guarded_shrine` | `data/world/setpiece_guarded_shrine.tres` |
| Chest, big chest (templates; kinds `kind.chest_standard`, `kind.chest_big`) | `chest.standard`, `chest.big` | `data/world/` |
| The loot pile (template; kind `kind.pile_loot`) | `pile.loot` | `data/world/pile_loot.tres` |

DD's `setpiece.shrine`, `terrain.floor`, `terrain.wall` and the `biome.*` of `data/dungeon/` stay DD's.

### 10.6 POIs and quests (B5)

| Content | Id | File (`data/pois/` unless noted) |
|---|---|---|
| Trader (every trader, the camp's included) | `poi.trader` | `poi_trader.tres` |
| Fountain (the Hunter's Spring included) | `poi.fountain` | `poi_fountain.tres` |
| The campfire | `poi.campfire` | `poi_campfire.tres` |
| Clue site R1, R2, R3 (Morvath) | `poi.clue_desecrated_shrine`, `poi.clue_open_grave`, `poi.clue_bone_cairn` | `poi_clue_*.tres` |
| Expert clue site (M3b) | `poi.clue_shattered_phylactery` | — |
| SCOUT landmark: Tamsin's Camp (The Missing Scout) | `poi.landmark_tamsins_camp` | `poi_landmark_tamsins_camp.tres` |
| SCOUT landmark: the Old Watchstone (The Elder's Fear, M3b) | `poi.landmark_old_watchstone` | — |
| Quest givers (one PoiDef per look) | `poi.giver_elder_maren`, `poi.giver_huntmaster`, `poi.giver_priestess` | `poi_giver_*.tres` |
| Prop templates and kinds | `poiprop.<name>` with `poikind.<name>`: `trader`, `fountain`, `campfire`, `desecrated_shrine`, `open_grave`, `bone_cairn`, `tamsins_camp`, `elder_maren`, `huntmaster`, `priestess` | `poiprop_*.tres`, `poikind_*.tres` |
| NPCs | `npc.elder_maren`, `npc.huntmaster`, `npc.priestess` (`npc.old_miner` M3b) | `data/npcs/npc_*.tres` |
| The trader's names and stock | `trader.standard` | `data/traders/trader_standard.tres` |
| Quest rules (slots, rewards, M3a's fixed slots) | `quest.rules` | `data/quests/quest_rules.tres` |
| Meat for the Camp (camp; Elder) | `quest.meat_for_the_camp` | `data/quests/quest_meat_for_the_camp.tres` |
| Goblin Purses (R1; Priestess) | `quest.goblin_purses` | `data/quests/quest_goblin_purses.tres` |
| The Rat King's Court (R1; Huntmaster) | `quest.rat_kings_court` | `data/quests/quest_rat_kings_court.tres` |
| Thin the Owlbears (R2; Huntmaster) | `quest.thin_owlbears` | `data/quests/quest_thin_owlbears.tres` |
| The Missing Scout (R2, clue; Huntmaster) | `quest.missing_scout` | `data/quests/quest_missing_scout.tres` |
| Proof of the Shadow (R3, clue; Priestess) | `quest.proof_of_the_shadow` | `data/quests/quest_proof_of_the_shadow.tres` |

### 10.7 The boss (B6)

| Content | Id | File |
|---|---|---|
| Morvath, the Lich King | `boss.morvath` | `data/bosses/boss_morvath.tres` |
| Its template, kind, stat block | `enemy.morvath`, `kind.morvath`, `statblock.morvath` | `data/bosses/` |
| Its behaviour (no id) | — | `data/bosses/behavior_morvath.tres` |
| Kit | `skill.morvath.dark_ascension`, `skill.morvath.raise_skeletons` (summons `enemy.skeleton_spearman` at Minion rank), `skill.morvath.necrotic_bolt`, `skill.morvath.dark_blast` (phase 2), `skill.morvath.grave_step`, `skill.morvath.grave_touch` (basic) | `data/skills/skill_morvath_*.tres` |
| Its passives (phase 2, ...) | `passive.morvath.<name>` (Undying, M3b: `passive.morvath.undying`) | `data/passives/` |
| The Cursed Graveyard | `structure.cursed_graveyard` | `data/structures/structure_cursed_graveyard.tres` |
| Its template, kind, stat block | `enemy.cursed_graveyard`, `kind.cursed_graveyard`, `statblock.cursed_graveyard` | `data/structures/` |
| Its rubble (template, kind) | `prop.graveyard_rubble`, `kind.graveyard_rubble` | `data/structures/` |
| Grave Rot (its aura) | `passive.structure.grave_rot` | `data/passives/passive_structure_grave_rot.tres` |
| Undead Rising | `director.morvath_undead_rising` | `data/director/director_morvath_undead_rising.tres` |

## 11. Table pipeline ownership

| Table | Builder | Owner |
|---|---|---|
| `elements.tsv` | `tables_elements.gd` | B2 |
| `conditions.tsv` | `tables_conditions.gd` | B2 |
| `spells.tsv` | `tables_spells.gd` | B2 (other modules' skills are new files, rule 5) |
| `properties.tsv` | `tables_properties.gd` | B2 |
| `items.tsv`, `slots.tsv`, `bands.tsv`, `makes.tsv` | `tables_items.gd` | B2 |
| (new) drop tables and pools | `tables_drops.gd` (B0's empty step, after the items, before the enemy kinds) | B2 |
| `enemies.tsv`, `families.tsv` | `tables_enemies.gd` | B3 |
| `named.tsv` | `tables_named.gd` | B3 |
| the pools of kinds (spawn tables, bestiary) | `tables_spawns.gd` | B3 |
| `biomes.tsv` | `tables_biomes.gd` | B4 |
| `decorations.tsv` | `tables_decorations.gd` | B4 |
| (new) quests | `tables_quests.gd` (B0's empty step, last) | B5 |
| pipeline core: `build_tables.gd`, `tables_build.gd`, `tables_context.gd`, `tables_reader.gd`, `tables_writer.gd`, `tools/content/tables/README.md` | — | frozen (B0) |

A module that regenerates its tables runs `build_tables.gd` in its mirror and copies back only its own outputs;
`test_content_tables.gd`'s drift check must stay clean. The tables' `README.md` is frozen: a module documents a new
column or table in its status file, and B7 merges the notes into the README at the gate.

## 12. What B0 changed

- `DungeonFloor` → `WorldMap`, `scripts/core/dungeon/{dungeon_floor, occupancy, entity_factory}.gd` →
  `scripts/core/world/{world_map, occupancy, entity_factory}.gd` (`git mv`, `.uid` files moved), every reference
  renamed (127 files). DD's BSP, `FloorBuilder`, `Spawner`, `Dressing` and `RawMap` stay in `scripts/core/dungeon/`.
- DD's set-piece `StructureDef` → `SetPieceDef` (`SetPieceEntry`, `SetPieceCell`; files `set_piece_*.gd`), its shrine
  `structure.shrine` → `setpiece.shrine` (`data/dungeon/setpiece_shrine.tres`).
- The enums, `VisualEvent.seen`, `announce` and `convert_beat`; the `Entity`, `EntityTemplate`, `WorldMap` and
  `BiomeDef` additions; the data classes; `GameConfig`'s BE roots; DB's lookups and plug-ins; the hooks; the two
  empty table steps; `BeContent` and the scoping of DD's content rules (`test_content.gd`, `test_content_text.gd`);
  `test_entities_visual.gd`'s two new kinds; the contract tests (`tests/test_contracts_hooks.gd`).
- `RunSession.hooks` (the run's registry); `DamageService`'s death-ward stage and run-wide alert; `DeathService`'s
  `DeathContext`, `ENTITY_DYING`, `ENTITY_DIED`, `DID_KILL` and `requested_end()`. With no handler registered, every
  DD rule, event and number is unchanged (the golden simulation did not move).
