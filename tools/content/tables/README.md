# The content tables (roadmap milestone 16)

The content update's entries live here, one row an entry, and `tools/content/build_tables.gd` writes their `.tres`
under `data/` (DECISIONS CU29, ARCHITECTURE §35.7). **Edit a row here, then run the generator**; a hand edit to a
generated file is overwritten (its second line says so). The port's 221 files and every later hand-made file stay
hand-owned: the generator never writes over a file without its mark, never deletes a file and never renames an id.
An id, once written, is never renamed or removed (saves store ids, S1): a dropped idea keeps its row and its file.

## Running it

From Git Bash, through the locking wrapper (`--import` first when scripts were added outside the editor):

```bash
P="<the project mirror, CLAUDE.md>"; GL="bash $P/tools/dev/godot_locked.sh"
$GL --headless --path "$P" --script res://tools/content/build_tables.gd 2>&1 | cat              # write what changed
$GL --headless --path "$P" --script res://tools/content/build_tables.gd -- --check 2>&1 | cat   # report only
```

- A problem prints `CONTENT ERROR <table>:<line>: <problem>` and nothing is written (`CONTENT TABLES FAILED <n>`;
  the exit code is the number of problems).
- Otherwise each file that changed prints `DRIFT <file>` and the run ends with `CONTENT TABLES OK <n> rows (<m>
  written)`. With `--check` nothing is written, and the run ends with `CONTENT TABLES DRIFT <n>` (exit code n) when
  a file differs from its row or a pool lacks an entry. `tests/test_content_tables.gd` runs the check in-process, so
  a table and its files can never part.
- The files are written by `tables_writer.gd`, not ResourceSaver: external and sub-resources get ids in a fixed
  walk (`id="1"`, `id="Resource_1"`), so a row that did not change writes the same bytes and the check compares
  texts. Run `--import` after a run that added files, so the editor's class and file caches see them.

## Format

- UTF-8, tab-separated, a `.tsv` per kind. Lines starting with `#` and blank lines are skipped; the first other line
  is the header naming the columns (their order is free).
- A cell holding only `-` is empty. A row with fewer cells than columns reads the rest as empty; one with more is a
  problem.
- Texts follow UI_DESIGN 9.5's glyph rule (no en dash, no curly quotes) and 5.6's rule for descriptions: flavour
  only, no digits (the tooltips print every number from the effects).
- Sprites are paths under `res://assets/dcss/`; each must exist and be 32×32. No two skills or conditions share an
  icon, and no skill wears a condition's icon (C2, CU19); the generator refuses a shared one with its row. A full
  `res://` path names art outside DCSS: the hero skills' icons are `res://assets/icons/skills/<skill file>.png`
  (DECISIONS SI), drawn by `tools/content/skill_icons.gd`.
- Compound cells: parts separated by `;`, each `word:arg:arg` with optional `key=value` arguments, so a row stays
  one line (`proj; dmg:8:fire:hits=2; cond:cond.burn:2`). An element is named by its short id (`fire`,
  `element.fire` also works); conditions, stats and templates by their full ids.
