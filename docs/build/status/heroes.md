# B2 heroes, items and abilities: status (2026-11-30)

Module B2 of the phase B wave (`CONTRACTS.md` §2.1): the Warden and BE's hero layer (CharacterDef → HeroBuilder,
HeroState, level-ups, ability unlocks, auto-allocation and manual mode, the hunt XP rate, the hotbar), BE's item layer
(item level, the 10 gear types as 40 bases, 12 affixes and their rules, 5 consumables, 3 foods, the Coin Sack and Grave
Dust, loot rolls, creature drops, pools, auto-pickup) and the skills, passives and conditions the slice needs. All of
it is pure core; DD's run keeps working beside it (rule 6). Nothing is committed: the gate commits the wave.

## 1. What is done

| Part | Files (new unless marked) | GDD |
|---|---|---|
| Hero state | `scripts/core/heroes/hero_state.gd` (`HeroState`: level, xp, unspent, allocated, auto_allocate, focus, cap, curve, the 9-slot hotbar) | §6.5-6.8, §8.8, §18.6 |
| Hero build | `hero_builder.gd` (`HeroBuilder`: the template spawn, absolute attributes, stats, growth, points, 30-slot bag, kit worn directly, abilities, hotbar seeding, full pools) | §5.2-5.3, §8.8, §9.1 |
| Level-ups | `level_up.gd` (`LevelUp`, lifted from `MemberBuilder.apply_level`), `ability_book.gd` (`AbilityBook`, lifted from `MemberSkills.book` and `skills_at`) | §6.7, §8.6-8.7 |
| Lifts | `git mv` of `scripts/core/party/{point_allocator, focus_build_def, skill_unlock, member_builder, member_skills, companion_archetype_def}.gd` → `scripts/core/heroes/` (class names kept; the focus `.tres` repointed). `companion_brain.gd` stays for B3. `scripts/core/smith/{property_def, smith_rules}.gd` → `scripts/core/items/affixes/` (`git mv`; DD's `data/smith/**` repointed; the folder is gone) | §18.4 |
| Experience | `scripts/core/progression/experience.gd` (adapted): BE mode `Experience.for_hero(state, rate, recorder)`, `hunt_multiplier(world_config, gamble)`; grant = base × rate, half-to-even once, level-up loop with LEVEL_UP and "You reach level 4. (Vitality +1, Strength +1) You learned Charge!" lines, cap drop | §6.5-6.6 |
| Points | `skill_points.gd` (adapted): BE mode `SkillPoints.for_hero(state)`, `set_auto(on)` (catch-up), BE respec ("Nothing to refund.", "Your points already follow your focus.", re-spend when auto is on) | §6.8 |
| Kill rules | `scripts/core/heroes/hunt_rewards.gd` (`HuntRewards.install(hooks)`: ENTITY_DYING ×0.5 summons and director spawns, ×1.5 Illuminated; a summon pays XP but no drop or quest credit) | §6.6, §7.13 |
| Passives | `combat/passives/`: `vampiric_passive.gd` (+`percent`, `heal_for`), `on_hit_condition_passive.gd` (+`trigger`, `element_filter`, `resist_cap` data, static `triggers`), `brand_passive.gd` (+`trigger`, `element_filter`), `thorns_passive.gd` (+`condition`, `stacks`, `scaling`), new `stat_passive.gd` (`StatPassive`), new `on_kill_passive.gd` (`OnKillPassive`, DID_KILL) | §7.12 |
| Effects | `skills/effects/`: new `dash_effect.gd` (`DashEffect`), `recall_effect.gd` (`RecallEffect`), `nourish_effect.gd` (`NourishEffect`, eating); `skills/predicates/recall_predicate.gd` (`RecallPredicate`: the overlay and the validator agree on the destinations); `blink_effect.gd` (+`onto_aim`, `motion` TELEPORT/LEAP); `cast_validator.gd` (+ "No enemy in reach." for the hero's empty self-centred attack) | §8.4-8.5 |
| Conditions | `conditions/condition_instance.gd` (+`pool`), new `effects/heal_pool_condition_effect.gd` (`HealPoolConditionEffect`), `stun_condition_effect.gd` (a hunt boss and a structure are immune) | §7.11 |
| Items | `scripts/core/items/`: new `item_level.gd` (`ItemLevel`: formulas, forge, requirement, values, lines), `item_rolls.gd` (`ItemRolls`: gear rolls, affix rolls, pool rolls), `pickup_rules.gd` (`PickupRules`), `affixes/affix_rules.gd` (`AffixRules`), `drops/creature_drops.gd` (`CreatureDrops`); adapted `item_mods.gd` (+`item_level`), `facets/equippable_facet.gd` (+`item_level`), `facets/box_facet.gd` (+`gold`, `gold_of`), `requirements.gd` (level only for BE items), `item_forge.gd` (BE affix lines), `item_use.gd` (BE food: `nourishes`) | §9 |
| Checks | `scripts/game/checks/checks_heroes.gd` (`ChecksHeroes`, see 1.2) | §18.9 |
| Content | `data/characters/` (`character.warden`, `player.warden`, `kind.warden`), `data/passives/passive_warden_{bloodthirst, second_wind}.tres` (hand-written); generated: 3 Warden skills and 8 item-use skills (`data/skills/skill_{warden,use}_*.tres`), 3 conditions, 12 affixes + their 3 passive templates + `affix.rules` (`data/affixes/`, `data/passives/passive_affix_*.tres`), 40 gear bases + 10 supplies (`data/items/`), `pool.supplies`, `pool.rations` (`data/drops/`) | §5.3, §7.11, §9 |
| Tables | rows appended to `spells.tsv` and `conditions.tsv`; new `be_affixes.tsv`, `be_gear.tsv`, `be_supplies.tsv` (built by the new `tools/content/tables_be_items.gd`, called at the end of `tables_items.gd`'s step) and `be_pools.tsv` (`tables_drops.gd`); `tables_spells.gd` and `tables_conditions.gd` load BE art paths and know the new effect words (1.3) | §18.3 |
| Tests (57) | new `test_heroes_build`, `test_heroes_passives`, `test_heroes_content`, `test_progression_levels`, `test_items_level`, `test_items_rolls`, `test_drops_roll`, `test_skills_warden`, `test_conditions_nourished`; fixture `tests/fakes/heroes_fixture.gd` (`HeroesFixture`). DD pins scoped to DD content: `test_skill_icons` (BE skills wear BE art), `test_content.gd::test_db_api` (hand-owned passives), `test_content_tables.gd::test_conditions_have_icons_badges_and_colours` (world badges) | §18.9 |

### 1.1 The Warden (GDD §5.3)

STR 7 / DEX 5 / INT 5 / WIL 5 / VIT 8, Attack +4, Mana Regen +3, +2.5 Max HP and +0.5 Energy a level, Energy, focus
Bulwark. Kit worn: `gear.sword`, `gear.round_shield`, `gear.scale_mail`; bag: Health Potion ×2, Bread ×2. Abilities:
Shield Bash L1 (`skill.warden.shield_bash`: technique ×1.0, 2 Energy, cd 2, Stunned ×1), Bloodthirst L3
(`passive.warden.bloodthirst`: VampiricPassive `percent` 0.15), Charge L5 (`skill.warden.charge`: range 4, dash +
technique ×1.5, crit 10 %, 3 Energy, cd 4), Second Wind L8 (`passive.warden.second_wind`: DeathWardPassive, 1 charge,
FOUNTAIN, "SECOND WIND" / "Second Wind! You cling to life."; B6 implements the class), Cleave L11
(`skill.warden.cleave`: SELF + radius 1, ×0.8, 3 Energy, cd 3). Tested at L1: Max HP 73, Energy 15, regen 5.5,
Attack 11, Armor 3; at L7 Max HP 108 and at L8 111.5 (§5.6, §15.9); the Bulwark order and L15's STR +11 / DEX +6 /
VIT +11. Seeded hotbar: 1 Shield Bash, 8 Bread, 9 Health Potion.

### 1.2 ChecksHeroes (GDD §18.9)

Characters: 4-8 abilities, exactly one of skill or passive, non-decreasing levels, one at level 1, five attributes, a
template, a focus, a sane kit. Each active against §8.10 for its band (`SkillDef.circle`) and the character's pool:
cost (Energy or Mana column), a spell's damage base (single, or area per target after the 70 % cut), a technique's
factor (×1.4-1.5 pure, ×0.8-1.0 with control or area), per-cast conditions (DoT 1-4 stacks, a stun 1 stack with
cd ≥ 2), range ≤ 6; cooldowns outside the band only `push_warning` (Charge 4 and Cleave 3 do, as §8.10 says).
`ChecksHeroes.ability_problems(skill, pool)` is static for other callers. BE items (gear has an item level and never
stacks; consumables 5, food 9, valuables and quest items 10), `affix.*` affixes, `AffixRules`, DropTables (chances,
known weight set, one of item/pool per entry, counts), LootPools, and `cond.nourished`. `check_content`: every
character's abilities are loaded content.

### 1.3 Table syntax added (for B7's merge into the frozen tables README)

- `spells.tsv` effects: `dash`; `recall`; predicate `recall` (RecallPredicate); `eat:<condition id>:<percent of Max HP>` (NourishEffect);
  `blink[:onto][:leap]` (args in any order). Icon and projectile cells may name BE art (`res://assets/icons/...`
  outside `icons/skills/`, or `res://assets/sprites/...`), loaded at its own size.
- `conditions.tsv` effects: `healpool` (HealPoolConditionEffect); the icon cell may name BE art likewise.
- `be_affixes.tsv`: `id name affix(prefix|suffix) on(weapon, armor, jewellery) min(rarity word|-) weight
  effect(stat:<stat>[:<stat 2>] | vampiric | thorns | resist:<element>) values values_2 share strike(yes|no)
  description`.
- `be_gear.tsv`: `type name word slot(main|off|two|head|chest|cape...) category(weapon|armor) icon(file under
  assets/sprites/items/) skills attribute(str|dex|int|-) weight(light|medium|heavy|-) grades(str:B ...) health(Max HP
  basis|-) spell(yes|-) common uncommon rare epic(type stats per rarity) description`; each row builds
  `gear.<type>`, `gear.<type>_uncommon`, `_rare`, `_epic` at item level 1 (Attack, Spell Power and Max HP from §9.5's
  formulas; base value 20/55/115/245).
- `be_supplies.tsv`: `id name word icon use(cast|respec|gold|-) skill gold stack value rarity
  category(supply|valuable|none) description`.
- `be_pools.tsv`: `id name rows("<item id>:<weight>[:<min>:<max>]; ...") description`.

## 2. Public API

### 2.1 What WorldSession (B7) creates and calls

At creation, in this order (the hero exists before the first round):
1. `state := HeroState.create(character_def, game, world_config.hero_level_cap)`; `state.auto_allocate =
   selection.auto_assign`.
2. `hero := HeroBuilder.build(state, factory, built_world.hero_start)` (spawns `character.template` as PLAYER; sets
   `state.hero`); `run.player = hero`.
3. `experience := Experience.for_hero(state, Experience.hunt_multiplier(world_config, selection.gamble), recorder)`;
   `experience.tracker = tracker`; `run.experience = experience` (DeathService calls `added_for` and `grant`).
4. `run.points = SkillPoints.for_hero(state)` (UseItemAction's Respec reads `check_respec()` and calls `respec()`).
5. On `run.hooks`: `HuntRewards.install(run.hooks)` and `CreatureDrops.install(run.hooks, affix_rules, game.gold_item)`
   (`affix_rules` = the definition `AffixRules.ID`, `affix.rules`).
6. The session implements, by duck typing, `recall_destinations() -> Array[Vector2i]` (the camp's cell and every
   discovered, unscorched fountain's) and `recall_refusal() -> String` ("You can't focus with enemies watching." while
   a creature hunting the hero is in view, else ""); `RecallEffect` reads them. The Recall skill is CELL with range 200
   and no line of sight: the World Map's Recall mode picks the aim.

Each round nothing else is needed from B2 (abilities, points and the hotbar change through Experience and the free
commands). Free commands: `state.bind(slot, HeroState.KIND_SKILL | KIND_ITEM, id)`, `state.unbind(slot)`,
`run.points.allocate({&"strength": n, ...})`, `run.points.set_auto(on)` (returns the points spent on turning it on).

### 2.2 Classes

- `HeroState`: `create(def, game, cap)`, `make_curve(cap)`; fields above; `xp_for_next()`, `is_max_level()`,
  `allocated_of(attr)`, `allocated_total()`, `preview_points(count)` (the Stats tab's "Next level"),
  `learned_abilities()`, hotbar `hotbar_entry(i)`, `bind`, `unbind`, `slot_of`, `first_empty_slot`, `place_skill`;
  signal `changed`. The hotbar entries use HotbarModel's shape `{"kind": &"skill"|&"item", "id": StringName}`.
- `HeroBuilder`: `build(state, factory, cell, opts)`, `configure(hero, state)`, `apply_stats(stats, def, level,
  allocated, game)`, `give_kit(hero, def)`, `seed_hotbar(state, hero)`, `consumable_slot(def)`,
  `attribute_stat(game, key)`, `BAG_SLOTS` 30.
- `LevelUp`: `apply(state, new_level) -> {level, points, learned, slots}`, `spend_unspent(state)`, `line(result)`,
  `points_text(points)`, `toast(unlock, slot)` ("You learned Cleave! — slot 4").
- `AbilityBook`: `learned_at(def, level)`, `unlocked_between`, `skills_at`, `book(def, level)` (the Skills tab's rows
  with `levels_to_go`), `unlock_level`, `passive_level`, `learn_range(hero, def, from, to)`, `token_of(index)`
  (−17000 − index), `name_of(unlock)`.
- `Experience` (BE mode): `for_hero`, `hunt_multiplier`, `grant`, `gain_for`, `added_for`, `xp_for_next`,
  `is_max_level`; fields `hero_state`, `recorder`, `tracker`, `multiplier`.
- `SkillPoints` (BE mode): `for_hero`, `available`, `check`, `allocate`, `refundable`, `check_respec`, `respec`,
  `set_auto`, `allocated`.
- `HuntRewards`: `install(hooks, source)`, `xp_after_factors(base, victim)`.
- `ItemLevel`: `of(def)`, `is_leveled`, `requirement(il)`, `reason(def, level)` ("Requires level 9: you are level 7."),
  `attack_for`, `spell_power_for`, `health_for`, `attack_unit`, `health_unit`, `attribute_bonus`, `value_for(rarity,
  il, tier_sum, rules)`, `forge(base, il, affixes, tiers, rules)`, `forged_facet`, `bases_of`, `affix_amounts`,
  `property_lines(def, gear)`.
- `ItemRolls`: `roll_gear(rng, rules, set, il, props_rng)` (B4's chests: `loot` then `props`; B5's quest rewards on
  `quest:<id>`), `at_level(base, il, props_rng, rules)` (B5's trader wares), `roll_affixes(def, rng, rules)`,
  `roll_pool(rng, pool)` (chest supply rolls: `pool.supplies`), `count_between`.
- `AffixRules` (`affix.rules`): `affixes`, `strike_affixes`, `gear_bases` (the 40 bases), `weights(&"chest" | &"big" |
  &"guarded" | &"elite" | &"hoard" | &"choice")`, `allowed(def, side)`, `has_strike`, `count_for`, `extra_for`,
  `tier_for`, `base_value`, `affix(id)`, `gear` (DD's gear rules).
- `CreatureDrops`: `install(hooks, rules, gold_item, source)`, `roll(table, victim, rng, rules, gold_item)`,
  `gold_for(level, factor)`, `stream_name(victim)` ("drops:<id>"). Reads `Entity.is_summon`, `director_spawn`,
  `is_champion()`, `level`, `rank`.
- `PickupRules`: `takes(def, setting)`, `auto_taken(stacks, setting)`, `ALL` / `SKIP_COMMON_GEAR` / `OFF`.
- `BoxFacet.gold_of(def)` (the Coin Sack's 25).
- `NourishEffect.nourish(host, def, heal)`; `HealPoolConditionEffect.share_of(inst)`; `DashEffect.path`, `is_clear`,
  `TAG`; `RecallEffect.destinations_of(run)`, `landing_cell`, `RecallPredicate`; `BlinkEffect.target_cell`, `MOTION_LEAP`, `LEAP_TAG`;
  `CastValidator.NO_ENEMY_IN_REACH`.
- `StatPassive.grants`; `OnKillPassive` (`heal_percent`, `max_hp_per_kill`, `max_hp_cap`, `kills_of(host)`);
  `OnHitConditionPassive.triggers(req, trigger, element)`, `TRIGGER_BASIC`, `TRIGGER_ABILITY`.
- `ItemUse.nourishes(skill)`; `ItemUse.is_food` and `kind_of` now see BE food (EAT).
- `ChecksHeroes.ability_problems(skill, pool)`.

### 2.3 Content ids for the others

Registry ids of `CONTRACTS.md` §10.2-10.3, plus: rarity bases `gear.<type>_uncommon|_rare|_epic`; item-use skills
`skill.use.health_potion`, `energy_tonic`, `curing`, `recall`, `eat_bread`, `eat_cheese`, `eat_raw_meat`; affix
passive templates `passive.affix.vampiric`, `passive.affix.warded`, `passive.affix.of_thorns`.

## 3. Decisions where the GDD was silent

1. **The XP curve is code, not content**: `HeroState.make_curve(cap)` (50, ×1.07), the cap from
   `WorldConfig.hero_level_cap`. DD's `data/config/curve.tres` (base 1,000) still drives DD's run, and a `LevelCurve`
   may only live in `data/config/` (DD's test), so BE's waits for a GameConfig root (request 5.1).
2. **Kill XP factors round at ENTITY_DYING** (half to even), because `DeathContext.xp` is whole; Experience then rounds
   the hunt rate once more. Two roundings instead of §6.6's one: a summon of 7 base XP gives round(3.5) = 4, then 3
   on Standard (§6.6's single rounding would give 3 as well; they can differ by 1 on some values).
3. **A summon pays its half XP** (pays_reward true) but drops nothing and gives no quest credit; B6's crumbling summons
   should set `pays_reward` false at CLAMP (500) so they override this MODIFY rule.
4. **Drops draw everything on `drops:<victim id>`**, affixes included (§9.13 says affixes on `props`; one stream per
   victim keeps "no death shifts another's loot"). Gold uses §9.13's constants (7.5, 4.5 %, Minion 0.3 / Standard 1 /
   Strong 2) directly, not B3's LevelRules, so DD's rules may differ.
5. **Rarity bases are content rows**: one ItemDef per type and rarity (40), Common keeping the registry id; one name
   and one drawing per type. An Epic's main grade is improved at strike time by DD's gear rules (`Grades.of`), so the
   rows keep the type's letter.
6. **BE gear is level-only**: `requirement_attribute` NONE; `ItemLevel.reason` wording "Requires level 9: you are
   level 7.". The requirement line shows from item level 4.
7. **Stun immunity is BE-only**: `StunConditionEffect` refuses a host with `boss_def` or a structure; DD's Boss-rank
   bosses keep DD's rule (so DD's golden simulation does not move).
8. **"No enemy in reach."** applies to the hero's faction only (monsters keep DD's casting rules).
9. **Food**: `NourishEffect` raises Nourished to its full stacks (5) and adds the heal to the pool; the pool's share
   leaves the pool whether or not it all lands (overheal lost). Eating is refused at full HP (effect check and
   `ItemUse._cast_reason`).
10. **Hotbar seeding** recognises consumables by their use skill: a pure heal → slot 9, a pure pool restore → slot 7,
    NourishEffect food → slot 8.
11. **Bloodthirst's minimum**: at least 1 HP when the hit removed any HP; the flat `amount` still adds (0 for it).
12. **Evading** uses an `aura:evading` attachment as its effect (a condition needs one) and the state word "evading".
13. **`OnKillPassive`'s count** lives in `Entity.passive_state[id]` (per host); the Talisman's count travelling with
    the item (§9.8) is M3b.
14. **Class rename**: the drop roller is `CreatureDrops`, not §18.5's `Drops`, because the frozen `tables_build.gd`
    has a constant `Drops` (a global class of that name warns there).

## 4. Known issues and leftovers

- **Not built (blocked on frozen files or other owners; see requests)**: the bow shot as the ranged basic attack (the
  Short Bow grants DD's `skill.shoot` as a castable gear skill, like DD's launchers); `windup_turns`, `min_range`,
  `requires_adjacent_hostile`; Kindling's `resist_cap` (data only); the §8.3 sight disc rule; Cleave's corner rule on
  diagonals; the bag sort's Food and Quest groups and item-level tie-break; Legendaries (M3b).
- **DD leftovers kept for DD's run (rule 6)**: `HeroClassDef`, `RaceDef`, `HeroRules`, `PlayerBuilder`, `StartingKit`,
  `PlayerProfile`, `data/heroes/class_*`, `race_*` (game_config.tres, DB, DD tests use them); the lifted
  `MemberBuilder`, `MemberSkills`, `CompanionArchetypeDef`, `SkillUnlock` (UI tooltips and the content report use
  them); `skill_circles.gd` (UI tooltips and `ItemUse` use it); `TeachesSkillFacet`, `ManaCostFacet` (frozen DB, UI);
  the corpse effects and `CorpsePredicate`, `HealthToManaEffect` (frozen DB, UI, B7's tests); `cond.hidden` (frozen
  `test_combat_feedback` pins it) and `cond.taunted` (DD's `skill.challenge` and `it.manual_of_challenge` sit in DD's
  chest pools; removing them would move DD's pinned loot rolls). B7 retires them with DD's run.
- **Second Wind** is data only here: `DeathWardPassive` is B6's (its grant, the round's 1-HP floor, recharge).
- **Item-use skills** are item casts (band 0): ChecksHeroes' budget applies only to character abilities.
- **Warnings**: `ChecksHeroes` warns on Charge's and Cleave's cooldowns at every content load (advisory, by design).

## 5. Requests

### 5.1 To B7 (gate, frozen files)

1. `scripts/game/db.gd` L421-422 (`_check_skill`): allow a basic attack with range > 1 when it requires line of sight
   (the bow shot, GDD §7.4, §18.4); then B2 flips `skill.shoot` to `is_basic` with range 5 and the bump/click code
   (`RunQueries`, the actions) shoots point-blank.
2. `scripts/core/defs/skill_def.gd`: `windup_turns: int` (B6's telegraphs); `targeting_profile.gd`, `target_step.gd`:
   `min_range: int`, `requires_adjacent_hostile: bool` (Disengage, Necrotic Bolt). B2 then adds the CastValidator rules
   ("Too close.", "No enemy close enough.").
3. `GameConfig` roots: `affixes: AffixRules` (`data/affixes/affix_rules.tres`) and a BE `LevelCurve` (or keep
   `HeroState.make_curve`); `limits.bag_slots` stays DD's 25 until DD's run goes (HeroBuilder uses 30).
4. `UseItemAction` OPEN: a box with `BoxFacet.gold_of(def) > 0` adds that as found gold (`run.add_found_gold`) and
   rolls no items (the Coin Sack); `ItemUse.open_reason` needs no box stream for it.
5. The move action's auto-pickup: take only `PickupRules.takes(def, Settings' auto-pickup)`; Settings key "Auto-pickup:
   All / Skip Common gear / Off" (default All).
6. `DamageService`: honour `OnHitConditionPassive.resist_cap` on the host's damage of its element (M3b Kindling).
7. The §8.3 sight rule in `CastValidator` (a LOS step aims inside dx² + dy² ≤ 42) once DD's ranged skills no longer
   need ranges 7-8 (it would break DD's tests now).
8. The tables README: merge section 1.3.

### 5.2 Found while testing (other modules)

1. During the wave the hand-written `skill.morvath.*` (B6) and `skill.creature.*` (B3) skills wore DD `skill.e.*`
   icons, which the frozen generator refuses (`TablesContext._claim_icon`), so `build_tables.gd` failed; B2's table run
   set those eight files aside in its mirror. The last sync (below) no longer shows it.
2. `boss.morvath does not resolve its exclusive biome` was reported by DB while `biome.necropolis` was missing; gone in
   the last sync.
3. `test_play_targeting::test_targeting_agrees_with_the_core_on_generated_floors` (B7's) checks every aimed item:
   the Scroll of Recall now carries `RecallPredicate`, so the overlay and the core agree (fixed in B2's files).

## 6. Checks (mirror `mirror_heroes`, everyone's files as of the last sync)

- `tools/check_scripts.gd`: CHECK OK 819 scripts, 20 scenes; with `-d --ignore-error-breaks` 6 warnings, none in B2's
  files (test_ai_pathing, test_creatures_content, test_world_budget, test_world_builder, test_world_map).
- `build_tables.gd -- --check`: CONTENT TABLES OK (no drift).
- B2's tests (9 new files, 57 tests) and the DD specs B2 owns: all pass.
- Whole suite: **TESTS: 2504 passed, 3 failed** (202 files, 1,113 s), none of them B2's:
  `test_dressing::test_every_row_is_a_still_neutral_prop_in_its_biomes` and
  `test_dressing::test_every_biome_has_its_tier_s_clutter_and_layout` (B4: BE's biomes have no decorations or tier
  yet), `test_tooltips_world::test_every_enemy_behaviour_has_its_sentence` (B7's test; B3's and B6's new creatures
  have no behaviour sentence yet). The run before (2474 passed, 8 failed) also had B2's recall-targeting failure, fixed
  since, and the others' icon conflicts and drop tables in flux.