- **Stat keys** (a stat in any stat cell: the items', the makes', the bands', the properties' and the conditions'):
  `attack`, `str`, `dex`, `int`, `maxhp`, `maxmana`, and milestone 17's (DECISIONS AT5, ARCHITECTURE §36.7) `wil`,
  `vit`, `spell` (Spell Power), `armor`, `evasion`, `crit` (Crit Chance), `critdmg` (Crit Damage), `manareg` (Mana
  Regen), `hpreg` (Health Regen), `gold` (Gold Find; BE phase A3 removed `sneak`, Sneak Damage); a full `stat.` id also works
  (`TablesContext.STAT_KEYS`). Percent stats are written as fractions (`evasion:0.03` is 3 %, `critdmg:0.2` adds 0.2
  to the crit multiplier); the regenerations are amounts per 10 turns (`hpreg:2`: 1 every 5 turns).

## The tables

| Table | Rows become | Step |
|---|---|---|
| `elements.tsv` | `ElementDef` in `data/stats/` (Lightning, Holy) | 1 |
| `conditions.tsv` | `ConditionDef` in `data/conditions/` | 1 |
| `spells.tsv` | `SkillDef` in `data/skills/` | 1 (hero), 5 (enemies) |
| `properties.tsv` | `PropertyDef` in `data/smith/props/` (joining the smith's rules) | 2 |
| `items.tsv` (+ `slots.tsv`, `bands.tsv`, `makes.tsv`) | `ItemDef` in `data/items/`, a base's own passives in `data/passives/` | 3 (gear), 4 |
| `enemies.tsv` (+ `families.tsv`) | `EntityTemplate`, `EntityKindDef`, `StatBlockDef` in `data/entities/` and `data/stats/`, the kinds' passives and behaviours | 5, 6 |
| `named.tsv` | `ChampionNameDef` in `data/champions/` (BE phase A3 removed `pets.tsv` with the pets) | 6 |
| `biomes.tsv` | `BiomeDef` and `BiomeTiles` in `data/dungeon/`, the words' spawn tables | 7 |
| `decorations.tsv` | the decoration props (step 7 slice 2) | 7 |

They are built in dependency order: elements, then conditions, then spells (a spell deals an element and applies a
condition), then properties (a brand deals an element or applies a condition), then items (a base grants skills, a
launcher's shot among them, and passives), then enemies (a kind uses skills; its templates are declared before
the spells, whose summons name them). Then the named forms (they name kinds), the biomes (step 7)
and last the pools that draw on the kinds (the spawn tables, the biomes' included, the Colosseum, the bestiary).

### elements.tsv

| Column | Meaning |
|---|---|
| `id` | `element.<name>` |
| `name` | display name (tooltips, the log) |
| `color` | the damage numbers' colour |
| `physical` | `yes`: Strength scales it; `no`: Intellect (G7) |
| `icon` | a white `gui/skills` silhouette, tinted by the UI |
| `description` | its rule in words (the Stats tab) |

### conditions.tsv

| Column | Meaning |
|---|---|
| `id` | `cond.<name>` |
| `name` | display name (the chip, the popup, the log) |
| `icon` | the HUD chip's icon |
| `badge` | the world badge over the entity (`misc/brands/...`, CU22), or empty |
| `color` | `#rrggbb` or `r, g, b` in 0..1: the chip, popup and log colour |
| `stacks` | `max_stacks` |
| `decay` | `turn` (loses a stack on each of its host's ticks) or `none` (until removed) |
| `harmful` | `yes` for a debuff (a cleanse removes it), `no` for a buff |
| `skip_first` | `yes`: the host's first tick takes no stack (Weakened's rule) |
| `effects` | the condition effects, below |
| `description` | flavour |
| `state` | the log's word for a host under it when the name's rule would not read ("mighty", "resistant to fire"), or `-` |

An amount is **per stack**, and a turn-decaying condition loses a stack a turn, so its effect fades as it runs out
(Guarded's way): Might ×4 gives +4 Attack, then +3...

| Effect | Builds | Example |
|---|---|---|
| `stat:<stat>:<value>[:flat\|pct\|mult]` | `StatModifierConditionEffect` (a stat key, above, or a full `stat.` id) | `stat:attack:1` |
| `guard:<flat>` | `DamageReductionConditionEffect` (each hit taken is reduced) | `guard:1` |
| `tick:<element>:<flat>[:pct=<share>]` | `TickDamageConditionEffect` (damage at each tick) | `tick:fire:2` |
| `aura:<attachment>` | `SpawnVisualConditionEffect` (a world aura while it lasts) | `aura:shield` |
| `resist:<element>:<fraction>` | `ResistConditionEffect` (negative: a weakness; the sum is clamped to -100 % .. 100 %) | `resist:fire:0.05` |
| `stun` | `StunConditionEffect` (a monster loses its turns; refused on the party: "Unaffected", CU35) | `stun` |
| `regen:<flat>` | `TickHealConditionEffect` (heals at each tick) | `regen:1` |
| `brand:<element>:<amount>[:cond=<condition>]` or `brand:cond=<condition>` | `BrandConditionEffect` (the host's basic hits add a hit of the element, or a stack of the condition, CU36) | `brand:fire:1` |

### spells.tsv

| Column | Meaning |
|---|---|
| `id` | `skill.<name>` (hero), `skill.e.<name>` (enemies) |
| `name` | display name |
| `power` | `minor`, `standard`, `major` or `grand` (the proposal's §10.3: the test checks mana, cooldown and damage against the band), or empty for utility skills |
| `circle` | milestone 22 step 5 (DECISIONS LV21): `1` to `4`, the circle learning it from a book or casting it from a wand needs (Intellect 8, 15, 25, 40; Willpower for Holy and healing spells; Strength or Dexterity for a technique); a rated spell's is its power's (minor 1 ... grand 4), a utility spell's its school's usual circle; required on every row with a school, `-` on an enemy's skill, a shot or an item's own cast. Its mana must lie in the circle's band: 3-4, 5-6, 7-9, 11-13 (a technique's 1-2, 2-3, 4, 6) |
| `technique` | `yes` for a technique (LV23: a physical skill, no school, a `str` or `dex` flag for its requirement; a manual teaches it), else `-` |
| `factor` | a technique's multiple of its caster's weapon strike (base + Attack, the weapon's grades), its damage; its `dmg` base is read only by a caster with no strike. `-` for anything else |
| `school` | the spell school shown in the tooltip and the Skills tab ("Fire", "Necromancy"), or empty |
| `icon` | the hotbar icon (`gui/spells/<school>/...`) |
| `projectile` | the flying sprite (frame `_2` of an 8-way set, or one sprite facing east; an `item/` drawing points north-east and the view turns it so, CU54), or empty; no two skills share one |
| `impact` | the sprite drawn on each cell the area hit, for one beat (`effect/` clouds and blasts), or empty |
| `aim` | `self`, `entity`, `cell` or `direction` |
| `range`, `los` | the step's range and `yes`/`no` line of sight |
| `area` | empty (the aimed cell; nothing for `self`), `blast:<radius>` (a Chebyshev square), `line:<length>` (a beam from the caster through the aim, stopped by walls) or `cone:<radius>` (the quarter facing the aim, in sight; CU34) |
| `mana`, `cooldown`, `crit` | mana cost, cooldown turns (G3), base crit chance |
| `color` | cast colour, or empty: the first damage element's colour, else the first condition's, else a heal's green |
| `predicate` | empty (the faction rule), `ally`, `hostile`, `living`, `corpse` or `empty` |
| `flags` | comma list: `basic` (a bump attack); `str`, `dex`, `int`, `wil` or `none`: the attribute the skill scales with (`SkillDef.scaling`, DECISIONS AT6; without one it is AUTO: a spell scales with Intellect, a heal with Willpower) |
| `effects` | the skill effects, below, in order |
| `description` | flavour |

| Effect | Builds | Example |
|---|---|---|
| `proj[:<tag>]` | `ProjectileTravelEffect` (`bolt` by default; the sprite is the row's `projectile`) | `proj` |
| `lunge` | `LungeEffect` (a melee bump) | `lunge` |
| `dmg:<base>:<element>[:hits=<n>][:crit=no][:drain=<share>][:pct=<share>]` | `DealDamageEffect` (`drain`: the caster heals that share of the damage; `pct`: each hit is that share of the target's health, the base unused) | `dmg:8:fire`, `dmg:0:shadow:pct=0.33` |
| `cond:<condition>:<stacks>[:self]` | `ApplyConditionEffect` (on the targets, or the caster) | `cond:cond.burn:2` |
| `heal:<amount>[:others]` | `HealEffect` (the caster; `others`: the targets); `<n>%` heals that share of Max Health (`HealEffect.percent`, milestone 22 step 6: the potions) | `heal:15`, `heal:30%` |
| `blink` | `BlinkEffect` (lands beside the aim) | `blink` |
| `swap` | `SwapPositionsEffect` | `swap` |
| `push:<distance>[:<collision>[:<element>]]` | `PushEffect` | `push:2:5` |
| `summon:<template>[:<count>]` | `SpawnMinionEffect` (enemies only, CU19) | `summon:enemy.corpse:1` |
| `corpseheal:<amount>` | `ConsumeCorpseHealEffect` | `corpseheal:20` |
| `explode:<damage>:<radius>:<element>` | `ExplodeCorpseEffect` | `explode:12:1:fire` |
| `mana:<amount>` | `RestoreManaEffect` (the caster); `<n>%` restores that share of Max Mana (`RestoreManaEffect.percent`, step 6) | `mana:10`, `mana:30%` |
| `reveal` | `RevealFloorEffect` (Magic Mapping) | `reveal` |
| `cleanse[:<condition>]` | `CleanseConditionsEffect` (that condition, else every harmful one; the caster of a `self` skill, else the targets) | `cleanse:cond.poisoned` |
| `teleport:<radius>[:target]` | `TeleportEffect` (the caster, or each target, to the free cell farthest from its foes, CU26) | `teleport:8:target` |
| `pull:<distance>[:caster]` | `PullEffect` (the targets towards the aim; `caster`: towards the caster, step 5) | `pull:2`, `pull:2:caster` |

**Enemy skills** (steps 5 and 6, DECISIONS CU21, CU63, CU65) are rows `skill.e.<name>` with no school and no power:
basic attacks (`basic`, `lunge; dmg:...`), bolts, cones, lines, breaths, curses, ally buffs (`predicate` `ally`) and
summons (`self`, `summon:<template>:<count>`). They cost no mana (enemies regain none) and are paced by their
cooldowns. Their strength is the tier's band of the kinds that use them (DECISIONS CU4: a basic hit of T1 3-5, T2 4-6,
T3 6-10, T4 7-11, T5 8-12, T6 11-16; a spell or ranged hit of T1 4-5, T2 5-7, T3 6-9, T4 7-10, T5 9-12, T6 12-16),
checked kind by kind (`tests/test_enemy_kinds.gd`), so a skill shared by kinds of two tiers lies in both bands. No enemy skill stuns: stuns hold monsters only (CU22), so a net slows instead.
| `h2m:<health>:<mana>` | `HealthToManaEffect` (Sublimation of Blood) | `h2m:8:6` |

### properties.tsv

| Column | Meaning |
|---|---|
| `id` | `prop.<name>` (the file is `data/smith/props/prop_<name>.tres`) |
| `name` | display name: a prefix ("Flaming") or a suffix ("of Venom"), as it reads in the item's name (SM16) |
| `affix` | `prefix` or `suffix` (a two-property roll takes one of each, SM3) |
| `rolls_on` | comma list of `weapons`, `armor`, `jewellery` (the Market categories, SM2; brands on weapons only) |
| `min_rarity` | empty (Common) or `uncommon`, `rare`, `epic`, `legendary`: the least rarity of an item that rolls it (CU24) |
| `weight` | the roll weight among the properties allowed on an item (stats 10, resistances 6, brands 4, specials 4) |
| `effect` | what it does, below |
| `values` | the five tier values, T1 to T5, comma-separated |
| `values_2` | a two-stat property's second stat's five values, or a regeneration's rounds between heals; else empty |
| `share` | (milestone 22 step 4, DECISIONS LV19) a flat property's five shares by tier in percent (`10, 15, 20, 25, 30`): its Attack or Max Health part, its heal, its damage back or its element brand's hit is that share of the item's own Attack or Max Health at its quality (else the quality's unit), at least 1; `-` keeps the tier values (an attribute part gains a point every two qualities) |

| `icon` | its `misc/brands` glyph (the properties book's tile and page, UI_DESIGN 28.2); no two properties share one |
| `description` | flavour |

| Effect | Builds | Example |
|---|---|---|
| `stat:<stat>[:<stat_2>]` | a STAT property: a flat grant of the tier's value (and of `values_2` for the second stat); milestone 17's keys too (`stat:evasion`, Guarding's `stat:armor`, Regenerating's `stat:hpreg`) | `stat:attack:str` |
| `resist:<element>` or `resist:all` | `ResistPassive` (the tier's value is the fraction; `all`: every element) | `resist:fire` |
| `brand:<element>` or `brand:cond=<condition>` | `BrandPassive` (the tier's value is the extra hit's damage, or the stacks of the condition each basic hit adds) | `brand:cond=cond.burn` |
| `guard` | `GuardPassive` (each hit taken loses the tier's value; no row since milestone 17 step 2: Guarding and of Protection grant Armor, AT16) | `guard` |
| `regen` | `RegenPassive` (heals the tier's value every `values_2` rounds; no row since milestone 17 step 2: Regenerating grants Health Regen) | `regen` |
| `factor` | `DamageFactorPassive` (the tier's value is the percent: 115 = 15 % more damage) | `factor` |

A passive property's template is written from the same row as a file of its own, `data/passives/passive_<name>.tres`
(a definition is never embedded), with amount 0; the forge copies it with the tier's numbers
(`PassiveDef.tiered`), so the content is never changed. **Pool:** each row joins `data/smith/smith_rules.tres`'s
`properties` after the nine of milestone 7, in table order: the roll order (SM5's weights) and the properties book's
order (BC7).

### items.tsv and its three small tables

A base's numbers come from its **type** (a row of `slots.tsv`), its rarity and its **make**, so a balance pass tunes a
type's row, not every base (DECISIONS CU13, CU16, CU53). Every base joins its pools (step 4, CU61: below).

`items.tsv`:

| Column | Meaning |
|---|---|
| `id` | `it.<name>` (the file is `data/items/it_<name>.tres`) |
| `name` | display name ("Steel Dagger", "Orcish Greatsword") |
| `type` | a `type` of `slots.tsv`: its word, slot, Market category, skills and stats by rarity |
| `rarity` | `common`, `uncommon`, `rare`, `epic` or `legendary` |
| `make` | empty, or a `make` of `makes.tsv` (`orcish`, `elven`, `dwarven`): its twist is added to the type's stats |
| `icon` | the item's drawing (`item/...`); no two items share one |
| `doll` | the paperdoll layer (P4) from its slot's folder (`player/hand_right/` for weapons...), required for every wearable but jewellery; bases may share a layer, never a hand-owned item's (CU53) |
| `stats` | more stat grants, added to the type's and the make's: `<stat>:<value>[:pct\|mult]`, `;`-separated (`dex:2`, `str:0.1:pct`); a stat that sums to 0 is left out |
| `passives` | the base's own passives, below; each is written as a file of its own, `data/passives/passive_it_<name>.tres` (then `_2`...), named and described after the item |
| `value` | the base price; empty = placed in the rarity's band by power (`bands.tsv`) |
| `description` | flavour |
| `skill` | (step 4) the spell a tome teaches, a wand, a curio or a consumable casts, or a worn base (a staff, a rod) grants beside its type's skills; empty for a valuable |
| `mana` | (step 4) a wand's or a curio's mana cost a use (G11); empty = the spell's own cost; only for the `wand` use |

| Passive | Builds | Example |
|---|---|---|
| `brand:<element>:<amount>` / `brand:cond=<condition>:<stacks>` | `BrandPassive` (CU36) | `brand:holy:2` |
| `resist:<element>\|all:<fraction>` | `ResistPassive` | `resist:fire:0.2` |
| `guard:<amount>` | `GuardPassive` | `guard:1` |
| `regen:<amount>:<every>` | `RegenPassive` | `regen:1:5` |
| `factor:<percent>` | `DamageFactorPassive` (110 = 10 % more damage) | `factor:110` |
| `frenzy:<condition>:<stacks>` | `FrenzyPassive` (once, at half health or below) | `frenzy:cond.enraged:1` |
| `vampiric:<amount>` | `VampiricPassive` (step 4: heals the amount on each basic hit that lands) | `vampiric:2` |
| `thorns:<amount>` | `ThornsPassive` (step 4: hurts a melee attacker back) | `thorns:2` |
| `passive:<id>` | an existing passive, granted as it is | `passive:passive.goldward` |

`slots.tsv`: one row a type. `type` (the key), `word` (the tooltip's type word, "Sword"), `slot` (`main`, `off`,
`either`, `two`, `head`, `chest`, `cape`, `necklace`, `ring`, `gloves`, `boots`: the equipment category, G23),
`category` (`weapon`, `armor`, `jewellery`: the Market's, MK2), `band` (a row of `bands.tsv`: what measures its power),
`skills` (comma list: a weapon's basic attack, C3, or a launcher's shot), `attribute` (milestone 17 step 2, DECISIONS
AT6: `str` or `dex`, the attribute a worn weapon type's strikes scale with, `EquippableFacet.attribute`; required on a
worn weapon type, `-` on every other type) and `common` to `legendary` (the stats every base of the type grants at
that rarity, in the `stats` syntax), then `stack` (step 4: the most a bag slot holds of a stacking item). Milestone 22
step 4 (DECISIONS LV16 to LV18, ARCHITECTURE §41.7) adds `weight` (`light`, `medium`, `heavy`: a weapon type with a
strike, its Attack's factor; its Attack at each rarity is then the Basic number of GearRules, not the rarity cell's),
`requires` (`str`, `dex`, `int`: the attribute a worn type needs; a weapon's is its first grade's; `-` for jewellery),
`grades` (`str:B`, `str:C; dex:C`: a weapon type with a strike or a shot, one or two attributes at a letter S to E)
and `health` (an armor type's Max Health at Basic and Common, the basis its Max Health grows from; its Max Health at
each rarity is then that times the rarity's factor). The rarity cells' Attack (striking weapons) and Max Health
(armor) still place each base's value in its band, so prices did not move. `items.tsv` may override a base's grades
in its own `grades` cell.
Milestone 22 step 5 (DECISIONS LV22, LV23): a launcher type has a `weight` too (bows medium, crossbows heavy, slings
light and the greatsling medium, blowguns light): its Attack at each rarity is GearRules' Basic number and its shot
adds it; `spell` (`yes` on `magic_staff` only) makes a type's first Spell Power its quality's Attack (a medium weight's:
3 at Basic), not the rarity cell's; and the use type `manual` (the word "Manual", a book) teaches a technique: a
manual's rarity follows its technique's circle (1 Common, 2 Uncommon) and its value its mana, as a tome's does.


Items that are not worn (step 4, DECISIONS CU57) have a **use word** in the `slot` column instead of an equipment
slot, no skills or stats, and a row of `items.tsv` names their `skill`:

| Use word | The item | Its facets |
|---|---|---|
| `book` | a tome: read to learn its spell, used up | `TeachesSkillFacet` |
| `wand` | a wand or a curio: applied to cast its spell for its `mana`, never used up | `UsableFacet` (kept), `ManaCostFacet` |
| `potion`, `scroll`, `throw`, `food` | drunk, read, thrown or eaten to cast its spell, used up; stacks to `stack` | `StackableFacet`, `UsableFacet` |
| `valuable` | sold, never used; stacks to `stack` | `StackableFacet` |
| `box` | opened in the bag (a turn, in a dungeon) into one item of its rarity or better from the floor's chest pool; stacks to `stack` (DECISIONS UL20) | `StackableFacet`, `BoxFacet` |

A tome's, a wand's and a curio's type names the `spell` band: its power is the mana cost of its spell, so its value
lies in the rarity's value band by that cost.

`bands.tsv`: one row a band, its `stat` and its range at each rarity (`14..24`). The `value` row is the value band
(the proposal's §10.2); the others are power bands (`attack`: Attack; `launcher`: Dexterity; `chest`: a body
armor's Max Health and Armor; `armor`: the other pieces' Max Health and Armor; `mind`: robes', wizard hats',
staves' and Intellect jewels' Intellect; `might`, `agility`, `fury`, `mana`, `vitality`: the jewels' and rods'
Strength, Dexterity, Attack, Max Mana and Vitality; `spell` (no stat): a tome's, a wand's or a curio's spell's mana
cost; a type without a band, such as the warding jewels whose power is their passive, takes the value band's low end).
The `stat` cell names one stat, or several with weights (milestone 17 step 2: `maxhp; armor:2`, a point of Armor
counting as 2 Max Health; a weight left out is 1). A base's power is the sum of its flat grants of each of the band's
stats times its weight, times 0.8 when it takes both hands, and its value is the value band's low end plus the band's
width times where the power lies in the power band (clamped to the band). The test checks that every type's stats lie
in its power band at each rarity. Stats a band does not weigh are side stats that add nothing to the value (the
light pieces' Evasion, the caster gear's Spell Power and Mana Regen, the daggers' and axes' crit stats, AT16).

`makes.tsv`: `make` and its `stats` twist (orcish `attack:1; dex:-1`, elven `dex:1`, dwarven `maxhp:2`).

### enemies.tsv and families.tsv

Steps 5 and 6 (DECISIONS CU4, CU8, CU9, CU64, CU65). One row of `enemies.tsv` is one enemy kind, written as three
files by `tables_enemies.gd`: the template `data/entities/enemy_<name>.tres` (`EntityTemplate`, id `enemy.<name>`),
its kind `data/entities/kind_<name>.tres` (`EntityKindDef`, `kind.<name>`) and its stat block
`data/stats/statblock_<name>.tres` (`StatBlockDef`, `statblock.<name>`). Step 5 wrote tiers 1 to 3, step 6 tiers 4 to
6 and the water beasts. The kinds join no spawn table, Colosseum pool or bestiary here: step 6's last slice writes the
tables (CU17).

`enemies.tsv`:

| Column | Meaning |
|---|---|
| `id` | `enemy.<name>` (never one of the port's 24) |
| `name` | display name (the kind's, the template's and the stat block's) |
| `family` | a row of `families.tsv` (`EntityKindDef.family`) |
| `role` | `brute`, `skirmisher`, `archer`, `caster`, `wanderer`, `sentry` (a shared port behaviour), `lurker` (the shared `behavior_lurker.tres`), `summoner`, `healer`, `supporter`, `blinker`, `berserker` (a behaviour naming the kind's skill, below) |
| `xp` | the XP reward and threat (AB5); its band gives the tier (CU4: T1 4-9, T2 10-16, T3 17-28, T4 29-50, T5 51-80, T6 81-150) |
| `level` | (milestone 22 step 1, DECISIONS LV1, LV3) the kind's level range, `24-28` (five levels wide unless the row's flags say `wide`), or `-` for the range the generator places by the tier and the XP: its start goes in the tier's band as the gold does (T1 1-2, T2 4-8, T3 10-18, T4 20-28, T5 30-40, T6 42-54) and it spans five levels; written as `EntityTemplate.level_min` and `level_max` |
| `rank` | (LV1) `minion`, `standard`, `strong`, `elite`, or `-` for standard (`EntityTemplate.rank`); `boss` is refused: bosses come from the boss rules (step 3) |
| `hp` | Max Health (the test checks the tier's band: T1 6-18, T2 12-30, T3 14-50...) |
| `armor` | Armor (DECISIONS AT8: a point off every physical hit, never its last one), or `-` for none; milestone 17 step 4 |
| `evasion` | Evasion as a fraction (`0.1` = 10 %, at most 0.5; DECISIONS AT9), or `-` for none; milestone 17 step 4 |
| `sprite` | the monster drawing (`monster/...`), its world sprite and portrait; no two enemies share one |
| `basic` | its basic attack (a `basic` skill; the test checks its hit against the tier's basic band) |
| `skills` | its other skills, comma-separated, in the AI's order (each hit in the tier's spell band) |
| `resists` | `element:fraction; ...` (`fire:0.5; holy:-0.5`): its stat block's resistances |
| `passives` | `vampiric:<amount>`, `thorns:<amount>`, `venom:<condition>:<stacks>` (a landed hit applies it), `regen:<amount>:<every>`, `guard:<amount>`, `resist:<element>\|all:<fraction>`, `factor:<percent>`; each a file `data/passives/passive_enemy_<name>[_N].tres` named by its word ("Vampiric", "Thorny", "Venomous"...) |
| `flags` | comma list: `still` (never moves), `fixed` (not pushable), `sight` (blocks sight), `wide` (a `level` range other than five levels wide), `corpse` / `nocorpse` (over the family's rule), `init=<n>` (initiative), `aggro=<n>` (perception range, 12 by default), `gold=<n>` and `threat=<n>` (over the placed values); (roadmap milestone 24, DECISIONS TB1, TB4) `bossonly` (a unique Abyss boss: in no spawn table, champion or Colosseum pool, drawn only by BossRules.abyss_kinds) and `backdrop=<key>` (its boss floor's backdrop: `giygas`, `cosmos`) |
| `description`, `lore` | the kind's description and lore line (flavour, no digits) |
| `tall` | (roadmap milestones 23 and 24, DECISIONS TM1, TB1) a tall kind's drawing (only the Abyss's boss-only kinds have one): the base path of its two 32×32 halves (`monster/demons/unspeakable` for `unspeakable_top.png` and `unspeakable_bottom.png`), written as `EntityTemplate.tall_top` and `tall_bottom` and drawn on the map over the cell above and on the kind's own; `-` or nothing for a one-cell kind. A kind with no one-cell drawing names its portrait as its `sprite` (`<base>_portrait.png`, TM5), which `tools/content/tall_portraits.gd` cuts from the halves: run it before this generator. No two kinds or forms share a tall drawing |

What the builder places: the **tier** from the XP; the **gold** dropped (the Gold item, G7) and the display
**threat** placed in the tier's band by where the XP lies in the tier's XP band (gold T1 1-4, T2 4-8, T3 8-16, T4
16-30, T5 30-50, T6 50-90; threat T1 2-3, T2 3-5, T3 4-9, T4 6-8, T5 6-9, T6 10-14); a stat block of Max Health, Max
Mana 0 and Attack 0 (enemies hit with their skills' damage, G7), then Armor and Evasion when the row gives them; the
corpse rule from the family. (Milestone 22 step 1, DECISIONS LV5: with the level rules a kill drops its level's gold and
gives its level's XP, so the placed gold and the XP only shape the range and the bestiary's order; the display threat
is read by nothing after step 2.)

Roles that name a skill read it from the kind's `skills`: a summoner's summon (`summon:`), a healer's heal on others
(`heal:<n>:others`), a supporter's ally buff (a `cond:` on the targets; it falls back to casting when it has another
aimed attack, else to chasing), a blinker's `blink`, a berserker's self buff (`cond:...:self`). Their behaviour is a
file `data/behaviors/behavior_<role>_<skill>.tres` (`_caster` for a casting supporter) shared by every kind with the
same skill; the port's own file is reused for the port's skill (Raise Dead, Mend Ally, Blink, Enrage).

`families.tsv`: `id` (the family word), `name`, `tiers` and `biomes` (the proposal's §6.2, read by step 6's tables),
`corpse` (`yes`: its kinds leave a corpse unless a flag says otherwise) and `description`.

### named.tsv

Step 6 (DECISIONS CU10, CU11, CU66). One row of `named.tsv` is a named form of champion, one of DCSS's uniques,
written by `tables_named.gd` as `data/champions/named_<name>.tres` (`ChampionNameDef`, id `named.<name>`):

| Column | Meaning |
|---|---|
| `id` | `named.<name>` |
| `name` | the champion's name when it wears the form ("Ijyb the Twisted") |
| `family` | a row of `families.tsv`: a champion whose kind is of this family may draw the form |
| `sprite` | the unique's drawing (`monster/unique/...`): the champion's world sprite and portrait; no other form and no enemy wears it |
| `lore` | the form's lore line (its description: Inspect and the door's window) |

A champion draws its form after everything else it draws (one `next_int` over its family's forms in the rules' order,
CU10); its kind, stats, powers and hoard stay the champion's. The forms join `ChampionRules.named` with step 6's
tables (slice 3), in table order.

### biomes.tsv

Step 7 (DECISIONS CU30, CU68). One row is a biome, written by `tables_biomes.gd` as `data/dungeon/biome_<name>.tres`
(`BiomeDef`, id `biome.<name>`) and its tiles `data/dungeon/tiles_<name>.tres` (`BiomeTiles`). The rows that share a
word share its spawn table, `data/dungeon/spawns_<word>.tres` (listed in `tables_spawns.gd`'s `BIOME_TABLES`), written
with the Ruins' enemy counts, chest and shrine and filled whole with the kinds of the families living in the word
(`families.tsv`'s `biomes`): the port's kinds of those families first, in the bestiary's order, then `enemies.tsv`'s,
weighed by the tier shares (CU7). The port's three biomes (the Ruins, the Catacombs, the Mire) and the arena stay
hand-owned: their words are not rows here.

| Column | Meaning |
|---|---|
| `id` | `biome.<name>` |
| `name` | the biome's name (the HUD's floor line, the floor's log line) |
| `word` | the spawn table's word: a key of `BIOME_TABLES` that families of `families.tsv` live in (never `ruins`, `catacombs`, `mire`) |
| `floor`, `wall` | the floor and wall drawings, comma-separated paths under `assets/dcss/`, the first the main one (half the cells); `{0..7}` expands to the numbers 0 to 7 and `{a,b,c}` to each word, several groups in order (`abyss_{blue,brown}_{0..7}`); no two biomes share a drawing, the port's included |
| `wall_set` | empty, or the size of the wall sets that shift from floor to floor (`BiomeTiles.wall_set_size`: floor f draws set f mod the sets' count; the walls must be whole sets) |
| `floor_main`, `wall_main` | empty, or how many of the first floor (wall) drawings are the biome's main tile family when it mixes two (`BiomeTiles.floor_main`, `wall_main`, DECISIONS CU71): the view gives them 80 % of the cells and the other drawings the rest; under the list's size, and no `wall_main` with wall sets |
| `floor_marks`, `wall_marks` | empty, or transparent overlays drawn over 5 % of the biome's floor (wall) cells, picked by a hash (`BiomeTiles.floor_marks`, `wall_marks`, DECISIONS CU75): the sigils, a torch, a banner, glowing mould; the same path syntax, and no drawing is two biomes' |
| `tint` | the ambient tint while it is the floor's default biome (three numbers 0..1), empty = white |
| `stairs`, `exit` | the drawing the stairs down and the exit door wear on a floor of this biome (the view's only), empty = the templates' |
| `dungeon`, `rooms` | the weight in the dungeon run's default biomes and room biomes (`dungeon.basicruins`), empty = not there (BE phase A2 removed the `abyss`, `abyss_rooms` and `min_floor` columns with the Abyss) |
| `clutter` | the share of a room's cells that hold a decoration (`BiomeDef.clutter`, DECISIONS FR2: Bare 0.02, Sparse 0.06, Furnished 0.10, Dense 0.15, Overgrown 0.22), empty = none |
| `layout` | how a room's decorations stand (`BiomeDef.layout`, FR3): `scatter` (empty), `clumps` or `colonnade` (needs a decoration that blocks sight) |
| `description` | flavour |

A row may join no list (a boss theme's biome). The window check (CU6) covers a word's table where its rows are
drawn: the dungeon's four floors when a row is in a dungeon list (`tables_spawns.gd` `windows_for`, `appearances`).

### decorations.tsv

Step 7 slice 2 (DECISIONS CU31, CU69). One row is a decoration prop, written by `tables_decorations.gd` as the template
`data/entities/deco_<name>.tres` (`EntityTemplate`, id `deco.<name>`) and its own kind `data/entities/kind_deco_<name>.tres`
(`EntityKindDef`, id `kind.deco_<name>`, kind tag `decoration`, the template's name, text and drawing). A decoration is
NEUTRAL, blocks movement, never moves, is never pushed, has no stats, loot, XP or interaction: it stands in the way
and is never a target. The floor builder places them last of all on `dressing:<f>` (`Dressing`): each room but the
entrance takes its area × its biome's `clutter` share (× 0.5 to 1.5), laid out by the biome's `layout` (DECISIONS FR2
to FR4). The port's three biomes set `clutter` and `layout` in their own files (BE phase A3 removed the `traps` column with
the traps).

| Column | Meaning |
|---|---|
| `id` | `deco.<name>` |
| `name` | the prop's name (the tooltip's) |
| `sprite` | its drawing under `assets/dcss/`; no two decorations share one |
| `sight` | `yes`: it blocks sight too (columns, trees, big statues, blocks of ice, pillars) |
| `biomes` | the biome ids whose `decorations` it joins, comma-separated (the port's `biome.ruins`, `biome.catacombs`, `biome.mire` and the rows of `biomes.tsv`) |
| `description` | flavour |

## Pools

A row may join a pool kept in a hand-owned file (a spawn table, a loot pool...). The
generator appends its entry after the entries there, in table order, and never reorders or removes one (CU17); the
check mode reports a pool that lacks an entry. Each step's columns for its pools are listed with its table.

`items.tsv`'s pools (step 4, DECISIONS CU17, CU61), joined by every row, no column needed:

| Pool | File | Which bases |
|---|---|---|
| the loose chest's loot (the biomes' chests, the shrine's, so the altars' gear) | `data/entities/prop_chest.tres` | every base but a Legendary |
| the hoard's loot | `data/entities/prop_hoard.tres` | every base of Uncommon and better, the legendaries included |
| the Market's goods | `data/market/market_rules.tres` | weapons, armor, jewels and arcana, never a Legendary |

The Library's items book reads the two chests' pools, so it needs no append of its own. A pool file the generator
appended to is rewritten in the writer's format (its ids renumbered); hand edits to it stay (the hoard's
`loot_weights` is one).

The pools of `enemies.tsv` and `named.tsv` (step 6, DECISIONS CU7, CU10 to CU12, CU17, CU67; `tables_spawns.gd`),
joined by every row, no column needed:

| Pool | File | Which rows |
|---|---|---|
| a biome's spawn table | `data/dungeon/spawns_<biome>.tres` (`tables_spawns.gd`'s `BIOME_TABLES`: ruins, catacombs, mire appended to; step 7's words written whole, `biomes.tsv`) | every kind whose family lists the biome in `families.tsv` |
| the spawn table's weights | the same files | every entry, the port's included: its tier's share (T1 35, T2 45, T3 13, T4 5, T5 1.5, T6 0.5) over the table's kinds of its tier |
| the champions' named forms | `data/champions/champions_rules.tres` | every row of `named.tsv` |

The generator refuses a biome table that leaves a window of the caps empty (CU6): each dungeon floor's (0 to its
cap, four floors).

The pools of `biomes.tsv` and `decorations.tsv` (step 7, DECISIONS CU17, CU68, CU69; `tables_biomes.gd`,
`tables_decorations.gd`), joined by the rows' columns:

| Pool | File | Which rows |
|---|---|---|
| the dungeon run's default and room biomes | `data/config/dungeon_basicruins.tres` (`biomes`, `room_biomes`) | a row with a `dungeon` or `rooms` weight (min_floor 0) |
| a port biome's decorations | `data/dungeon/biome_ruins.tres`, `biome_catacombs.tres`, `biome_mire.tres` (`decorations`) | a decoration whose `biomes` name it (the generated biomes take theirs directly) |

## BE's tables (phase B, merged at the wave's gate)

Boss Extermination's slice content (GDD §9; `docs/build/status/heroes.md` §1.3) adds rows to two of DD's tables and
four tables of its own. BE ids carry the namespaces of `docs/build/CONTRACTS.md` §10.1, so DD's content tests never
count them. The hand-written BE content (biomes, creatures, POIs, quests, bosses, structures, the director) has no
table: `tables_quests.gd` builds nothing, and BE's biomes are hand-written `.tres` beside DD's `biomes.tsv`.

**Additions to DD's tables.**

- `spells.tsv` effects: `dash` (`DashEffect`, Charge); `recall` (`RecallEffect`, the Scroll of Recall); predicate
  `recall` (`RecallPredicate`: the targeting overlay and the validator agree on the destinations);
  `eat:<condition id>:<percent of Max HP>` (`NourishEffect`, food); `blink[:onto][:leap]` (`BlinkEffect` with
  `onto_aim` and the LEAP motion; the arguments in any order). The rows `skill.warden.*` and `skill.use.*` are BE's.
- `conditions.tsv` effects: `healpool` (`HealPoolConditionEffect`, Nourished's heal pool). The rows `cond.nourished`,
  `cond.chilled` and `cond.evading` are BE's.
- In both, an icon or projectile cell may name BE art (`res://assets/icons/...` outside `icons/skills/`, or
  `res://assets/sprites/...`), loaded at its own size; the one-icon-per-skill rule still holds.

**BE's own tables** (built by `tables_be_items.gd`, which `tables_items.gd` calls at the end of the items step, and
by `tables_drops.gd` for the pools):

| Table | Columns | Rows become |
|---|---|---|
| `be_affixes.tsv` | `id`, `name`, `affix` (`prefix` or `suffix`), `on` (`weapon`, `armor`, `jewellery`), `min` (a rarity word or `-`), `weight`, `effect` (`stat:<stat>[:<stat 2>]`, `vampiric`, `thorns` or `resist:<element>`), `values` (tiers T1-T5), `values_2` (the second stat's), `share` (the share of the basis, in percent), `strike` (`yes`: works only through basic attacks), `description` | `PropertyDef` `affix.<name>` in `data/affixes/`, the passive templates `passive.affix.<name>` in `data/passives/`, and the rules `affix.rules` (`data/affixes/affix_rules.tres`: the affixes, the strike affixes, the 40 gear bases) |
| `be_gear.tsv` | `type`, `name`, `word`, `slot` (`main`, `off`, `two`, `head`, `chest`, `cape`...), `category` (`weapon` or `armor`), `icon` (a file under `assets/sprites/items/`), `skills`, `attribute` (`str`, `dex`, `int` or `-`), `weight` (`light`, `medium`, `heavy` or `-`), `grades` (`str:B`...), `health` (an armor piece's Max HP basis, or `-`), `spell` (`yes` or `-`), `common`, `uncommon`, `rare`, `epic` (the type stats at each rarity), `description` | four `ItemDef` bases a row in `data/items/`: `gear.<type>`, `gear.<type>_uncommon`, `_rare`, `_epic`, at item level 1 (Attack, Spell Power and Max HP from GDD §9.5's formulas; base values 20, 55, 115, 245) |
| `be_supplies.tsv` | `id`, `name`, `word`, `icon`, `use` (`cast`, `respec`, `gold` or `-`), `skill`, `gold`, `stack`, `value`, `rarity`, `category` (`supply`, `valuable` or `none`), `description` | the consumables, foods, the Coin Sack and Grave Dust (`ItemDef` in `data/items/`) |
| `be_pools.tsv` | `id`, `name`, `rows` (`<item id>:<weight>[:<min>:<max>]; ...`), `description` | `LootPool` in `data/drops/` (`pool.supplies`, `pool.rations`) |

The creatures' drop tables (`data/drops/drops_<kind>.tres`) and the cursed graveyard's are hand-written `DropTable`s.
